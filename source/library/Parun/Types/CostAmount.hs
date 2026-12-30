{-# LANGUAGE Safe #-}

module Parun.Types.CostAmount where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

-- | How much of a resource one Parun.Types.CostComponent asks for.
data CostAmount
  = -- | A number printed on the card, or one an announcement already fixed.
    Fixed Natural.Natural
  | -- | CR 107.3a / 601.2b: a variable not yet announced, bound under this slot (variableX for X).
    Announced SlotName.SlotName
  | -- | CR 601.2f / 102.3: how many players stand in this relation to the payer.
    PlayerCount PlayerRelation.PlayerRelation
  deriving (Eq, Ord, Show)
