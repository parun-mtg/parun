{-# LANGUAGE Safe #-}

module Parun.Types.ControlSlots where

import qualified Parun.Types.SlotName as SlotName

-- | The two slots ControlSides.BetweenSlots exchanges control between
-- (CR 701.12b), a group each. The second slot's bound may read the first.
data ControlSlots = MkControlSlots
  { first :: SlotName.SlotName,
    second :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
