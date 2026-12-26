{-# LANGUAGE Safe #-}

-- Abilities in quotation marks, which one object gives another or a token is
-- created with (CR 113.3): "Enchanted creature has \"{T}: Add {G}.\"". What such an
-- ability does may quote another, so how instructions are read is a parameter,
-- which 'Parun.Oracle.Syntax.Effect' gives.
module Parun.Oracle.Syntax.Quotation where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Damage as Damage
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Replacement as Replacement
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Trigger as Trigger
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SpentOn as SpentOn
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

type Ability = Static.Ability

type Modification = Static.Modification

type Payload = Modal.Modal Card.Card Ability

-- | A quoted ability as what its holder gains, given how instructions are read,
-- those of an activated ability first. Nothing in it is of what is outside it, and
-- the other way about. A period or comma closing it is the sentence's as much as
-- its own, so it is left for what comes after the quotation.
quotation :: Grammar Payload -> Grammar Payload -> Grammar [Modification]
quotation costed payload =
  let g = quotable costed payload
      stop = Text.pack "."
      inner = Text.pack "'"
      markIn s = if Scope.quoted s then inner else Text.pack "\""
      -- What closes a quotation inside this one closes this one too.
      closed body = case Text.unsnoc body of
        Just (said, c) | Foldable.elem c (".," :: String) -> (said, Text.singleton c)
        Just (said, '\'') | Just more <- Text.stripSuffix stop said -> (more <> inner, stop)
        _ -> (body, Text.empty)
      -- An apostrophe is no closing mark: a letter follows it.
      ends s t = filter (maybe True (not . Char.isAlphaNum . fst) . Text.uncons . Text.drop 1 . snd) (if Scope.quoted s then Text.Extra.breakOnAll ('\'' :| "") t else [Text.Extra.breakOn (markIn s) t])
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting ["\"", "'"],
          Grammar.parse = \s t -> do
            quoted <- Attempt.strip (markIn s) t
            (body, end) <- Attempt.each (ends s quoted)
            let (said, punctuation) = closed body
                tried = do
                  (a, _, rest) <- Grammar.parse g (within s) (said <> stop)
                  Attempt.at rest (Monad.guard (Text.null rest) *> [a])
                -- How far it was followed, as of the text around it.
                followed n = Text.length quoted - min (Text.length body) (Text.length said + 1 - n)
            Monad.guard (not (Text.null end))
            a <- tried {Attempt.left = if Attempt.left tried == maxBound then maxBound else followed (Attempt.left tried)}
            pure (a, s, punctuation <> Text.drop 1 end),
          Grammar.render = \s a -> do
            (t, after) <- Grammar.render g (within s) a
            -- An X no words say the value of.
            Monad.guard (Maybe.isNothing (Scope.defined after))
            body <- foldMap pure (Text.stripSuffix stop t)
            let mark = markIn s
            -- A third quotation has no marks left.
            Monad.guard (not (Text.isInfixOf mark body) || Scope.quoted s && not (Text.isInfixOf (Text.pack " '") body))
            pure (mark <> Text.replace (Text.pack Reference.self) (holder s) body <> mark, s)
        }

-- | The scope of a quoted ability, whose source is what the words around it said it
-- is an ability of.
within :: Scope.Scope -> Scope.Scope
within s =
  let kinds = Scope.bearer s
      attached subtype = Set.member (Filter.HasSubtype subtype) kinds
   in Scope.empty
        { Scope.lax = Scope.lax s,
          Scope.quoted = True,
          Scope.permanent = True,
          Scope.kinds = kinds,
          Scope.host = (Monad.guard (attached Subtype.Equipment) *> [Text.pack "equipped creature"]) <> (Monad.guard (attached Subtype.Aura) *> [Text.pack "enchanted creature"]),
          Scope.granter = Monad.guard (Set.disjoint (Set.fromList [Filter.IsToken, Filter.IsEmblem]) kinds) *> Just Target.grantingSlot
        }

-- | What a quoted ability calls the object holding it: "this creature".
holder :: Scope.Scope -> Text.Text
holder s =
  let kinds = Scope.bearer s
      types = [CardType.Creature, CardType.Planeswalker, CardType.Land, CardType.Artifact, CardType.Enchantment]
      noun
        | Set.member Filter.IsToken kinds = Text.pack "token"
        | Set.member Filter.IsEmblem kinds = Text.pack "emblem"
        | otherwise = Maybe.maybe (Text.pack "permanent") (Oracle.Filter.cardType Oracle.Filter.Singular) (Foldable.find (\t -> Set.member (Filter.HasCardType t) kinds) types)
   in Text.pack "this " <> noun

