{-# LANGUAGE Safe #-}

module Parun.Types.WaiveRule where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.RuleWaiver as RuleWaiver

-- | The payload of Parun.Types.Effect's WaiveRule arm: CR 611.2a / 611.2c's
-- resolution-generated rule permission, lifting 'waives' for the creatures
-- 'affected' describes, for 'duration'. Johan's "attacking doesn't cause
-- creatures you control to tap this combat if Johan is untapped" is
-- @WaiveRule UntilEndOfCombat (creatures you control) AttackTap (Johan
-- untapped)@. One creature is named by a bound slot or the source: Mirror
-- Wall's Defender, Valor Made Real's BlockLimit.
--
-- An effect rather than a granted Parun.Types.RulePermission, for
-- Parun.Types.ForbidBeingBlocked's reason: it modifies no characteristic, so a
-- later loss of abilities (CR 613.1f) or change of control of its source
-- leaves it, and a creature arriving later is inside the class (CR 611.2c).
data WaiveRule = MkWaiveRule
  { duration :: Duration.Duration,
    affected :: Filter.Filter Keyword.Keyword,
    waives :: RuleWaiver.RuleWaiver,
    -- | Re-read on every look, Parun.Types.RulePermission.while's gate; the
    -- "you" inside it the stored controller. Nothing waives unconditionally.
    while :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
