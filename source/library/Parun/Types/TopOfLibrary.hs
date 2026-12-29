{-# LANGUAGE Safe #-}

module Parun.Types.TopOfLibrary where

import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SideDeck as SideDeck

-- | CR 401.2 / 121.1: the cards at one end of a library, named by whose library
-- and how many. A computed depth is read when the effect executes (CR 608.2h),
-- and Parun.Engine.Resolve.Slots.objectRefObjects clamps an unevaluable or
-- negative answer to zero (CR 107.2, 107.1b).
data TopOfLibrary = MkTopOfLibrary
  { player :: PlayerRef.PlayerRef,
    count :: Quantity.Quantity,
    -- | Nothing for the library; a side deck's top otherwise (CR 901.3 / 311.7:
    -- Pools of Becoming's "the top three cards of your planar deck").
    deck :: Maybe SideDeck.SideDeck,
    -- | Which end the cards are counted from: Top for the head (CR 121.1),
    -- Bottom for The Temporal Anchor's "cards from the bottom of your library".
    end :: LibraryPosition.LibraryPosition
  }
  deriving (Eq, Ord, Show)
