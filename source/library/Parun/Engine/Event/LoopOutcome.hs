{-# LANGUAGE Safe #-}

-- What CR 616.1's loop (Parun.Engine.Event.Core.loop) answers.
module Parun.Engine.Event.LoopOutcome where

import qualified Parun.Engine.Event.LoopProgress as LoopProgress
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Types.ProposedEvent as ProposedEvent

-- | How the loop left one event.
data LoopOutcome = MkLoopOutcome
  { -- | The event that happens, Nothing for one that does not (CR 615.6, CR
    -- 701.19a).
    event :: Maybe ProposedEvent.ProposedEvent,
    -- | The events a partial cover split off this one
    -- (Replacement.partialCoverage), each settled through its own continuation
    -- of the loop, and on the Left the threads handed back to the batch
    -- (`DamageThread`). Each carries what applied to it, less the row whose
    -- cover it was split from: that row took the other part, so it may still
    -- meet this one (Deal.reopened). Empty for every class but damage.
    residue :: [Either Replacement.DamageThread Replacement.DamageThread],
    -- | The accumulators where the event ended.
    progress :: LoopProgress.LoopProgress
  }
  deriving (Eq, Show)

-- | An outcome that split nothing off.
whole :: Maybe ProposedEvent.ProposedEvent -> LoopProgress.LoopProgress -> LoopOutcome
whole settled reached = MkLoopOutcome {event = settled, residue = [], progress = reached}
