{-# LANGUAGE Safe #-}

module Parun.Codec.BeginningStepSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.BeginningStep as BeginningStep
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BeginningStep as BeginningStep

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BeginningStep" $ do
  Spec.it s "Untap" $
    CommonSpec.assertCodec
      s
      BeginningStep.codec
      BeginningStep.Untap
      " \"Untap\" "
  Spec.it s "Upkeep" $
    CommonSpec.assertCodec
      s
      BeginningStep.codec
      BeginningStep.Upkeep
      " \"Upkeep\" "
  Spec.it s "DrawStep" $
    CommonSpec.assertCodec
      s
      BeginningStep.codec
      BeginningStep.DrawStep
      " \"DrawStep\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s BeginningStep.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s BeginningStep.codec
