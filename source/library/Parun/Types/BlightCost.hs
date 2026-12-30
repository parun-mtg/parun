{-# LANGUAGE Safe #-}

module Parun.Types.BlightCost where

import qualified Parun.Types.ChosenCounters as ChosenCounters
import qualified Parun.Types.CostAmount as CostAmount

-- | The payload of Parun.Types.CostComponent's Blight arm: put this many
-- counters on one permanent the payer chooses, as CR 701.68a's keyword action
-- or as a plain counter cost (CR 118.1).
--
-- Parametric in the keyword for the Filter its plain form carries.
data BlightCost keyword = MkBlightCost
  { -- | CR 107.3a: "blight X" is Announced X.
    amount :: CostAmount.CostAmount,
    -- | Nothing for "blight N" (CR 701.68a); Just for a counter cost no blight reader sees.
    plain :: Maybe (ChosenCounters.ChosenCounters keyword)
  }
  deriving (Eq, Ord, Show)
