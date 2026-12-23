{-# LANGUAGE Safe #-}

module Parun.Codec.CostDirectionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostDirection as CostDirection
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CostDirection as CostDirection

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostDirection" $ do
  Spec.it s "Less" $
    CommonSpec.assertCodec
      s
      CostDirection.codec
      CostDirection.Less
      " \"Less\" "
  Spec.it s "More" $
    CommonSpec.assertCodec
      s
      CostDirection.codec
      CostDirection.More
      " \"More\" "
  Spec.it s "InsteadOfTax" $
    CommonSpec.assertCodec
      s
      CostDirection.codec
      CostDirection.InsteadOfTax
      " \"InsteadOfTax\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CostDirection.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CostDirection.codec
