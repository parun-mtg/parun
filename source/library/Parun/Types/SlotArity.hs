{-# LANGUAGE Safe #-}

module Parun.Types.SlotArity where

-- | How many recipients an effect can read out of one slot
-- (Parun.Engine.Resolve.Slots.slotsOf). Reading a two-target slot (CR 601.2c)
-- as one would silently affect nothing, so Parun.CardSpec rejects such a card.
--
-- Ordered so that `min` is the conservative join: a slot read both ways holds
-- only one.
data SlotArity
  = -- | The reader takes one recipient, or none.
    One
  | -- | The reader takes the whole set, as one simultaneous batch (CR 608.2f).
    Many
  | -- | The reader takes the slot's amount, no recipient. Last, so `min` lets an object read win.
    Amount
  deriving (Eq, Ord, Show)
