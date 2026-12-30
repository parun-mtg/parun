{-# LANGUAGE Safe #-}

module Parun.Types.Blight where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Blight arm: CR 701.68a's "these
-- players, this many", plus the name CR 701.68c's "blighted creature" is read
-- under.
data Blight = MkBlight
  { player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity,
    -- | CR 701.68c: where the blighted creature is bound, several blighters' creatures as a group.
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
