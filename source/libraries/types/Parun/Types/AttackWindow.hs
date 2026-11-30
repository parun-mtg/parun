{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.AttackWindow where

import qualified Data.Data as Data

-- | Which declarations a count over EventShape.AttackerDeclared, or
-- Quantity.OpponentsAttacked, folds. Bounded and Enum for
-- Parun.Codec.AttackWindow's Arm.enum.
data AttackWindow
  = -- | CR 508.1a: every attacker declared this turn, the event log's own extent.
    ThisTurn
  | -- | CR 508.1a / 511.3: the attackers declared this combat phase, departed
    -- ones included (Fearless Swashbuckler).
    ThisCombat
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
