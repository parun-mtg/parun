{-# LANGUAGE Safe #-}

module Parun.Codec.LandAllowanceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LandAllowance as LandAllowance
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LandAllowance as LandAllowance
import qualified Parun.Types.Quantity as Quantity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LandAllowance" $ do
  Spec.it s "Additional" $
    CommonSpec.assertCodec
      s
      LandAllowance.codec
      (LandAllowance.Additional (Quantity.Literal 2))
      " {\"type\":\"Additional\",\"value\":{\"type\":\"Literal\",\"value\":2}} "
  Spec.it s "AnyNumber" $
    CommonSpec.assertCodec
      s
      LandAllowance.codec
      LandAllowance.AnyNumber
      " {\"type\":\"AnyNumber\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s LandAllowance.codec
