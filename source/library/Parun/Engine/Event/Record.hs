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
import qualified Numeric.Natural as Natural.Type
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
import qualified Parun.Types.CostAnswer as CostAnswer
import qualified Parun.Types.CostAnswered as CostAnswered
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
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.ManaFrame as ManaFrame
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
-- and so where CR 603.10's "immediately after an event" is sampled: the caller
-- must have already applied the event to the board.
--
-- Sampled at EVERY record, and the overwrite within a group is deliberate: a
-- group is CR 608.2f's single event, recorded a member at a time, and the rule
-- asks about the board after the whole thing, so the last sample is the right
-- one.
--
-- The insert in recordEventOver must stay lazy: a strict one would project the
-- board at every record, discarded samples included.
--
-- The group is CR 704.3 / CR 608.2f's "single event": a fresh one per record,
-- unless an open `simultaneously` bracket shares its own.
recordEvent :: GameEvent.GameEvent -> GameState.GameState -> GameState.GameState
recordEvent event gs = recordEventOver (Trigger.battlefieldCandidates gs) event gs

-- CR 608.2i: record that this spell or ability had this player do this, once
-- however many times it does.
recordInstructed :: InstructedAct.InstructedAct -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
recordInstructed act who object gs =
  let event = GameEvent.Instructed (Instructed.MkInstructed act who object)
   in if Foldable.any ((== event) . LoggedEvent.event) (TurnRegisters.events (GameState.turn gs)) then gs else recordEvent event gs

-- CR 603.10a / 603.10b / 603.10d: file `before` as the board the next event's
-- group looks back to. The first filing stands: in a CR 608.2f group it is the
-- board before any of the group's permanents left. No test tells a later filing
-- apart.
fileBoardBefore :: GameState.GameState -> GameState.GameState -> GameState.GameState
fileBoardBefore = fileBoardOn (\over snaps -> snaps {Snapshots.boardBeforeEvent = over (Snapshots.boardBeforeEvent snaps)})

-- CR 603.4: file `after` as the game the next event's group happened on, for an
-- event recorded after that moment. The first filing stands.
fileBoardAfter :: GameState.GameState -> GameState.GameState -> GameState.GameState
fileBoardAfter = fileBoardOn (\over snaps -> snaps {Snapshots.boardAfterEvent = over (Snapshots.boardAfterEvent snaps)})

-- File `board`, its own filed boards emptied, under the next event's group in
-- the map `field` updates, unless one is filed there already.
fileBoardOn :: ((Map.Map EventGroup.EventGroup GameState.GameState -> Map.Map EventGroup.EventGroup GameState.GameState) -> Snapshots.Snapshots GameState.GameState -> Snapshots.Snapshots GameState.GameState) -> GameState.GameState -> GameState.GameState -> GameState.GameState
fileBoardOn field board gs =
  gs {GameState.snapshots = field (Map.insertWith (\_ kept -> kept) (Bookkeeping.nextEventGroup (GameState.bookkeeping gs)) (Trigger.withoutFiledBoards board)) (GameState.snapshots gs)}

