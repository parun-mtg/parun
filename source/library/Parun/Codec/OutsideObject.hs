{-# LANGUAGE Safe #-}

module Parun.Codec.OutsideObject where

import qualified Parun.Codec.ComponentCard as ComponentCard
import qualified Parun.Codec.Facing as Facing
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.PrintingId as PrintingId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Facing as Facing.Type
import qualified Parun.Types.OutsideObject as OutsideObject

-- | A bare object keyed by the record's field names, mirroring
-- Parun.Codec.Amass's shape.
codec :: Codec.Codec OutsideObject.OutsideObject
codec =
  Fields.object $
    OutsideObject.MkOutsideObject
      <$> Fields.required "owner" PlayerId.codec OutsideObject.owner
      <*> Fields.required "printing" PrintingId.codec OutsideObject.printing
      <*> Fields.defaulted "facing" Facing.Type.FaceUp Facing.codec OutsideObject.facing
      <*> Fields.required "cards" (Common.nonEmpty ComponentCard.codec) OutsideObject.cards
