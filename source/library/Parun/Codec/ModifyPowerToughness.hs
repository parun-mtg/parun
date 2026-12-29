{-# LANGUAGE Safe #-}

module Parun.Codec.ModifyPowerToughness where

import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness

codec :: Codec.Codec ModifyPowerToughness.ModifyPowerToughness
codec =
  Fields.object $
    ModifyPowerToughness.MkModifyPowerToughness
      <$> Fields.required "power" Quantity.codec ModifyPowerToughness.power
      <*> Fields.required "toughness" Quantity.codec ModifyPowerToughness.toughness
