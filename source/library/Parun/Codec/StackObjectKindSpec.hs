{-# LANGUAGE Safe #-}

module Parun.Codec.StackObjectKindSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.StackObjectKind as StackObjectKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.StackObjectKind as StackObjectKind

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.StackObjectKind" $ do
  -- CR 112.1's limb, Dormant Gomazoa's.
  Spec.it s "Spell" $
    CommonSpec.assertCodec
      s
      StackObjectKind.codec
      StackObjectKind.Spell
      " \"Spell\" "
  -- CR 113.3b's limb, which CR 602.2b routes through the same targeting step.
  Spec.it s "ActivatedAbility" $
    CommonSpec.assertCodec
      s
      StackObjectKind.codec
      StackObjectKind.ActivatedAbility
      " \"ActivatedAbility\" "
  -- CR 113.3c's, which CR 603.3d routes through it as well. Professor Hojo's
  -- "an activated ability" is the printing that tells the two apart.
  Spec.it s "TriggeredAbility" $
    CommonSpec.assertCodec
      s
      StackObjectKind.codec
      StackObjectKind.TriggeredAbility
      " \"TriggeredAbility\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s StackObjectKind.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s StackObjectKind.codec
