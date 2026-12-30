{-# LANGUAGE Safe #-}

module Parun.Types.NextDamageOutcome where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Rounding as Rounding

-- | What a "the next time a source of your choice would deal damage" effect does
-- to that one instance of damage.
data NextDamageOutcome
  = -- | CR 615.8: the instance is prevented.
    Prevented
  | -- | CR 615.8: all but this much of the instance is prevented.
    PreventedAllBut Natural.Natural
  | -- | CR 615.8 / 107.1a: half the instance is prevented, rounded as printed.
    PreventedHalf Rounding.Rounding
  | -- | CR 614.1a: the instance still happens, and its source's controller is dealt as much.
    AlsoToSourceController
  | -- | CR 614.1a: the instance is dealt this many times over instead.
    Multiplied Natural.Natural
  deriving (Eq, Ord, Show)
