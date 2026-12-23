{-# LANGUAGE Safe #-}

module Parun.Codec.IllegalTargetSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.IllegalTarget as IllegalTarget
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.IllegalTarget as IllegalTarget

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.IllegalTarget" $ do
  Spec.it s "StillResolves" $
    CommonSpec.assertCodec
      s
      IllegalTarget.codec
      IllegalTarget.StillResolves
      " \"StillResolves\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s IllegalTarget.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s IllegalTarget.codec
