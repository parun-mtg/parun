{-# LANGUAGE Safe #-}

module Parun.Codec.GameExitSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.GameExit as GameExit
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.GameExit as GameExit

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GameExit" $ do
  Spec.it s "OwnerLeft" $
    CommonSpec.assertCodec s GameExit.codec GameExit.OwnerLeft " \"OwnerLeft\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s GameExit.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s GameExit.codec
