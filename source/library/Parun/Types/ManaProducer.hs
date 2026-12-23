{-# LANGUAGE Safe #-}

module Parun.Types.ManaProducer where

-- | Which mana production a Parun.Types.ManaR row watches, its `matching`
-- reading the producing object and its `player` who produces it.
data ManaProducer
  = -- | CR 106.12b: a permanent tapped for mana (Contamination).
    TappedForMana
  | -- | CR 614.1a: any spell or ability (False Dawn).
    SpellOrAbility
  deriving (Bounded, Enum, Eq, Ord, Show)
