{-# LANGUAGE Safe #-}

module Parun.Types.ObjectLink where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.SeatSide as SeatSide

-- | A relation from an object a seat sees to another, carried on the dependent
-- end only (Parun.Types.ObjectView.links), but for a pairing, which each end
-- carries.
data ObjectLink
  = -- | CR 607.2a: exiled with that permanent, by one of its abilities.
    ExiledWith ObjectId.ObjectId
  | -- | CR 610.3 / 610.4: moved or phased out until that permanent leaves the battlefield.
    ReturnsWhenLeaves ObjectId.ObjectId
  | -- | CR 702.55b: haunts that creature.
    Haunts ObjectId.ObjectId
  | -- | CR 702.99b: encoded on that creature.
    EncodedOn ObjectId.ObjectId
  | -- | Hosted at that Realm (Immersturm Battlefield).
    HostedAt ObjectId.ObjectId
  | -- | CR 702.26: phased out at some time by that permanent's ability (Ferris Wheel).
    PhasedOutWith ObjectId.ObjectId
  | -- | CR 702.95b: paired with that creature.
    PairedWith ObjectId.ObjectId
  | -- | CR 723.3c: the prepared copy of that permanent's prepare spell.
    PreparedCopyOf ObjectId.ObjectId
  | -- | CR 607.1d / 201.5a: an emblem or token that object's ability created.
    CreatedBy ObjectId.ObjectId
  | -- | Put to this side of that permanent (Problematic Volcano).
    SideOf SeatSide.SeatSide ObjectId.ObjectId
  deriving (Eq, Ord, Show)
