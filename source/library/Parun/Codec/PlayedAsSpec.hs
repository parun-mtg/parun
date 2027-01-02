{-# LANGUAGE Safe #-}

module Parun.Codec.PlayedAsSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayedAs as PlayedAs
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayedAs as PlayedAs

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayedAs" $ do
  Spec.it s "LandAtRandom" $
    CommonSpec.assertCodec
      s
      PlayedAs.codec
      PlayedAs.LandAtRandom
      " \"LandAtRandom\" "
  Spec.it s "SpellOfChoice" $
    CommonSpec.assertCodec
      s
      PlayedAs.codec
      PlayedAs.SpellOfChoice
      " \"SpellOfChoice\" "
  Spec.it s "SpellNamed" $
    CommonSpec.assertCodec
      s
      PlayedAs.codec
      PlayedAs.SpellNamed
      " \"SpellNamed\" "
  Spec.it s "CardNamed" $
    CommonSpec.assertCodec
      s
      PlayedAs.codec
      PlayedAs.CardNamed
      " \"CardNamed\" "
