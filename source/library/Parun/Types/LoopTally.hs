{-# LANGUAGE Safe #-}

module Parun.Types.LoopTally where

import qualified Data.Map.Strict as Map
import qualified Numeric.Natural as Natural
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 104.4b: how long the game has run by itself since a question that
-- restarts this tally, in the three ways it can repeat with nobody deciding
-- anything. Parun.Engine.LoopTally writes and measures it.
data LoopTally = MkLoopTally
  { -- | How far along a chain each object on the stack is: one link past the
    -- object whose resolution led to it. An object absent is at zero.
    links :: !(Map.Map ObjectId.ObjectId Natural.Natural),
    -- | The link of the object that last began resolving in this step, or zero.
    current :: !Natural.Natural,
    -- | The highest link any object has had.
    longest :: !Natural.Natural,
    -- | How many times each phase or step has begun, for a loop that runs
    -- through turns, extra phases or repeated cleanup steps (CR 514.3a).
    steps :: !(Map.Map Phase.Phase Natural.Natural),
    -- | The state-based action passes in a row, or the runs of a repeated
    -- process, one count per check or process under way, the innermost first.
    passes :: ![Natural.Natural],
    -- | CR 801.16: nextTimestamp as a measure last got halfway to its limit,
    -- which GameState.loopInvolvement's stamps are compared with.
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
