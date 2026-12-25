{-# LANGUAGE Safe #-}

-- Whole abilities as paragraphs of Oracle text (CR 113.3): what a spell does,
-- "[Cost]: [Effect.]", and "When [event], [effect]."
module Parun.Oracle.Syntax.Ability where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Effect as Effect
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Pricing as Pricing
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Trigger as Trigger
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.Exert as Exert
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpentOn as SpentOn
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope

type Grammar = Reference.Grammar

-- | An ability of one of the kinds read here.
data Ability
  = -- | A line of keywords (CR 702.1).
    Keywords [Keyword.Keyword]
  | -- | What an Aura may be attached to (CR 303.4a).
    Enchant TargetSlot.TargetSlot
  | -- | What a spell does as it resolves (CR 113.3a).
    Spell (Modal.Modal Card.Card Effect.Ability)
  | -- | CR 113.3b.
    Activated (ActivatedAbility.ActivatedAbility Card.Card Effect.Ability)
  | -- | CR 113.3c.
    Triggered (TriggeredAbility.TriggeredAbility Card.Card Effect.Ability)
  | -- | A static ability that changes permanents or restricts them (CR 113.3d).
    Static Static.Statics
  | -- | How the source enters (CR 614.1d).
    Entering Static.Replacement
  | -- | The power and toughness it says the source has (CR 604.3).
    Defining (Maybe Quantity.Quantity) (Maybe Quantity.Quantity)
  | -- | A rule for players (CR 604.1).
    Rule PlayerStaticAbility.PlayerStaticAbility
  | -- | It can't be countered, while the condition holds (CR 113.6g).
    Uncounterable (Maybe Condition.Type.Condition)
  | -- | What casting it costs besides its mana cost (CR 118.8).
    Additional Cost.Additional
  | -- | What changes its own cost (CR 601.2f).
    Costing CostReduction.CostReduction
  deriving (Eq, Ord, Show)

-- | An activated ability (CR 602.1a) and the sentence restricting it.
activated :: Grammar (ActivatedAbility.ActivatedAbility Card.Card Effect.Ability)
activated =
  let make ((c, m), rs) =
        ActivatedAbility.MkActivatedAbility
          { ActivatedAbility.cost = c,
            ActivatedAbility.costChoices = [],
            ActivatedAbility.maximumX = [],
            ActivatedAbility.definedX = Nothing,
            ActivatedAbility.modal = m,
            ActivatedAbility.restrictions = rs,
            ActivatedAbility.activator = Activator.Related PlayerRelation.You,
            ActivatedAbility.condition = Nothing,
            ActivatedAbility.name = Nothing,
            ActivatedAbility.keyword = Nothing,
            ActivatedAbility.copyability = Copyability.Copyable,
            ActivatedAbility.chosenPlayer = Nothing
          }
      match a = Just ((ActivatedAbility.cost a, ActivatedAbility.modal a), ActivatedAbility.restrictions a)
   in Grammar.embed make match (Grammar.both (Grammar.both (Grammar.after (Trigger.speaking (paidFor (Trigger.about [Target.selfSlot] Cost.cost))) ": ") Effect.activated) restrictions)

-- | An activation cost, any X in which is announced (CR 602.2b).
paidFor :: Grammar (Cost.Type.Cost Keyword.Keyword) -> Grammar (Cost.Type.Cost Keyword.Keyword)
paidFor =
  Reference.noting
    ( \c s ->
        s
          { Scope.announced = Foldable.any (Foldable.elem ManaSymbol.Variable . ManaCost.unwrap) (Cost.Type.mana c) || Cost.announcing (Cost.Type.components c),
            Scope.victim = Cost.victims (Cost.Type.components c),
            Scope.modes = True
          }
    )

-- | "Activate only ..." (CR 602.5).
restrictions :: Grammar [ActivationRestriction.ActivationRestriction]
restrictions =
  let turn relation = ActivationRestriction.DuringTurn (TurnScope.PlayersTurn (PlayerRef.Relative relation))
      step phase relation = ActivationRestriction.DuringPhase (DuringPhase.MkDuringPhase (PhaseSelector.Step phase) (TurnScope.PlayersTurn (PlayerRef.Relative relation)))
      upkeep = Phase.Beginning BeginningStep.Upkeep
      before = ActivationRestriction.BeforeStep (Phase.Combat CombatStep.DeclareAttackers)
      times literal n = Grammar.exactly literal [ActivationRestriction.TimesEachTurn n]
      one =
        Grammar.choice
          [ Grammar.exactly "as a sorcery" [ActivationRestriction.SorcerySpeed],
            Grammar.exactly "as an instant" [ActivationRestriction.InstantSpeed],
            times "once each turn" 1,
            Grammar.exactly "once" [ActivationRestriction.TimesEver 1],
            Grammar.exactly "during your turn" [turn PlayerRelation.You],
            Grammar.exactly "during an opponent's turn" [turn PlayerRelation.Opponent],
            Grammar.exactly "during your upkeep" [step upkeep PlayerRelation.You],
            Grammar.exactly "during your turn, before attackers are declared" [turn PlayerRelation.You, before]
          ]
   in Grammar.choice
        [ Grammar.exactly "" [],
          Grammar.before " Activate only " (Grammar.after (Grammar.chunked (Grammar.word " and only ") one) "."),
          times " Activate no more than twice each turn." 2,
          times " Activate no more than three times each turn." 3
        ]

-- | A triggered ability (CR 603.1).
triggered :: Grammar (TriggeredAbility.TriggeredAbility Card.Card Effect.Ability)
triggered =
  let make (((c, gate), m), limit) =
        TriggeredAbility.MkTriggeredAbility
          { TriggeredAbility.condition = c,
            TriggeredAbility.modal = m,
            TriggeredAbility.intervening = gate,
            TriggeredAbility.checked = InterveningCheck.OnTriggerAndResolution,
            TriggeredAbility.name = Nothing,
            TriggeredAbility.limit = limit,
            TriggeredAbility.functionsFrom = Set.empty,
            TriggeredAbility.keyword = Nothing,
            TriggeredAbility.fixed = []
          }
      match t = Just (((TriggeredAbility.condition t, TriggeredAbility.intervening t), TriggeredAbility.modal t), TriggeredAbility.limit t)
      limited = Grammar.choice [Grammar.exactly "" TriggerLimit.Unlimited, Grammar.exactly " This ability triggers only once each turn." (TriggerLimit.PerTurn (SpentOn.Triggering 1))]
      -- An X in the source's mana cost is no triggered ability's.
      unannounced = Reference.noting (\_ s -> s {Scope.announced = False}) Trigger.condition
      -- "If [condition]" after the event (CR 603.4).
      intervening = Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed Just id (Grammar.before "if " (Grammar.after Condition.resolving ", "))]
   in Grammar.embed make match (Grammar.both (Grammar.both (Grammar.both (Grammar.after (Trigger.speaking unannounced) ", ") intervening) Effect.modal) limited)

