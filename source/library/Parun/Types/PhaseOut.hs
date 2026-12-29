{-# LANGUAGE Safe #-}

module Parun.Types.PhaseOut where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState

-- | The payload of Parun.Types.Effect's PhaseOut arm: what phases out (CR
-- 702.26b), and for how long. No duration is CR 702.26a's untap-step schedule;
-- a MoveDuration is CR 610.4's "until", which declines the phase-out when the
-- event has already happened (CR 610.4b, 610.4c). Parun.Engine.Monarch.crown
-- marks only GameState.movedUntil, so a crowning never ends a phase-out;
-- nothing prints one.
--
-- `slot` receives the count of named permanents that actually phased out (Out
-- of Time's "for each creature that phased out this way").
--
-- `phasesIn` is the status a permanent takes as CR 610.4's second effect phases
-- it in (Oubliette's "tap that creature as it phases in this way"); no tap or
-- untap event is recorded. Read only by a duration's phase-in.
--
-- `phasingIn` names the phased-out permanents that phase in in the same event
-- (Time and Tide), the effect CR 702.26b's "except" admits.
data PhaseOut = MkPhaseOut
  { ref :: ObjectRef.ObjectRef,
    duration :: Maybe MoveDuration.MoveDuration,
    slot :: Maybe SlotName.SlotName,
    phasesIn :: Maybe TapState.TapState,
    phasingIn :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
