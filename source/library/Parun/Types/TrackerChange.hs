{-# LANGUAGE Safe #-}

module Parun.Types.TrackerChange where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.TrackerPlace as TrackerPlace

-- | The number a place on an object's printed tracker holds became another
-- (Object.tracker), with the number before and the number after.
data TrackerChange = MkTrackerChange
  { object :: ObjectId.ObjectId,
    place :: TrackerPlace.TrackerPlace PlayerId.PlayerId Natural.Natural,
    before :: Natural.Natural,
    after :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
