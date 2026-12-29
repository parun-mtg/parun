{-# LANGUAGE Safe #-}

module Parun.Types.TopOfLibraryUntil where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SideDeck as SideDeck

-- | The top of a library (CR 401.2, CR 121.1) walked down to and INCLUDING the
-- card whose match ENDS the walk. `filter` is what a match is, each match adds
-- its weight to a tally, and `count` ends it: Treasure Hunt's "until you reveal
-- a nonland card" is one match weighing 1, and Improvisation Capstone's "until
-- you exile cards with total mana value 4 or greater" is every card weighing
-- its mana value (CR 202.3).
--
-- The Filter is matched against each card's own projection as the walk reaches
-- it (CR 608.2c), so a library holding fewer matches than the count gives up
-- all of it (CR 609.3). An unevaluable or negative count is clamped to zero.
data TopOfLibraryUntil = MkTopOfLibraryUntil
  { player :: PlayerRef.PlayerRef,
    filter :: Filter.Filter Keyword.Keyword,
    -- | What one match adds to the tally, read against that card's projection;
    -- an unevaluable or negative weight adds nothing (CR 107.2, 107.1b).
    weight :: Quantity.Quantity,
    count :: Quantity.Quantity,
    -- | Nothing for no limit; otherwise the number of CARDS that also ends the
    -- walk, whichever comes first (Thought Dissector's "until an artifact card or
    -- X cards are revealed"), clamped to zero like the count.
    cap :: Maybe Quantity.Quantity,
    -- | Nothing for the library; a side deck's top otherwise (CR 901.3 / 311.7:
    -- The Fertile Lands of Saulvinia's "until you reveal a plane card").
    deck :: Maybe SideDeck.SideDeck
  }
  deriving (Eq, Ord, Show)
