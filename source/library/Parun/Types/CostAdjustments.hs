{-# LANGUAGE Safe #-}

module Parun.Types.CostAdjustments where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostScale as CostScale
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCostChange as KeywordCostChange
import qualified Parun.Types.ManaCost as ManaCost

-- | CR 601.2f's adjustments to one cost. The increases and the reductions are
-- kept apart, never summed into one signed delta: every increase applies before
-- any reduction, and CR 118.7a gives a reduction a restriction an increase does
-- not have.
data CostAdjustments = MkCostAdjustments
  { increases :: [ManaCost.ManaCost],
    -- | Each reduction with the restrictions its own effect states, so folded one at a time.
    reductions :: [AppliedReduction.AppliedReduction],
    -- | CR 601.2f: the non-mana components effects add, each scaled by its own effect's sentence.
    --
    -- An added loyalty component merges into the printed one (CR 606.5). A
    -- spell's own printed additional costs arrive through
    -- Parun.Engine.Cost.plus at CR 601.2b instead.
    components :: [(CostScale.CostScale, CostComponent.CostComponent Keyword.Keyword)],
    -- | CR 601.2f's floors on the total cost, applied once every increase and reduction has.
    --
    -- Unlike a reduction's own floor these raise a cost below them, so none is
    -- an AppliedReduction.atLeast.
    floors :: [Natural.Natural],
    -- | What effects do to the keyword's cost within this one, applied ahead of every field above.
    keywordCost :: KeywordCostChange.KeywordCostChange
  }
  deriving (Eq, Ord, Show)