-- The OBSERVATION POINT for a control change, which nothing announces: the
-- projection re-reads layer 2 live (CR 613.1b). Diffs the live controller of
-- every battlefield permanent against Snapshots.controlSample, records a
-- GameEvent.ControlChanged for each difference (CR 603.2), stores the new
-- snapshot, and reports whether it recorded anything.
--
-- FIRST SIGHTING IS NOT A CHANGE, so a permanent entering mints no event, and
-- the snapshot is REBUILT from the battlefield, so a creature borrowed, killed
-- and reanimated (a new id, CR 400.7) does not come home. Terminates: it only
-- mints on a difference.
--
-- CR 702.30a's clock rides the same pass, because Projection.controlGrants is
-- the expensive part. A window opens on every ARRIVAL: each difference above,
-- plus each first sighting (CR 110.2). OVERWRITING, on a RETURN as on a first
-- arrival, since the rule asks about your last upkeep
-- (data/scenarios/keyword-trigger's "CR 702.30a control coming back re-opens the
-- window it closed"). Two samples straddling a change and a change back see no
-- difference and open nothing, the gap Summoning.checkControlContinuity
-- documents.
--
-- A permanent phased out at the last sample is no arrival when it is back under
-- the player it phased out under (CR 702.26d). Back under another, it is one,
-- though no event is minted
-- (docs/decisions/when-a-permanent-phasing-in-under-another-player-came-under-their-control.md).
--
-- Taken at every priority settle (CR 704.3) and after every action a resolution
-- performs, so a permanent that changes hands twice in one resolution mints two
-- events. (data/scenarios's Fiery Confluence and Khârn the Betrayer scenario)
sampleControl :: Game.Type.Game Bool
sampleControl = do
  current <- State.get
  let -- CR 101.2: who this board bars from gaining control of each permanent,
      -- which this sample and the next projection's layer 2 are held to.
      -- Stored before sampling, so a hold that lapsed on this board changes
      -- control on this sample and not the next (CR 603.2). No path observes
      -- the later sample, since another precedes every priority
      -- (data/scenarios's Guardian Beast and Zidane scenario).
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
  -- CR 603.2: control that reverted in one CR 514.2 sweep changed hands at one
  -- moment, so the batch is one event group. CR 603.10d: it looks back to the
  -- board the previous sample read.
  Monad.unless (Foldable.null changes) . simultaneously $
    State.modify' (\g -> Foldable.foldl' (flip recordEvent) (maybe g (\x -> fileBoardBefore x g) (Snapshots.boardAtControlSample (GameState.snapshots gs))) changes)
  pure (not (Foldable.null changes))

-- CR 603.2 / 609.1: that `pid` performed `action`, caused by the spell or ability
-- whose effect `gs` is performing, if any. The one maker of a
-- GameEvent.PlayerActed.
actEvent :: GameState.GameState -> PlayerAction.PlayerAction -> PlayerId.PlayerId -> GameEvent.GameEvent
actEvent gs action pid = GameEvent.PlayerActed PlayerActed.MkPlayerActed {PlayerActed.action = action, PlayerActed.player = pid, PlayerActed.causedBy = Scratch.causing (GameState.scratch gs)}

recordAct :: PlayerAction.PlayerAction -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
recordAct action pid gs = recordEvent (actEvent gs action pid) gs

-- | That `pid` paid `spent` mana toward a cost others' effects added to, one
-- event per player controlling such effects, with the mana theirs added and
-- never more than was spent. An addition paid with no mana records nothing:
-- docs/decisions/what-a-tax-is-and-who-did-not-pay-the-1.md.
recordTaxes :: PlayerId.PlayerId -> Natural.Type.Natural -> Map.Map PlayerId.PlayerId Natural.Type.Natural -> GameState.GameState -> GameState.GameState
recordTaxes pid spent added gs =
  let record g (who, n) = recordEvent (GameEvent.CostAnswered (CostAnswered.MkCostAnswered pid who (CostAnswer.Paid n))) g
   in if spent == 0 then gs else Foldable.foldl' record gs (Map.toAscList (Map.filter (> 0) (fmap (min spent) added)))

-- `recordEvent`, filing `sample` as CR 603.10's board: for an event recorded
-- after the moment it happened, or for a caller recording many on one unchanged
-- board.
recordEventOver :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameEvent.GameEvent -> GameState.GameState -> GameState.GameState
recordEventOver sample event gs =
  let group = Bookkeeping.nextEventGroup (GameState.bookkeeping gs)
      logged = LoggedEvent.MkLoggedEvent {LoggedEvent.group = group, LoggedEvent.event = event, LoggedEvent.audience = Visibility.eventAudience event gs}
      recorded =
        ( Game.overTurn
            (\registers -> registers {TurnRegisters.events = TurnRegisters.events (GameState.turn gs) |> logged})
            (involveActedOn event (exposeShown event (noteLifeLost event gs)))
        )
          { GameState.snapshots =
              (GameState.snapshots gs)
                { Snapshots.battlefieldWhenTriggered =
                    Map.Lazy.insert group sample (Snapshots.battlefieldWhenTriggered (GameState.snapshots gs))
                }
          }
   in -- Forced, as the log lasts the turn and a thunk in it would hold the state.
      seq logged (if eventOpen gs then recorded else endEventGroup recorded)

-- CR 119.3: a loss of life noted for the spell or ability under way
-- (Parun.Engine.Mana.producing).
noteLifeLost :: GameEvent.GameEvent -> GameState.GameState -> GameState.GameState
noteLifeLost event gs = case (event, Scratch.manaFrame (GameState.scratch gs)) of
  (GameEvent.LifeLost change, Just frame) ->
    gs {GameState.scratch = (GameState.scratch gs) {Scratch.manaFrame = Just frame {ManaFrame.lostLife = Set.insert (LifeChange.player change) (ManaFrame.lostLife frame)}}}
  _ -> gs

-- CR 607.2e: note the cards the next event's group put into exile, judged once
-- for the whole group as it ends (CR 608.2f), on the board its triggers are read
-- off:
-- docs/decisions/whether-bell-borca-notes-as-a-mass-exile-restores-her-abilities.md.
-- A permanent the group itself put onto the battlefield was not there as the
-- cards were put into exile (Bell Borca's ruling, 2020-11-10).
-- (cr-607-2e-a-card-exiled-as-it-enters-beside-another-is-not-noted)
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

-- CR 607.2e: each permanent of `sample` with Modification.NotesExiled notes the
-- mana value of each of `arrived` that is a card (CR 108.2b). Read off the card
-- in exile and not where it came from (Bell Borca's ruling, 2020-11-10), so 0
-- face down (CR 406.3a), or by CR 608.2h. CR 400.8's re-exiled card counts.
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

-- CR 801.16: every object an event acts on (CR 801.7) is involved in whatever
-- the game is doing, so its controller is stamped, by last known information for
-- an id that left. Only a game using limited range reads the stamp, so only one
-- looks the controllers up. (Parun.RangeOfInfluenceSpec's Synthetic Spore Tithe
-- loop, the battlefield read alone)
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
-- Every caller must be able to cite the rule that makes its body a single event:
-- a wider bracket silently fuses two real events.
--
-- The OUTERMOST bracket wins: an inner one neither mints a group nor ends the
-- outer one's. The group is spent on exit whether or not the body recorded
-- anything, so a bracket leaves a gap rather than leaking its group to the next
-- event.
--
-- Not bracketed: CR 508.1's attacker declaration (CR 508.1f's taps aside).
-- Token creation is bracketed by the instruction that creates, not by
-- Event.createTokens, so a token minted partway through a batch by any other
-- road has a group of its own, which Parun.Engine.Event.Trigger's
-- `arrivedOnBattlefieldLater` reads to keep it from witnessing the batch's
-- earlier events. Lifelink's gains are recorded after applyDamage's bracket
-- closes, since CR 702.15e makes each source's gain an event of its own.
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
-- and the cards put into a graveyard, while `body` runs arrive at the same time,
-- and their owners arrange them as it ends. The OUTERMOST scope wins. The
-- one-use rows held in it are spent as it ends (Replacement.spendHeld).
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

-- CR 401.4 for a library and CR 404.3 for a graveyard: the arrivals the scope
-- recorded, grouped by owner and end. A group of two or more MOVES is asked of
-- its owner, and the cards are rewritten into the slots they already hold. A
-- lone move is one order: a melded permanent's two cards were arranged by CR
-- 713.8a as they moved. Only CARDS are arranged (CR 108.2).
--
-- A graveyard batch is asked only of an owner whose Player.graveyardOrder is
-- Matters. Otherwise it keeps the order it moved in, which is the owner's own
-- standing answer, not the engine's choice.
--
-- After the fact rather than before each move, which no reader can tell apart:
-- nothing inside the scope reads a library's or a graveyard's order.
--
-- (Parun.ZoneChangeSpec's Library of Leng, Wheel of Sun and Moon and Volrath's
-- Shapeshifter CR 401.4 / 404.3 cases)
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
                -- From the arrival end inward: a library's top is first.
                slots = case position of
                  LibraryPosition.Top -> held
                  LibraryPosition.Bottom -> reverse held
                batch = fmap (Seq.index pile) slots
                rewrite arranged zone = Foldable.foldl' (\acc (slot, oid) -> Seq.update slot oid acc) zone (zip slots arranged)
            Monad.when (Foldable.length batch >= 2) $ do
              answer <- Game.choose (Prompt.ArrangeLibraryArrivals (Decide.deciderFor owner gs) owner position batch)
              State.modify' (\g -> g {GameState.library = Map.adjust (rewrite (Game.permute batch answer)) owner (GameState.library g)})

-- CR 404.2 / 404.3: `decider` puts the cards among `members` back into
-- `owner`'s graveyard at the slots they hold, from the top down; Nothing for a
-- random order. No zone change, so CR 400.7 mints no new incarnation. The
-- owner's GraveyardOrder gates only arrangeArrivals' CR 404.3 batches, not an
-- instruction to reorder (Fossil Find's scenarios).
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
-- alone.
noteArrival :: PlayerId.PlayerId -> ArrivalEnd.ArrivalEnd -> Seq.Seq ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
noteArrival owner end cards gs =
  gs {GameState.scratch = (GameState.scratch gs) {Scratch.arrivals = fmap (|> Arrival.MkArrival owner end cards) (Scratch.arrivals (GameState.scratch gs))}}

-- noteArrival for a move's every card, each under its own owner (a card combined
-- with another player's host).
noteArrivals :: ArrivalEnd.ArrivalEnd -> Seq.Seq ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
noteArrivals end cards gs =
  let owned = Map.fromListWith (flip (<>)) (Maybe.mapMaybe (\oid -> fmap (\obj -> (Object.owner obj, Seq.singleton oid)) (Game.lookupObject oid gs)) (Foldable.toList cards))
   in Map.foldlWithKey' (\acc owner group -> noteArrival owner end group acc) gs owned

-- CR 404.3: drop the graveyard arrivals of `cards` from the open scope, for a
-- move whose instruction already had the owner order them.
arrangedAlready :: Seq.Seq ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
arrangedAlready cards gs =
  let named = Set.fromList (Foldable.toList cards)
      keep arrival = Arrival.end arrival /= ArrivalEnd.OntoGraveyard || not (Foldable.any (\x -> Set.member x named) (Arrival.cards arrival))
   in gs {GameState.scratch = (GameState.scratch gs) {Scratch.arrivals = fmap (Seq.filter keep) (Scratch.arrivals (GameState.scratch gs))}}

-- CR 614.12b / 608.2f: run a one-member-at-a-time move of `members` onto the
-- battlefield with every member not yet moved visible to the entry choices of
-- the ones moved before it. `under` is the player each enters under, Nothing for
-- its owner. Saved and restored, so a move nested inside an entry leaves the
-- outer one's members pending. The outermost scope also notes the first id it
-- mints (CR 614.13a).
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
-- event, apply their as-enters replacements in. An as-enters action happens as
-- its effect is applied (CR 614.1c), so the order is observable (CR 616.1g).
-- Each member's seat is the player it enters under, `under` or else its owner;
-- the members an entry replacement applies to take the slots they hold in the
-- gathered order, seat by seat in APNAP order, each seat permuting its own:
-- docs/decisions/which-seats-simultaneous-as-enters-effects-apply-first.md.
-- Under the shared team turns option the active team names its seats' order (CR
-- 805.6), asked where two of the team's members conflict. Every other member
-- keeps its slot.
--
-- Asked where an entry replacement applies to two or more of a seat's members
-- and the order is observable: one member's rows change a pool another's read,
-- a row's condition included, or what a permanent already there does to another
-- (Replacement.entryConflicts over Replacement.entryMembers). `arriving` is
-- everything entering in the event, whose own rows reach no member beside it.
-- (the cr-616-1 scenarios in data/scenarios/entry-replacement, the cr-805-6 ones
-- in data/scenarios/team)
--
-- A life payment beside a condition on life totals
-- (cr-614-12-lakeside-shack-*), and a devour of the permanent whose effect
-- applies (the cr-614-4 scenarios), are unasked:
-- docs/decisions/whether-an-entry-s-effects-outlast-what-the-same-event-removes.md.
--
-- enterLots passes one event's lots, each through its first token: a lot's
-- members are copies of one shape, whose orders are indistinguishable.
orderEntries :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> Set.Set ObjectId.ObjectId -> [ObjectId.ObjectId] -> Game.Type.Game [ObjectId.ObjectId]
orderEntries under arriving members
  | _ : _ : _ <- members = orderSeveral under arriving members
  -- One member has no order, so its rows go uncollected.
  | otherwise = pure members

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
-- the owner for CR 903.9b's offer, else the controller for a CR 616.1 choice. A
-- move onto the battlefield keeps its slot, its order being orderEntries'.
--
-- Every move to a library goes by owner, so the cards bound for one library
-- keep the order they were arranged in (CR 401.4; the cr-401-4
-- scenario
-- cards-two-players-control-reach-their-owner-s-library-in-the-order-arranged,
-- and data/scenarios/commander's cr-101-4 scenarios).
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

-- CR 613.7m over CR 608.2f's action: run `body` so that everything it puts onto
-- the battlefield is one batch, settled by Restamp.settle once it ends, and only
-- then are the entry events of its tokens (CR 111.2) and conjured cards
-- recorded, so they describe the order chosen; no test sees them recorded
-- earlier. A caller that is also one event opens this INSIDE its
-- `simultaneously`, which keeps those events in the group. The OUTERMOST bracket
-- wins. (data/scenarios/restamp's cr-613-7m-608-2f-* files)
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

-- `simultaneously` for a body that is a pure function of the board: CR 800.4a's
-- FIRST clause, where every object leaves at one instant with no zone change.
-- That rule's fourth clause IS a zone change and takes `simultaneously`.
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

endEventGroup :: GameState.GameState -> GameState.GameState
endEventGroup gs =
  let noted = noteExiled gs
   in noted {GameState.bookkeeping = (GameState.bookkeeping noted) {Bookkeeping.nextEventGroup = EventGroup.next (Bookkeeping.nextEventGroup (GameState.bookkeeping noted))}}

-- CR 117.5: the events the trigger scan has not yet consumed, WITH the
-- EventGroup each belongs to.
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

-- The events the STATE-BASED ACTION check has not yet consumed: CR 704.5h's
-- "since the last time state-based actions were checked", and CR 903.9a's.
unscannedSbaEvents :: GameState.GameState -> [GameEvent.GameEvent]
unscannedSbaEvents gs =
  fmap LoggedEvent.event (Foldable.toList (Seq.drop (Natural.toIntSaturating (TurnRegisters.damageScannedThrough (GameState.turn gs))) (TurnRegisters.events (GameState.turn gs))))

-- | CR 701.24a: mark that an object's id has reached a seat (Object.exposed).
expose :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
expose oid gs = gs {GameState.objects = Map.adjust (\obj -> obj {Object.exposed = True}) oid (GameState.objects gs)}

-- | `expose` for each card a logged event names to a seat: the one a reveal or a
-- look shows, each arrival of a move every player saw, and a card discarded or
-- milled, which every player is told of wherever a replacement sent it.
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

-- | The card a reveal (CR 701.20a) or a look (CR 701.20e) showed.
shownCard :: GameEvent.GameEvent -> Maybe ObjectId.ObjectId
shownCard event = case event of
  GameEvent.Revealed revealed -> Just (Revealed.card revealed)
  GameEvent.Looked looked -> Just (Looked.card looked)
  _ -> Nothing

-- CR 614.1a: this player would have created one or more tokens, whatever came
-- of it (CR 111.5, 303.4g, 303.4i):
-- docs/decisions/whether-a-token-creation-that-creates-nothing-spends-mirrormind-crowns-first-time.md.
-- Inside a CR 608.2f action (`together`) the fact is held until the action
-- ends: the action's later calls are the same creation.
-- (mirrormind-crown-stays-spent-once-its-land-copies-cannot-be-created)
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
-- itself. Harmless: that fails every departure test (CR 603.6c,
-- Game.leftOrigin) and every trigger naming an origin, and neither a token (CR
-- 111.2) nor a card conjured or brought in from outside the game (CR 400.11b) has a
-- `lastKnown` entry to find.
recordMintedArrival :: Bool -> Zone.Zone -> ObjectId.ObjectId -> Game.Type.Game ()
recordMintedArrival fromNothing zone newId = do
  placed <- State.get
  let -- One gather for both projections of the same board.
      cands = Projection.gather placed
      snapshot = Projection.projectFrom cands newId placed
      -- CR 110.2a / 111.2: its owner puts it there, whoever's effect told them
      -- to.
      -- (natures-wrath-makes-the-player-who-creates-a-blue-token-sacrifice)
      putter = fmap Object.owner (Game.lookupObject newId placed)
  -- Moved.sightLeaving is read by no look-back here: none reaches a battlefield
  -- destination, and every battlefield-bound redirect in data/cards/ exiles, a
  -- public zone, so the public origin answers.
  State.modify' (recordEvent (GameEvent.Moved ((Moved.moved (ZoneChange.MkZoneChange newId newId zone zone) snapshot) {Moved.sightLeaving = if Game.isHiddenZone zone then Sight.Unseen else Sight.Seen, Moved.seenArriving = Visibility.seenByEveryone newId placed, Moved.causedBy = Scratch.causing (GameState.scratch placed), Moved.arrived = Projection.objectSnapshotFrom cands newId placed, Moved.whileActivating = Scratch.activating (GameState.scratch placed), Moved.putBy = if zone == Zone.Battlefield then putter else Nothing, Moved.enteredTransformed = Game.entersTransformed (Object.face =<< Game.lookupObject newId placed) newId placed, Moved.fromNothing = fromNothing})))

-- CR 406.2: cards minted straight into `zone`, put there as one event where it
-- is exile or a hand. No other zone's arrival is logged:
-- docs/decisions/whether-conjuring-a-card-is-a-zone-change.md.
-- (cr-406-2-a-card-conjured-into-exile-was-put-into-exile-but-not-from-anywhere,
-- cr-406-2-ennis-grows-for-a-card-exiled-from-outside-the-game)
recordPlaced :: Bool -> Zone.Zone -> [ObjectId.ObjectId] -> Game.Type.Game ()
recordPlaced fromNothing zone minted = Monad.when (zone == Zone.Exile || zone == Zone.Hand) (simultaneously (Foldable.traverse_ (recordMintedArrival fromNothing zone) minted))

-- CR 121.2d / 805.6a: run `act` for each of these players, each about to
-- perform their draws, in inActiveTeamOrder's order:
-- docs/decisions/when-a-team-sharing-a-turn-settles-the-order-its-players-draw-in.md.
-- (the cr-805-6a and cr-121-2d scenarios named for the active team)
inDrawOrder :: [PlayerId.PlayerId] -> (PlayerId.PlayerId -> Game.Type.Game a) -> Game.Type.Game [a]
inDrawOrder drawers act =
  reverse <$> inActiveTeamOrder (\_ _ -> True) drawers (\pid results -> (: results) <$> act pid) []

-- CR 805.6 / 805.2: fold `act` over these players, the active team's first in
-- the order its primary player likes, named one at a time while `asked` holds of
-- the teammates left:
-- docs/decisions/when-a-team-sharing-a-turn-settles-the-order-its-players-draw-in.md.
-- The rest keep the order given, which the caller must make turn order, a
-- nonactive team not being asked:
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
