{-# LANGUAGE Safe #-}

module Parun.Codec.TapCountSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TapCount as TapCount
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.TapCount as TapCount

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TapCount" $ do
  -- Interface Ace's "using its toughness rather than its power".
  Spec.it s "UsingToughness" $
    CommonSpec.assertCodec
      s
      TapCount.codec
      TapCount.UsingToughness
      " {\"type\":\"UsingToughness\"} "
  -- Deathless Pilot's "as though its power were 2 greater".
  Spec.it s "GreaterBy" $
    CommonSpec.assertCodec
      s
      TapCount.codec
      (TapCount.GreaterBy 2)
      " {\"type\":\"GreaterBy\",\"value\":2} "
  -- Sulu, Heroic Helmsman's "as though his power were tripled".
  Spec.it s "Multiplied" $
    CommonSpec.assertCodec
      s
      TapCount.codec
      (TapCount.Multiplied 3)
      " {\"type\":\"Multiplied\",\"value\":3} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s TapCount.codec
