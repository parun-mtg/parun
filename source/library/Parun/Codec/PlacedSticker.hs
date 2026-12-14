{-# LANGUAGE ApplicativeDo #-}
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
codec = Fields.object $ do
  owner <- Fields.required "owner" Label.codec PlacedSticker.owner
  sheet <- Fields.required "sheet" Common.natural PlacedSticker.sheet
  kind <- Fields.required "kind" StickerKind.codec PlacedSticker.kind
  index <- Fields.required "index" Common.natural PlacedSticker.index
  position <- Fields.defaulted "position" Nothing (Common.maybe Common.natural) PlacedSticker.position
  pure
    PlacedSticker.MkPlacedSticker
      { PlacedSticker.owner = owner,
        PlacedSticker.sheet = sheet,
        PlacedSticker.kind = kind,
        PlacedSticker.index = index,
        PlacedSticker.position = position
      }
