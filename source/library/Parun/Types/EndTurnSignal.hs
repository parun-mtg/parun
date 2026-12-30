{-# LANGUAGE Safe #-}

module Parun.Types.EndTurnSignal where

-- | CR 725.1 / 725.2: whether an effect has ended the turn, or the combat
-- phase, underneath the control flow still running the step it ended.
--
-- Once raised, Engine.priorityLoop may neither settle nor grant another round
-- (CR 725.1f, 725.2f).
--
-- Engine.runStep lowers it as the step at the head of `remaining` begins.
data EndTurnSignal
  = Running
  | Ended
  deriving (Bounded, Enum, Eq, Ord, Show)
