{-# LANGUAGE Safe #-}

module Parun.Codec.ColorSpreadSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ColorSpread as ColorSpread
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ColorSpread as ColorSpread

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ColorSpread" $ do
  Spec.it s "AnyCombination" $
    CommonSpec.assertCodec
      s
      ColorSpread.codec
      ColorSpread.AnyCombination
      " \"AnyCombination\" "

  Spec.it s "OneColor" $
    CommonSpec.assertCodec
      s
      ColorSpread.codec
      ColorSpread.OneColor
      " \"OneColor\" "

  Spec.it s "DifferentColors, runs of one" $
    CommonSpec.assertCodec
      s
      ColorSpread.codec
      (ColorSpread.DifferentColors 1)
      " \"DifferentColors\" "

  Spec.it s "DifferentColors, longer runs" $
    CommonSpec.assertCodec
      s
      ColorSpread.codec
      (ColorSpread.DifferentColors 2)
      " { \"DifferentColors\": 2 } "

  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ColorSpread.codec
