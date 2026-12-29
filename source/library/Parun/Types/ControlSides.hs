{-# LANGUAGE Safe #-}

module Parun.Types.ControlSides where

import qualified Parun.Types.ControlSlots as ControlSlots
import qualified Parun.Types.SlotName as SlotName

-- | Which two sides a control exchange runs between (CR 701.12b); with fewer
-- than two it does nothing (CR 701.12a). Read by Effect.ExchangeControl.
--
-- Separate from Parun.Types.ExchangeSides because the unnamed side differs: a
-- life-total exchange's is CR 109.5's "you", where this one is CR 113.7's
-- source object. Its own sum rather than a pair of ObjectRefs because a ref may
-- name every matching permanent at once, and the two sides of "two target
-- creatures" come out of ONE instance of the word "target" (CR 601.2c).
data ControlSides
  = -- | Both sides out of one slot naming exactly two permanents, targeted (CR 601.2c) or chosen (CR 608.2d).
    WithinSlot SlotName.SlotName
  | -- | Avarice Totem's "exchange control of this artifact and target nonland
    -- permanent": CR 113.7's source object and the one permanent, or spell on
    -- the stack (Perplexing Chimera's "that spell"), the slot names.
    WithSource SlotName.SlotName
  | -- | Each of two slots' permanents or spells, a nonempty group each under one controller (CR 701.12b).
    BetweenSlots ControlSlots.ControlSlots
  deriving (Eq, Ord, Show)
