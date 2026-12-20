{-# LANGUAGE Safe #-}

module Parun.Types.StepOccurrence where

import qualified Numeric.Natural as Natural

-- | CR 500.9: one occurrence of a step, sampled as a duration began: the turn
-- it is in, and how many times that step had begun that turn
-- (Parun.Engine.Turn.phasesBegun), so an added step later in the same turn is
-- a later occurrence. The derived Ord compares `turn` first, which is the
-- order occurrences come in.
data StepOccurrence = MkStepOccurrence
  { turn :: Natural.Natural,
    begun :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
