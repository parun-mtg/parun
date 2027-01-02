{-# LANGUAGE Safe #-}

module Parun.Codec.PlayPermissionOriginSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayPermissionOrigin as PlayPermissionOrigin

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayPermissionOrigin" $ do
  Spec.it s "Adventure" $
    CommonSpec.assertCodec
      s
      PlayPermissionOrigin.codec
      PlayPermissionOrigin.Adventure
      " \"Adventure\" "
  Spec.it s "Granted" $
    CommonSpec.assertCodec
      s
      PlayPermissionOrigin.codec
      PlayPermissionOrigin.Granted
      " \"Granted\" "
