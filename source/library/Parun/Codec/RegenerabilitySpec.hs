{-# LANGUAGE Safe #-}

module Parun.Codec.RegenerabilitySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Regenerability as Regenerability
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Regenerability as Regenerability

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Regenerability" $ do
  Spec.it s "Regenerable" $
    CommonSpec.assertCodec
      s
      Regenerability.codec
      Regenerability.Regenerable
      " \"Regenerable\" "
  Spec.it s "CantBeRegenerated" $
    CommonSpec.assertCodec
      s
      Regenerability.codec
      Regenerability.CantBeRegenerated
      " \"CantBeRegenerated\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Regenerability.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Regenerability.codec
