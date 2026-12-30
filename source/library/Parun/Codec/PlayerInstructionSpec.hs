{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerInstructionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerInstruction as PlayerInstruction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerInstruction as PlayerInstruction

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerInstruction" $ do
  Spec.it s "FlipCoin" $
    CommonSpec.assertCodec
      s
      PlayerInstruction.codec
      PlayerInstruction.FlipCoin
      " \"FlipCoin\" "
