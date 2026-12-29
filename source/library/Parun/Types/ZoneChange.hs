{-# LANGUAGE Safe #-}

module Parun.Types.ZoneChange where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Zone as Zone

-- | One zone-change event (CR 400.7): `object` is the RESULTING object's id in
-- the destination, and `departed` the id the object had in the zone it LEFT,
-- the key Snapshots.lastKnown files its CR 608.2h information under.
--
-- A melded permanent moves as more than one card (CR 713.8, 701.42a):
-- Parun.Types.Moved's `otherArrivals` and `otherDepartures` carry the rest.
--
-- `departed` and `object` are the same value in the PROPOSED event
-- (Parun.Types.ProposedEvent.WouldChangeZone), nothing having moved yet, and
-- diverge only in the RECORDED one.
data ZoneChange = MkZoneChange
  { departed :: ObjectId.ObjectId,
    object :: ObjectId.ObjectId,
    from :: Zone.Zone,
    to :: Zone.Zone
  }
  deriving (Eq, Ord, Show)
