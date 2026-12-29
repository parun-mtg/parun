{-# LANGUAGE Safe #-}

module Parun.Types.AbilityKind where

-- | CR 605.1a's classification of one ACTIVATED ability, as a cost adjustment
-- asks it: Suppression Field's "unless they're mana abilities". Both what an
-- ability IS (Parun.Engine.ManaAbility.isManaAbility) and what an adjustment
-- APPLIES to (Parun.Types.ActivationCriteria.whichKind).
data AbilityKind
  = -- | CR 605.1a's four criteria all met.
    ManaAbility
  | -- | Every other activated ability, which is every one CR 602.2a puts on the
    -- stack -- CR 605.3b being the exception the constructor above names.
    NonManaAbility
  deriving (Bounded, Enum, Eq, Ord, Show)
