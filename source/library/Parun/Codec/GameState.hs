{-# LANGUAGE Safe #-}

-- | A game in progress, on the wire (#126).
module Parun.Codec.GameState where

import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Codec.AbilityTriggered as AbilityTriggered
import qualified Parun.Codec.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Codec.Acquisition as Acquisition
import qualified Parun.Codec.ActiveAttackProhibition as ActiveAttackProhibition
import qualified Parun.Codec.ActiveAttackRequirement as ActiveAttackRequirement
import qualified Parun.Codec.ActiveBlockRequirement as ActiveBlockRequirement
import qualified Parun.Codec.ActiveCopy as ActiveCopy
import qualified Parun.Codec.ActiveCopyCast as ActiveCopyCast
import qualified Parun.Codec.ActiveEvasion as ActiveEvasion
import qualified Parun.Codec.ActiveLaterPayment as ActiveLaterPayment
import qualified Parun.Codec.ActiveObjectProhibition as ActiveObjectProhibition
import qualified Parun.Codec.ActivePlayerEffect as ActivePlayerEffect
import qualified Parun.Codec.ActiveReplacement as ActiveReplacement
import qualified Parun.Codec.ActiveRuleWaiver as ActiveRuleWaiver
import qualified Parun.Codec.Arrival as Arrival
import qualified Parun.Codec.BattlefieldCandidate as BattlefieldCandidate
import qualified Parun.Codec.Binding as Binding
import qualified Parun.Codec.CandidateId as CandidateId
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.Cause as Cause
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.ContinuousEffect as ContinuousEffect
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.CounterLink as CounterLink
import qualified Parun.Codec.Crown as Crown
import qualified Parun.Codec.Daytime as Daytime
import qualified Parun.Codec.DeferredLot as DeferredLot
import qualified Parun.Codec.DelayedTrigger as DelayedTrigger
import qualified Parun.Codec.EnclosingEvent as EnclosingEvent
import qualified Parun.Codec.EndedGame as EndedGame
import qualified Parun.Codec.EnteringTogether as EnteringTogether
import qualified Parun.Codec.EntryLink as EntryLink
import qualified Parun.Codec.EntryOrigin as EntryOrigin
import qualified Parun.Codec.EventGroup as EventGroup
import qualified Parun.Codec.ExileLink as ExileLink
import qualified Parun.Codec.ExtraTurn as ExtraTurn
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.FloatingCandidate as FloatingCandidate
import qualified Parun.Codec.GameSettings as GameSettings
import qualified Parun.Codec.HandSight as HandSight
import qualified Parun.Codec.HeldBoard as HeldBoard
import qualified Parun.Codec.IgnoredAbility as IgnoredAbility
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.LastKnown as LastKnown
import qualified Parun.Codec.Limits as Limits
import qualified Parun.Codec.LoopPick as LoopPick
import qualified Parun.Codec.LoopPool as LoopPool
import qualified Parun.Codec.LoopTally as LoopTally
import qualified Parun.Codec.Mana as Mana
import qualified Parun.Codec.Noted as Noted
import qualified Parun.Codec.Object as Object
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.OpenSearch as OpenSearch
import qualified Parun.Codec.OutsideCard as OutsideCard
import qualified Parun.Codec.OutsideObject as OutsideObject
import qualified Parun.Codec.OwedDraw as OwedDraw
import qualified Parun.Codec.PastTurn as PastTurn
import qualified Parun.Codec.PendingEntryEffect as PendingEntryEffect
import qualified Parun.Codec.PendingReplacementEffect as PendingReplacementEffect
import qualified Parun.Codec.PendingSkipEffect as PendingSkipEffect
import qualified Parun.Codec.PhasedOut as PhasedOut
import qualified Parun.Codec.Player as Player
import qualified Parun.Codec.PlayerControl as PlayerControl
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.Prevention as Prevention
import qualified Parun.Codec.Printing as Printing
import qualified Parun.Codec.PrintingId as PrintingId
import qualified Parun.Codec.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Codec.Recipient as Recipient
import qualified Parun.Codec.Removal as Removal
import qualified Parun.Codec.RepeatPicks as RepeatPicks
import qualified Parun.Codec.RestartSignal as RestartSignal
import qualified Parun.Codec.Result as Result
import qualified Parun.Codec.ReturnWatch as ReturnWatch
import qualified Parun.Codec.SideDeck as SideDeck
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.ThrowResult as ThrowResult
import qualified Parun.Codec.ThrownBeside as ThrownBeside
import qualified Parun.Codec.Timestamp as Timestamp
import qualified Parun.Codec.TurnMarker as TurnMarker
import qualified Parun.Codec.TurnRegisters as TurnRegisters
import qualified Parun.Codec.Undoing as Undoing
import qualified Parun.Codec.WaitingPeriod as WaitingPeriod
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.History as History
import qualified Parun.Types.KnownPrintings as KnownPrintings
import qualified Parun.Types.Limits as Limits.Type
import qualified Parun.Types.LoopTally as LoopTally.Type
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Printing as Printing.Type
import qualified Parun.Types.PrintingId as PrintingId.Type
import qualified Parun.Types.RestartSignal as RestartSignal.Type
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SlotName as SlotName.Type
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TurnKind as TurnKind

-- | Every field but one, in the record's own order.
--
-- The fields of GameState's groups -- `match`, `stored`, `bookkeeping`,
-- `snapshots`, `scratch` and `history` -- are written FLAT, each under its own
-- key at the place it held before the grouping, rather than nested under a key
-- of the group's: the grouping is the engine's, for Parun.Engine.Stored, the CR
-- 603.12 comparison and Parun.Engine.Setup's restart and subgame, and the wire
-- has no reader of it.
--
-- 'Fields.required' is kept for the fields no game can be missing -- `settings`,
-- `objects`, `players`, `seating`, `turn` -- and for the counters and clocks
-- whose zero is a position rather than an absence: `nextEventGroup`,
-- `nextObjectId`, `nextPrintingId` and `nextTimestamp`.
-- Parun.Codec.TurnRegisters keeps the same split for `turn`'s own fields.
--
-- Everything else is 'Fields.defaulted', which omits a field equal to its
-- default and reads an absence back as that same value, so the round trip is
-- unchanged and a state that has done nothing writes almost nothing. The trap
-- it introduces is that a mistyped key now decodes as the default instead of
-- failing as a missing one; rejecting unknown keys is not the fix, since
-- 'Parun.JsonCodec.Arm.armObject' already declines @additionalProperties@ for
-- forward compatibility.
--
-- The resolver goes to `printings` and nowhere else: Parun.Codec.Printing's
-- 'Printing.reference' writes a card's NAME where the resolver reproduces it and
-- the whole record where none can. It is the caller's, because the registry
-- layer sits above the codec layer and a decoder cannot reach one.
--
-- Bookkeeping.printingIds is NOT written. It is `printings` read backwards, which
-- Parun.Types.GameState says at the field itself, so writing it would put the
-- same table on the wire twice and let the two disagree -- a document whose two
-- halves contradict each other has no meaning this decoder could pick. It is
-- rebuilt by `invert` below instead.
--
-- Its key is also a whole Printing, so it could not be an object key at all: it
-- would need an array of key/value pairs, duplicating every printing's entire
-- record a second time. That is the size argument, and it is the lesser one.
codec :: (CardName.Type.CardName -> Maybe Card.Type.Card) -> Codec.Codec GameState.GameState
codec resolve =
  Fields.object $
    ( \settings objects library hand graveyard battlefield phasedOut exile command ante sideDecks turn players outsideObjects broughtIn departedCards manaPool nextEventGroup eventGroupDepth enteringTogether arrivals owedDraws payingOnResolution causing payingFor lastKnown departedHoldings stackArchive battlefieldWhenTriggered boardAfterEvent boardBeforeEvent controlSample controlBarred boardAtControlSample heldBoards boardAsCast enclosingEvent boardAsEntryBegan unbegunRows waitingPeriods handSights delayedTriggers continuousEffects copyEffects replacements laterPayments copyCasts pendingPreventionRiders pendingReplacementEffects pendingSkipEffects contested ambientAmounts detachedBindings pendingEntryEffects enteringBeside enteringSubjects enteringSpells enteredFrom enteringPutters putting enteringPending enteringSince deferredLots heldUses refusedEntries enteringCounters copyExceptionCounters playerEffects blockRequirements attackRequirements objectProhibitions attackProhibitions evasions ruleWaivers ignoredAbilities seating turnOrderReversed turnsBegun result restartSignal nextObjectId printings lookedUp referenceNames referenceCards outsideCopies outsideFinds copyStandIns namedCopyChoices notedCards notes nextPrintingId nextTimestamp sinceQuestion sinceChoice loopInvolvement drewFromEmpty fellShort loopGroups turnOrderReversedByStatic landsPlayed cardsPlayed keptFaceDown announcedTops actionTops loopPicks choosingLoops loopPool repeatPicks revealedTops departedThisTurn triggeredThisGame pendingControl control crowns initiative daytime pastTurns damagePreventedBy expiredLastTurns resolvedNames endedGames movedUntil haunting encoded exiledWith enteredWith counteredWith exilePiles exiledBeforeGame extraTurns awaitingExtraTurns turnMarkers parkedTurns subgamesThisMatch gamesThisMatch gameNumber limits throwing rethrowRequested thrownBeside thrownFor rerolling pendingShuffles openSearches removing activating casting mustCast replacementAcquisitions substituting spentReplacements bracketsAroundReplacement undone ->
        GameState.MkGameState
          { GameState.match =
              MatchScope.MkMatchScope
                { MatchScope.settings = settings,
                  MatchScope.subgamesThisMatch = subgamesThisMatch,
                  MatchScope.gamesThisMatch = gamesThisMatch,
                  MatchScope.gameNumber = gameNumber,
                  MatchScope.limits = limits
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
            GameState.turn = turn,
            GameState.players = players,
            GameState.outsideObjects = outsideObjects,
            GameState.broughtIn = broughtIn,
            GameState.departedCards = departedCards,
            GameState.manaPool = manaPool,
            GameState.scratch =
              Scratch.MkScratch
                { Scratch.enteringTogether = enteringTogether,
                  Scratch.arrivals = arrivals,
                  Scratch.owedDraws = owedDraws,
                  Scratch.payingOnResolution = payingOnResolution,
                  Scratch.causing = causing,
                  Scratch.payingFor = payingFor,
                  Scratch.removing = removing,
                  Scratch.contested = contested,
                  Scratch.ambientAmounts = ambientAmounts,
                  Scratch.enteringBeside = enteringBeside,
                  Scratch.enteringSubjects = enteringSubjects,
                  Scratch.enteringPutters = enteringPutters,
                  Scratch.putting = putting,
                  Scratch.enteringSpells = enteringSpells,
                  Scratch.enteredFrom = enteredFrom,
                  Scratch.enteringPending = enteringPending,
                  Scratch.enteringSince = enteringSince,
                  Scratch.deferredLots = deferredLots,
                  Scratch.heldUses = heldUses,
                  Scratch.refusedEntries = refusedEntries,
                  Scratch.enteringCounters = enteringCounters,
                  Scratch.copyExceptionCounters = copyExceptionCounters,
                  Scratch.keptFaceDown = keptFaceDown,
                  Scratch.announcedTops = announcedTops,
                  Scratch.actionTops = actionTops,
                  Scratch.loopPicks = loopPicks,
                  Scratch.choosingLoops = choosingLoops,
                  Scratch.loopPool = loopPool,
                  Scratch.throwing = throwing,
                  Scratch.rethrowRequested = rethrowRequested,
                  Scratch.thrownBeside = thrownBeside,
                  Scratch.thrownFor = thrownFor,
                  Scratch.rerolling = rerolling,
                  Scratch.pendingShuffles = pendingShuffles,
                  Scratch.openSearches = openSearches,
                  Scratch.activating = activating,
                  Scratch.casting = casting,
                  Scratch.mustCast = mustCast,
                  Scratch.replacementAcquisitions = replacementAcquisitions,
                  Scratch.substituting = substituting,
                  Scratch.spentReplacements = spentReplacements,
                  Scratch.bracketsAroundReplacement = bracketsAroundReplacement
                },
            GameState.bookkeeping =
              Bookkeeping.MkBookkeeping
                { Bookkeeping.nextObjectId = nextObjectId,
                  Bookkeeping.nextPrintingId = nextPrintingId,
                  Bookkeeping.nextTimestamp = nextTimestamp,
                  Bookkeeping.nextEventGroup = nextEventGroup,
                  Bookkeeping.eventGroupDepth = eventGroupDepth,
                  Bookkeeping.printings = KnownPrintings.fromMap printings,
                  -- Derived rather than written: see the note above.
                  Bookkeeping.printingIds = invert printings,
                  Bookkeeping.lookedUp = lookedUp,
                  Bookkeeping.referenceNames = referenceNames,
                  Bookkeeping.referenceCards = referenceCards,
                  Bookkeeping.sinceQuestion = sinceQuestion,
                  Bookkeeping.sinceChoice = sinceChoice,
                  Bookkeeping.repeatPicks = repeatPicks,
                  Bookkeeping.undone = undone,
                  Bookkeeping.fellShort = fellShort,
                  Bookkeeping.loopGroups = loopGroups,
                  Bookkeeping.turnOrderReversedByStatic = turnOrderReversedByStatic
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
            GameState.namedCopyChoices = namedCopyChoices,
            GameState.notedCards = notedCards,
            GameState.notes = notes,
            GameState.loopInvolvement = loopInvolvement,
            GameState.drewFromEmpty = drewFromEmpty,
            GameState.landsPlayed = landsPlayed,
            GameState.cardsPlayed = cardsPlayed,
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
            GameState.damagePreventedBy = damagePreventedBy,
            GameState.movedUntil = movedUntil,
            GameState.haunting = haunting,
            GameState.encoded = encoded,
            GameState.exiledWith = exiledWith,
            GameState.enteredWith = enteredWith,
            GameState.counteredWith = counteredWith,
            GameState.exilePiles = exilePiles,
            GameState.exiledBeforeGame = exiledBeforeGame,
            GameState.extraTurns = extraTurns,
            GameState.awaitingExtraTurns = awaitingExtraTurns,
            GameState.turnMarkers = turnMarkers,
            GameState.parkedTurns = parkedTurns
          }
    )
      <$> Fields.required "settings" GameSettings.codec (MatchScope.settings . GameState.match)
      <*> Fields.required "objects" (Common.naturalMap ObjectId.codec Object.codec) GameState.objects
      <*> Fields.defaulted "library" Map.empty (Common.naturalMap PlayerId.codec (Common.seq ObjectId.codec)) GameState.library
      <*> Fields.defaulted "hand" Map.empty (Common.naturalMap PlayerId.codec (Common.seq ObjectId.codec)) GameState.hand
      <*> Fields.defaulted "graveyard" Map.empty (Common.naturalMap PlayerId.codec (Common.seq ObjectId.codec)) GameState.graveyard
      <*> Fields.defaulted "battlefield" Set.empty (Common.set ObjectId.codec) GameState.battlefield
      <*> Fields.defaulted "phasedOut" Map.empty (Common.naturalMap ObjectId.codec PhasedOut.codec) GameState.phasedOut
      <*> Fields.defaulted "exile" Set.empty (Common.set ObjectId.codec) GameState.exile
      <*> Fields.defaulted "command" Set.empty (Common.set ObjectId.codec) GameState.command
      <*> Fields.defaulted "ante" Set.empty (Common.set ObjectId.codec) GameState.ante
      <*> Fields.defaulted "sideDecks" Map.empty (Common.keyedList (Common.keyValue SideDeck.codec (Common.naturalMap PlayerId.codec (Common.seq ObjectId.codec)))) GameState.sideDecks
      <*> Fields.required "turn" TurnRegisters.codec GameState.turn
      <*> Fields.required "players" (Common.naturalMap PlayerId.codec Player.codec) GameState.players
      <*> Fields.defaulted "outsideObjects" Map.empty (Common.naturalMap ObjectId.codec OutsideObject.codec) GameState.outsideObjects
      <*> Fields.defaulted "broughtIn" Seq.empty (Common.seq ObjectId.codec) GameState.broughtIn
      <*> Fields.defaulted "departedCards" Map.empty (Common.naturalMap ObjectId.codec Object.codec) GameState.departedCards
      <*> Fields.defaulted "manaPool" Map.empty (Common.naturalMap PlayerId.codec Mana.codec) GameState.manaPool
      <*> Fields.required "nextEventGroup" EventGroup.codec (Bookkeeping.nextEventGroup . GameState.bookkeeping)
      <*> Fields.defaulted "eventGroupDepth" 0 Common.natural (Bookkeeping.eventGroupDepth . GameState.bookkeeping)
      <*> Fields.defaulted "enteringTogether" Nothing (Common.maybe EnteringTogether.codec) (Scratch.enteringTogether . GameState.scratch)
      <*> Fields.defaulted "arrivals" Nothing (Common.maybe (Common.seq Arrival.codec)) (Scratch.arrivals . GameState.scratch)
      <*> Fields.defaulted "owedDraws" Nothing (Common.maybe (Common.seq OwedDraw.codec)) (Scratch.owedDraws . GameState.scratch)
      <*> Fields.defaulted "payingOnResolution" False Common.boolean (Scratch.payingOnResolution . GameState.scratch)
      <*> Fields.defaulted "causing" Nothing (Common.maybe Cause.codec) (Scratch.causing . GameState.scratch)
      <*> Fields.defaulted "payingFor" Nothing (Common.maybe Cause.codec) (Scratch.payingFor . GameState.scratch)
      <*> Fields.defaulted "lastKnown" Map.empty (Common.naturalMap ObjectId.codec LastKnown.codec) (Snapshots.lastKnown . GameState.snapshots)
      <*> Fields.defaulted "departedHoldings" Map.empty (Common.naturalMap PlayerId.codec (Common.naturalMap ObjectId.codec LastKnown.codec)) (Snapshots.departedHoldings . GameState.snapshots)
      <*> Fields.defaulted "stackArchive" Map.empty (Common.naturalMap ObjectId.codec Object.codec) (Snapshots.stackArchive . GameState.snapshots)
      <*> Fields.defaulted "battlefieldWhenTriggered" Map.empty (Common.naturalMap EventGroup.codec (Common.naturalMap ObjectId.codec (BattlefieldCandidate.codec ProjectedCharacteristics.codec))) (Snapshots.battlefieldWhenTriggered . GameState.snapshots)
      <*> Fields.defaulted "boardAfterEvent" Map.empty (Common.naturalMap EventGroup.codec (codec resolve)) (Snapshots.boardAfterEvent . GameState.snapshots)
      <*> Fields.defaulted "boardBeforeEvent" Map.empty (Common.naturalMap EventGroup.codec (codec resolve)) (Snapshots.boardBeforeEvent . GameState.snapshots)
      <*> Fields.defaulted "controlSample" Map.empty (Common.naturalMap ObjectId.codec PlayerId.codec) (Snapshots.controlSample . GameState.snapshots)
      <*> Fields.defaulted "controlBarred" Map.empty (Common.naturalMap ObjectId.codec (Common.set PlayerId.codec)) (Snapshots.controlBarred . GameState.snapshots)
      <*> Fields.defaulted "boardAtControlSample" Nothing (Common.maybe (codec resolve)) (Snapshots.boardAtControlSample . GameState.snapshots)
      <*> Fields.defaulted "heldBoards" [] (Common.list (HeldBoard.codec (codec resolve))) (Snapshots.heldBoards . GameState.snapshots)
      <*> Fields.defaulted "boardAsCast" Map.empty (Common.naturalMap ObjectId.codec (Common.tuple ObjectId.codec (codec resolve))) (Snapshots.boardAsCast . GameState.snapshots)
      <*> Fields.defaulted "enclosingEvent" Nothing (Common.maybe (EnclosingEvent.codec (codec resolve))) (Snapshots.enclosingEvent . GameState.snapshots)
      <*> Fields.defaulted "boardAsEntryBegan" Nothing (Common.maybe (codec resolve)) (Snapshots.boardAsEntryBegan . GameState.snapshots)
      <*> Fields.defaulted "unbegunRows" Nothing (Common.maybe (codec resolve)) (Snapshots.unbegunRows . GameState.snapshots)
      <*> Fields.defaulted "waitingPeriods" Map.empty (Common.naturalMap ObjectId.codec (Common.keyedList (Common.tuple Condition.codec WaitingPeriod.codec))) (Snapshots.waitingPeriods . GameState.snapshots)
      <*> Fields.defaulted "handSights" Map.empty (Common.naturalMap ObjectId.codec (Common.naturalMap PlayerId.codec HandSight.codec)) (Snapshots.handSights . GameState.snapshots)
      <*> Fields.defaulted "delayedTriggers" Seq.empty (Common.seq DelayedTrigger.codec) (StoredEffects.delayedTriggers . GameState.stored)
      <*> Fields.defaulted "continuousEffects" [] (Common.list (ContinuousEffect.codec Card.codec)) (StoredEffects.continuousEffects . GameState.stored)
      <*> Fields.defaulted "copyEffects" [] (Common.list ActiveCopy.codec) (StoredEffects.copyEffects . GameState.stored)
      <*> Fields.defaulted "replacements" [] (Common.list ActiveReplacement.codec) (StoredEffects.replacements . GameState.stored)
      <*> Fields.defaulted "laterPayments" [] (Common.list ActiveLaterPayment.codec) (StoredEffects.laterPayments . GameState.stored)
      <*> Fields.defaulted "copyCasts" [] (Common.list ActiveCopyCast.codec) (StoredEffects.copyCasts . GameState.stored)
      <*> Fields.defaulted "pendingPreventionRiders" Seq.empty (Common.seq Prevention.codec) (StoredEffects.pendingPreventionRiders . GameState.stored)
      <*> Fields.defaulted "pendingReplacementEffects" Seq.empty (Common.seq PendingReplacementEffect.codec) (StoredEffects.pendingReplacementEffects . GameState.stored)
      <*> Fields.defaulted "pendingSkipEffects" Seq.empty (Common.seq PendingSkipEffect.codec) (StoredEffects.pendingSkipEffects . GameState.stored)
      <*> Fields.defaulted "contested" Map.empty (Common.naturalMap ObjectId.codec (Common.maybe ObjectId.codec)) (Scratch.contested . GameState.scratch)
      <*> Fields.defaulted "ambientAmounts" Map.empty (Common.textMap SlotName.Type.unwrap (Right . SlotName.Type.MkSlotName) Common.integer) (Scratch.ambientAmounts . GameState.scratch)
      <*> Fields.defaulted "detachedBindings" Map.empty (Common.naturalMap ObjectId.codec Binding.codecMap) GameState.detachedBindings
      <*> Fields.defaulted "pendingEntryEffects" Seq.empty (Common.seq PendingEntryEffect.codec) (StoredEffects.pendingEntryEffects . GameState.stored)
      <*> Fields.defaulted "enteringBeside" Set.empty (Common.set ObjectId.codec) (Scratch.enteringBeside . GameState.scratch)
      <*> Fields.defaulted "enteringSubjects" Map.empty (Common.naturalMap ObjectId.codec (Common.maybe EntryOrigin.codec)) (Scratch.enteringSubjects . GameState.scratch)
      <*> Fields.defaulted "enteringSpells" Map.empty (Common.naturalMap ObjectId.codec ObjectId.codec) (Scratch.enteringSpells . GameState.scratch)
      <*> Fields.defaulted "enteredFrom" Map.empty (Common.naturalMap ObjectId.codec EntryOrigin.codec) (Scratch.enteredFrom . GameState.scratch)
      <*> Fields.defaulted "enteringPutters" Map.empty (Common.naturalMap ObjectId.codec PlayerId.codec) (Scratch.enteringPutters . GameState.scratch)
      <*> Fields.defaulted "putting" Nothing (Common.maybe PlayerId.codec) (Scratch.putting . GameState.scratch)
      <*> Fields.defaulted "enteringPending" Map.empty (Common.naturalMap ObjectId.codec PlayerId.codec) (Scratch.enteringPending . GameState.scratch)
      <*> Fields.defaulted "enteringSince" Nothing (Common.maybe ObjectId.codec) (Scratch.enteringSince . GameState.scratch)
      <*> Fields.defaulted "deferredLots" Nothing (Common.maybe (Common.seq DeferredLot.codec)) (Scratch.deferredLots . GameState.scratch)
      <*> Fields.defaulted "heldUses" Set.empty (Common.set FloatingCandidate.codec) (Scratch.heldUses . GameState.scratch)
      <*> Fields.defaulted "refusedEntries" Nothing (Common.maybe (Common.set ObjectId.codec)) (Scratch.refusedEntries . GameState.scratch)
      <*> Fields.defaulted "enteringCounters" Map.empty (Common.naturalMap ObjectId.codec (Common.keyedList (Common.keyValue (Common.maybe PlayerId.codec) (Common.multiset (CounterKind.codec Keyword.codec))))) (Scratch.enteringCounters . GameState.scratch)
      <*> Fields.defaulted "copyExceptionCounters" Map.empty (Common.naturalMap ObjectId.codec (Common.multiset (CounterKind.codec Keyword.codec))) (Scratch.copyExceptionCounters . GameState.scratch)
      <*> Fields.defaulted "playerEffects" [] (Common.list ActivePlayerEffect.codec) (StoredEffects.playerEffects . GameState.stored)
      <*> Fields.defaulted "blockRequirements" [] (Common.list ActiveBlockRequirement.codec) (StoredEffects.blockRequirements . GameState.stored)
      <*> Fields.defaulted "attackRequirements" [] (Common.list ActiveAttackRequirement.codec) (StoredEffects.attackRequirements . GameState.stored)
      <*> Fields.defaulted "objectProhibitions" [] (Common.list ActiveObjectProhibition.codec) (StoredEffects.objectProhibitions . GameState.stored)
      <*> Fields.defaulted "attackProhibitions" [] (Common.list ActiveAttackProhibition.codec) (StoredEffects.attackProhibitions . GameState.stored)
      <*> Fields.defaulted "evasions" [] (Common.list ActiveEvasion.codec) (StoredEffects.evasions . GameState.stored)
      <*> Fields.defaulted "ruleWaivers" [] (Common.list ActiveRuleWaiver.codec) (StoredEffects.ruleWaivers . GameState.stored)
      <*> Fields.defaulted "ignoredAbilities" [] (Common.list IgnoredAbility.codec) (StoredEffects.ignoredAbilities . GameState.stored)
      <*> Fields.required "seating" (Common.list PlayerId.codec) GameState.seating
      <*> Fields.defaulted "turnOrderReversed" False Common.boolean GameState.turnOrderReversed
      <*> Fields.defaulted "turnsBegun" Map.empty (Common.textMap (Text.pack . show) turnKindOf (Common.naturalMap PlayerId.codec Common.natural)) GameState.turnsBegun
      <*> Fields.defaulted "result" Nothing (Common.maybe Result.codec) GameState.result
      <*> Fields.defaulted "restartSignal" RestartSignal.Type.Playing RestartSignal.codec GameState.restartSignal
      <*> Fields.required "nextObjectId" ObjectId.codec (Bookkeeping.nextObjectId . GameState.bookkeeping)
      <*> Fields.defaulted "printings" Map.empty (Common.naturalMap PrintingId.codec (Printing.reference resolve)) (KnownPrintings.byId . Bookkeeping.printings . GameState.bookkeeping)
      <*> Fields.defaulted "lookedUp" Set.empty (Common.set PrintingId.codec) (Bookkeeping.lookedUp . GameState.bookkeeping)
      <*> Fields.defaulted "referenceNames" Map.empty (Common.keyedList (Common.keyValue (Filter.codec Keyword.codec) (Common.set CardName.codec))) (Bookkeeping.referenceNames . GameState.bookkeeping)
      <*> Fields.defaulted "referenceCards" Map.empty (Common.keyedList (Common.keyValue (Filter.codec Keyword.codec) (Common.keyedList (Common.keyValue CardName.codec PrintingId.codec)))) (Bookkeeping.referenceCards . GameState.bookkeeping)
      <*> Fields.defaulted "outsideCopies" Set.empty (Common.set ObjectId.codec) GameState.outsideCopies
      <*> Fields.defaulted "outsideFinds" Map.empty (Common.naturalMap ObjectId.codec OutsideCard.codec) GameState.outsideFinds
      <*> Fields.defaulted "copyStandIns" Map.empty (Common.naturalMap ObjectId.codec Timestamp.codec) GameState.copyStandIns
      <*> Fields.defaulted "namedCopyChoices" Map.empty (Common.naturalMap ObjectId.codec (Common.keyedList (Common.keyValue Acquisition.codec (Common.set CardName.codec)))) GameState.namedCopyChoices
      <*> Fields.defaulted "notedCards" Map.empty (Common.naturalMap ObjectId.codec PrintingId.codec) GameState.notedCards
      <*> Fields.defaulted "notes" Map.empty (Common.naturalMap ObjectId.codec (Common.keyedList (Common.keyValue Acquisition.codec Noted.codec))) GameState.notes
      <*> Fields.required "nextPrintingId" PrintingId.codec (Bookkeeping.nextPrintingId . GameState.bookkeeping)
      <*> Fields.required "nextTimestamp" Timestamp.codec (Bookkeeping.nextTimestamp . GameState.bookkeeping)
      <*> Fields.defaulted "sinceQuestion" LoopTally.Type.empty LoopTally.codec (Bookkeeping.sinceQuestion . GameState.bookkeeping)
      <*> Fields.defaulted "sinceChoice" LoopTally.Type.empty LoopTally.codec (Bookkeeping.sinceChoice . GameState.bookkeeping)
      <*> Fields.defaulted "loopInvolvement" Map.empty (Common.naturalMap PlayerId.codec Timestamp.codec) GameState.loopInvolvement
      <*> Fields.defaulted "drewFromEmpty" Set.empty (Common.set PlayerId.codec) GameState.drewFromEmpty
      <*> Fields.defaulted "fellShort" 0 Common.natural (Bookkeeping.fellShort . GameState.bookkeeping)
      <*> Fields.defaulted "loopGroups" Map.empty (Common.naturalMap ObjectId.codec (Common.set SlotName.codec)) (Bookkeeping.loopGroups . GameState.bookkeeping)
      <*> Fields.defaulted "turnOrderReversedByStatic" False Common.boolean (Bookkeeping.turnOrderReversedByStatic . GameState.bookkeeping)
      <*> Fields.defaulted "landsPlayed" Map.empty (Common.naturalMap PlayerId.codec Common.natural) GameState.landsPlayed
      <*> Fields.defaulted "cardsPlayed" Map.empty (Common.naturalMap ObjectId.codec PlayerId.codec) GameState.cardsPlayed
      <*> Fields.defaulted "keptFaceDown" Nothing (Common.maybe (Common.naturalMap ObjectId.codec Common.natural)) (Scratch.keptFaceDown . GameState.scratch)
      <*> Fields.defaulted "announcedTops" Nothing (Common.maybe (Common.naturalMap PlayerId.codec ObjectId.codec)) (Scratch.announcedTops . GameState.scratch)
      <*> Fields.defaulted "actionTops" Nothing (Common.maybe (Common.naturalMap PlayerId.codec ObjectId.codec)) (Scratch.actionTops . GameState.scratch)
      <*> Fields.defaulted "loopPicks" Nothing (Common.maybe (Common.seq LoopPick.codec)) (Scratch.loopPicks . GameState.scratch)
      <*> Fields.defaulted "choosingLoops" Set.empty (Common.set SlotName.codec) (Scratch.choosingLoops . GameState.scratch)
      <*> Fields.defaulted "loopPool" Nothing (Common.maybe LoopPool.codec) (Scratch.loopPool . GameState.scratch)
      <*> Fields.defaulted "repeatPicks" Nothing (Common.maybe RepeatPicks.codec) (Bookkeeping.repeatPicks . GameState.bookkeeping)
      <*> Fields.defaulted "revealedTops" Map.empty (Common.naturalMap PlayerId.codec ObjectId.codec) GameState.revealedTops
      <*> Fields.defaulted "departedThisTurn" Set.empty (Common.set PlayerId.codec) GameState.departedThisTurn
      -- Common.repeats, for Parun.Codec.Object's activatedOnce reason.
      <*> Fields.defaulted "triggeredThisGame" Seq.empty (Common.seq AbilityTriggered.codec) (History.triggeredThisGame . GameState.history)
      <*> Fields.defaulted "pendingControl" Map.empty (Common.naturalMap PlayerId.codec (Common.nonEmpty PlayerControl.codec)) GameState.pendingControl
      <*> Fields.defaulted "control" Map.empty (Common.naturalMap PlayerId.codec (Common.nonEmpty PlayerControl.codec)) GameState.control
      <*> Crown.holders PlayerId.codec GameState.crowns
      <*> Fields.defaulted "initiative" Nothing (Common.maybe PlayerId.codec) GameState.initiative
      <*> Fields.defaulted "daytime" Nothing (Common.maybe Daytime.codec) GameState.daytime
      <*> Fields.defaulted "pastTurns" Seq.empty (Common.seq PastTurn.codec) (History.pastTurns . GameState.history)
      <*> Fields.defaulted "damagePreventedBy" Map.empty (Common.naturalMap ObjectId.codec Common.natural) GameState.damagePreventedBy
      <*> Fields.defaulted "expiredLastTurns" Set.empty (Common.set PlayerId.codec) (History.expiredLastTurns . GameState.history)
      <*> Fields.defaulted "resolvedNames" Map.empty (Common.naturalMap PlayerId.codec (Common.set CardName.codec)) (History.resolvedNames . GameState.history)
      <*> Fields.defaulted "endedGames" Map.empty (Common.naturalMap Common.natural (Common.seq EndedGame.codec)) (History.endedGames . GameState.history)
      <*> Fields.defaulted "movedUntil" Map.empty (Common.naturalMap ObjectId.codec ReturnWatch.codec) GameState.movedUntil
      <*> Fields.defaulted "haunting" Map.empty (Common.naturalMap ObjectId.codec ObjectId.codec) GameState.haunting
      <*> Fields.defaulted "encoded" Map.empty (Common.naturalMap ObjectId.codec ObjectId.codec) GameState.encoded
      <*> Fields.defaulted "exiledWith" Map.empty (Common.naturalMap ObjectId.codec ExileLink.codec) GameState.exiledWith
      <*> Fields.defaulted "enteredWith" Map.empty (Common.naturalMap ObjectId.codec (Common.set EntryLink.codec)) GameState.enteredWith
      <*> Fields.defaulted "counteredWith" Map.empty (Common.naturalMap ObjectId.codec (Common.set CounterLink.codec)) GameState.counteredWith
      <*> Fields.defaulted "exilePiles" Map.empty (Common.naturalMap ObjectId.codec Timestamp.codec) GameState.exilePiles
      <*> Fields.defaulted "exiledBeforeGame" Map.empty (Common.naturalMap ObjectId.codec CardName.codec) GameState.exiledBeforeGame
      <*> Fields.defaulted "extraTurns" [] (Common.list ExtraTurn.codec) GameState.extraTurns
      <*> Fields.defaulted "awaitingExtraTurns" [] (Common.list ExtraTurn.codec) GameState.awaitingExtraTurns
      <*> Fields.defaulted "turnMarkers" [] (Common.list TurnMarker.codec) GameState.turnMarkers
      <*> Fields.defaulted "parkedTurns" Map.empty (Common.naturalMap Common.natural TurnRegisters.codec) GameState.parkedTurns
      <*> Fields.defaulted "subgamesThisMatch" 0 Common.natural (MatchScope.subgamesThisMatch . GameState.match)
      <*> Fields.defaulted "gamesThisMatch" 1 Common.natural (MatchScope.gamesThisMatch . GameState.match)
      <*> Fields.defaulted "gameNumber" 1 Common.natural (MatchScope.gameNumber . GameState.match)
      <*> Fields.defaulted "limits" Limits.Type.standard Limits.codec (MatchScope.limits . GameState.match)
      <*> Fields.defaulted "throwing" Nothing (Common.maybe ThrowResult.codec) (Scratch.throwing . GameState.scratch)
      <*> Fields.defaulted "rethrowRequested" False Common.boolean (Scratch.rethrowRequested . GameState.scratch)
      <*> Fields.defaulted "thrownBeside" Seq.empty (Common.seq ThrownBeside.codec) (Scratch.thrownBeside . GameState.scratch)
      <*> Fields.defaulted "thrownFor" Nothing (Common.maybe Recipient.codec) (Scratch.thrownFor . GameState.scratch)
      <*> Fields.defaulted "rerolling" Set.empty (Common.set ObjectId.codec) (Scratch.rerolling . GameState.scratch)
      <*> Fields.defaulted "pendingShuffles" Seq.empty (Common.seq (Common.tuple (Common.maybe Cause.codec) PlayerId.codec)) (Scratch.pendingShuffles . GameState.scratch)
      <*> Fields.defaulted "openSearches" Seq.empty (Common.seq OpenSearch.codec) (Scratch.openSearches . GameState.scratch)
      <*> Fields.defaulted "removing" Nothing (Common.maybe (Common.tuple ObjectId.codec Removal.codec)) (Scratch.removing . GameState.scratch)
      <*> Fields.defaulted "activating" [] (Common.list AbilityWasActivated.codec) (Scratch.activating . GameState.scratch)
      <*> Fields.defaulted "casting" [] (Common.list (Common.tuple PlayerId.codec ObjectId.codec)) (Scratch.casting . GameState.scratch)
      <*> Fields.defaulted "mustCast" Set.empty (Common.set ObjectId.codec) (Scratch.mustCast . GameState.scratch)
      <*> Fields.defaulted "replacementAcquisitions" Map.empty (Common.naturalMap ObjectId.codec Acquisition.codec) (Scratch.replacementAcquisitions . GameState.scratch)
      <*> Fields.defaulted "substituting" Map.empty (Common.naturalMap ObjectId.codec Cause.codec) (Scratch.substituting . GameState.scratch)
      <*> Fields.defaulted "spentReplacements" Set.empty (Common.set CandidateId.codec) (Scratch.spentReplacements . GameState.scratch)
      <*> Fields.defaulted "bracketsAroundReplacement" 0 Common.natural (Scratch.bracketsAroundReplacement . GameState.scratch)
      <*> Fields.defaulted "undone" Map.empty (Common.naturalMap PlayerId.codec Undoing.codec) (Bookkeeping.undone . GameState.bookkeeping)

-- | `printings` read backwards, which is what Bookkeeping.printingIds holds.
--
-- Exact, because Parun.Engine.Game.intern is idempotent: a printing already in
-- the table answers with the id it already has, so no two ids name one printing
-- and the inversion loses nothing. That idempotence is asserted by Parun.GameSpec's
-- "intern is idempotent for a printing already in the table", and the inversion
-- itself by Parun.CodecIntegrationSpec's "the intern table survives, though only
-- half of it is written".
invert :: Map.Map PrintingId.Type.PrintingId Printing.Type.Printing -> Map.Map Printing.Type.Printing PrintingId.Type.PrintingId
invert = Map.fromList . fmap (\(i, p) -> (p, i)) . Map.toList

-- | A GameState.turnsBegun key: a TurnKind by its constructor's name.
turnKindOf :: Text.Text -> Either Text.Text TurnKind.TurnKind
turnKindOf key = maybe (Left (Text.pack "unknown turn kind: " <> key)) Right (List.lookup key (fmap (\kind -> (Text.pack (show kind), kind)) [minBound .. maxBound]))
