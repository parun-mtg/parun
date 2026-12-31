{-# LANGUAGE Safe #-}

module Parun.Exceptions.Leaving where

import qualified Control.Exception as Exception
import qualified Numeric.Natural as Natural

-- | CR 104.3a / 800.4: the seat (its `PlayerId.unwrap`) leaving a game of
-- more than two, or a subgame (CR 730.1a), thrown from whatever waits on the
-- prompt pending: 'game' takes the seat out there and plays on
-- ('rewinding'). At a priority it asks the seat's concession question again,
-- which its exchange must then answer Concedes. PlaySpec's "a seat leaving a
-- game of three" cases and RemoteSeatSpec's Shahrazad cases are the proof.
newtype Leaving = MkLeaving Natural.Natural
  deriving (Show)

instance Exception.Exception Leaving
