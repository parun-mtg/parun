{-# LANGUAGE Safe #-}

module Parun.Codec.ColorScopeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ColorScope as ColorScope
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.ColorScope as ColorScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ColorScope" $ do
  Spec.it s "AsCharacteristic" $
    Common.assertCodec
      s
      ColorScope.codec
      ColorScope.AsCharacteristic
      " \"AsCharacteristic\" "
  Spec.it s "AsDamageSource" $
    Common.assertCodec
      s
      ColorScope.codec
      ColorScope.AsDamageSource
      " \"AsDamageSource\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s ColorScope.codec
  Spec.it s "has a schema" $
    Common.assertHasSchema s ColorScope.codec
