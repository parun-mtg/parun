{-# LANGUAGE Safe #-}

module Parun.Codec.BindLeaders where

import qualified Parun.Codec.Measure as Measure
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BindLeaders as BindLeaders

codec :: Codec.Codec BindLeaders.BindLeaders
codec =
  Fields.object $
    BindLeaders.MkBindLeaders
      <$> Fields.required "among" SlotName.codec BindLeaders.among
      <*> Fields.required "measure" Measure.codec BindLeaders.measure
      <*> Fields.required "slot" SlotName.codec BindLeaders.slot
