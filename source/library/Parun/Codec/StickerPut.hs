{-# LANGUAGE Safe #-}

module Parun.Codec.StickerPut where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.StickerKind as StickerKind
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.StickerPut as StickerPut

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec StickerPut.StickerPut
codec =
  Fields.object $
    StickerPut.MkStickerPut
      <$> Fields.required "placer" PlayerId.codec StickerPut.placer
      <*> Fields.defaulted "object" Nothing (Common.maybe ObjectId.codec) StickerPut.object
      <*> Fields.required "kind" StickerKind.codec StickerPut.kind
