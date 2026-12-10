{-# LANGUAGE Safe #-}

module Parun.Types.CostAddition where

import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostScale as CostScale
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 118.8's additional cost applied from another effect: the components it
-- adds, a list because one sentence can name several actions, and how many
-- times they join the cost (Drought's "for each black mana symbol").
data CostAddition = MkCostAddition
  { components :: [CostComponent.CostComponent Keyword.Keyword],
    scale :: CostScale.CostScale,
    -- | CR 118.8a / 601.2b: Just when the caster MAY pay it, carrying the
    -- reduction a cast paying it gets (Defiler of Dreams); Nothing when it is
    -- owed (Drought).
    optional :: Maybe AppliedReduction.AppliedReduction,
    -- | CR 614.1d / Chorus of the Conclave: with `optional`, the counters a
    -- spell paying it enters with as a permanent, its amounts read off the
    -- spell's announced counts; Nothing for none.
    entersWith :: Maybe WithCounters.WithCounters
  }
  deriving (Eq, Ord, Show)