ability :: Grammar Ability
ability =
  Grammar.choice
    [ Grammar.embed Keywords (\a -> case a of Keywords ks -> Just ks; _ -> Nothing) Syntax.Keyword.line,
      -- CR 701.43d.
      Grammar.exactly ("You may exert " <> Reference.self <> " as it attacks.") (Keywords [Keyword.Exert Exert.plain]),
      Grammar.embed Enchant (\a -> case a of Enchant t -> Just t; _ -> Nothing) (Grammar.before "Enchant " Reference.enchantable),
      Grammar.embed Triggered (\a -> case a of Triggered t -> Just t; _ -> Nothing) triggered,
      Grammar.embed Activated (\a -> case a of Activated t -> Just t; _ -> Nothing) activated,
      own (\a -> case a of Static x -> Just x; _ -> Nothing) Static Static.statics,
      own (\a -> case a of Entering r -> Just r; _ -> Nothing) Entering Static.entering,
      own (\a -> case a of Defining p t -> Just (p, t); _ -> Nothing) (uncurry Defining) Static.characteristic,
      own (\a -> case a of Rule r -> Just r; _ -> Nothing) Rule Static.governing,
      Grammar.exactly (Reference.self <> " can't be countered.") (Uncounterable Nothing),
      Grammar.embed Additional (\a -> case a of Additional c -> Just c; _ -> Nothing) (Grammar.after Cost.additional "."),
      Grammar.embed Costing (\a -> case a of Costing r -> Just r; _ -> Nothing) (Grammar.after Pricing.own "."),
      Grammar.embed Spell (\a -> case a of Spell m -> Just m; _ -> Nothing) Effect.modal
    ]

-- | A sentence that is a permanent's ability by itself.
own :: (Ability -> Maybe a) -> (a -> Ability) -> Grammar a -> Grammar Ability
own match make g =
  let -- A quotation ending the sentence holds its period.
      quoting = g {Grammar.parse = \s t -> Monad.guard (Text.isSuffixOf (Text.pack ".\"") t) *> Grammar.parse g s t, Grammar.render = \s a -> filter (Text.isSuffixOf (Text.pack ".\"") . fst) (Grammar.render g s a)}
   in Grammar.partial (Just . make) match (Trigger.speaking (Grammar.choice [quoting, Grammar.after g "."]))

-- | Every reading of one ability's text, the preferred first: the text in lower
-- case with the card naming itself "~", as 'Parun.Oracle.Normalise.selfReferences'
-- leaves it and reminder text gone, its target slots taking the names given and
-- then names of no meaning.
parse :: Scope.Scope -> [SlotName.SlotName] -> Text.Text -> [Ability]
parse scope names = fst . stopping scope names

-- | 'parse', and what is left of the text where it stops if it has no reading.
stopping :: Scope.Scope -> [SlotName.SlotName] -> Text.Text -> ([Ability], Text.Text)
stopping scope names =
  let target = SlotName.MkSlotName . Text.pack . ("target" <>)
      others = filter (\n -> Foldable.notElem n names) (fmap target ("" : fmap show [2 :: Integer .. 9]))
   in Bifunctor.first (ListUtils.nubOrd . fmap fst) . Grammar.stopping ability scope {Scope.supply = names <> others}

-- | What a passage says as a line of keywords alone.
keywords :: Text.Text -> [[Keyword.Keyword]]
keywords = fmap fst . Grammar.readings Syntax.Keyword.line Scope.empty

-- | Every wording of an ability in the scope given, the preferred first, with
-- the card naming itself as given.
render :: Text.Text -> Scope.Scope -> Ability -> [Text.Text]
render name scope a =
  ListUtils.nubOrd (fmap (sentences . Text.replace (Text.pack Reference.self) name . fst) (Grammar.render ability scope a))

-- | The text with each sentence, and a cost's effect, opening in upper case.
sentences :: Text.Text -> Text.Text
sentences =
  let go start s = case s of
        [] -> []
        c : rest
          | start && Char.isAlpha c -> Char.toUpper c : go False rest
          | Foldable.elem c (".:\8226" :: String) -> c : opened rest
          | Char.isSpace c -> c : go start rest
          | otherwise -> c : go False rest
      opened s = case s of
        ' ' : rest -> ' ' : go True rest
        _ -> go False s
   in Text.pack . go True . Text.unpack
