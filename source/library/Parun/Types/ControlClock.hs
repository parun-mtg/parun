{-# LANGUAGE Safe #-}

module Parun.Types.ControlClock where

-- | How far one player's CR 702.30a window has run on a permanent they came to
-- control. Stored per player in Parun.Types.Object.controlClock, where a seat
-- with no entry has no open window.
--
-- Two states, because the intervening "if" is read twice (CR 603.4, CR 608.2a):
-- a flag cleared as the upkeep begins would be gone by the resolution, and one
-- cleared as it ends would forget a permanent gained during it.
data ControlClock
  = -- | CR 702.30a: this player came to control it, and no upkeep of theirs has begun since.
    Gained
  | -- | CR 702.30a: this player came to control it since the beginning of their last upkeep.
    SinceLastUpkeep
  deriving (Bounded, Enum, Eq, Ord, Show)
