{-# LANGUAGE Safe #-}

-- What CR 616.1's loop (Parun.Engine.Event.Core.loop) accumulates as it applies
-- rows to one event.
module Parun.Engine.Event.LoopProgress where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Engine.Event.CommandZone as CommandZone
import qualified Parun.Engine.Event.Counters as Counters
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.ObjectId as ObjectId

-- | The loop's accumulators; all but `applied` are side answers, each empty for
-- every event class but one.
data LoopProgress = MkLoopProgress
  { -- | CR 614.5's rows that have had their opportunity on this event.
    applied :: Set.Set CandidateId.CandidateId,
    -- | CR 615.13's preventions, and the rest of the damage batch's record.
    prevented :: Replacement.Tally,
    -- | CR 607.2b's link: the object whose replacement effect made the
    -- destination exile.
    exiledBy :: Maybe ObjectId.ObjectId,
    -- | CR 701.24's shuffle, and as whose effect (candidateCause; CR 609.1,
    -- docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md).
    shuffling :: Maybe (Maybe Cause.Cause),
    -- | CR 122.1's arrival counters (`arrivingAfter`).
    arriving :: Counters.Arriving,
    -- | The component split: CR 903.9c's, taken when the owner accepted CR
    -- 903.9b's offer for a melded or merged commander inside the loop
    -- (`offerCommandZoneFirst`), and CR 731.3e's (Core.applyClaimed).
    split :: CommandZone.ComponentSplit
  }
  deriving (Eq, Show)

-- | An event nothing has been applied to but the rows in the set, which are
-- never offered it (CR 614.5).
starting :: Set.Set CandidateId.CandidateId -> LoopProgress
starting spent =
  MkLoopProgress
    { applied = spent,
      prevented = mempty,
      exiledBy = Nothing,
      shuffling = Nothing,
      arriving = [],
      split = Map.empty
    }
