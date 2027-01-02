{-# LANGUAGE Safe #-}

-- CR 610.3 / 610.4: a zone change or phase-out a card makes "until" a specified
-- event, which is one one-shot effect with a duration rather than a pair of
-- abilities. Rule 610.4's second one-shot effect is
-- Parun.Engine.Phasing.phaseInDue.
module Parun.Engine.MoveDuration where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.DieResult as DieResult
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.LinkReaders as LinkReaders
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.DieResult as DieResult.Type
import qualified Parun.Types.EntryLink as EntryLink
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Links as Links
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.MonarchWatch as MonarchWatch
import qualified Parun.Types.MoveDuration as MoveDuration.Type
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PhasedOut as PhasedOut
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Resolution as Resolution
import qualified Parun.Types.ReturnEnding as ReturnEnding
import qualified Parun.Types.ReturnWatch as ReturnWatch
import qualified Parun.Types.RollWatch as RollWatch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnedUpOffDeck as TurnedUpOffDeck
import qualified Parun.Types.VisitRoll as VisitRoll
import qualified Parun.Types.Zone as Zone

-- | CR 610.3's specified event, as a question about the board.
--
-- The object's own zone rather than membership of GameState.battlefield:
-- phasing changes no zone (CR 702.26d), so a phased-out source has NOT left.
--
-- An id GameState.objects no longer answers for HAS left: a permanent that left
-- and came back is a different object (CR 400.7) and cannot re-arm a watch.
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
  Just slot -> Map.lookup slot (Binding.oneBySlot legal) >>= Recipient.objectOf

-- | CR 610.3a / 610.3b: has this duration's specified event already happened,
-- so the move it would make is declined?
--
-- A crowning is an EVENT, so it is looked for in the log, in or after the event
-- group TurnRegisters.stackedIn holds for the resolving object -- the first after
-- it was put on the stack, or for a triggered ability the first after its trigger
-- event. The log is this turn's, and no stack object outlives a turn.
--
-- data/scenarios/trigger/cr-610-3b-a-crowning-ahead-of-palace-jailers-exile-keeps-the-creature.json
-- is the proof, and its sibling
-- cr-610-3b-a-crowning-while-palace-jailers-exile-waits-for-the-stack-keeps-the-creature.json
-- that a crowning before the exile reaches the stack counts.
hasHappened :: MoveDuration.Type.MoveDuration -> Resolution.Resolution -> GameState.GameState -> Bool
hasHappened duration resolution gs = case duration of
  MoveDuration.Type.UntilLeavesTheBattlefield watched -> maybe True (\x -> hasLeftTheBattlefield x gs) (watchedObject watched (Resolution.source resolution) (Resolution.legal resolution))
  MoveDuration.Type.UntilAnOpponentBecomesTheMonarch -> case Map.lookup (Resolution.resolving resolution) (TurnRegisters.stackedIn (GameState.turn gs)) of
    Nothing -> False
    Just since ->
      Foldable.any
        ( \logged -> case LoggedEvent.event logged of
            GameEvent.BecameMonarch (Crowned.MkCrowned Crown.Monarch pid) -> LoggedEvent.group logged >= since && Game.areOpponents gs (Resolution.controller resolution) pid
            _ -> False
        )
        (Turn.eventsThisTurn gs)
  -- CR 901.11, looked for the way a crowning is.
  MoveDuration.Type.UntilAPlayerPlaneswalks away -> case Map.lookup (Resolution.resolving resolution) (TurnRegisters.stackedIn (GameState.turn gs)) of
    Nothing -> False
    Just since ->
      Foldable.any
        (\logged -> LoggedEvent.group logged >= since && isPlaneswalk (if away then Just (Resolution.source resolution) else Nothing) (LoggedEvent.event logged))
        (Turn.eventsThisTurn gs)
  -- CR 610.4c, looked for the way a crowning is, so never the roll that visited.
  MoveDuration.Type.UntilDieRolled watched -> case Map.lookup (Resolution.resolving resolution) (TurnRegisters.stackedIn (GameState.turn gs)) of
    Nothing -> False
    Just since ->
      Foldable.any
        ( \logged -> case LoggedEvent.event logged of
            GameEvent.RolledToVisit rolled -> LoggedEvent.group logged >= since && DieResult.answers (Game.teams gs) (Resolution.controller resolution) watched (VisitRoll.rolled rolled)
            _ -> False
        )
        (Turn.eventsThisTurn gs)

-- | The watch a move with this duration arms; Nothing only where hasHappened
-- declines the move. CR 726's watch is armed undischarged whoever holds the crown
-- now: Palace Jailer's ruling makes the ending a crowning, not a state.
endingOf :: MoveDuration.Type.MoveDuration -> Resolution.Resolution -> Maybe ReturnEnding.ReturnEnding
endingOf duration resolution = case duration of
  MoveDuration.Type.UntilLeavesTheBattlefield watched -> fmap ReturnEnding.Leaves (watchedObject watched (Resolution.source resolution) (Resolution.legal resolution))
  MoveDuration.Type.UntilAnOpponentBecomesTheMonarch ->
    Just (ReturnEnding.OpponentCrowned MonarchWatch.MkMonarchWatch {MonarchWatch.controller = Resolution.controller resolution, MonarchWatch.due = Nothing})
  MoveDuration.Type.UntilAPlayerPlaneswalks away -> Just (ReturnEnding.Planeswalked (if away then Just (Resolution.source resolution) else Nothing) Nothing)
  MoveDuration.Type.UntilDieRolled watched ->
    Just (ReturnEnding.DieRolled RollWatch.MkRollWatch {RollWatch.controller = Resolution.controller resolution, RollWatch.roll = watched, RollWatch.due = Nothing})

-- | CR 901.11; with an object, a planeswalk away from it (CR 901.11b).
isPlaneswalk :: Maybe ObjectId.ObjectId -> GameEvent.GameEvent -> Bool
isPlaneswalk left event = case event of
  GameEvent.TurnedUpOffDeck turned -> TurnedUpOffDeck.deck turned == SideDeck.Planar && Foldable.all (\plane -> Set.member plane (TurnedUpOffDeck.awayFrom turned)) left
  _ -> False

-- | CR 901.11: every "until a player planeswalks" watch not yet due, and every
-- "away from" one naming a card among these, is marked with the event group the
-- planeswalk is recorded in -- CR 610.3's moves and CR 610.4's phase-outs alike.
-- Called ahead of the GameEvent.TurnedUpOffDeck, so a planeswalk between two
-- settles is not missed.
markPlaneswalked :: Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
markPlaneswalked away = markEndings $ \group ending -> case ending of
  ReturnEnding.Planeswalked left Nothing | Foldable.all (\plane -> Set.member plane away) left -> ReturnEnding.Planeswalked left (Just group)
  _ -> ending

-- | CR 706.2: every "until you roll" watch not yet due that this roll to visit
-- answers is marked with the event group the roll is recorded in. Called ahead
-- of the GameEvent.RolledToVisit, as markPlaneswalked is of its event.
markRolled :: DieResult.Type.DieResult PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
markRolled settled gs =
  markEndings
    ( \group ending -> case ending of
        ReturnEnding.DieRolled watch | Maybe.isNothing (RollWatch.due watch) && DieResult.answers (Game.teams gs) (RollWatch.controller watch) (RollWatch.roll watch) settled -> ReturnEnding.DieRolled watch {RollWatch.due = Just group}
        _ -> ending
    )
    gs

-- | `marked`, given the event group the next event is recorded in, over every
-- CR 610.3 move's ending and CR 610.4 phase-out's.
markEndings :: (EventGroup.EventGroup -> ReturnEnding.ReturnEnding -> ReturnEnding.ReturnEnding) -> GameState.GameState -> GameState.GameState
markEndings marked gs =
  let mark = marked (Bookkeeping.nextEventGroup (GameState.bookkeeping gs))
      markRow row = case row of
        PhasedOut.Until under ending phasesIn -> PhasedOut.Until under (fmap mark ending) phasesIn
        _ -> row
   in gs
        { GameState.links = (GameState.links gs) {Links.movedUntil = fmap (\watch -> watch {ReturnWatch.ending = mark (ReturnWatch.ending watch)}) (Links.movedUntil (GameState.links gs))},
          GameState.phasedOut = fmap markRow (GameState.phasedOut gs)
        }

-- | Nothing while this ending's event has not happened; Just the group it
-- happened in otherwise, which is Nothing for a watched object with no logged
-- departure.
dueIn :: ReturnEnding.ReturnEnding -> GameState.GameState -> Maybe (Maybe EventGroup.EventGroup)
dueIn ending gs = case ending of
  ReturnEnding.Leaves watched
    | hasLeftTheBattlefield watched gs -> Just (Game.departedIn watched gs)
    | otherwise -> Nothing
  ReturnEnding.OpponentCrowned crowned -> fmap Just (MonarchWatch.due crowned)
  ReturnEnding.Planeswalked _ due -> fmap Just due
  ReturnEnding.DieRolled watch -> fmap Just (RollWatch.due watch)

-- | CR 610.3: register what a move with this duration made arrive as `arrived`
-- against the event ending it and `from`, the zone it came from. `before` is the
-- state the source's abilities are read off.
watchArrival :: Resolution.Resolution -> GameState.GameState -> MoveDuration.Type.MoveDuration -> Zone.Zone -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
watchArrival resolution before lasting from arrived gs = case endingOf lasting resolution of
  Nothing -> gs
  Just ending ->
    let source = Resolution.source resolution
        watch =
          ReturnWatch.MkReturnWatch
            { ReturnWatch.ending = ending,
              ReturnWatch.zone = from,
              ReturnWatch.link = EntryLink.MkEntryLink source (Game.readingAcquisition (Resolution.resolving resolution) source before source) (Resolution.resolving resolution),
              ReturnWatch.putter = Resolution.controller resolution
            }
     in gs {GameState.links = (GameState.links gs) {Links.movedUntil = Map.insert arrived watch (Links.movedUntil (GameState.links gs))}}

-- | CR 610.3: perform the second one-shot effect for every "until" whose
-- specified event has happened. A leaves watch is read off the board; a crowning
-- watch is marked by Parun.Engine.Monarch.crown with the crowning's event group.
--
-- Runs after every action of a resolution (Resolve.Common.observeAction), since
-- a later instruction reads the board it leaves (CR 608.2c), after each part of
-- a cost paid outside one (Cost.payPart, CR 601.2h), and in the settle loop for
-- every other event. The scenario
-- cr-610-3-austere-command-destroys-the-creature-its-first-mode-returned-from-banishing-light
-- proves the first. NOT a triggered ability: nobody gets a window to respond.
--
-- CR 610.3d: the returns created after one event are one event too, whichever
-- ending they watched, so every due return is keyed by the event group of its
-- specified event and each group moves as one (Event.changeZonesPutTogether),
-- earlier events first. Watched objects with no logged departure return theirs
-- together, after the rest. In data/scenarios/simultaneous-moves,
-- monarch-concession-frees-jailer-and-priest-prisoners-together proves one
-- group, monarch-losing-frees-jailer-prisoner-before-priest-prisoner the order
-- across groups, and herb-frees-priest-prisoner-before-jailer-prisoner that a
-- payment's returns precede the effect paid for.
--
-- CR 603.4 / 603.10: each event's returns come after it, so the board it left
-- is filed before they change it, an earlier group's returns included.
-- data/scenarios/trigger/cr-603-4-610-3-lifeline-ignores-the-giant-that-came-back-as-murder-destroyed-banisher-priest.json
-- proves it for a departure; filing between groups is a regression fence.
--
-- The entry goes whether or not the move happened (CR 614.6, or an id no longer
-- in the zone it was moved to): its duration has ended all the same.
--
-- CR 610.3c needs nothing here: the move names no controller, so the object
-- comes back to its owner. Who puts it back is the watch's putter (CR 110.2a,
-- docs/decisions/the-controller-of-an-until-move-puts-the-object-back.md;
-- data/scenarios/land-equilibrium's
-- cr-610-3-banisher-priest-s-controller-sacrifices-for-a-land-it-returns).
--
-- Parun.Engine.Event.Leave.leaveTheGame drops a watch whose KEY (the moved
-- object) leaves the game, never one whose source or controller does.
returnDue :: Settle.Settle -> Game.Type.Game Bool
returnDue settle = do
  gs <- State.get
  let -- Left before Right, so a logged event's returns precede the unlogged.
      batches =
        Map.fromListWith
          (flip (<>))
          ( do
              (oid, watch) <- Map.toList (Links.movedUntil (GameState.links gs))
              Just group <- [dueIn (ReturnWatch.ending watch) gs]
              pure (maybe (Right ()) Left group, [(oid, watch)])
          )
      discharge g oid = g {GameState.links = (GameState.links g) {Links.movedUntil = Map.delete oid (Links.movedUntil (GameState.links g))}}
  if Map.null batches
    then pure False
    else do
      Foldable.for_ (Map.elems batches) $ \batch -> do
        State.modify' Trigger.fileBoards
        arrived <- Event.changeZonesPutTogether settle (Map.fromList (fmap (fmap ReturnWatch.putter) (filter ((== Zone.Battlefield) . ReturnWatch.zone . snd) batch))) (fmap (fmap ReturnWatch.zone) batch)
        State.modify' (\g -> Foldable.foldl' discharge g (fmap fst batch))
        State.modify' (\g -> Foldable.foldl' linkArrival g (zip (fmap (ReturnWatch.link . snd) batch) arrived))
      pure True

-- CR 610.3 / 607.5: what the second one-shot effect puts onto the battlefield is
-- linked to the move's source (SourceLink.EnteredWith). Each batch member gets
-- its own watch's link, which names the resolution that made the move, so each
-- delayed ability reads only its own creator's returns
-- (SourceContext.readsEntrant). In data/scenarios/trigger, Lagrella's
-- counters-only-what-returns-under-your-control, dying-beside-banisher-priest and
-- twice-counters-each-instance-s-own-return scenarios.
linkArrival :: GameState.GameState -> (EntryLink.EntryLink, Seq.Seq ObjectId.ObjectId) -> GameState.GameState
linkArrival gs (link, arrivals) =
  Foldable.foldl'
    (\g new -> if Set.member new (GameState.battlefield g) then LinkReaders.recordEntry link new g else g)
    gs
    arrivals
