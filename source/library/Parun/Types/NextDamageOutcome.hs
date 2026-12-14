{-# LANGUAGE Safe #-}

module Parun.Types.NextDamageOutcome where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Rounding as Rounding

-- | What a "the next time a source of your choice would deal damage" effect does
-- to that one instance of damage.
data NextDamageOutcome
  = -- | CR 615.8: the instance is prevented (Deflecting Palm).
    Prevented
  | -- | CR 615.8: all but this much of the instance is prevented (Forcefield).
    PreventedAllBut Natural.Natural
  | -- | CR 615.8 / 107.1a: half the instance is prevented, rounded as printed (Dark Sphere).
    PreventedHalf Rounding.Rounding
  | -- | CR 614.1a: the instance still happens, and the effect's source deals that
    -- much to the damage source's controller as well (Eye for an Eye).
    AlsoToSourceController
  | -- | CR 614.1a: the instance is dealt this many times over instead (Impulsive Maneuvers' "double").
    Multiplied Natural.Natural
  deriving (Eq, Ord, Show)
