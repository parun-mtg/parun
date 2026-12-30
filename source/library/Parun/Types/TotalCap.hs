{-# LANGUAGE Safe #-}

module Parun.Types.TotalCap where

import qualified Parun.Types.Quantity as Quantity

-- | CR 608.2d: the most a choice's picks may sum to, beside how many they are,
-- and CR 601.2c's the same over a slot's targets.
data TotalCap = MkTotalCap
  { -- | What one pick adds: nothing if unevaluable (CR 107.2), but negatives count (CR 107.1b).
    weight :: Quantity.Quantity,
    -- | The most they may sum to, read as the choice is made (CR 608.2h), or zero if unevaluable.
    most :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
