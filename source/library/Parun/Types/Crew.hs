{-# LANGUAGE Safe #-}

module Parun.Types.Crew where

import qualified Numeric.Natural as Natural

-- | CR 702.122a's "Crew N". timesEachTurn is CR 602.5b's "Activate only ..."
-- rider printed after it; Nothing prints none.
data Crew = MkCrew
  { power :: Natural.Natural,
    timesEachTurn :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
