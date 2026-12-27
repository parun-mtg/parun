{-# LANGUAGE Safe #-}

-- The turn-scoped event log (CR 608.2i) and its simultaneity brackets (CR
-- 608.2f, 704.3): the single append point every event goes through.
module Parun.Engine.Event.Record where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Lazy as Map.Lazy
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.ObjectRestriction as ObjectRestriction
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Restamp as Restamp
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.Arrival as Arrival
import qualified Parun.Types.ArrivalEnd as ArrivalEnd
import qualified Parun.Types.BattlefieldCandidate as BattlefieldCandidate
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.ControlChanged as ControlChanged
import qualified Parun.Types.ControlClock as ControlClock
import qualified Parun.Types.Discarded as Discarded
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.EnteringTogether as EnteringTogether
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GraveyardArrangement as GraveyardArrangement
import qualified Parun.Types.GraveyardOrder as GraveyardOrder
import qualified Parun.Types.Instructed as Instructed
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Milled as Milled
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Sight as Sight
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- CR 608.2i: append one entry to the turn-scoped log. The single APPEND point,
-- which is also what lets it be where CR 603.10's "immediately after an event" is
-- sampled: the caller has already applied the event to the board by the time it
-- gets here, so the pre-append state IS the board the rule asks about, and
-- Snapshots.battlefieldWhenTriggered files it under this event's group.
--
-- Sampled at EVERY record, not only at the one that opens a batch, and the
-- overwrite within a group is deliberate rather than waste: a group is CR 608.2f's
-- single event, its members are applied and recorded one at a time, and the rule
-- asks about the board after the whole thing -- so the last member's sample is the
-- right one and the earlier thunks are dropped unforced.
--
-- Cheap for that reason: the thunk a discarded sample left is never projected, and
-- the one that survives is projected at the scan, which would have projected the
-- board there anyway. Hence the lazy insert in recordEventOver: a strict one
-- projects the board at every record. What the change costs against a per-batch sample is one
-- projection per event GROUP instead of one per batch.
--
-- The group stamped on the entry is CR 704.3 / CR 608.2f's "single event": a
-- fresh one per record, unless a `simultaneously` bracket is open, in which case
-- every event in its body shares the one the bracket froze. Only advanced at
-- depth 0, which is what freezes it.
recordEvent :: GameEvent.GameEvent -> GameState.GameState -> GameState.GameState
recordEvent event gs = recordEventOver (Trigger.battlefieldCandidates gs) event gs

-- CR 608.2i: record that this spell or ability had this player do this, once
-- however many times it does: Game.instructedThisTurn counts the object.
recordInstructed :: InstructedAct.InstructedAct -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
recordInstructed act who object gs =
  let event = GameEvent.Instructed (Instructed.MkInstructed act who object)
   in if Foldable.any ((== event) . LoggedEvent.event) (TurnRegisters.events (GameState.turn gs)) then gs else recordEvent event gs

-- CR 603.10a / 603.10b / 603.10d: file `before` as the board the next event's
-- group looks back to.
-- The first filing stands: in a CR 608.2f group it is the board before any of
-- the group's permanents left. A regression fence: every multi-permanent group
-- in the suite moves with one batch board, so a later filing would read the same.
fileBoardBefore :: GameState.GameState -> GameState.GameState -> GameState.GameState
fileBoardBefore = fileBoardOn (\over snaps -> snaps {Snapshots.boardBeforeEvent = over (Snapshots.boardBeforeEvent snaps)})

-- CR 603.4: file `after` as the game the next event's group happened on
-- (Snapshots.boardAfterEvent), for an event recorded after that moment
-- (`becameTarget`). The first filing stands, as Trigger.fileBoards' does.
fileBoardAfter :: GameState.GameState -> GameState.GameState -> GameState.GameState
fileBoardAfter = fileBoardOn (\over snaps -> snaps {Snapshots.boardAfterEvent = over (Snapshots.boardAfterEvent snaps)})

-- File `board`, its own filed boards emptied, under the next event's group in
-- the map `field` updates, unless one is filed there already.
fileBoardOn :: ((Map.Map EventGroup.EventGroup GameState.GameState -> Map.Map EventGroup.EventGroup GameState.GameState) -> Snapshots.Snapshots GameState.GameState -> Snapshots.Snapshots GameState.GameState) -> GameState.GameState -> GameState.GameState -> GameState.GameState
fileBoardOn field board gs =
  gs {GameState.snapshots = field (Map.insertWith (\_ kept -> kept) (Bookkeeping.nextEventGroup (GameState.bookkeeping gs)) (Trigger.withoutFiledBoards board)) (GameState.snapshots gs)}

-- The OBSERVATION POINT for a control change (CR 613.1b puts control in layer 2,
-- so the projection re-reads it live and nothing announces the answer changing).
-- Diffs the live controller of every battlefield permanent against
-- Snapshots.controlSample, records a GameEvent.ControlChanged for each
-- difference, stores the new snapshot, and reports whether it recorded anything.
--
-- MINTING AN EVENT is what makes this different from the three other samplers
-- (Summoning.checkControlContinuity, Combat.removeChanged, Ring.endOnControlChange), which
-- each clear one piece of stored state and tell nobody: a trigger condition cannot
-- be written against stored state that quietly changes, so CR 603.2 needs an entry
-- in the log. FIRST SIGHTING IS NOT A CHANGE, so a permanent entering mints no
-- event, and the snapshot is REBUILT from the battlefield -- CR 400.7 gives what
-- comes back a new id, so a creature borrowed, killed and reanimated does not
-- come home. Terminates: it only mints on a difference.
--
-- CR 702.30a's clock rides the same pass, because it asks the same question of
-- the same map and Projection.controlGrants is the expensive part. A window
-- opens on every ARRIVAL -- each difference the diff above found, plus the first
-- sighting it declines to mint an event for, CR 110.2's battlefield entry being
-- one of those. OVERWRITING, and on a RETURN as much as on a first arrival: rule
-- 702.30a asks whether the permanent came under your control since your last
-- upkeep, not whether this is the first time you ever controlled it, so a seat
-- whose window ran out gets a fresh one when control comes back to it
-- (Parun.KeywordTriggerSpec's "control coming back re-opens the window it
-- closed"). Two samples straddling a change and a change back see no difference
-- and open nothing, which is the gap Summoning.checkControlContinuity documents,
-- for that function's reason.
--
-- A permanent phased out at the last sample is no arrival when it is back under
-- the player it phased out under (CR 702.26d). Back under another, it is one,
-- though no event is minted
-- (docs/decisions/when-a-permanent-phasing-in-under-another-player-came-under-their-control.md).
--
-- Taken at every priority settle (CR 704.3) and after every action a
-- resolution performs (Resolve.Common.observeAction), so a permanent that
-- changes hands twice in one resolution mints two events, each looking back to
-- the board after the instruction before it. data/scenarios's Fiery Confluence
-- and Khârn the Betrayer scenario proves it.
sampleControl :: Game.Type.Game Bool
sampleControl = do
  current <- State.get
  let -- CR 101.2: who this board bars from gaining control of each permanent,
      -- which this sample and the next projection's layer 2 are held to
      -- (Snapshots.controlBarred). Stored before sampling, so a hold that
      -- lapsed on this board (Guardian Beast tapping) changes control on this
      -- sample and not the next, as CR 603.2 asks. Kept because the CR states
      -- it: no path observes the later sample, since another sample precedes
      -- every priority (data/scenarios's Guardian Beast and Zidane scenario
      -- stays green without it).
      barred = ObjectRestriction.barredGainers (Set.toList (GameState.battlefield current)) current
      gs = current {GameState.snapshots = (GameState.snapshots current) {Snapshots.controlBarred = barred}}
      grants = Projection.controlGrants gs
      sampled =
        Map.fromList $ do
          oid <- Set.toList (GameState.battlefield gs)
          pid <- Maybe.maybeToList (Projection.controllerOfGiven grants oid gs)
          pure (oid, pid)
      changes = do
        (oid, after) <- Map.toList sampled
        before <- Maybe.maybeToList (Map.lookup oid (Snapshots.controlSample (GameState.snapshots gs)))
        Monad.guard (before /= after)
        pure (GameEvent.ControlChanged (ControlChanged.MkControlChanged oid before after))
      phasedOut = maybe Map.empty (fmap Game.storedPlayer . GameState.phasedOut) (Snapshots.boardAtControlSample (GameState.snapshots gs))
      known = Map.union (Snapshots.controlSample (GameState.snapshots gs)) phasedOut
      arrivals = do
        (oid, after) <- Map.toList sampled
        Monad.guard (Map.lookup oid known /= Just after)
        pure (oid, after)
      gain (oid, who) objs = case Map.lookup oid objs of
        Just obj -> Map.insert oid obj {Object.controlClock = Map.insert who ControlClock.Gained (Object.controlClock obj)} objs
        Nothing -> objs
      board = gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.boardAfterEvent = Map.empty, Snapshots.boardBeforeEvent = Map.empty, Snapshots.boardAtControlSample = Nothing}}
  State.put gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.controlSample = sampled, Snapshots.boardAtControlSample = seq board (Just board)}, GameState.objects = Foldable.foldr gain (GameState.objects gs) arrivals}
  -- CR 603.2's simultaneity: two permanents whose control reverted in the same CR
  -- 514.2 sweep changed hands at the same moment, so the batch is one event group.
  -- CR 603.10d: the batch looks back to the board the previous sample read.
  Monad.unless (Foldable.null changes) . simultaneously $
    State.modify' (\g -> Foldable.foldl' (flip recordEvent) (maybe g (\x -> fileBoardBefore x g) (Snapshots.boardAtControlSample (GameState.snapshots gs))) changes)
  pure (not (Foldable.null changes))

