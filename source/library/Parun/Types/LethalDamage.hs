{-# LANGUAGE Safe #-}

module Parun.Types.LethalDamage where

-- | How CR 704.5g reads lethal damage for a creature (Modification.LethalDamage).
data LethalDamage
  = -- | CR 120.6 / 704.5g: the marked damage is measured against its power
    -- rather than its toughness (Zilortha, Strength Incarnate).
    MeasuredByPower
  | -- | CR 704.5g: only the damage one source dealt counts, never the total
    -- (Ogre Enforcer).
    DealtByOneSource
  deriving (Bounded, Enum, Eq, Ord, Show)
