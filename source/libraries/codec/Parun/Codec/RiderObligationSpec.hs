{-# LANGUAGE Safe #-}

module Parun.Codec.RiderObligationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RiderObligation as RiderObligation
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.RiderObligation as RiderObligation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RiderObligation" $ do
  Spec.it s "Mandatory" $
    Common.assertCodec
      s
      RiderObligation.codec
      RiderObligation.Mandatory
      " \"Mandatory\" "
  Spec.it s "Optional" $
    Common.assertCodec
      s
      RiderObligation.codec
      RiderObligation.Optional
      " \"Optional\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives the
  -- arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s RiderObligation.codec
  Spec.it s "has a schema" $
    Common.assertHasSchema s RiderObligation.codec