-- CR 603.2 / 609.1: that `pid` performed `action`, caused by the spell or ability
-- whose effect `gs` is performing (Scratch.causing), if any. The one maker of a
-- GameEvent.PlayerActed.
actEvent :: GameState.GameState -> PlayerAction.PlayerAction -> PlayerId.PlayerId -> GameEvent.GameEvent
actEvent gs action pid = GameEvent.PlayerActed PlayerActed.MkPlayerActed {PlayerActed.action = action, PlayerActed.player = pid, PlayerActed.causedBy = Scratch.causing (GameState.scratch gs)}

-- `actEvent`, recorded as it happens.
recordAct :: PlayerAction.PlayerAction -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
recordAct action pid gs = recordEvent (actEvent gs action pid) gs

-- `recordEvent`, filing `sample` as CR 603.10's board rather than sampling the
-- state the entry is appended to: for an event the caller records after the
-- moment it happened (`becameTarget`'s reason), or for a caller recording many
-- on one unchanged board (Mana.triggeredYields').
recordEventOver :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameEvent.GameEvent -> GameState.GameState -> GameState.GameState
recordEventOver sample event gs =
  let group = Bookkeeping.nextEventGroup (GameState.bookkeeping gs)
      logged = LoggedEvent.MkLoggedEvent {LoggedEvent.group = group, LoggedEvent.event = event}
      recorded =
        ( Game.overTurn
            (\registers -> registers {TurnRegisters.events = TurnRegisters.events (GameState.turn gs) |> logged})
            (involveActedOn event (exposeShown event gs))
        )
          { GameState.snapshots =
              (GameState.snapshots gs)
                { Snapshots.battlefieldWhenTriggered =
                    Map.Lazy.insert group sample (Snapshots.battlefieldWhenTriggered (GameState.snapshots gs))
                }
          }
   in -- Forced, as the log lasts the turn and a thunk in it would hold the state.
      seq logged (if eventOpen gs then recorded else endEventGroup recorded)

-- CR 607.2e: note the cards the next event's group put into exile
-- (`noteCards`), judged once for the whole group as it ends (CR 608.2f), on
-- the board its triggers are read off:
-- docs/decisions/whether-bell-borca-notes-as-a-mass-exile-restores-her-abilities.md.
-- A permanent the group itself put onto the battlefield was not there as the
-- cards were put into exile (Bell Borca's ruling, 2020-11-10). The scenario
-- cr-607-2e-a-card-exiled-as-it-enters-beside-another-is-not-noted proves it.
noteExiled :: GameState.GameState -> GameState.GameState
noteExiled gs =
  let group = Bookkeeping.nextEventGroup (GameState.bookkeeping gs)
      arrival zc = if ZoneChange.to zc == Zone.Exile then [ZoneChange.object zc] else []
      exiledBy event = case event of
        GameEvent.Moved m -> arrival (Moved.change m)
        GameEvent.CardArrived zc -> arrival zc
        -- Nor GameEvent.ArrivedUnseen, which nothing sees arrive:
        -- docs/decisions/whether-a-phased-out-permanent-exiled-with-its-departed-controller-leaves-visibly.md.
        _ -> []
      ofGroup = Seq.takeWhileR ((== group) . LoggedEvent.group) (TurnRegisters.events (GameState.turn gs))
      stood oid _ = Game.entryGroup oid gs /= Just group
   in noteCards (Map.filterWithKey stood (Trigger.battlefieldAt group gs)) (Foldable.concatMap (exiledBy . LoggedEvent.event) ofGroup) gs

-- CR 607.2e: each permanent of `sample` whose static ability notes the cards
-- put into exile (Modification.NotesExiled) notes the mana value of each of
-- `arrived` that is a card, in TurnRegisters.notedThisTurn. Read off the card
-- in exile and not where it came from (Bell Borca's ruling, 2020-11-10), so 0
-- face down (CR 406.3a), and as it last was there if it has left (CR 608.2h).
-- A token is no card (CR 108.2b), and CR 400.8's re-exiled card has just been
-- exiled.
noteCards :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
noteCards sample arrived gs =
  let cards = filter (\oid -> maybe False Game.sourceIsCard (Game.sourceOfWithLastKnown oid gs)) arrived
      notes modification = case modification of
        Modification.NotesExiled -> True
        _ -> False
      noting = Map.keys (Map.filter (PC.notesExiled . BattlefieldCandidate.characteristics) sample)
      numbers = fmap (\oid -> Maybe.fromMaybe 0 (Filter.manaValue =<< Projection.viewWithLastKnown oid gs oid)) cards
      note oid = Map.insertWith Set.union oid (Set.fromList (fmap ((,) (Game.acquisitionOf oid gs)) numbers))
      noted = Foldable.foldr note (TurnRegisters.notedThisTurn (GameState.turn gs)) noting
   in -- The gate, so that an exile no permanent notes projects no board.
      if Foldable.null cards || not (Projection.grantInForce notes gs)
        then gs
        else -- Forced, or an unread map would hold every board of the turn.
          seq noted (Game.overTurn (\registers -> registers {TurnRegisters.notedThisTurn = noted}) gs)

-- CR 801.16: every object an event acts on is involved in whatever the game is
-- doing, so under limited range its controller is stamped (Game.involve) --
-- CR 108.4a's owner off the battlefield and the stack, which
-- Projection.controllerOf answers, and last known information for an id that
-- left. The objects are CR 801.7's (Trigger.participants). Only a game using
-- limited range reads the stamp, so only one looks the controllers up.
--
-- Parun.RangeOfInfluenceSpec's Synthetic Spore Tithe loop proves the
-- battlefield read. The last-known read is a regression fence: no loop in the
-- suite moves an otherwise uninvolved player's permanent off the battlefield.
involveActedOn :: GameEvent.GameEvent -> GameState.GameState -> GameState.GameState
involveActedOn event gs = involveInRange (Maybe.mapMaybe (\x -> Projection.controllerWithLastKnown x gs) (fst (Trigger.participants event))) gs

-- CR 104.4f: Game.involve for these players, under limited range only.
involveInRange :: [PlayerId.PlayerId] -> GameState.GameState -> GameState.GameState
involveInRange pids gs
  | GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs)) == RangeOfInfluence.unlimited = gs
  | otherwise = Foldable.foldr Game.involve gs pids

-- CR 704.3 / CR 608.2f: run `body` as ONE event, so every event it records
-- shares an EventGroup and CR 603.10a's look-back can tell "at the same time"
-- from "one after the other".
--
-- A BRACKET rather than a parameter, because the sites that know a body is one
-- event are not the sites that record its events: CR 704.3's state-based-action
-- pass drives half a dozen funnels, and CR 701.8's batched destruction runs a CR
-- 616.1 replacement loop per member. Everything either reaches is inside the one
-- event by the same rule.
--
-- Every caller must be able to cite the rule that makes its body a single event;
-- a bracket placed wider than such a rule reaches silently fuses two real events,
-- which is exactly the error this type exists to make impossible.
--
-- The OUTERMOST bracket wins. Nesting keeps the depth above zero, so an inner
-- bracket neither mints a group nor ends the outer one's -- the same posture CR
-- 616.1g's nested entry loops already take, where the outer event owns the inner
-- ones.
--
-- The group is spent on exit whether or not the body recorded anything, so a
-- bracket leaves a gap rather than leaking its group to the next event.
--
-- Not bracketed: CR 508.1's attacker declaration (rule 508.1f's taps aside), so
-- the events it records are read as a sequence. Token creation is bracketed by
-- the instruction that creates (Resolve's Create and CreateCopy arms), not by
-- Event.createTokens, so a token minted partway through a batch by any other
-- road enters at a group of its own, which is what
-- Parun.Engine.Event.Trigger's `arrivedOnBattlefieldLater` reads to keep it from
-- witnessing the batch's earlier events. CR 510.2's combat damage IS: Parun.Engine.Damage.applyDamage
-- brackets each combat damage step -- the damage and its CR 120.3 results, with
-- lifelink's gains recorded after the bracket closes, since CR 702.15e makes
-- each source's gain an event of its own. So is CR 608.2f's one damage
-- instruction, through Parun.Engine.Damage.applyDamage.
--
-- The body is also one arrivingTogether scope, so CR 401.4 and CR 404.3 are
-- settled before the group closes.
simultaneously :: Game.Type.Game a -> Game.Type.Game a
simultaneously body = do
  State.modify' openEventGroup
  result <- arrivingTogether body
  State.modify' closeEventGroup
  pure result

-- CR 401.4 / 404.3's scope: the cards a replacement redirects into a library,
-- and the cards put into a graveyard, while `body` runs are put there "at the
-- same time", and their owners arrange them as it ends (arrangeArrivals).
-- `simultaneously` opens one. The OUTERMOST scope wins, `simultaneously`'s
-- posture. The one-use rows held in it are spent as it ends
-- (Replacement.spendHeld).
arrivingTogether :: Game.Type.Game a -> Game.Type.Game a
arrivingTogether body = do
  open <- State.gets (Maybe.isJust . Scratch.arrivals . GameState.scratch)
  if open
    then body
    else do
      State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.arrivals = Just Seq.empty}})
      result <- body
      arrangeArrivals
      State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.enteredFrom = Map.empty}})
      State.modify' Game.endEntryEvent
      State.modify' Replacement.spendHeld
      pure result

