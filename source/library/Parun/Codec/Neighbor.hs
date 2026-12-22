{-# LANGUAGE Safe #-}

module Parun.Codec.Neighbor where

import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.SeatSide as SeatSide
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.PlayerRelation as PlayerRelation

codec :: Codec.Codec Neighbor.Neighbor
codec = Fields.object fields

-- | The record's fields, for Parun.Codec.ControllerRelation to write beside
-- its anchor; @relation@ defaults to any player.
fields :: Fields.Fields Neighbor.Neighbor Neighbor.Neighbor
fields =
  Neighbor.MkNeighbor
    <$> Fields.required "side" SeatSide.codec Neighbor.side
    <*> Fields.defaulted "relation" PlayerRelation.AnyPlayer PlayerRelation.codec Neighbor.relation
