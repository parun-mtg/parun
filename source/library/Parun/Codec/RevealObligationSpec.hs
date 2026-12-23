{-# LANGUAGE Safe #-}

module Parun.Codec.RevealObligationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RevealObligation as RevealObligation
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RevealObligation as RevealObligation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RevealObligation" $ do
  Spec.it s "Mandatory" $
    CommonSpec.assertCodec
      s
      RevealObligation.codec
      RevealObligation.Mandatory
      " \"Mandatory\" "
  Spec.it s "Optional" $
    CommonSpec.assertCodec
      s
      RevealObligation.codec
      RevealObligation.Optional
      " \"Optional\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives the
  -- arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s RevealObligation.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s RevealObligation.codec