-- CR 401.4: "if an effect puts two or more cards in a specific position in a
-- library at the same time, the owner of those cards may arrange them in any
-- order"; CR 404.3 says the same of a graveyard. The arrivals the scope recorded
-- (noteArrival), grouped by owner and end; a group of two or more MOVES is asked
-- of its owner -- Prompt.ArrangeLibraryArrivals or
-- Prompt.ArrangeGraveyardCards -- and the cards are rewritten into the slots
-- they already hold. A lone move is one order -- a melded permanent's two cards
-- were arranged by CR 713.8a as they moved. Only CARDS are arranged (CR
-- 404.3's "two or more cards"): a token or a copy of a spell (CR 108.2) in the
-- group keeps its slot.
--
-- A graveyard batch is asked only of an owner whose Player.graveyardOrder is
-- Matters. Otherwise it keeps the order it moved in, which is the owner's own
-- standing answer (Parun.Types.GraveyardOrder), not the engine's choice.
--
-- After the fact rather than before each move, which no reader can tell apart:
-- nothing inside the scope reads a library's or a graveyard's order.
--
-- Parun.ZoneChangeSpec's Library of Leng, Wheel of Sun and Moon and Volrath's
-- Shapeshifter CR 401.4 / 404.3 cases prove it.
arrangeArrivals :: Game.Type.Game ()
arrangeArrivals = do
  pending <- State.gets (Maybe.fromMaybe Seq.empty . Scratch.arrivals . GameState.scratch)
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.arrivals = Nothing}})
  Monad.unless (Seq.null pending) $ do
    gs0 <- State.get
    let movesAt owner end = filter (\arrival -> Arrival.owner arrival == owner && Arrival.end arrival == end) (Foldable.toList pending)
        ends = Set.toAscList (Set.fromList (fmap Arrival.end (Foldable.toList pending)))
        asked owner end = case end of
          ArrivalEnd.IntoLibrary _ -> True
          ArrivalEnd.OntoGraveyard -> maybe GraveyardOrder.Indifferent Player.graveyardOrder (Map.lookup owner (GameState.players gs0)) == GraveyardOrder.Matters
    Foldable.for_ (Game.apnapOrder gs0) $ \owner -> Foldable.for_ ends $ \end -> do
      let moves = movesAt owner end
          members = Set.fromList (Foldable.concatMap (Foldable.toList . Arrival.cards) moves)
      Monad.when (Foldable.length moves >= 2 && asked owner end) $
        case end of
          ArrivalEnd.OntoGraveyard -> arrangeGraveyard (Just owner) owner members
          ArrivalEnd.IntoLibrary position -> do
            gs <- State.get
            let pile = Map.findWithDefault Seq.empty owner (GameState.library gs)
                held = fmap fst (filter (\(_, oid) -> Set.member oid members && Game.isCardObject oid gs) (zip [0 :: Int ..] (Foldable.toList pile)))
                -- From the arrival end inward, the prompt's reading. A library's
                -- top is its first member.
                slots = case position of
                  LibraryPosition.Top -> held
                  LibraryPosition.Bottom -> reverse held
                batch = fmap (Seq.index pile) slots
                rewrite arranged zone = Foldable.foldl' (\acc (slot, oid) -> Seq.update slot oid acc) zone (zip slots arranged)
            Monad.when (Foldable.length batch >= 2) $ do
              answer <- Game.choose (Prompt.ArrangeLibraryArrivals (Decide.deciderFor owner gs) owner position batch)
              State.modify' (\g -> g {GameState.library = Map.adjust (rewrite (Game.permute batch answer)) owner (GameState.library g)})

