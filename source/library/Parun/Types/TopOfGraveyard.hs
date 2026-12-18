{-# LANGUAGE Safe #-}

module Parun.Types.TopOfGraveyard where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | The cards at one end of a graveyard, named by whose graveyard, how many and
-- which: CR 404.1's ordered pile, read from either end. Parun.Types.TopOfLibrary's
-- depth over the other ordered per-player zone (Phyrexian Grimoire's "the top
-- two cards of your graveyard").
data TopOfGraveyard = MkTopOfGraveyard
  { player :: PlayerRef.PlayerRef,
    count :: Quantity.Quantity,
    -- | The cards the depth counts, the rest passed over: @And []@ for every
    -- card, a creature filter for Corpse Dance's "the top creature card of your
    -- graveyard". Matched against each card's projection when the effect
    -- executes (CR 608.2h).
    filter :: Filter.Filter Keyword.Keyword,
    -- | Which end the cards are counted from: Top for the newest arrival (CR
    -- 404.1), Bottom for Phyrexian Furnace's "the bottom card of target player's
    -- graveyard".
    end :: LibraryPosition.LibraryPosition
  }
  deriving (Eq, Ord, Show)
