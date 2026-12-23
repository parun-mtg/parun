{-# LANGUAGE Safe #-}

module Parun.Codec.ScalingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Scaling as Scaling
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scaling as Scaling

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Scaling" $ do
  Spec.it s "Multiply" $
    CommonSpec.assertCodec
      s
      Scaling.codec
      (Scaling.Multiply 2)
      " {\"type\":\"Multiply\",\"value\":2} "
  Spec.it s "AddMore" $
    CommonSpec.assertCodec
      s
      Scaling.codec
      (Scaling.AddMore (Quantity.Literal 1))
      " {\"type\":\"AddMore\",\"value\":{\"type\":\"Literal\",\"value\":1}} "
  Spec.it s "Subtract" $
    CommonSpec.assertCodec
      s
      Scaling.codec
      (Scaling.Subtract 1)
      " {\"type\":\"Subtract\",\"value\":1} "
  Spec.it s "Halve" $
    CommonSpec.assertCodec
      s
      Scaling.codec
      Scaling.Halve
      " {\"type\":\"Halve\"} "
  Spec.it s "Exactly" $
    CommonSpec.assertCodec
      s
      Scaling.codec
      (Scaling.Exactly (Quantity.Literal 1))
      " {\"type\":\"Exactly\",\"value\":{\"type\":\"Literal\",\"value\":1}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Scaling.codec
