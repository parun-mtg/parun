{-# LANGUAGE Safe #-}

module Parun.Types.XConfinement where

import qualified Parun.Types.ManaSymbol as ManaSymbol

-- | CR 601.2h: which mana a printed "spend only ... mana on X" lets pay for X.
data XConfinement
  = -- | Each mana on X pays as this symbol (Soul Burn).
    EachAs ManaSymbol.ManaSymbol
  | -- | Colored mana, no two of one color (Emblazoned Golem).
    OneOfEachColor
  deriving (Eq, Ord, Show)
