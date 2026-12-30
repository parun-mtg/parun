{-# LANGUAGE Safe #-}

module Parun.Types.LethalDamage where

-- | How CR 704.5g reads lethal damage for a creature (Modification.LethalDamage).
data LethalDamage
  = -- | CR 120.6 / 704.5g: marked damage is measured against its power rather than its toughness.
    MeasuredByPower
  | -- | CR 704.5g: only the damage one source dealt counts, never the total.
    DealtByOneSource
  deriving (Bounded, Enum, Eq, Ord, Show)
