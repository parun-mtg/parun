{-# LANGUAGE Safe #-}

module Parun.Codec.LimitsSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Limits as Limits
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Limits as Limits

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Limits" $ do
  Spec.it s "an object limit" $
    CommonSpec.assertCodec s Limits.codec Limits.standard {Limits.objects = 12} " {\"objects\":12} "
  Spec.it s "a repeat limit" $
    CommonSpec.assertCodec s Limits.codec Limits.MkLimits {Limits.objects = 12, Limits.repeats = 3} " {\"objects\":12,\"repeats\":3} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Limits.codec
