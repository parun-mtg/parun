{-# LANGUAGE Safe #-}

module Parun.Types.ManaCostOf where

import qualified Parun.Types.CostSymbols as CostSymbols
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | The mana the mana costs of the objects a filter matches represent, in any
-- zone; under OneHybrid, a symbol chosen among them and their text boxes.
data ManaCostOf = MkManaCostOf
  { among :: Filter.Filter Keyword.Keyword,
    symbols :: CostSymbols.CostSymbols
  }
  deriving (Eq, Ord, Show)
