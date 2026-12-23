{-# LANGUAGE Safe #-}

module Parun.Codec.PermissionLimitSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PermissionLimit as PermissionLimit
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PermissionLimit as PermissionLimit

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PermissionLimit" $ do
  Spec.it s "Unlimited" $
    CommonSpec.assertCodec
      s
      PermissionLimit.codec
      PermissionLimit.Unlimited
      " \"Unlimited\" "
  Spec.it s "OnceEachTurn" $
    CommonSpec.assertCodec
      s
      PermissionLimit.codec
      PermissionLimit.OnceEachTurn
      " \"OnceEachTurn\" "
  Spec.it s "OnceEachOfYourTurns" $
    CommonSpec.assertCodec
      s
      PermissionLimit.codec
      PermissionLimit.OnceEachOfYourTurns
      " \"OnceEachOfYourTurns\" "
  Spec.it s "OncePerEffect" $
    CommonSpec.assertCodec
      s
      PermissionLimit.codec
      PermissionLimit.OncePerEffect
      " \"OncePerEffect\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives the
  -- arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PermissionLimit.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PermissionLimit.codec
