{-# LANGUAGE Safe #-}

module Parun.Types.ManaValuePayment where

-- | How a Parun.Types.PermissionCost's PayManaValue, or a
-- Parun.Types.CastOffer's payingManaValue, pays the mana value of the face being
-- cast (CR 202.3d), rather than its mana cost (CR 118.9).
data ManaValuePayment
  = -- | CR 118.9 / 107.4b: {X}, generic mana (Kentaro, the Smiling Cat).
    GenericMana
  | -- | CR 118.9 / 701.67a: by waterbending {X} (Hama, the Bloodbender).
    Waterbend
  | -- | CR 118.9 / 119.4: as that much life (Nashi, Moon Sage's Scion).
    Life
  | -- | CR 118.9 / 107.14: as that much {E} (Amped Raptor).
    Energy
  deriving (Bounded, Enum, Eq, Ord, Show)
