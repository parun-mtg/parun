{-# LANGUAGE Safe #-}

module Parun.Codec.DamageKindSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DamageKind as DamageKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DamageKind as DamageKind

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DamageKind" $ do
  Spec.it s "Combat" $
    CommonSpec.assertCodec
      s
      DamageKind.codec
      DamageKind.Combat
      " \"Combat\" "
  Spec.it s "Noncombat" $
    CommonSpec.assertCodec
      s
      DamageKind.codec
      DamageKind.Noncombat
      " \"Noncombat\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s DamageKind.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s DamageKind.codec
