{-# LANGUAGE Safe #-}

module Parun.Codec.Neighbor where

import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.SeatSide as SeatSide
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

codec :: Codec.Codec Neighbor.Neighbor
codec = Fields.object fields

-- | The record's fields, for 'anchored' to write beside its anchor; no @side@
-- is turn order, and @relation@ defaults to any player.
fields :: Fields.Fields Neighbor.Neighbor Neighbor.Neighbor
fields =
  Neighbor.MkNeighbor
    <$> Fields.optional "side" SeatSide.codec Neighbor.side
    <*> Fields.defaulted "relation" PlayerRelation.AnyPlayer PlayerRelation.codec Neighbor.relation

-- | A neighbor's fields, and the slot naming whose neighbor it is, absent for
-- "you".
anchored :: Codec.Codec (Neighbor.Neighbor, Maybe SlotName.SlotName)
anchored =
  Fields.object $
    (,)
      <$> Fields.contramap fst fields
      <*> Fields.optional "of" SlotName.codec snd
