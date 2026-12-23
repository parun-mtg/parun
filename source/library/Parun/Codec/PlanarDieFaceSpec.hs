{-# LANGUAGE Safe #-}

module Parun.Codec.PlanarDieFaceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlanarDieFace as PlanarDieFace
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlanarDieFace as PlanarDieFace

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlanarDieFace" $ do
  Spec.it s "Chaos" $
    CommonSpec.assertCodec
      s
      PlanarDieFace.codec
      PlanarDieFace.Chaos
      " \"Chaos\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PlanarDieFace.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PlanarDieFace.codec
