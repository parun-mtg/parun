{-# LANGUAGE Safe #-}

module Parun.Codec.PermissionVerbSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PermissionVerb as PermissionVerb
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PermissionVerb as PermissionVerb

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PermissionVerb" $ do
  Spec.it s "Cast" $
    CommonSpec.assertCodec
      s
      PermissionVerb.codec
      PermissionVerb.Cast
      " \"Cast\" "
  Spec.it s "Play" $
    CommonSpec.assertCodec
      s
      PermissionVerb.codec
      PermissionVerb.Play
      " \"Play\" "
  Spec.it s "CastAsAdventure" $
    CommonSpec.assertCodec
      s
      PermissionVerb.codec
      PermissionVerb.CastAsAdventure
      " \"CastAsAdventure\" "
  Spec.it s "PlayLand" $
    CommonSpec.assertCodec
      s
      PermissionVerb.codec
      PermissionVerb.PlayLand
      " \"PlayLand\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PermissionVerb.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PermissionVerb.codec
