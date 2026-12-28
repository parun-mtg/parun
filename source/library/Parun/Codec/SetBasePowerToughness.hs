{-# LANGUAGE Safe #-}

module Parun.Codec.SetBasePowerToughness where

import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness

codec :: Codec.Codec SetBasePowerToughness.SetBasePowerToughness
codec =
  Fields.object $
    SetBasePowerToughness.MkSetBasePowerToughness
      <$> Fields.defaulted "power" Nothing (Common.maybe Quantity.codec) SetBasePowerToughness.power
      <*> Fields.defaulted "toughness" Nothing (Common.maybe Quantity.codec) SetBasePowerToughness.toughness
