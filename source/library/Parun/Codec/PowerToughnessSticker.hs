{-# LANGUAGE Safe #-}

module Parun.Codec.PowerToughnessSticker where

import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PowerToughnessSticker as PowerToughnessSticker

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec PowerToughnessSticker.PowerToughnessSticker
codec =
  Fields.object $
    PowerToughnessSticker.MkPowerToughnessSticker
      <$> Fields.required "tickets" Common.natural PowerToughnessSticker.tickets
      <*> Fields.required "power" Common.integer PowerToughnessSticker.power
      <*> Fields.required "toughness" Common.integer PowerToughnessSticker.toughness
