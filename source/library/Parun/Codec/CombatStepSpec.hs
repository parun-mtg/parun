{-# LANGUAGE Safe #-}

module Parun.Codec.CombatStepSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CombatStep as CombatStep
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CombatStep as CombatStep

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CombatStep" $ do
  Spec.it s "BeginningOfCombat" $
    CommonSpec.assertCodec
      s
      CombatStep.codec
      CombatStep.BeginningOfCombat
      " \"BeginningOfCombat\" "
  Spec.it s "DeclareAttackers" $
    CommonSpec.assertCodec
      s
      CombatStep.codec
      CombatStep.DeclareAttackers
      " \"DeclareAttackers\" "
  Spec.it s "DeclareBlockers" $
    CommonSpec.assertCodec
      s
      CombatStep.codec
      CombatStep.DeclareBlockers
      " \"DeclareBlockers\" "
  Spec.it s "CombatDamage" $
    CommonSpec.assertCodec
      s
      CombatStep.codec
      CombatStep.CombatDamage
      " \"CombatDamage\" "
  Spec.it s "EndOfCombat" $
    CommonSpec.assertCodec
      s
      CombatStep.codec
      CombatStep.EndOfCombat
      " \"EndOfCombat\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CombatStep.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s CombatStep.codec
