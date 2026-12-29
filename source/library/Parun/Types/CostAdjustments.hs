{-# LANGUAGE Safe #-}

module Parun.Types.CostAdjustments where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostScale as CostScale
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCostChange as KeywordCostChange
import qualified Parun.Types.ManaCost as ManaCost

-- | CR 601.2f's adjustments to one cost: the increases and the reductions that
-- apply to it, and the non-mana components other effects add to it.
--
-- The increases and the reductions are kept APART, never summed into one signed
-- delta: CR 601.2f applies every increase before any reduction, and CR 118.7a
-- gives a reduction a restriction an increase does not have.
data CostAdjustments = MkCostAdjustments
  { increases :: [ManaCost.ManaCost],
    -- | Each reduction WITH THE RESTRICTIONS ITS OWN EFFECT STATES, the floor
    -- (Heartstone) and the coloured-mana confinement (Edgewalker); see
    -- Parun.Types.AppliedReduction. PER REDUCTION rather than over the pool:
    -- only the reduction that states a floor is bound by it, so they are folded
    -- one at a time.
    reductions :: [AppliedReduction.AppliedReduction],
    -- | CR 601.2f: the additional non-mana components effects add to the cost
    -- (Brutal Suppression's @Sacrifice a land@), to a spell's as to an
    -- activation's (CR 602.2b). Appended by Parun.Engine.Cost.plusComponents,
    -- so an added component is paid, gated and ordered as a printed one is --
    -- except an added LOYALTY component (Carth the Lion's @[+1]@), which CR
    -- 606.5 merges into the printed one.
    --
    -- Each component is PAIRED WITH ITS OWN SCALE, since "for each black mana
    -- symbol in their mana costs" is one effect's sentence. The scale is not
    -- resolved here: a gatherer is handed an OBJECT and never a cost.
    --
    -- SEPARATE from `increases`: a non-mana component takes no part in CR
    -- 601.2f's mana arithmetic. A spell's own PRINTED additional costs arrive
    -- through Parun.Engine.Cost.plus at CR 601.2b instead.
    components :: [(CostScale.CostScale, CostComponent.CostComponent Keyword.Keyword)],
    -- | CR 601.2f's "effects that directly affect the total cost": the
    -- Parun.Types.CostChange.AtLeast floors, applied once every increase and
    -- reduction has (Trinisphere's ruling). Unlike a reduction's own floor this
    -- RAISES a cost below it, so it is not an AppliedReduction.atLeast.
    floors :: [Natural.Natural],
    -- | What effects do to the keyword's cost within the cost adjusted, applied
    -- ahead of every field above (Catalyst Stone, Auriok Steelshaper).
    keywordCost :: KeywordCostChange.KeywordCostChange
  }
  deriving (Eq, Ord, Show)
