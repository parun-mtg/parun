{-# LANGUAGE Safe #-}

-- | A puzzle's goal judged, and the board it is played from.
module Parun.Scenario.Puzzle where

import qualified Data.Foldable as Foldable
import qualified Data.Sequence as Seq
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Goal as Goal
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Puzzle as Puzzle
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Scenario as Scenario
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- | The seat a puzzle is solved from: the first.
solver :: PlayerId.PlayerId
solver = PlayerId.MkPlayerId 0

-- | Whether the goal is met or failed for this seat; Nothing while undecided.
-- A win in time meets either goal, any other result fails both, a draw
-- included, and the turn number settles a game with none. The state is one
-- between whole steps (Parun.Engine.Driver.drive), so a win counts for the
-- turn it came in.
judge :: Goal.Goal -> PlayerId.PlayerId -> GameState.GameState -> Maybe Bool
judge goal seat gs =
  let turn = TurnRegisters.turnNumber (GameState.turn gs)
   in case (GameState.result gs, goal) of
        (Just result, _) -> Just (case result of Result.Won pids -> Foldable.elem seat pids; _ -> False)
        (Nothing, Goal.WinBy n) -> if turn > n then Just False else Nothing
        (Nothing, Goal.SurviveTo n) -> if turn >= n then Just True else Nothing

-- | The scenario a puzzle is played from: its board without its solution.
-- Playing on from the start of the whole file (Parun.Scenario.branch) would
-- answer every question before the solution's first entry.
played :: Puzzle.Puzzle -> Scenario.Scenario
played puzzle = (Puzzle.scenario puzzle) {Scenario.timeline = Seq.empty, Scenario.final = Seq.empty}
