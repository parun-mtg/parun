{-# LANGUAGE Safe #-}

module Parun.Codec.Bolster where

import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Bolster as Bolster

-- | A bare object keyed by the record's field names, the slot elided when
-- absent as Parun.Codec.Blight's is.
codec :: Codec.Codec Bolster.Bolster
codec =
  Fields.object $
    Bolster.MkBolster
      <$> Fields.required "quantity" Quantity.codec Bolster.quantity
      <*> Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) Bolster.slot
