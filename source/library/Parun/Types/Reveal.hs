{-# LANGUAGE Safe #-}

module Parun.Types.Reveal where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Reveal arm (CR 701.20a): which cards,
-- who shows them, and the slot, if any, a later clause names them by.
data Reveal = MkReveal
  { ref :: ObjectRef.ObjectRef,
    slot :: Maybe SlotName.SlotName,
    -- | CR 608.2c: who reveals; Nothing is each card's hand or library owner, else the controller.
    revealer :: Maybe PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
