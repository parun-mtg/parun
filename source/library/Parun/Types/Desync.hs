{-# LANGUAGE Safe #-}

module Parun.Types.Desync where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Response as Response

-- | Where a recorded transcript stopped answering the prompts the engine
-- actually asked. From that point on every answer comes from
-- Parun.Engine.Replay.defaultAnswer.
--
-- Reported because defaultAnswer is total: a drifted transcript would otherwise
-- play out a different game in silence.
--
-- The Natural is the 0-based position of the prompt in the run's prompt
-- sequence.
data Desync
  = -- | The transcript ran out before the engine ran out of questions.
    Exhausted Natural.Natural
  | -- | The next logged response, carried here, does not answer the prompt being asked.
    Mismatched Natural.Natural Response.Response
  deriving (Eq, Ord, Show)