-- CR 404.2 / 404.3: `decider` puts the cards among `members` back into
-- `owner`'s graveyard at the slots they hold, in an order they state from the
-- top down (Prompt.ArrangeGraveyardCards, whose AnyOrder keeps the order they
-- lie in); Nothing for a random order nobody states (Prompt.Shuffle). A
-- rewrite and no zone change, so CR 400.7 mints no new incarnation. Only CARDS
-- are arranged, arrangeArrivals' reading. Asked at two or more, as
-- Parun.Engine.Resolve.Common.arrangeInLibrary is. The
-- owner's Parun.Types.GraveyardOrder gates only arrangeArrivals' CR 404.3
-- batches, not an instruction to reorder.
--
-- arrangeArrivals' graveyard batches and Effect.Arrange's graveyard (Fossil
-- Find, Search for Survivors) both come here; their scenarios prove it.
arrangeGraveyard :: Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> Set.Set ObjectId.ObjectId -> Game.Type.Game ()
arrangeGraveyard decider owner members = do
  gs <- State.get
  let pile = Map.findWithDefault Seq.empty owner (GameState.graveyard gs)
      -- A graveyard's top is its last member (Game.topOfGraveyard).
      slots = reverse (fmap fst (filter (\(_, oid) -> Set.member oid members && Game.isCardObject oid gs) (zip [0 :: Int ..] (Foldable.toList pile))))
      batch = fmap (Seq.index pile) slots
      rewrite arranged = State.modify' (\g -> g {GameState.graveyard = Map.adjust (\zone -> Foldable.foldl' (\acc (slot, oid) -> Seq.update slot oid acc) zone (zip slots arranged)) owner (GameState.graveyard g)})
  Monad.when (Foldable.length batch >= 2) $ case decider of
    Just pid -> do
      answer <- Game.choose (Prompt.ArrangeGraveyardCards (Decide.deciderFor pid gs) pid batch)
      case answer of
        GraveyardArrangement.AnyOrder -> pure ()
        GraveyardArrangement.InOrder order -> rewrite (Game.permute batch order)
    Nothing -> rewrite . Game.honourShuffle batch =<< Game.ask (Prompt.Shuffle batch)

