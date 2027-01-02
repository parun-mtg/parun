{-# LANGUAGE Safe #-}

module Parun.Types.CostSymbols where

-- | Which symbols a Parun.Types.ManaCostOf reads, of a mana cost's but for OneHybrid.
data CostSymbols
  = -- | Every symbol, each adding the mana it represents (CR 106.8-106.11; Elemental Resonance).
    EverySymbol
  | -- | CR 107.4a / 107.4e / 107.4f: the colored symbols only, each adding one mana of its color.
    ColoredSymbols
  | -- | CR 107.4e: one hybrid symbol chosen from the costs and text boxes, one mana of each of its colors.
    --
    -- docs/decisions/which-hybrid-symbols-are-on-a-permanent.md
    OneHybrid
  deriving (Bounded, Enum, Eq, Ord, Show)
