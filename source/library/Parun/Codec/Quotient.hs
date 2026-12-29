{-# LANGUAGE Safe #-}

module Parun.Codec.Quotient where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Rounding as Rounding
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Quotient as Quotient

-- | The quantity codec is a PARAMETER, since neither module may name the other:
-- Parun.Codec.Quantity passes its own in.
codec :: (Typeable.Typeable quantity) => Codec.Codec quantity -> Codec.Codec (Quotient.Quotient quantity)
codec quantityCodec =
  Fields.object $
    Quotient.MkQuotient
      <$> Fields.required "rounding" Rounding.codec Quotient.rounding
      <*> Fields.required "quantity" quantityCodec Quotient.quantity
      <*> Fields.required "divisor" quantityCodec Quotient.divisor