-- CR 401.4 / 404.3's record: inside an arrivingTogether scope, note a move to
-- an end of `owner`'s library or onto their graveyard. Outside one the move is
-- alone, and one move is one order.
noteArrival :: PlayerId.PlayerId -> ArrivalEnd.ArrivalEnd -> Seq.Seq ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
noteArrival owner end cards gs =
  gs {GameState.scratch = (GameState.scratch gs) {Scratch.arrivals = fmap (|> Arrival.MkArrival owner end cards) (Scratch.arrivals (GameState.scratch gs))}}

-- CR 404.3: drop the graveyard arrivals of `cards` from the open scope, for a
-- move whose instruction already had the owner order them (a surveil's
-- Prompt.ChooseSurveil answer).
arrangedAlready :: Seq.Seq ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
arrangedAlready cards gs =
  let named = Set.fromList (Foldable.toList cards)
      keep arrival = Arrival.end arrival /= ArrivalEnd.OntoGraveyard || not (Foldable.any (\x -> Set.member x named) (Arrival.cards arrival))
   in gs {GameState.scratch = (GameState.scratch gs) {Scratch.arrivals = fmap (Seq.filter keep) (Scratch.arrivals (GameState.scratch gs))}}

-- CR 613.7m over CR 608.2f's action: run `body` so that everything it puts onto
-- the battlefield is one batch, settled by Restamp.settle once it ends rather
-- than per instruction or per iteration, and only then are the entry events of
-- its tokens (CR 111.2) and conjured cards recorded, so they describe the order
-- chosen. A caller that is also one event opens this INSIDE its
-- `simultaneously`, which keeps those events in the group.
--
-- The OUTERMOST bracket wins, `simultaneously`'s posture: an inner one runs its
-- body and leaves the batch to the outer.
--
-- The start stamp is the board's before the body, which reassigns nothing
-- extra: an arrival is a new object (CR 400.7), so every stamp it carries was
-- minted as or after it entered.
--
-- Parun.RestampSpec's Mirror Match and Ornate Imitations boards prove the order.
-- Holding back the entry events is a regression fence: Restamp.settle re-takes
-- each entry's CR 603.10 sample under the chosen order, so recording them before
-- the order leaves the suite green.
-- CR 614.12b / 608.2f: run a one-member-at-a-time move of `members` onto the
-- battlefield with every member not yet moved visible to the entry choices of
-- the ones moved before it (Scratch.enteringPending). `under` is the player
-- each enters under, Nothing for its owner -- changeZoneEnteringIn's
-- reading of the same move. Saved and restored, so a move nested inside an
-- entry leaves the outer one's members pending. The outermost scope also
-- notes the first id it mints (Scratch.enteringSince, CR 614.13a).
amongPending :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> [ObjectId.ObjectId] -> Game.Type.Game a -> Game.Type.Game a
amongPending under members body = do
  gs <- State.get
  let saved = Scratch.enteringPending (GameState.scratch gs)
      savedSince = Scratch.enteringSince (GameState.scratch gs)
      since = Maybe.fromMaybe (Bookkeeping.nextObjectId (GameState.bookkeeping gs)) savedSince
      enteringUnder member = fmap (\obj -> (member, Maybe.fromMaybe (Object.owner obj) (under member))) (Game.lookupObject member gs)
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.enteringPending = saved <> Map.fromList (Maybe.mapMaybe enteringUnder members), Scratch.enteringSince = Just since}})
  result <- body
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.enteringPending = saved, Scratch.enteringSince = savedSince}})
  pure result

