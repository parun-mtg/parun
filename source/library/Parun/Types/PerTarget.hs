{-# LANGUAGE Safe #-}

module Parun.Types.PerTarget where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity

-- | Parun.Types.CostModifier.perTarget: which of CR 601.2c's announced targets
-- repeat a cost change, and how many times each one does (CR 601.2f).
data PerTarget = MkPerTarget
  { -- | The DISTINCT announced targets that count.
    matching :: Filter.Filter Keyword.Keyword,
    -- | How many times each matching target repeats the change, read against it; Nothing for once.
    each :: Maybe Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
