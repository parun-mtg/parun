{-# LANGUAGE Safe #-}

module Parun.Codec.RetainedCharacteristicSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RetainedCharacteristic as RetainedCharacteristic
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RetainedCharacteristic as RetainedCharacteristic

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RetainedCharacteristic" $ do
  Spec.it s "Colors" $
    CommonSpec.assertCodec
      s
      RetainedCharacteristic.codec
      RetainedCharacteristic.Colors
      " \"Colors\" "
  Spec.it s "Supertypes" $
    CommonSpec.assertCodec
      s
      RetainedCharacteristic.codec
      RetainedCharacteristic.Supertypes
      " \"Supertypes\" "
  Spec.it s "Name" $
    CommonSpec.assertCodec
      s
      RetainedCharacteristic.codec
      RetainedCharacteristic.Name
      " \"Name\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s RetainedCharacteristic.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s RetainedCharacteristic.codec
