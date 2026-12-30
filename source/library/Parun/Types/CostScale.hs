{-# LANGUAGE Safe #-}

module Parun.Types.CostScale where

import qualified Parun.Types.Color as Color

-- | CR 601.2f: how many times an effect's added components
-- (Parun.Types.CostAddition) join the cost CR 601.2b announced, before
-- CR 601.2f's reductions. A function of that cost, where a Parun.Types.Quantity
-- is read off the board.
data CostScale
  = -- | Once, whatever the cost looks like.
    Once
  | -- | CR 107.4a: once per mana symbol of this colour in the cost, hybrid and Phyrexian included.
    PerColoredSymbol Color.Color
  deriving (Eq, Ord, Show)
