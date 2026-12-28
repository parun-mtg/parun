{-# LANGUAGE Safe #-}

-- The symbols that qualify the abilities printed after them: a leveler's (CR
-- 711.2), a Saga's chapters (CR 715.2), a Class's level bars (CR 717.2), a
-- Case's (CR 720.3), a station card's (CR 722.2) and an Attraction's visit (CR
-- 702.159a), max speed (CR 702.178a) and a keyword of the ability after it.
module Parun.Oracle.Syntax.Section where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CounterGrouping as CounterGrouping
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Text.Read as Read

type Grammar = Reference.Grammar

-- | A power/toughness box.
type Box = (Quantity.Quantity, Quantity.Quantity)

data Symbol
  = -- | "LEVEL 2-6" or "LEVEL 7+", and the box beside it (CR 711.2).
    Level Integer (Maybe Integer) (Maybe Box)
  | -- | "3+ |" (CR 722.2). Its box is no Oracle text, so no words are read as one.
    Station Integer (Maybe Box)
  | -- | "{2}{R}: Level 2" (CR 717.2).
    Bar (Cost.Type.Cost Keyword.Keyword) Integer
  | -- | "To solve --" and the condition (CR 720.3a).
    Solving Condition.Type.Condition
  | -- | "Solved --" (CR 720.3c).
    Solved
  | -- | "I, II --" (CR 715.2).
    Chapters [Integer]
  | -- | "Visit --" (CR 702.159a).
    Visit
  | -- | "Max speed --" (CR 702.178a).
    MaxSpeed
  | -- | "Boast --", or another keyword adding rules to the activated ability after
    -- it (CR 702.57a, CR 702.142a, CR 702.177a, CR 702.193a).
    Keyworded Keyword.Keyword
  deriving (Eq, Ord, Show)

-- | A symbol's words, up to the abilities it qualifies.
symbol :: Grammar Symbol
symbol =
  let counted = Grammar.embed Quantity.Literal (\q -> case q of Quantity.Literal n -> Just n; _ -> Nothing) Grammar.digits
      box = Grammar.choice [Grammar.embed Just id (Grammar.before "\n" (Grammar.both (Grammar.after counted "/") counted)), Grammar.exactly "" Nothing]
      range = Grammar.choice [Grammar.exactly "+" Nothing, Grammar.embed Just id (Grammar.before "-" Grammar.digits)]
   in Grammar.choice
        [ Grammar.embed (\((a, b), c) -> Level a b c) (\s -> case s of Level a b c -> Just ((a, b), c); _ -> Nothing) (Grammar.both (Grammar.before "LEVEL " (Grammar.both Grammar.digits range)) box),
          Grammar.partial (\n -> Just (Station n Nothing)) (\s -> case s of Station n _ -> Just n; _ -> Nothing) (Grammar.after Grammar.digits "+ | "),
          Grammar.embed (uncurry Bar) (\s -> case s of Bar c n -> Just (c, n); _ -> Nothing) (Grammar.both (Grammar.after Cost.cost ": Level ") Grammar.digits),
          Grammar.embed Solving (\s -> case s of Solving c -> Just c; _ -> Nothing) (Grammar.before "To solve \8212 " (Grammar.after Condition.resolving ".")),
          Grammar.exactly "Solved \8212 " Solved,
          Grammar.exactly "Visit \8212 " Visit,
          Grammar.exactly "Max speed \8212 " MaxSpeed,
          Grammar.exactly "Boast \8212 " (Keyworded Keyword.Boast),
          Grammar.exactly "Exhaust \8212 " (Keyworded Keyword.Exhaust),
          Grammar.exactly "Forecast \8212 " (Keyworded Keyword.Forecast),
          Grammar.exactly "Power-up \8212 " (Keyworded Keyword.PowerUp),
          Grammar.embed Chapters (\s -> case s of Chapters ns -> Just ns; _ -> Nothing) (Grammar.after (Grammar.separated (Grammar.word ", ") numeral) " \8212 ")
        ]

