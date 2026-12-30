{-# LANGUAGE Safe #-}

module Parun.Types.CostAddition where

import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostScale as CostScale
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 118.8's additional cost applied from another effect: the components it
-- adds, and how many times they join the cost.
data CostAddition = MkCostAddition
  { components :: [CostComponent.CostComponent Keyword.Keyword],
    scale :: CostScale.CostScale,
    -- | CR 118.8a / 601.2b: Just the reduction paying it earns, where optional; Nothing where owed.
    optional :: Maybe AppliedReduction.AppliedReduction,
    -- | CR 614.1d: with `optional`, the counters a spell paying it enters with as a permanent.
    entersWith :: Maybe WithCounters.WithCounters
  }
  deriving (Eq, Ord, Show)
