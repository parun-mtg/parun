{-# LANGUAGE Safe #-}

-- Whole abilities as paragraphs of Oracle text (CR 113.3): what a spell does,
-- "[Cost]: [Effect.]", and "When [event], [effect]."
module Parun.Oracle.Syntax.Ability where

import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Effect as Effect
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Trigger as Trigger
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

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
      restrictions =
        Grammar.choice
          [ Grammar.exactly "" [],
            Grammar.exactly " Activate only as a sorcery." [ActivationRestriction.SorcerySpeed],
            Grammar.exactly " Activate only once each turn." [ActivationRestriction.TimesEachTurn 1]
          ]
   in Grammar.embed make match (Grammar.both (Grammar.both (Grammar.after (Trigger.speaking (Trigger.about [Target.selfSlot] Cost.cost)) ": ") Effect.modal) restrictions)

-- | A triggered ability (CR 603.1).
triggered :: Grammar (TriggeredAbility.TriggeredAbility Card.Card Effect.Ability)
triggered =
  let make (c, m) =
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
      match t = Just (TriggeredAbility.condition t, TriggeredAbility.modal t)
   in Grammar.embed make match (Grammar.both (Grammar.after (Trigger.speaking Trigger.condition) ", ") Effect.modal)

ability :: Grammar Ability
ability =
  Grammar.choice
    [ Grammar.embed Keywords (\a -> case a of Keywords ks -> Just ks; _ -> Nothing) Syntax.Keyword.line,
      Grammar.embed Enchant (\a -> case a of Enchant t -> Just t; _ -> Nothing) (Grammar.before "Enchant " Reference.enchantable),
      Grammar.embed Triggered (\a -> case a of Triggered t -> Just t; _ -> Nothing) triggered,
      Grammar.embed Activated (\a -> case a of Activated t -> Just t; _ -> Nothing) activated,
      Grammar.embed Spell (\a -> case a of Spell m -> Just m; _ -> Nothing) Effect.modal
    ]

-- | Every reading of one ability's text, the preferred first: the text in lower
-- case with the card naming itself "~", as 'Parun.Oracle.Normalise.selfReferences'
-- leaves it and reminder text gone, its target slots taking the names given and
-- then names of no meaning.
parse :: Scope.Scope -> [SlotName.SlotName] -> Text.Text -> [Ability]
parse scope names =
  let target = SlotName.MkSlotName . Text.pack . ("target" <>)
      others = filter (\n -> Foldable.notElem n names) (fmap target ("" : fmap show [2 :: Integer .. 9]))
   in ListUtils.nubOrd . fmap fst . Grammar.readings ability scope {Scope.supply = names <> others}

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
          | Foldable.elem c (".:" :: String) -> c : opened rest
          | Char.isSpace c -> c : go start rest
          | otherwise -> c : go False rest
      opened s = case s of
        ' ' : rest -> ' ' : go True rest
        _ -> go False s
   in Text.pack . go True . Text.unpack
