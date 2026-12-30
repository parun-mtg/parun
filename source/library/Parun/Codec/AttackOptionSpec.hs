{-# LANGUAGE Safe #-}

module Parun.Codec.AttackOptionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackOption as AttackOption
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackOption as AttackOption

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttackOption" $ do
  Spec.it s "MultiplePlayers" $
    CommonSpec.assertCodec
      s
      AttackOption.codec
      AttackOption.MultiplePlayers
      " \"MultiplePlayers\" "
  Spec.it s "Leftward" $
    CommonSpec.assertCodec
      s
      AttackOption.codec
      AttackOption.Leftward
      " \"Leftward\" "
  Spec.it s "Rightward" $
    CommonSpec.assertCodec
      s
      AttackOption.codec
      AttackOption.Rightward
      " \"Rightward\" "
