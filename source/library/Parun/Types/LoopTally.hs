{-# LANGUAGE Safe #-}

module Parun.Types.LoopTally where

import qualified Data.Map.Strict as Map
import qualified Numeric.Natural as Natural
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 104.4b: how long the game has run by itself since a question that
-- restarts this tally, in the ways it can repeat with nobody deciding anything.
data LoopTally = MkLoopTally
  { -- | How far along a chain each stack object is, one past the one that led to it; absent is 0.
    links :: !(Map.Map ObjectId.ObjectId Natural.Natural),
    -- | The link of the object that last began resolving in this step, or zero.
    current :: !Natural.Natural,
    -- | The highest link any object has had.
    longest :: !Natural.Natural,
    -- | How many times each phase or step has begun, for loops through turns or CR 514.3a cleanups.
    steps :: !(Map.Map Phase.Phase Natural.Natural),
    -- | State-based passes or process runs in a row, a count per check under way, innermost first.
    passes :: ![Natural.Natural],
    -- | CR 801.16: nextTimestamp as a measure last got halfway to its limit, for loopInvolvement.
    halfway :: !Timestamp.Timestamp
  }
  deriving (Eq, Ord, Show)

-- | A tally just restarted.
empty :: LoopTally
empty =
  MkLoopTally
    { links = Map.empty,
      current = 0,
      longest = 0,
      steps = Map.empty,
      passes = [],
      halfway = Timestamp.MkTimestamp 0
    }
