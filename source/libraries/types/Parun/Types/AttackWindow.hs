{-# LANGUAGE Safe #-}

module Parun.Types.AttackWindow where

-- | Which declarations a count over EventShape.AttackerDeclared,
-- Quantity.OpponentsAttacked, or Filter.DeclaredThisTurn folds. Bounded and
-- Enum for Parun.Codec.AttackWindow's Arm.enum.
data AttackWindow
  = -- | CR 508.1a / 509.1a: every declaration this turn, the event log's own extent.
    ThisTurn
  | -- | CR 508.1a / 509.1a / 511.3: the declarations of this combat phase,
    -- departed creatures included (Fearless Swashbuckler).
    ThisCombat
  deriving (Bounded, Enum, Eq, Ord, Show)
