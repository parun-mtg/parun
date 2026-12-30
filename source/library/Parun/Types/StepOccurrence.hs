{-# LANGUAGE Safe #-}

module Parun.Types.StepOccurrence where

import qualified Numeric.Natural as Natural

-- | CR 500.9: one occurrence of a step: its turn, and how many times the step
-- had begun that turn, so an added step is a later occurrence. `turn` comes
-- first because the derived Ord is the order occurrences come in.
data StepOccurrence = MkStepOccurrence
  { turn :: Natural.Natural,
    begun :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
