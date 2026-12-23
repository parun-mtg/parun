{-# LANGUAGE Safe #-}

module Parun.Codec.HoldsBound where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.BoundReading as BoundReading
import qualified Parun.Codec.Holder as Holder
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.HoldsBound as HoldsBound

-- | Parametric in the filter's codec, which Parun.Codec.Filter supplies.
codec :: (Typeable.Typeable nested) => Codec.Codec nested -> Codec.Codec (HoldsBound.HoldsBound nested)
codec filterCodec =
  Fields.object $
    HoldsBound.MkHoldsBound
      <$> Fields.required "holder" Holder.codec HoldsBound.holder
      <*> Fields.required "reading" BoundReading.codec HoldsBound.reading
      <*> Fields.required "atLeast" Common.natural HoldsBound.atLeast
      <*> Fields.required "slot" SlotName.codec HoldsBound.slot
      <*> Fields.required "filter" filterCodec HoldsBound.filter
