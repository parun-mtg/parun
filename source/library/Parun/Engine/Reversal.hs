{-# LANGUAGE Safe #-}

-- | CR 734.1's partition, built as a state: the state a player ends in who
-- reverses an illegal play but KEEPS the legal mana abilities they activated
-- while making it.
--
-- The stretch undone is the announcement, with any mana abilities the payer
-- reversed. It is one-directional: the announcement's own `before -> entry`
-- diff is undone on top of `closed`, rather than the window being replayed onto
-- `before`. Replaying is not exact: Crypt of Agadeem counts the graveyard with
-- the announcement's spell already gone from it, and CR 734.1 keeps the ability
-- as it HAPPENED.
module Parun.Engine.Reversal where

import qualified Data.Foldable as Foldable
import Data.List ((\\))
import qualified Data.Map.Lazy as Map.Lazy
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Event.Leave as Leave
import qualified Parun.Engine.Event.Life as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Ledger as Ledger
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.HeldBoard as HeldBoard
import qualified Parun.Types.History as History
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Links as Links
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.Player as Player
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.ZoneChange as ZoneChange

-- CR 734.1: `closed` with the announcement undone, while the mana abilities the
-- payer activated stand. The arguments are where the action began, where the
-- payment's mana window opened, the states the window passed through on the way
-- (its stretches' ends), and where it closed.
--
-- Nothing where some leaf was written by BOTH sides to two different values --
-- except a pool, a life total, a count of counters and a count of activations,
-- whose two changes add up (`pools`, `playerWith`, `tally`, `nestedTally`), and
-- a tap status, whose window write came last (`objectWith`). Any other Nothing
-- is CONSERVATIVE rather than a claim of impossibility: Parun.Engine.Cost then
-- leaves the activation standing, or reverses the whole action unasked.
--
-- Unprinted: any other leaf two sides write to two different values, which
-- would need its own rule, as `combatWith` has. The one such shape card data
-- could write, an exert, Parun.CardSpec lints out (`objectWith`).
--
-- A TOTAL record construction, never a record update: a new GameState field is
-- then a `-Wmissing-fields` error here rather than a leaf that silently keeps
-- the announcement's value.
withoutAnnouncement :: GameState.GameState -> GameState.GameState -> [GameState.GameState] -> GameState.GameState -> Maybe GameState.GameState
withoutAnnouncement before entry between closed =
  let -- A whole value, compared as one leaf.
      one :: (Eq a) => (GameState.GameState -> a) -> Maybe a
      one field = leaf (field before) (field entry) (field closed)
      -- The window's value, always: the monotone counters, and the two intern
      -- tables `nextPrintingId` indexes. Giving back a counter the announcement
      -- advanced would hand an id or a timestamp out twice, which is a state no
      -- rule describes; CR 734.1 reverses a game action, not the bookkeeping.
      newest :: (GameState.GameState -> a) -> Maybe a
      newest field = Just (field closed)
      -- An absent key is its own value: a key only the announcement added goes,
      -- and one only the window added stays.
      mapOf :: (Ord k, Eq v) => (GameState.GameState -> Map.Map k v) -> Maybe (Map.Map k v)
      mapOf field = mapWith leaf (field before) (field entry) (field closed)
      mapOfMaps :: (Ord k, Ord j, Eq v) => (GameState.GameState -> Map.Map k (Map.Map j v)) -> Maybe (Map.Map k (Map.Map j v))
      mapOfMaps field = mapWith (mapWith leaf) (field before) (field entry) (field closed)
      tallies :: (Ord k, Ord j) => (GameState.GameState -> Map.Map k (Map.Map j Natural.Natural)) -> Maybe (Map.Map k (Map.Map j Natural.Natural))
      tallies field = nestedTally (field before) (field entry) (field closed)
      mapOfMapsOfMaps :: (Ord k, Ord j, Ord i, Eq v) => (GameState.GameState -> Map.Map k (Map.Map j (Map.Map i v))) -> Maybe (Map.Map k (Map.Map j (Map.Map i v)))
      mapOfMapsOfMaps field = mapWith (mapWith (mapWith leaf)) (field before) (field entry) (field closed)
      mapOfSets :: (Ord k, Ord v) => (GameState.GameState -> Map.Map k (Set.Set v)) -> Maybe (Map.Map k (Set.Set v))
      mapOfSets field = mapWith members (field before) (field entry) (field closed)
      setOf :: (Ord a) => (GameState.GameState -> Set.Set a) -> Maybe (Set.Set a)
      setOf field = members (field before) (field entry) (field closed)
      listOf :: (Eq a) => (GameState.GameState -> [a]) -> Maybe [a]
      listOf field = Just (elements (field before) (field entry) (field closed))
      seqOf :: (Eq a) => (GameState.GameState -> Seq.Seq a) -> Maybe (Seq.Seq a)
      seqOf field = Just (Seq.fromList (elements (Foldable.toList (field before)) (Foldable.toList (field entry)) (Foldable.toList (field closed))))
      zoneOf :: (Ord k, Eq a) => (GameState.GameState -> Map.Map k (Seq.Seq a)) -> Maybe (Map.Map k (Seq.Seq a))
      zoneOf field = absentAs Seq.empty (\b e c -> Just (Seq.fromList (elements (Foldable.toList b) (Foldable.toList e) (Foldable.toList c)))) (field before) (field entry) (field closed)
      -- CR 734.1's last sentence: the window's ORDER stands, and so does whatever
      -- the window moved; what goes back is only the announcement's own move, a
      -- cast from a library and so the stack exception. A card the announcement
      -- took returns at the index it held, and a card it added goes.
      libraries :: (Ord k, Eq a) => (GameState.GameState -> Map.Map k (Seq.Seq a)) -> Maybe (Map.Map k (Seq.Seq a))
      libraries field = pilesOf (field before) (field entry) (field closed)
      -- A supplementary deck is reversed as a library is, its order being a
      -- shuffle's too (CR 103.3a).
      pilesOf :: (Ord k, Eq a) => Map.Map k (Seq.Seq a) -> Map.Map k (Seq.Seq a) -> Map.Map k (Seq.Seq a) -> Maybe (Map.Map k (Seq.Seq a))
      pilesOf = absentAs Seq.empty (\b e c -> Just (Seq.fromList (libraryOrder (Foldable.toList b) (Foldable.toList e) (Foldable.toList c))))
      -- CR 603.2e, 734.1: a kept tap or untap the cut leaves changing nothing
      -- did not happen, its change having been on the undone side's write
      -- (`objectWith`'s `tapped`), so it goes and triggers nothing.
      withoutIdleTaps :: Seq.Seq LoggedEvent.LoggedEvent -> Seq.Seq LoggedEvent.LoggedEvent
      withoutIdleTaps whole =
        let (earlier, kept) = Seq.splitAt (Seq.length (TurnRegisters.events (GameState.turn before))) whole
            step (held, out) logged =
              let (next, idle) = Ledger.tapStep held (LoggedEvent.event logged)
               in (next, if idle then out else out |> logged)
         in earlier <> snd (Foldable.foldl' step (Ledger.statuses before, Seq.empty) kept)
      -- CR 734.1: nothing triggers on an undone action, so the announcement's
      -- own segment of the log goes and the window's stands. The log only
      -- grows, so that segment is the one between the two lengths. A kept life
      -- gain or loss can become its player's first by the cut, so
      -- `withoutAnnouncement` restamps what this keeps, and a kept counter
      -- change saw the undone side's counts, so it rebases them
      -- (`rebaseCounters`).
      --
      -- TurnRegisters.scannedThrough and TurnRegisters.damageScannedThrough
      -- index this log by position, and both sit at or before `before`'s
      -- length: the CR 117.5 scan moves them only at a priority boundary and
      -- during a resolution, and Parun.Engine.Cost.applyManaTriggers
      -- deliberately leaves the watermark where it found it. So `one` answers
      -- them unchanged.
      eventsOf :: (GameState.GameState -> Seq.Seq a) -> Maybe (Seq.Seq a)
      eventsOf field = Just (Seq.take (Seq.length (field before)) (field closed) <> Seq.drop (Seq.length (field entry)) (field closed))
      logLength = Seq.length . TurnRegisters.events . GameState.turn
      -- CR 734.1: a board the window filed still shows the undone action (the
      -- spell gone from its caster's hand), so the announcement is undone on the
      -- board as on `closed`. Only the states the window had passed through by
      -- then are read
      -- (data/scenarios/cost/cr-734-1-a-hand-emptied-by-an-undone-cast-* and
      -- cr-734-1-a-counter-removed-by-a-kept-mana-ability-costs-endangered-armodon).
      boardWithout board = withoutAnnouncement before entry (filter (\state -> logLength state <= logLength board) between) board
      filed :: (Ord k) => (Snapshots.Snapshots GameState.GameState -> Map.Map k GameState.GameState) -> Maybe (Map.Map k GameState.GameState)
      filed field =
        let at = field . GameState.snapshots
         in Map.traverseWithKey (\key board -> if Map.member key (at entry) then Just board else boardWithout board) (boardsOf at)
      -- Boards by key, each written once and never rewritten, so two states
      -- holding a key hold one board there and only the key is compared: a
      -- board holds the whole game, which is dear to compare.
      boardsOf :: (Ord k) => (GameState.GameState -> Map.Map k board) -> Map.Map k board
      boardsOf field =
        let undone = Set.difference (Map.keysSet (field entry)) (Map.keysSet (field before))
         in Map.union (Map.withoutKeys (field closed) undone) (Map.difference (field before) (field entry))
   in do
        settings <- one (MatchScope.settings . GameState.match)
        objects <- objectsWith (GameState.objects before) (GameState.objects entry) (fmap GameState.objects between) (GameState.objects closed)
        library <- libraries GameState.library
        hand <- zoneOf GameState.hand
        graveyard <- zoneOf GameState.graveyard
        battlefield <- setOf GameState.battlefield
        phasedOut <- mapOf GameState.phasedOut
        exile <- setOf GameState.exile
        command <- setOf GameState.command
        ante <- setOf GameState.ante
        sideDecks <- absentAs Map.empty pilesOf (GameState.sideDecks before) (GameState.sideDecks entry) (GameState.sideDecks closed)
        stack <- listOf (TurnRegisters.stack . GameState.turn)
        stackedIn <- mapOf (TurnRegisters.stackedIn . GameState.turn)
        players <- mapWith playerWith (GameState.players before) (GameState.players entry) (GameState.players closed)
        outsideObjects <- mapOf GameState.outsideObjects
        broughtIn <- seqOf GameState.broughtIn
        departedCards <- mapOf GameState.departedCards
        loanedCards <- mapOf GameState.loanedCards
        manaPool <- pools (GameState.manaPool before) (GameState.manaPool entry) (GameState.manaPool closed)
        combat <- combatWith (TurnRegisters.combat (GameState.turn before)) (TurnRegisters.combat (GameState.turn entry)) (TurnRegisters.combat (GameState.turn closed))
        loggedEvents <- rebaseCounters before entry . Event.restampLifeChanges . withoutIdleTaps =<< eventsOf (TurnRegisters.events . GameState.turn)
        nextEventGroup <- newest (Bookkeeping.nextEventGroup . GameState.bookkeeping)
        eventGroupDepth <- one (Bookkeeping.eventGroupDepth . GameState.bookkeeping)
        enteringTogether <- one (Scratch.enteringTogether . GameState.scratch)
        arrivals <- one (Scratch.arrivals . GameState.scratch)
        owedDraws <- one (Scratch.owedDraws . GameState.scratch)
        payingOnResolution <- one (Scratch.payingOnResolution . GameState.scratch)
        causing <- one (Scratch.causing . GameState.scratch)
        payingFor <- one (Scratch.payingFor . GameState.scratch)
        rollCause <- one (Scratch.rollCause . GameState.scratch)
        filedKnown <- mapOf (Snapshots.lastKnown . GameState.snapshots)
        departedHoldings <- mapOf (Snapshots.departedHoldings . GameState.snapshots)
        stackArchive <- mapOf (Snapshots.stackArchive . GameState.snapshots)
        scannedThrough <- one (TurnRegisters.scannedThrough . GameState.turn)
        stackCaused <- setOf (TurnRegisters.stackCaused . GameState.turn)
        samples <- mapOfMaps (Snapshots.battlefieldWhenTriggered . GameState.snapshots)
        boardAfterEvent <- filed Snapshots.boardAfterEvent
        boardBeforeEvent <- filed Snapshots.boardBeforeEvent
        -- What else the window read off a board showing the undone action, read
        -- again off that board without it: CR 603.10's sample after each event
        -- (data/scenarios/cost/cr-734-1-a-full-text-an-undone-flashback-uncovered-*),
        -- and CR 608.2h's record of each permanent that left
        -- (cr-734-1-a-threshold-an-undone-flashback-broke-*). Its Moved event
        -- carries the record too; that copy is a fence, which only a total over
        -- what died this turn reads (Genesis of the Daleks).
        let inWindow field boards = Map.withoutKeys boards (Map.keysSet (field (GameState.snapshots entry)))
            battlefieldWhenTriggered = Map.Lazy.unionWith const (Map.Lazy.map Trigger.battlefieldCandidates (Map.intersection (inWindow Snapshots.boardAfterEvent boardAfterEvent) samples)) samples
            departed event = case LoggedEvent.event event of
              GameEvent.Moved moved -> do
                board <- Map.lookup (LoggedEvent.group event) (inWindow Snapshots.boardBeforeEvent boardBeforeEvent)
                let oid = ZoneChange.departed (Moved.change moved)
                known <- Leave.lastKnownRecord board oid
                Just (event {LoggedEvent.event = GameEvent.Moved moved {Moved.characteristics = LastKnown.characteristics known}}, (oid, known))
              _ -> Nothing
            -- Forced, so neither the log nor the record holds a thunk over a board.
            reread event = case departed event of
              Nothing -> Just (event, Nothing)
              Just (relogged, (oid, known)) -> seq known (Just (relogged, Just (oid, known)))
        readAgain <- traverse reread loggedEvents
        let events = fmap fst readAgain
            lastKnown = Map.union (Map.fromList (Maybe.mapMaybe snd (Foldable.toList readAgain))) filedKnown
        controlSample <- mapOf (Snapshots.controlSample . GameState.snapshots)
        controlBarred <- mapOf (Snapshots.controlBarred . GameState.snapshots)
        -- A sample, retaken at every check either side ran.
        boardAtControlSample <- newest (Snapshots.boardAtControlSample . GameState.snapshots)
        -- The list only grows, so the announcement's own boards are the ones
        -- between the two lengths, as `eventsOf`'s segment is.
        let boards = Snapshots.heldBoards . GameState.snapshots
        heldBoards <- fmap (take (Foldable.length (boards before)) (boards closed) <>) (traverse (fmap Trigger.heldBoard . boardWithout . HeldBoard.board) (drop (Foldable.length (boards entry)) (boards closed)))
        let boardAsCast = boardsOf (Snapshots.boardAsCast . GameState.snapshots)
        enclosingEvent <- one (Snapshots.enclosingEvent . GameState.snapshots)
        boardAsEntryBegan <- one (Snapshots.boardAsEntryBegan . GameState.snapshots)
        unbegunRows <- one (Snapshots.unbegunRows . GameState.snapshots)
        waitingPeriods <- mapOfMaps (Snapshots.waitingPeriods . GameState.snapshots)
        -- CR 400.2: what a player has seen, which no reversal takes back.
        handSights <- Just (Map.unionWith Map.union (Snapshots.handSights (GameState.snapshots closed)) (Snapshots.handSights (GameState.snapshots before)))
        damageScannedThrough <- one (TurnRegisters.damageScannedThrough . GameState.turn)
        delayedTriggers <- seqOf (StoredEffects.delayedTriggers . GameState.stored)
        continuousEffects <- listOf (StoredEffects.continuousEffects . GameState.stored)
        copyEffects <- listOf (StoredEffects.copyEffects . GameState.stored)
        replacements <- listOf (StoredEffects.replacements . GameState.stored)
        laterPayments <- listOf (StoredEffects.laterPayments . GameState.stored)
        copyCasts <- listOf (StoredEffects.copyCasts . GameState.stored)
        pendingPreventionRiders <- seqOf (StoredEffects.pendingPreventionRiders . GameState.stored)
        pendingReplacementEffects <- seqOf (StoredEffects.pendingReplacementEffects . GameState.stored)
        pendingSkipEffects <- seqOf (StoredEffects.pendingSkipEffects . GameState.stored)
        contested <- mapOf (Scratch.contested . GameState.scratch)
        ambientAmounts <- mapOf (Scratch.ambientAmounts . GameState.scratch)
        detachedBindings <- mapOfMaps GameState.detachedBindings
        pendingEntryEffects <- seqOf (StoredEffects.pendingEntryEffects . GameState.stored)
        enteringBeside <- setOf (Scratch.enteringBeside . GameState.scratch)
        enteringSubjects <- mapOf (Scratch.enteringSubjects . GameState.scratch)
        enteringSpells <- mapOf (Scratch.enteringSpells . GameState.scratch)
        enteredFrom <- mapOf (Scratch.enteredFrom . GameState.scratch)
        enteringPutters <- mapOf (Scratch.enteringPutters . GameState.scratch)
        putting <- one (Scratch.putting . GameState.scratch)
        merging <- mapOf (Scratch.merging . GameState.scratch)
        enteringPending <- mapOf (Scratch.enteringPending . GameState.scratch)
        enteringSince <- one (Scratch.enteringSince . GameState.scratch)
        deferredLots <- one (Scratch.deferredLots . GameState.scratch)
        heldUses <- setOf (Scratch.heldUses . GameState.scratch)
        refusedEntries <- one (Scratch.refusedEntries . GameState.scratch)
        enteringCounters <- mapOfMapsOfMaps (Scratch.enteringCounters . GameState.scratch)
        copyExceptionCounters <- mapOfMaps (Scratch.copyExceptionCounters . GameState.scratch)
        owedLoyalty <- seqOf (Scratch.owedLoyalty . GameState.scratch)
        playerEffects <- listOf (StoredEffects.playerEffects . GameState.stored)
        blockRequirements <- listOf (StoredEffects.blockRequirements . GameState.stored)
        attackRequirements <- listOf (StoredEffects.attackRequirements . GameState.stored)
        objectProhibitions <- listOf (StoredEffects.objectProhibitions . GameState.stored)
        attackProhibitions <- listOf (StoredEffects.attackProhibitions . GameState.stored)
        evasions <- listOf (StoredEffects.evasions . GameState.stored)
        ruleWaivers <- listOf (StoredEffects.ruleWaivers . GameState.stored)
        ignoredAbilities <- listOf (StoredEffects.ignoredAbilities . GameState.stored)
        seating <- one GameState.seating
        turnOrderReversed <- one GameState.turnOrderReversed
        activePlayer <- one (TurnRegisters.activePlayer . GameState.turn)
        phase <- one (TurnRegisters.phase . GameState.turn)
        remaining <- one (TurnRegisters.remaining . GameState.turn)
        phasesReversed <- one (TurnRegisters.phasesReversed . GameState.turn)
        priority <- one (TurnRegisters.priority . GameState.turn)
        passed <- one (TurnRegisters.passed . GameState.turn)
        turnNumber <- one (TurnRegisters.turnNumber . GameState.turn)
        turnsBegun <- mapOfMaps GameState.turnsBegun
        asTurnBegan <- one (TurnRegisters.asTurnBegan . GameState.turn)
        result <- one GameState.result
        restartSignal <- one GameState.restartSignal
        endTurnSignal <- one (TurnRegisters.endTurnSignal . GameState.turn)
        nextObjectId <- newest (Bookkeeping.nextObjectId . GameState.bookkeeping)
        printings <- newest (Bookkeeping.printings . GameState.bookkeeping)
        printingIds <- newest (Bookkeeping.printingIds . GameState.bookkeeping)
        lookedUp <- newest (Bookkeeping.lookedUp . GameState.bookkeeping)
        referenceNames <- newest (Bookkeeping.referenceNames . GameState.bookkeeping)
        referenceCards <- newest (Bookkeeping.referenceCards . GameState.bookkeeping)
        outsideCopies <- setOf GameState.outsideCopies
        outsideFinds <- mapOf GameState.outsideFinds
        copyStandIns <- mapOf GameState.copyStandIns
        namedCopyChoices <- mapOf (Links.namedCopyChoices . GameState.links)
        notedCards <- mapOf (Links.notedCards . GameState.links)
        notes <- mapOf (Links.notes . GameState.links)
        nextPrintingId <- newest (Bookkeeping.nextPrintingId . GameState.bookkeeping)
        nextTimestamp <- newest (Bookkeeping.nextTimestamp . GameState.bookkeeping)
        sinceQuestion <- newest (Bookkeeping.sinceQuestion . GameState.bookkeeping)
        sinceChoice <- newest (Bookkeeping.sinceChoice . GameState.bookkeeping)
        -- CR 801.16: stamps, which only ever rise; the announcement's are no later
        -- than the choice that began it, so no loop's window can reach them.
        loopInvolvement <- newest GameState.loopInvolvement
        drewFromEmpty <- setOf GameState.drewFromEmpty
        drawnModes <- newest (Bookkeeping.drawnModes . GameState.bookkeeping)
        drawnTargets <- newest (Bookkeeping.drawnTargets . GameState.bookkeeping)
        fellShort <- newest (Bookkeeping.fellShort . GameState.bookkeeping)
        drawingFromBottom <- newest (Bookkeeping.drawingFromBottom . GameState.bookkeeping)
        loopGroups <- mapOf (Bookkeeping.loopGroups . GameState.bookkeeping)
        turnOrderReversedByStatic <- one (Bookkeeping.turnOrderReversedByStatic . GameState.bookkeeping)
        librariesTurnedOver <- one (Bookkeeping.librariesTurnedOver . GameState.bookkeeping)
        landsPlayed <- mapOf GameState.landsPlayed
        landPlaysGivenUp <- mapOf GameState.landPlaysGivenUp
        cardsPlayed <- mapOf (Links.cardsPlayed . GameState.links)
        drawsThisTurn <- mapOf (TurnRegisters.drawsThisTurn . GameState.turn)
        keptFaceDown <- one (Scratch.keptFaceDown . GameState.scratch)
        announcedTops <- one (Scratch.announcedTops . GameState.scratch)
        actionTops <- one (Scratch.actionTops . GameState.scratch)
        loopPicks <- one (Scratch.loopPicks . GameState.scratch)
        choosingLoops <- one (Scratch.choosingLoops . GameState.scratch)
        loopPool <- one (Scratch.loopPool . GameState.scratch)
        repeatPicks <- one (Bookkeeping.repeatPicks . GameState.bookkeeping)
        revealedTops <- mapOf GameState.revealedTops
        departedThisTurn <- setOf GameState.departedThisTurn
        couldAttackThisTurn <- setOf (TurnRegisters.couldAttackThisTurn . GameState.turn)
        wouldCreateTokens <- setOf (TurnRegisters.wouldCreateTokens . GameState.turn)
        wouldDraw <- setOf (TurnRegisters.wouldDraw . GameState.turn)
        wayBehind <- setOf (TurnRegisters.wayBehind . GameState.turn)
        -- CR 602.5b: each kept activation counts, so the two sides' counts add up.
        activatedThisTurn <- tallies (TurnRegisters.activatedThisTurn . GameState.turn)
        -- An append-only log, `events`' shape: the announcement's own activation
        -- goes and the window's mana abilities stand.
        activationsThisTurn <- eventsOf (TurnRegisters.activationsThisTurn . GameState.turn)
        castPermissionsUsedThisTurn <- mapOfSets (TurnRegisters.castPermissionsUsedThisTurn . GameState.turn)
        rollModifiersUsedThisTurn <- mapOfSets (TurnRegisters.rollModifiersUsedThisTurn . GameState.turn)
        freeCastsUsedThisTurn <- mapOfSets (TurnRegisters.freeCastsUsedThisTurn . GameState.turn)
        playsAsCopyUsedThisTurn <- mapOfSets (TurnRegisters.playsAsCopyUsedThisTurn . GameState.turn)
        instructionsTakenThisTurn <- seqOf (TurnRegisters.instructionsTakenThisTurn . GameState.turn)
        rollsThisTurn <- seqOf (TurnRegisters.rollsThisTurn . GameState.turn)
        notedThisTurn <- mapOfSets (TurnRegisters.notedThisTurn . GameState.turn)
        triggeredThisGame <- seqOf (History.triggeredThisGame . GameState.history)
        pendingControl <- mapOf GameState.pendingControl
        control <- mapOf GameState.control
        crowns <- mapOf GameState.crowns
        initiative <- one GameState.initiative
        daytime <- one GameState.daytime
        -- Written only at the turn handoff, which no announcement spans, so the
        -- three agree; taken rather than compared, which would walk the game.
        pastTurns <- newest (History.pastTurns . GameState.history)
        damagePreventedBy <- mapOf (Links.damagePreventedBy . GameState.links)
        expiredLastTurns <- setOf (History.expiredLastTurns . GameState.history)
        resolvedNames <- mapOf (History.resolvedNames . GameState.history)
        -- Written only as another game ends, which no announcement spans.
        endedGames <- newest (History.endedGames . GameState.history)
        movedUntil <- mapOf (Links.movedUntil . GameState.links)
        haunting <- mapOf (Links.haunting . GameState.links)
        encoded <- mapOf (Links.encoded . GameState.links)
        hostedAt <- mapOf (Links.hostedAt . GameState.links)
        phasedOutWith <- mapOfSets (Links.phasedOutWith . GameState.links)
        exiledWith <- mapOf (Links.exiledWith . GameState.links)
        enteredWith <- mapOfSets (Links.enteredWith . GameState.links)
        counteredWith <- mapOfSets (Links.counteredWith . GameState.links)
        exilePiles <- mapOf (Links.exilePiles . GameState.links)
        exiledBeforeGame <- mapOf (Links.exiledBeforeGame . GameState.links)
        extraTurns <- listOf GameState.extraTurns
        awaitingExtraTurns <- listOf GameState.awaitingExtraTurns
        -- Written at the turn handoff and by a departure, neither of which an
        -- announcement spans.
        turnMarkers <- one GameState.turnMarkers
        parkedTurns <- one GameState.parkedTurns
        turnResume <- one (TurnRegisters.turnResume . GameState.turn)
        -- CR 100.6a: a monotone tally, so the closed window's value is the newest --
        -- nextTimestamp's treatment. Nothing a CR 734.1 reversal undoes can reach it.
        subgamesThisMatch <- newest (MatchScope.subgamesThisMatch . GameState.match)
        -- CR 728.1 / 730.1a: the same, and the game the window was in.
        gamesThisMatch <- newest (MatchScope.gamesThisMatch . GameState.match)
        gameNumber <- one (MatchScope.gameNumber . GameState.match)
        limits <- one (MatchScope.limits . GameState.match)
        removals <- one (MatchScope.removals . GameState.match)
        -- What a subgame played in the window did to the match stands.
        losses <- newest (MatchScope.losses . GameState.match)
        banked <- newest (MatchScope.banked . GameState.match)
        decides <- one (MatchScope.decides . GameState.match)
        wonBy <- newest (MatchScope.wonBy . GameState.match)
        turnAnchor <- one (TurnRegisters.turnAnchor . GameState.turn)
        extraTurnUnderWay <- one (TurnRegisters.extraTurnUnderWay . GameState.turn)
        -- Written only between priority decisions, which no announcement spans.
        loopTrail <- one (TurnRegisters.loopTrail . GameState.turn)
        throwing <- one (Scratch.throwing . GameState.scratch)
        thrownBeside <- one (Scratch.thrownBeside . GameState.scratch)
        thrownFor <- one (Scratch.thrownFor . GameState.scratch)
        rerolling <- one (Scratch.rerolling . GameState.scratch)
        subgameLife <- one (Scratch.subgameLife . GameState.scratch)
        pendingShuffles <- one (Scratch.pendingShuffles . GameState.scratch)
        openSearches <- one (Scratch.openSearches . GameState.scratch)
        offeredTargets <- one (Scratch.offeredTargets . GameState.scratch)
        replacementAcquisitions <- mapOf (Scratch.replacementAcquisitions . GameState.scratch)
        substituting <- mapOf (Scratch.substituting . GameState.scratch)
        spentReplacements <- one (Scratch.spentReplacements . GameState.scratch)
        bracketsAroundReplacement <- one (Scratch.bracketsAroundReplacement . GameState.scratch)
        manaFrame <- one (Scratch.manaFrame . GameState.scratch)
        activating <- one (Scratch.activating . GameState.scratch)
        removing <- one (Scratch.removing . GameState.scratch)
        casting <- one (Scratch.casting . GameState.scratch)
        mustCast <- one (Scratch.mustCast . GameState.scratch)
        -- Written only once a reversal is over, which no announcement spans.
        undone <- one (Bookkeeping.undone . GameState.bookkeeping)
        pure
          GameState.MkGameState
            { GameState.match =
                MatchScope.MkMatchScope
                  { MatchScope.settings = settings,
                    MatchScope.subgamesThisMatch = subgamesThisMatch,
                    MatchScope.gamesThisMatch = gamesThisMatch,
                    MatchScope.gameNumber = gameNumber,
                    MatchScope.limits = limits,
                    MatchScope.removals = removals,
                    MatchScope.losses = losses,
                    MatchScope.banked = banked,
                    MatchScope.decides = decides,
                    MatchScope.wonBy = wonBy
                  },
              GameState.objects = objects,
              GameState.library = library,
              GameState.hand = hand,
              GameState.graveyard = graveyard,
              GameState.battlefield = battlefield,
              GameState.phasedOut = phasedOut,
              GameState.exile = exile,
              GameState.command = command,
              GameState.ante = ante,
              GameState.sideDecks = sideDecks,
              GameState.turn =
                TurnRegisters.MkTurnRegisters
                  { TurnRegisters.stack = stack,
                    TurnRegisters.stackedIn = stackedIn,
                    TurnRegisters.combat = combat,
                    TurnRegisters.events = events,
                    TurnRegisters.scannedThrough = scannedThrough,
                    TurnRegisters.stackCaused = stackCaused,
                    TurnRegisters.damageScannedThrough = damageScannedThrough,
                    TurnRegisters.activePlayer = activePlayer,
                    TurnRegisters.phase = phase,
                    TurnRegisters.remaining = remaining,
                    TurnRegisters.phasesReversed = phasesReversed,
                    TurnRegisters.priority = priority,
                    TurnRegisters.passed = passed,
                    TurnRegisters.turnNumber = turnNumber,
                    TurnRegisters.asTurnBegan = asTurnBegan,
                    TurnRegisters.endTurnSignal = endTurnSignal,
                    TurnRegisters.drawsThisTurn = drawsThisTurn,
                    TurnRegisters.couldAttackThisTurn = couldAttackThisTurn,
                    TurnRegisters.wouldCreateTokens = wouldCreateTokens,
                    TurnRegisters.wouldDraw = wouldDraw,
                    TurnRegisters.wayBehind = wayBehind,
                    -- CR 605.3b: the window's mana abilities never used the stack.
                    TurnRegisters.mostOnStack = TurnRegisters.mostOnStack (GameState.turn before),
                    TurnRegisters.activatedThisTurn = activatedThisTurn,
                    TurnRegisters.activationsThisTurn = activationsThisTurn,
                    TurnRegisters.castPermissionsUsedThisTurn = castPermissionsUsedThisTurn,
                    TurnRegisters.rollModifiersUsedThisTurn = rollModifiersUsedThisTurn,
                    TurnRegisters.freeCastsUsedThisTurn = freeCastsUsedThisTurn,
                    TurnRegisters.playsAsCopyUsedThisTurn = playsAsCopyUsedThisTurn,
                    TurnRegisters.instructionsTakenThisTurn = instructionsTakenThisTurn,
                    TurnRegisters.rollsThisTurn = rollsThisTurn,
                    TurnRegisters.notedThisTurn = notedThisTurn,
                    TurnRegisters.turnResume = turnResume,
                    TurnRegisters.turnAnchor = turnAnchor,
                    TurnRegisters.extraTurnUnderWay = extraTurnUnderWay,
                    TurnRegisters.loopTrail = loopTrail
                  },
              GameState.players = players,
              GameState.outsideObjects = outsideObjects,
              GameState.broughtIn = broughtIn,
              GameState.departedCards = departedCards,
              GameState.loanedCards = loanedCards,
              GameState.manaPool = manaPool,
              GameState.scratch =
                Scratch.MkScratch
                  { Scratch.enteringTogether = enteringTogether,
                    Scratch.arrivals = arrivals,
                    Scratch.owedDraws = owedDraws,
                    Scratch.payingOnResolution = payingOnResolution,
                    Scratch.causing = causing,
                    Scratch.rollCause = rollCause,
                    Scratch.payingFor = payingFor,
                    Scratch.removing = removing,
                    Scratch.contested = contested,
                    Scratch.ambientAmounts = ambientAmounts,
                    Scratch.enteringBeside = enteringBeside,
                    Scratch.enteringSubjects = enteringSubjects,
                    Scratch.enteringPutters = enteringPutters,
                    Scratch.putting = putting,
                    Scratch.merging = merging,
                    Scratch.enteringSpells = enteringSpells,
                    Scratch.enteredFrom = enteredFrom,
                    Scratch.enteringPending = enteringPending,
                    Scratch.enteringSince = enteringSince,
                    Scratch.deferredLots = deferredLots,
                    Scratch.heldUses = heldUses,
                    Scratch.refusedEntries = refusedEntries,
                    Scratch.enteringCounters = enteringCounters,
                    Scratch.copyExceptionCounters = copyExceptionCounters,
                    Scratch.owedLoyalty = owedLoyalty,
                    Scratch.keptFaceDown = keptFaceDown,
                    Scratch.announcedTops = announcedTops,
                    Scratch.actionTops = actionTops,
                    Scratch.loopPicks = loopPicks,
                    Scratch.choosingLoops = choosingLoops,
                    Scratch.loopPool = loopPool,
                    Scratch.throwing = throwing,
                    Scratch.thrownBeside = thrownBeside,
                    Scratch.thrownFor = thrownFor,
                    Scratch.rerolling = rerolling,
                    Scratch.subgameLife = subgameLife,
                    Scratch.pendingShuffles = pendingShuffles,
                    Scratch.openSearches = openSearches,
                    Scratch.offeredTargets = offeredTargets,
                    Scratch.activating = activating,
                    Scratch.casting = casting,
                    Scratch.mustCast = mustCast,
                    Scratch.replacementAcquisitions = replacementAcquisitions,
                    Scratch.substituting = substituting,
                    Scratch.spentReplacements = spentReplacements,
                    Scratch.bracketsAroundReplacement = bracketsAroundReplacement,
                    Scratch.manaFrame = manaFrame
                  },
              GameState.bookkeeping =
                Bookkeeping.MkBookkeeping
                  { Bookkeeping.nextObjectId = nextObjectId,
                    Bookkeeping.nextPrintingId = nextPrintingId,
                    Bookkeeping.nextTimestamp = nextTimestamp,
                    Bookkeeping.nextEventGroup = nextEventGroup,
                    Bookkeeping.eventGroupDepth = eventGroupDepth,
                    Bookkeeping.printings = printings,
                    Bookkeeping.printingIds = printingIds,
                    Bookkeeping.lookedUp = lookedUp,
                    Bookkeeping.referenceNames = referenceNames,
                    Bookkeeping.referenceCards = referenceCards,
                    Bookkeeping.sinceQuestion = sinceQuestion,
                    Bookkeeping.sinceChoice = sinceChoice,
                    Bookkeeping.repeatPicks = repeatPicks,
                    Bookkeeping.undone = undone,
                    Bookkeeping.drawnModes = drawnModes,
                    Bookkeeping.drawnTargets = drawnTargets,
                    Bookkeeping.fellShort = fellShort,
                    Bookkeeping.drawingFromBottom = drawingFromBottom,
                    Bookkeeping.loopGroups = loopGroups,
                    Bookkeeping.turnOrderReversedByStatic = turnOrderReversedByStatic,
                    Bookkeeping.librariesTurnedOver = librariesTurnedOver
                  },
              GameState.snapshots =
                Snapshots.MkSnapshots
                  { Snapshots.lastKnown = lastKnown,
                    Snapshots.departedHoldings = departedHoldings,
                    Snapshots.stackArchive = stackArchive,
                    Snapshots.battlefieldWhenTriggered = battlefieldWhenTriggered,
                    Snapshots.boardAfterEvent = boardAfterEvent,
                    Snapshots.boardBeforeEvent = boardBeforeEvent,
                    Snapshots.controlSample = controlSample,
                    Snapshots.boardAtControlSample = boardAtControlSample,
                    Snapshots.controlBarred = controlBarred,
                    Snapshots.heldBoards = heldBoards,
                    Snapshots.boardAsCast = boardAsCast,
                    Snapshots.enclosingEvent = enclosingEvent,
                    Snapshots.boardAsEntryBegan = boardAsEntryBegan,
                    Snapshots.unbegunRows = unbegunRows,
                    Snapshots.waitingPeriods = waitingPeriods,
                    Snapshots.handSights = handSights
                  },
              GameState.stored =
                StoredEffects.MkStoredEffects
                  { StoredEffects.continuousEffects = continuousEffects,
                    StoredEffects.copyEffects = copyEffects,
                    StoredEffects.replacements = replacements,
                    StoredEffects.playerEffects = playerEffects,
                    StoredEffects.blockRequirements = blockRequirements,
                    StoredEffects.attackRequirements = attackRequirements,
                    StoredEffects.objectProhibitions = objectProhibitions,
                    StoredEffects.attackProhibitions = attackProhibitions,
                    StoredEffects.evasions = evasions,
                    StoredEffects.ruleWaivers = ruleWaivers,
                    StoredEffects.ignoredAbilities = ignoredAbilities,
                    StoredEffects.laterPayments = laterPayments,
                    StoredEffects.copyCasts = copyCasts,
                    StoredEffects.delayedTriggers = delayedTriggers,
                    StoredEffects.pendingPreventionRiders = pendingPreventionRiders,
                    StoredEffects.pendingReplacementEffects = pendingReplacementEffects,
                    StoredEffects.pendingSkipEffects = pendingSkipEffects,
                    StoredEffects.pendingEntryEffects = pendingEntryEffects
                  },
              GameState.detachedBindings = detachedBindings,
              GameState.seating = seating,
              GameState.turnOrderReversed = turnOrderReversed,
              GameState.turnsBegun = turnsBegun,
              GameState.result = result,
              GameState.restartSignal = restartSignal,
              GameState.outsideCopies = outsideCopies,
              GameState.outsideFinds = outsideFinds,
              GameState.copyStandIns = copyStandIns,
              GameState.loopInvolvement = loopInvolvement,
              GameState.drewFromEmpty = drewFromEmpty,
              GameState.landsPlayed = landsPlayed,
              GameState.landPlaysGivenUp = landPlaysGivenUp,
              GameState.revealedTops = revealedTops,
              GameState.departedThisTurn = departedThisTurn,
              GameState.history =
                History.MkHistory
                  { History.triggeredThisGame = triggeredThisGame,
                    History.pastTurns = pastTurns,
                    History.expiredLastTurns = expiredLastTurns,
                    History.resolvedNames = resolvedNames,
                    History.endedGames = endedGames
                  },
              GameState.pendingControl = pendingControl,
              GameState.control = control,
              GameState.crowns = crowns,
              GameState.initiative = initiative,
              GameState.daytime = daytime,
              GameState.links =
                Links.MkLinks
                  { Links.movedUntil = movedUntil,
                    Links.haunting = haunting,
                    Links.encoded = encoded,
                    Links.hostedAt = hostedAt,
                    Links.phasedOutWith = phasedOutWith,
                    Links.exiledWith = exiledWith,
                    Links.enteredWith = enteredWith,
                    Links.counteredWith = counteredWith,
                    Links.exilePiles = exilePiles,
                    Links.exiledBeforeGame = exiledBeforeGame,
                    Links.notes = notes,
                    Links.notedCards = notedCards,
                    Links.namedCopyChoices = namedCopyChoices,
                    Links.cardsPlayed = cardsPlayed,
                    Links.damagePreventedBy = damagePreventedBy
                  },
              GameState.extraTurns = extraTurns,
              GameState.awaitingExtraTurns = awaitingExtraTurns,
              GameState.turnMarkers = turnMarkers,
              GameState.parkedTurns = parkedTurns
            }

-- An id the window deleted stays deleted whatever the announcement wrote to it:
-- CR 400.7 made the moved card a new object, and the announcement's write is to
-- one that no longer exists. The scenario
-- combat-cost/cr-508-1i-the-exerted-attacker-sacrificed-for-the-toll-reverses-the-attack
-- is the proof.
objectsWith :: (Ord k) => Map.Map k Object.Object -> Map.Map k Object.Object -> [Map.Map k Object.Object] -> Map.Map k Object.Object -> Maybe (Map.Map k Object.Object)
objectsWith before entry between =
  keysWith
    ( \key b e c -> case (b, e, c) of
        (Just held, Just opened, Just shut) -> fmap Just (objectWith held opened (Maybe.mapMaybe (Map.lookup key) between) shut)
        (Just _, Just _, Nothing) -> Just Nothing
        _ -> leaf b e c
    )
    before
    entry

-- A permanent both sides wrote keeps each side's own field: CR 508.1g exerts an
-- attacker, and the toll's window may tap that same creature for mana
-- (data/scenarios/combat-cost's "CR 734.1 the exert goes back with the
-- declaration and the Drum's tap stands").
--
-- `tapped` is a leaf the window's stretches are read for too: where both sides
-- changed it, the window's kept tap or untap came after the undone side's, so
-- the status is the window's last (CR 701.26), even where the window ended on
-- the value the undone side left. A kept write left changing nothing leaves the
-- log (`withoutIdleTaps`)
-- (combat-cost/cr-734-1-the-drum-whose-tap-pili-pala-untapped-is-offered-back).
--
-- Unprinted: a mana ability exerting an attacker exerted as it attacks, whose
-- `exertedBy` write equals the declaration's and so reads as no write.
-- Parun.CardSpec's "CR 734.1 no card writes an attack exert beside a mana
-- ability that exerts" keeps it out of card data.
--
-- A TOTAL record construction for `withoutAnnouncement`'s reason.
objectWith :: Object.Object -> Object.Object -> [Object.Object] -> Object.Object -> Maybe Object.Object
objectWith before entry between closed =
  let field :: (Eq a) => (Object.Object -> a) -> Maybe a
      field get = leaf (get before) (get entry) (get closed)
   in do
        owner <- field Object.owner
        identity <- field Object.identity
        enteredUnder <- field Object.enteredUnder
        source <- field Object.source
        zone <- field Object.zone
        tapped <-
          if Object.tapped before /= Object.tapped entry && Foldable.any ((/= Object.tapped entry) . Object.tapped) (between <> [closed])
            then Just (Object.tapped closed)
            else field Object.tapped
        facing <- field Object.facing
        flipped <- field Object.flipped
        exiledFaceDown <- field Object.exiledFaceDown
        exileLookers <- field Object.exileLookers
        exiledBy <- field Object.exiledBy
        revealed <- field Object.revealed
        exposed <- field Object.exposed
        damage <- field Object.damage
        damageBySource <- field Object.damageBySource
        sickness <- field Object.sickness
        controlClock <- field Object.controlClock
        bindings <- field Object.bindings
        counters <- tally (Object.counters before) (Object.counters entry) (Object.counters closed)
        counterTimestamps <- field Object.counterTimestamps
        attachedTo <- field Object.attachedTo
        chosenColors <- field (ObjectChoices.colors . Object.chosen)
        chosenColorless <- field (ObjectChoices.colorless . Object.chosen)
        chosenSubtype <- field (ObjectChoices.subtype . Object.chosen)
        chosenCardType <- field (ObjectChoices.cardType . Object.chosen)
        chosenNames <- field (ObjectChoices.names . Object.chosen)
        chosenPlayers <- field (ObjectChoices.players . Object.chosen)
        chosenNumber <- field (ObjectChoices.number . Object.chosen)
        chosenNumberBy <- field (ObjectChoices.numberBy . Object.chosen)
        chosenObjects <- field (ObjectChoices.objects . Object.chosen)
        chosenKeyword <- field (ObjectChoices.keyword . Object.chosen)
        chosenPrinted <- field (ObjectChoices.printed . Object.chosen)
        chosenCard <- field (ObjectChoices.card . Object.chosen)
        timestamp <- field Object.timestamp
        face <- field Object.face
        turnedOverAt <- field Object.turnedOverAt
        worldSince <- field Object.worldSince
        playPermissions <- field Object.playPermissions
        plotted <- field Object.plotted
        foretold <- field Object.foretold
        foretellCostReduction <- field Object.foretellCostReduction
        warped <- field Object.warped
        exiledCopy <- field Object.exiledCopy
        creator <- field Object.creator
        ringBearerFor <- field Object.ringBearerFor
        planarMarker <- field Object.planarMarker
        protector <- field Object.protector
        ventureRoom <- field Object.ventureRoom
        classLevel <- field Object.classLevel
        unlockedHalves <- field Object.unlockedHalves
        designations <- field Object.designations
        designationValues <- field Object.designationValues
        sides <- field Object.sides
        storedResults <- field Object.storedResults
        tracker <- field Object.tracker
        die <- field Object.die
        acquisition <- field Object.acquisition
        paidCosts <- field Object.paidCosts
        tributePaid <- field Object.tributePaid
        bestowed <- field Object.bestowed
        mutating <- field Object.mutating
        prototyped <- field Object.prototyped
        castPrepared <- field Object.castPrepared
        boughtBack <- field Object.boughtBack
        unannounced <- field Object.unannounced
        spliced <- field Object.spliced
        extraTurnsWithheldFrom <- field Object.extraTurnsWithheldFrom
        phyrexianLifePaid <- field Object.phyrexianLifePaid
        manaSpent <- field Object.manaSpent
        announcedX <- field Object.announcedX
        manaSpentOnX <- field Object.manaSpentOnX
        castFrom <- field Object.castFrom
        castFromPileOf <- field Object.castFromPileOf
        castBy <- field Object.castBy
        cardsOverCast <- field Object.cardsOverCast
        landPlayedBy <- field Object.landPlayedBy
        castUsing <- field Object.castUsing
        castInstance <- field Object.castInstance
        enteredUsing <- field Object.enteredUsing
        castGrants <- field Object.castGrants
        castCostChanges <- field Object.castCostChanges
        detainedUntil <- field Object.detainedUntil
        goadedBy <- field Object.goadedBy
        motivatedBy <- field Object.motivatedBy
        doesNotUntapFor <- field Object.doesNotUntapFor
        exertedBy <- field Object.exertedBy
        returnsDuringUntap <- field Object.returnsDuringUntap
        activatedOnce <- field Object.activatedOnce
        chosenModes <- field Object.chosenModes
        paired <- field Object.paired
        stickers <- field Object.stickers
        duplicate <- field Object.duplicate
        pure
          Object.MkObject
            { Object.owner = owner,
              Object.identity = identity,
              Object.enteredUnder = enteredUnder,
              Object.source = source,
              Object.zone = zone,
              Object.tapped = tapped,
              Object.facing = facing,
              Object.flipped = flipped,
              Object.exiledFaceDown = exiledFaceDown,
              Object.exileLookers = exileLookers,
              Object.exiledBy = exiledBy,
              Object.revealed = revealed,
              Object.exposed = exposed,
              Object.damage = damage,
              Object.damageBySource = damageBySource,
              Object.sickness = sickness,
              Object.controlClock = controlClock,
              Object.bindings = bindings,
              Object.counters = counters,
              Object.counterTimestamps = counterTimestamps,
              Object.attachedTo = attachedTo,
              Object.chosen =
                ObjectChoices.MkObjectChoices
                  { ObjectChoices.colors = chosenColors,
                    ObjectChoices.colorless = chosenColorless,
                    ObjectChoices.subtype = chosenSubtype,
                    ObjectChoices.cardType = chosenCardType,
                    ObjectChoices.names = chosenNames,
                    ObjectChoices.players = chosenPlayers,
                    ObjectChoices.number = chosenNumber,
                    ObjectChoices.numberBy = chosenNumberBy,
                    ObjectChoices.objects = chosenObjects,
                    ObjectChoices.keyword = chosenKeyword,
                    ObjectChoices.printed = chosenPrinted,
                    ObjectChoices.card = chosenCard
                  },
              Object.timestamp = timestamp,
              Object.face = face,
              Object.turnedOverAt = turnedOverAt,
              Object.worldSince = worldSince,
              Object.playPermissions = playPermissions,
              Object.plotted = plotted,
              Object.foretold = foretold,
              Object.foretellCostReduction = foretellCostReduction,
              Object.warped = warped,
              Object.exiledCopy = exiledCopy,
              Object.creator = creator,
              Object.ringBearerFor = ringBearerFor,
              Object.planarMarker = planarMarker,
              Object.protector = protector,
              Object.ventureRoom = ventureRoom,
              Object.classLevel = classLevel,
              Object.unlockedHalves = unlockedHalves,
              Object.designations = designations,
              Object.designationValues = designationValues,
              Object.sides = sides,
              Object.storedResults = storedResults,
              Object.tracker = tracker,
              Object.die = die,
              Object.acquisition = acquisition,
              Object.paidCosts = paidCosts,
              Object.tributePaid = tributePaid,
              Object.bestowed = bestowed,
              Object.mutating = mutating,
              Object.prototyped = prototyped,
              Object.castPrepared = castPrepared,
              Object.boughtBack = boughtBack,
              Object.unannounced = unannounced,
              Object.spliced = spliced,
              Object.extraTurnsWithheldFrom = extraTurnsWithheldFrom,
              Object.phyrexianLifePaid = phyrexianLifePaid,
              Object.manaSpent = manaSpent,
              Object.announcedX = announcedX,
              Object.manaSpentOnX = manaSpentOnX,
              Object.castFrom = castFrom,
              Object.castFromPileOf = castFromPileOf,
              Object.castBy = castBy,
              Object.cardsOverCast = cardsOverCast,
              Object.landPlayedBy = landPlayedBy,
              Object.castUsing = castUsing,
              Object.castInstance = castInstance,
              Object.enteredUsing = enteredUsing,
              Object.castGrants = castGrants,
              Object.castCostChanges = castCostChanges,
              Object.detainedUntil = detainedUntil,
              Object.goadedBy = goadedBy,
              Object.motivatedBy = motivatedBy,
              Object.doesNotUntapFor = doesNotUntapFor,
              Object.exertedBy = exertedBy,
              Object.returnsDuringUntap = returnsDuringUntap,
              Object.activatedOnce = activatedOnce,
              Object.chosenModes = chosenModes,
              Object.paired = paired,
              Object.stickers = stickers,
              Object.duplicate = duplicate
            }

-- A map is compared per key and a set per member, so two sides that each removed
-- a different creature from combat (CR 506.4) keep each other's removal. The
-- reversed side's creature is attacking again, its removal not having happened
-- (CR 734.1). Every writer of a field adds or deletes keys or members, none a
-- count, so no field sums
-- (cost/cr-734-1-two-altar-sacrifices-of-attackers-are-offered-back-one-at-a-time).
--
-- A TOTAL record construction for `withoutAnnouncement`'s reason.
combatWith :: Combat.Combat -> Combat.Combat -> Combat.Combat -> Maybe Combat.Combat
combatWith before entry closed =
  let field :: (Eq a) => (Combat.Combat -> a) -> Maybe a
      field get = leaf (get before) (get entry) (get closed)
      keyed :: (Ord k, Eq v) => (Combat.Combat -> Map.Map k v) -> Maybe (Map.Map k v)
      keyed get = mapWith leaf (get before) (get entry) (get closed)
      set :: (Ord a) => (Combat.Combat -> Set.Set a) -> Maybe (Set.Set a)
      set get = members (get before) (get entry) (get closed)
   in do
        attackers <- keyed Combat.attackers
        blockers <- mapWith members (Combat.blockers before) (Combat.blockers entry) (Combat.blockers closed)
        struckFirst <- field Combat.struckFirst
        struckRegular <- field Combat.struckRegular
        joinedUnder <- keyed Combat.joinedUnder
        attackedUnder <- keyed Combat.attackedUnder
        attackedControlledBy <- keyed Combat.attackedControlledBy
        attackedProtectedBy <- keyed Combat.attackedProtectedBy
        attacked <- set Combat.attacked
        declaredAttacked <- set Combat.declaredAttacked
        declaredAttackedBy <- mapWith members (Combat.declaredAttackedBy before) (Combat.declaredAttackedBy entry) (Combat.declaredAttackedBy closed)
        declaredAttackedThisStep <- set Combat.declaredAttackedThisStep
        declaredAttackers <- set Combat.declaredAttackers
        declaredBlockers <- set Combat.declaredBlockers
        hadToAttack <- set Combat.hadToAttack
        blockersDeclared <- field Combat.blockersDeclared
        attackingNothing <- set Combat.attackingNothing
        blockingNothing <- set Combat.blockingNothing
        removedDefending <- keyed Combat.removedDefending
        defenders <- field Combat.defenders
        barred <- field Combat.barred
        bands <- field Combat.bands
        pileBlocks <- field Combat.pileBlocks
        blockedBy <- mapWith members (Combat.blockedBy before) (Combat.blockedBy entry) (Combat.blockedBy closed)
        pure
          Combat.MkCombat
            { Combat.attackers = attackers,
              Combat.blockers = blockers,
              Combat.struckFirst = struckFirst,
              Combat.struckRegular = struckRegular,
              Combat.joinedUnder = joinedUnder,
              Combat.attackedUnder = attackedUnder,
              Combat.attackedControlledBy = attackedControlledBy,
              Combat.attackedProtectedBy = attackedProtectedBy,
              Combat.attacked = attacked,
              Combat.declaredAttacked = declaredAttacked,
              Combat.declaredAttackedBy = declaredAttackedBy,
              Combat.declaredAttackedThisStep = declaredAttackedThisStep,
              Combat.declaredAttackers = declaredAttackers,
              Combat.declaredBlockers = declaredBlockers,
              Combat.hadToAttack = hadToAttack,
              Combat.blockersDeclared = blockersDeclared,
              Combat.attackingNothing = attackingNothing,
              Combat.blockingNothing = blockingNothing,
              Combat.removedDefending = removedDefending,
              Combat.defenders = defenders,
              Combat.barred = barred,
              Combat.bands = bands,
              Combat.pileBlocks = pileBlocks,
              Combat.blockedBy = blockedBy
            }

-- CR 734.1: a counter change the window kept, its counts moved by what the
-- undone side changed, so the log still accounts for `tally`'s board (CR 122.1,
-- Parun.Engine.Ledger.counting). The kept segment is the log past `before`'s
-- length, every event of which the window wrote after `entry`. Nothing where a
-- count would go below zero.
rebaseCounters :: GameState.GameState -> GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent -> Maybe (Seq.Seq LoggedEvent.LoggedEvent)
rebaseCounters before entry logged =
  let (earlier, kept) = Seq.splitAt (Seq.length (TurnRegisters.events (GameState.turn before))) logged
      countOf gs oid kind = toInteger . Map.findWithDefault 0 kind . Object.counters <$> Map.lookup oid (GameState.objects gs)
      shift oid kind = Maybe.fromMaybe 0 ((-) <$> countOf before oid kind <*> countOf entry oid kind)
      moved oid kind from to = (,) <$> Integer.toNatural (toInteger from + shift oid kind) <*> Integer.toNatural (toInteger to + shift oid kind)
      rebase row = case LoggedEvent.event row of
        GameEvent.CountersPut placed -> do
          (from, to) <- moved (CountersPlaced.object placed) (CountersPlaced.kind placed) (CountersPlaced.before placed) (CountersPlaced.after placed)
          pure row {LoggedEvent.event = GameEvent.CountersPut placed {CountersPlaced.before = from, CountersPlaced.after = to}}
        GameEvent.CountersRemoved change -> do
          (from, to) <- moved (CounterChange.object change) (CounterChange.kind change) (CounterChange.before change) (CounterChange.after change)
          pure row {LoggedEvent.event = GameEvent.CountersRemoved change {CounterChange.before = from, CounterChange.after = to}}
        _ -> Just row
   in (earlier <>) <$> traverse rebase kept

-- A life total and a counter count both sides changed are each the sum of their
-- two changes. Every other field is still one leaf.
playerWith :: Player.Player -> Player.Player -> Player.Player -> Maybe Player.Player
playerWith before entry closed = case leaf before entry closed of
  Just player -> Just player
  Nothing -> do
    let bare player = player {Player.life = 0, Player.counters = Map.empty}
    player <- leaf (bare before) (bare entry) (bare closed)
    counters <- tally (Player.counters before) (Player.counters entry) (Player.counters closed)
    pure player {Player.life = Player.life closed + Player.life before - Player.life entry, Player.counters = counters}

-- A count both sides changed is the sum of their two changes, absent meaning
-- zero. Nothing where the sum would go below zero.
tally :: (Ord k) => Map.Map k Natural.Natural -> Map.Map k Natural.Natural -> Map.Map k Natural.Natural -> Maybe (Map.Map k Natural.Natural)
tally before entry closed = case leaf before entry closed of
  Just counts -> Just counts
  Nothing ->
    let count key = toInteger . Map.findWithDefault 0 key
        at key = case leaf (Map.lookup key before) (Map.lookup key entry) (Map.lookup key closed) of
          Just value -> Just (key, value)
          Nothing -> fmap (\summed -> (key, if summed == 0 then Nothing else Just summed)) (Integer.toNatural (count key closed + count key before - count key entry))
        keys = Set.unions [Map.keysSet before, Map.keysSet entry, Map.keysSet closed]
     in fmap (Map.fromList . Maybe.mapMaybe (\(key, value) -> fmap ((,) key) value)) (traverse at (Set.toList keys))

-- An absent inner map is an empty one, so that an object's first activation and
-- a later one add up too. An emptied inner map goes.
nestedTally :: (Ord k, Ord j) => Map.Map k (Map.Map j Natural.Natural) -> Map.Map k (Map.Map j Natural.Natural) -> Map.Map k (Map.Map j Natural.Natural) -> Maybe (Map.Map k (Map.Map j Natural.Natural))
nestedTally before entry closed =
  let at key =
        let get = Map.lookup key
            held = Maybe.fromMaybe Map.empty . get
         in case leaf (get before) (get entry) (get closed) of
              Just value -> Just (key, value)
              Nothing -> fmap (\counts -> (key, if Map.null counts then Nothing else Just counts)) (tally (held before) (held entry) (held closed))
      keys = Set.unions [Map.keysSet before, Map.keysSet entry, Map.keysSet closed]
   in fmap (Map.fromList . Maybe.mapMaybe (\(key, value) -> fmap ((,) key) value)) (traverse at (Set.toList keys))

-- CR 106.4's pools, each read as a multiset of units where `leaf` finds both
-- sides wrote it: what the undone side added comes out of `closed` and what it
-- spent goes back. Nothing where an added unit is no longer there. Whose mana
-- paid for what is CR 734.1's "unless" clause, which a pool cannot tell and
-- Parun.Engine.Cost.reverseIllegal checks before this is asked.
--
-- An absent pool is an empty one, so a key goes through `leaf` whole first.
pools :: (Ord k) => Map.Map k Mana.Mana -> Map.Map k Mana.Mana -> Map.Map k Mana.Mana -> Maybe (Map.Map k Mana.Mana)
pools before entry closed =
  let at key =
        let get = Map.lookup key
            held = Mana.unwrap . Maybe.fromMaybe (Mana.MkMana []) . get
         in case leaf (get before) (get entry) (get closed) of
              Just value -> Just (key, value)
              Nothing -> fmap (\units -> (key, Just (Mana.MkMana units))) (pooled (held before) (held entry) (held closed))
      keys = Set.unions [Map.keysSet before, Map.keysSet entry, Map.keysSet closed]
   in fmap (Map.fromList . Maybe.mapMaybe (\(key, value) -> fmap ((,) key) value)) (traverse at (Set.toList keys))

pooled :: (Eq a) => [a] -> [a] -> [a] -> Maybe [a]
pooled before entry closed =
  let without xs y = case break (== y) xs of
        (above, _ : below) -> Just (above <> below)
        (_, []) -> Nothing
   in fmap (<> (before \\ entry)) (Foldable.foldlM without closed (entry \\ before))

-- The rule every leaf takes. Whichever side did not write it loses: the
-- announcement's write is undone, and the window's stands. Where both wrote it
-- to one value the answer is that value either way, and where they disagree
-- there is nothing to answer.
leaf :: (Eq a) => a -> a -> a -> Maybe a
leaf before entry closed
  | before == entry = Just closed
  | entry == closed = Just before
  | before == closed = Just before
  | otherwise = Nothing

-- A library as `withoutAnnouncement` leaves it: `closed`'s order with the
-- announcement's move undone. Kept apart from `elements`, whose order is
-- `before`'s: that would put back a shuffle the window performed.
libraryOrder :: (Eq a) => [a] -> [a] -> [a] -> [a]
libraryOrder before entry closed =
  let stayed = filter (\x -> Foldable.elem x before || Foldable.notElem x entry) closed
      taken = fmap (\(i, x) -> (i, x)) (filter (\(_, x) -> Foldable.notElem x entry && Foldable.notElem x closed) (zip [0 :: Int ..] before))
   in putBackAt stayed taken

-- A library the WHOLE action is reversed over, CR 734.1's last sentence still
-- standing: `since`'s order, less what it gained, with what it lost back at the
-- index `snapshot` gave it.
restoredOrder :: (Eq a) => [a] -> [a] -> [a]
restoredOrder snapshot since =
  putBackAt (filter (\y -> Foldable.elem y snapshot) since) (filter (\(_, x) -> Foldable.notElem x since) (zip [0 :: Int ..] snapshot))

-- In ascending order of index, so each card lands at its own.
putBackAt :: [a] -> [(Int, a)] -> [a]
putBackAt = Foldable.foldl' (\held (i, x) -> let (above, below) = splitAt i held in above <> (x : below))

-- A missing key is a value of its own, so that an inserted key and a deleted one
-- take the same rule as a changed one. `combine` is the rule for a key all three
-- hold.
mapWith :: (Ord k, Eq v) => (v -> v -> v -> Maybe v) -> Map.Map k v -> Map.Map k v -> Map.Map k v -> Maybe (Map.Map k v)
mapWith combine = keysWith $ \_ b e c -> case (b, e, c) of
  (Just held, Just opened, Just shut) -> fmap Just (combine held opened shut)
  _ -> leaf b e c

-- `mapWith` with a missing key read as `empty`, as a zone's map gains a player's
-- key only with their first card there. A key `before` lacked is dropped where
-- the answer is `empty`.
absentAs :: (Ord k, Eq v) => v -> (v -> v -> v -> Maybe v) -> Map.Map k v -> Map.Map k v -> Map.Map k v -> Maybe (Map.Map k v)
absentAs empty combine before =
  let at key b e c =
        let value = combine (Maybe.fromMaybe empty b) (Maybe.fromMaybe empty e) (Maybe.fromMaybe empty c)
         in fmap (\v -> if v == empty && not (Map.member key before) then Nothing else Just v) value
   in keysWith at before

-- A missing value is Nothing, and Nothing from `at` drops the key.
keysWith :: (Ord k) => (k -> Maybe v -> Maybe v -> Maybe v -> Maybe (Maybe v)) -> Map.Map k v -> Map.Map k v -> Map.Map k v -> Maybe (Map.Map k v)
keysWith at before entry closed =
  let atKey key = fmap ((,) key) (at key (Map.lookup key before) (Map.lookup key entry) (Map.lookup key closed))
      keys = Set.unions [Map.keysSet before, Map.keysSet entry, Map.keysSet closed]
      held (key, value) = fmap ((,) key) value
   in fmap (Map.fromList . Maybe.mapMaybe held) (traverse atKey (Set.toList keys))

members :: (Ord a) => Set.Set a -> Set.Set a -> Set.Set a -> Maybe (Set.Set a)
members before entry closed =
  let at x = fmap ((,) x) (leaf (Set.member x before) (Set.member x entry) (Set.member x closed))
   in fmap (Set.fromList . fmap fst . filter snd) (traverse at (Set.toList (Set.unions [before, entry, closed])))

-- ORDER makes this total: what stays is everything `before` held that the window
-- did not take away, then everything the window added.
elements :: (Eq a) => [a] -> [a] -> [a] -> [a]
elements before entry closed =
  filter (\x -> Foldable.elem x closed || Foldable.notElem x entry) before
    <> filter (\x -> Foldable.notElem x before && Foldable.notElem x entry) closed
