{-# LANGUAGE Safe #-}

-- Whole abilities as paragraphs of Oracle text (CR 113.3): what a spell does,
-- "[Cost]: [Effect.]", and "When [event], [effect]."
module Parun.Oracle.Syntax.Ability where

import qualified Data.Bifunctor as Bifunctor
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Effect as Effect
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Pricing as Pricing
import qualified Parun.Oracle.Syntax.Quotation as Quotation
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Trigger as Trigger
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.Exert as Exert
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.TargetSlot as TargetSlot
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

ability :: Grammar Ability
ability =
  Grammar.choice
    [ Grammar.embed Keywords (\a -> case a of Keywords ks -> Just ks; _ -> Nothing) Syntax.Keyword.line,
      -- CR 701.43d.
      Grammar.exactly ("You may exert " <> Reference.self <> " as it attacks.") (Keywords [Keyword.Exert Exert.plain]),
      Grammar.embed Enchant (\a -> case a of Enchant t -> Just t; _ -> Nothing) (Grammar.before "Enchant " Reference.enchantable),
      Grammar.embed Triggered (\a -> case a of Triggered t -> Just t; _ -> Nothing) (Quotation.triggered Effect.modal),
      Grammar.embed Activated (\a -> case a of Activated t -> Just t; _ -> Nothing) (Quotation.activated Effect.activated),
      speeding,
      own (\a -> case a of Static x -> Just x; _ -> Nothing) Static Effect.statics,
      own (\a -> case a of Entering r -> Just r; _ -> Nothing) Entering Static.entering,
      own (\a -> case a of Defining p t -> Just (p, t); _ -> Nothing) (uncurry Defining) Static.characteristic,
      own (\a -> case a of Rule r -> Just r; _ -> Nothing) Rule Static.governing,
      Grammar.exactly (Reference.self <> " can't be countered.") (Uncounterable Nothing),
      Grammar.embed Additional (\a -> case a of Additional c -> Just c; _ -> Nothing) (Grammar.after Cost.additional "."),
      Grammar.embed Costing (\a -> case a of Costing r -> Just r; _ -> Nothing) (Grammar.after Pricing.own "."),
      Grammar.embed Spell (\a -> case a of Spell m -> Just m; _ -> Nothing) Effect.modal
    ]

-- | "Max speed — [ability]" (CR 702.178a): one the source has as long as you have
-- max speed.
speeding :: Grammar Ability
speeding =
  let gate = Just Condition.maxSpeed
      -- What follows the dash is a sentence of its own.
      capital t = maybe t (\(c, rest) -> Text.cons (Char.toUpper c) rest) (Text.uncons t)
      headed g = Grammar.before "Max speed \8212 " g {Grammar.render = \s a -> fmap (Bifunctor.first capital) (Grammar.render g s a)}
      itself = Affected.Matching Filter.IsSource
      granted t = Static mempty {Static.changes = [Static.while itself gate (Modification.GainAbility (GrantedAbility.Triggered t) :| [])]}
      gated s = Static.rules s == mempty && Foldable.all (Maybe.isNothing . StaticAbility.condition) (Static.changes s)
   in Grammar.choice
        [ Grammar.partial
            (\x -> Just (Activated x {ActivatedAbility.condition = gate}))
            (\a -> case a of Activated x | ActivatedAbility.condition x == gate -> Just x {ActivatedAbility.condition = Nothing}; _ -> Nothing)
            (headed (Quotation.activated Effect.activated)),
          Grammar.embed
            granted
            (\a -> case a of Static s | [c] <- Static.changes s, Modification.GainAbility (GrantedAbility.Triggered t) :| [] <- StaticAbility.modifications c -> Just t; _ -> Nothing)
            (headed (Quotation.triggered Effect.modal)),
          Grammar.partial
            (\s -> if gated s then Just (Static s {Static.changes = fmap (\c -> c {StaticAbility.condition = gate}) (Static.changes s)}) else Nothing)
            (\a -> case a of Static s | not (Foldable.null (Static.changes s)), Static.rules s == mempty, Foldable.all ((== gate) . StaticAbility.condition) (Static.changes s) -> Just s {Static.changes = fmap (\c -> c {StaticAbility.condition = Nothing}) (Static.changes s)}; _ -> Nothing)
            (headed (Trigger.speaking (Grammar.after Effect.statics "."))),
          Grammar.partial
            (\r -> if Maybe.isNothing (PlayerStaticAbility.condition r) then Just (Rule r {PlayerStaticAbility.condition = gate}) else Nothing)
            (\a -> case a of Rule r | PlayerStaticAbility.condition r == gate -> Just r {PlayerStaticAbility.condition = Nothing}; _ -> Nothing)
            (headed (Trigger.speaking (Grammar.after Static.governing ".")))
        ]

-- | A sentence that is a permanent's ability by itself.
own :: (Ability -> Maybe a) -> (a -> Ability) -> Grammar a -> Grammar Ability
own match make g = Grammar.partial (Just . make) match (Trigger.speaking (Grammar.after g "."))

-- | Every reading of one ability's text, the preferred first: the text in lower
-- case with the card naming itself "~", as 'Parun.Oracle.Normalise.selfReferences'
-- leaves it and reminder text gone.
parse :: Scope.Scope -> Text.Text -> [Ability]
parse scope = fst . stopping scope

-- | 'parse', and what is left of the text where it stops if it has no reading.
stopping :: Scope.Scope -> Text.Text -> ([Ability], Text.Text)
stopping scope = Bifunctor.first (ListUtils.nubOrd . fmap fst) . Grammar.stopping ability scope

-- | What a passage says as a line of keywords alone.
keywords :: Text.Text -> [[Keyword.Keyword]]
keywords = fmap fst . Grammar.readings Syntax.Keyword.line Scope.empty

-- | Every wording of an ability in the scope given, the preferred first, with
-- the card naming itself as given.
render :: Text.Text -> Scope.Scope -> Ability -> [Text.Text]
render name = wordings (Text.replace (Text.pack Reference.granter) name . Text.replace (Text.pack Reference.self) name)

-- | 'render', given what becomes of the symbols for the card's name. A wording
-- with an X it never says the value of is none.
wordings :: (Text.Text -> Text.Text) -> Scope.Scope -> Ability -> [Text.Text]
wordings named scope a = ListUtils.nubOrd (fmap (sentences . Quotation.punctuated . named . fst) (filter (Maybe.isNothing . Scope.defined . snd) (Grammar.render ability scope a)))

-- | The text with each sentence, a cost's effect and a quotation opening in upper
-- case.
sentences :: Text.Text -> Text.Text
sentences =
  let go start quoting s = case s of
        [] -> []
        '"' : rest -> '"' : go (not quoting) (not quoting) rest
        c : rest
          | start && Char.isAlpha c -> Char.toUpper c : go False quoting rest
          | Foldable.elem c (".:\8226" :: String) -> c : opened quoting rest
          | Char.isSpace c -> c : go start quoting rest
          | otherwise -> c : go False quoting rest
      opened quoting s = case s of
        ' ' : rest -> ' ' : go True quoting rest
        -- The period of a sentence ending in a quotation is inside it.
        '"' : rest | quoting -> '"' : opened False rest
        _ -> go False quoting s
   in Text.pack . go True False . Text.unpack
