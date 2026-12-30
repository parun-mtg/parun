{-# LANGUAGE Safe #-}

module Parun.Types.Start where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.Board as Board
import qualified Parun.Types.Entrant as Entrant
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Label as Label

-- | Where a scenario's game begins.
data Start
  = -- | A board placed directly.
    FromBoard Board.Board
  | -- | CR 103.1: a new game in seating order; who starts, else the first, and who was to choose.
    FromDecks GameSettings.GameSettings (NonEmpty.NonEmpty Entrant.Entrant) (Maybe Label.Label) (Maybe Label.Label)
  deriving (Eq, Ord, Show)
