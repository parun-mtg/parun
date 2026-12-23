{-# LANGUAGE Safe #-}

module Parun.Codec.ExcessDestinationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExcessDestination as ExcessDestination
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExcessDestination as ExcessDestination

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExcessDestination" $ do
  Spec.it s "ToRecipientController" $
    CommonSpec.assertCodec
      s
      ExcessDestination.codec
      ExcessDestination.ToRecipientController
      " \"ToRecipientController\" "
  -- Exhaustive where the literal above is representative: Arm.enum derives the
  -- arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ExcessDestination.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ExcessDestination.codec
