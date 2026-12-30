{-# LANGUAGE Safe #-}

module Parun.Types.ManaProducer where

-- | Which mana production a Parun.Types.ManaR row watches.
data ManaProducer
  = -- | CR 106.12b: a permanent tapped for mana.
    TappedForMana
  | -- | CR 614.1a: any spell or ability.
    SpellOrAbility
  deriving (Bounded, Enum, Eq, Ord, Show)
