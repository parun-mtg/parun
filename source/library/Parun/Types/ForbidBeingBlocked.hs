{-# LANGUAGE Safe #-}

module Parun.Types.ForbidBeingBlocked where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | The payload of Parun.Types.Effect's ForbidBeingBlocked arm: CR 509.1b's
-- restriction that no creature 'blockers' describes may block the attackers
-- 'affected' describes, for this duration. 'blockers' is read in the ATTACKER's
-- context (Space Beleren's "only by creatures in the same sector").
--
-- A class and never a named set (CR 611.2c): it reaches creatures that were not
-- on the battlefield when it began. "Target creature can't be blocked this
-- turn" names its target with an IsBound 'affected', which
-- Parun.Engine.Resolve.Common.storedClass bakes. That is an effect rather than
-- a granted Parun.Types.CantBeBlockedBy, so a later Humility (CR 613.1f) leaves
-- it: the ghirapur-guide-s-restriction-outlasts-humility scenario.
data ForbidBeingBlocked = MkForbidBeingBlocked
  { duration :: Duration.Duration,
    affected :: Filter.Filter Keyword.Keyword,
    blockers :: Filter.Filter Keyword.Keyword,
    -- | How many creatures may still block each such attacker: 1 is "can't be
    -- blocked by more than one creature" (Glorfindel, Dauntless Rescuer), and 0
    -- the outright restriction.
    allowed :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
