{-# LANGUAGE Safe #-}

module Parun.Types.SlotArity where

-- | HOW MANY recipients an effect can read out of one slot
-- (Parun.Engine.Resolve.Slots.slotsOf).
--
-- CR 601.2c lets a slot hold several targets, but most opcodes name one object
-- or one player. Reading a two-target slot through one of those would silently
-- affect nothing, so Parun.CardSpec rejects the card that would do it.
--
-- Ordered so that `min` is the conservative join: a slot read BOTH ways by
-- different effects of one card can hold only one.
--
-- Not two answers but three: Parun.Types.SlotName is one flat namespace, so a
-- read may be of the slot's amount, which is no arity claim at all. Presence
-- and arity are one map, Parun.Engine.Resolve.Slots.modeSlots.
data SlotArity
  = -- | The reader takes one recipient, or none -- most bare SlotName fields, and
    -- every PlayerRef.InSlot.
    One
  | -- | The reader takes the whole set (CR 608.2f's simultaneous batch): every
    -- ObjectRef.InSlot, which is what "up to two target creatures" is written
    -- with.
    Many
  | -- | The reader takes no recipient at all: it reads the slot's AMOUNT half
    -- (Parun.Engine.Binding.amountOf) rather than its objects or players, which is
    -- Quantity.InSlot and nothing else. Last so that `min` lets any object read
    -- of the same slot win; see #2774.
    Amount
  deriving (Eq, Ord, Show)
