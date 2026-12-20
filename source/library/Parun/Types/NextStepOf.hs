{-# LANGUAGE Safe #-}

module Parun.Types.NextStepOf where

import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.StepEdge as StepEdge

-- | CR 611.2a: the payload of Parun.Types.Duration's UntilNextStepOf arm: which
-- step, of whose turn, and which of its edges ends the duration.
data NextStepOf = MkNextStepOf
  { step :: Phase.Phase,
    player :: PlayerRef.PlayerRef,
    edge :: StepEdge.StepEdge
  }
  deriving (Eq, Ord, Show)
