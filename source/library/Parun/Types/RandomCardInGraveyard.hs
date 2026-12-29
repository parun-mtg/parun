{-# LANGUAGE Safe #-}

module Parun.Types.RandomCardInGraveyard where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.ZoneScope as ZoneScope

-- | CR 404.1 with no choice in it: whose graveyards randomness reaches, what it
-- may name there, and how many cards it names.

-- Parun.Types.ChosenCardInGraveyard's record with the CHOOSER struck out,
-- randomness standing in its place.
--
-- The FILTER narrows the candidates handed to Prompt.RandomObject:
-- Ghoulraiser's "a Zombie card at random" is one pick among the Zombies, not a
-- pick that may miss.
--
-- The COUNT is per graveyard and counts DISTINCT cards (Make a Wish's "two
-- cards at random"), Parun.Engine.Resolve.Common.randomCardsInGraveyard
-- dropping each card it names before asking again. A graveyard holding fewer
-- matches gives what it has (CR 609.3).
data RandomCardInGraveyard = MkRandomCardInGraveyard
  { players :: ZoneScope.ZoneScope,
    filter :: Filter.Filter Keyword.Keyword,
    count :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