-- | The text with a period or comma after a quotation moved inside it, as Oracle
-- text prints it.
punctuated :: Text.Text -> Text.Text
punctuated = Text.replace (Text.pack "'.\"") (Text.pack ".'\"") . Text.replace (Text.pack "\",") (Text.pack ",\"") . Text.replace (Text.pack "\".") (Text.pack ".\"")

-- | What a quotation may hold, with its period: a keyword (CR 702.1), or an
-- ability of a permanent (CR 113.3).
quotable :: Grammar Payload -> Grammar Payload -> Grammar [Modification]
quotable costed payload =
  let gaining :: (a -> Ability) -> (Ability -> Maybe a) -> Grammar a -> Grammar [Modification]
      gaining make match = Grammar.embed (pure . Modification.GainAbility . make) (\ms -> case ms of [Modification.GainAbility a] -> match a; _ -> Nothing)
      sentence g = Trigger.speaking (Grammar.after g ".")
      stating x =
        fmap (Modification.GainAbility . GrantedAbility.Static) (Static.changes x)
          <> (Monad.guard (Static.rules x /= mempty) *> [Modification.GainAbility (GrantedAbility.Rules (Static.rules x))])
      stated m = case m of
        Modification.GainAbility (GrantedAbility.Static x) -> Just mempty {Static.changes = [x]}
        Modification.GainAbility (GrantedAbility.Rules r) -> Just mempty {Static.rules = r}
        _ -> Nothing
   in Grammar.choice
        [ Grammar.embed (pure . Modification.GainKeyword) (\ms -> case ms of [Modification.GainKeyword k] -> Just k; _ -> Nothing) Syntax.Keyword.quoted,
          gaining GrantedAbility.Triggered (\a -> case a of GrantedAbility.Triggered t -> Just t; _ -> Nothing) (triggered payload),
          gaining GrantedAbility.Activated (\a -> case a of GrantedAbility.Activated x -> Just x; _ -> Nothing) (activated costed),
          Grammar.embed stating (fmap mconcat . traverse stated) (sentence (Static.statics (quotation costed payload))),
          gaining GrantedAbility.Replacement (\a -> case a of GrantedAbility.Replacement r -> Just r; _ -> Nothing) (sentence Static.entering),
          gaining GrantedAbility.Replacement (\a -> case a of GrantedAbility.Replacement r -> Just r; _ -> Nothing) (sentence (Grammar.partial Damage.alone (Just . pure) (Replacement.replacing Replacement.silent))),
          gaining GrantedAbility.Player (\a -> case a of GrantedAbility.Player r -> Just r; _ -> Nothing) (sentence Static.governing)
        ]

-- | An activated ability (CR 602.1a) and the sentence restricting it, given how
-- what it does is read.
activated :: Grammar Payload -> Grammar (ActivatedAbility.ActivatedAbility Card.Card Ability)
activated payload =
  let make ((c, m), rs) = (costing c m) {ActivatedAbility.restrictions = rs}
      match a = Just ((ActivatedAbility.cost a, ActivatedAbility.modal a), ActivatedAbility.restrictions a)
   in Grammar.embed make match (Grammar.both (Grammar.both (Grammar.after (Trigger.speaking (paidFor (Trigger.about [Target.selfSlot] Cost.cost))) ": ") payload) restrictions)

-- | An activated ability of that cost and no more words.
costing :: Cost.Type.Cost Keyword.Keyword -> Payload -> ActivatedAbility.ActivatedAbility Card.Card Ability
costing c m =
  ActivatedAbility.MkActivatedAbility
    { ActivatedAbility.cost = c,
      ActivatedAbility.costChoices = [],
      ActivatedAbility.maximumX = [],
      ActivatedAbility.definedX = Nothing,
      ActivatedAbility.modal = m,
      ActivatedAbility.restrictions = [],
      ActivatedAbility.activator = Activator.Related PlayerRelation.You,
      ActivatedAbility.condition = Nothing,
      ActivatedAbility.name = Nothing,
      ActivatedAbility.keyword = Nothing,
      ActivatedAbility.copyability = Copyability.Copyable,
      ActivatedAbility.chosenPlayer = Nothing
    }

