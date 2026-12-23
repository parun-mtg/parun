{-# LANGUAGE Safe #-}

module Parun.Codec.PlaneswalkedFromSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlaneswalkedFrom as PlaneswalkedFrom
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlaneswalkedFrom as PlaneswalkedFrom

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlaneswalkedFrom" $ do
  Spec.it s "APlane" $
    CommonSpec.assertCodec
      s
      PlaneswalkedFrom.codec
      PlaneswalkedFrom.APlane
      " \"APlane\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PlaneswalkedFrom.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PlaneswalkedFrom.codec
