{-# LANGUAGE Safe #-}

-- | CR 901, the Planechase variant.
--
-- No GameSettings field for the variant itself: having a planar deck is the
-- whole of being in it (isPlanechase). CR 901.15's single planar deck option is
-- the one field (GameSettings.singlePlanarDeck).
module Parun.Engine.Planechase where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Counters as Counters
import qualified Parun.Engine.Event.Leave as Event
import qualified Parun.Engine.Event.Propose as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.GrandMelee as GrandMelee
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.MoveDuration as MoveDuration
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Throwing as Throwing
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card
import qualified Parun.Types.ChaosCause as ChaosCause
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.InherentTriggerSource as InherentTriggerSource
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LandedThrow as LandedThrow
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.PlanarDieFace as PlanarDieFace
import qualified Parun.Types.PlanarDieRolled as PlanarDieRolled
import qualified Parun.Types.PlanarDieTrigger as PlanarDieTrigger
import qualified Parun.Types.PlanarRollCause as PlanarRollCause
import qualified Parun.Types.Planeswalk as Planeswalk
import qualified Parun.Types.PlaneswalkAway as PlaneswalkAway
import qualified Parun.Types.PlaneswalkCause as PlaneswalkCause
import qualified Parun.Types.PlaneswalkedFrom as PlaneswalkedFrom
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Throw as Throw
import qualified Parun.Types.ThrowKind as ThrowKind
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnMarker as TurnMarker
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnedUpOffDeck as TurnedUpOffDeck
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 901.3, 901.15c.
deckOf :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
deckOf pid gs = Game.sideDeckOf SideDeck.Planar (Plane.planarDeckHolder pid gs) gs

-- | CR 901.15c: under the single planar deck option, every planar card any
-- seat holds, gathered into one deck under the lowest seat keyed, in seat order.
-- For a game rebuilt from its cards, which regroups them by owner.
gather :: GameState.GameState -> GameState.GameState
gather gs
  | GameSettings.singlePlanarDeck (MatchScope.settings (GameState.match gs)) =
      Game.overSideDecks SideDeck.Planar (\decks -> maybe decks (\(holder, _) -> Map.singleton holder (Foldable.fold decks)) (Map.lookupMin decks)) gs
  | otherwise = gs

-- | CR 901.15b: the cards of the communal planar deck. CR 800.4p hands the
-- designation on before a planar controller leaves, so no departing player owns
-- one (Parun.PlanechaseSpec's "CR 901.15b the communal planar deck stays when
-- the player who brought it leaves").
communalDeck :: GameState.GameState -> Set.Set ObjectId.ObjectId
communalDeck gs
  | GameSettings.singlePlanarDeck (MatchScope.settings (GameState.match gs)) = foldMap (Set.fromList . Foldable.toList) (Game.sideDecksOf SideDeck.Planar gs)
  | otherwise = Set.empty

-- | CR 901.1.
isPlanechase :: GameState.GameState -> Bool
isPlanechase gs = not (Map.null (Game.sideDecksOf SideDeck.Planar gs))

-- | CR 901.4.
faceUp :: GameState.GameState -> [ObjectId.ObjectId]
faceUp gs = filter (\x -> Plane.isPlanarCard x gs) (Set.toAscList (GameState.command gs))

-- | Whether the planar die may be rolled and a player may planeswalk: in a
-- Planechase game (CR 701.31a), or while a plane an effect brought in is face up
-- outside one (the rulings of 2019-11-12 on Seek Bolas's Counsel). CR 901.9's
-- special action is a Planechase game's alone.
hasPlane :: GameState.GameState -> Bool
hasPlane gs = isPlanechase gs || not (Foldable.null (faceUp gs))

-- | CR 701.31a. A Two-Headed Giant teammate who is not the primary player may not
-- (CR 901.8, 901.12b;
-- data/scenarios/planechase/cr-901-12b-the-active-team-s-primary-player-controls-the-plane.json).
canPlaneswalk :: PlayerId.PlayerId -> GameState.GameState -> Bool
canPlaneswalk pid gs = hasPlane gs && Foldable.elem pid (Plane.planarControllers gs)

-- | CR 901.14a: the Grand Melee turn marker a plane this player turns face up
-- comes under: the marker of the turn being worked if its planar control is
-- theirs, and otherwise the lowest-numbered one whose is.
--
-- Implementation-defined: CR 901.6's heir of a departed holder can carry two
-- markers' planar control, and the CR does not say under which their plane
-- comes.
markerOf :: PlayerId.PlayerId -> GameState.GameState -> Maybe Natural.Type.Natural
markerOf pid gs =
  let theirs = filter (\m -> Plane.markerController m gs == Just pid) (GameState.turnMarkers gs)
      worked = filter (\m -> Just (TurnMarker.number m) == Turn.workedMarker gs) theirs
   in if Plane.isGrandMelee gs then fmap TurnMarker.number (Maybe.listToMaybe (worked <> theirs)) else Nothing

-- | CR 901.6.
controllerOfFaceUp :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
controllerOfFaceUp oid gs = Game.lookupObject oid gs >>= (\x -> Plane.planarControllerOf x gs)

-- | CR 701.31b, given `to`, turning up each of those cards still in this player's
-- planar deck at once. Given FromPhenomenaOnly, the face-up planes stay
-- (data/scenarios/planechase/norn-s-seedcore-planeswalks-to-a-revealed-plane-without-leaving-any.json).
-- Proposed first as WouldPlaneswalk for this cause (CR 701.31c), so CR 614's
-- replacements see it once.
--
-- One of those cards already face up is one an effect made for this planeswalk
-- (ConjureDestination.Command), in no deck: it is planeswalked to where it is,
-- not away from, and ceases to exist if no planeswalk happens
-- (data/scenarios/planechase/cr-701-31a-seek-bolas-s-counsel-planeswalks-nowhere-on-another-player-s-turn.json).
--
-- In Grand Melee too every face-up card goes, whoever controls it
-- (Parun.PlanechaseSpec's "CR 901.11c a Grand Melee planeswalk walks away from
-- every face-up plane").
planeswalk :: PlaneswalkCause.PlaneswalkCause -> PlaneswalkAway.PlaneswalkAway -> Maybe [ObjectId.ObjectId] -> PlayerId.PlayerId -> Game.Type.Game ()
planeswalk cause from to pid = do
  made <- State.gets (\gs -> filter (\oid -> isMade oid gs) (Foldable.concat to))
  walked <- proposed cause pid (planeswalkPast made from to pid)
  Monad.unless walked (Foldable.traverse_ toBottom made)

-- | A face-up plane no card represents: one an effect made
-- (ConjureDestination.Command), which no deck holds.
isMade :: ObjectId.ObjectId -> GameState.GameState -> Bool
isMade oid gs = Set.member oid (GameState.command gs) && maybe False (Maybe.isNothing . Object.identity) (Game.lookupObject oid gs)

-- The planeswalk itself, `made` being planeswalked to and so not left.
planeswalkPast :: [ObjectId.ObjectId] -> PlaneswalkAway.PlaneswalkAway -> Maybe [ObjectId.ObjectId] -> PlayerId.PlayerId -> Game.Type.Game ()
planeswalkPast made from to pid = do
  now <- State.get
  let leaves oid = case from of
        PlaneswalkAway.FromEveryCard -> True
        PlaneswalkAway.FromPhenomenaOnly -> maybe False Plane.isPhenomenonFace (Game.faceOf oid now)
      away = filter (\oid -> Foldable.notElem oid made && leaves oid) (faceUp now)
      marker = markerOf pid now
      walked = walkedFrom now away
  bottomAll away
  -- CR 603.8: the board under no plane, before the next is turned up.
  State.modify' Trigger.fileBoards
  case to of
    Nothing -> encounterTop marker pid walked (Set.fromList away)
    Just cards -> encounterAll marker pid cards walked (Set.fromList away)

-- CR 901.11b. Read before the cards go to the bottom.
walkedFrom :: GameState.GameState -> [ObjectId.ObjectId] -> PlaneswalkedFrom.PlaneswalkedFrom
walkedFrom gs away =
  let isPlane oid = maybe False (not . Plane.isPhenomenonFace) (Game.faceOf oid gs)
   in case filter isPlane away of
        [] -> PlaneswalkedFrom.AnyCard
        _ : _ -> PlaneswalkedFrom.APlane

-- CR 614.1a, CR 701.31a. Whether the planeswalk was performed.
proposed :: PlaneswalkCause.PlaneswalkCause -> PlayerId.PlayerId -> Game.Type.Game () -> Game.Type.Game Bool
proposed cause pid perform = do
  gs <- State.get
  if canPlaneswalk pid gs
    then do
      outcome <- Event.applyReplacements (ProposedEvent.WouldPlaneswalk pid cause)
      Foldable.for_ outcome (const perform)
      pure (Maybe.isJust outcome)
    else pure False

-- | CR 103.7. No ability triggers (CR 901.5): nothing here records an event but
-- the counters the plane enters with, which go on no permanent.
-- Bounded by the deck's size, so a deck of phenomena alone ends with none face
-- up rather than looping. In Grand Melee the plane comes under the turn marker
-- given (CR 901.14a).
setStartingPlane :: Maybe Natural.Type.Natural -> PlayerId.PlayerId -> Game.Type.Game ()
setStartingPlane marker pid = do
  gs <- State.get
  let go :: Int -> Game.Type.Game ()
      go n = Monad.when (n > 0) $ do
        turned <- turnUpTop marker pid
        g <- State.get
        case turned of
          Just oid | maybe False Plane.isPhenomenonFace (Game.faceOf oid g) -> toBottom oid >> go (n - 1)
          _ -> pure ()
  go (Foldable.length (deckOf pid gs))

-- | CR 103.7 / 901.14a (Parun.PlanechaseSpec's "CR 901.14a each player with a
-- turn marker sets a starting plane").
setStartingPlanes :: Game.Type.Game ()
setStartingPlanes = do
  gs <- State.get
  Monad.when (isPlanechase gs) $
    if Plane.isGrandMelee gs
      then Foldable.for_ (GameState.turnMarkers gs) (\m -> setStartingPlane (Just (TurnMarker.number m)) (TurnMarker.holder m))
      else setStartingPlane Nothing (TurnRegisters.activePlayer (GameState.turn gs))

-- | CR 901.10 / 901.10a / 901.14b, run as these players leave the game and read
-- against `before`, the board as it was; the planar controller is already CR
-- 800.4p's heir. The turn-up is a planeswalk (CR 701.31c), proposed for CR 614's
-- replacements
-- (data/scenarios/planechase/cr-701-31c-susan-foreman-arranges-the-planeswalk-a-plane-s-departing-owner-causes.json).
--
-- A phenomenon leaving alone spares the ability, CR 901.10a naming a plane.
-- Unobserved: no nonplanar card in data/cards can planeswalk in response to a
-- planeswalking ability (2026-12-22).
--
-- The planeswalk walks away from the cards that left and, by CR 901.11c, from
-- every plane still face up beside them (Parun.PlanechaseSpec's "CR 901.11c a
-- departing owner's planeswalk walks away from the plane left face up").
--
-- In Grand Melee each card's own planar controller turns up one card, under
-- that card's marker. A departure that costs a turn marker (CR 901.14b) first
-- ends the departing players' planar control, nobody taking it over
-- (GrandMelee.lapse): the face-up cards they controlled that stay in the
-- command zone go to the bottom, and nobody replaces the ones they owned and
-- controlled. Then a face-up card whose marker is gone goes to the bottom too
-- (Parun.PlanechaseSpec's "CR 901.14b a departing marker holder's planes go to
-- the bottom and nobody planeswalks").
playersLeft :: GameState.GameState -> [PlayerId.PlayerId] -> Game.Type.Game ()
playersLeft before pids = do
  let owned oid = maybe False (\obj -> Foldable.elem (Object.owner obj) pids) (Game.lookupObject oid before)
      left = filter owned (faceUp before)
      isPlane oid = maybe False (not . Plane.isPhenomenonFace) (Game.faceOf oid before)
      ceases = GrandMelee.cost pids before > 0
      departing = maybe False (\x -> Foldable.elem x pids)
      lapsing = fmap TurnMarker.number (filter (\m -> ceases && departing (Plane.markerController m before)) (GameState.turnMarkers before))
      unheld gs n = maybe False (\m -> Foldable.notElem (TurnMarker.holder m) (Game.stillPlaying gs)) (GrandMelee.markerNumbered n gs)
  -- CR 901.14b: "first ceases to be a planar controller". A marker already
  -- passed on (CR 807.4c) carries its new holder's.
  State.modify' (\gs -> Foldable.foldl' (flip GrandMelee.lapse) gs (filter (unheld gs) lapsing))
  stayed <- State.gets faceUp
  let ceased = filter (\oid -> ceases && departing (controllerOfFaceUp oid before)) stayed
  bottomAll ceased
  Monad.unless (Foldable.null left) $ do
    Monad.when (Foldable.any isPlane left) (State.modify' ceasePlaneswalking)
    gs <- State.get
    let walkers =
          ListUtils.nubOrd
            ( do
                oid <- left
                Monad.guard (not (ceases && departing (controllerOfFaceUp oid before)))
                Just obj <- [Game.lookupObject oid before]
                Just walker <- [Plane.planarControllerOf obj gs]
                pure (walker, Object.planarMarker obj)
            )
        away = Set.fromList (left <> filter (\oid -> isPlane oid && Foldable.notElem oid ceased) (faceUp before))
    -- CR 603.8: the board their planes left, planeswalk's filing.
    State.modify' Trigger.fileBoards
    Foldable.for_ walkers $ \(walker, marker) ->
      Monad.void (proposed PlaneswalkCause.OwnerLeft walker (encounterTop marker walker (walkedFrom before (Set.toList away)) away))
  markerlessToBottom

-- | CR 807.4g: a face-up plane or phenomenon card whose Grand Melee turn marker
-- is gone goes to the bottom of its owner's planar deck, and nobody
-- planeswalks (docs/decisions/where-a-removed-turn-markers-planes-go.md;
-- Parun.PlanechaseSpec's "CR 807.4g a removed turn marker's plane goes to the
-- bottom").
markerlessToBottom :: Game.Type.Game ()
markerlessToBottom = do
  gs <- State.get
  let numbers = fmap TurnMarker.number (GameState.turnMarkers gs)
      gone oid = maybe False (maybe True (\x -> Foldable.notElem x numbers) . Object.planarMarker) (Game.lookupObject oid gs)
  Monad.when (Plane.isGrandMelee gs) (bottomAll (filter gone (faceUp gs)))

-- CR 901.10a.
ceasePlaneswalking :: GameState.GameState -> GameState.GameState
ceasePlaneswalking gs = Foldable.foldl' (flip Game.cease) gs (filter (\x -> isPlaneswalkingAbility x gs) (Game.allStacks gs))

-- | CR 901.8's own inherent ability, which is the rule's and not a card's.
isPlaneswalkingAbility :: ObjectId.ObjectId -> GameState.GameState -> Bool
isPlaneswalkingAbility oid gs = case fmap Object.source (Game.lookupObject oid gs) of
  Just (Source.OfInherentTrigger inherent) -> InherentTriggerSource.ability inherent == planeswalkingAbility
  _ -> False

-- CR 701.31b's second half and CR 901.10's turn-up, which is the planeswalk
-- itself (CR 901.11). Also ends every effect lasting "until a player
-- planeswalks", and "away from a plane" when `walked` says so. CR 103.7's
-- starting plane is turned up by turnUpTop alone, CR 901.5 letting nothing
-- trigger.
encounterTop :: Maybe Natural.Type.Natural -> PlayerId.PlayerId -> PlaneswalkedFrom.PlaneswalkedFrom -> Set.Set ObjectId.ObjectId -> Game.Type.Game ()
encounterTop marker pid walked away = do
  turned <- turnUpTop marker pid
  Foldable.for_ turned $ \oid -> do
    State.modify' (MoveDuration.markPlaneswalked away)
    State.modify' (planeswalked pid oid away)
    State.modify' (Expiry.sweep (Expiry.Planeswalked walked))

-- CR 901.11 for several cards at once: all face up before any event, and a
-- GameEvent.TurnedUpOffDeck for each, so "planeswalk to" triggers for every one
-- (CR 312.5, 701.31d). The first alone carries the PlayerAction.Planeswalk and
-- `away`, so "when a player planeswalks" and "away from" trigger once
-- (Parun.PlanechaseSpec's "CR 701.31d Spatial Merging planeswalks to two planes
-- at once").
encounterAll :: Maybe Natural.Type.Natural -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> PlaneswalkedFrom.PlaneswalkedFrom -> Set.Set ObjectId.ObjectId -> Game.Type.Game ()
encounterAll marker pid cards walked away = do
  turned <- Monad.filterM (turnUp marker pid) cards
  case turned of
    [] -> pure ()
    first : rest -> do
      State.modify' (MoveDuration.markPlaneswalked away)
      State.modify' (planeswalked pid first away)
      Foldable.for_ rest (\oid -> State.modify' (turnedUp pid oid Set.empty))
      State.modify' (Expiry.sweep (Expiry.Planeswalked walked))

-- CR 901.11, as one event with the card it turned face up.
planeswalked :: PlayerId.PlayerId -> ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
planeswalked pid oid away =
  Event.simultaneouslyPure (Event.recordAct PlayerAction.Planeswalk pid . turnedUp pid oid away)

-- CR 701.31d.
turnedUp :: PlayerId.PlayerId -> ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
turnedUp pid oid away = Event.recordEvent (GameEvent.TurnedUpOffDeck (TurnedUpOffDeck.MkTurnedUpOffDeck SideDeck.Planar pid oid away))

-- | CR 704.6f / 312.7, `waiting` being the abilities triggered on events not yet
-- scanned.
spentPhenomena :: [PendingTrigger.PendingTrigger] -> GameState.GameState -> [ObjectId.ObjectId]
spentPhenomena waiting gs =
  let phenomena = filter (\oid -> maybe False Plane.isPhenomenonFace (Game.faceOf oid gs)) (faceUp gs)
      onStack oid = Foldable.any (fromSource oid) (Game.allStacks gs)
      fromSource oid stacked = case fmap Object.source (Game.lookupObject stacked gs) of
        Just (Source.OfTrigger triggered) -> TriggeredAbilitySource.source triggered == oid
        _ -> False
      pending oid = Foldable.any (\p -> PendingTrigger.source p == TriggerSource.OfObject oid) waiting
   in filter (\oid -> not (onStack oid) && not (pending oid)) phenomena

-- CR 701.31b's second half, under a fresh timestamp (CR 613.7h) and, in Grand
-- Melee, the turn marker given.
--
-- Off the communal deck, the card keeps the owner CR 901.15b gave it there:
-- `pid`, the planar controller at every caller. See
-- docs/decisions/who-owns-a-face-up-card-off-the-communal-planar-deck.md.
turnUpTop :: Maybe Natural.Type.Natural -> PlayerId.PlayerId -> Game.Type.Game (Maybe ObjectId.ObjectId)
turnUpTop marker pid = do
  gs <- State.get
  case deckOf pid gs of
    [] -> pure Nothing
    top : _ -> (\moved -> if moved then Just top else Nothing) <$> turnUp marker pid top

-- turnUpTop for a card anywhere in this player's planar deck, or one made face up
-- for the planeswalk (`isMade`). False, and nothing done, for any other.
turnUp :: Maybe Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game Bool
turnUp marker pid card = do
  gs <- State.get
  let holder = Plane.planarDeckHolder pid gs
      owned o = if GameSettings.singlePlanarDeck (MatchScope.settings (GameState.match gs)) then o {Object.owner = pid} else o
  if Foldable.notElem card (deckOf pid gs) && not (isMade card gs)
    then pure False
    else do
      ts <- State.state Game.freshTimestamp
      State.modify' $ \g ->
        (Game.overSideDecks SideDeck.Planar (Map.adjust (Seq.filter (/= card)) holder) g)
          { GameState.command = Set.insert card (GameState.command g),
            GameState.objects = Map.adjust (\o -> owned o {Object.timestamp = ts, Object.planarMarker = marker}) card (GameState.objects g)
          }
      enteringCounters card
      pure True

-- CR 614.1c: the counters a plane's own ability says it enters with, on it as it
-- turns up, ahead of any trigger on that
-- (no-way-out-enters-with-three-dread-counters-*). It is no permanent (CR
-- 311.2), so no other object's row about what enters reaches it.
--
-- Unprinted: a plane saying anything else of how it enters. Parun.EffectLintSpec's
-- "a plane enters with counters alone" keeps it out of card data.
enteringCounters :: ObjectId.ObjectId -> Game.Type.Game ()
enteringCounters card = do
  gs <- State.get
  let own candidate = ReplacementCandidate.source candidate == card
  Foldable.for_ (filter own (Replacement.applicable (Projection.replacementsEntering gs) Nothing gs (ProposedEvent.WouldEnter card))) $ \candidate ->
    case ReplacementCandidate.effect candidate of
      ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.WithCounters counters)) -> Counters.placeEntryCounters candidate card (WithCounters.counters counters)
      _ -> pure ()
  Counters.flushEnteringCounters card

-- CR 701.31b's first half for every face-up card at once, each owner's in the
-- order they choose (CR 401.4, and Spatial Merging's ruling of 2012-06-01), the
-- answer read from the bottom inward as Prompt.ArrangeLibraryArrivals says. One
-- no card represents (`isMade`) goes to no deck, so is in no order.
bottomAll :: [ObjectId.ObjectId] -> Game.Type.Game ()
bottomAll away = do
  gs <- State.get
  let (made, cards) = List.partition (\oid -> isMade oid gs) away
      owners = ListUtils.nubOrd (Maybe.mapMaybe (fmap Object.owner . (\x -> Game.lookupObject x gs)) cards)
      ownedBy pid = filter (\oid -> fmap Object.owner (Game.lookupObject oid gs) == Just pid) cards
  Foldable.traverse_ toBottom made
  Foldable.for_ owners $ \owner -> do
    let batch = ownedBy owner
    ordered <- case batch of
      _ : _ : _ -> do
        g <- State.get
        Game.permute batch <$> Game.choose (Prompt.ArrangeLibraryArrivals (Decide.deciderFor owner g) owner LibraryPosition.Bottom batch)
      _ -> pure batch
    Foldable.traverse_ toBottom (reverse ordered)

-- CR 701.31b's first half; CR 311.6 / 312.6 make it a new object.
-- Plane.phenomenonOwnerOf reads the old id's record. Unobserved, as
-- playersLeft's phenomenon gate is: it needs a planeswalk while that ability
-- waits.
toBottom :: ObjectId.ObjectId -> Game.Type.Game ()
toBottom oid = State.modify' $ \gs ->
  maybe gs (\obj -> Event.turnFaceDownToBottom SideDeck.Planar (Plane.planarDeckHolder (Object.owner obj) gs) oid gs) (Game.lookupObject oid gs)

-- | CR 901.9. Each action records one roll caused by the special action, and an
-- effect's roll and every reroll are an instruction's (`rollFor`), so the count
-- is CR 901.9's "times they have previously taken this action" (Fractured
-- Powerstone's ruling).
rollsThisTurn :: PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural
rollsThisTurn pid gs =
  let rolled logged = case LoggedEvent.event logged of
        GameEvent.PlanarDieRolled r -> PlanarDieRolled.roller r == pid && PlanarDieRolled.cause r == PlanarRollCause.SpecialAction
        _ -> False
   in Natural.length (filter rolled (Foldable.toList (Turn.eventsThisTurn gs)))

-- | CR 901.9.
rollCost :: PlayerId.PlayerId -> GameState.GameState -> Cost.Type.Cost Keyword.Keyword
rollCost pid gs =
  let n = rollsThisTurn pid gs
   in Cost.Type.MkCost
        { Cost.Type.mana =
            Just
              ( ManaCost.MkManaCost
                  (Monad.guard (n > 0) *> [ManaSymbol.Generic n])
              ),
          Cost.Type.components = []
        }

-- | CR 116.2i / 901.9.
canRoll :: PlayerId.PlayerId -> GameState.GameState -> Bool
canRoll pid gs =
  isPlanechase gs
    && Turn.sorcerySpeedWindow pid gs
    && Cost.canPay (PaymentSubject.ForNeither Nothing ManaNarrowing.none) pid (Bookkeeping.nextObjectId (GameState.bookkeeping gs)) (rollCost pid gs) gs

-- | CR 901.3a: a six-sided die with one Planeswalker face, one chaos face and
-- four blank ones. Which number stands for which face is parun's; anything the
-- answerer returns outside 1 to 6 is blank.
faceOf :: Natural.Type.Natural -> PlanarDieFace.PlanarDieFace
faceOf n = case n of
  5 -> PlanarDieFace.Chaos
  6 -> PlanarDieFace.Planeswalker
  _ -> PlanarDieFace.Blank

-- | CR 116.2i / 901.9. The performer's Settle always carries a thrower
-- (Resolve.Effect.settleWith), so a road with none rolls nothing. A payment that
-- fails restores the state, and nothing is rolled.
roll :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> Game.Type.Game ()
roll perform pid = do
  before <- State.get
  Monad.when (canRoll pid before) $ do
    noSource <- State.state Game.freshObjectId
    paid <- Cost.payAction perform before (PaymentSubject.ForNeither Nothing ManaNarrowing.none) 0 pid noSource (rollCost pid before)
    Foldable.for_ paid $ \_ -> Foldable.for_ (Settle.throwRecorded (ManaAbilityPerformer.settle perform)) $ \throw ->
      rollFor throw PlanarRollCause.SpecialAction pid

-- | CR 901.9 / 901.9a-d, through CR 614.1a's replacements and CR 706.2's
-- modifiers (`throw`, Resolve.Effect.throwRecorded, which records
-- PlayerAction.RollDice, CR 901.9d). Each reroll recorded a PlanarDieRolled with
-- no face first. Outside a Planechase game nothing is rolled (Fractured
-- Powerstone's ruling), unless a plane is face up (`hasPlane`).
rollFor :: (Throw.Throw -> Game.Type.Game (LandedThrow.LandedThrow [Natural.Type.Natural])) -> PlanarRollCause.PlanarRollCause -> PlayerId.PlayerId -> Game.Type.Game ()
rollFor throw cause pid = do
  rollable <- State.gets hasPlane
  Monad.when rollable $ do
    settled <- Event.replacedThrow Throw.MkThrow {Throw.thrower = pid, Throw.kind = ThrowKind.PlanarDie, Throw.units = Seq.singleton 1, Throw.ignored = 0, Throw.ignoredAtWill = [], Throw.instead = False}
    kept <- Throwing.together [throw settled]
    -- Exactly one: a die Ichor Elixir adds comes with an ignore (CR 706.6).
    Foldable.for_ (Maybe.listToMaybe (Foldable.concat kept)) $ \rolled -> do
      let face = faceOf rolled
      chaos <- State.gets (PlayerEffect.isChaosRoll pid face)
      nth <- State.gets (Game.nextDie pid)
      State.modify' (Event.recordEvent (GameEvent.PlanarDieRolled (PlanarDieRolled.MkPlanarDieRolled pid (Just face) cause (Just nth))))
      -- CR 901.9b: the chaos symbol makes chaos ensue, and so does a blank roll
      -- Chaotic Aether makes a chaos roll, which stays a blank roll
      -- (docs/decisions/whether-chaotic-aethers-chaos-roll-is-still-a-blank-roll.md).
      Monad.when chaos (State.modify' (Event.recordEvent (GameEvent.ChaosEnsued ChaosCause.PlanarDie)))

-- | CR 901.8: "has no source and is controlled by the player whose planar die
-- roll caused it to trigger", which is each player holding it with themselves as
-- its "you".
abilities :: GameState.GameState -> [(PlayerId.PlayerId, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]
abilities gs = if hasPlane gs then fmap (\pid -> (pid, planeswalkingAbility)) (Map.keys (GameState.players gs)) else []

-- | CR 901.8.
planeswalkingAbility :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
planeswalkingAbility =
  Mint.trigger (TriggerCondition.PlayerRollsPlanarDie (PlanarDieTrigger.MkPlanarDieTrigger PlayerRelation.You (Just PlanarDieFace.Planeswalker))) (Seq.singleton (Effect.Planeswalk (Planeswalk.MkPlaneswalk Nothing PlaneswalkAway.FromEveryCard)))
