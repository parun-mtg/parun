{-# LANGUAGE Safe #-}

module Parun.Types.SetPowerToughness where

-- | CR 707.9b: the power and toughness a copy takes instead of the copied object's.

-- Both fields are one type, so name them when building one: a swap compiles.
data SetPowerToughness count = MkSetPowerToughness
  { power :: count,
    toughness :: count
  }
  deriving (Eq, Ord, Show)
