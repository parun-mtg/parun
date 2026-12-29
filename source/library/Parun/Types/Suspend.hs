{-# LANGUAGE Safe #-}

module Parun.Types.Suspend where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.SuspendCounters as SuspendCounters

-- | The payload of Parun.Types.Keyword's Suspend arm: CR 702.62a's "Suspend
-- N--[cost]". PARAMETRIC in the keyword because `cost` names a Cost, which
-- can name a Keyword, and Keyword names THIS.
data Suspend keyword = MkSuspend
  { counters :: SuspendCounters.SuspendCounters,
    cost :: Cost.Cost keyword
  }
  deriving (Eq, Ord, Show)
