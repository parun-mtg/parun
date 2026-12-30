{-# LANGUAGE Safe #-}

module Parun.Types.Suspend where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.SuspendCounters as SuspendCounters

-- | CR 702.62a: "Suspend N--[cost]".
data Suspend keyword = MkSuspend
  { counters :: SuspendCounters.SuspendCounters,
    cost :: Cost.Cost keyword
  }
  deriving (Eq, Ord, Show)
