{-# LANGUAGE Safe #-}

module Parun.Codec.PutSticker where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.StickerKind as StickerKind
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PutSticker as PutSticker

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec PutSticker.PutSticker
codec =
  Fields.object $
    PutSticker.MkPutSticker
      <$> Fields.required "player" PlayerRef.codec PutSticker.player
      <*> Fields.required "ref" ObjectRef.codec PutSticker.ref
      <*> Fields.required "kinds" (Common.set StickerKind.codec) PutSticker.kinds
      <*> Fields.defaulted "ticketCap" Nothing (Common.maybe Quantity.codec) PutSticker.ticketCap
      <*> Fields.defaulted "free" False Common.boolean PutSticker.free
      <*> Fields.defaulted "bound" Nothing (Common.maybe SlotName.codec) PutSticker.bound
      <*> Fields.defaulted "optional" False Common.boolean PutSticker.optional
      <*> Fields.defaulted "from" Nothing (Common.maybe ObjectRef.codec) PutSticker.from
