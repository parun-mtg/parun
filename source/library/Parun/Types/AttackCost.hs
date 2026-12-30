{-# LANGUAGE Safe #-}

module Parun.Types.AttackCost where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AttackCostScope as AttackCostScope
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.PerCreature as PerCreature

-- | CR 508.1c / CR 508.1h: one printed COST TO ATTACK, a RESTRICTION that
-- CR 508.1d makes optional to pay.
--
-- Not an arm of Parun.Types.CombatRestriction, whose creatures may not attack
-- AT ALL: a taxed one can once CR 508.1j's payment is made.
--
-- "You" is the source's controller (CR 109.5). For one a resolution installs
-- through Parun.Types.PlayerEffect's CostToAttack, `scope` is judged against
-- the player the row applies to, and "you" is the row's controller.
--
-- Gathered LIVE from the battlefield on every read, except that
-- Parun.Engine.Combat computes the total once from the finished declaration
-- (CR 508.1h's "locked in").
data AttackCost = MkAttackCost
  { -- | Which creatures the cost is on, re-derived every time it is asked.
    subject :: Affected.Affected,
    -- | CR 508.1h: what ONE taxed attacker costs, any cost and not only mana (CR 508.1i, 508.1j).
    perAttacker :: PerCreature.PerCreature,
    -- | Which attacks the cost is on, CR 508.1b's announcement judged against "you".
    scope :: AttackCostScope.AttackCostScope,
    -- | CR 611.3a's "as long as": the cost is in force while it holds. Nothing is the ungated cost.
    while :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
