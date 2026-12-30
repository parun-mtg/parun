{-# LANGUAGE Safe #-}

module Parun.Types.ModifyPowerToughness where

import qualified Parun.Types.Quantity as Quantity

-- | Layer 7c's signed deltas.
data ModifyPowerToughness = MkModifyPowerToughness
  { power :: Quantity.Quantity,
    toughness :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
