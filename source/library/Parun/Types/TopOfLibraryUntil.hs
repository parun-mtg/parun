{-# LANGUAGE Safe #-}

module Parun.Types.TopOfLibraryUntil where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SideDeck as SideDeck

-- | CR 401.2, CR 121.1: a library walked from one end, the top unless `end`
-- says otherwise, to and including the card that ends the walk. Each card
-- `filter` matches adds its `weight` to a tally, and reaching `count` ends it.
--
-- Each card is judged as the walk reaches it (CR 608.2c), and a library that
-- never reaches the count gives up all of it (CR 609.3). An unevaluable or
-- negative count is zero.
data TopOfLibraryUntil = MkTopOfLibraryUntil
  { player :: PlayerRef.PlayerRef,
    filter :: Filter.Filter Keyword.Keyword,
    -- | What one match adds, off that card; nothing if unevaluable or negative (CR 107.2, 107.1b).
    weight :: Quantity.Quantity,
    count :: Quantity.Quantity,
    -- | How many cards also end the walk, if they come first, at least zero; Nothing is no limit.
    cap :: Maybe Quantity.Quantity,
    -- | Nothing for the library; a side deck otherwise (CR 901.3 / 311.7).
    deck :: Maybe SideDeck.SideDeck,
    -- | Which end the walk starts from: Top for the head (CR 121.1).
    end :: LibraryPosition.LibraryPosition
  }
  deriving (Eq, Ord, Show)
