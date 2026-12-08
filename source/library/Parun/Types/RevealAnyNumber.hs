{-# LANGUAGE Safe #-}

module Parun.Types.RevealAnyNumber where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CoEntering as CoEntering
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 614.1c's as-enters reveal from hand: which cards may be revealed, and how
-- many +1/+1 counters the entering permanent takes per card revealed.
data RevealAnyNumber = MkRevealAnyNumber
  { -- | The cards in the controller's hand that may be revealed, matched with
    -- the ENTERING object as the source: CR 702.38a's amplify offers
    -- Filter.Shares CreatureType Source, Arsenal Thresher an artifact card.
    filter :: Filter.Filter Keyword.Keyword,
    -- | CR 702.38a's amplify N: how many +1/+1 counters each revealed card buys
    -- (1 for Arsenal Thresher).
    each :: Natural.Natural,
    -- | Whether a card entering beside the revealing permanent may be shown:
    -- Arsenal Thresher's may, amplify's may not (CR 702.38a).
    coEntering :: CoEntering.CoEntering
  }
  deriving (Eq, Ord, Show)
