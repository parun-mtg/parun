{-# LANGUAGE Safe #-}

module Parun.Types.BlockCost where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PerCreature as PerCreature

-- | CR 509.1b / CR 509.1d: one printed COST TO BLOCK, a RESTRICTION that
-- CR 509.1c makes optional to pay.
--
-- "You" is the BLOCKER's controller and not the source's (CR 509.1a); for one a
-- resolution installs through Parun.Types.PlayerEffect's CostToBlock, it is the
-- row's controller.
--
-- Gathered LIVE from the battlefield on every read, except that
-- Parun.Engine.Combat computes the total once from the finished declaration
-- (CR 509.1d's "locked in").
data BlockCost = MkBlockCost
  { -- | Which creatures the cost is on, re-derived every time it is asked.
    subject :: Affected.Affected,
    -- | CR 509.1d: what ONE taxed blocker costs, however many attackers it was assigned to.
    perBlocker :: PerCreature.PerCreature,
    -- | CR 509.1b: the attackers that cost this to block, owed once if any matches; Nothing is any.
    attackers :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 109.5: the object `attackers` is read from, the blocker or the stating permanent.
    frame :: PairwiseFrame.PairwiseFrame,
    -- | CR 611.3a's "as long as": the cost is in force while it holds. Nothing is the ungated cost.
    while :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
