{-# LANGUAGE Safe #-}

module Parun.Types.CostScale where

import qualified Parun.Types.Color as Color

-- | CR 601.2f: how many times an effect's added components
-- (Parun.Types.CostAddition) join the cost it is adjusting.
-- Parun.Engine.Cost.plusComponents cashes it against the cost CR 601.2b
-- announced, before CR 601.2f's reductions.
--
-- Not a Parun.Types.Quantity, which is evaluated against the BOARD: this is a
-- function of the COST being adjusted, which no Quantity is handed.
data CostScale
  = -- | Once, whatever the cost looks like: Brutal Suppression's "cost an
    -- additional \"Sacrifice a land\" to activate", with no "for each".
    Once
  | -- | CR 107.4a: once per mana symbol of this colour in the cost being
    -- adjusted, hybrid (CR 107.4e; Drought's 2008-08-01 ruling) and Phyrexian
    -- (CR 107.4f) symbols included, by
    -- Parun.Engine.ManaSymbolText.symbolColors.
    PerColoredSymbol Color.Color
  deriving (Eq, Ord, Show)