-- CR 616.1 / 101.4c: the order `members`, entering the battlefield in one
-- event, apply their as-enters replacements in. CR 616.1g's Voice of All
-- example applies two entering objects' effects "in either order", and an
-- as-enters action happens as its effect is applied (CR 614.1c), so the order
-- is observable. Each member's seat is the player it enters under, `under` or
-- else its owner; the members an entry replacement applies to take the slots
-- they hold in the gathered order, seat by seat in APNAP order, each seat
-- permuting its own by Prompt.OrderEntries:
-- docs/decisions/which-seats-simultaneous-as-enters-effects-apply-first.md.
-- Under the shared team turns option the active team names its seats' order (CR
-- 805.6, inActiveTeamOrder), asked where two of the team's members conflict.
-- Every other member keeps its slot.
--
-- Asked where an entry replacement applies to two or more of a seat's members
-- and the order is observable: one member's rows change a pool another's read, a
-- row's condition included, or what a permanent already there does to another
-- (Replacement.entryConflicts over Replacement.entryMembers). `arriving` is
-- everything entering in the event, whose own rows reach no member beside it.
-- data/scenarios/entry-replacement proves it: Thunder-Thrash Elder's devour
-- beside a Clone by the cr-616-1 Victimize pair; a copy entry taking on
-- Sigarda's Splendor's note beside Phyrexian Processor's payment by the
-- cr-616-1 Copy Enchantment scenario; Splendor's own note by the cr-616-1
-- Splendor scenarios, an Open the Vaults pair for Resolve's move and a
-- Banishing Light pair for changeZonesTogether; a devour changing Blackcleave
-- Cliffs' condition, and Sunpetal Grove's before its row is live, by the
-- cr-616-1 Elder pairs; and pairs that commute left unasked by the cr-616-1
-- Ixidron and Carrion Crow, Sunpetal Grove, Morphic Pool and Temple Garden,
-- and Eddymurk Crab, Murky Sewer, Effortless Master and Elder scenarios. The
-- seats' APNAP order is proved by the cr-616-1 Ixidron and Clone pair there,
-- on Resolve's move by its two Exhume scenarios, and the team's order by the
-- cr-805-6 Exhume pair in data/scenarios/team and, for a devoured Goblin King
-- beside a teammate's Frontier Mastodon, its Goblin King pair; a devour beside
-- a teammate's devour, Frontier Mastodon or Putrid Pals is left unasked by the
-- cr-805-6 Thunder-Thrash Elder scenarios there. A permanent already there is
-- what decides in the cr-616-1 pair of Grizzly Bears and a Master Biomancer
-- stripped by Sin; the two "bears-beside" scenarios leave it unasked. A life
-- payment beside a condition on life totals (cr-614-12-lakeside-shack-*), and a
-- devour of the permanent whose effect applies (the cr-614-4 scenarios), are
-- unasked too:
-- docs/decisions/whether-an-entry-s-effects-outlast-what-the-same-event-removes.md.
--
-- enterLots calls this over one event's lots, each lot through its first
-- token: a lot's members are copies of one shape, whose orders are
-- indistinguishable (CR 616.1g's Voice of All example), so the conjure road,
-- one card per batch, does not call it. The cr-616-1 Second Harvest pair in
-- data/scenarios/entry-replacement proves the token road, and its cr-616-1
-- Foggy Swamp Visions pair a ForEach's separate creations (enteringAtOnce).
orderEntries :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> Set.Set ObjectId.ObjectId -> [ObjectId.ObjectId] -> Game.Type.Game [ObjectId.ObjectId]
orderEntries under arriving members
  | _ : _ : _ <- members = orderSeveral under arriving members
  -- One member has no order, so its rows go uncollected; see #15416.
  | otherwise = pure members

-- `orderEntries` over two members or more.
orderSeveral :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> Set.Set ObjectId.ObjectId -> [ObjectId.ObjectId] -> Game.Type.Game [ObjectId.ObjectId]
orderSeveral under arriving members = do
  gs <- State.get
  let seatOf oid = fmap (\obj -> Maybe.fromMaybe (Object.owner obj) (under oid)) (Game.lookupObject oid gs)
      seated = do
        oid <- members
        Just seat <- [seatOf oid]
        pure (oid, seat)
      weighed = Replacement.entryMembers gs arriving seated
      carrying = filter (\(oid, _) -> maybe False Replacement.memberCarries (Map.lookup oid weighed)) seated
      apnap = Game.apnapOrder gs
      rank seat = Maybe.fromMaybe (Foldable.length apnap) (List.elemIndex seat apnap)
      seats = List.sortOn rank (ListUtils.nubOrd (fmap snd carrying))
      ask seat = do
        let own = fmap fst (filter (\(_, s) -> s == seat) carrying)
        if observable own
          then do
            now <- State.get
            answer <- Game.choose (Prompt.OrderEntries (Decide.deciderFor seat now) seat own)
            pure (Game.permute own answer)
          else pure own
      carried = Set.fromList (fmap fst carrying)
      place queue oid = case queue of
        next : later | Set.member oid carried -> (later, next)
        _ -> (queue, oid)
      observable entries =
        Foldable.or
          ( do
              first : rest <- List.tails (Maybe.mapMaybe (\oid -> Map.lookup oid weighed) entries)
              second <- rest
              pure (Replacement.entryConflicts first second || Replacement.entryConflicts second first)
          )
      runs team = observable (fmap fst (filter (\(_, s) -> Foldable.elem s team) carrying))
  queue <- inActiveTeamOrder (const runs) seats (\seat sofar -> (sofar <>) <$> ask seat) []
  pure (snd (Traversable.mapAccumL place queue members))

-- CR 101.4 / 616.1: a batch's moves in the APNAP order of the player each one's
-- questions are asked of, since a member is asked about as the fold reaches it:
-- the owner for CR 903.9b's offer, else the controller for a CR 616.1 choice.
-- A move onto the battlefield keeps its slot, its order being orderEntries'.
--
-- Every move to a library goes by owner, so the cards bound for one library
-- keep the order they were arranged in (CR 401.4): the cr-401-4 scenario
-- cards-two-players-control-reach-their-owner-s-library-in-the-order-arranged.
-- data/scenarios/commander's cr-101-4 scenarios prove the rest.
inAskingOrder :: GameState.GameState -> [(ObjectId.ObjectId, Zone.Zone)] -> [(ObjectId.ObjectId, Zone.Zone)]
inAskingOrder gs moves =
  let grants = Projection.controlGrants gs
      enters (_, dest) = dest == Zone.Battlefield
      seatOf (oid, dest)
        | dest == Zone.Library || (dest == Zone.Hand && Commander.isCommander oid gs) = fmap Object.owner (Game.lookupObject oid gs)
        | otherwise = Projection.controllerOfGiven grants oid gs
      place queue move = case queue of
        next : later | not (enters move) -> (later, next)
        _ -> (queue, move)
   in snd (Traversable.mapAccumL place (Replacement.bySeat gs seatOf (filter (not . enters) moves)) moves)

together :: Game.Type.Game a -> Game.Type.Game a
together body = do
  before <- State.get
  case Scratch.enteringTogether (GameState.scratch before) of
    Just _ -> body
    Nothing -> do
      State.put before {GameState.scratch = (GameState.scratch before) {Scratch.enteringTogether = Just EnteringTogether.empty}}
      result <- body
      batch <- State.gets (Maybe.fromMaybe EnteringTogether.empty . Scratch.enteringTogether . GameState.scratch)
      State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.enteringTogether = Nothing}})
      State.modify' Game.endEntryEvent
      Restamp.settle (Bookkeeping.nextTimestamp (GameState.bookkeeping before)) (Foldable.toList (EnteringTogether.arrivals batch))
      Foldable.traverse_ (recordMintedArrival False Zone.Battlefield) (EnteringTogether.minted batch)
      State.modify' (wouldHaveCreated (EnteringTogether.creators batch))
      pure result

-- `simultaneously` for a body that is a pure function of the board rather than a
-- Game action. CR 800.4a's FIRST clause is the caller: leaving the game is not a
-- zone change, so what Parun.Engine.Departure does there is delete objects and
-- record events, which needs no funnel -- and every object it takes leaves at the
-- same instant. That rule's fourth clause IS a zone change and takes the monadic
-- bracket above instead.
--
-- The two halves are shared with the bracket above rather than restated, so a
-- pure caller cannot come to disagree with a monadic one about what a group is.
simultaneouslyPure :: (GameState.GameState -> GameState.GameState) -> GameState.GameState -> GameState.GameState
simultaneouslyPure body = closeEventGroup . body . openEventGroup

