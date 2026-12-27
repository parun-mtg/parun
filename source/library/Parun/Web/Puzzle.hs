{-# LANGUAGE Safe #-}

-- | A puzzle (data/puzzles) as the web client tells it: its goal in words,
-- and how playing it came out.
module Parun.Web.Puzzle where

import qualified Data.Text as Text
import qualified Parun.Play.Wording as Wording
import qualified Parun.Scenario.Puzzle as Puzzle
import qualified Parun.Types.Board as Board
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Goal as Goal
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.Puzzle as Puzzle.Type
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Scenario as Scenario
import qualified Parun.Types.Start as Start
import qualified Parun.Web.Ending as Ending

-- | The puzzle's goal, said to its solver.
goal :: Puzzle.Type.Puzzle -> Text.Text
goal puzzle =
  let begun = case Scenario.start (Puzzle.Type.scenario puzzle) of
        Start.FromBoard board -> Board.turn board
        Start.FromDecks {} -> 1
   in Text.pack $ case Puzzle.Type.goal puzzle of
        Goal.WinBy n
          | n == begun -> "Win this turn"
          | otherwise -> "Win by the end of turn " <> show n
        Goal.SurviveTo n -> "Survive until turn " <> show n <> " begins"

-- | How a puzzle came out for its solver (Puzzle.judge), and why, said to
-- them: the game's result and how each player left it, where it has one,
-- else the turn that settled the goal; Nothing while undecided.
ended :: Naming.Naming -> Goal.Goal -> (Maybe Result.Result, GameState.GameState) -> Maybe (Ending.Verdict, [Text.Text])
ended naming aim (result, gs) = do
  met <- Puzzle.judge aim Puzzle.solver gs
  let reader = Just Puzzle.solver
      settled = Text.pack $ case aim of
        Goal.WinBy n -> "Turn " <> show n <> " ended, and you hadn't won."
        Goal.SurviveTo n -> "You survived until turn " <> show n <> "."
  pure
    ( if met then Ending.MkWon else Ending.MkLost,
      maybe [settled] (\r -> Wording.result naming reader r : Wording.departures naming reader gs) result
    )
