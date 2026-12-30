{-# LANGUAGE Safe #-}

module Parun.Types.ManaValuePayment where

-- | CR 118.9: how the mana value of the face being cast (CR 202.3d) is paid
-- rather than its mana cost.
data ManaValuePayment
  = -- | CR 118.9 / 107.4b: {X}, generic mana.
    GenericMana
  | -- | CR 118.9 / 701.67a: by waterbending {X}.
    Waterbend
  | -- | CR 118.9 / 119.4: as that much life.
    Life
  | -- | CR 118.9 / 107.14: as that much {E}.
    Energy
  deriving (Bounded, Enum, Eq, Ord, Show)
