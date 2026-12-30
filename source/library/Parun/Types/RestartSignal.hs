{-# LANGUAGE Safe #-}

module Parun.Types.RestartSignal where

-- | CR 728.4: whether a restart has replaced the game underneath the control
-- flow still running. No frame under way may take its next action on the
-- rebuilt state: this signal is how each learns to unwind.
--
-- Lowered as the rebuilt turn 1 begins. Scoped per GameState, so restarting a
-- subgame leaves the main game untouched (CR 728.6).
data RestartSignal
  = Playing
  | Restarted
  deriving (Bounded, Enum, Eq, Ord, Show)
