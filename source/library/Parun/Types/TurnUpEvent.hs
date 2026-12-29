{-# LANGUAGE Safe #-}

module Parun.Types.TurnUpEvent where

-- | CR 614.1a: an event that, about to happen to a face-down permanent, turns
-- it face up first and then happens to it: Illusionary Mask. Carried on
-- Parun.Types.FaceDownState's `turnsUpBefore`.
data TurnUpEvent
  = -- | CR 510.1: it would assign combat damage.
    AssignsCombatDamage
  | -- | CR 120.1: it would deal damage.
    DealsDamage
  | -- | CR 120.1: it would be dealt damage.
    IsDealtDamage
  | -- | CR 701.26a: it would become tapped.
    BecomesTapped
  deriving (Bounded, Enum, Eq, Ord, Show)
