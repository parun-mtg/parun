{-# LANGUAGE Safe #-}

module Parun.Codec.PlayPermissionOriginSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayPermissionOrigin as PlayPermissionOrigin

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayPermissionOrigin" $ do
  -- CR 716.3d, whose last clause is the only thing that asks which rule granted
  -- the permission.
  Spec.it s "Adventure" $
    CommonSpec.assertCodec
      s
      PlayPermissionOrigin.codec
      PlayPermissionOrigin.Adventure
      " \"Adventure\" "
  -- CR 601.3, via Effect.GrantPlayFromExile: no Adventure exclusion rides here.
  Spec.it s "Granted" $
    CommonSpec.assertCodec
      s
      PlayPermissionOrigin.codec
      PlayPermissionOrigin.Granted
      " \"Granted\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PlayPermissionOrigin.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PlayPermissionOrigin.codec
