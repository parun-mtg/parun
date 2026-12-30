{-# LANGUAGE Safe #-}

module Parun.Types.RulePermission where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.RuleWaiver as RuleWaiver

-- | CR 613.11: one printed permission lifting a rule for the creatures it names.
--
-- It lifts its rule alone: the creature still HAS defender, and still lacks
-- haste, so CR 302.6's two halves are two waivers.
--
-- Gathered LIVE from the battlefield on every read and never captured.
data RulePermission = MkRulePermission
  { -- | Which creatures it covers; its own "this creature" is Affected.Matching Filter.IsSource.
    affected :: Affected.Affected,
    -- | CR 611.3a: an "as long as", re-read on every look, its "you" the source's controller.
    while :: Maybe Condition.Condition,
    -- | The rule it lifts.
    waives :: RuleWaiver.RuleWaiver,
    -- | CR 508.1b: what an attack it lets may be aimed at, by CR 109.5's "you"; Nothing is any.
    --
    -- (Parun.FilterPositionLintSpec's "no card writes an against on a waiver")
    against :: Maybe AimedAt.AimedAt,
    -- | CR 509.1a: which attackers it lets be blocked, in the blocker's context; Nothing is any.
    --
    -- (Parun.FilterPositionLintSpec's "no card writes an attackers filter")
    attackers :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
