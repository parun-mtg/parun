{-# LANGUAGE Safe #-}

module Parun.Types.WaitingPeriod where

-- | CR 611.2b: how far a "for as long as" duration has run while the spell or
-- ability stating it waits to resolve. One not begun yet has no entry.
data WaitingPeriod
  = -- | The condition has held since it was first seen to.
    Running
  | -- | The condition stopped holding: the duration has ended.
    Ended
  | -- | The condition holds again after ending, begun outside the resolution.
    Resumed
  deriving (Bounded, Enum, Eq, Ord, Show)
