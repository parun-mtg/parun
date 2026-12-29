{-# LANGUAGE Safe #-}

module Parun.Types.LoyaltyKind where

-- | CR 606.2's classification of one activated ability, as a cost adjustment
-- has to ask it: Carth the Lion's "Planeswalkers' loyalty abilities you
-- activate cost an additional [+1] to activate".
--
-- Beside AbilityKind rather than a third arm of it, because the two rules cut
-- across each other: a loyalty ability is a non-mana ability under CR 605.1a.
--
-- Read at two scales: which kind an ability is, and which kind an adjustment or
-- a filter applies to (Parun.Types.ActivationCriteria.whichLoyalty).
data LoyaltyKind
  = -- | CR 606.2: a loyalty symbol in the ability's cost.
    LoyaltyAbility
  | -- | CR 606.2: every other activated ability, mana abilities included.
    NonLoyaltyAbility
  deriving (Bounded, Enum, Eq, Ord, Show)
