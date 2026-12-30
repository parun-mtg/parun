{-# LANGUAGE Safe #-}

module Parun.Types.ManaSymbolKind where

import qualified Parun.Types.Color as Color

-- | Which kind of mana symbol a filter, a count or a mana restriction looks for in a cost.
data ManaSymbolKind
  = -- | CR 107.3: {X}.
    VariableSymbol
  | -- | CR 107.4c: {C}, and not a hybrid naming colorless.
    ColorlessSymbol
  | -- | CR 107.4g: {H}, any of the fifteen Phyrexian mana symbols.
    PhyrexianSymbol
  | -- | CR 107.4e / 107.4f: a symbol of that colour, or any for Nothing, hybrid and Phyrexian too.
    ColoredSymbol (Maybe Color.Color)
  deriving (Eq, Ord, Show)
