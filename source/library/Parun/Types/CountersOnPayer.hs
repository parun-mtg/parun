{-# LANGUAGE Safe #-}

module Parun.Types.CountersOnPayer where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind

-- | This many counters of one kind, given to the paying player (CR 118.1, CR 122.1).
data CountersOnPayer = MkCountersOnPayer
  { kind :: PlayerCounterKind.PlayerCounterKind,
    count :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
