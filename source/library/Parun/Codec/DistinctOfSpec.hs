{-# LANGUAGE Safe #-}

module Parun.Codec.DistinctOfSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DistinctOf as DistinctOf
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DistinctOf as DistinctOf

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DistinctOf" $ do
  Spec.it s "BasicLandTypes" $
    CommonSpec.assertCodec
      s
      DistinctOf.codec
      DistinctOf.BasicLandTypes
      " \"BasicLandTypes\" "
  -- Parun.Codec.DamageKindSpec's reason: Arm.enum derives the arm list from the
  -- type, so this is what would catch a constructor the derivation missed or two
  -- that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s DistinctOf.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DistinctOf.codec
