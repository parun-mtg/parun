{-# LANGUAGE Safe #-}

module Parun.Codec.ControllerGrantSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ControllerGrant as ControllerGrant
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControllerGrant as ControllerGrant

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ControllerGrant" $ do
  Spec.it s "SpeedBeyondFour" $
    CommonSpec.assertCodec
      s
      ControllerGrant.codec
      ControllerGrant.SpeedBeyondFour
      " \"SpeedBeyondFour\" "
