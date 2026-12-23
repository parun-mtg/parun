{-# LANGUAGE Safe #-}

module Parun.Types.OwnPrice where

-- | What of the receiving object a granted keyword's [cost] is read from: the
-- payload of Parun.Types.CostKeyword's Encore arm.
data OwnPrice
  = -- | CR 202.1a: its mana cost (Wire Surgeons).
    ManaCost
  | -- | CR 202.3: generic mana equal to its mana value (Sliver Gravemother).
    ManaValue
  deriving (Bounded, Enum, Eq, Ord, Show)
