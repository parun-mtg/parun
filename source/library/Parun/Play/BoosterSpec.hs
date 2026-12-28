{-# LANGUAGE Safe #-}

module Parun.Play.BoosterSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Play.Booster as Booster
import qualified Parun.Play.Generator as Generator
import qualified Parun.Spec as Spec
import qualified Parun.Types.Booster as Booster.Type
import qualified Parun.Types.BoosterLayout as BoosterLayout
import qualified Parun.Types.BoosterSheet as BoosterSheet
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Generator as Generator.Type
import qualified Parun.Types.Key as Key
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

-- | What these draws make, from this seed.
from :: Word.Word64 -> State.State Generator.Type.Generator a -> a
from n draws = State.evalState draws (Generator.fromKey (Generator.derive (Key.UnsafeKey (Seq.replicate 8 7)) n))

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Play.Booster" $ do
  let sheet balanced cards = BoosterSheet.MkBoosterSheet balanced (Map.singleton (Text.pack "XYZ") (Map.mapKeys Text.pack (Map.fromList cards)))
      set layouts sheets = Booster.Type.MkBooster Text.empty Text.empty layouts (Map.mapKeys Text.pack (Map.fromList sheets)) Map.empty
      layout n holding = BoosterLayout.MkBoosterLayout n (Map.mapKeys Text.pack (Map.fromList holding))
      number = Text.unpack . PrintingIdentity.number
      -- A number's first letter is its card's colour; "WU1" is both.
      coloured = Set.fromList . foldMap letter . number
      letter c = case c of
        'W' -> [Color.White]
        'U' -> [Color.Blue]
        'B' -> [Color.Black]
        'R' -> [Color.Red]
        'G' -> [Color.Green]
        _ -> []
      open n = from n . Booster.open coloured
      times :: Word.Word64 -> [Word.Word64]
      times n = [1 .. n]
      counted :: (Ord a) => [a] -> Map.Map a Int
      counted = Map.fromListWith (+) . fmap (\a -> (a, 1))

  Spec.it s "opens a layout drawn by its weight, with its number of each sheet's cards" $ do
    let booster = set (layout 1 [("a", 1), ("b", 2)] :| [layout 3 [("a", 3)]]) [("a", sheet False (fmap (\k -> ("a" <> show k, 1)) [1 :: Int .. 5])), ("b", sheet False (fmap (\k -> ("b" <> show k, 1)) [1 :: Int .. 5]))]
        shapes = counted (fmap (List.sort . fmap (take 1 . number) . (\n -> open n booster)) (times 4000))
    Spec.assertEqWith s "the two" (Map.keys shapes) [["a", "a", "a"], ["a", "b", "b"]]
    Spec.assertBool s (Foldable.all (\n -> n > 900 && n < 1100) (Map.lookup ["a", "b", "b"] shapes)) (show shapes)

  Spec.it s "draws a sheet's cards by their weights, never one twice" $ do
    let booster = set (layout 1 [("a", 2)] :| []) [("a", sheet False [("1", 1), ("2", 2), ("3", 5), ("4", 0)])]
        packs = fmap (fmap number . (\n -> open n booster)) (times 4000)
        firsts = counted (Maybe.mapMaybe Maybe.listToMaybe packs)
    Spec.assertBool s (Foldable.all (\pack -> Foldable.length (Set.fromList pack) == 2) packs) "two different"
    -- An eighth, a quarter and five eighths of 4000; none weighing nothing.
    Spec.assertEqWith s "which" (Map.keys firsts) ["1", "2", "3"]
    Spec.assertBool s (Foldable.and (Map.intersectionWith (\n expected -> abs (n - expected) < 120) firsts (Map.fromList [("1", 500), ("2", 1000), ("3", 2500)]))) (show firsts)

  Spec.it s "gives the same card from two sheets, and every card of a sheet with no more" $ do
    let same = sheet False [("1", 1), ("2", 1)]
        booster = set (layout 1 [("a", 2), ("b", 2)] :| []) [("a", same), ("b", same)]
    Spec.assertEq s (List.sort (fmap number (open 1 booster))) ["1", "1", "2", "2"]

  Spec.describe s "a balanced sheet" $ do
    -- Mostly white, with a gold card that stands for neither colour.
    let common = fmap (\k -> ("W" <> show k, 3)) [1 :: Int .. 6] <> [("U1", 1), ("B1", 1), ("R1", 1), ("G1", 1), ("UG1", 4), ("X1", 4)] :: [(String, Natural.Natural)]
        opened n cards = fmap (\k -> open k (set (layout 1 [("a", n)] :| []) [("a", sheet True cards)])) (times 60)
        colours = Set.fromList . fmap coloured
        balanced pack = Set.isSubsetOf (Set.fromList (fmap Set.singleton [minBound .. maxBound])) (colours pack)

    Spec.it s "always shows a card of each colour alone" $ do
      Spec.assertBool s (Foldable.all balanced (opened 6 common)) "balanced"
      Spec.assertBool s (Foldable.any (Foldable.any ((== 2) . Set.size . coloured)) (opened 6 common)) "gold cards still come"

    Spec.it s "is drawn once where fewer than five come from it" $
      Spec.assertEq s (Set.fromList (fmap Foldable.length (opened 4 common))) (Set.singleton 4)

    Spec.it s "ends with no card of some colour, a gold one or one weighing nothing no help" $
      Spec.assertEq s (fmap Foldable.length (opened 5 (("G1", 0) : filter ((/= "G1") . fst) common))) (replicate 60 5)

  Spec.it s "opens the same booster from the same seed, and others from others" $ do
    let booster = set (layout 1 [("a", 5)] :| []) [("a", sheet False (fmap (\k -> (show k, 1)) [1 :: Int .. 40]))]
    Spec.assertEqWith s "the same" (open 1 booster) (open 1 booster)
    Spec.assertBool s (Set.size (Set.fromList (fmap (\n -> open n booster) (times 20))) > 15) "others"
    Spec.assertEqWith s "one after another" (Set.size (Set.fromList (from 1 (Monad.replicateM 6 (Booster.open coloured booster))))) 6
