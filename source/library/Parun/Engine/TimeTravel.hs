{-# LANGUAGE Safe #-}

-- | CR 701.56, time travel: choosing any number of the time-counter-bearing
-- objects a player owns or controls and moving each one's count by one, in
-- either direction.
--
-- No GameEvent: no card has a "whenever a player time travels" trigger
-- (Scryfall, 2026-09-19).
module Parun.Engine.TimeTravel where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Counters as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.TimeTravelChoice as TimeTravelChoice
import qualified Parun.Types.Zone as Zone

-- Does this object carry at least one time counter right now? Rule 701.56a asks
-- it of both halves of the candidate set, so it is asked in one place.
--
-- The zero entry is filtered out rather than trusted absent: Event.removeCounters
-- is free to leave a kind mapped to zero, and a card whose last time counter has
-- gone is no longer suspended (CR 702.62b).
hasTimeCounter :: ObjectId.ObjectId -> GameState.GameState -> Bool
hasTimeCounter oid gs = case Game.lookupObject oid gs of
  Nothing -> False
  Just obj -> Map.findWithDefault 0 CounterKind.Time (Object.counters obj) > 0

-- CR 701.56a's first half: "permanents you control with one or more time
-- counters on them". CONTROL, off the projection (Projection.controls). The
-- permanent need not have vanishing or fading.
permanentCandidates :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
permanentCandidates pid gs = filter (\oid -> hasTimeCounter oid gs) (Projection.controls pid gs)

-- CR 701.56a's second half: "suspended cards you own in exile with one or
-- more time counters on them". OWN and not control: Game.zoneMembers slices
-- exile by owner (CR 108.3).
--
-- Suspended is CR 702.62b's three facts (in exile, has suspend, has a time
-- counter), all asked and none stored. The keyword is read through the
-- PROJECTION, so a suspend an effect gave the exiled card counts (Delay).
suspendedCandidates :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
suspendedCandidates pid gs =
  let hasSuspend oid = Maybe.isJust (Keyword.suspendKeyword (Map.keysSet (PC.keywords (Projection.project oid gs))))
   in filter (\oid -> hasSuspend oid && hasTimeCounter oid gs) (Game.zoneMembers Zone.Exile pid gs)

-- CR 701.56a's whole candidate set, ASCENDING so a transcript and the prompt's
-- offered list are deterministic -- Parun.Engine.Populate.candidates' posture.
candidates :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
candidates pid gs = List.sort (permanentCandidates pid gs <> suspendedCandidates pid gs)

-- CR 701.56a: choose any number of those objects and, for each, put a time
-- counter on it or remove one from it. The ObjectId is the spell or ability
-- resolving.
--
-- ONE PROMPT over BOTH halves, raised whenever the set is non-empty: a lone
-- candidate still has three outcomes.
--
-- CHOOSE, not target, so there is no CR 608.2b legality to re-check.
--
-- FILTERED, NOT TRUSTED: an answer naming something never offered is dropped,
-- which is a choice the rule allows.
--
-- The candidates are swept BEFORE the prompt and before any counter moves (CR
-- 608.2h), so the pool cannot grow under the answer. The counters go on and
-- come off through CR 122.6's one funnel (Event.putCounters,
-- Event.removeCounters), where CR 614's replacements get their opportunity.
--
-- CounterCause.ByEffect: every printing time travels as a spell's or ability's
-- EFFECT (Scryfall, 2026-09-19).
timeTravel :: PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
timeTravel pid resolving = do
  gs <- State.get
  let offered = candidates pid gs
  Monad.unless (Foldable.null offered) $ do
    answer <- Game.choose (Prompt.ChooseTimeTravel (Decide.deciderFor pid gs) pid resolving offered)
    -- One action on several objects (CR 608.2f), so one event.
    Event.simultaneously . Foldable.for_ offered $ \oid -> case Map.lookup oid answer of
      Nothing -> pure ()
      Just TimeTravelChoice.Add -> Monad.void (Event.putCounters (CounterCause.ByEffect pid) oid CounterKind.Time 1)
      Just TimeTravelChoice.Remove -> Event.removeCounters (Just pid) oid CounterKind.Time 1
