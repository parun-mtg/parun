{-# LANGUAGE Safe #-}

module Parun.Types.ControlSides where

import qualified Parun.Types.ControlSlots as ControlSlots
import qualified Parun.Types.SlotName as SlotName

-- | Which two sides a control exchange runs between (CR 701.12b); with fewer
-- than two it does nothing (CR 701.12a).
data ControlSides
  = -- | One slot naming exactly two permanents, targeted (CR 601.2c) or chosen (CR 608.2d).
    WithinSlot SlotName.SlotName
  | -- | CR 113.7's source object, and the one permanent or spell on the stack the slot names.
    WithSource SlotName.SlotName
  | -- | Two slots' permanents or spells, a nonempty group each under one controller (CR 701.12b).
    BetweenSlots ControlSlots.ControlSlots
  | -- | Every permanent the controller controls, and every one the slot's player does.
    AllWithController SlotName.SlotName
  deriving (Eq, Ord, Show)
