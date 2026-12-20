{-# LANGUAGE Safe #-}

module Parun.Types.StepOfSeats where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 611.2a: the payload of Parun.Types.Expiry's AtStepOf arm: a step, and
-- the seats whose turn's beginning or end of it ends the effect.
data StepOfSeats = MkStepOfSeats
  { step :: Phase.Phase,
    seats :: Set.Set PlayerId.PlayerId,
    -- | Nothing: the step's beginning ends it. Just n: its END in a turn
    -- numbered above n does (StepEdge.Ends), n being the turn the duration
    -- began on, sampled for Parun.Types.AfterTurn's reason.
    endsAfter :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
