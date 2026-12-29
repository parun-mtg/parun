{-# LANGUAGE Safe #-}

module Parun.Types.Reveal where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Reveal arm: WHICH cards CR 701.20a's
-- reveal shows, the slot, if any, the resolution remembers them in, and WHO
-- shows them.
--
-- The slot is for a later clause that names the revealed card (Wild Evocation's
-- "the player casts IT"). A slotless reveal is the whole of rule 701.20a, its
-- GameEvent.Revealed already being a public record.
data Reveal = MkReveal
  { ref :: ObjectRef.ObjectRef,
    slot :: Maybe SlotName.SlotName,
    -- | The player carrying the reveal out; Nothing reads it off each card: a
    -- hand's or a library's owner, else the controller (CR 608.2c). Prophecy's
    -- "reveal the top card of target opponent's library" writes the controller.
    revealer :: Maybe PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
