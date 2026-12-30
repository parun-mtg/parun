{-# LANGUAGE Safe #-}

module Parun.Codec.ControlSpanSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ControlSpan as ControlSpan
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControlSpan as ControlSpan

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ControlSpan" $ do
  Spec.it s "NextCombatPhase" $
    CommonSpec.assertCodec
      s
      ControlSpan.codec
      ControlSpan.NextCombatPhase
      " \"NextCombatPhase\" "
