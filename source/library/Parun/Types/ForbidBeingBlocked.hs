{-# LANGUAGE Safe #-}

module Parun.Types.ForbidBeingBlocked where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | The payload of Parun.Types.Effect's ForbidBeingBlocked arm: CR 509.1b's
-- restriction that no creature 'blockers' describes, read in the ATTACKER's
-- context, may block the attackers 'affected' describes.
--
-- A class and never a named set (CR 611.2c): it reaches creatures that were not
-- on the battlefield when it began. A named target is an IsBound 'affected',
-- which Parun.Engine.Resolve.Common.storedClass bakes. An effect rather than a
-- granted ability, so a later Humility (CR 613.1f) leaves it
-- (ghirapur-guide-s-restriction-outlasts-humility).
data ForbidBeingBlocked = MkForbidBeingBlocked
  { duration :: Duration.Duration,
    affected :: Filter.Filter Keyword.Keyword,
    blockers :: Filter.Filter Keyword.Keyword,
    -- | How many creatures may still block each such attacker; 0 is the outright restriction.
    allowed :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