-- | An activation cost, any X in which is announced (CR 602.2b).
paidFor :: Grammar (Cost.Type.Cost Keyword.Keyword) -> Grammar (Cost.Type.Cost Keyword.Keyword)
paidFor =
  Reference.noting
    ( \c s ->
        let granter = Cost.granterNamed (Cost.Type.components c)
         in s
              { Scope.announced = Foldable.any (Foldable.elem ManaSymbol.Variable . ManaCost.unwrap) (Cost.Type.mana c) || Cost.announcing (Cost.Type.components c),
                Scope.victim = Cost.victims (Cost.Type.components c),
                Scope.modes = True,
                Scope.granter = Monad.mplus granter (Scope.granter s),
                Scope.antecedent = maybe (Scope.antecedent s) pure granter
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
            Grammar.exactly "during your turn, before attackers are declared" [turn PlayerRelation.You, before],
            Grammar.embed (pure . ActivationRestriction.OnlyIf) (\rs -> case rs of [ActivationRestriction.OnlyIf c] -> Just c; _ -> Nothing) (Grammar.before "if " (Reference.sourceAlone (Grammar.choice [Condition.condition, Reference.laxly Condition.bare])))
          ]
   in Grammar.choice
        [ Grammar.exactly "" [],
          Grammar.before " Activate only " (Grammar.after (Grammar.chunked (Grammar.word " and only ") one) "."),
          times " Activate no more than twice each turn." 2,
          times " Activate no more than three times each turn." 3
        ]

-- | A triggered ability (CR 603.1), likewise.
triggered :: Grammar Payload -> Grammar (TriggeredAbility.TriggeredAbility Card.Card Ability)
triggered payload =
  let make (((c, gate), m), limit) = built c gate m limit
      built c gate m limit =
        (triggering c m)
          { TriggeredAbility.intervening = gate,
            TriggeredAbility.limit = limit,
            TriggeredAbility.functionsFrom = if gate == Just Condition.buried then Set.singleton Zone.Graveyard else Set.empty
          }
      match t = Just (((TriggeredAbility.condition t, TriggeredAbility.intervening t), TriggeredAbility.modal t), TriggeredAbility.limit t)
      limited = Grammar.choice [Grammar.exactly "" TriggerLimit.Unlimited, Grammar.exactly " This ability triggers only once each turn." (TriggerLimit.PerTurn (SpentOn.Triggering 1))]
      -- An X in the source's mana cost is no triggered ability's.
      unannounced = Reference.noting (\_ s -> s {Scope.announced = False}) Trigger.condition
      -- "If [condition]" after the event (CR 603.4).
      intervening = Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed Just id (Grammar.before "if " (Grammar.after (Grammar.choice [Condition.resolving, Condition.ofNamed, Grammar.exactly (Reference.self <> " is in your graveyard") Condition.buried]) ", "))]
      whole = Grammar.embed make match (Grammar.both (Grammar.both (Grammar.both (Grammar.after (Trigger.speaking unannounced) ", ") intervening) payload) limited)
      -- "Whenever you cast a spell during your turn": the event's own turn where
      -- it has one, and else asked beside it.
      timed =
        Grammar.partials
          [ ( \((c, m), limit) -> Just (case Trigger.within PlayerRelation.You c of Just d -> built d Nothing m limit; Nothing -> built c mine m limit),
              \t -> do
                (c, gate) <- Just (TriggeredAbility.condition t, TriggeredAbility.intervening t)
                d <- if gate == mine then Just c else Monad.guard (Maybe.isNothing gate) *> Trigger.without PlayerRelation.You c
                Just ((d, TriggeredAbility.modal t), TriggeredAbility.limit t)
            )
          ]
          (Grammar.both (Grammar.both (Grammar.after (Trigger.speaking unannounced) " during your turn, ") payload) limited)
      beside = Reference.laxly (Grammar.partial (\((c, m), limit) -> Just (built c mine m limit)) (const Nothing) (Grammar.both (Grammar.both (Grammar.after (Trigger.speaking unannounced) " during your turn, ") payload) limited))
      theirs =
        Grammar.partial
          (\((c, m), limit) -> fmap (\d -> built d Nothing m limit) (Trigger.within PlayerRelation.Opponent c))
          ( \t -> do
              c <- Trigger.without PlayerRelation.Opponent (TriggeredAbility.condition t)
              Monad.guard (Maybe.isNothing (TriggeredAbility.intervening t)) *> Just ((c, TriggeredAbility.modal t), TriggeredAbility.limit t)
          )
          (Grammar.both (Grammar.both (Grammar.after (Trigger.speaking unannounced) " during an opponent's turn, ") payload) limited)
      mine = Just Condition.yourTurn
   in Grammar.choice [whole, Grammar.mentioning " during your turn, " (Grammar.choice [timed, beside]), Grammar.mentioning " during an opponent's turn, " theirs]

-- | A triggered ability on that event and no more words.
triggering :: TriggerCondition.TriggerCondition -> Payload -> TriggeredAbility.TriggeredAbility Card.Card Ability
triggering c m =
  TriggeredAbility.MkTriggeredAbility
    { TriggeredAbility.condition = c,
      TriggeredAbility.modal = m,
      TriggeredAbility.intervening = Nothing,
      TriggeredAbility.checked = InterveningCheck.OnTriggerAndResolution,
      TriggeredAbility.name = Nothing,
      TriggeredAbility.limit = TriggerLimit.Unlimited,
      TriggeredAbility.functionsFrom = Set.empty,
      TriggeredAbility.keyword = Nothing,
      TriggeredAbility.fixed = []
    }
