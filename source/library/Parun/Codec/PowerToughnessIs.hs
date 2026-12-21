{-# LANGUAGE Safe #-}

module Parun.Codec.PowerToughnessIs where

import qualified Parun.Codec.Reference as Reference
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PowerToughnessIs as PowerToughnessIs

codec :: Codec.Codec PowerToughnessIs.PowerToughnessIs
codec =
  Fields.object $
    PowerToughnessIs.MkPowerToughnessIs
      <$> Fields.required "object" Reference.codec PowerToughnessIs.object
      <*> Fields.required "power" Common.integer PowerToughnessIs.power
      <*> Fields.required "toughness" Common.integer PowerToughnessIs.toughness
