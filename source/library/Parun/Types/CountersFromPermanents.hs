{-# LANGUAGE Safe #-}

module Parun.Types.CountersFromPermanents where

import qualified Parun.Types.CounterSpread as CounterSpread
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.WhichCounters as WhichCounters

-- | CR 118.1's counter removal as a cost aimed at permanents other than the one
-- the cost is on: this many counters of the kind given off the objects the
-- Filter admits, off one the payer chooses or divided among several, per the
-- spread.
--
-- The count is counters: Every is every counter of the kind on every permanent
-- the Filter admits, none included.
data CountersFromPermanents keyword = MkCountersFromPermanents
  { count :: ObjectCount.ObjectCount,
    kind :: WhichCounters.WhichCounters keyword,
    whichPermanent :: Filter.Filter keyword,
    spread :: CounterSpread.CounterSpread,
    -- | Candidates beside the battlefield's permanents, if any: suspended cards, say (CR 702.62b).
    --
    -- (data/scenarios/cost/cr-702-62b-rift-elemental-removes-a-time-counter-from-a-suspended-card-you-own.json)
    partner :: Maybe PermanentPartner.PermanentPartner
  }
  deriving (Eq, Ord, Show)
