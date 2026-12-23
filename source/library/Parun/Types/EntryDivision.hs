{-# LANGUAGE Safe #-}

module Parun.Types.EntryDivision where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.EntryController's Divided arm (CR 110.2a): one
-- player puts every object there, some of them under another's control.
data EntryDivision = MkEntryDivision
  { -- | Who puts the objects there, and controls the ones `slot` leaves out.
    putter :: PlayerRef.PlayerRef,
    -- | The objects that enter under `under`'s control.
    slot :: SlotName.SlotName,
    under :: PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
