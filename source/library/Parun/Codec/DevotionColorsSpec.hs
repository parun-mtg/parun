{-# LANGUAGE Safe #-}

module Parun.Codec.DevotionColorsSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.DevotionColors as DevotionColors
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DevotionColors as DevotionColors

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DevotionColors" $ do
  Spec.it s "Listed" $
    CommonSpec.assertCodec
      s
      DevotionColors.codec
      (DevotionColors.Listed (Set.fromList [Color.White, Color.Black]))
      " {\"type\":\"Listed\",\"value\":[\"White\",\"Black\"]} "
  Spec.it s "SourceChosen" $
    CommonSpec.assertCodec
      s
      DevotionColors.codec
      DevotionColors.SourceChosen
      " {\"type\":\"SourceChosen\"} "
  Spec.it s "Hybrid" $
    CommonSpec.assertCodec s DevotionColors.codec DevotionColors.Hybrid " {\"type\":\"Hybrid\"} "
