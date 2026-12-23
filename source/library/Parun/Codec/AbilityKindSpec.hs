{-# LANGUAGE Safe #-}

module Parun.Codec.AbilityKindSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AbilityKind as AbilityKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityKind as AbilityKind

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AbilityKind" $ do
  Spec.it s "ManaAbility" $
    CommonSpec.assertCodec
      s
      AbilityKind.codec
      AbilityKind.ManaAbility
      " \"ManaAbility\" "

  Spec.it s "NonManaAbility" $
    CommonSpec.assertCodec
      s
      AbilityKind.codec
      AbilityKind.NonManaAbility
      " \"NonManaAbility\" "

  -- Exhaustive where the two above are literal, Parun.Codec.KeywordFamilySpec's
  -- posture: Arm.enum derives its arms from the type.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s AbilityKind.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AbilityKind.codec
