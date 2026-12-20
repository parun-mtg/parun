{-# LANGUAGE Safe #-}

module Parun.Types.StepOfSeats where

import qualified Data.Set as Set
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.StepOccurrence as StepOccurrence

-- | CR 611.2a: the payload of Parun.Types.Expiry's AtStepOf arm: a step, and
-- the seats whose turn's beginning or end of it ends the effect.
data StepOfSeats = MkStepOfSeats
  { step :: Phase.Phase,
    seats :: Set.Set PlayerId.PlayerId,
    -- | Nothing: the step's beginning ends it. Just o: the END of a later
    -- occurrence of it than o does (StepEdge.Ends), o being the one current as
    -- the duration began.
    endsAfter :: Maybe StepOccurrence.StepOccurrence
  }
  deriving (Eq, Ord, Show)
