{-# LANGUAGE Safe #-}

module Parun.Codec.ReplacementProvenanceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ReplacementProvenance as ReplacementProvenance
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ReplacementProvenance as ReplacementProvenance

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ReplacementProvenance" $ do
  Spec.it s "Printed" $
    CommonSpec.assertCodec
      s
      ReplacementProvenance.codec
      ReplacementProvenance.Printed
      " \"Printed\" "
  Spec.it s "Minted" $
    CommonSpec.assertCodec
      s
      ReplacementProvenance.codec
      ReplacementProvenance.Minted
      " \"Minted\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives the
  -- arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ReplacementProvenance.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ReplacementProvenance.codec
