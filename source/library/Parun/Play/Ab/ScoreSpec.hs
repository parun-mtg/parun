{-# LANGUAGE Safe #-}

module Parun.Play.Ab.ScoreSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Play.Ab.Score as Score
import qualified Parun.Play.Command as Command
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbCount as AbCount
import qualified Parun.Types.AbDeal as AbDeal
import qualified Parun.Types.AbEnding as AbEnding
import qualified Parun.Types.AbPairing as AbPairing
import qualified Parun.Types.AbVerdict as AbVerdict
import qualified Parun.Types.SequentialTest as SequentialTest

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Play.Ab.Score" $ do
  let test = SequentialTest.standard
      counted won lost = AbCount.MkAbCount {AbCount.won = won, AbCount.lost = lost, AbCount.split = 0, AbCount.failed = 0}

  Spec.describe s "count" $ do
    Spec.it s "counts a deal only if the change won it, or lost it, in both seats" $
      Spec.assertEq
        s
        (fmap (Score.count . pure) [deal (seat 1) (seat 2), deal (seat 2) (seat 1), deal (seat 1) (seat 1), deal (seat 2) (seat 2)])
        [counted 1 0, counted 0 1, (counted 0 0) {AbCount.split = 1}, (counted 0 0) {AbCount.split = 1}]
    Spec.it s "splits a deal with a drawn game" $
      Spec.assertEq s (Score.count [deal (seat 1) (AbEnding.Drawn 50), deal (AbEnding.Drawn 50) (seat 1), deal (AbEnding.Drawn 50) (AbEnding.Drawn 50)]) (counted 0 0) {AbCount.split = 3}
    Spec.it s "leaves out a deal with a failed game, as no draw and no loss, whatever its other game did" $
      Spec.assertEq s (Score.count [deal (seat 1) broken, deal broken (seat 2), deal broken (AbEnding.Drawn 50), deal broken broken]) (counted 0 0) {AbCount.failed = 4}

  Spec.describe s "verdict" $ do
    Spec.it s "gives the verdicts #9340 records of rounds 3 and 4" $
      Spec.assertEq
        s
        (fmap (Score.verdict test . uncurry counted) [(54, 40), (6, 10), (39, 35), (1, 15), (21, 21), (13, 0), (20, 3), (9, 14), (15, 17), (18, 20)])
        [Nothing, Just AbVerdict.NotBetter, Just AbVerdict.NotBetter, Just AbVerdict.NotBetter, Just AbVerdict.NotBetter, Just AbVerdict.Better, Just AbVerdict.Better, Just AbVerdict.NotBetter, Just AbVerdict.NotBetter, Just AbVerdict.NotBetter]
    Spec.it s "stops at the ninth straight win and the sixth straight loss, not before" $
      Spec.assertEq s (fmap (Score.verdict test . uncurry counted) [(0, 0), (8, 0), (9, 0), (0, 5), (0, 6)]) [Nothing, Nothing, Just AbVerdict.Better, Nothing, Just AbVerdict.NotBetter]
    Spec.it s "bounds each side by its own chance of error" $
      Spec.assertEq
        s
        (fmap (\t -> fmap (Score.verdict t . uncurry counted) [(9, 0), (0, 6)]) [test {SequentialTest.alpha = 0.01}, test {SequentialTest.beta = 0.01}, test {SequentialTest.share = 0.6}])
        [[Nothing, Just AbVerdict.NotBetter], [Just AbVerdict.Better, Nothing], [Nothing, Nothing]]
    Spec.it s "reads neither the split deals nor the failed ones" $
      Spec.assertEq s (Score.verdict test (counted 8 0) {AbCount.split = 90, AbCount.failed = 90}) Nothing

  Spec.describe s "sequentially" $ do
    Spec.it s "stops at the batch that settles a fixed sequence" $ do
      Spec.assertEqWith s "wins" (played 1 15 (replicate 20 "ww")) (AbVerdict.Better, 5, 10, [[0], [1], [2], [3], [4]])
      Spec.assertEqWith s "losses" (played 1 15 (replicate 20 "ll")) (AbVerdict.NotBetter, 3, 6, [[0], [1], [2]])
      Spec.assertEqWith s "a loss early on" (played 1 15 ("ll" : replicate 20 "ww")) (AbVerdict.Better, 7, 14, [[0], [1], [2], [3], [4], [5], [6]])
    Spec.it s "gives up undecided at the most batches, no batch past them played" $ do
      Spec.assertEqWith s "splits" (played 1 4 (replicate 20 "ss")) (AbVerdict.Undecided, 4, 8, [[0], [1], [2], [3]])
      Spec.assertEqWith s "a last group cut short" (played 3 4 (replicate 20 "ss")) (AbVerdict.Undecided, 4, 8, [[0, 1, 2], [3]])
    Spec.it s "looks at the last batch before giving up" $
      Spec.assertEq s (played 1 5 (replicate 20 "ww")) (AbVerdict.Better, 5, 10, [[0], [1], [2], [3], [4]])
    Spec.it s "looks only after each group, playing on to its end" $
      Spec.assertEq s (played 4 15 (replicate 20 "ww")) (AbVerdict.Better, 8, 16, [[0, 1, 2, 3], [4, 5, 6, 7]])
    Spec.it s "does not look inside a group, whose first batch alone would stop it" $
      Spec.assertEq s (played 2 4 ["llllll", "wwwww", "wwwww", "wwwww"]) (AbVerdict.Undecided, 4, 21, [[0, 1], [2, 3]])

  Spec.describe s "signTest"
    . Spec.it s "gives the p #9340 records of round 2, 1 for an even split or none"
    $ Spec.assertEq
      s
      (fmap (\(won, lost) -> round (1000 * Score.signTest (counted won lost))) [(28, 24), (31, 22), (22, 31), (6, 0), (5, 5), (0, 0)])
      ([678, 272, 272, 31, 1000, 1000] :: [Integer])

-- A deal's two endings, the change in seat 1 and then in seat 2.
deal :: AbEnding.AbEnding -> AbEnding.AbEnding -> AbDeal.AbDeal
deal one two = AbDeal.MkAbDeal {AbDeal.pairing = AbPairing.MkAbPairing {AbPairing.one = "a.txt", AbPairing.two = "b.txt"}, AbDeal.number = 0, AbDeal.inOne = one, AbDeal.inTwo = two}

seat :: Natural.Natural -> AbEnding.AbEnding
seat n = AbEnding.Won (Command.idOf n) 9

broken :: AbEnding.AbEnding
broken = AbEnding.Failed (Text.pack "end of input")

-- The verdict, batches, how many deals, and the groups asked for, of batches
-- whose deals are each won, lost or split by letter.
played :: Natural.Natural -> Natural.Natural -> [String] -> (AbVerdict.AbVerdict, Natural.Natural, Int, [[Natural.Natural]])
played jobs most batches =
  let letter c = case c of
        'w' -> deal (seat 1) (seat 2)
        'l' -> deal (seat 2) (seat 1)
        _ -> deal (seat 1) (seat 1)
      dealt :: [(Natural.Natural, [AbDeal.AbDeal])]
      dealt = zip [0 ..] (fmap (fmap letter) batches)
      play :: [Natural.Natural] -> State.StateT [[Natural.Natural]] Identity.Identity [AbDeal.AbDeal]
      play group = do
        State.modify' (<> [group])
        pure (Foldable.concatMap (\n -> Foldable.concat (lookup n dealt)) group)
      ((verdict, count, deals), groups) = Identity.runIdentity (State.runStateT (Score.sequentially SequentialTest.standard jobs most play) [])
   in (verdict, count, Foldable.length deals, groups)
