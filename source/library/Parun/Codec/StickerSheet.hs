{-# LANGUAGE Safe #-}

module Parun.Codec.StickerSheet where

import qualified Parun.Codec.AbilitySticker as AbilitySticker
import qualified Parun.Codec.PowerToughnessSticker as PowerToughnessSticker
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.StickerSheet as StickerSheet

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec StickerSheet.StickerSheet
codec =
  Fields.object $
    StickerSheet.MkStickerSheet
      <$> Fields.required "number" Common.natural StickerSheet.number
      <*> Fields.required "name" Common.text StickerSheet.name
      <*> Fields.required "names" (Common.seq Common.text) StickerSheet.names
      <*> Fields.required "art" Common.natural StickerSheet.art
      <*> Fields.required "abilities" (Common.seq AbilitySticker.codec) StickerSheet.abilities
      <*> Fields.required "powerToughness" (Common.seq PowerToughnessSticker.codec) StickerSheet.powerToughness
      <*> Fields.defaulted "oracleText" Nothing (Common.maybe Common.text) StickerSheet.oracleText
