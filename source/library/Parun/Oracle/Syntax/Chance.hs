{-# LANGUAGE Safe #-}

-- What chance decides as a spell or ability resolves: clashes (CR 701.30), coins
-- (CR 705) and dice (CR 706), and what is then asked of how they came out.
module Parun.Oracle.Syntax.Chance where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Clash as Clash
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Count as Count
import qualified Parun.Types.DiceReading as DiceReading
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FlipCoin as FlipCoin
import qualified Parun.Types.FlipCount as FlipCount
import qualified Parun.Types.FlipStop as FlipStop
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RollDie as RollDie
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName

type Grammar = Reference.Grammar

-- | The slots what comes of chance is held in, which no words name.
wonSlot, flipSlot, winsSlot, resultSlot, otherSlot :: SlotName.SlotName
wonSlot = SlotName.MkSlotName (Text.pack "won")
flipSlot = SlotName.MkSlotName (Text.pack "flip")
winsSlot = SlotName.MkSlotName (Text.pack "wins")
resultSlot = SlotName.MkSlotName (Text.pack "result")
otherSlot = SlotName.MkSlotName (Text.pack "other")

-- | "Clash with an opponent", "flip a coin", "roll a d20", after which what came
-- of it may be asked, given how a number is said.
taken :: (Eq card, Eq ability) => Grammar Quantity.Quantity -> Grammar (Effect.Effect card ability)
taken amount =
  let clash = Effect.Clash Clash.MkClash {Clash.slot = wonSlot, Clash.opponent = Nothing, Clash.winner = Nothing, Clash.winningCard = Nothing, Clash.with = Nothing}
      coin = Effect.FlipCoin FlipCoin.MkFlipCoin {FlipCoin.count = FlipCoin.defaultCount, FlipCoin.reading = FlipCoin.defaultReading, FlipCoin.slot = flipSlot, FlipCoin.misses = Nothing, FlipCoin.flipper = FlipCoin.defaultFlipper, FlipCoin.each = Nothing}
      tossed count = Effect.FlipCoin FlipCoin.MkFlipCoin {FlipCoin.count = count, FlipCoin.reading = FlipCoin.defaultReading, FlipCoin.slot = winsSlot, FlipCoin.misses = Nothing, FlipCoin.flipper = FlipCoin.defaultFlipper, FlipCoin.each = Nothing}
      rolled n = RollDie.MkRollDie {RollDie.sides = Integer.toNaturalSaturating n, RollDie.count = RollDie.defaultCount, RollDie.keep = Nothing, RollDie.modifier = Nothing, RollDie.reading = RollDie.defaultReading, RollDie.slot = resultSlot, RollDie.other = Nothing, RollDie.roller = RollDie.defaultRoller, RollDie.extreme = Nothing, RollDie.store = Nothing, RollDie.emptying = False, RollDie.natural = Nothing}
      chosen n = (rolled n) {RollDie.count = Quantity.Literal 2, RollDie.reading = DiceReading.ChooseOne, RollDie.other = Just otherSlot}
      pair n = (rolled n) {RollDie.count = Quantity.Literal 2, RollDie.reading = DiceReading.Both, RollDie.other = Just otherSlot}
      highest n = (rolled n) {RollDie.count = Quantity.Count (Count.MkCount (Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.AnyPlayer)) (Filter.IsAttackedBy (Filter.And [])) Aggregation.Members), RollDie.keep = Just 1}
      sides e = case e of
        Effect.RollDie r -> Just (toInteger (RollDie.sides r))
        _ -> Nothing
      cardinals ns = Grammar.spelled (fmap (\n -> (Prose.cardinal n, n)) ns)
      -- CR 706.1a.
      sided = Grammar.choice [Grammar.before "d" Grammar.digits, Scope.rarely (Grammar.after (Grammar.spelled (fmap (\n -> (Prose.cardinal n, n)) [4 .. 20])) "-sided die")]
      fallen e s = case e of
        Effect.Clash c -> s {Scope.chance = Just (Scope.Clash (Clash.slot c))}
        Effect.FlipCoin f -> s {Scope.chance = Just ((if FlipCoin.count f == FlipCoin.defaultCount then Scope.Coin else Scope.Coins) (FlipCoin.slot f))}
        Effect.RollDie r | RollDie.reading r == DiceReading.Different -> s {Scope.chance = Just (Scope.Different (RollDie.slot r))}
        Effect.RollDie r -> case RollDie.other r of
          Nothing -> s {Scope.chance = Just (Scope.Die (RollDie.slot r)), Scope.much = Just (Quantity.InSlot (RollDie.slot r))}
          Just other -> s {Scope.chance = Just ((if RollDie.reading r == DiceReading.Both then Scope.Pair else Scope.Dice) (RollDie.slot r) other)}
        _ -> s
   in Reference.noting fallen $
        Grammar.choice
          [ Grammar.exactly "clash with an opponent" clash,
            Grammar.exactly "flip a coin" coin,
            Grammar.exactly "flip a coin until you lose a flip" (tossed (FlipCount.UntilLoss FlipStop.AtLoss)),
            Grammar.embed
              (tossed . FlipCount.Coins . Quantity.Literal)
              (\e -> case e of Effect.FlipCoin f | FlipCount.Coins (Quantity.Literal n) <- FlipCoin.count f -> Just n; _ -> Nothing)
              (Grammar.before "flip " (Grammar.after (Grammar.spelled (fmap (\n -> (Prose.cardinal n, n)) [2 .. 20])) " coins")),
            Grammar.embed (Effect.RollDie . rolled) sides (Grammar.before "roll a " sided),
            -- CR 706.2.
            Grammar.embed
              (\(n, q) -> Effect.RollDie (rolled n) {RollDie.modifier = Just q})
              (\e -> case e of Effect.RollDie r -> fmap ((,) (toInteger (RollDie.sides r))) (RollDie.modifier r); _ -> Nothing)
              (Grammar.mentioning " and add " (Grammar.before "roll a " (Grammar.both sided (Grammar.before " and add " amount)))),
            -- CR 706.6.
            Grammar.embed (Effect.RollDie . highest) sides (Grammar.before "roll a " (Grammar.after sided " for each player being attacked and ignore all but the highest roll")),
            Grammar.embed (Effect.RollDie . chosen) sides (Grammar.before "roll two d" (Grammar.after Grammar.digits " and choose one result")),
            Grammar.embed (Effect.RollDie . pair) sides (Grammar.before "roll two " (Grammar.after (Grammar.spelled (fmap (\n -> (Prose.cardinal n, n)) [4 .. 20])) "-sided dice")),
            -- Read only by what is done for each different result.
            Grammar.mentioning "for each different result" $
              Grammar.embed
                (\(n, k) -> Effect.RollDie (rolled k) {RollDie.count = Quantity.Literal n, RollDie.reading = DiceReading.Different})
                (\e -> case e of Effect.RollDie r | Quantity.Literal n <- RollDie.count r -> Just (n, toInteger (RollDie.sides r)); _ -> Nothing)
                (Grammar.before "roll " (Grammar.both (Grammar.after (cardinals [2 .. 20]) " ") (Grammar.after (cardinals [4 .. 20]) "-sided dice")))
          ]

