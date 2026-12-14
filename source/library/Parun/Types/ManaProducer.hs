{-# LANGUAGE Safe #-}

module Parun.Types.ManaProducer where

-- | Which mana production a Parun.Types.ManaR row watches, its `matching`
-- reading the producing object.
data ManaProducer
  = -- | CR 106.12b: a permanent tapped for mana (Contamination).
    TappedForMana
  | -- | CR 614.1a: any spell or ability the row's "you" controls (False Dawn).
    YourSpellOrAbility
  deriving (Bounded, Enum, Eq, Ord, Show)
