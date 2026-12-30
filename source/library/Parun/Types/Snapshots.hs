{-# LANGUAGE Safe #-}

module Parun.Types.Snapshots where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Types.BattlefieldCandidate as BattlefieldCandidate
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.EnclosingEvent as EnclosingEvent
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.HandSight as HandSight
import qualified Parun.Types.HeldBoard as HeldBoard
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.WaitingPeriod as WaitingPeriod

-- | CR 603.10 / 608.2h: the game as it stood at earlier moments, `state` being
-- a whole board; a board held in a field has that same field empty.
--
-- Written as the board changes, never as a change of their own, so
-- Parun.Engine.Resolve.Common.happenedBetween skips the whole record.
data Snapshots state = MkSnapshots
  { -- | CR 608.2h / 113.7a: last known information, by an object's id before it left or ceased.
    lastKnown :: !(Map.Map ObjectId.ObjectId LastKnown.LastKnown),
    -- | CR 800.4i: by departed player, all they owned or controlled just before, if phased in.
    departedHoldings :: !(Map.Map PlayerId.PlayerId (Map.Map ObjectId.ObjectId LastKnown.LastKnown)),
    -- | CR 608.2h: each departed stack object, whole, since a copy copies decisions (CR 707.10).
    --
    -- The first filing stands: an effect arming a copier files its own version
    -- before the zone change or Parun.Engine.Game.cease would (CR 702.50a).
    stackArchive :: !(Map.Map ObjectId.ObjectId Object.Object),
    -- | CR 603.10: the battlefield just after each unscanned event, by group, one lazy entry each.
    battlefieldWhenTriggered :: !(Map.Map EventGroup.EventGroup (Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate ProjectedCharacteristics.ProjectedCharacteristics))),
    -- | CR 603.4: the whole game just after each unscanned event, by group; cleared once scanned.
    boardAfterEvent :: !(Map.Map EventGroup.EventGroup state),
    -- | CR 603.10a-d / CR 603.10f: the game just before each unscanned look-back event, by group.
    boardBeforeEvent :: !(Map.Map EventGroup.EventGroup state),
    -- | Who controlled each permanent when last sampled; a difference is a change (CR 603.2).
    controlSample :: !(Map.Map ObjectId.ObjectId PlayerId.PlayerId),
    -- | The whole game as `controlSample` was taken, before any change the next sample finds.
    boardAtControlSample :: !(Maybe state),
    -- | CR 101.2 / 613.1b: who couldn't gain control of each permanent at `controlSample`.
    controlBarred :: !(Map.Map ObjectId.ObjectId (Set.Set PlayerId.PlayerId)),
    -- | CR 603.8: each board since triggers were last placed that newly armed a state trigger.
    heldBoards :: ![HeldBoard.HeldBoard state],
    -- | CR 601.2i: the game as a spell became cast, by its id or its permanent's (CR 400.7d).
    --
    -- Beside it is the spell's id on it. Filed only for a permanent spell or
    -- one whose text holds a Quantity.AsCast.
    boardAsCast :: !(Map.Map ObjectId.ObjectId (ObjectId.ObjectId, state)),
    -- | CR 614.6 / 608.2f: the one event the running actions are part of (Event.Caused.asPartOf).
    enclosingEvent :: !(Maybe (EnclosingEvent.EnclosingEvent state)),
    -- | CR 614.4 / 614.12: the board an event's first entry began on, less its entrants.
    --
    -- The effects of a permanent an entry took still apply
    -- (docs/decisions/whether-an-entry-s-effects-outlast-what-the-same-event-removes.md).
    boardAsEntryBegan :: !(Maybe state),
    -- | CR 611.2b: rows whose "for as long as" duration has yet to begin, on a board of their own.
    unbegunRows :: !(Maybe state),
    -- | CR 611.2b: how far each stack object's "for as long as" durations have run, by condition.
    waitingPeriods :: !(Map.Map ObjectId.ObjectId (Map.Map Condition.Condition WaitingPeriod.WaitingPeriod)),
    -- | CR 400.2: by card once in a hand, each other player's last granted sight of it there.
    handSights :: !(Map.Map ObjectId.ObjectId (Map.Map PlayerId.PlayerId HandSight.HandSight))
  }
  deriving (Eq, Ord, Show)
