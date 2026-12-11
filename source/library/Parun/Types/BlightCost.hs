{-# LANGUAGE Safe #-}

module Parun.Types.BlightCost where

import qualified Parun.Types.ChosenCounters as ChosenCounters
import qualified Parun.Types.CostAmount as CostAmount

-- | The payload of Parun.Types.CostComponent's Blight arm: put this many
-- counters on one permanent the payer chooses, as CR 701.68a's keyword action
-- or as a plain counter cost (CR 118.1).
--
-- PARAMETRIC in the keyword for the Filter its plain form carries, exactly as
-- Parun.Types.CostComponent is.
data BlightCost keyword = MkBlightCost
  { -- | CR 107.3a: Soul Immolation's "blight X" is Announced X.
    amount :: CostAmount.CostAmount,
    -- | Nothing for "blight N", whose -1\/-1 counters go on a creature the
    -- payer controls (CR 701.68a) and which CR 701.68c\/d and "if this spell's
    -- additional cost was paid" read; Just for a plain counter cost no blight
    -- reader sees (Hatchet Bully, Sheltering Ancient).
    plain :: Maybe (ChosenCounters.ChosenCounters keyword)
  }
  deriving (Eq, Ord, Show)
