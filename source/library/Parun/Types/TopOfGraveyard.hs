{-# LANGUAGE Safe #-}

module Parun.Types.TopOfGraveyard where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | CR 404.1: the cards at one end of a graveyard's ordered pile.
data TopOfGraveyard = MkTopOfGraveyard
  { player :: PlayerRef.PlayerRef,
    count :: Quantity.Quantity,
    -- | The cards the depth counts, passing over the rest, read as the effect executes (CR 608.2h).
    filter :: Filter.Filter Keyword.Keyword,
    -- | Which end the cards are counted from: Top for the newest arrival (CR 404.1).
    end :: LibraryPosition.LibraryPosition
  }
  deriving (Eq, Ord, Show)
