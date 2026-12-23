{-# LANGUAGE Safe #-}

module Parun.Codec.ComparisonSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Comparison as Comparison
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Comparison as Comparison

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Comparison" $ do
  Spec.it s "Exactly" $
    CommonSpec.assertCodec
      s
      Comparison.codec
      Comparison.Exactly
      " \"Exactly\" "
  Spec.it s "AtLeast" $
    CommonSpec.assertCodec
      s
      Comparison.codec
      Comparison.AtLeast
      " \"AtLeast\" "
  Spec.it s "AtMost" $
    CommonSpec.assertCodec
      s
      Comparison.codec
      Comparison.AtMost
      " \"AtMost\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Comparison.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Comparison.codec
