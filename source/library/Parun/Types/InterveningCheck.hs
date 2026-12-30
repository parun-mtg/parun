{-# LANGUAGE Safe #-}

module Parun.Types.InterveningCheck where

-- | When a triggered ability's condition (Parun.Types.TriggeredAbility.intervening)
-- is checked.
data InterveningCheck
  = -- | When the trigger event occurs and again on resolution: CR 603.4's "if" (CR 608.2a).
    OnTriggerAndResolution
  | -- | When the trigger event occurs only: "triggers only if" (CR 603.2, 702.169c).
    OnTriggerOnly
  deriving (Bounded, Enum, Eq, Ord, Show)
