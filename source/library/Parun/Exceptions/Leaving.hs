{-# LANGUAGE Safe #-}

module Parun.Exceptions.Leaving where

import qualified Control.Exception as Exception
import qualified Numeric.Natural as Natural

-- | CR 104.3a / 800.4: the seat (its `PlayerId.unwrap`) leaving a game of
-- more than two, or a subgame (CR 730.1a), while a priority is asked
-- (Parun.Web.Question.atPriority), thrown from whatever waits on that
-- prompt: 'game' asks the seat's concession question again ('rewinding'),
-- which its exchange must then answer Concedes, and plays on. PlaySpec's "a
-- seat leaving a game of three at its priority" and RemoteSeatSpec's
-- Shahrazad cases are the proof.
newtype Leaving = MkLeaving Natural.Natural
  deriving (Show)

instance Exception.Exception Leaving
