{-# LANGUAGE Safe #-}

module Parun.Types.Goal where

import qualified Numeric.Natural as Natural

-- | What a puzzle asks of its solver (Parun.Scenario.Puzzle.judge), by turn
-- number of the game, extra turns counted (CR 500.7).
data Goal
  = -- | Win by the end of this turn (CR 104.2).
    WinBy Natural.Natural
  | -- | Still be in the game as this turn begins, or have won it.
    SurviveTo Natural.Natural
  deriving (Eq, Ord, Show)
