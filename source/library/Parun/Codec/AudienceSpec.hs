{-# LANGUAGE Safe #-}

module Parun.Codec.AudienceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Audience as Audience
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Audience as Audience

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Audience" $ do
  Spec.it s "Everyone" $
    CommonSpec.assertCodec
      s
      Audience.codec
      Audience.Everyone
      " \"Everyone\" "
  Spec.it s "ThatPlayer" $
    CommonSpec.assertCodec
      s
      Audience.codec
      Audience.ThatPlayer
      " \"ThatPlayer\" "
  Spec.it s "Controller" $
    CommonSpec.assertCodec
      s
      Audience.codec
      Audience.Controller
      " \"Controller\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Audience.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Audience.codec
