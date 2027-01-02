{-# LANGUAGE Safe #-}

module Parun.Codec.Becoming where

import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.SetPowerToughness as SetPowerToughness
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Becoming as Becoming

codec :: Codec.Codec Becoming.Becoming
codec =
  Fields.object $
    Becoming.MkBecoming
      <$> Fields.required "size" (SetPowerToughness.codec Common.integer) Becoming.size
      <*> Fields.required "colors" (Common.set Color.codec) Becoming.colors
      <*> Fields.required "creatureType" Subtype.codec Becoming.creatureType
