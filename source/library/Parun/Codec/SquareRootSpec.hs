{-# LANGUAGE Safe #-}

module Parun.Codec.SquareRootSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SquareRoot as SquareRoot
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.SquareRoot as SquareRoot

-- | Instantiated at 'Quantity.Quantity', Parun.Codec.QuotientSpec's shape and
-- for its reason.
codec :: Codec.Codec (SquareRoot.SquareRoot Quantity.Quantity)
codec = SquareRoot.codec Quantity.codec

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SquareRoot" $ do
  -- CR 107.1a: Xerex Squire's root, rounded up.
  Spec.it s "MkSquareRoot" $
    CommonSpec.assertCodec
      s
      codec
      (SquareRoot.MkSquareRoot {SquareRoot.rounding = Rounding.Up, SquareRoot.quantity = Quantity.Measure Measure.Power})
      " {\"rounding\":\"Up\",\"quantity\":{\"type\":\"Measure\",\"value\":\"Power\"}} "
