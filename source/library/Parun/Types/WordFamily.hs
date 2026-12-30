{-# LANGUAGE Safe #-}

module Parun.Types.WordFamily where

-- | CR 612.2: which kind of word a text-changing effect replaces, since it
-- changes only words used in the correct way.
data WordFamily
  = -- | CR 305.6: a basic land type.
    BasicLandType
  | -- | CR 205.3m: a creature type.
    CreatureType
  | -- | CR 205.3h: an enchantment type, CR 612.2's word classes being only examples.
    EnchantmentType
  | -- | CR 105.1: a color word.
    Color
  deriving (Bounded, Enum, Eq, Ord, Show)
