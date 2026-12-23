{-# LANGUAGE Safe #-}

module Parun.Codec.PairedActionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PairedAction as PairedAction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PairedAction as PairedAction

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PairedAction" $ do
  Spec.it s "Crew" $
    CommonSpec.assertCodec
      s
      PairedAction.codec
      PairedAction.Crew
      " \"Crew\" "
  -- Parun.Codec.DamageKindSpec's reason: Arm.enum derives the arm list from the
  -- type, so this is what would catch a constructor the derivation missed or two
  -- that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PairedAction.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PairedAction.codec
