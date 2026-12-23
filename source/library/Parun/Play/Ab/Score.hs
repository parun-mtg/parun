{-# LANGUAGE Safe #-}

-- | What `parun ab`'s deals say of a change: a deal counts only if the change
-- won it, or lost it, in both seats, and a sequential probability ratio test
-- over those that count says when to stop.
module Parun.Play.Ab.Score where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Command as Command
import qualified Parun.Types.AbCount as AbCount
import qualified Parun.Types.AbDeal as AbDeal
import qualified Parun.Types.AbEnding as AbEnding
import qualified Parun.Types.AbVerdict as AbVerdict
import qualified Parun.Types.SequentialTest as SequentialTest

-- | The deals by how the change did in them. One with a failed game counts as
-- nothing else, whatever its other game did.
count :: [AbDeal.AbDeal] -> AbCount.AbCount
count = Foldable.foldl' counting AbCount.MkAbCount {AbCount.won = 0, AbCount.lost = 0, AbCount.split = 0, AbCount.failed = 0}

counting :: AbCount.AbCount -> AbDeal.AbDeal -> AbCount.AbCount
counting counted deal =
  let one = Command.idOf 1
      two = Command.idOf 2
   in case (AbDeal.inOne deal, AbDeal.inTwo deal) of
        (AbEnding.Failed _, _) -> counted {AbCount.failed = AbCount.failed counted + 1}
        (_, AbEnding.Failed _) -> counted {AbCount.failed = AbCount.failed counted + 1}
        (AbEnding.Won a _, AbEnding.Won b _)
          | a == one && b == two -> counted {AbCount.won = AbCount.won counted + 1}
          | a == two && b == one -> counted {AbCount.lost = AbCount.lost counted + 1}
        _ -> counted {AbCount.split = AbCount.split counted + 1}

-- | The log likelihood ratio of the change winning the test's share of the
-- deals that count, against its winning half.
evidence :: SequentialTest.SequentialTest -> AbCount.AbCount -> Double
evidence test counted =
  let p = SequentialTest.share test
   in Natural.toDouble (AbCount.won counted) * log (p / 0.5) + Natural.toDouble (AbCount.lost counted) * log ((1 - p) / 0.5)

-- | The evidence at or below which the test says "not better", and at or above
-- which it says "better".
bounds :: SequentialTest.SequentialTest -> (Double, Double)
bounds test =
  let a = SequentialTest.alpha test
      b = SequentialTest.beta test
   in (log (b / (1 - a)), log ((1 - b) / a))

-- | What the test says of the deals so far; Nothing to play on.
verdict :: SequentialTest.SequentialTest -> AbCount.AbCount -> Maybe AbVerdict.AbVerdict
verdict test counted
  | evidence test counted >= snd (bounds test) = Just AbVerdict.Better
  | evidence test counted <= fst (bounds test) = Just AbVerdict.NotBetter
  | otherwise = Nothing

-- | Plays batches, numbered from 0, in groups of up to `jobs`, the test looking
-- after each group, until it stops or `most` are played: the verdict, the
-- batches played and their deals.
sequentially :: (Monad m) => SequentialTest.SequentialTest -> Natural.Type.Natural -> Natural.Type.Natural -> ([Natural.Type.Natural] -> m [AbDeal.AbDeal]) -> m (AbVerdict.AbVerdict, Natural.Type.Natural, [AbDeal.AbDeal])
sequentially test jobs most play =
  let go next played
        | next >= most = pure (AbVerdict.Undecided, next, played)
        | otherwise = do
            let after = min most (next + max 1 jobs)
            new <- play (takeWhile (< after) (iterate (+ 1) next))
            let deals = played <> new
            case verdict test (count deals) of
              Just said -> pure (said, after, deals)
              Nothing -> go after deals
   in go 0 []

-- | The two-sided exact sign test's p: how likely a split of the deals that
-- count at least this uneven is, if each is as likely won as lost.
signTest :: AbCount.AbCount -> Rational
signTest counted =
  let n = AbCount.won counted + AbCount.lost counted
      k = max (AbCount.won counted) (AbCount.lost counted)
      -- The binomial coefficients of n, from n choose 0.
      row = scanl (\c i -> div (c * (n - i)) (i + 1)) 1 (takeWhile (< n) (iterate (+ 1) 0))
   in min 1 (2 * toRational (Foldable.sum (List.genericDrop k row)) / 2 ^ n)
