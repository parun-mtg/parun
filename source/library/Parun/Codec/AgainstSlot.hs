{-# LANGUAGE Safe #-}

module Parun.Codec.AgainstSlot where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AgainstSlot as AgainstSlot

-- | The quantity codec is a PARAMETER, since neither module may name the other:
-- Parun.Codec.Quantity passes its own in.
codec :: (Typeable.Typeable quantity) => Codec.Codec quantity -> Codec.Codec (AgainstSlot.AgainstSlot quantity)
codec quantityCodec =
  Fields.object $
    AgainstSlot.MkAgainstSlot
      <$> Fields.required "slot" SlotName.codec AgainstSlot.slot
      <*> Fields.required "quantity" quantityCodec AgainstSlot.quantity
