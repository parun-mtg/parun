{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerInstructionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerInstruction as PlayerInstruction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerInstruction as PlayerInstruction

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerInstruction" $ do
  Spec.it s "FlipCoin" $
    CommonSpec.assertCodec
      s
      PlayerInstruction.codec
      PlayerInstruction.FlipCoin
      " \"FlipCoin\" "
  -- Parun.Codec.DamageKindSpec's reason: Arm.enum derives the arm list from the
  -- type, so this is what would catch a constructor the derivation missed or two
  -- that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PlayerInstruction.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PlayerInstruction.codec
