{-# LANGUAGE Safe #-}

module Parun.Types.Suspend where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.SuspendCounters as SuspendCounters

-- | CR 702.62a: "Suspend N--[cost]".
data Suspend keyword = MkSuspend
  { counters :: SuspendCounters.SuspendCounters,
    cost :: Cost.Cost keyword,
    -- | "Commander suspend" (Groaaaaag, Hungry Monster): from the command zone too, taxed there (CR 903.8).
    fromCommandZone :: Bool
  }
  deriving (Eq, Ord, Show)
