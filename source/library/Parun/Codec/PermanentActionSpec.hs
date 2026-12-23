{-# LANGUAGE Safe #-}

module Parun.Codec.PermanentActionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PermanentAction as PermanentAction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PermanentAction as PermanentAction

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PermanentAction" $ do
  Spec.it s "Evolve" $
    CommonSpec.assertCodec
      s
      PermanentAction.codec
      PermanentAction.Evolve
      " \"Evolve\" "
  -- Parun.Codec.DamageKindSpec's reason: Arm.enum derives the arm list from the
  -- type, so this is what would catch a constructor the derivation missed or two
  -- that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PermanentAction.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PermanentAction.codec
