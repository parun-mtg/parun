{-# LANGUAGE Safe #-}

module Parun.Codec.WordFamilySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.WordFamily as WordFamily
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.WordFamily as WordFamily

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.WordFamily" $ do
  Spec.it s "BasicLandType" $
    CommonSpec.assertCodec
      s
      WordFamily.codec
      WordFamily.BasicLandType
      " \"BasicLandType\" "
  Spec.it s "CreatureType" $
    CommonSpec.assertCodec
      s
      WordFamily.codec
      WordFamily.CreatureType
      " \"CreatureType\" "
  Spec.it s "EnchantmentType" $
    CommonSpec.assertCodec
      s
      WordFamily.codec
      WordFamily.EnchantmentType
      " \"EnchantmentType\" "
  Spec.it s "Color" $
    CommonSpec.assertCodec
      s
      WordFamily.codec
      WordFamily.Color
      " \"Color\" "
