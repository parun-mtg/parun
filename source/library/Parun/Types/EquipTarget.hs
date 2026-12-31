{-# LANGUAGE Safe #-}

module Parun.Types.EquipTarget where

-- | What an equip ability attaches its Equipment to.
data EquipTarget
  = -- | CR 702.6a: target creature you control.
    Creature
  | -- | CR 702.6e: target planeswalker you control, as though it were a creature.
    Planeswalker
  | -- | CR 702.6a / 702.6e: target creature or planeswalker you control (Luxior and Shadowspear).
    CreatureOrPlaneswalker
  deriving (Bounded, Enum, Eq, Ord, Show)
