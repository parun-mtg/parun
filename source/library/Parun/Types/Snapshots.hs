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

-- | CR 603.10 / 608.2h: the game as it stood at earlier moments, held whole as
-- GameState.snapshots, `state` being the whole game a board snapshot keeps.
-- Written as the board changes, never as a change of their own, so
-- Parun.Engine.Resolve.Common.happenedBetween skips the whole record.
data Snapshots state = MkSnapshots
  { -- | CR 608.2h / 113.7a: last known information, keyed by the id an object
    -- had before it left a zone (CR 400.7) or, a countered ability, ceased
    -- (CR 701.6a). Grows for the whole game.
    lastKnown :: !(Map.Map ObjectId.ObjectId LastKnown.LastKnown),
    -- | CR 800.4i: by each player who has left the game, everything they owned or
    -- controlled just before leaving, phased-out permanents being none (CR
    -- 702.26b). Apart from `lastKnown`, since a permanent they only controlled
    -- can outlast them. Written by Parun.Engine.Departure.leaveAll and read by
    -- Parun.Engine.Count.departedHoldings.
    departedHoldings :: !(Map.Map PlayerId.PlayerId (Map.Map ObjectId.ObjectId LastKnown.LastKnown)),
    -- | CR 608.2h for a STACK object, keyed by the id it had before it left the
    -- stack (CR 400.7): the whole object, so an effect armed while it was still
    -- there can put a copy of it onto the stack afterwards (CR 707.10), or cast
    -- one from exile (rule 702.192a's paradigm).
    --
    -- The whole object and not a LastKnown record, because CR 707.10 copies the
    -- DECISIONS -- the modes, the targets, the value of X, the announced costs --
    -- and CR 109.3 makes none of them a characteristic, so `lastKnown` has
    -- nowhere to keep them.
    --
    -- THREE writers, and the ARMING one wins: an effect that arms a copier files
    -- the object as that effect copies it -- rule 702.50a's epic files the spell
    -- without its own ability ("copy this spell except for its epic ability")
    -- rather than making Effect.CopyStackObject case on which keyword armed it
    -- (Parun.Engine.Resolve.applyEpic) -- and the zone-change funnel files
    -- whatever is left unfiled as the object leaves the stack
    -- (Parun.Engine.Event.Core.changeZoneAttaching), which is CR 608.2h for a trigger
    -- whose spell was countered out from under it -- and Parun.Engine.Game.cease
    -- files an ability as it ceases, the same reading for "copy that ability".
    -- Grows for the whole game, as `lastKnown` does.
    stackArchive :: !(Map.Map ObjectId.ObjectId Object.Object),
    -- | CR 603.10: the battlefield as it stood immediately after each unscanned
    -- event, keyed by group, one lazy entry per group; read by
    -- Event.eventTriggers, cleared as the scan consumes the log.
    battlefieldWhenTriggered :: !(Map.Map EventGroup.EventGroup (Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate ProjectedCharacteristics.ProjectedCharacteristics))),
    -- | CR 603.4: the whole game as it stood immediately after each unscanned
    -- event, keyed by group, which an intervening "if" is checked against; each
    -- entry's own copy of this field is empty. Written by
    -- Parun.Engine.Event.Trigger.fileBoards, cleared with `battlefieldWhenTriggered`.
    boardAfterEvent :: !(Map.Map EventGroup.EventGroup state),
    -- | CR 603.10a / 603.10b / 603.10c / 603.10d / 603.10f: the whole game
    -- immediately before each unscanned event that took a permanent off the
    -- battlefield, phased one out, unattached one, changed a permanent's
    -- controller or saw a player leave, keyed by group, the board a look-back
    -- ability reads; each entry's own copy of this field, of `boardAfterEvent`
    -- and of `boardAtControlSample` is empty. Written by
    -- Parun.Engine.Event.Record.fileBoardBefore, for Parun.Engine.Event.Record.sampleControl,
    -- Parun.Engine.Event.Caused.unattach, Parun.Engine.Phasing.phaseOutSet and
    -- Parun.Engine.Departure.leaveAll too, cleared with
    -- `battlefieldWhenTriggered`.
    boardBeforeEvent :: !(Map.Map EventGroup.EventGroup state),
    -- | Who controlled each permanent the last time
    -- Parun.Engine.Event.Record.sampleControl looked; diffing it against the live
    -- projection is what yields GameEvent.ControlChanged (CR 603.2). Rebuilt
    -- at every sample, so a first sighting is not a change.
    controlSample :: !(Map.Map ObjectId.ObjectId PlayerId.PlayerId),
    -- | The whole game as `controlSample` was taken from it, the board a
    -- control change the next sample finds is filed as having followed
    -- (`boardBeforeEvent`). Its own copy of this field and of the filed boards is
    -- empty.
    boardAtControlSample :: !(Maybe state),
    -- | CR 101.2 / 613.1b: the players `boardAtControlSample` bars from gaining
    -- control of each permanent (Guardian Beast), taken with `controlSample`.
    -- Projection.View.controllerOfGiven keeps a sampled controller a layer-2
    -- change would hand to one of them; held here because that module sits
    -- below Parun.Engine.ObjectRestriction, which answers it.
    controlBarred :: !(Map.Map ObjectId.ObjectId (Set.Set PlayerId.PlayerId)),
    -- | CR 603.8: each board since triggers were last placed that armed a state
    -- trigger no earlier one had, oldest first, beside what it armed. Each
    -- entry's own copy of this field and of the filed boards is empty. Written by
    -- Parun.Engine.Event.Trigger.holdBoard, cleared as triggers are placed.
    heldBoards :: ![HeldBoard.HeldBoard state],
    -- | CR 601.2i: the whole game as each spell whose text holds a
    -- Quantity.AsCast, or which is a permanent spell, became cast, beside the
    -- spell's id on it, so that reading answers what its text says when it is
    -- read (CR 612.1) of the board its caster cast it on. Keyed by the spell's
    -- id, then by the permanent's it became (CR 400.7d,
    -- Parun.Engine.Event.Carry.recast). Written by
    -- Parun.Engine.Cast.fileCastBoard, dropped where no text reads it by
    -- Parun.Engine.Event.Carry.forgetCastBoard, and read through
    -- Parun.Engine.Projection's framing; each entry's own copy of this field
    -- and of the other filed boards is empty. Grows for the whole game, as
    -- `lastKnown` does.
    boardAsCast :: !(Map.Map ObjectId.ObjectId (ObjectId.ObjectId, state)),
    -- | CR 614.6 / 608.2f: the destruction whose replacement's queued effects
    -- are running, a loop's one action over all its members, a simultaneous
    -- clause, or the payments of one offer (Parun.Engine.Event.Caused.asPartOf),
    -- its board's own copy of this field empty. Nothing outside those four.
    enclosingEvent :: !(Maybe (EnclosingEvent.EnclosingEvent state)),
    -- | CR 614.4 / 614.12: the board the first entry of the event under way began
    -- on, its entrants taken off, held until the event ends: the life totals a
    -- later member's condition reads, and the permanents whose effects still
    -- apply once a member's own entry took them
    -- (docs/decisions/whether-an-entry-s-effects-outlast-what-the-same-event-removes.md).
    -- Its own copy of this field is empty. Nothing outside an entry.
    boardAsEntryBegan :: !(Maybe state),
    -- | CR 611.2b: the rows a resolution stored whose "for as long as"
    -- duration has yet to begin, held off the board on a copy of it holding
    -- no other row until a later instruction of that resolution begins them
    -- (Parun.Engine.Expiry.sweepConditional). Its own copy of this field and
    -- of the filed boards is empty. Nothing while none waits.
    unbegunRows :: !(Maybe state),
    -- | CR 611.2b: how far each "for as long as" duration a spell or ability on
    -- the stack states has run, by that object and then by the duration's
    -- condition, its slots baked. Written by Parun.Engine.WaitingPeriod.sample
    -- and read by Parun.Engine.Expiry.arm.
    waitingPeriods :: !(Map.Map ObjectId.ObjectId (Map.Map Condition.Condition WaitingPeriod.WaitingPeriod)),
    -- | CR 400.2: by each card that is or was in a hand, the latest sight of it there of each
    -- other player a standing effect, control of its owner (CR 724.4) or a team
    -- (CR 810.5) has shown it to. Written by
    -- Parun.Engine.Event.Reveal.settleShown and read by
    -- Parun.Engine.PlayerView.knownHand.
    handSights :: !(Map.Map ObjectId.ObjectId (Map.Map PlayerId.PlayerId HandSight.HandSight))
  }
  deriving (Eq, Ord, Show)
