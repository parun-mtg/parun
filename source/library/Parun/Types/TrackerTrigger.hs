{-# LANGUAGE Safe #-}

module Parun.Types.TrackerTrigger where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TrackerPlace as TrackerPlace

-- | A place on the bearer's own tracker came to hold another number, each
-- bound asked only where it is given.
data TrackerTrigger = MkTrackerTrigger
  { place :: TrackerPlace.TrackerPlace PlayerRelation.PlayerRelation Natural.Natural,
    -- | The number it held before ("moves from").
    from :: Maybe Natural.Natural,
    -- | The number it holds now ("hits").
    to :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