-- Whether a `simultaneously` bracket is open: an event is still under way.
eventOpen :: GameState.GameState -> Bool
eventOpen = (> 0) . Bookkeeping.eventGroupDepth . GameState.bookkeeping

openEventGroup :: GameState.GameState -> GameState.GameState
openEventGroup gs = gs {GameState.bookkeeping = (GameState.bookkeeping gs) {Bookkeeping.eventGroupDepth = Bookkeeping.eventGroupDepth (GameState.bookkeeping gs) + 1}}

closeEventGroup :: GameState.GameState -> GameState.GameState
closeEventGroup gs =
  let depth = Bookkeeping.eventGroupDepth (GameState.bookkeeping gs)
      left = if depth == 0 then 0 else depth - 1
      closed = gs {GameState.bookkeeping = (GameState.bookkeeping gs) {Bookkeeping.eventGroupDepth = left}}
   in if left == 0 then endEventGroup closed else closed

-- The next event's group is over: what it exiled is noted, and the group spent.
endEventGroup :: GameState.GameState -> GameState.GameState
endEventGroup gs =
  let noted = noteExiled gs
   in noted {GameState.bookkeeping = (GameState.bookkeeping noted) {Bookkeeping.nextEventGroup = EventGroup.next (Bookkeeping.nextEventGroup (GameState.bookkeeping noted))}}

-- CR 117.5: the events the trigger scan has not yet consumed, WITH the
-- EventGroup each belongs to. Only eventTriggers wants the groups; every other
-- reader takes unscannedEvents below.
--
-- The drop counts ELEMENTS, not groups, and must keep doing so: the two
-- watermarks drain this log at different cadences, so a group can be half
-- consumed.
unscannedGrouped :: GameState.GameState -> [LoggedEvent.LoggedEvent]
unscannedGrouped gs =
  Foldable.toList (Seq.drop (Natural.toIntSaturating (TurnRegisters.scannedThrough (GameState.turn gs))) (TurnRegisters.events (GameState.turn gs)))

-- CR 117.5: the events the trigger scan has not yet consumed.
unscannedEvents :: GameState.GameState -> [GameEvent.GameEvent]
unscannedEvents = fmap LoggedEvent.event . unscannedGrouped

-- The events the STATE-BASED ACTION check has not yet consumed -- CR 704.5h's
-- "since the last time state-based actions were checked", and the same boundary
-- CR 903.9a names. Parun.Engine.Sba hands these to Parun.Engine.Commander.returnable, the
-- other reader.
unscannedSbaEvents :: GameState.GameState -> [GameEvent.GameEvent]
unscannedSbaEvents gs =
  fmap LoggedEvent.event (Foldable.toList (Seq.drop (Natural.toIntSaturating (TurnRegisters.damageScannedThrough (GameState.turn gs))) (TurnRegisters.events (GameState.turn gs))))

-- | CR 701.24a: mark that an object's id has reached a seat (Object.exposed).
expose :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
expose oid gs = gs {GameState.objects = Map.adjust (\obj -> obj {Object.exposed = True}) oid (GameState.objects gs)}

-- | `expose` for each card a logged event names to a seat: the one a reveal or a
-- look shows (shownCard), each arrival of a move every player saw
-- (Visibility.witnessed), and a card discarded or milled, which every player is
-- told of wherever a replacement sent it.
exposeShown :: GameEvent.GameEvent -> GameState.GameState -> GameState.GameState
exposeShown event gs =
  let named = case event of
        GameEvent.Moved moved | Moved.seenLeaving moved || Moved.seenArriving moved -> Foldable.toList (Moved.arrivals moved)
        GameEvent.Discarded discarded -> [Discarded.card discarded]
        GameEvent.Milled milled -> Foldable.toList (Milled.cards milled)
        _ -> []
      -- Only a library card's exposure is ever read (Reveal.forgetShown).
      inLibrary = filter (\oid -> Game.zoneOf oid gs == Just Zone.Library) named
   in Foldable.foldl' (flip expose) gs (Foldable.toList (shownCard event) <> inLibrary)

-- | The card a reveal (CR 701.20a) or a look showed, CR 701.20e having a look
-- follow a reveal's rules.
shownCard :: GameEvent.GameEvent -> Maybe ObjectId.ObjectId
shownCard event = case event of
  GameEvent.Revealed revealed -> Just (Revealed.card revealed)
  GameEvent.Looked looked -> Just (Looked.card looked)
  _ -> Nothing

-- CR 614.1a: this player would have created one or more tokens, whatever came
-- of it: CR 111.5, 303.4g and 303.4i each leave uncreated a token an effect
-- would still have created, the one a replacement substituted included.
-- docs/decisions/whether-a-token-creation-that-creates-nothing-spends-mirrormind-crowns-first-time.md.
-- Inside a CR 608.2f action (`together`) the fact is held until the action
-- ends, as its entries are: the action's later calls are the same creation.
-- Proved by the scenarios
-- mirrormind-crown-stays-spent-once-its-land-copies-cannot-be-created and
-- mirrormind-crown-is-spent-by-a-land-token-that-cannot-be-created.
noteWouldCreate :: PlayerId.PlayerId -> Game.Type.Game ()
noteWouldCreate pid = State.modify' $ \g -> case Scratch.enteringTogether (GameState.scratch g) of
  Just open -> g {GameState.scratch = (GameState.scratch g) {Scratch.enteringTogether = Just open {EnteringTogether.creators = Set.insert pid (EnteringTogether.creators open)}}}
  Nothing -> wouldHaveCreated (Set.singleton pid) g

-- TurnRegisters.wouldCreateTokens' one writer.
wouldHaveCreated :: Set.Set PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
wouldHaveCreated pids g = g {GameState.turn = (GameState.turn g) {TurnRegisters.wouldCreateTokens = Set.union pids (TurnRegisters.wouldCreateTokens (GameState.turn g))}}

