{-# LANGUAGE Safe #-}

module Parun.Types.CombatDamageObligation where

-- | Whether a creature must assign its combat damage where a
-- Parun.Types.CombatDamageOption says, or its controller may decline to
-- (CR 510.1b-c).
data CombatDamageObligation
  = Mandatory
  | Optional
  deriving (Bounded, Enum, Eq, Ord, Show)
