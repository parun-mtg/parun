{-# LANGUAGE Safe #-}

module Parun.Types.WaiveRule where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.RuleWaiver as RuleWaiver

-- | CR 611.2a / 611.2c: a resolution's rule permission, lifting 'waives' for
-- the creatures 'affected' describes, for 'duration'.
--
-- It modifies no characteristic, so a later loss of abilities (CR 613.1f) or
-- change of control of its source leaves it, and a creature arriving later is
-- inside the class.
data WaiveRule = MkWaiveRule
  { duration :: Duration.Duration,
    affected :: Filter.Filter Keyword.Keyword,
    waives :: RuleWaiver.RuleWaiver,
    -- | Re-read on every look, "you" being the stored controller; Nothing waives unconditionally.
    while :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
