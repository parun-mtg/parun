{-# LANGUAGE Safe #-}

module Parun.Types.VentureMarkerEntered where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RoomIndex as RoomIndex

-- | CR 309.4c: a player moved their venture marker into a room of this dungeon card.

-- The room index alone names nothing: two players may be in room 1 of two
-- different dungeons.
data VentureMarkerEntered = MkVentureMarkerEntered
  { player :: PlayerId.PlayerId,
    dungeon :: ObjectId.ObjectId,
    room :: RoomIndex.RoomIndex
  }
  deriving (Eq, Ord, Show)
