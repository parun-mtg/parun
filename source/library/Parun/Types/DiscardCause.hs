{-# LANGUAGE Safe #-}

module Parun.Types.DiscardCause where

-- | CR 701.9a: why a discard happened, carried by Parun.Types.GameEvent's Discarded.
data DiscardCause
  = -- | CR 701.9a: any discard the other two don't name: a cost, CR 116.2e or CR 514.1's cleanup.
    Ordinary
  | -- | CR 609.1 / 701.9a: a resolving spell or ability's effect makes the player discard.
    ByEffect
  | -- | CR 702.29c: discarding this card to pay for cycling, never for reinforce (CR 702.77a).
    ToPayCyclingCost
  deriving (Bounded, Enum, Eq, Ord, Show)
