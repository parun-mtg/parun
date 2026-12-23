{-# LANGUAGE Safe #-}

module Parun.Codec.ReadinessSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Readiness as Readiness
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Readiness as Readiness.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Readiness" $ do
  Spec.it s "ready is true" $
    CommonSpec.assertCodec s Readiness.codec Readiness.Type.Ready " true "
  Spec.it s "sick is false" $
    CommonSpec.assertCodec s Readiness.codec Readiness.Type.Sick " false "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Readiness.codec
