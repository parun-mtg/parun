{-# LANGUAGE Safe #-}

module Parun.Codec.CardTallySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CardTally as CardTally
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardTally as CardTally
import qualified Parun.Types.Color as Color

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CardTally" $ do
  Spec.it s "ManaValue" $
    CommonSpec.assertCodec
      s
      CardTally.codec
      CardTally.ManaValue
      " {\"type\":\"ManaValue\"} "
  Spec.it s "ManaSymbolsOf" $
    CommonSpec.assertCodec
      s
      CardTally.codec
      (CardTally.ManaSymbolsOf Color.Black)
      " {\"type\":\"ManaSymbolsOf\",\"value\":\"Black\"} "
  Spec.it s "CardTypes" $
    CommonSpec.assertCodec
      s
      CardTally.codec
      CardTally.CardTypes
      " {\"type\":\"CardTypes\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s CardTally.codec
