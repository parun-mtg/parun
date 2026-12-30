{-# LANGUAGE Safe #-}

module Parun.Types.ZoneChange where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Zone as Zone

-- | CR 400.7: one zone-change event. `object` is the resulting object's id in
-- the destination, and `departed` the id it had in the zone it left, the key
-- Snapshots.lastKnown files its CR 608.2h information under.
--
-- The two are equal in the proposed event
-- (Parun.Types.ProposedEvent.WouldChangeZone), nothing having moved yet. A
-- melded permanent's other card is in Parun.Types.Moved (CR 713.8).
data ZoneChange = MkZoneChange
  { departed :: ObjectId.ObjectId,
    object :: ObjectId.ObjectId,
    from :: Zone.Zone,
    to :: Zone.Zone
  }
  deriving (Eq, Ord, Show)
