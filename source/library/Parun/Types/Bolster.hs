{-# LANGUAGE Safe #-}

module Parun.Types.Bolster where

import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Bolster arm: CR 701.39a's N, plus the
-- name its chosen creature is read under.
data Bolster = MkBolster
  { quantity :: Quantity.Quantity,
    -- | CR 701.39a: where the chosen creature is bound, whether or not it received counters.
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
