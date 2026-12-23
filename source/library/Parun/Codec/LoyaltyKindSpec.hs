{-# LANGUAGE Safe #-}

module Parun.Codec.LoyaltyKindSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LoyaltyKind as LoyaltyKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LoyaltyKind as LoyaltyKind

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LoyaltyKind" $ do
  Spec.it s "LoyaltyAbility" $
    CommonSpec.assertCodec
      s
      LoyaltyKind.codec
      LoyaltyKind.LoyaltyAbility
      " \"LoyaltyAbility\" "

  Spec.it s "NonLoyaltyAbility" $
    CommonSpec.assertCodec
      s
      LoyaltyKind.codec
      LoyaltyKind.NonLoyaltyAbility
      " \"NonLoyaltyAbility\" "

  -- Exhaustive where the two above are literal, Parun.Codec.AbilityKindSpec's
  -- posture: Arm.enum derives its arms from the type.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s LoyaltyKind.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LoyaltyKind.codec
