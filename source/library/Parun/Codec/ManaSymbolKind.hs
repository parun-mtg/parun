{-# LANGUAGE Safe #-}

module Parun.Codec.ManaSymbolKind where

import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.ManaType as ManaType
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind

-- | Tagged rather than an enum, since two arms carry a payload.
codec :: Codec.Codec ManaSymbolKind.ManaSymbolKind
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "VariableSymbol" ManaSymbolKind.VariableSymbol,
      Arm.payload "PlainSymbol" ManaType.codec ManaSymbolKind.PlainSymbol (\x -> case x of ManaSymbolKind.PlainSymbol y -> Just y; _ -> Nothing),
      Arm.nullary "PhyrexianSymbol" ManaSymbolKind.PhyrexianSymbol,
      Arm.payload "ColoredSymbol" (Common.maybe Color.codec) ManaSymbolKind.ColoredSymbol (\x -> case x of ManaSymbolKind.ColoredSymbol y -> Just y; _ -> Nothing),
      Arm.nullary "HybridSymbol" ManaSymbolKind.HybridSymbol
    ]

tagOf :: ManaSymbolKind.ManaSymbolKind -> String
tagOf x = case x of
  ManaSymbolKind.VariableSymbol {} -> "VariableSymbol"
  ManaSymbolKind.PlainSymbol {} -> "PlainSymbol"
  ManaSymbolKind.PhyrexianSymbol {} -> "PhyrexianSymbol"
  ManaSymbolKind.ColoredSymbol {} -> "ColoredSymbol"
  ManaSymbolKind.HybridSymbol {} -> "HybridSymbol"
