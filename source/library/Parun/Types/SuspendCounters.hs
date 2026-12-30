{-# LANGUAGE Safe #-}

module Parun.Types.SuspendCounters where

import qualified Numeric.Natural as Natural

-- | CR 702.62a: how many time counters the special action exiles the card with.
data SuspendCounters
  = -- | CR 702.62a: the printed numeral.
    Literal Natural.Natural
  | -- | CR 107.3d: the cost's own X, and the least the card allows it (1 for "X can't be 0").
    Variable Natural.Natural
  deriving (Eq, Ord, Show)

-- | The least X CR 107.3d's announcement may choose; zero for a numeral, which declares no X.
leastX :: SuspendCounters -> Natural.Natural
leastX counters = case counters of
  Literal _ -> 0
  Variable n -> n
