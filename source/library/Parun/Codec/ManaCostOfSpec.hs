{-# LANGUAGE Safe #-}

module Parun.Codec.ManaCostOfSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaCostOf as ManaCostOf
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CostSymbols as CostSymbols
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ManaCostOf as ManaCostOf

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaCostOf" $ do
  Spec.it s "MkManaCostOf, every symbol" $
    CommonSpec.assertCodec
      s
      ManaCostOf.codec
      (ManaCostOf.MkManaCostOf (Filter.HasCardType CardType.Land) CostSymbols.EverySymbol)
      " {\"among\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "
  Spec.it s "MkManaCostOf, colored symbols" $
    CommonSpec.assertCodec
      s
      ManaCostOf.codec
      (ManaCostOf.MkManaCostOf (Filter.HasCardType CardType.Land) CostSymbols.ColoredSymbols)
      " {\"among\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"symbols\":\"ColoredSymbols\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ManaCostOf.codec
