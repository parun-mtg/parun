{-# LANGUAGE Safe #-}

module Parun.Types.ControlClock where

-- | How far one player's CR 702.30a window has run on a permanent they came to
-- control: no upkeep of theirs has begun since, or exactly one has. Stored
-- per player in Parun.Types.Object.controlClock, where a seat with NO entry
-- has no open window.
--
-- TWO states and not a flag, because rule 702.30a's window is "since the
-- beginning of your LAST upkeep" and the intervening "if" is read TWICE (CR
-- 603.4, CR 608.2a). A flag cleared as the upkeep begins would be gone by the
-- resolution that re-reads it, and one cleared when the step ends would forget
-- a permanent that came under your control DURING that upkeep.
-- `SinceLastUpkeep` holds for the whole of the upkeep it was promoted in, and
-- the entry is dropped at the upkeep after that.
data ControlClock
  = -- | CR 702.30a: this player came to control the permanent, and no upkeep of
    -- theirs has begun since.
    Gained
  | -- | CR 702.30a: this player came to control the permanent since the
    -- beginning of their last upkeep -- the state the rule's "if" is true in.
    SinceLastUpkeep
  deriving (Bounded, Enum, Eq, Ord, Show)
