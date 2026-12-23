{-# LANGUAGE Safe #-}

module Parun.Codec.SubtypeFamilySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SubtypeFamily as SubtypeFamily
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.SubtypeFamily as SubtypeFamily

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SubtypeFamily" $ do
  Spec.it s "BasicLandType" $
    CommonSpec.assertCodec
      s
      SubtypeFamily.codec
      SubtypeFamily.BasicLandType
      " \"BasicLandType\" "
  Spec.it s "LandType" $
    CommonSpec.assertCodec
      s
      SubtypeFamily.codec
      SubtypeFamily.LandType
      " \"LandType\" "
  Spec.it s "NonbasicLandType" $
    CommonSpec.assertCodec
      s
      SubtypeFamily.codec
      SubtypeFamily.NonbasicLandType
      " \"NonbasicLandType\" "
  Spec.it s "CreatureType" $
    CommonSpec.assertCodec
      s
      SubtypeFamily.codec
      SubtypeFamily.CreatureType
      " \"CreatureType\" "
  Spec.it s "PlaneswalkerType" $
    CommonSpec.assertCodec
      s
      SubtypeFamily.codec
      SubtypeFamily.PlaneswalkerType
      " \"PlaneswalkerType\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s SubtypeFamily.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s SubtypeFamily.codec
