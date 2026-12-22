{-# LANGUAGE Safe #-}

module Parun.Codec.ControllerRelation where

import qualified Data.Text as Text
import qualified Parun.Codec.Neighbor as Neighbor
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.SourcePlayer as SourcePlayer
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.JsonSchema.Schema as Schema
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.PlayerRelation as PlayerRelation.Type
import qualified Parun.Types.SlotName as SlotName

codec :: Codec.Codec ControllerRelation.ControllerRelation
codec =
  Arm.tagged
    tagOf
    ( PlayerRelation.arms ControllerRelation.Related
        <> [ Arm.payload "NamedBySource" SourcePlayer.codec ControllerRelation.NamedBySource (\x -> case x of ControllerRelation.NamedBySource y -> Just y; _ -> Nothing),
             Arm.payload "InSlot" SlotName.codec ControllerRelation.InSlot (\x -> case x of ControllerRelation.InSlot y -> Just y; _ -> Nothing),
             Arm.payload "Among" (Common.set PlayerId.codec) ControllerRelation.Among (\x -> case x of ControllerRelation.Among y -> Just y; _ -> Nothing),
             Arm.payload "Neighbor" neighbor (uncurry ControllerRelation.Neighbor) (\x -> case x of ControllerRelation.Neighbor y z -> Just (y, z); _ -> Nothing)
           ]
    )

tagOf :: ControllerRelation.ControllerRelation -> String
tagOf x = case x of
  ControllerRelation.Related relation -> PlayerRelation.tag relation
  ControllerRelation.NamedBySource {} -> "NamedBySource"
  ControllerRelation.InSlot {} -> "InSlot"
  ControllerRelation.Among {} -> "Among"
  ControllerRelation.Neighbor {} -> "Neighbor"

-- | A neighbor's fields, and the slot naming whose neighbor it is, absent for
-- "you".
neighbor :: Codec.Codec (Neighbor.Neighbor, Maybe SlotName.SlotName)
neighbor =
  Fields.object $
    (,)
      <$> Fields.contramap fst Neighbor.fields
      <*> Fields.optional "of" SlotName.codec snd

-- | 'codec' with its nullary arms written bare, Arm.enum's wire: Filter.HeldBy's
-- and Filter.IsPlayer's relation, which every card spelled as a bare
-- PlayerRelation before the wrapper.
-- Reads the tagged object too.
bare :: Codec.Codec ControllerRelation.ControllerRelation
bare =
  let nullaryTags = fmap PlayerRelation.tag [minBound .. maxBound :: PlayerRelation.Type.PlayerRelation]
   in codec
        { Codec.encode = \x -> case x of
            ControllerRelation.Related relation -> Codec.encode PlayerRelation.codec relation
            ControllerRelation.NamedBySource {} -> Codec.encode codec x
            ControllerRelation.InSlot {} -> Codec.encode codec x
            ControllerRelation.Among {} -> Codec.encode codec x
            ControllerRelation.Neighbor {} -> Codec.encode codec x,
          Codec.decode = \value -> case value of
            Value.String _ -> Codec.decode codec . Common.nullary . Text.unpack =<< Common.asText value
            _ -> Codec.decode codec value,
          Codec.schema = fmap (\tagged -> Schema.oneOf [Schema.oneOf (fmap (Schema.constant . Text.pack) nullaryTags), tagged]) (Codec.schema codec)
        }
