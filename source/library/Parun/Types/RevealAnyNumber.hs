{-# LANGUAGE Safe #-}

module Parun.Types.RevealAnyNumber where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CoEntering as CoEntering
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 614.1c's as-enters reveal from hand: which cards may be revealed, and how
-- many +1/+1 counters the entering permanent takes per card revealed.
data RevealAnyNumber = MkRevealAnyNumber
  { -- | The cards in hand that may be revealed, matched with the ENTERING object as the source.
    filter :: Filter.Filter Keyword.Keyword,
    -- | CR 702.38a: how many +1/+1 counters each revealed card buys.
    each :: Natural.Natural,
    -- | CR 702.38a: whether a card entering beside the revealing permanent may be shown.
    coEntering :: CoEntering.CoEntering
  }
  deriving (Eq, Ord, Show)
