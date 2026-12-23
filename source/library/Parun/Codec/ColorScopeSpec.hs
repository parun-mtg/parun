{-# LANGUAGE Safe #-}

module Parun.Codec.ColorScopeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ColorScope as ColorScope
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ColorScope as ColorScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ColorScope" $ do
  Spec.it s "AsCharacteristic" $
    CommonSpec.assertCodec
      s
      ColorScope.codec
      ColorScope.AsCharacteristic
      " \"AsCharacteristic\" "
  Spec.it s "AsDamageSource" $
    CommonSpec.assertCodec
      s
      ColorScope.codec
      ColorScope.AsDamageSource
      " \"AsDamageSource\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ColorScope.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ColorScope.codec
