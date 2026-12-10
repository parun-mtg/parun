{-# LANGUAGE Safe #-}

module Parun.Codec.GameExitSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.GameExit as GameExit
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.GameExit as GameExit

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GameExit" $ do
  Spec.it s "OwnerLeft" $
    Common.assertCodec s GameExit.codec GameExit.OwnerLeft " \"OwnerLeft\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s GameExit.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s GameExit.codec
