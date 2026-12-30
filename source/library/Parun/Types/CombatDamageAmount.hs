{-# LANGUAGE Safe #-}

module Parun.Types.CombatDamageAmount where

import qualified Parun.Types.Measure as Measure

-- | What a creature assigns in place of its power's combat damage. Which holds
-- of several is Parun.Engine.Projection.combatDamageMeasures'.
data CombatDamageAmount
  = -- | CR 510.1a, 107.1b: its power, a negative power read as positive (Loot, the Anomaly).
    PowerAsPositive
  | -- | CR 510.1a: equal to this measure of it (Gauntlets of Light's toughness).
    EqualTo Measure.Measure
  | -- | CR 510.1a: none at all (Orcish Squatters).
    NoCombatDamage
  deriving (Eq, Ord, Show)
