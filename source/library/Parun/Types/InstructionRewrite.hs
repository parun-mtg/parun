{-# LANGUAGE Safe #-}

module Parun.Types.InstructionRewrite where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CountersInstead as CountersInstead
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.Scaling as Scaling

-- | CR 614.1a: how a replacement rewrites a player's instruction to do something
-- some number of times (Parun.Types.PlayerInstruction).
data InstructionRewrite
  = -- | The instruction is resized but stays STANDING, so CR 616.2's next row rescales the result.
    Scaled Scaling.Scaling
  | -- | CR 614.6: an instruction to draw its count happens instead, its own event (CR 121.2a).
    DrawInstead
  | -- | CR 614.1a / 614.6: a d20 is rolled for each coin instead, 1-10 tails and 11-20 heads.
    RollD20Instead
  | -- | CR 614.1a: the row's controller performs this once, then the instruction as it stood.
    PerformFirst PlayerInstruction.PlayerInstruction
  | -- | CR 614.1a: the instruction stands at this count, whatever it was.
    SetTo Natural.Natural
  | -- | CR 614.1a / 614.6: the row's own source moves to the battlefield instead.
    ReturnSourceInstead
  | -- | CR 614.1a / 614.6: its performer may put that many counters on a permanent instead.
    PutCountersInstead CountersInstead.CountersInstead
  deriving (Eq, Ord, Show)
