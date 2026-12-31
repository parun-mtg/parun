{-# LANGUAGE Safe #-}

module Parun.Codec.Neighbor where

import qualified Data.Text as Text
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.SeatSide as SeatSide
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

codec :: Codec.Codec Neighbor.Neighbor
codec = Fields.objectWith sided fields

-- | Unprinted: a neighbor in turn order anywhere but a PlayerRef, which this
-- refuses.
sided :: Neighbor.Neighbor -> Either Text.Text Neighbor.Neighbor
sided neighbor = case Neighbor.side neighbor of
  Nothing -> Left (Text.pack "Neighbor: only a player reference names the next player in turn order")
  Just _ -> Right neighbor

-- | The record's fields, for 'anchored' to write beside its anchor; no @side@
-- is turn order, and @relation@ defaults to any player.
fields :: Fields.Fields Neighbor.Neighbor Neighbor.Neighbor
fields =
  Neighbor.MkNeighbor
    <$> Fields.optional "side" SeatSide.codec Neighbor.side
    <*> Fields.defaulted "relation" PlayerRelation.AnyPlayer PlayerRelation.codec Neighbor.relation

-- | A neighbor's fields, and the slot naming whose neighbor it is, absent for
-- "you"; the neighbor held to what its carrier admits.
anchored :: (Neighbor.Neighbor -> Either Text.Text Neighbor.Neighbor) -> Codec.Codec (Neighbor.Neighbor, Maybe SlotName.SlotName)
anchored printed =
  Fields.objectWith (\(neighbor, anchor) -> fmap (\admitted -> (admitted, anchor)) (printed neighbor)) $
    (,)
      <$> Fields.contramap fst fields
      <*> Fields.optional "of" SlotName.codec snd
