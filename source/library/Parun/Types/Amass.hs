{-# LANGUAGE Safe #-}

module Parun.Types.Amass where

import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Amass arm: CR 701.47a's "amass
-- [subtype] N" or CR 701.71a's "empower Jace N".
--
-- An amass's subtype is a printed WORD, so CR 612.1 reaches it. An amass
-- without one has errata to "amass Zombies N" (CR 701.47d), so every printing
-- writes one.
data Amass = MkAmass
  { -- | Who amasses, CR 701.47a's "you".
    player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity,
    kind :: AmassKind.AmassKind,
    -- | CR 701.47c: where each amasser's chosen Army or Jace is bound, even if it got no counters.
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
