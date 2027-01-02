{-# LANGUAGE Safe #-}

module Parun.Types.ManaSymbolKind where

import qualified Parun.Types.Color as Color
import qualified Parun.Types.ManaType as ManaType

-- | Which kind of mana symbol a filter, a count or a mana restriction looks for in a cost.
data ManaSymbolKind
  = -- | CR 107.3: {X}.
    VariableSymbol
  | -- | CR 107.4a / 107.4c: {W}, {U}, {B}, {R}, {G} or {C} itself, and no hybrid or Phyrexian symbol of it.
    PlainSymbol ManaType.ManaType
  | -- | CR 107.4g: {H}, any Phyrexian mana symbol, {C/P} among them.
    PhyrexianSymbol
  | -- | CR 107.4e / 107.4f: a symbol of that colour, or any for Nothing, hybrid and Phyrexian too.
    ColoredSymbol (Maybe Color.Color)
  | -- | CR 107.4e / 107.4f: any hybrid symbol, a hybrid Phyrexian one too.
    HybridSymbol
  deriving (Eq, Ord, Show)
