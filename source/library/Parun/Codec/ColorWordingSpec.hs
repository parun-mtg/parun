{-# LANGUAGE Safe #-}

module Parun.Codec.ColorWordingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ColorWording as ColorWording
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ColorWording as ColorWording

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ColorWording" $ do
  Spec.it s "Written" $
    CommonSpec.assertCodec s ColorWording.codec ColorWording.Written " \"Written\" "
  Spec.it s "Unwritten" $
    CommonSpec.assertCodec s ColorWording.codec ColorWording.Unwritten " \"Unwritten\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ColorWording.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ColorWording.codec
