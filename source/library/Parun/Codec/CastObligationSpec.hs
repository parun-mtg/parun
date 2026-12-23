{-# LANGUAGE Safe #-}

module Parun.Codec.CastObligationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CastObligation as CastObligation
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CastObligation as CastObligation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CastObligation" $ do
  Spec.it s "Mandatory" $
    CommonSpec.assertCodec
      s
      CastObligation.codec
      CastObligation.Mandatory
      " \"Mandatory\" "
  Spec.it s "Optional" $
    CommonSpec.assertCodec
      s
      CastObligation.codec
      CastObligation.Optional
      " \"Optional\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives the
  -- arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CastObligation.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s CastObligation.codec
