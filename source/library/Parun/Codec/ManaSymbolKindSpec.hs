{-# LANGUAGE Safe #-}

module Parun.Codec.ManaSymbolKindSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaSymbolKind as ManaSymbolKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.ManaType as ManaType

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaSymbolKind" $ do
  Spec.it s "VariableSymbol" $
    CommonSpec.assertCodec
      s
      ManaSymbolKind.codec
      ManaSymbolKind.VariableSymbol
      " {\"type\":\"VariableSymbol\"} "
  Spec.it s "PlainSymbol" $
    CommonSpec.assertCodec
      s
      ManaSymbolKind.codec
      (ManaSymbolKind.PlainSymbol ManaType.Colorless)
      " {\"type\":\"PlainSymbol\",\"value\":{\"type\":\"Colorless\"}} "
  Spec.it s "PhyrexianSymbol" $
    CommonSpec.assertCodec
      s
      ManaSymbolKind.codec
      ManaSymbolKind.PhyrexianSymbol
      " {\"type\":\"PhyrexianSymbol\"} "
  Spec.it s "ColoredSymbol" $
    CommonSpec.assertCodec
      s
      ManaSymbolKind.codec
      (ManaSymbolKind.ColoredSymbol (Just Color.Blue))
      " {\"type\":\"ColoredSymbol\",\"value\":\"Blue\"} "
  Spec.it s "ColoredSymbol of any colour" $
    CommonSpec.assertCodec
      s
      ManaSymbolKind.codec
      (ManaSymbolKind.ColoredSymbol Nothing)
      " {\"type\":\"ColoredSymbol\",\"value\":null} "
  Spec.it s "HybridSymbol" $
    CommonSpec.assertCodec
      s
      ManaSymbolKind.codec
      ManaSymbolKind.HybridSymbol
      " {\"type\":\"HybridSymbol\"} "
