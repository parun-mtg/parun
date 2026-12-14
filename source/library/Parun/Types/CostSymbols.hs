{-# LANGUAGE Safe #-}

module Parun.Types.CostSymbols where

-- | Which of a mana cost's symbols a Parun.Types.ManaCostOf reads.
data CostSymbols
  = -- | Every symbol, each adding the mana it represents (CR 106.8-106.11; Elemental Resonance).
    EverySymbol
  | -- | CR 107.4a / 107.4e / 107.4f: the colored symbols only, each adding one mana of its color (Charmed Pendant).
    ColoredSymbols
  deriving (Bounded, Enum, Eq, Ord, Show)
