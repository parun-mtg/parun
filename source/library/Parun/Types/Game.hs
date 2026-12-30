{-# LANGUAGE Safe #-}

module Parun.Types.Game where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Program as Program

-- The engine's monad: game state over a program that suspends on questions.
--
-- The instruction is Asked rather than Prompt, so a suspension carries the game
-- that raised it; Parun.Engine.Game.ask is the one place that puts it there.
type Game = State.StateT GameState.GameState (Program.Program (Asked.Asked GameState.GameState))
