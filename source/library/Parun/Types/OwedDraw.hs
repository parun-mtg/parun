{-# LANGUAGE Safe #-}

module Parun.Types.OwedDraw where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 121.7: an instruction to draw a replacement put in place of part of an
-- event, waiting for the rest of that event (Scratch.owedDraws).
data OwedDraw = MkOwedDraw
  { -- | CR 121.2: who draws.
    player :: !PlayerId.PlayerId,
    -- | CR 121.2a: how many cards.
    count :: !Natural.Natural,
    -- | CR 609.1: the spell or ability the draws are caused by, if any.
    cause :: !(Maybe Cause.Cause),
    -- | CR 614.5: the replacements that have had their opportunity.
    spent :: !(Set.Set CandidateId.CandidateId)
  }
  deriving (Eq, Ord, Show)