-- CR 121.2 / 614.1a: this player would have drawn a card, whatever came of it.
-- docs/decisions/whether-a-draw-that-is-not-made-spends-reed-richards-first-time.md.
noteWouldDraw :: PlayerId.PlayerId -> DrawKind.DrawKind -> GameState.GameState -> GameState.GameState
noteWouldDraw pid kind g = g {GameState.turn = (GameState.turn g) {TurnRegisters.wouldDraw = Set.insert (pid, kind) (TurnRegisters.wouldDraw (GameState.turn g))}}

-- Nothing departed, so `departed` is the arrival's own id and `from` is `zone`
-- itself. Harmless rather than a fiction readers must know about: from == to
-- in a shared zone fails every departure test (CR 603.6c, Game.leftOrigin) and
-- every trigger naming an origin, and neither road that reaches this has a
-- `lastKnown` entry to find -- a token has no prior incarnation (CR 111.2), and a
-- card conjured or brought in from outside the game (CR 400.11b) was in no zone.
-- `zone` is the battlefield but for recordExiled's exile and placeDiverted's
-- redirect. `fromNothing` is Moved.fromNothing.
recordMintedArrival :: Bool -> Zone.Zone -> ObjectId.ObjectId -> Game.Type.Game ()
recordMintedArrival fromNothing zone newId = do
  placed <- State.get
  let -- One gather for both projections of the same board; see #11568.
      cands = Projection.gather placed
      snapshot = Projection.projectFrom cands newId placed
      -- CR 110.2a / 111.2: its owner, the player who created or conjured it or
      -- brought it in to play, puts it there, whoever's effect told them to. The
      -- scenario natures-wrath-makes-the-player-who-creates-a-blue-token-sacrifice
      -- proves the creator.
      putter = fmap Object.owner (Game.lookupObject newId placed)
  -- Moved.sightLeaving is read by no look-back here: none reaches a battlefield
  -- destination (Event.Trigger.looksBack), and every battlefield-bound redirect
  -- in data/cards/ exiles, a public zone, so the public origin answers.
  State.modify' (recordEvent (GameEvent.Moved ((Moved.moved (ZoneChange.MkZoneChange newId newId zone zone) snapshot) {Moved.sightLeaving = Sight.Seen, Moved.seenArriving = Visibility.seenByEveryone newId placed, Moved.causedBy = Scratch.causing (GameState.scratch placed), Moved.arrived = Projection.objectSnapshotFrom cands newId placed, Moved.whileActivating = Scratch.activating (GameState.scratch placed), Moved.putBy = if zone == Zone.Battlefield then putter else Nothing, Moved.enteredTransformed = Game.entersTransformed (Object.face =<< Game.lookupObject newId placed) newId placed, Moved.fromNothing = fromNothing})))

-- CR 406.2: cards minted straight into `zone`, put there as one event where it
-- is exile -- "an exiled card is a card that's been put into the exile zone".
-- No other zone's arrival is logged:
-- docs/decisions/whether-conjuring-a-card-is-a-zone-change.md. The scenarios
-- cr-406-2-a-card-conjured-into-exile-was-put-into-exile-but-not-from-anywhere
-- and cr-406-2-ennis-grows-for-a-card-exiled-from-outside-the-game prove it.
recordExiled :: Bool -> Zone.Zone -> [ObjectId.ObjectId] -> Game.Type.Game ()
recordExiled fromNothing zone minted = Monad.when (zone == Zone.Exile) (simultaneously (Foldable.traverse_ (recordMintedArrival fromNothing zone) minted))

-- CR 121.2d / 805.6a: run `act` for each of these players, each about to
-- perform their draws -- the active team's in whatever order that team likes,
-- then the rest in the order given, which the caller makes turn order. Without
-- the shared team turns option the active team is one seat and nothing is
-- asked.
--
-- The team's choice is its primary player's (CR 805.2), asked one drawer at a
-- time through Prompt.ChooseActivePlayer, so the team sees each teammate's
-- draws before naming the next:
-- docs/decisions/when-a-team-sharing-a-turn-settles-the-order-its-players-draw-in.md.
-- The scenarios "CR 805.6a the active team names which teammate draws first"
-- and "CR 121.2d the active team names which teammate draws first for Temple
-- Bell" prove the choice, and "CR 805.6a the active team names which teammate
-- draws first with no replacement" proves it is asked where no replacement
-- effect applies, and "CR 805.6a a team of three names its next drawer after
-- each teammate's draw" that it is asked after each drawer's draws.
inDrawOrder :: [PlayerId.PlayerId] -> (PlayerId.PlayerId -> Game.Type.Game a) -> Game.Type.Game [a]
inDrawOrder drawers act =
  reverse <$> inActiveTeamOrder (\_ _ -> True) drawers (\pid results -> (: results) <$> act pid) []

-- CR 805.6 / 805.2: fold `act` over these players, the active team's first in
-- the order that team likes, the rest in the order given, which the caller
-- makes turn order. The team's primary player names the next teammate after
-- each one acts, while `asked` holds of the teammates left:
-- docs/decisions/when-a-team-sharing-a-turn-settles-the-order-its-players-draw-in.md.
-- Seat order otherwise, and without the shared team turns option, where the
-- active team is one seat. A nonactive team is not asked:
-- docs/decisions/whether-a-nonactive-team-names-its-players-order.md.
inActiveTeamOrder :: (GameState.GameState -> [PlayerId.PlayerId] -> Bool) -> [PlayerId.PlayerId] -> (PlayerId.PlayerId -> b -> Game.Type.Game b) -> b -> Game.Type.Game b
inActiveTeamOrder asked players act acc = do
  gs <- State.get
  let (team, rest) = List.partition (Turn.isActive gs) players
  next <- case team of
    _ : _ : _ | asked gs team -> Game.chooseAmong Prompt.ChooseActivePlayer (Game.primaryOf gs (TurnRegisters.activePlayer (GameState.turn gs))) team
    _ -> pure (Maybe.listToMaybe team)
  case next of
    Nothing -> Foldable.foldlM (flip act) acc rest
    Just pid -> act pid acc >>= inActiveTeamOrder asked (filter (/= pid) players) act
