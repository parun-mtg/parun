{-# LANGUAGE Safe #-}

module Parun.Types.RandomCardInGraveyard where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.ZoneScope as ZoneScope

-- | CR 404.1 with no choice in it: whose graveyards randomness reaches, what it
-- may name there, and how many cards it names.

-- The filter narrows the candidates BEFORE the pick, so the pick never misses.
-- The count is per graveyard and of DISTINCT cards; one holding fewer matches
-- gives what it has (CR 609.3).
data RandomCardInGraveyard = MkRandomCardInGraveyard
  { players :: ZoneScope.ZoneScope,
    filter :: Filter.Filter Keyword.Keyword,
    count :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
