{-# LANGUAGE Safe #-}

module Parun.Types.CombatDamageOption where

-- | Where a creature assigns its combat damage instead of where CR 510.1b-c
-- send it; Parun.Types.CombatDamageObligation says whether its controller may
-- decline.
data CombatDamageOption
  = -- | CR 510.1b-c: as though it weren't blocked (Lone Wolf, Outmaneuver).
    AsThoughUnblocked
  | -- | CR 510.1b: while unblocked, to one creature its defending player
    -- controls (Cunning Giant).
    ToDefendingCreature
  | -- | CR 510.1b-c: blocked or not, divided among its defending player and any
    -- number of creatures that player controls (Butcher Orgg).
    DividedAmongDefender
  deriving (Bounded, Enum, Eq, Ord, Show)
