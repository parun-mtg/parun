{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerActionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerAction as PlayerAction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerAction as PlayerAction

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerAction" $ do
  Spec.it s "Scry" $
    CommonSpec.assertCodec
      s
      PlayerAction.codec
      PlayerAction.Scry
      " \"Scry\" "
  -- Parun.Codec.DamageKindSpec's reason: Arm.enum derives the arm list from the
  -- type, so this is what would catch a constructor the derivation missed or two
  -- that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PlayerAction.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PlayerAction.codec
