{-# LANGUAGE Safe #-}

module Parun.Types.LoyaltyKind where

-- | CR 606.2: whether an activated ability is a loyalty ability, or which kind
-- an adjustment or a filter applies to.
data LoyaltyKind
  = -- | CR 606.2: a loyalty symbol in the ability's cost.
    LoyaltyAbility
  | -- | CR 606.2: every other activated ability, mana abilities included.
    NonLoyaltyAbility
  deriving (Bounded, Enum, Eq, Ord, Show)
