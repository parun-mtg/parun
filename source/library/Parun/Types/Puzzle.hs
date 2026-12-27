{-# LANGUAGE Safe #-}

module Parun.Types.Puzzle where

import qualified Data.Text as Text
import qualified Parun.Types.Goal as Goal
import qualified Parun.Types.Scenario as Scenario

-- | A board to play out to a goal, a file of data/puzzles.
data Puzzle = MkPuzzle
  { -- | The board, titled by its description, and one full solution as its
    -- timeline.
    scenario :: Scenario.Scenario,
    goal :: Goal.Goal,
    -- | What the solver is told besides the goal.
    brief :: Text.Text
  }
  deriving (Eq, Ord, Show)
