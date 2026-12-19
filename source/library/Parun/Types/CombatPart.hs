{-# LANGUAGE Safe #-}

module Parun.Types.CombatPart where

-- | CR 506.3: a part a creature plays in combat, as
-- Quantity.DeclaredDuring asks whether an object played it.
data CombatPart
  = -- | CR 508.1a: declared as an attacker.
    Attacker
  | -- | CR 509.1a: declared as a blocker.
    Blocker
  | -- | CR 509.1h: an attacking creature that became a blocked creature.
    BlockedCreature
  deriving (Bounded, Enum, Eq, Ord, Show)
