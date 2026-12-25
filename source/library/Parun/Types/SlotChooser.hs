{-# LANGUAGE Safe #-}

module Parun.Types.SlotChooser where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 115.1 / 601.2c: the player who announces a target slot's targets
-- (TargetSlot.chooser) and the slot that seat is bound under for the slot's
-- own Filter (Evangelize's "of an opponent's choice they control"); Nothing
-- binds no seat. Two slots never share one choice of player (Volcanic
-- Offering).
data SlotChooser = MkSlotChooser
  { player :: PlayerRef.PlayerRef,
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
