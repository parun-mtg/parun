{-# LANGUAGE Safe #-}

module Parun.Types.OptionalCostSource where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Keyword as Keyword

-- | CR 601.2b: which optional additional cost (Parun.Types.OptionalCost) a
-- spell's caster is asked about.
data OptionalCostSource
  = -- | The cost a keyword ability offers (CR 702.33a, 702.157a).
    OfKeyword Keyword.Keyword
  | -- | The face's printed one at this index into CastingCosts.optionalCosts (CR 118.8b).
    Printed Natural.Natural
  deriving (Eq, Ord, Show)
