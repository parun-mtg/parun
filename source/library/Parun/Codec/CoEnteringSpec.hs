{-# LANGUAGE Safe #-}

module Parun.Codec.CoEnteringSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CoEntering as CoEntering
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CoEntering as CoEntering

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CoEntering" $ do
  Spec.it s "Unrevealable" $
    CommonSpec.assertCodec s CoEntering.codec CoEntering.Unrevealable " \"Unrevealable\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CoEntering.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CoEntering.codec
