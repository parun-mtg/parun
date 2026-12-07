{-# LANGUAGE Safe #-}

module Parun.Codec.ManaCostSourceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaCostSource as ManaCostSource
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.ManaCostSource as ManaCostSource

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaCostSource" $ do
  Spec.it s "OfObject" $
    Common.assertCodec
      s
      ManaCostSource.codec
      (ManaCostSource.OfObject Hop.Host)
      " {\"type\":\"OfObject\",\"value\":\"Host\"} "
  Spec.it s "OfMovedCard" $
    Common.assertCodec
      s
      ManaCostSource.codec
      ManaCostSource.OfMovedCard
      " {\"type\":\"OfMovedCard\"} "
  Spec.it s "has a schema" $ Common.assertHasSchema s ManaCostSource.codec