-- | A chapter's number (CR 715.2a).
numeral :: Grammar Integer
numeral = Grammar.spelled (zip (fmap Text.pack ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"]) [1 ..])

-- | Whether a paragraph in lower case opens with a symbol that qualifies the
-- paragraphs after it too.
opening :: Text.Text -> Bool
opening t =
  let numbered = Maybe.maybe False (Char.isDigit . fst) . Text.uncons
      (n, rest) = Text.span Char.isDigit t
      (cost, bar) = Text.Extra.breakOn (Text.pack "}: level ") t
   in Maybe.maybe False numbered (Text.stripPrefix (Text.pack "level ") t)
        || (not (Text.null n) && Text.isPrefixOf (Text.pack "+ | ") rest)
        || (Text.isPrefixOf (Text.pack "{") cost && not (Text.null bar) && Text.all Char.isDigit (Text.drop 9 bar))

-- | The paragraphs with those a symbol qualifies joined to it.
sections :: [Text.Text] -> [Text.Text]
sections ts = case ts of
  t : rest | opening t -> let (within, after) = List.break opening rest in Text.intercalate (Text.pack "\n") (t : within) : sections after
  t : rest -> t : sections rest
  [] -> []

-- | When what a symbol qualifies functions, where something decides that.
gate :: Symbol -> Maybe Condition.Type.Condition
gate s =
  let atLeast q = Comparing.compares q Comparison.AtLeast
      levels = Quantity.ObjectCounters CounterKind.Level
      charges = Quantity.ObjectCounters (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "charge")))
   in case s of
        Level a Nothing _ -> Just (atLeast levels a)
        Level a (Just b) _ -> Just (Condition.Type.All [atLeast levels a, Comparing.compares levels Comparison.AtMost b])
        Station n _ -> Just (atLeast charges n)
        Bar _ n -> Just (atLeast Quantity.ClassLevel n)
        Solved -> Just (atLeast (Quantity.HasDesignation Designation.Solved) 1)
        -- CR 702.179e.
        MaxSpeed -> Just (atLeast (Quantity.Speed (PlayerRef.Relative PlayerRelation.You)) 4)
        Solving _ -> Nothing
        Chapters _ -> Nothing
        Visit -> Nothing
        Keyworded _ -> Nothing

-- | Both conditions, as one list.
also :: Condition.Type.Condition -> Maybe Condition.Type.Condition -> Condition.Type.Condition
also c more =
  let parts x = case x of
        Condition.Type.All xs -> xs
        _ -> [x]
   in maybe c (\x -> Condition.Type.All (parts c <> parts x)) more

-- | What a symbol's box makes of the permanent (CR 711.2a, CR 722.2b).
boxed :: Symbol -> [Static.Modification]
boxed s =
  let based (p, t) = Modification.SetBasePowerToughness SetBasePowerToughness.MkSetBasePowerToughness {SetBasePowerToughness.power = Just p, SetBasePowerToughness.toughness = Just t}
   in case s of
        Level _ _ (Just b) -> [based b]
        Station _ (Just b) -> [Modification.CardType ChangeMode.InAddition CardType.Creature, based b]
        _ -> []

-- | The station symbol a card's one box is beside (CR 722.2b), from its whole
-- text: the one its reminder text names, "It's an artifact creature at 4+", or
-- else the last.
creatureAt :: Text.Text -> Maybe Integer
creatureAt text =
  let number :: Text.Text -> Maybe Integer
      number t = case Text.span Char.isDigit t of
        (n, rest) | not (Text.null n), Text.isPrefixOf (Text.pack "+") rest -> Read.readMaybe (Text.unpack n)
        _ -> Nothing
      reminded = Text.drop 12 (snd (Text.Extra.breakOn (Text.pack "creature at ") text))
      symbols = Maybe.mapMaybe number (filter (Text.isInfixOf (Text.pack "+ | ")) (Text.lines text))
   in Monad.mplus (number reminded) (Maybe.listToMaybe (reverse symbols))

-- | What these abilities of a card with this text say its box is, beside the
-- symbol given.
boxOf :: Text.Text -> [StaticAbility.StaticAbility Static.Ability] -> Symbol -> Maybe Box
boxOf text changes s = case s of
  Station n _ | creatureAt text == Just n -> Maybe.listToMaybe $ do
    a <- changes
    Monad.guard (StaticAbility.affected a == source && StaticAbility.condition a == gate s)
    changed :| Modification.SetBasePowerToughness b : _ <- [StaticAbility.modifications a]
    box <- foldMap pure ((,) <$> SetBasePowerToughness.power b <*> SetBasePowerToughness.toughness b)
    Monad.guard (boxed (Station n (Just box)) == [changed, Modification.SetBasePowerToughness b])
    [box]
  _ -> Nothing

source :: Affected.Affected
source = Affected.Matching Filter.IsSource

-- | The events a symbol of a triggered ability stands for, if it is one.
events :: Symbol -> Maybe [TriggerCondition.TriggerCondition]
events s = case s of
  Chapters ns -> Just (fmap chapter ns)
  Visit -> Just [TriggerCondition.Visit]
  _ -> Nothing

-- | The event a chapter triggers on (CR 715.2b).
chapter :: Integer -> TriggerCondition.TriggerCondition
chapter n =
  TriggerCondition.CountersChange
    CounterTrigger.MkCounterTrigger
      { CounterTrigger.kind = Right (WhichCounters.OfKind CounterKind.Lore),
        CounterTrigger.motion = CounterMotion.Put PlayerRelation.AnyPlayer,
        CounterTrigger.holder = CounterHolder.Self,
        CounterTrigger.threshold = Just (Integer.toNaturalSaturating n),
        CounterTrigger.grouping = CounterGrouping.EachPermanent,
        CounterTrigger.frequency = TriggerFrequency.EveryTime,
        CounterTrigger.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)
      }

-- | A Class's level.
level :: Integer -> ClassLevel.ClassLevel
level = ClassLevel.MkClassLevel . Integer.toNaturalSaturating
