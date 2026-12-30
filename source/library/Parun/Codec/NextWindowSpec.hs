{-# LANGUAGE Safe #-}

module Parun.Codec.NextWindowSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.NextWindow as NextWindow
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.NextWindow as NextWindow.Type

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NextWindow" $ do
  Spec.it s "CombatPhase" $
    CommonSpec.assertCodec
      s
      NextWindow.codec
      NextWindow.Type.CombatPhase
      " \"CombatPhase\" "
