{-# LANGUAGE Safe #-}

module Parun.Types.TriggerChoice where

-- | Which of a permanent's triggered abilities an effect says trigger
-- (Parun.Types.TriggerAbilityOf).
data TriggerChoice
  = -- | CR 608.2d: one the resolving object's controller chooses.
    Chosen
  | -- | CR 508.3a: each "whenever this creature attacks", as though declared attacking what it attacks.
    SelfAttacks
  deriving (Bounded, Enum, Eq, Ord, Show)
