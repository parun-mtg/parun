{-# LANGUAGE Safe #-}

module Parun.Exceptions.Conceded where

import qualified Control.Exception as Exception
import qualified Numeric.Natural as Natural

-- | CR 104.3a: the seat (its `PlayerId.unwrap`) conceding while a prompt is
-- pending, which ends a game of two at once (Parun.Web.Question.decisive),
-- thrown from whatever waits on that prompt: 'game' stops there, the
-- concession its recording's last entry (Record.conceding). PlaySpec's "a
-- concession while the other seat decides" is the proof.
newtype Conceded = MkConceded Natural.Natural
  deriving (Show)

instance Exception.Exception Conceded
