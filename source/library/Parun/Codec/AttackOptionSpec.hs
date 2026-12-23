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
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s AttackOption.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s AttackOption.codec
