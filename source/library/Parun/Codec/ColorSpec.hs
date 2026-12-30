{-# LANGUAGE Safe #-}

module Parun.Codec.ColorSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Color as Color
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Color" $ do
  Spec.it s "White" $
    CommonSpec.assertCodec
      s
      Color.codec
      Color.White
      " \"White\" "
  Spec.it s "Blue" $
    CommonSpec.assertCodec
      s
      Color.codec
      Color.Blue
      " \"Blue\" "
  Spec.it s "Black" $
    CommonSpec.assertCodec
      s
      Color.codec
      Color.Black
      " \"Black\" "
  Spec.it s "Red" $
    CommonSpec.assertCodec
      s
      Color.codec
      Color.Red
      " \"Red\" "
  Spec.it s "Green" $
    CommonSpec.assertCodec
      s
      Color.codec
      Color.Green
      " \"Green\" "
  Spec.it s "unknown tag fails" $
    Spec.assertBool s (either (const True) (const False) (Codec.decode Color.codec (Value.object []))) "left"
