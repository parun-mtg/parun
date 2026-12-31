{-# LANGUAGE Safe #-}

module Parun.Types.TopOfLibrary where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SideDeck as SideDeck

-- | CR 401.2 / 121.1: the cards at one end of a library. A computed depth is
-- read when the effect executes (CR 608.2h), an unevaluable or negative one as
-- zero (CR 107.2, 107.1b).
data TopOfLibrary = MkTopOfLibrary
  { player :: PlayerRef.PlayerRef,
    count :: Quantity.Quantity,
    -- | Nothing for the library; a side deck otherwise (CR 901.3 / 311.7).
    deck :: Maybe SideDeck.SideDeck,
    -- | Which end the cards are counted from: Top for the head (CR 121.1).
    end :: LibraryPosition.LibraryPosition,
    -- | The cards the depth counts, passing over the rest, read as the effect executes (CR 608.2h).
    filter :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
