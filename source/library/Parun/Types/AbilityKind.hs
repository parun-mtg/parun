{-# LANGUAGE Safe #-}

module Parun.Types.AbilityKind where

-- | CR 605.1a's classification of one ACTIVATED ability: what it is
-- (Parun.Engine.ManaAbility.isManaAbility), or what an adjustment applies to
-- (Parun.Types.ActivationCriteria.whichKind).
data AbilityKind
  = -- | CR 605.1a's four criteria all met.
    ManaAbility
  | -- | Every other activated ability (CR 602.2a).
    NonManaAbility
  deriving (Bounded, Enum, Eq, Ord, Show)
