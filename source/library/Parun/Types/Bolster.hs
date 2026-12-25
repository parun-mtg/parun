{-# LANGUAGE Safe #-}

module Parun.Types.Bolster where

import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Bolster arm: CR 701.39a's N, plus the
-- name its chosen creature is read under.
data Bolster = MkBolster
  { quantity :: Quantity.Quantity,
    -- | CR 701.39a: the creature chosen, whether or not it received counters,
    -- bound for a later effect of the same resolution to name (Optimus Prime,
    -- Autobot Leader's "the chosen creature"). Absent where nothing looks back.
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
