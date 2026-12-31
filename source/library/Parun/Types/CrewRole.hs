{-# LANGUAGE Safe #-}

module Parun.Types.CrewRole where

import qualified Parun.Types.CrewerTrigger as CrewerTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

-- | CR 702.122 / 702.171c / 702.154c: which side of a tap-to-pay relation a
-- trigger watches.
data CrewRole
  = -- | CR 702.122e: the Vehicle, crewed as its crew ability resolves, at this frequency.
    Vehicle TriggerFrequency.TriggerFrequency
  | -- | CR 702.122b / 702.171c: a creature tapped to pay the named keyword's cost, crew or saddle.
    Crewer CrewerTrigger.CrewerTrigger
  | -- | CR 702.154c: the bearer enlisted a creature the Filter matches (Goblin Morale Sergeant).
    Enlister (Filter.Filter Keyword.Keyword)
  deriving (Eq, Ord, Show)
