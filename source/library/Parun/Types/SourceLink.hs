{-# LANGUAGE Safe #-}

module Parun.Types.SourceLink where

-- | How an object is linked to the source of an ability reading it, off a
-- Parun.Types.Links map.
data SourceLink
  = -- | CR 400.7 / 701.72c: an effect of the source put it onto the battlefield or assimilated it.
    EnteredWith
  | -- | It is hosted at the source, a Realm (Immersturm Battlefield).
    HostedAt
  | -- | CR 702.26: an effect of the source has phased it out, as this object (Ferris Wheel).
    PhasedOutWith
  deriving (Bounded, Enum, Eq, Ord, Show)
