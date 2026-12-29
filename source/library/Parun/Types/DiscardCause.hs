{-# LANGUAGE Safe #-}

module Parun.Types.DiscardCause where

-- | CR 701.9a: why a discard happened. Carried by Parun.Types.GameEvent's
-- Discarded, so that cycling a card logs ONE event and an ability that triggers
-- on "cycles or discards" triggers once (CR 702.29d).
data DiscardCause
  = -- | CR 701.9a's plain discard asked for by anything but an effect: a cost
    -- component naming cards, a CR 116.2e special action, or CR 514.1's cleanup
    -- step.
    Ordinary
  | -- | CR 609.1 / 701.9a: a resolving spell or ability's effect makes the player
    -- discard -- Library of Leng's "if an effect causes you to discard a card".
    ByEffect
  | -- | CR 702.29c: discarding this card to pay a cycling ability's activation
    -- cost. Carried by Parun.Types.CostComponent's DiscardThis, since the rule
    -- that mints that component is the one that knows whether the ability is a
    -- cycling ability -- rule 702.29a's is, rule 702.77a's reinforce is not.
    ToPayCyclingCost
  deriving (Bounded, Enum, Eq, Ord, Show)
