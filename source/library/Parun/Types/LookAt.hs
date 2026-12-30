{-# LANGUAGE Safe #-}

module Parun.Types.LookAt where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 701.20e: which cards are looked at, whose zone included, the slot that
-- remembers them, and who looks.
data LookAt = MkLookAt
  { ref :: ObjectRef.ObjectRef,
    slot :: SlotName.SlotName,
    looker :: PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
