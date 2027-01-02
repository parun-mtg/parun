{-# LANGUAGE Safe #-}

module Parun.Codec.SquareRoot where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Rounding as Rounding
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.SquareRoot as SquareRoot

-- | Parun.Codec.Quotient's shape and, for its reason, taking the quantity codec
-- as a parameter.
codec :: (Typeable.Typeable quantity) => Codec.Codec quantity -> Codec.Codec (SquareRoot.SquareRoot quantity)
codec quantityCodec =
  Fields.object $
    SquareRoot.MkSquareRoot
      <$> Fields.required "rounding" Rounding.codec SquareRoot.rounding
      <*> Fields.required "quantity" quantityCodec SquareRoot.quantity
