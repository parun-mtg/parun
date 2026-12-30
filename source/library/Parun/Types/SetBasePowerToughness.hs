{-# LANGUAGE Safe #-}

module Parun.Types.SetBasePowerToughness where

import qualified Parun.Types.Quantity as Quantity

-- | CR 613.4b: the base power and/or toughness layer 7b sets. An absent one is left alone.
data SetBasePowerToughness = MkSetBasePowerToughness
  { power :: Maybe Quantity.Quantity,
    toughness :: Maybe Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