-- | A grammar for what may be asked of how chance came out.
over :: (Scope.Chance -> [Grammar a]) -> Grammar a
over asked =
  let among s = Grammar.choice (foldMap asked (Scope.chance s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (among s) s t, Grammar.render = \s a -> Grammar.render (among s) s a}

compares :: SlotName.SlotName -> Comparison.Comparison -> Integer -> Condition.Condition
compares slot comparison n = Condition.Compares (Compares.MkCompares (Quantity.InSlot slot) comparison (Quantity.Literal n))

-- | "You win the flip", "the result is 3 or less", after "if".
outcome :: Grammar Condition.Condition
outcome =
  let compared slot comparison =
        Grammar.embed
          (compares slot comparison)
          (\c -> case c of Condition.Compares (Compares.MkCompares _ _ (Quantity.Literal n)) -> Just n; _ -> Nothing)
      asked chance = case chance of
        Scope.Clash slot -> [Grammar.exactly "you win" (compares slot Comparison.Exactly 1)]
        Scope.Coin slot ->
          [ Grammar.exactly "you win the flip" (compares slot Comparison.Exactly 1),
            Grammar.exactly "you lose the flip" (compares slot Comparison.Exactly 0)
          ]
        Scope.Die slot ->
          [ compared slot Comparison.AtMost (Grammar.before "the result is " (Grammar.after Grammar.digits " or less")),
            compared slot Comparison.AtLeast (Grammar.before "the result is " (Grammar.after Grammar.digits " or greater"))
          ]
        Scope.Coins _ -> []
        Scope.Dice _ _ -> []
        Scope.Pair _ _ -> []
        Scope.Different _ -> []
   in over asked

-- | "A 5 or higher", "a 3 or lower", "a 1", after "on" (CR 706.2).
landing :: Grammar Condition.Condition
landing =
  let asked chance = case chance of
        Scope.Die slot ->
          [ one slot Comparison.AtLeast (Grammar.after Grammar.digits " or higher"),
            one slot Comparison.AtMost (Grammar.after Grammar.digits " or lower"),
            one slot Comparison.Exactly Grammar.digits
          ]
        _ -> []
      one slot comparison g = Grammar.embed (compares slot comparison) (\c -> case c of Condition.Compares (Compares.MkCompares _ _ (Quantity.Literal n)) -> Just n; _ -> Nothing) (Grammar.before "a " g)
   in over asked

-- | "The result": a number rolled (CR 706.2).
result :: Grammar Quantity.Quantity
result =
  let asked chance = case chance of
        Scope.Die slot -> [Grammar.exactly "the result" (Quantity.InSlot slot)]
        Scope.Dice slot other -> [Grammar.exactly "that result" (Quantity.InSlot slot), Grammar.exactly "the other result" (Quantity.InSlot other)]
        _ -> []
   in over asked

-- | "Those results", of two dice rolled together (CR 706.4).
results :: Grammar (Quantity.Quantity, Quantity.Quantity)
results =
  let asked chance = case chance of
        Scope.Pair slot other -> [Grammar.exactly "those results" (Quantity.InSlot slot, Quantity.InSlot other)]
        _ -> []
   in over asked

-- | "Flip you win", "flip you won", "different result", after "for each" (CR
-- 705.2, CR 706.4).
wins :: Grammar Quantity.Quantity
wins =
  let asked chance = case chance of
        Scope.Coins slot -> fmap (\literal -> Grammar.exactly literal (Quantity.InSlot slot)) ["flip you win", "flip you won"]
        Scope.Different slot -> [Grammar.exactly "different result" (Quantity.InSlot slot)]
        _ -> []
   in over asked

-- | "10\821219 | ", "20 | ": the results a line of a table is for (CR 706.3a).
row :: Grammar Condition.Condition
row =
  let asked chance = case chance of
        Scope.Die slot ->
          [ Grammar.embed
              (\(least, most) -> Condition.All [compares slot Comparison.AtLeast least, compares slot Comparison.AtMost most])
              between
              (Grammar.both (Grammar.partial (Just . fst) (\n -> Just (n, ())) (Grammar.both Grammar.digits (Grammar.choice [Grammar.word "\8212", Scope.rarely (Grammar.word "-")]))) (Grammar.after Grammar.digits " | ")),
            exact slot Comparison.Exactly Grammar.digits,
            -- No die rolls more than its sides.
            Reference.laxly (exact slot Comparison.AtLeast Grammar.digits),
            Reference.laxly (Grammar.partial (\n -> Just (Condition.All [compares slot Comparison.AtLeast n, compares slot Comparison.AtMost n])) (const Nothing) (Grammar.after Grammar.digits " | ")),
            exact slot Comparison.AtLeast (Grammar.after Grammar.digits "+")
          ]
        _ -> []
      exact slot comparison g =
        Grammar.embed
          (compares slot comparison)
          (\c -> case c of Condition.Compares (Compares.MkCompares _ _ (Quantity.Literal n)) -> Just n; _ -> Nothing)
          (Grammar.after g " | ")
      between c = case c of
        Condition.All [a, b] -> (,) <$> bound a <*> bound b
        _ -> Nothing
      bound c = case c of
        Condition.Compares (Compares.MkCompares _ _ (Quantity.Literal n)) -> Just n
        _ -> Nothing
   in over asked

-- | Whether a passage is a line of the table of results of the roll before it (CR
-- 706.3a), and not a station symbol (CR 722.2), which looks like one.
tabled :: Text.Text -> Text.Text -> Bool
tabled before t =
  let (range, rest) = Text.breakOn (Text.pack " | ") t
   in Text.isInfixOf (Text.pack "roll ") before && not (Text.null rest || Text.null range) && Text.all (\c -> Char.isDigit c || Foldable.elem c "\8212-+") range

-- | A roll whose table (CR 706.3a) is printed after "activate only ...", which is
-- of the whole ability: that sentence is read as though it came last.
interrupted :: Grammar a -> Grammar a
interrupted g =
  let -- Where a sentence ends and a table follows, its last character that between.
      starts t = do
        stop@(_ NonEmpty.:| gap) <- ['.' NonEmpty.:| "\n", '.' NonEmpty.:| " "]
        (before, after) <- Text.Extra.breakOnAll stop t
        let table = Text.drop (NonEmpty.length stop) after
        Monad.guard (tabled (Text.pack "roll ") table)
        [(before, Text.pack gap, table)]
      lastly t = do
        (before, gap, table) <- Maybe.listToMaybe (starts t)
        let (start, said) = Text.breakOn (Text.pack " activate only ") before
        Monad.guard (not (Text.null said) && Text.isSuffixOf (Text.pack ".") start)
        Just (Text.dropEnd 1 start <> Text.pack "." <> gap <> table <> said <> Text.pack ".")
      firstly t = do
        (start, gap, table) <- Maybe.listToMaybe (starts t)
        let (rows, said) = Text.breakOnEnd (Text.pack " Activate only ") table
        Monad.guard (not (Text.null rows))
        Just (start <> Text.pack ". Activate only " <> Text.dropEnd 1 said <> Text.pack "." <> gap <> Text.dropEnd (Text.length (Text.pack " Activate only ")) rows)
   in g
        { Grammar.parse = \s t -> Grammar.parse g s (Maybe.fromMaybe t (lastly t)),
          Grammar.render = \s a -> let ways = Grammar.render g s a in ways <> Maybe.mapMaybe (\(t, after) -> fmap (flip (,) after) (firstly t)) ways
        }

-- | The text with a hyphen for the dash in each range of results.
hyphenated :: Text.Text -> Text.Text
hyphenated =
  let line t =
        let (range, rest) = Text.breakOn (Text.pack " | ") t
         in if tabled (Text.pack "roll ") t then Text.replace (Text.pack "\8212") (Text.pack "-") range <> rest else t
   in Text.intercalate (Text.pack "\n") . fmap line . Text.lines
