{-# LANGUAGE Safe #-}

module Parun.Types.CostChange where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.CostAddition as CostAddition
import qualified Parun.Types.ManaCost as ManaCost

-- | CR 601.2f: what a Parun.Types.CostModifier does to the total cost.
data CostChange
  = -- | CR 601.2f's "cost increases", these mana symbols.
    Increase ManaCost.ManaCost
  | -- | CR 601.2f / 118.7's "cost reductions" (Sapphire Medallion, Heartstone).
    Reduce AppliedReduction.AppliedReduction
  | -- | CR 601.2f / 118.8's additional costs applied from another effect.
    Add CostAddition.CostAddition
  | -- | CR 601.2f: less mana than this gains generic up to it, after every increase and reduction.
    AtLeast Natural.Natural
  deriving (Eq, Ord, Show)
