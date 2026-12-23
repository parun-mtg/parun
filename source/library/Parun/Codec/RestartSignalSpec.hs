{-# LANGUAGE Safe #-}

module Parun.Codec.RestartSignalSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RestartSignal as RestartSignal
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RestartSignal as RestartSignal

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RestartSignal" $ do
  Spec.it s "Playing" $
    CommonSpec.assertCodec
      s
      RestartSignal.codec
      RestartSignal.Playing
      " \"Playing\" "
  Spec.it s "Restarted" $
    CommonSpec.assertCodec
      s
      RestartSignal.codec
      RestartSignal.Restarted
      " \"Restarted\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s RestartSignal.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s RestartSignal.codec
