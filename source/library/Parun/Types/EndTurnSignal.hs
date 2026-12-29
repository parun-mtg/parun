{-# LANGUAGE Safe #-}

module Parun.Types.EndTurnSignal where

-- | CR 725.1 / 725.2: whether an effect has ended the turn, or the combat
-- phase, underneath the control flow still running the step it ended.
--
-- Once raised, Engine.priorityLoop may neither settle nor grant another round:
-- no player gets priority during the process, and abilities that triggered
-- during it go onto the stack later (CR 725.1f, 725.2f).
--
-- ONE signal for both rules: they differ only in where the schedule resumes,
-- which is the head of `remaining` either way. Engine.runStep lowers it as the
-- step at that head begins.
--
-- Scoped per GameState, so a CR 730.1 subgame has its own.
data EndTurnSignal
  = Running
  | Ended
  deriving (Bounded, Enum, Eq, Ord, Show)
