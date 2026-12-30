{-# LANGUAGE Safe #-}

module Parun.Types.Activations where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Claim as Claim
import qualified Parun.Types.CounterClaim as CounterClaim
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.NeededAt as NeededAt
import qualified Parun.Types.ObjectId as ObjectId

-- | What a payment could get out of ONE mana ability: how many times it could
-- activate it right now, and what each of those activations spends.
--
-- CR 118.3 and CR 118.10 are why the resources ride along with the count: two
-- sources whose costs each sacrifice a creature both answer 1 beside one
-- creature. They are ONE activation's, unscaled, whatever the count.
data Activations = MkActivations
  { -- | CR 118.3: how many times in a row this player could pay the cost.
    times :: Natural.Natural,
    -- | What one activation spends out of a pool of objects, on whichever Parun.Types.ClaimAxis.
    claims :: [Claim.Claim],
    -- | CR 119.4: the life one activation pays.
    life :: Natural.Natural,
    -- | CR 119.3: the life the ability's own effects take from its player per activation.
    harms :: Natural.Natural,
    -- | CR 107.14: the energy one activation pays.
    energy :: Natural.Natural,
    -- | CR 118.3: the counters one activation removes.
    takes :: [CounterClaim.CounterClaim Keyword.Keyword],
    -- | CR 601.2f / 602.2b: every total one activation's mana part could come to (CR 118.7e).
    charges :: [ManaCost.ManaCost],
    -- | CR 601.2f: the same under a reduction of only a turn's nth activation; empty if no change.
    chargesNext :: [ManaCost.ManaCost],
    -- | CR 107.3a: the counters it takes off its source at the X announced; 0 for a fixed number.
    counters :: Natural.Natural,
    -- | CR 118.3: the counters its source has for all activations to share; 0 if `counters` is.
    carried :: Natural.Natural,
    -- | CR 118.3: a part can't be paid once the source has left; False if the cost itself moves it.
    rooted :: Bool,
    -- | CR 107.6: whether the cost untaps the source.
    untaps :: Bool,
    -- | CR 118.3: `times`, were every permanent its cost taps or untaps turned back after each.
    turned :: Natural.Natural,
    -- | The permanents these totals need that another mana ability could take, and until when.
    needs :: Set.Set (ObjectId.ObjectId, NeededAt.NeededAt)
  }
  deriving (Eq, Ord, Show)
