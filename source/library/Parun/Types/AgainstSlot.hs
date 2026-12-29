{-# LANGUAGE Safe #-}

module Parun.Types.AgainstSlot where

import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Quantity's AgainstSlot arm: which object to aim
-- at, or which payment's mana (Parun.Engine.Binding.paidMana), then what to
-- read off it. Quantity's InSlot reads an amount an earlier effect bound at a
-- slot instead.
--
-- Parametric in the quantity for Parun.Types.Plus's reason.
data AgainstSlot quantity = MkAgainstSlot
  { slot :: SlotName.SlotName,
    quantity :: quantity
  }
  deriving (Eq, Ord, Show)
