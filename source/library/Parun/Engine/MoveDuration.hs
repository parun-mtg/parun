{-# LANGUAGE Safe #-}

-- CR 610.3 / 610.4: a zone change or phase-out a card makes "until" a specified
-- event, which is one one-shot effect with a duration rather than a pair of
-- abilities.
--
-- Two halves live here: the EVENT -- has the duration's specified event
-- happened? -- which the resolver's CR 610.3a/b and 610.4b/c gates and both
-- sweeps ask, and rule 610.3's SECOND ONE-SHOT EFFECT, for every watch in
-- GameState.movedUntil, written by Parun.Engine.Resolve's MoveToZone arm whatever
-- the duration. Rule 610.4's is Parun.Engine.Phasing.phaseInDue, over the
-- PhasedOut.Until rows the PhaseOut arm writes.
--
-- THE INVARIANT: the closed half. Nothing here reads which card or which effect
-- moved the object -- a MoveDuration is a classification the resolver hands over,
-- and the sweep sees only ids and zones.
module Parun.Engine.MoveDuration where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.LinkReaders as LinkReaders
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.EntryLink as EntryLink
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.MonarchWatch as MonarchWatch
import qualified Parun.Types.MoveDuration as MoveDuration.Type
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PhasedOut as PhasedOut
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReturnEnding as ReturnEnding
import qualified Parun.Types.ReturnWatch as ReturnWatch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnedUpOffDeck as TurnedUpOffDeck
import qualified Parun.Types.Zone as Zone

-- | CR 610.3's specified event, as a question about the board: has this object
-- left the battlefield?
--
-- The object's own zone rather than membership of GameState.battlefield, and the
-- two differ for exactly one board: CR 702.26d says phasing changes no zone, so a
-- phased-out source has NOT left and the objects it moved stay where they are,
-- where the battlefield set excludes it (CR 702.26b).
--
-- An id GameState.objects no longer answers for HAS left: CR 400.7 deletes the
-- old incarnation and mints a new one at the destination, so a permanent that
-- left and came back is a different object and cannot re-arm a watch. That is
-- also what makes this exact for CR 610.3b, whose question is whether the event
-- has happened since the ability triggered.
hasLeftTheBattlefield :: ObjectId.ObjectId -> GameState.GameState -> Bool
hasLeftTheBattlefield oid gs = case Game.lookupObject oid gs of
  Nothing -> True
  Just obj -> Object.zone obj /= Zone.Battlefield

-- | The object whose leaving the battlefield ends a CR 610.3 move: the
-- source, or the one recipient a slot holds after CR 608.2b's re-validation.
-- Nothing for a slot holding no object, which Calix, Destiny's Hand's ruling
-- reads as the event having happened: a target enchantment gone or otherwise
-- illegal exiles nothing.
watchedObject :: Maybe SlotName.SlotName -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe ObjectId.ObjectId
watchedObject watched source legal = case watched of
  Nothing -> Just source
  Just slot -> case Map.lookup slot (Binding.oneBySlot legal) of
    Just (Recipient.ToObject oid) -> Just oid
    _ -> Nothing

-- | CR 610.3a / 610.3b: has this duration's specified event already happened,
-- so the move it would make is declined? Asked by the resolver, of the
-- resolving object `resolving` and its `source`, `legal` slots and
-- `controller`, before it gathers anything to move.
--
-- A crowning is an EVENT, so it is looked for in the log: a GameEvent.BecameMonarch
-- of an opponent of the controller, logged in or after the event group
-- TurnRegisters.stackedIn holds for the resolving object -- the first after it was
-- put on the stack, or for a triggered ability the first after its trigger
-- event. The log is this turn's, and no stack object outlives a turn. An
-- effect with no stack object behind it has nothing to have happened since.
--
-- data/scenarios/trigger/cr-610-3b-a-crowning-ahead-of-palace-jailers-exile-keeps-the-creature.json
-- is the proof: Jared Carthalion's trigger crowns bob ahead of Palace Jailer's
-- exile, and the creature stays. Its sibling
-- cr-610-3b-a-crowning-while-palace-jailers-exile-waits-for-the-stack-keeps-the-creature.json
-- proves a crowning among the state-based actions before the exile reaches
-- the stack.
hasHappened :: MoveDuration.Type.MoveDuration -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> GameState.GameState -> Bool
hasHappened duration resolving source legal controller gs = case duration of
  MoveDuration.Type.UntilLeavesTheBattlefield watched -> maybe True (\x -> hasLeftTheBattlefield x gs) (watchedObject watched source legal)
  MoveDuration.Type.UntilAnOpponentBecomesTheMonarch -> case Map.lookup resolving (TurnRegisters.stackedIn (GameState.turn gs)) of
    Nothing -> False
    Just since ->
      Foldable.any
        ( \logged -> case LoggedEvent.event logged of
            GameEvent.BecameMonarch (Crowned.MkCrowned Crown.Monarch pid) -> LoggedEvent.group logged >= since && Game.areOpponents gs controller pid
            _ -> False
        )
        (Turn.eventsThisTurn gs)
  -- CR 901.11's planeswalk is a GameEvent.TurnedUpOffDeck off a planar deck,
  -- looked for the way a crowning is.
  MoveDuration.Type.UntilAPlayerPlaneswalks -> case Map.lookup resolving (TurnRegisters.stackedIn (GameState.turn gs)) of
    Nothing -> False
    Just since ->
      Foldable.any
        (\logged -> LoggedEvent.group logged >= since && isPlaneswalk (LoggedEvent.event logged))
        (Turn.eventsThisTurn gs)

-- | The watch a move with this duration arms, for the move's source, `legal`
-- slots and the effect's controller; Nothing only where hasHappened declines
-- the move. CR 726's watch is armed undischarged whoever holds the crown now,
-- so an opponent who already holds it does not free the object: Palace
-- Jailer's ruling makes the ending a crowning, not a state.
endingOf :: MoveDuration.Type.MoveDuration -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> Maybe ReturnEnding.ReturnEnding
endingOf duration source legal controller = case duration of
  MoveDuration.Type.UntilLeavesTheBattlefield watched -> fmap ReturnEnding.Leaves (watchedObject watched source legal)
  MoveDuration.Type.UntilAnOpponentBecomesTheMonarch ->
    Just (ReturnEnding.OpponentCrowned MonarchWatch.MkMonarchWatch {MonarchWatch.controller = controller, MonarchWatch.due = Nothing})
  MoveDuration.Type.UntilAPlayerPlaneswalks -> Just (ReturnEnding.Planeswalked Nothing)

-- | CR 901.11: a planeswalk is a card moved off a planar deck and turned face up.
isPlaneswalk :: GameEvent.GameEvent -> Bool
isPlaneswalk event = case event of
  GameEvent.TurnedUpOffDeck turned -> TurnedUpOffDeck.deck turned == SideDeck.Planar
  _ -> False

-- | CR 901.11: a player is about to planeswalk, so every "until a player
-- planeswalks" watch not yet due is marked with the event group the planeswalk
-- is recorded in -- CR 610.3's moves and CR 610.4's phase-outs alike. Called
-- ahead of the GameEvent.TurnedUpOffDeck, as Parun.Engine.Monarch.crown marks a
-- crowning watch, so a planeswalk between two settles is not missed.
markPlaneswalked :: GameState.GameState -> GameState.GameState
markPlaneswalked gs =
  let group = Bookkeeping.nextEventGroup (GameState.bookkeeping gs)
      mark ending = case ending of
        ReturnEnding.Planeswalked Nothing -> ReturnEnding.Planeswalked (Just group)
        _ -> ending
      markRow row = case row of
        PhasedOut.Until under ending phasesIn -> PhasedOut.Until under (fmap mark ending) phasesIn
        _ -> row
   in gs
        { GameState.movedUntil = fmap (\watch -> watch {ReturnWatch.ending = mark (ReturnWatch.ending watch)}) (GameState.movedUntil gs),
          GameState.phasedOut = fmap markRow (GameState.phasedOut gs)
        }

-- | Nothing while this ending's event has not happened; Just the group it
-- happened in otherwise, which is Nothing for a watched object with no logged
-- departure. CR 610.3's returns and CR 610.4's phase-ins both read it.
dueIn :: ReturnEnding.ReturnEnding -> GameState.GameState -> Maybe (Maybe EventGroup.EventGroup)
dueIn ending gs = case ending of
  ReturnEnding.Leaves watched
    | hasLeftTheBattlefield watched gs -> Just (Game.departedIn watched gs)
    | otherwise -> Nothing
  ReturnEnding.OpponentCrowned crowned -> fmap Just (MonarchWatch.due crowned)
  ReturnEnding.Planeswalked due -> fmap Just due

-- | CR 610.3: perform the second one-shot effect for every "until" whose
-- specified event has happened, returning each object to the zone it came from.
-- A leaves watch is read off the board; a crowning watch is marked by
-- Parun.Engine.Monarch.crown with the crowning's event group.
--
-- Runs after every action of a resolution (Resolve.Common.observeAction), since
-- a later instruction reads the board it leaves (CR 608.2c), after each part of a
-- cost paid outside one (Cost.payInOrder, CR 601.2h), and in the settle loop for
-- every other event. Austere Command's scenario
-- cr-610-3-austere-command-destroys-the-creature-its-first-mode-returned-from-banishing-light
-- proves the first. What it is NOT is a triggered ability -- rule 610.3 gives
-- nobody a window to respond, and a return that used the stack could be
-- countered or removed -- see #2626.
--
-- CR 610.3d: the returns created after one event are one event too, whichever
-- ending they watched, so every due return is keyed by the event group of
-- its specified event -- the crowning's, or the logged departure of the
-- object a move watches (a GameEvent.Moved, or the GameEvent.LeftTheGame of CR
-- 800.4a) -- and each group moves as one (Event.changeZonesTogether), earlier
-- events first. Watched objects with no logged departure return theirs
-- together, after the rest. data/scenarios/simultaneous-moves' Banisher Priest
-- and Palace Jailer boards prove one register's group, and its concession board
-- a Jailer's and a Priest's prisoner returning as one, and
-- monarch-losing-frees-jailer-prisoner-before-priest-prisoner the order across
-- groups. Its Heart-Shaped Herb board proves a payment's returns precede the
-- effect paid for.
--
-- CR 603.4 / 603.10: each event's returns come after it, so the board it left is
-- filed before they change it, an earlier group's returns included.
-- data/scenarios/trigger's Lifeline, Planar Void and Slaughterhouse Bouncer
-- scenarios prove it for a departure; filing between groups is a regression
-- fence.
--
-- The entry goes whether or not the move happened. A cancelled move (CR 614.6) or
-- an id that is no longer in the zone it was moved to has had its duration end all
-- the same, and rule 610.3 creates the second one-shot effect once.
--
-- CR 610.3c -- "returns under its owner's control" -- is the door's own answer
-- rather than a decision made here: the move names no controller, so the arrival
-- takes the rules' default and the object comes back to its owner. The board-effect scenario "CR 610.3c Banisher Priest: the Priest's death returns the Giant to bob" fences that (a creature
-- exiled by another seat's ability comes back to its owner, not to the exiler),
-- but it is a fence and not a proof: a ReturnWatch records no controller, so the
-- other reading cannot be spelled here to mutate against. Who puts it back is
-- the watch's putter (CR 110.2a,
-- docs/decisions/the-controller-of-an-until-move-puts-the-object-back.md), proved
-- by data/scenarios/land-equilibrium's Banisher Priest scenario.
--
-- Parun.Engine.Event.Leave.leaveTheGame drops a watch whose KEY (the moved object)
-- leaves the game, never one whose source or controller does, so either
-- duration survives its controller's departure.
returnDue :: Settle.Settle -> Game.Type.Game Bool
returnDue settle = do
  gs <- State.get
  let -- Left before Right, so a logged event's returns precede the unlogged.
      batches =
        Map.fromListWith
          (flip (<>))
          ( do
              (oid, watch) <- Map.toList (GameState.movedUntil gs)
              Just group <- [dueIn (ReturnWatch.ending watch) gs]
              pure (maybe (Right ()) Left group, [(oid, watch)])
          )
      discharge g oid = g {GameState.movedUntil = Map.delete oid (GameState.movedUntil g)}
  if Map.null batches
    then pure False
    else do
      Foldable.for_ (Map.elems batches) $ \batch -> do
        State.modify' Trigger.fileBoards
        arrived <- Event.changeZonesPutTogether settle (Map.fromList (fmap (fmap ReturnWatch.putter) (filter ((== Zone.Battlefield) . ReturnWatch.zone . snd) batch))) (fmap (fmap ReturnWatch.zone) batch)
        State.modify' (\g -> Foldable.foldl' discharge g (fmap fst batch))
        State.modify' (\g -> Foldable.foldl' linkArrival g (zip (fmap (ReturnWatch.link . snd) batch) arrived))
      pure True

-- CR 610.3 / 607.5: the second one-shot effect is the move's source's effect
-- too, so what it puts onto the battlefield is linked to that source
-- (Filter.EnteredWithSource) -- Lagrella, the Magpie's "this way", which
-- data/scenarios/trigger/lagrella-the-magpie-counters-only-what-returns-under-your-control.json
-- proves. Each batch member gets its own watch's link: Lagrella's
-- dying-beside-banisher-priest scenario proves the alignment. The link names
-- the resolution that made the move, so each delayed ability reads only its
-- own creator's returns (SourceContext.readsEntrant): Lagrella's
-- twice-counters-each-instance-s-own-return scenario proves it.
linkArrival :: GameState.GameState -> (EntryLink.EntryLink, Seq.Seq ObjectId.ObjectId) -> GameState.GameState
linkArrival gs (link, arrivals) =
  Foldable.foldl'
    (\g new -> if Set.member new (GameState.battlefield g) then LinkReaders.recordEntry link new g else g)
    gs
    arrivals
