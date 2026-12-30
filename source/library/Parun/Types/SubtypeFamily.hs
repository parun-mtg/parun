{-# LANGUAGE Safe #-}

module Parun.Types.SubtypeFamily where

-- | CR 205.3: the family a choice of a subtype picks from, and
-- Parun.Types.Modification's ChosenSubtype applies it as.
data SubtypeFamily
  = -- | CR 305.6 / 305.7: a basic land type.
    BasicLandType
  | -- | CR 205.3i: any land type, basic or not.
    LandType
  | -- | CR 205.3i: a land type other than a basic one.
    NonbasicLandType
  | -- | CR 205.3m: a creature type.
    CreatureType
  | -- | CR 205.3j: a planeswalker type.
    PlaneswalkerType
  deriving (Bounded, Enum, Eq, Ord, Show)
