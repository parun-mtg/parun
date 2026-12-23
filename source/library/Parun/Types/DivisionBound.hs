{-# LANGUAGE Safe #-}

module Parun.Types.DivisionBound where

-- | CR 601.2d: how much of a slot's total (Parun.Types.TargetSlot's `divided`)
-- its targets are given between them.
data DivisionBound
  = -- | CR 601.2d: all of it ("distribute three +1/+1 counters").
    Exactly
  | -- | CR 601.2d: any of it ("distribute up to that many +1/+1 counters",
    -- Lathiel, the Bounteous Dawn).
    UpTo
  deriving (Bounded, Enum, Eq, Ord, Show)
