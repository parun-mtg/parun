{-# LANGUAGE Safe #-}

module Parun.Codec.DieRollRewriteSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DieRollRewrite as DieRollRewrite
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DieRollRewrite as DieRollRewrite
import qualified Parun.Types.IgnoredRoll as IgnoredRoll

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DieRollRewrite" $ do
  -- CR 706.6: Pixie Guide.
  Spec.it s "ExtraIgnoring" $
    CommonSpec.assertCodec
      s
      DieRollRewrite.codec
      (DieRollRewrite.ExtraIgnoring IgnoredRoll.Lowest)
      " {\"type\":\"ExtraIgnoring\",\"value\":\"Lowest\"} "
  -- CR 706.6: Krark's Other Thumb.
  Spec.it s "EachTwice" $
    CommonSpec.assertCodec
      s
      DieRollRewrite.codec
      DieRollRewrite.EachTwice
      " {\"type\":\"EachTwice\"} "
  -- CR 614.6: Pokey, the Scallywagg.
  Spec.it s "FlipCoinInstead" $
    CommonSpec.assertCodec
      s
      DieRollRewrite.codec
      DieRollRewrite.FlipCoinInstead
      " {\"type\":\"FlipCoinInstead\"} "
