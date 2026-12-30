{-# LANGUAGE Safe #-}

module Parun.Types.AttackWindow where

-- | Which declarations a count over EventShape.AttackerDeclared,
-- Quantity.OpponentsAttacked, or Filter.DeclaredThisTurn folds.
data AttackWindow
  = -- | CR 508.1a / 509.1a: every declaration this turn, the event log's own extent.
    ThisTurn
  | -- | CR 508.1a / 509.1a / 511.3: this combat phase's declarations, departed creatures included.
    ThisCombat
  deriving (Bounded, Enum, Eq, Ord, Show)
