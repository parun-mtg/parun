{-# LANGUAGE Safe #-}

module Parun.Codec.StickerRef where

import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.StickerKind as StickerKind
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.StickerRef as StickerRef

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec StickerRef.StickerRef
codec =
  Fields.object $
    StickerRef.MkStickerRef
      <$> Fields.required "owner" PlayerId.codec StickerRef.owner
      <*> Fields.required "sheet" Common.natural StickerRef.sheet
      <*> Fields.required "kind" StickerKind.codec StickerRef.kind
      <*> Fields.required "index" Common.natural StickerRef.index
