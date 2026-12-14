{-# LANGUAGE Safe #-}

module Parun.Types.ManaCostOf where

import qualified Parun.Types.CostSymbols as CostSymbols
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | The payload of Parun.Types.ManaProduction's ManaCostOf: the mana the mana
-- costs of the objects a filter matches represent, in any zone.
data ManaCostOf = MkManaCostOf
  { among :: Filter.Filter Keyword.Keyword,
    symbols :: CostSymbols.CostSymbols
  }
  deriving (Eq, Ord, Show)
