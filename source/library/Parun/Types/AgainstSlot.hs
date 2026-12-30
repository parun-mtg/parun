{-# LANGUAGE Safe #-}

module Parun.Types.AgainstSlot where

import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Quantity's AgainstSlot arm: which object to aim
-- at, or which payment's mana (Parun.Engine.Binding.paidMana), then what to
-- read off it.
--
-- Parametric in the quantity because Quantity names this record.
data AgainstSlot quantity = MkAgainstSlot
  { slot :: SlotName.SlotName,
    quantity :: quantity
  }
  deriving (Eq, Ord, Show)
