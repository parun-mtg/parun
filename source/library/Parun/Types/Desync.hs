{-# LANGUAGE Safe #-}

module Parun.Types.Desync where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Response as Response

-- | Where a recorded transcript stopped answering the prompts the engine
-- actually asked. Parun.Engine.Replay.replay returns the FIRST one, if any;
-- from that point on every answer comes from defaultAnswer.
--
-- Reported because Parun.Engine.Replay.defaultAnswer is total: a drifted
-- transcript would otherwise play out a DIFFERENT game in silence.
--
-- Structural, and so replay-only: the Prompt GADT's return type stops a LIVE
-- answerer handing back the wrong shape. An answer that is well-typed but
-- ILLEGAL is handled where it is asked.
--
-- The Natural is the 0-based position of the prompt in the run's prompt
-- sequence.
data Desync
  = -- | The transcript ran out before the engine ran out of questions.
    Exhausted Natural.Natural
  | -- | The next logged response does not answer the prompt being asked -- a
    -- stale or foreign transcript. Carries the offending entry.
    Mismatched Natural.Natural Response.Response
  deriving (Eq, Ord, Show)
