{-# LANGUAGE Safe #-}

module Parun.Codec.EntrySticker where

import qualified Parun.Codec.StickerKind as StickerKind
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EntrySticker as EntrySticker

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec EntrySticker.EntrySticker
codec =
  Fields.object $
    EntrySticker.MkEntrySticker
      <$> Fields.required "kind" StickerKind.codec EntrySticker.kind
      <*> Fields.defaulted "optional" False Common.boolean EntrySticker.optional
