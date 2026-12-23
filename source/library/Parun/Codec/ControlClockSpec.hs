{-# LANGUAGE Safe #-}

module Parun.Codec.ControlClockSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ControlClock as ControlClock
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControlClock as ControlClock

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ControlClock" $ do
  Spec.it s "Gained" $
    CommonSpec.assertCodec
      s
      ControlClock.codec
      ControlClock.Gained
      " \"Gained\" "
  Spec.it s "SinceLastUpkeep" $
    CommonSpec.assertCodec
      s
      ControlClock.codec
      ControlClock.SinceLastUpkeep
      " \"SinceLastUpkeep\" "
  -- Parun.Codec.DamageDirectionSpec's reason: Arm.enum derives the arm list from
  -- the type, so this is what would catch a constructor the derivation missed.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ControlClock.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ControlClock.codec
