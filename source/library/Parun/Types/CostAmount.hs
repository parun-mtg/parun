{-# LANGUAGE Safe #-}

module Parun.Types.CostAmount where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

-- | How much of a resource one Parun.Types.CostComponent asks for: a printed
-- number, a value CR 601.2b announces and
-- Parun.Engine.CostAmount.substituteAnnounced fixes, or a count CR 601.2f reads
-- off the board and Parun.Engine.Cost.withManaCostsOf fixes.
data CostAmount
  = -- | A number printed on the card, or one an announcement already fixed.
    Fixed Natural.Natural
  | -- | CR 107.3a / 601.2b: a variable not yet announced, bound under this slot:
    -- Parun.Engine.Binding.variableX for X, or a name of its own for a count
    -- announced beside it (March of Wretched Sorrow's "any number of black cards").
    Announced SlotName.SlotName
  | -- | CR 601.2f / 102.3: how many players stand in this relation to the payer (Araumi of the Dead Tide).
    PlayerCount PlayerRelation.PlayerRelation
  deriving (Eq, Ord, Show)
