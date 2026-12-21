{-# LANGUAGE Safe #-}

module Parun.Codec.PlacedSticker where

import qualified Parun.Codec.Label as Label
import qualified Parun.Codec.StickerKind as StickerKind
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlacedSticker as PlacedSticker

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec PlacedSticker.PlacedSticker
codec =
  Fields.object $
    PlacedSticker.MkPlacedSticker
      <$> Fields.required "owner" Label.codec PlacedSticker.owner
      <*> Fields.required "sheet" Common.natural PlacedSticker.sheet
      <*> Fields.required "kind" StickerKind.codec PlacedSticker.kind
      <*> Fields.required "index" Common.natural PlacedSticker.index
      <*> Fields.defaulted "position" Nothing (Common.maybe Common.natural) PlacedSticker.position
