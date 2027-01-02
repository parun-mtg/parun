{-# LANGUAGE Safe #-}

module Parun.Engine.Setup where

import Control.Monad ((>=>))
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Ante as Ante
import qualified Parun.Engine.Archenemy as Archenemy
import qualified Parun.Engine.Bank as Bank
import qualified Parun.Engine.Card as Engine.Card
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Commander.Designation as Designation
import qualified Parun.Engine.Companion as Companion
import qualified Parun.Engine.Conspiracy as Conspiracy
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Carry as Carry
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Leave as Event
import qualified Parun.Engine.Event.Library as Event
import qualified Parun.Engine.Event.Outside as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.GrandMelee as GrandMelee
import qualified Parun.Engine.Mulligan as Mulligan
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.Planechase as Planechase
import qualified Parun.Engine.PregameExile as PregameExile.Engine
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Removal as Removal
import qualified Parun.Engine.Restart as Restart
import qualified Parun.Engine.RuleFamily as RuleFamily
import qualified Parun.Engine.Scheme as Scheme
import qualified Parun.Engine.Seating as Seating
import qualified Parun.Engine.Subtype as Subtype.Engine
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Word64 as Word64
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Emperors as Emperors
import qualified Parun.Types.EndTurnSignal as EndTurnSignal
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Format as Format
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameExit as GameExit
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GraveyardOrder as GraveyardOrder
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.HandActionPerformer as HandActionPerformer
import qualified Parun.Types.History as History
import qualified Parun.Types.KnownPrintings as KnownPrintings
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.Links as Links
import qualified Parun.Types.LoopTally as LoopTally
import qualified Parun.Types.LoopTrail as LoopTrail
import qualified Parun.Types.MatchRemovals as MatchRemovals
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.OutsideObject as OutsideObject
import qualified Parun.Types.PlaySubgame as PlaySubgame
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PregameExile as PregameExile
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.RestartSignal as RestartSignal
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StartingLifeChange as StartingLifeChange
import qualified Parun.Types.Status as Status
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnResume as TurnResume
import qualified Parun.Types.Zone as Zone

-- CR 103.4, CR 903.7 / 103.4c, and CR 903.12f / 103.4d under the Brawl option.
--
-- CR 903.12f reads the SEAT COUNT: multiplayer "begins with more than two
-- players" (CR 800.1), so a one-seat game takes the two-player number.
--
-- Brawl is tested BEFORE the designation: CR 903.12a makes a Brawl game a
-- Commander game, so both branches hold at once and rule 903.12f modifies.
--
-- "Has a commander designated" stands in for "is a Commander game" outside
-- Brawl. That rests on Deck.commander being set by nothing but a Commander
-- deck.
--
-- Parametric in the designation because it arrives as the Deck's Printings when
-- a game is built, and as the Player's PrintingIds when one is restarted (CR
-- 728). `modifier` is CR 902.4's or CR 904.5's.
startingLife :: (Foldable f) => GameSettings.GameSettings -> Int -> f a -> Integer -> Integer
startingLife settings seats commander modifier =
  let base :: Integer
      base
        | GameSettings.brawl settings = if seats > 2 then 30 else 25
        | not (Foldable.null commander) = 40
        | otherwise = 20
   in modifier + base

-- CR 810.4 / 904.13b: every member of a team that shares one life total is
-- written that total.
--
-- The modifier does not reach a shared total: CR 904.13b's 60 is the
-- archenemy's whole number, Archenemy.lifeBonus included.
startingLifeOf :: (Foldable f) => GameSettings.GameSettings -> Int -> PlayerId.PlayerId -> f a -> Integer -> Integer
startingLifeOf settings seats pid commander modifier =
  let teams = Teams.unwrap (GameSettings.teams settings)
   in case Map.lookup pid teams of
        Just team | GameSettings.sharedTeamLife settings -> teamStartingLife commander (Foldable.length (filter (== team) (Map.elems teams)))
        _ -> startingLife settings seats commander modifier

-- CR 103.4: this player's starting life total as commanders change the game's
-- own `total`, each teammate's included where they share one (CR 810.4):
-- docs/decisions/what-a-commanders-life-bonus-adds-to-a-shared-life-total.md.
-- An increase is of the total a commander states.
--
-- Unprinted: two commanders that state different totals, of which this takes
-- the first.
commandedLife :: PlayerId.PlayerId -> GameState.GameState -> Integer -> Integer
commandedLife pid gs total =
  let settings = MatchScope.settings (GameState.match gs)
      teams = Teams.unwrap (GameSettings.teams settings)
      sharing = case Map.lookup pid teams of
        Just team | GameSettings.sharedTeamLife settings -> Map.keys (Map.filter (== team) teams)
        _ -> [pid]
      changes = Foldable.concatMap (\x -> Commander.startingLifeChanges x gs) sharing
      stated = Maybe.mapMaybe (\x -> case x of StartingLifeChange.SetTo n -> Just (toInteger n); StartingLifeChange.IncreasedBy _ -> Nothing) changes
      increases = Maybe.mapMaybe (\x -> case x of StartingLifeChange.IncreasedBy n -> Just (toInteger n); StartingLifeChange.SetTo _ -> Nothing) changes
   in Maybe.fromMaybe total (Maybe.listToMaybe stated) + Foldable.sum increases

-- commandedLife for each player, once every commander of the new game is
-- designated and in it.
commandStartingLife :: GameState.GameState -> GameState.GameState
commandStartingLife gs =
  let commanded pid player = case Player.status player of
        Status.Playing -> player {Player.life = commandedLife pid gs (Player.life player), Player.startingLife = commandedLife pid gs (Player.startingLife player)}
        _ -> player
   in gs {GameState.players = Map.mapWithKey commanded (GameState.players gs)}

-- CR 902.4 / 904.5, read off a board where CR 313.2 has kept every vanguard in
-- the command zone.
lifeModifierOf :: PlayerId.PlayerId -> GameState.GameState -> Integer
lifeModifierOf pid gs = Vanguard.lifeModifierOf pid gs + (if Archenemy.isArchenemy pid gs then Archenemy.lifeBonus else 0)

-- CR 810.4 / 810.11, and CR 904.13b for an Archenemy Commander team, the
-- archenemy's included. A designated commander tells the two apart: no other
-- game the CR describes shares a team life total.
teamStartingLife :: (Foldable f) => f a -> Int -> Integer
teamStartingLife commander members
  | not (Foldable.null commander) = 60
  | otherwise = 30 + 15 * toInteger (max 0 (members - 2))

-- CR 903.5a, 702.124b: counts what the deck NAMED and not what
-- Parun.Engine.Commander.Designation.designations allows, rule 903.5a being about the cards
-- the player brought.
deckSize :: Deck.Deck -> Natural.Type.Natural
deckSize deck = Foldable.sum (Map.elems (Deck.cards deck)) + Foldable.sum (Deck.commander deck)

mirror :: Deck.Deck -> NonEmpty.NonEmpty PlayerId.PlayerId -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck)
mirror deck = fmap (\pid -> (pid, deck))

emptyGame :: NonEmpty.NonEmpty PlayerId.PlayerId -> GameState.GameState
emptyGame = gameWith GameSettings.plain

-- CR 800.2 / 806.2. Takes a NonEmpty so the active player is total.
gameWith :: GameSettings.GameSettings -> NonEmpty.NonEmpty PlayerId.PlayerId -> GameState.GameState
gameWith settings order =
  let order_ = NonEmpty.toList order
      total = startingLife settings (Foldable.length order_) Nothing 0
      newPlayer pid =
        ( pid,
          Player.MkPlayer
            { -- CR 903.7 sets the total once the decks are known, which is
              -- createDeck below, CR 902.4's modifier with it.
              Player.life = total,
              Player.startingLife = total,
              Player.status = Status.Playing,
              Player.counters = Map.empty,
              -- CR 701.54c.
              Player.ringTemptations = 0,
              -- CR 702.179b.
              Player.speed = Nothing,
              Player.coolness = 0,
              -- CR 702.131c / 702.195b.
              Player.designations = Set.empty,
              Player.commander = Set.empty,
              Player.commanderCasts = Map.empty,
              -- CR 903.10a.
              Player.commanderDamage = Map.empty,
              Player.psychicDamage = 0,
              -- CR 309.2: createDeck's to fill.
              Player.dungeons = Set.empty,
              -- CR 400.11a: createDeck's to fill.
              Player.outsideTheGame = Map.empty,
              Player.givenOutside = Map.empty,
              -- CR 123.2: createDeck's to fill.
              Player.stickerSheets = Seq.empty,
              Player.chosenStickerSheets = Set.empty,
              -- CR 309.7.
              Player.completedDungeons = 0,
              Player.completedDungeonNames = Set.empty,
              -- CR 905.2b: createDeck's to fill.
              Player.draftNotes = Map.empty,
              Player.gameNotes = Map.empty,
              Player.secretNotes = Map.empty,
              -- CR 103.2a: createDeck's to fill.
              Player.startingDeck = Map.empty,
              Player.startingCards = Set.empty,
              Player.beganWith = Set.empty,
              -- CR 905.1d: settled as the game begins ('notePools').
              Player.leftCardsOut = False,
              -- CR 103.2b: the reveal round runs in newGame.
              Player.companions = Seq.empty,
              Player.graveyardOrder = GraveyardOrder.Indifferent,
              -- The Unstable FAQ: "at the start of the game, put a CRANK!
              -- counter on Sprocket 3".
              Player.crankCounter = Designation.Sprocket3
            }
        )
   in (blankGame (newMatch settings) order_ (NonEmpty.head order)) {GameState.players = Map.fromList (fmap newPlayer order_)}

-- CR 728.1 / 730.2: what a restarted game and a subgame carry of `from`'s
-- bookkeeping -- the id, printing and timestamp supplies, so every object the
-- new game mints gets an id above every old one, and the caches keyed by them.
-- CR 104.4b: the new game is its own and starts owing nobody a choice, so its
-- loop tallies are the blank ones: copied, they would have the subgame draw
-- itself on entry for events at another level.
inheritedBookkeeping :: Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping
inheritedBookkeeping from =
  Game.blankBookkeeping
    { Bookkeeping.nextObjectId = Bookkeeping.nextObjectId from,
      Bookkeeping.nextPrintingId = Bookkeeping.nextPrintingId from,
      Bookkeeping.nextTimestamp = Bookkeeping.nextTimestamp from,
      Bookkeeping.printings = Bookkeeping.printings from,
      Bookkeeping.printingIds = Bookkeeping.printingIds from,
      Bookkeeping.lookedUp = Bookkeeping.lookedUp from,
      Bookkeeping.referenceNames = Bookkeeping.referenceNames from,
      Bookkeeping.referenceCards = Bookkeeping.referenceCards from,
      Bookkeeping.fellShort = Bookkeeping.fellShort from
    }

-- CR 728.1 / 730.2: what a restarted game and a subgame carry of `from`'s
-- links: the names and printings recorded of an object, whose id and printing
-- the inherited supplies keep good. Every other map starts blank.
inheritedLinks :: Links.Links -> Links.Links
inheritedLinks from =
  Game.blankLinks
    { Links.namedCopyChoices = Links.namedCopyChoices from,
      Links.notedCards = Links.notedCards from
    }

-- CR 100.6a / 800.2: the match as a game built from nothing begins in it, this
-- game its first and no subgame begun yet. Of the match's earlier games
-- (Parun.Play.Series) it knows GameSettings.losses, and createDeck adds
-- Deck.banked.
newMatch :: GameSettings.GameSettings -> MatchScope.MatchScope
newMatch settings =
  MatchScope.MkMatchScope
    { MatchScope.settings = settings,
      MatchScope.subgamesThisMatch = 0,
      MatchScope.gamesThisMatch = 1,
      MatchScope.gameNumber = 1,
      MatchScope.limits = Limits.standard,
      MatchScope.removals = MatchRemovals.none,
      MatchScope.losses = GameSettings.losses settings,
      MatchScope.banked = Map.empty,
      MatchScope.decides = False,
      MatchScope.wonBy = Nothing
    }

-- CR 728.1 / 730.2 / 800.2: a game of `match` nothing has happened in yet, with
-- no player records. gameWith adds its players. What a restarted game or a
-- subgame keeps is decided by group: `match` crosses whole, being the argument,
-- and the bookkeeping through inheritedBookkeeping; every other group resets
-- here, and so does every top-level field restartGame and subgameStateFrom do
-- not name.
blankGame :: MatchScope.MatchScope -> [PlayerId.PlayerId] -> PlayerId.PlayerId -> GameState.GameState
blankGame match order active =
  GameState.MkGameState
    { GameState.match = match,
      GameState.objects = Map.empty,
      GameState.library = Map.empty,
      GameState.hand = Map.empty,
      GameState.graveyard = Map.empty,
      GameState.battlefield = mempty,
      GameState.phasedOut = mempty,
      GameState.exile = mempty,
      GameState.command = mempty,
      GameState.ante = mempty,
      GameState.sideDecks = Map.empty,
      GameState.turn =
        TurnRegisters.MkTurnRegisters
          { TurnRegisters.stack = [],
            TurnRegisters.stackedIn = Map.empty,
            TurnRegisters.combat = Combat.emptyCombat,
            TurnRegisters.events = Seq.empty,
            TurnRegisters.stackCaused = Set.empty,
            TurnRegisters.scannedThrough = 0,
            TurnRegisters.damageScannedThrough = 0,
            TurnRegisters.activePlayer = active,
            TurnRegisters.phase = Turn.firstPhase False,
            TurnRegisters.remaining = Turn.laterPhases False,
            TurnRegisters.phasesReversed = False,
            TurnRegisters.priority = Nothing,
            TurnRegisters.passed = Set.empty,
            TurnRegisters.turnNumber = 1,
            TurnRegisters.asTurnBegan = Nothing,
            TurnRegisters.endTurnSignal = EndTurnSignal.Running,
            TurnRegisters.drawsThisTurn = mempty,
            TurnRegisters.couldAttackThisTurn = mempty,
            TurnRegisters.wouldCreateTokens = mempty,
            TurnRegisters.wouldDraw = mempty,
            TurnRegisters.wayBehind = mempty,
            TurnRegisters.mostOnStack = 0,
            TurnRegisters.activatedThisTurn = mempty,
            TurnRegisters.activationsThisTurn = mempty,
            TurnRegisters.castPermissionsUsedThisTurn = mempty,
            TurnRegisters.rollModifiersUsedThisTurn = mempty,
            TurnRegisters.freeCastsUsedThisTurn = mempty,
            TurnRegisters.playsAsCopyUsedThisTurn = mempty,
            TurnRegisters.instructionsTakenThisTurn = mempty,
            TurnRegisters.rollsThisTurn = mempty,
            TurnRegisters.notedThisTurn = mempty,
            TurnRegisters.turnResume = TurnResume.AtStepStart,
            TurnRegisters.turnAnchor = Nothing,
            TurnRegisters.extraTurnUnderWay = Nothing,
            TurnRegisters.loopTrail = LoopTrail.empty
          },
      GameState.players = Map.empty,
      -- CR 730.4: nobody is nested inside another game here.
      GameState.outsideObjects = Map.empty,
      GameState.broughtIn = Seq.empty,
      GameState.departedCards = Map.empty,
      GameState.loanedCards = Map.empty,
      GameState.manaPool = Map.empty,
      GameState.scratch = Game.blankScratch,
      GameState.stored =
        StoredEffects.MkStoredEffects
          { StoredEffects.continuousEffects = [],
            StoredEffects.copyEffects = [],
            StoredEffects.replacements = [],
            StoredEffects.playerEffects = [],
            StoredEffects.blockRequirements = [],
            StoredEffects.attackRequirements = [],
            StoredEffects.objectProhibitions = [],
            StoredEffects.attackProhibitions = [],
            StoredEffects.evasions = [],
            StoredEffects.ruleWaivers = [],
            StoredEffects.ignoredAbilities = [],
            StoredEffects.laterPayments = [],
            StoredEffects.copyCasts = [],
            StoredEffects.delayedTriggers = Seq.empty,
            StoredEffects.pendingPreventionRiders = Seq.empty,
            StoredEffects.pendingReplacementEffects = Seq.empty,
            StoredEffects.pendingSkipEffects = Seq.empty,
            StoredEffects.pendingEntryEffects = Seq.empty
          },
      GameState.bookkeeping = Game.blankBookkeeping,
      GameState.snapshots = Game.blankSnapshots,
      GameState.detachedBindings = Map.empty,
      GameState.seating = order,
      GameState.turnOrderReversed = False,
      GameState.turnsBegun = Turn.firstTurnBegun (MatchScope.settings match) order active,
      GameState.result = Nothing,
      GameState.restartSignal = RestartSignal.Playing,
      GameState.outsideCopies = Set.empty,
      GameState.outsideFinds = Map.empty,
      GameState.copyStandIns = Map.empty,
      GameState.loopInvolvement = Map.empty,
      GameState.drewFromEmpty = mempty,
      GameState.landsPlayed = mempty,
      GameState.landPlaysGivenUp = mempty,
      GameState.revealedTops = mempty,
      GameState.departedThisTurn = mempty,
      GameState.pendingControl = Map.empty,
      GameState.control = Map.empty,
      GameState.crowns = Map.empty,
      GameState.initiative = Nothing,
      -- CR 732.1: "the game starts with neither designation".
      GameState.daytime = Nothing,
      GameState.history = Game.blankHistory,
      GameState.links = Game.blankLinks,
      GameState.extraTurns = [],
      GameState.awaitingExtraTurns = [],
      GameState.turnMarkers = [],
      GameState.parkedTurns = Map.empty
    }

createCard :: PlayerId.PlayerId -> PrintingId.PrintingId -> Game.Type.Game ObjectId.ObjectId
createCard pid printingId = do
  gs <- State.get
  let (oid, placed) = placeCard Zone.Library pid printingId gs
  State.put placed
  pure oid

-- | One card put straight into a zone, owned by pid and firing nothing.
placeCard :: Zone.Zone -> PlayerId.PlayerId -> PrintingId.PrintingId -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
placeCard zone pid printingId gs =
  let (oid, gs1) = Game.freshObjectId gs
      (ts, gs2) = Game.freshTimestamp gs1
      obj = Game.cardObject oid pid printingId zone ts
      withObject = gs2 {GameState.objects = Map.insert oid obj (GameState.objects gs2)}
   in (oid, Game.insertIntoZone zone LibraryPosition.Bottom pid oid withObject)

-- CR 103.3, CR 903.6 and CR 903.7.
--
-- The commander is an ordinary Source.OfCard object in a different zone: CR
-- 903.3 designates a CARD. The designation lives on the player
-- (Player.commander), because CR 400.7 mints a fresh id on every zone change.
createDeck :: PlayerId.PlayerId -> Deck.Deck -> Game.Type.Game ()
createDeck pid deck = do
  dungeonIds <- traverse (State.state . Game.intern) (Set.toAscList (Deck.dungeons deck))
  -- CR 103.2a: interned, but no card is created for them.
  sideboardIds <- traverse (\(printing, n) -> fmap (\i -> (i, n)) (State.state (Game.intern printing))) (Map.toAscList (Deck.sideboard deck))
  -- CR 902.3 / 313.2. Placed BEFORE the life total below: rule 902.4's modifier
  -- is read off the card where it sits.
  Foldable.for_ (Deck.vanguard deck) $ \printing -> do
    printingId <- State.state (Game.intern printing)
    Monad.void (createInCommandZone pid printingId)
  -- CR 315.2: before decks are shuffled
  -- (`data/scenarios/conspiracy/`'s cr-315-2), CR 702.106a's hidden agenda
  -- asked here and so before any opening hand (its cr-702-106a). CR 315.6 makes
  -- them this player's to own and control.
  conspiracyIds <- traverse (\(printing, n) -> fmap (\i -> (i, n)) (State.state (Game.intern printing))) (Map.toAscList (Deck.conspiracies deck))
  Foldable.for_ conspiracyIds $ \(printingId, n) ->
    Monad.replicateM_ (Natural.toIntSaturating n) (createInCommandZone pid printingId >>= Conspiracy.hideAgenda pid)
  -- CR 607.2n: before the shuffle, face up (CR 406.3) and linked by name
  -- (Parun.SetupSpec's "CR 607.2n createDeck exiles").
  Foldable.for_ (Map.toAscList (Deck.exiledBeforeGame deck)) $ \(name, printings) -> do
    exiledIds <- traverse (\(printing, n) -> fmap (\i -> (i, n)) (State.state (Game.intern printing))) (Map.toAscList printings)
    Foldable.for_ exiledIds $ \(printingId, n) ->
      Monad.replicateM_ (Natural.toIntSaturating n) $ do
        oid <- State.state (placeCard Zone.Exile pid printingId)
        State.modify' (\gs -> gs {GameState.links = (GameState.links gs) {Links.exiledBeforeGame = Map.insert oid name (Links.exiledBeforeGame (GameState.links gs))}})
  -- Memory Bank: "banked cards begin the next games in a match in exile".
  bankedIds <- traverse (\(printing, n) -> fmap (\i -> (i, n)) (State.state (Game.intern printing))) (Map.toAscList (Deck.banked deck))
  Foldable.for_ bankedIds $ \(printingId, n) ->
    Monad.replicateM_ (Natural.toIntSaturating n) (State.state (placeCard Zone.Exile pid printingId) >>= State.modify' . Bank.begin)
  -- CR 903.7 / CR 103.4 / CR 103.4d / CR 902.4 / CR 810.4.
  State.modify' $ \gs ->
    gs
      { GameState.players =
          -- CR 309.2 / 400.11a: dungeon cards and the sideboard are recorded on
          -- the player and no object is minted for them, because outside the game
          -- is not a zone (CR 400.11).
          let total = startingLifeOf (MatchScope.settings (GameState.match gs)) (Foldable.length (GameState.seating gs)) pid (Deck.commander deck) (Vanguard.lifeModifierOf pid gs + (if Map.null (Map.findWithDefault Map.empty SideDeck.Scheme (Deck.sideDecks deck)) then 0 else Archenemy.lifeBonus))
           in Map.adjust (\p -> p {Player.life = total, Player.startingLife = total, Player.dungeons = Set.fromList dungeonIds, Player.outsideTheGame = Map.fromList sideboardIds, Player.stickerSheets = Deck.stickerSheets deck, Player.draftNotes = Deck.draftNotes deck}) pid (GameState.players gs)
      }
  -- CR 718.2 / 901.4 / 904.4 and the Unstable FAQ: in neither the library nor,
  -- below, the starting deck.
  Foldable.for_ (Map.toAscList (Deck.sideDecks deck)) $ \(kind, printings) -> do
    sideIds <- traverse (\(printing, n) -> fmap (\i -> (i, n)) (State.state (Game.intern printing))) (Map.toAscList printings)
    Foldable.for_ sideIds $ \(printingId, n) ->
      Monad.replicateM_ (Natural.toIntSaturating n) (createInSideDeck kind pid printingId)
  cardIds <- traverse (\(printing, n) -> fmap (\i -> (i, n)) (State.state (Game.intern printing))) (Map.toAscList (Deck.cards deck))
  libraryCards <- fmap Foldable.concat . Traversable.for cardIds $ \(printingId, n) ->
    Monad.replicateM (Natural.toIntSaturating n) (createCard pid printingId)
  settings <- State.gets (MatchScope.settings . GameState.match)
  -- Interned for every card the deck NAMED, because CR 702.139b counts each of
  -- them in `starting` below even when CR 702.124h refuses the designation.
  commanderIds <- traverse (State.state . Game.intern) (Designation.occurrences (Designation.brought settings deck))
  -- CR 903.6 / CR 702.124b. Which cards those are is Designation.designations'
  -- judgement, not this deck's claim.
  designatedIds <- traverse (State.state . Game.intern) (Designation.occurrences (Designation.designations settings deck))
  -- CR 903.3: the card put there is the one designated, by its identity, so
  -- another copy of the printing in the library is no commander.
  commanderCards <- Traversable.for designatedIds $ \printingId -> do
    oid <- createInCommandZone pid printingId
    identity <- State.gets (Game.lookupObject oid >=> Object.identity)
    Foldable.for_ identity (State.modify' . Commander.designate pid)
    pure oid
  -- CR 103.2a / CR 702.139b: recorded once for this game, because by the time a
  -- companion's condition could be asked again the opening hands have been drawn.
  --
  -- Deck.cards PLUS every commander. Not the sideboard interned above, nor the
  -- vanguard, a conspiracy, a dungeon or an Attraction (CR 902.3, 315.3, 309.2,
  -- 718.2).
  let starting = Foldable.foldr (\printingId -> Map.insertWith (+) printingId 1) (Map.fromListWith (+) cardIds) commanderIds
  State.modify' $ \gs ->
    gs
      { GameState.players =
          let cards = Set.fromList (Maybe.mapMaybe (\oid -> Game.lookupObject oid gs >>= Object.identity) (libraryCards <> Foldable.toList commanderCards))
           in Map.adjust (\p -> p {Player.startingDeck = starting, Player.startingCards = cards}) pid (GameState.players gs)
      }

-- CR 903.6 / CR 902.3 / CR 315.2. A hand-written move outside Event.changeZone:
-- the game is being built, so there is no CR 400.7 event to emit and nothing to
-- trigger. Object.zone tracks the zone sets, so it moves with them (CR 400.1).
createInCommandZone :: PlayerId.PlayerId -> PrintingId.PrintingId -> Game.Type.Game ObjectId.ObjectId
createInCommandZone pid printingId = do
  oid <- createCard pid printingId
  State.modify' $ \gs ->
    let moved =
          Game.insertIntoZone Zone.Command LibraryPosition.defaultValue pid oid (Game.removeFromZones oid gs)
     in moved
          { GameState.objects =
              Map.adjust (\o -> o {Object.zone = Zone.Command}) oid (GameState.objects moved)
          }
  pure oid

-- CR 718.2 / 901.3 / 904.3. CR 901.15a: a planar card under the single planar
-- deck option joins the communal deck, whoever brought it.
createInSideDeck :: SideDeck.SideDeck -> PlayerId.PlayerId -> PrintingId.PrintingId -> Game.Type.Game ()
createInSideDeck kind pid printingId = do
  oid <- createCard pid printingId
  State.modify' (intoSideDeck kind pid oid)

-- | Onto the bottom, wherever the card was.
intoSideDeck :: SideDeck.SideDeck -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
intoSideDeck kind pid oid gs =
  let moved = Game.removeFromZones oid gs
      holder = Plane.deckHolder kind pid gs
   in Game.overSideDecks
        kind
        (Map.insertWith (flip (<>)) holder (Seq.singleton oid))
        moved
          { GameState.objects = Map.adjust (\o -> o {Object.zone = Zone.Command}) oid (GameState.objects moved)
          }

newGame :: HandActionPerformer.HandActionPerformer -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> Game.Type.Game ()
newGame perform matchup = Restart.untilDecided $ do
  -- CR 904.2 / 904.6 / 103.1b. Ahead of claimStartingPlayer, so CR 103.1c still
  -- supersedes it, and of createDeck, whose CR 904.13b shared total reads the
  -- teams.
  Foldable.for_ (Archenemy.sole (NonEmpty.toList matchup)) $ \archenemy ->
    State.modify'
      ( \g ->
          (Archenemy.setUp archenemy g)
            { GameState.seating = Game.rotateTo archenemy (GameState.seating g),
              GameState.turn =
                (GameState.turn (Archenemy.setUp archenemy g))
                  { TurnRegisters.activePlayer = archenemy
                  }
            }
      )
  -- CR 806.3 / 807.3, once CR 904.2's teams are known.
  randomSeating
  -- CR 103.3: build and shuffle every library before any opening hand is drawn,
  -- so CR 103.5's declaration round sees settled libraries. Every deck is built
  -- (CR 103.2a) before any is shuffled, so the first shuffle's prompt, where a
  -- replay starts, shows every library.
  communal <- State.gets (GameSettings.singlePlanarDeck . MatchScope.settings . GameState.match)
  let ownDecks = filter (\kind -> not (communal && kind == SideDeck.Planar)) [minBound .. maxBound]
  -- Command From the Shadows, whoever brought it: a commander is turned down
  -- before the next player is asked anything.
  let secretly = Foldable.any (Foldable.any (Face.hidesCommanders . Engine.Card.frontFace . Printing.card) . Map.keys . Deck.conspiracies . snd) matchup
  Foldable.for_ (NonEmpty.toList matchup) $ \(pid, deck) -> Restart.forPlayer pid () $ do
    createDeck pid deck
    Monad.when secretly (State.modify' Commander.hideAll)
  State.modify' commandStartingLife
  -- CR 809.4 and CR 808.4, ahead of CR 103.1c's claim.
  randomEmperorFirst
  randomTeamFirst
  -- CR 103.1c, once every conspiracy is in its command zone (CR 315.2).
  claimStartingPlayer
  -- CR 807.4b: from the starting player CR 103.1 settled.
  State.modify' GrandMelee.handOut
  countFirstTurn
  seated <- State.gets GameState.seating
  -- CR 103.1: the starting player, now that nothing above supersedes it.
  Foldable.for_ (Maybe.listToMaybe seated) (State.modify' . Event.recordEvent . GameEvent.StartingPlayerDetermined)
  -- The starting player is settled first (CR 103.1, 103.1c): the choices are made
  -- in turn order (CR 101.4).
  Mulligan.deckActions perform seated
  Foldable.for_ (NonEmpty.toList matchup) $ \(pid, _) -> do
    Event.shuffleLibrary pid
    -- CR 718.2 / 901.3 / 904.3 / 103.3a.
    Foldable.for_ ownDecks (\x -> Game.shuffleSideDeck x pid)
  -- CR 901.15a / 103.3a: the communal planar deck, once every seat's cards are
  -- in it.
  Monad.when communal $ do
    holder <- State.gets (Plane.planarDeckHolder (fst (NonEmpty.head matchup)))
    Game.shuffleSideDeck SideDeck.Planar holder
  -- CR 103.2b: after every starting deck is recorded (CR 103.2a, createDeck
  -- above) and before CR 103.5's opening hands: rule 702.139b's condition reads
  -- the deck rather than the library the draws take from.
  --
  -- In TURN ORDER (CR 101.4); no reveal depends on another's, so the order is
  -- not observable.
  Foldable.for_ seated (\pid -> Restart.forPlayer pid () (Companion.reveal pid))
  -- CR 103.2d, after CR 103.2b's reveal.
  drawStickerSheets seated
  -- CR 407.2: after CR 103.1 and before CR 103.5's draws.
  anteFromLibraries seated
  takeGameStartActions perform seated
  Mulligan.openingHands perform seated
  -- CR 103.7, after every opening hand is kept (CR 901.5, 901.14a).
  Planechase.setStartingPlanes
  beginGame

-- CR 902.7: what each player's vanguard gives them at the start, and then what
-- their commanders do "as the game begins", in turn order (CR 103.6). With the
-- starting life totals (CR 103.4, 103.4b), before CR 103.5's opening hands:
-- docs/decisions/when-a-vanguards-game-start-actions-are-taken.md. No stack, so
-- a creature put onto the battlefield is under its controller's control when
-- their first turn begins (CR 302.6).
takeGameStartActions :: HandActionPerformer.HandActionPerformer -> [PlayerId.PlayerId] -> Game.Type.Game ()
takeGameStartActions perform seated =
  Foldable.for_ seated $ \pid -> Restart.forPlayer pid () $ do
    actions <- State.gets (\gs -> Vanguard.gameStartActionsOf pid gs <> commanderActionsOf pid gs)
    Foldable.for_ actions (\(oid, action) -> perform oid pid (HandAction.effects action))

-- The game-start actions this player's commanders print, each beside its card.
-- One stating no condition is an offer made of its owner's deck
-- (Mulligan.deckActions), which CR 103.2c took the card out of
-- (Parun.CommanderSpec's "a promoted Buried Ogre"); "if this creature is your
-- commander" is the condition one taken here states.
commanderActionsOf :: PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, HandAction.HandAction Card.Card)]
commanderActionsOf pid gs = do
  oid <- Commander.inCommandZone pid gs
  face <- Maybe.maybeToList (Game.faceOf oid gs)
  action <- Face.gameStartActions face
  Monad.guard (Maybe.isJust (HandAction.condition action) && Mulligan.allows pid oid action gs)
  pure (oid, action)

-- The event a vanguard's "at the beginning of the game" triggers on
-- (TriggerCondition.GameBegins), recorded once every CR 103 step before CR
-- 103.8's first turn is done. The game begins earlier (CR 401.1, 402.1,
-- 613.7i); recording the event here plays the same, since the trigger waits for
-- the first priority, in the first turn's upkeep (CR 603.3).
--
-- CR 103.8: no turn has begun, so none of it counts as done this turn: the
-- event closes that part of the log (Turn.duringTurn), and the tallies kept
-- beside the log begin again.
beginGame :: Game.Type.Game ()
beginGame = State.modify' (Game.overTurn Turn.clearTallies . Event.recordEvent GameEvent.GameBegan . notePools)

-- CR 905.1d: a player with a card outside the game, exiled before it (CR
-- 607.2n), or put into their graveyard before the shuffle (Mulligan.deckActions,
-- the one road there before the first turn). Cards named as the basic land types
-- count for nothing outside the game, where a limited player has as many as they
-- need without drafting one (Sovereign's Realm's ruling of 2016-08-23);
-- docs/decisions/which-cards-outside-the-game-are-in-a-card-pool.md.
--
-- A card a restarted game's predecessor or a main game holds out of this one is
-- outside it too (CR 730.4).
notePools :: GameState.GameState -> GameState.GameState
notePools gs =
  let basics = Set.fromList (fmap (CardName.MkCardName . Subtype.subtypeWord) (filter (Maybe.isJust . Subtype.Engine.subtypeMana) Subtype.everyListed))
      drafted printingId = maybe False (Set.disjoint basics . Game.namesFor Nothing) (Game.cardOfPrinting printingId gs)
      sideboard = Foldable.any drafted . Map.keys . Map.filter (> 0) . Player.outsideTheGame
      exiled pid = Foldable.any (\oid -> fmap Object.owner (Game.lookupObject oid gs) == Just pid) (Map.keys (Links.exiledBeforeGame (GameState.links gs)))
      buried pid = not (Foldable.null (Game.zoneMembers Zone.Graveyard pid gs))
      heldOut pid = Foldable.any (\entry -> OutsideObject.owner entry == pid && drafted (OutsideObject.printing entry)) (Map.elems (GameState.outsideObjects gs))
      note pid player = player {Player.leftCardsOut = sideboard player || exiled pid || buried pid || heldOut pid}
   in gs {GameState.players = Map.mapWithKey note (GameState.players gs)}

-- CR 713.8 / CR 108.2: a melded permanent is ONE object represented by TWO
-- cards, so CR 728.2's restart and CR 730.5's subgame teardown have to take the
-- two. Replaces each such object with one card object per component, minting ids
-- off `next`, and answers the advanced supply.
--
-- Read through Game.componentsOf, a classifier over Source and never a case on
-- Source.OfMeld, so CR 731.3's merged permanent arrives through the same door.
--
-- No zone conjunct: this rebuilds a game's whole object pool, and both callers
-- empty every zone anyway.
--
-- Only Object.source and what each card kept as a component (its identity, a
-- conjured duplicate's values) differ between the two cards
-- (Game.representComponent). A merged permanent's TOKEN component (CR 731.2d) is
-- minted as the token it is, which the callers' funnels then drop (CR 728.2). CR
-- 713.8a's arrangement is not asked: both callers shuffle what they build (CR
-- 103.3, CR 730.5).
splitComponents :: ObjectId.ObjectId -> Map.Map ObjectId.ObjectId Object.Object -> (Map.Map ObjectId.ObjectId Object.Object, ObjectId.ObjectId)
splitComponents next objects =
  let bump (ObjectId.MkObjectId n) = ObjectId.MkObjectId (n + 1)
      mint obj (acc, oid) component =
        (Map.insert oid (Game.representComponent component (Object.newIncarnation obj)) acc, bump oid)
      step (acc, oid) (key, obj) =
        let components = Game.componentsOf (Object.source obj)
         in if Seq.null components
              then (Map.insert key obj acc, oid)
              else Foldable.foldl' (mint obj) (acc, oid) components
   in Foldable.foldl' step (Map.empty, next) (Map.toAscList objects)

-- CR 400.7: a card one game hands another (CR 728.2, 730.2, 730.5), as the
-- library card the other shuffles: a hand-written zone move outside
-- Event.changeZone, so the per-incarnation reset that funnel performs is made
-- here. The id stays, so unless the card lay unseen in a library it is exposed,
-- and the shuffle re-mints it (CR 701.24a, Event.forgetShown;
-- Parun.PlayerViewSpec's "CR 701.24a a card another game showed").
toLibraryCard :: Object.Object -> Object.Object
toLibraryCard obj = (Object.newIncarnation obj) {Object.zone = Zone.Library, Object.exposed = Object.zone obj /= Zone.Library || Event.reachedSeat obj}

-- CR 728.2 / 730.2, then CR 103.5's opening hands. Not newGame: it reuses the
-- real objects (ownership preserved) instead of minting fresh ones from Deck
-- definitions. Only Magic cards survive (CR 728.2 / 111.6), a melded permanent
-- as the two `splitComponents` makes of it.
--
-- `owners` is the still-playing seats in seating order. A departed player's
-- cards left the game with them (CR 800.4a) -- except their ante cards, which
-- CR 800.4n keeps and `strandedAnte` leaves in the ante.
--
-- `exemptions` is CR 728.5's set: same object, same incarnation, still in exile
-- or on the battlefield (`exemptFrom`). A subgame exempts nothing.
--
-- `aside` is how many cards each player may begin the game with on the
-- battlefield (`setAside`), for a subgame that says so.
startGameFromCards :: HandActionPerformer.HandActionPerformer -> Set.Set ObjectId.ObjectId -> Maybe (Settle.Settle, Natural.Type.Natural) -> Game.Type.Game ()
startGameFromCards perform exemptions aside = Restart.untilDecided $ do
  -- CR 728.2 / CR 713.8, BEFORE `gs` is read: `commanderIds` and `vanguardIds`
  -- ask Commander.isCommander and Vanguard.isVanguard of `gs`, so a component
  -- minted outside it could not be recognised as CR 903.6's commander.
  --
  -- A permanent left on the battlefield is not taken apart.
  State.modify' $ \g ->
    let (staying, going) = Map.partitionWithKey (\oid _ -> Set.member oid (exemptFrom exemptions g)) (GameState.objects g)
        (split, next) = splitComponents (Bookkeeping.nextObjectId (GameState.bookkeeping g)) going
     in Ante.repaid g {GameState.objects = Map.union staying split, GameState.bookkeeping = (GameState.bookkeeping g) {Bookkeeping.nextObjectId = next}}
  -- CR 728.1 / 730.1a: numbered after every game of the match begun so far. It
  -- is not the game a Snap Judgment before it named.
  State.modify' $ \g ->
    let begun = 1 + MatchScope.gamesThisMatch (GameState.match g)
     in g {GameState.match = (GameState.match g) {MatchScope.gamesThisMatch = begun, MatchScope.gameNumber = begun, MatchScope.decides = False}}
  gs <- State.get
  let owners = Game.stillPlayingInOrder gs
      exempt = exemptFrom exemptions gs
      -- A melded permanent never reaches this: `splitComponents` above has
      -- already replaced it with its two component cards.
      isCard obj = case Object.source obj of
        Source.OfCard _ -> True
        _ -> False
      -- Tug of War's ruling (2022-10-07), the specific word over CR 123.5 on CR
      -- 730.2c's move: a commander's owner "removes all stickers from it", as
      -- newIncarnation does (Parun.StickerSpec's "CR 730.2c"). Nor do its
      -- counters come along (Skullbriar, the Walking Grave), by the same rulings
      -- (Parun.CommanderSpec's "CR 730.2c/730.5c Skullbriar").
      toCommandCard obj = (Object.newIncarnation obj) {Object.zone = Zone.Command}
      -- A plane or scheme no card represents is no card to start with.
      rebuilt = Map.filter (\obj -> isCard obj && Maybe.isJust (Object.identity obj)) (Map.withoutKeys (GameState.objects gs) exempt)
      -- CR 903.6 / 103.2c. Held back BEFORE the libraries are built, because rule
      -- 903.6 shuffles "the remaining cards of their deck".
      --
      -- CR 728.5a is satisfied by the ordering: `rebuilt` already drops
      -- `exempt`, so an exempted commander stays in exile (Parun.CommanderSpec's
      -- "CR 728.5a an exempted commander").
      commanderIds = Map.keysSet (Map.filterWithKey (\oid obj -> Foldable.elem (Object.owner obj) owners && Commander.isCommander oid gs) rebuilt)
      -- CR 313.2 / 730.2b: held back from CR 728.2's "all cards". Every vanguard:
      -- CR 902.1's one card per player is Parun.Legality's to judge.
      vanguardIds = Map.keysSet (Map.filterWithKey (\oid _ -> Vanguard.isVanguard oid gs) rebuilt)
      -- CR 315.3: held back as a vanguard is.
      conspiracyIds = Map.keysSet (Map.filterWithKey (\oid _ -> Conspiracy.isConspiracy oid gs) rebuilt)
      inCommandIds = Set.unions [commanderIds, vanguardIds, conspiracyIds]
      commandZoneCards = fmap toCommandCard (Map.restrictKeys rebuilt inCommandIds)
      -- CR 728.2 / 718.2: every Attraction card, wherever it was, and a
      -- Contraption card by the same reading of the Unstable FAQ. CR 730.2a's
      -- subgame pool holds only the decks.
      backedCards = fmap toCommandCard (Map.filterWithKey (\oid _ -> Maybe.isJust (Game.sideDeckBack oid gs)) (Map.withoutKeys rebuilt inCommandIds))
      -- CR 311.2 / 312.2 / 314.2 keep these in the command zone, and CR 728.2 /
      -- 103.3a start the new game with each in its owner's supplementary deck,
      -- face up or not.
      planarCards = fmap toCommandCard (Map.filterWithKey (\oid _ -> Plane.isPlanarCard oid gs) (Map.withoutKeys rebuilt inCommandIds))
      schemeCards = fmap toCommandCard (Map.filterWithKey (\oid _ -> Scheme.isScheme oid gs) (Map.withoutKeys rebuilt inCommandIds))
      supplementary = Set.unions [Map.keysSet backedCards, Map.keysSet planarCards, Map.keysSet schemeCards]
      -- CR 800.4n / 728.2: a departed player's ante card stayed in the game, and
      -- its owner has no library in the new one.
      strandedAnte = fmap (\obj -> (Object.newIncarnation obj) {Object.zone = Zone.Ante}) (Map.filter (\obj -> Object.zone obj == Zone.Ante && Foldable.notElem (Object.owner obj) owners) rebuilt)
      cards = fmap toLibraryCard (Map.withoutKeys rebuilt (Set.unions [inCommandIds, supplementary, Map.keysSet strandedAnte]))
      ownedIn pool pid = Seq.fromList (Map.keys (Map.filter (\obj -> Object.owner obj == pid) pool))
      libraryOf = ownedIn cards
      backedDecks kind = Map.filter (not . Seq.null) (Map.fromList (fmap (\pid -> (pid, ownedIn (Map.filterWithKey (\oid _ -> Game.sideDeckBack oid gs == Just kind) backedCards) pid)) owners))
      -- Keyed by who had a deck as well as by who owns a card in one, so an
      -- archenemy whose scheme deck moved into a subgame empty is still one
      -- (Archenemy.isArchenemy).
      decksOf old pool =
        Map.fromList
          (fmap (\pid -> (pid, ownedIn pool pid)) (filter (\pid -> Map.member pid old || not (Seq.null (ownedIn pool pid))) owners))
      -- CR 103.2a / 702.139b: every card headed for the library plus the
      -- commander held back from it. What stayed outside the game is not in it,
      -- nor is a supplementary deck, a vanguard or a conspiracy.
      deckCards = Map.union cards (Map.restrictKeys commandZoneCards commanderIds)
      printingOf obj = case Object.source obj of
        Source.OfCard printingId -> Just printingId
        _ -> Nothing
      startingDeckOf pid =
        Map.fromListWith
          (+)
          ( do
              obj <- Map.elems deckCards
              Monad.guard (Object.owner obj == pid)
              Just printingId <- [printingOf obj]
              pure (printingId, 1)
          )
      startingCardsOf pid = Set.fromList (Maybe.mapMaybe Object.identity (filter ((== pid) . Object.owner) (Map.elems deckCards)))
      withStartingDeck pid player =
        if Foldable.elem pid owners then player {Player.startingDeck = startingDeckOf pid, Player.startingCards = startingCardsOf pid} else player
  State.put
    gs
      { GameState.players = Map.mapWithKey withStartingDeck (GameState.players gs),
        GameState.objects = Map.unions [Map.restrictKeys (GameState.objects gs) exempt, cards, commandZoneCards, backedCards, planarCards, schemeCards, strandedAnte],
        GameState.library = Map.fromList (fmap (\pid -> (pid, libraryOf pid)) owners),
        GameState.sideDecks =
          Map.filter
            (not . Map.null)
            ( Map.fromList
                [ (SideDeck.Attraction, backedDecks SideDeck.Attraction),
                  (SideDeck.Contraption, backedDecks SideDeck.Contraption),
                  (SideDeck.Planar, decksOf (Game.sideDecksOf SideDeck.Planar gs) planarCards),
                  (SideDeck.Scheme, decksOf (Game.sideDecksOf SideDeck.Scheme gs) schemeCards)
                ]
            ),
        GameState.hand = Map.empty,
        GameState.graveyard = Map.empty,
        GameState.battlefield = Set.intersection exempt (GameState.battlefield gs),
        GameState.phasedOut = mempty,
        GameState.exile = Set.intersection exempt (GameState.exile gs),
        GameState.command = inCommandIds,
        -- CR 728.2 / 730.2: every card is rebuilt above, a seated player's ante
        -- card among the library cards, so no other old ante id survives.
        GameState.ante = Map.keysSet strandedAnte,
        GameState.turn =
          (GameState.turn gs)
            { TurnRegisters.stack = [],
              TurnRegisters.stackedIn = Map.empty
            }
      }
  -- Secret again until first cast in this game, as a hidden agenda is.
  State.modify' Conspiracy.keepCommandersSecret
  -- CR 728.1 / 103.2e / 315.2: the new game places its conspiracies again,
  -- before decks are shuffled, so one turned face up in the restarted game goes
  -- back face down and CR 702.106a asks a fresh name
  -- (`data/scenarios/conspiracy/`'s cr-728-1-702-106a).
  Foldable.for_ owners $ \pid -> do
    Foldable.for_ (filter (\oid -> fmap Object.owner (Map.lookup oid rebuilt) == Just pid) (Set.toAscList conspiracyIds)) (Restart.forPlayer pid () . Conspiracy.hideAgenda pid)
    Restart.forPlayer pid () (chooseConspiracies pid)
    State.modify' Conspiracy.keepCommandersSecret
    Restart.forPlayer pid () (exileBeforeShuffling pid)
  -- CR 103.1c after CR 728.1a's determination: a conspiracy stays in the
  -- command zone through a restart (CR 315.3), so it claims again.
  claimStartingPlayer
  -- CR 807.4b: from the starting player CR 103.1 settled.
  State.modify' GrandMelee.handOut
  countFirstTurn
  seated <- State.gets Game.stillPlayingInOrder
  -- Before the shuffle again: CR 728.1 and CR 730.2 each start a new game
  -- following rule 103.
  Mulligan.deckActions perform seated
  -- As the decks are shuffled (Tug of War's ruling, 2022-10-07).
  asides <- Traversable.for (foldMap (\(_, count) -> fmap ((,) count) seated) aside) (\(count, pid) -> (,) pid <$> Restart.forPlayer pid [] (setAside count pid))
  Foldable.for_ owners Event.shuffleLibrary
  -- CR 901.15c: the rebuild regrouped the planar cards by owner.
  State.modify' Planechase.gather
  -- CR 103.3a / 730.2a.
  Foldable.for_ owners (\pid -> Foldable.for_ [minBound .. maxBound] (\x -> Game.shuffleSideDeck x pid))
  -- CR 103.2b, after every starting deck is recorded above.
  Foldable.for_ seated (\pid -> Restart.forPlayer pid () (Companion.reveal pid))
  -- CR 103.2d, after CR 103.2b's reveal.
  drawStickerSheets seated
  -- CR 407.2, before CR 103.5's draws.
  anteFromLibraries seated
  takeGameStartActions perform seated
  Mulligan.openingHands perform seated
  Foldable.for_ aside (\(settle, _) -> Foldable.for_ asides (uncurry (putOutAside settle)))
  -- CR 103.7, after the opening hands (CR 901.5, 901.14a).
  Planechase.setStartingPlanes
  beginGame

-- CR 728.5: which of these objects a restart leaves where they are: cards in
-- exile, and permanents, a token among them (New Magic Game Plus;
-- docs/decisions/what-a-permanent-a-restart-leaves-on-the-battlefield-keeps.md).
-- Nothing else an exemption names gets through the rebuild (CR 111.6, 114.5).
exemptFrom :: Set.Set ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
exemptFrom exemptions gs =
  let isCard oid = case fmap Object.source (Map.lookup oid (GameState.objects gs)) of
        Just (Source.OfCard _) -> True
        _ -> False
      -- One lent by a player who has left is gone by now (Ante.repaid).
      present oid = Map.member oid (GameState.objects gs)
   in Set.union
        (Set.filter present (Set.intersection exemptions (GameState.battlefield gs)))
        (Set.filter isCard (Set.intersection exemptions (GameState.exile gs)))

-- Tug of War's "up to three permanent cards with different names": this player
-- looks through their library and sets aside that many, which are in no opening
-- hand or shuffle. Each stays an object of the game, so that it goes home
-- however the subgame ends (CR 730.5), but is listed in no library until
-- `putOutAside` runs. An answer with two cards of one name is asked again.
setAside :: Natural.Type.Natural -> PlayerId.PlayerId -> Game.Type.Game [ObjectId.ObjectId]
setAside count pid = do
  gs <- State.get
  let permanentCard oid = Foldable.any Engine.Card.isPermanentType (Projection.cardTypesOf oid gs)
      offered = filter permanentCard (Game.zoneMembers Zone.Library pid gs)
      distinct given = Event.differingKept (Target.objectDiffering (Set.singleton DifferentIn.Names) gs) given == given
      admitted given = Natural.length given <= count && distinct given
  Foldable.for_ offered (Event.look pid)
  chosen <-
    if Foldable.null offered
      then pure []
      else Game.chooseGroup (flip Foldable.elem) admitted offered (Prompt.Search (Decide.deciderFor pid gs) pid offered count)
  State.modify' (beginWith pid Set.empty)
  State.modify' (\g -> g {GameState.library = Map.adjust (Seq.filter (\oid -> Foldable.notElem oid chosen)) pid (GameState.library g)})
  pure chosen

-- Player.beganWith's one writer.
beginWith :: PlayerId.PlayerId -> Set.Set CardIdentity.CardIdentity -> GameState.GameState -> GameState.GameState
beginWith pid cards gs = gs {GameState.players = Map.adjust (\p -> p {Player.beganWith = cards}) pid (GameState.players gs)}

-- The cards `setAside` held go onto the battlefield at once, out of the library
-- (docs/decisions/where-the-cards-tug-of-war-puts-onto-a-battlefield-come-from.md).
-- One that can't enter stays there (CR 101.2, 303.4g), which is shuffled again,
-- and is none the winner may choose.
putOutAside :: Settle.Settle -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Game.Type.Game ()
putOutAside settle pid chosen = Restart.forPlayer pid () $ do
  held <- State.gets (\g -> filter (\oid -> Map.member oid (GameState.objects g)) chosen)
  Monad.unless (Foldable.null held) $ do
    State.modify' (\g -> g {GameState.library = Map.insertWith (flip (<>)) pid (Seq.fromList held) (GameState.library g)})
    arrivals <- Foldable.fold <$> Event.changeZonesTogether settle (fmap (\oid -> (oid, Zone.Battlefield)) held)
    State.modify' $ \g ->
      let entered = filter (\oid -> Set.member oid (GameState.battlefield g)) (Foldable.toList arrivals)
       in beginWith pid (Set.fromList (Maybe.mapMaybe (\oid -> Game.lookupObject oid g >>= Object.identity) entered)) g
    left <- State.gets (Game.zoneMembers Zone.Library pid)
    Monad.when (Foldable.any (\oid -> Foldable.elem oid left) held) (Event.shuffleLibrary pid)

-- Who won, for what an effect says of the winner (CR 730.1b); nobody, if it was
-- a draw.
winnersOf :: Result.Result -> GameState.GameState -> Set.Set PlayerId.PlayerId
winnersOf result gs = case result of
  Result.Won winners -> Set.fromList (Foldable.toList winners)
  -- CR 104.2c.
  Result.TeamWon team -> Map.keysSet (Map.filter (== team) (Teams.unwrap (Game.teams gs)))
  Result.Drawn -> Set.empty

-- Tug of War's reward: the winner puts one of the cards they began the subgame
-- with on the battlefield onto this game's, out of the library the subgame
-- returned it to and before that is shuffled, wherever it ended the subgame (its
-- ruling of 2022-10-07). One that ended it in no library, as a commander in the
-- command zone does, is not offered.
putOneOut :: Settle.Settle -> ObjectId.ObjectId -> GameState.GameState -> Result.Result -> Game.Type.Game ()
putOneOut settle resolving finalSub result = do
  winners <- State.gets (\gs -> filter (\pid -> Set.member pid (winnersOf result gs)) (Game.stillPlayingInOrder gs))
  chosen <- Traversable.for winners $ \pid -> do
    gs <- State.get
    let began = foldMap Player.beganWith (Map.lookup pid (GameState.players finalSub))
        offered = filter (\oid -> maybe False (\x -> Set.member x began) (Game.lookupObject oid gs >>= Object.identity)) (Game.zoneMembers Zone.Library pid gs)
    Foldable.for_ offered (Event.look pid)
    Game.chooseAmong (\decider who -> Prompt.ChooseCardFromAmong decider who resolving) pid offered
  Monad.void (Event.changeZonesTogether settle (fmap (\oid -> (oid, Zone.Battlefield)) (Maybe.catMaybes chosen)))

-- CR 315.2 / 905.4: in a game rebuilt from cards (CR 728.1, 730.2), before
-- decks are shuffled. Each is spent from the pool as a wished-in card is (CR
-- 400.11b). Parun.SetupSpec's "conspiracies from the sideboard".
chooseConspiracies :: PlayerId.PlayerId -> Game.Type.Game ()
chooseConspiracies pid = do
  gs <- State.get
  let available = Map.mapKeys OutsideCard.InPool (Conspiracy.inSideboard pid gs)
      atMost = Foldable.sum (Map.elems available)
  Foldable.for_ (NonEmpty.nonEmpty (Map.toList available)) $ \candidates -> do
    answer <- Game.choose (Prompt.ChooseFromOutsideTheGame (Decide.deciderFor pid gs) pid candidates 0 atMost)
    Foldable.for_ (Event.settleOutside id available 0 atMost answer) $ \card -> case card of
      OutsideCard.InPool printingId -> do
        State.modify' (Event.spendFromPool pid printingId)
        createInCommandZone pid printingId >>= Conspiracy.hideAgenda pid
      OutsideCard.InAnotherGame _ -> pure ()

-- CR 607.2n / 103.3: in a game rebuilt from cards (CR 728.1, 730.2), this
-- player is offered the exile again (Parun.SetupSpec's "exiling before the
-- shuffle"). One question a name, its cards being one ability
-- (Parun.Legality.exiledBeforeGame). Which cards are offered is
-- docs/decisions/which-cards-a-rebuilt-game-offers-to-exile-before-shuffling.md.
-- Each is brought in as a wished-in card is (Event.bringUnlogged), so CR 730.5
-- puts one a subgame exiled into its owner's main-game library.
--
-- FILTERED, NOT TRUSTED: an answer naming a number the revealed cards cannot
-- exile between them (one or two for "three or more") is read as declining, the
-- prompt's bounds having no gap to state.
exileBeforeShuffling :: PlayerId.PlayerId -> Game.Type.Game ()
exileBeforeShuffling pid = do
  gs0 <- State.get
  let drafted = maybe True (RuleFamily.drafted . Format.rules) (GameSettings.format (MatchScope.settings (GameState.match gs0)))
      -- The first card of each name stands as the ability's source; how many
      -- there are is how many may be revealed.
      revealable =
        Map.fromListWith
          (\_ (exile, source, copies) -> (exile, source, copies + 1 :: Natural.Type.Natural))
          ( do
              oid <- Game.zoneMembers Zone.Library pid gs0
              Just face <- [Game.faceOf oid gs0]
              Just exile <- [Face.pregameExile face]
              pure (Face.name face, (exile, oid, 1))
          )
  Monad.when drafted . Foldable.for_ (Map.toAscList revealable) $ \(name, (exile, source, copies)) -> do
    gs <- State.get
    let available = Event.outsideOffer (PregameExile.filter exile) source pid gs
        offered = Foldable.sum (Map.elems available)
        atMost = maybe offered (min offered . (* copies)) (PregameExile.atMost exile)
    Foldable.for_ (NonEmpty.nonEmpty (Map.toList available)) $ \candidates ->
      Monad.when (Foldable.any (PregameExile.Engine.admits exile copies) [1 .. atMost]) $ do
        answer <- Game.choose (Prompt.ChooseFromOutsideTheGame (Decide.deciderFor pid gs) pid candidates 0 atMost)
        let chosen = Event.settleOutside id available 0 atMost answer
        Monad.when (PregameExile.Engine.admits exile copies (List.genericLength chosen)) $ do
          exiled <- Event.bringUnlogged (Zone.Exile, LibraryPosition.defaultValue) False pid chosen
          State.modify' (\g -> g {GameState.links = (GameState.links g) {Links.exiledBeforeGame = Foldable.foldl' (\linked oid -> Map.insert oid name linked) (Links.exiledBeforeGame (GameState.links g)) exiled}})

-- CR 407.2, through the zone-change funnel. Run after CR 103.1's starting
-- player is settled and before CR 103.5's draws. An empty library antes nothing.
-- Randomness and not a choice, so Prompt.RandomObject, filtered rather than
-- trusted. A random card of the shuffled library is distributed as one of the
-- deck (CR 103.3).
anteFromLibraries :: [PlayerId.PlayerId] -> Game.Type.Game ()
anteFromLibraries seated = do
  playing <- State.gets (GameSettings.ante . MatchScope.settings . GameState.match)
  let anteOne pid = do
        gs <- State.get
        drawn <- Game.drawAmong Prompt.RandomObject (Game.zoneMembers Zone.Library pid gs)
        Foldable.for_ drawn (\oid -> Event.changeZone Settle.none oid Zone.Ante)
  Monad.when playing (Foldable.for_ seated anteOne)

-- CR 103.2d / 123.2: three drawn at random from more than three; three or fewer
-- are all chosen. A limited player's "up to three" (CR 123.2b) is chosen as the
-- deck is built, so Deck.stickerSheets is that choice. Randomness, so
-- Prompt.RandomStickerSheet, filtered rather than trusted. CR 123.2a's ten
-- unique sheets are Parun.Legality.stickerSheets.
--
-- A sticker that stayed on its object through a restart goes on applying off a
-- sheet not drawn: CR 123.2c's access is read only by CR 123.3's choice. Whether
-- it stays is
-- docs/decisions/whether-a-card-a-restart-leaves-in-exile-keeps-its-stickers.md.
drawStickerSheets :: [PlayerId.PlayerId] -> Game.Type.Game ()
drawStickerSheets seated = Foldable.for_ seated $ \pid -> do
  gs <- State.get
  let brought = foldMap Player.stickerSheets (Map.lookup pid (GameState.players gs))
      slots = zipWith const [0 :: Natural.Type.Natural ..] (Foldable.toList brought)
  chosen <- if Foldable.length slots <= 3 then pure (Set.fromList slots) else Set.fromList <$> Game.drawDistinct Prompt.RandomStickerSheet 3 slots
  State.modify' (\g -> g {GameState.players = Map.adjust (\p -> p {Player.chosenStickerSheets = chosen}) pid (GameState.players g)})

-- CR 103.8, once the starting player and the options (Archenemy's shared team
-- turns, CR 904.2) are final.
countFirstTurn :: Game.Type.Game ()
countFirstTurn =
  State.modify' (\g -> g {GameState.turnsBegun = Turn.firstTurnBegun (MatchScope.settings (GameState.match g)) (GameState.seating g) (TurnRegisters.activePlayer (GameState.turn g))})

-- CR 103.1c, superseding CR 103.1's (or CR 728.1a's) determination. Several
-- such players are narrowed to one at random -- the card's own text, so
-- randomness and not a choice -- drawn from exactly those players, in turn
-- order. A rotation, not a reseat: the cyclic order is unchanged (Power Play's
-- 2014-05-29 ruling). `data/scenarios/conspiracy/`'s
-- cr-103-1c-two-power-plays scenarios.
claimStartingPlayer :: Game.Type.Game ()
claimStartingPlayer = do
  gs <- State.get
  -- CR 315.6: a conspiracy's controller is its owner, so the owner-indexed
  -- command zone is the controller's. The face the card shows (Game.faceOf),
  -- so a face-down conspiracy claims nothing (CR 315.5, 315.5b).
  let claims pid = Foldable.any (maybe False Face.claimsStartingPlayer . (\x -> Game.faceOf x gs)) (Game.zoneMembers Zone.Command pid gs)
  starter <- Game.drawAmong Prompt.RandomFirstPlayer (filter claims (Game.stillPlayingInOrder gs))
  Foldable.for_ starter (State.modify' . startWith)

-- The seats rotated so that this player takes the first turn.
startWith :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
startWith pid gs =
  gs
    { GameState.seating = Game.rotateTo pid (GameState.seating gs),
      GameState.turn = (GameState.turn gs) {TurnRegisters.activePlayer = pid}
    }

-- CR 103.1, once the starting player was already determined: the seats rotate as
-- claimStartingPlayer's do, and what newGame read off the first one is read
-- again (CR 807.4b, 103.8).
changeStartingPlayer :: PlayerId.PlayerId -> Game.Type.Game ()
changeStartingPlayer pid = do
  State.modify' (GrandMelee.handOut . startWith pid)
  countFirstTurn
  State.modify' (Event.recordEvent (GameEvent.StartingPlayerDetermined pid))

-- CR 806.3 / 807.3: a Free-for-All or Grand Melee game, which is any game on no
-- teams (every other variant has them, CR 808.1, 809.1, 810.1, 811.1); a team's
-- own order is its choice (CR 808.2). Randomness and not a choice, so
-- Prompt.RandomPlayer. The starting player (CR 103.1, the caller's) keeps the
-- first seat, the others drawn around them (Parun.GrandMeleeSpec's "CR 807.3",
-- Parun.SeatingSpec's "CR 806.3").
randomSeating :: Game.Type.Game ()
randomSeating = do
  gs <- State.get
  Monad.when (Map.null (Teams.unwrap (GameSettings.teams (MatchScope.settings (GameState.match gs))))) $
    case GameState.seating gs of
      [] -> pure ()
      starter : rest -> do
        drawn <- Game.drawDistinct Prompt.RandomPlayer (Natural.length rest) rest
        State.modify' (\g -> g {GameState.seating = starter : drawn})

-- CR 809.4. Randomness and not a choice, so Prompt.RandomFirstPlayer, drawn from
-- the emperors in turn order and filtered rather than trusted. A rotation, which
-- claimStartingPlayer still supersedes (CR 103.1c). Parun.EmperorSpec's
-- "CR 809.4".
randomEmperorFirst :: Game.Type.Game ()
randomEmperorFirst = do
  gs <- State.get
  let emperors = GameSettings.emperors (MatchScope.settings (GameState.match gs))
  drawn <- Game.drawAmong Prompt.RandomFirstPlayer (filter (Emperors.isEmperor emperors) (GameState.seating gs))
  Foldable.for_ drawn (State.modify' . startWith)

-- CR 808.4. Team vs. Team is a game between teams that is no other team variant
-- -- CR 800.2 allows one -- and CR 103.1b replaces the determination in an
-- Archenemy game, which CR 904.2 seats as Team vs. Team. One starting seat per
-- team, so Prompt.RandomFirstPlayer over those seats draws a team. A rotation,
-- which claimStartingPlayer still supersedes (CR 103.1c). Parun.TeamSpec's
-- "CR 808.4" cases.
randomTeamFirst :: Game.Type.Game ()
randomTeamFirst = do
  gs <- State.get
  let settings = MatchScope.settings (GameState.match gs)
      order = GameState.seating gs
      teamVsTeam =
        not (Map.null (Teams.unwrap (GameSettings.teams settings)))
          && not (GameSettings.twoHeadedGiant settings)
          && not (GameSettings.alternatingTeams settings)
          && Map.null (Emperors.unwrap (GameSettings.emperors settings))
          && not (Foldable.any (\x -> Archenemy.isArchenemy x gs) order)
  Monad.when teamVsTeam $ do
    drawn <- Game.drawAmong Prompt.RandomFirstPlayer (teamStarters (GameSettings.teams settings) order)
    Foldable.for_ drawn (State.modify' . startWith)

-- CR 808.4: each team's starting seat, in turn order. A team's seats run left
-- from its first seat after a non-teammate (Seating.openings), wrapping the turn
-- order; the seat at half the run's length is the center of an odd run and the
-- one left of an even run's midpoint, turn order going left. A team split
-- across the table, which Seating.misseated refuses, counts its run from its
-- first opening.
teamStarters :: Teams.Teams -> [PlayerId.PlayerId] -> [PlayerId.PlayerId]
teamStarters teams order =
  let opening = Map.fromListWith (\_ earlier -> earlier) (fmap (\(seat, team) -> (team, seat)) (Seating.openings teams order))
      starterOf team open =
        let run = Game.rotateTo open (filter ((== Just team) . Teams.teamOf teams) order)
         in Maybe.listToMaybe (drop (div (Foldable.length run) 2) run)
      starters = Map.elems (Map.mapMaybeWithKey starterOf opening)
   in filter (\x -> Foldable.elem x starters) order

-- CR 103.4 / CR 728.1 / CR 730.2.
--
-- A player who has already left is not reset, and keeps their entry in the map
-- so every Map.lookup naming them stays total. Which players are in the rebuilt
-- game is the rebuilt GameState.seating.
--
-- Takes the rebuilt game's settings and seat count rather than reading them off
-- the state it is rebuilding: CR 903.12f's life total turns on the REBUILT seat
-- count, which can be smaller (CR 728.1, 730.4). Takes the life modifier per
-- player because CR 902.4's number is read off a card in the command zone,
-- which a players map does not hold. A total the instruction beginning a
-- subgame states (Enter the Dungeon) replaces all of it.
resetPlayers :: GameSettings.GameSettings -> Int -> Maybe Natural.Type.Natural -> (PlayerId.PlayerId -> Integer) -> Map.Map PlayerId.PlayerId Player.Player -> Map.Map PlayerId.PlayerId Player.Player
resetPlayers settings seats stated lifeModifier players =
  let lifeOf pid player = maybe (startingLifeOf settings seats pid (Player.commander player) (lifeModifier pid)) toInteger stated
      reset pid player = case Player.status player of
        Status.Playing ->
          player
            { -- CR 903.7: Player.commander survives the rebuild.
              Player.life = lifeOf pid player,
              Player.startingLife = lifeOf pid player,
              Player.counters = Map.empty,
              -- CR 728.1 / 730.2: a NEW game, as for every tally below.
              Player.ringTemptations = 0,
              -- CR 702.179b.
              Player.speed = Nothing,
              Player.coolness = 0,
              -- CR 702.131c / 702.195b.
              Player.designations = Set.empty,
              -- CR 903.8 counts casts "that game". Player.commander is
              -- deliberately NOT reset beside it: rule 903.3's designation is an
              -- attribute of the card, a promoted one's too
              -- (docs/decisions/whether-a-promoted-commander-stays-one-in-a-new-game.md).
              Player.commanderCasts = Map.empty,
              -- CR 903.10a counts "over the course of the game".
              Player.commanderDamage = Map.empty,
              Player.psychicDamage = 0,
              -- CR 309.7. Player.dungeons is deliberately NOT reset beside it: the
              -- supply outside the game comes from the deck, which the restart
              -- reuses.
              --
              -- Player.outsideTheGame is NOT reset either: a wish spent it as
              -- it brought cards IN, so what is left is what stayed outside the
              -- game, which the restart (CR 728.2) does not reach.
              Player.completedDungeons = 0,
              Player.completedDungeonNames = Set.empty,
              -- CR 108.3b: counted this game.
              Player.givenOutside = Map.empty,
              -- The Unstable FAQ: "at the start of the game, put a CRANK!
              -- counter on Sprocket 3".
              Player.crankCounter = Designation.Sprocket3,
              -- CR 103.2b: startGameFromCards puts the reveal round again.
              Player.companions = Seq.empty,
              -- CR 103.2d: the new game draws again. Player.stickerSheets is
              -- NOT reset, for Player.dungeons' reason.
              --
              -- Nor is Player.draftNotes, unlike Player.gameNotes
              -- (docs/decisions/whether-a-restart-or-a-subgame-keeps-what-was-noted-during-the-draft.md).
              Player.chosenStickerSheets = Set.empty,
              Player.gameNotes = Map.empty,
              Player.secretNotes = Map.empty
            }
        Status.Departed _ -> player
   in Map.mapWithKey reset players

-- CR 728. `exempt` is CR 728.5's cards. Never emptyGame plus newGame, which
-- would lose the real cards. CR 728.4: the effect finishes resolving just before
-- the first turn's untap step with no player holding priority.
restartGame :: HandActionPerformer.HandActionPerformer -> Set.Set ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
restartGame perform exempt starter = do
  -- CR 728.1 / 104.1: the restarted game ends, so CR 708.9's end-of-game reveal
  -- is owed. The new game's log starts empty below, so the ended turn's log,
  -- these reveals included, is kept for the seats as History.endedGames.
  State.modify' Event.endOfGameReveals
  State.modify' $ \gs ->
    -- CR 728.1 / 728.1a: the players still in the game, in their seats.
    let order = Game.rotateTo starter (Game.stillPlayingInOrder gs)
        -- CR 728.1a. Read back off the rebuilt order, so the two can never
        -- disagree and this always names a seat: Game.rotateTo leaves an order
        -- alone when `starter` is not in it. Serra Avenger's ruling: the
        -- restarted game's turns are counted afresh, which blankGame does.
        first = Maybe.fromMaybe starter (Maybe.listToMaybe order)
     in ( Game.overTurn
            ( \registers ->
                registers
                  { TurnRegisters.stack = TurnRegisters.stack (GameState.turn gs),
                    TurnRegisters.stackedIn = TurnRegisters.stackedIn (GameState.turn gs)
                  }
            )
            -- CR 100.6a / 728.1: the SAME match, its options included: nothing in
            -- rule 728 turns one off, and CR 728.7 names one the restarted game
            -- is still using. startGameFromCards numbers the new game.
            (blankGame (GameState.match gs) order first)
        )
          { GameState.history = Game.blankHistory {History.endedGames = Map.singleton 0 (Turn.endings gs)},
            -- CR 728.2: startGameFromCards funnels these into the new libraries.
            GameState.objects = GameState.objects gs,
            GameState.library = GameState.library gs,
            GameState.hand = GameState.hand gs,
            GameState.graveyard = GameState.graveyard gs,
            GameState.battlefield = GameState.battlefield gs,
            GameState.phasedOut = GameState.phasedOut gs,
            GameState.exile = GameState.exile gs,
            GameState.command = GameState.command gs,
            GameState.ante = GameState.ante gs,
            GameState.sideDecks = GameState.sideDecks gs,
            -- A card outside the restarted game is still outside it.
            GameState.outsideObjects = GameState.outsideObjects gs,
            GameState.broughtIn = GameState.broughtIn gs,
            -- CR 728.2 involves only the cards in the game as it ended, so a
            -- card that left with its owner stays out, its ownership change
            -- still on record.
            GameState.departedCards = GameState.departedCards gs,
            -- Until startGameFromCards gives them back.
            GameState.loanedCards = GameState.loanedCards gs,
            -- The id, printing and timestamp supplies, so reused cards keep
            -- unique ids, and what is keyed by them.
            GameState.bookkeeping = inheritedBookkeeping (GameState.bookkeeping gs),
            GameState.outsideCopies = GameState.outsideCopies gs,
            GameState.loopInvolvement = GameState.loopInvolvement gs,
            -- CR 902.4: read off `gs`, where CR 313.2 has kept every vanguard card
            -- since the game began.
            GameState.players = resetPlayers (MatchScope.settings (GameState.match gs)) (Foldable.length order) Nothing (\x -> lifeModifierOf x gs) (GameState.players gs),
            -- CR 728.4: Engine's frames read this and unwind to the rebuilt turn 1
            -- rather than granting priority.
            GameState.restartSignal = RestartSignal.Restarted,
            -- `exiledWith` and `exilePiles` are kept for the CR 728.5 exemptions
            -- alone: an exempted card never left exile, so what put it there is
            -- still true of it, and CR 728.4's additional instructions are read
            -- after the rebuild. Every other entry names a card the rebuild
            -- shuffled into a library, a different object (CR 400.7).
            --
            -- `enteredWith` likewise for a permanent left on the battlefield,
            -- which never left it either (Parun.SetupSpec's "CR 400.7 a land a
            -- restart leaves").
            GameState.links =
              (inheritedLinks (GameState.links gs))
                { Links.enteredWith = Map.restrictKeys (Links.enteredWith (GameState.links gs)) exempt,
                  Links.exiledWith = Map.restrictKeys (Links.exiledWith (GameState.links gs)) exempt,
                  -- CR 406.4.
                  Links.exilePiles = Map.restrictKeys (Links.exilePiles (GameState.links gs)) exempt
                }
          }
  -- Karn Liberated's ruling, "No actions taken in the game that was restarted
  -- apply to the new game": every sticker comes off, a commander's included. A
  -- CR 728.5 card's stays:
  -- docs/decisions/whether-a-card-a-restart-leaves-in-exile-keeps-its-stickers.md.
  --
  -- What effects of the old game were still doing to a permanent left on the
  -- battlefield ends by the same ruling.
  State.modify' $ \gs ->
    let staying = exemptFrom exempt gs
        settled oid obj
          | Set.notMember oid staying = obj {Object.stickers = Seq.empty}
          | Object.zone obj == Zone.Battlefield = Object.endEffects obj
          | otherwise = obj
     in gs {GameState.objects = Map.mapWithKey settled (GameState.objects gs)}
  State.modify' commandStartingLife
  -- Another game of the match, which its banked cards begin in exile.
  banked <- State.state Bank.restart
  startGameFromCards perform (Set.union exempt banked) Nothing

-- CR 730.2: build a fresh subgame state from the parent's LIBRARY cards, plus
-- CR 730.2a's supplementary decks, CR 730.2b's vanguards and CR 730.2c's
-- commanders; startGameFromCards then builds the subgame's zones from that pool.
-- The id supplies are inherited from the parent, so every object the subgame
-- mints (CR 400.7) gets an id above every parent id -- funnelBack relies on that
-- for non-collision.
--
-- Rotating the turn order to begin with `starter` (CR 103.1), rather than only
-- setting activePlayer, is load-bearing: Engine.skipsDraw (CR 103.8a) tests the
-- HEAD of the turn order. Total: a `starter` outside the order leaves it alone,
-- and activePlayer is read back off the rotated order, so the two cannot
-- disagree.
subgameStateFrom :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
subgameStateFrom starter parent =
  let libIds =
        Set.fromList
          (Foldable.concatMap (\pid -> Foldable.toList (Map.findWithDefault Seq.empty pid (GameState.library parent))) (GameState.seating parent))
      -- CR 730.2b / 730.2c. The other command-zone residents -- an emblem, a
      -- conspiracy, and a dungeon a player has ventured into -- stay in the
      -- parent, but for `suppIds` below.
      --
      -- The parent's own copy is deliberately left where it is: the parent is
      -- untouched while the subgame runs (CR 730.1a), and funnelBack drops
      -- these ids from it and refunds them from the subgame.
      cmdIds = Set.filter (\oid -> Commander.isCommander oid parent || Vanguard.isVanguard oid parent) (GameState.command parent)
      -- CR 730.2a. The face-up Attractions, Contraptions, planes and schemes stay
      -- behind.
      suppIds = Game.supplementaryDeckIds parent
      movedObjects = Map.restrictKeys (GameState.objects parent) (Set.unions [libIds, cmdIds, suppIds])
      -- Invariant: `libIds` here and funnelBack's `oldLibIds` MUST compute the
      -- identical id set, and so must `cmdIds` and funnelBack's `oldCmdIds`.
      -- Both draw from the parent's FULL roster (GameState.seating), never
      -- narrowed to Game.stillPlayingInOrder as `order` below is (CR 730.4).
      -- funnelBack drops every id in that set from the parent's kept objects
      -- and refunds it only from what survived the subgame, so narrowing one
      -- side alone would silently destroy a still-playing player's library
      -- object.
      --
      -- A player who departs INSIDE the subgame is a separate concern, handled
      -- by funnelBack's `recovered` pass.
      order = Game.rotateTo starter (Game.stillPlayingInOrder parent)
      firstPlayer = Maybe.fromMaybe (TurnRegisters.activePlayer (GameState.turn parent)) (Maybe.listToMaybe order)
      -- CR 730.4: every main-game object but `movedObjects` is outside the
      -- subgame. Only objects cards represent: a token or an emblem is not a
      -- card and cannot be brought in (CR 400.11c).
      --
      -- The parent's OWN outsideObjects ride along for CR 730.6's nesting. This
      -- union is the only place the set can GROW; applyCrossings shrinks it once
      -- the game has ended, dropping the entries it hands one level further out.
      --
      -- Deliberately NOT scoped away from the parent's STACK: a wish can name
      -- the very spell whose resolution made the subgame, which CR 730.5 then
      -- finishes resolving. Parun.Engine.Resolve.liveBindings makes that
      -- resumption read the slots the resolution had filled
      -- (data/scenarios/outside-the-game's "CR 730.5 gameplay: a wish that takes
      -- the resolving Shahrazad itself").
      --
      -- CR 407.3: only the nine ante cards remove a card from the ante, so a
      -- main-game ante card is not offered.
      --
      -- CR 702.26b: a phased-out permanent is not offered and stays to phase in
      -- (Living Wish's ruling of 2007-09-16; Parun.OutsideTheGameSpec's
      -- "CR 702.26b/730.4 gameplay").
      outside =
        Map.union
          (Map.mapMaybe asOutside (Map.withoutKeys (GameState.objects parent) (Set.unions [libIds, cmdIds, suppIds, GameState.ante parent, Map.keysSet (GameState.phasedOut parent)])))
          (GameState.outsideObjects parent)
      -- CR 110.5's face-up/face-down status rides along with the printing: CR
      -- 708.2 makes the listed characteristics COPIABLE VALUES, not an effect CR
      -- 730.1b would stop (Parun.OutsideTheGameSpec's "CR 708.2/730.4 a
      -- manifested main-game sorcery").
      --
      -- A melded or merged permanent is ONE entry (CR 701.42a, 731.2): a wish
      -- names the permanent and never one of its cards. It is offered by its
      -- combined face or topmost component (CR 713.5c, 731.2a), and brings every
      -- card component with it (CR 713.8, CR 731.3; Parun.OutsideTheGameSpec's
      -- "CR 713.8/730.4 a wish cast in a subgame takes a melded main-game
      -- permanent"). One whose topmost component is a token is a token (CR
      -- 731.2d), and no card.
      asOutside obj =
        let source = Object.source obj
            components = Game.componentsOf source
            arriving
              | Seq.null components = case source of
                  Source.OfCard printingId -> [Game.componentCardOf obj printingId]
                  _ -> []
              | otherwise = Maybe.mapMaybe Game.cardOfComponent (Foldable.toList components)
         in case (Game.sourceIsToken source, Game.printingIdOfSource source, NonEmpty.nonEmpty arriving) of
              (False, Just printingId, Just cards) -> Just (OutsideObject.MkOutsideObject (Object.owner obj) printingId (Object.facing obj) cards)
              _ -> Nothing
   in -- CR 100.6a: the subgame is a separate GAME (CR 730.1a) but not a
      -- separate match, so it inherits the match, options included (CR 730.2,
      -- 730.2c), Engine.playSubgame having raised the subgame count before
      -- building this state. startGameFromCards numbers the new game.
      (blankGame (GameState.match parent) order firstPlayer)
        { -- CR 730.2a: startGameFromCards shuffles each supplementary deck.
          GameState.sideDecks = GameState.sideDecks parent,
          -- The id, printing and timestamp supplies, inherited so every object
          -- the subgame mints gets an id above every parent id, and what is
          -- keyed by them.
          GameState.bookkeeping = inheritedBookkeeping (GameState.bookkeeping parent),
          GameState.outsideCopies = GameState.outsideCopies parent,
          GameState.links = inheritedLinks (GameState.links parent),
          GameState.objects = movedObjects,
          -- CR 902.4 / CR 730.2b / CR 103.4e: read off the PARENT, whose command
          -- zone still holds every vanguard card and whose scheme deck is the one
          -- moving in.
          GameState.players = resetPlayers (MatchScope.settings (GameState.match parent)) (Foldable.length order) (Scratch.subgame (GameState.scratch parent) >>= PlaySubgame.startingLife . snd) (\x -> lifeModifierOf x parent) (GameState.players parent),
          GameState.outsideObjects = outside,
          -- CR 730.2c / 903.6: startGameFromCards keeps these here.
          GameState.command = cmdIds
        }

-- CR 730.4a: the main game loses the cards the subgame brought in. Applying
-- them once the subgame has ended is exact rather than late: the main game was
-- discontinued throughout (CR 730.1a), so replaying GameState.broughtIn in
-- crossing order produces the same events, last known information (CR 608.2h) and
-- trigger order, and CR 730.5 holds the triggered abilities until the main game
-- resumes anyway.
--
-- Unlike rule 800.4a's objects, which leave at ONE INSTANT, these crossed at
-- different moments of the subgame, so this is a RUNNING fold, each crossing
-- reading the state the ones before it left behind. That is gameplay-visible
-- twice over:
--
--   * the last known information of the SECOND crossing must be projected on a
--     board the FIRST has already left: after an anthem crosses, the creature it
--     pumped crosses with its own power.
--
--   * each event is recorded AFTER its own crossing's deletion and BEFORE the
--     next one's, so Event.recordEvent's CR 603.10 sample of the battlefield
--     (Snapshots.battlefieldWhenTriggered) still holds every later crossing.
--     Sampling after the whole batch would hide a main-game permanent that was
--     there when the first card left, and owes a trigger.
--
-- So no Event.simultaneouslyPure: each crossing takes its own event group and CR
-- 603.10a's look-back triggers read them as a sequence rather than as one event.
--
-- An id that is not one of this game's own objects came from further out (CR
-- 730.6): it is dropped from THIS game's outsideObjects and appended to THIS
-- game's broughtIn, so the frame one level out applies it.
applyCrossings :: GameState.GameState -> GameState.GameState -> GameState.GameState
applyCrossings finalSub parent =
  let crossed = Foldable.toList (GameState.broughtIn finalSub)
      isOurs oid = Map.member oid (GameState.objects parent)
      (mine, further) = List.partition isOurs crossed
      -- Read against `g`, the running state as THIS card crosses, so CR 608.2h's
      -- record and CR 604.2's handover are what was true at this instant, and the
      -- handed-over set is then frozen
      -- (docs/decisions/whether-a-lingering-static-effects-set-is-fixed-as-its-permanent-leaves.md).
      --
      -- The events LAST, so that Event.recordEvent's CR 603.10 sample is of the
      -- board immediately after this card left and before the next one does. The
      -- event names the zone the card left (CR 730.4a).
      --
      -- Battlefield MEMBERSHIP rather than Object.zone: the two differ only for
      -- a phased-out permanent (CR 702.26d), which subgameStateFrom never
      -- offers.
      --
      -- CR 708.9's reveal is recorded in the LeftTheGame's own group, ahead of
      -- it, and CR 701.3d's unattachment between them (Parun.FaceDownSpec's "CR
      -- 708.9 the Witness draws when a subgame takes a face-down permanent").
      cross g oid =
        let gone = Event.leaveTheGame g g oid
            left zone = GameEvent.LeftTheGame (LeftTheGame.MkLeftTheGame oid zone GameExit.IntoSubgame (Event.leavingSeen g oid))
            recordLeft zone = Event.simultaneouslyPure (\g1 -> Foldable.foldl' (flip Event.recordEvent) g1 (Event.leavingReveals g oid <> Maybe.maybeToList (Event.leavingUnattachment g oid) <> [left zone]))
         in if Set.member oid (GameState.battlefield g)
              then recordLeft Zone.Battlefield (Event.fileBoardBefore g gone)
              else case fmap Object.zone (Map.lookup oid (GameState.objects g)) of
                Just zone -> recordLeft zone gone
                -- Unreachable: `mine` holds only ids GameState.objects answered
                -- for, and no id crosses twice -- Event.bringInFrom drops the
                -- entry it spent, so a second wish cannot reach the same card.
                Nothing -> gone
      applied = Foldable.foldl' cross parent mine
   in applied
        { GameState.outsideObjects = Map.withoutKeys (GameState.outsideObjects applied) (Set.fromList further),
          GameState.broughtIn = GameState.broughtIn applied <> Seq.fromList further
        }

-- Alchemy's "perpetually" across a subgame: `before` is the main game as the
-- subgame began and `after` the same game with every card home. An object gone
-- from it is followed to each of its cards by identity (CR 108.3), whether CR
-- 730.2 or a wish (CR 730.4a) took it into the subgame.
-- docs/decisions/whether-a-perpetual-effect-follows-a-card-home-from-a-subgame.md.
-- Commander enchantment likewise
-- (docs/decisions/which-moves-commander-enchantment-follows.md).
followHome :: GameState.GameState -> GameState.GameState -> GameState.GameState
followHome before after =
  let cardsIn = fmap (fmap snd . Ante.cardsOf) . GameState.objects
      home = Map.fromListWith Set.union (foldMap (\(oid, cards) -> fmap (\card -> (card, Set.singleton oid)) cards) (Map.toList (cardsIn after)))
      gone = Map.withoutKeys (cardsIn before) (Map.keysSet (GameState.objects after))
      follow gs oid cards = case foldMap (\card -> Map.findWithDefault Set.empty card home) cards of
        arrivals | Set.null arrivals -> gs
        arrivals -> Carry.keptHome oid arrivals (Carry.perpetuated oid arrivals gs)
   in Map.foldlWithKey' follow after gone

-- CR 104.3: who lost a finished game: everyone in it but the winners. No one
-- lost a drawn one (Ruff, Underdog Champ's ruling).
losersOf :: GameState.GameState -> [PlayerId.PlayerId]
losersOf gs = case GameState.result gs of
  Just (Result.Won winners) -> filter (\pid -> Foldable.notElem pid winners) (GameState.seating gs)
  Just (Result.TeamWon team) -> filter (\pid -> Teams.teamOf (Game.teams gs) pid /= Just team) (GameState.seating gs)
  Just Result.Drawn -> []
  Nothing -> []

-- Who won a finished game, if one player did.
soleWinnerOf :: GameState.GameState -> Maybe PlayerId.PlayerId
soleWinnerOf gs = case GameState.result gs of
  Just (Result.Won (pid NonEmpty.:| [])) -> Just pid
  _ -> Nothing

-- CR 730.5: each player's traditional cards in the subgame, in every zone but
-- its command zone, go into their main-game library, which playSubgame then
-- shuffles. Phased-out permanents are included for free: CR 702.26d leaves one
-- in GameState.objects with its zone unchanged. CR 730.5c moves commanders in
-- the command zone back to the main-game one.
--
-- The parent's objects are untouched except for the ones CR 730.2 / 730.2c
-- moved into the subgame, which are dropped and refunded from what the subgame
-- ended with. `oldLibIds` and `oldCmdIds` span the parent's full seating roster
-- and must stay identical to subgameStateFrom's `libIds` and `cmdIds`; see
-- there. Returned cards keep their subgame ids, all above the parent supply, so
-- Map.union cannot collide; the supplies advance to the subgame high-water
-- mark, and past it for each card a melded permanent's split minted (CR 713.8).
--
-- A departure inside a multiplayer subgame (CR 800.1) reaches CR 800.4a's
-- Departure.objectsLeaveWith, which deletes every object that player owned in
-- the subgame -- leaving `returned` nothing to funnel back for them but CR
-- 800.4n's ante cards. `recovered` and `recoveredCmd` restore exactly that set
-- from the parent's pre-subgame copies.
--
-- The guard is on the card's OWNER, not on the id merely being missing from
-- `finalSub`: CR 400.7 mints a fresh id on every zone change, so a missing
-- `movedIds` id is the ordinary case for a card that is alive under a new id.
-- Nothing but objectsLeaveWith deletes every card a player owns, so its firing
-- is the only thing that can need recovering. An effect that removes cards
-- (Parun.Engine.Removal) leaves its owner others, and a ban that did not is
-- applied to the main game too (Removal.afterSubgame).
--
-- Owner-absence rather than `Departure.continuesAfterDeparture finalSub`: that
-- reads seating at the END of the subgame, which an in-subgame restart
-- rewrites, while objectsLeaveWith's gate was decided at departure time. A
-- departed owner stays absent from `finalSub`'s objects through any number of
-- restarts, and a player who merely decks out in a two-player subgame is not
-- absent, objectsLeaveWith never firing there. An owner moves only by CR
-- 407.3's ownership changers and a loan (Ante.lend), so outside them an absent
-- owner implies this `oid` is missing. CR 800.4n's ante cards are the
-- exception, and a card its departed owner had lent: `ownersPresentInSub` skips
-- them, and a card that survived is returned from the subgame rather than
-- rebuilt (`survived`).
funnelBack :: GameState.GameState -> GameState.GameState -> GameState.GameState
funnelBack finalSub parent =
  let -- CR 730.5 / CR 713.8. The fresh ids are threaded off the MERGED supply, so
      -- a component can collide with neither game's objects, and
      -- Bookkeeping.nextObjectId below is the advanced supply, not that merge.
      -- Only the subgame's pool is split: rule 730.5 leaves the parent's
      -- battlefield untouched (CR 730.1a), and no melded permanent can sit in the
      -- parent zones `recovered` draws from.
      supply = max (Bookkeeping.nextObjectId (GameState.bookkeeping parent)) (Bookkeeping.nextObjectId (GameState.bookkeeping finalSub))
      -- A card lent for the rest of the subgame goes back to its owner.
      (lentObjects, nextId) = splitComponents supply (GameState.objects finalSub)
      subObjects = fmap (Ante.returned finalSub) lentObjects
      -- A melded permanent never reaches this: `splitComponents` replaced it.
      isCard obj = case Object.source obj of
        Source.OfCard _ -> True
        _ -> False
      -- Tug of War's ruling (2022-10-07), "No counters, stickers, or other effects
      -- from the subgame move back into the main game", on CR 730.5c's move.
      toCommandCard obj = (Object.newIncarnation obj) {Object.zone = Zone.Command}
      -- CR 730.5: the library funnel skips this wholesale, and CR 730.5a, 730.5b
      -- and 730.5c take back out of it exactly the face-up planes and schemes,
      -- the vanguards and the commanders. Anything else that ended there ceases
      -- to exist.
      subCmdIds = GameState.command finalSub
      -- CR 730.5a: each of these began the subgame in a supplementary deck
      -- (subgameStateFrom's `suppIds`), and goes back to it, turned face down.
      subBacked = Map.filterWithKey (\oid obj -> isCard obj && Maybe.isJust (Game.sideDeckBack oid finalSub)) (Map.withoutKeys subObjects subCmdIds)
      -- One no card represents was in no deck.
      represented obj = isCard obj && Maybe.isJust (Object.identity obj)
      subPlanar = Map.filterWithKey (\oid obj -> represented obj && Plane.isPlanarCard oid finalSub) subObjects
      subSchemes = Map.filterWithKey (\oid obj -> represented obj && Scheme.isScheme oid finalSub) subObjects
      backFromSub =
        fmap
          toCommandCard
          (Map.filterWithKey (\oid obj -> isCard obj && (Commander.isCommander oid finalSub || Vanguard.isVanguard oid finalSub)) (Map.restrictKeys subObjects subCmdIds))
      oldLibIds =
        Set.fromList
          (Foldable.concatMap (\pid -> Foldable.toList (Map.findWithDefault Seq.empty pid (GameState.library parent))) (GameState.seating parent))
      -- The same expression as subgameStateFrom's `cmdIds`; see the invariant note
      -- there. Dropped from the parent and refunded from the subgame -- into the
      -- command zone by `backFromSub` if the card is still there (CR 730.5c), and
      -- into the library by `returned` if it ended the subgame anywhere else (CR
      -- 730.5).
      oldCmdIds = Set.filter (\oid -> Commander.isCommander oid parent || Vanguard.isVanguard oid parent) (GameState.command parent)
      oldSuppIds = Game.supplementaryDeckIds parent
      movedIds = Set.unions [oldLibIds, oldCmdIds, oldSuppIds]
      -- CR 800.4n: a departed owner's ante cards stay in the subgame, so they
      -- are not evidence the owner is still in it. Nor is one they had lent.
      ownersPresentInSub = Set.fromList (fmap Object.owner (filter (\obj -> Object.zone obj /= Zone.Ante) (Map.elems lentObjects)))
      removedByDeparture oid = case Map.lookup oid (GameState.objects parent) of
        Nothing -> False
        Just obj -> Set.notMember (Object.owner obj) ownersPresentInSub
      -- CR 730.5 / 407.3: a card whose owner changed in the subgame and that left
      -- it with that owner (GameState.departedCards). The main game does not name
      -- that owner, so it is rebuilt from the parent under the owner it left with.
      departedOwners =
        Map.fromList
          ( do
              obj <- Map.elems (GameState.departedCards finalSub)
              (owner, (_, identity)) <- Ante.ownedCardsOf obj
              pure (identity, Ante.lastingOwner finalSub owner identity)
          )
      ownerLeftWith obj = Object.identity obj >>= (\x -> Map.lookup x departedOwners)
      leftWithNewOwner oid = Maybe.isJust (Map.lookup oid (GameState.objects parent) >>= ownerLeftWith)
      departedIds = Set.filter (\oid -> removedByDeparture oid || leftWithNewOwner oid) movedIds
      fromParent ids = fmap (\obj -> maybe obj (\owner -> obj {Object.owner = owner}) (ownerLeftWith obj)) (Map.restrictKeys (GameState.objects parent) ids)
      -- CR 800.4n / 730.5: a departed owner's card still in the subgame -- an
      -- ante card, whoever owns it now (CR 407.2, 407.3) -- goes home from the
      -- subgame under its owner, and is not rebuilt from the parent as well.
      -- The subgame's copy of a parent card shares its identity. One that came
      -- in from outside the subgame needs no such care: a main-game card's
      -- original is gone (applyCrossings), and a sideboard card is spent from
      -- the pool below.
      identitiesInSub = Set.fromList (Maybe.mapMaybe Object.identity (filter isCard (Map.elems subObjects)))
      survived oid = case Map.lookup oid (GameState.objects parent) >>= Object.identity of
        Just identity -> Set.member identity identitiesInSub
        Nothing -> False
      recoveredIds = Set.filter (not . survived) departedIds
      returned = fmap toLibraryCard (Map.filter isCard (Map.withoutKeys subObjects (Set.unions [subCmdIds, Map.keysSet subBacked, Map.keysSet subPlanar, Map.keysSet subSchemes])))
      -- Exposed whatever the parent saw: the card had this id in the subgame's
      -- library too, where a seat may have seen it.
      recovered = fmap ((\obj -> obj {Object.exposed = True}) . toLibraryCard) (fromParent (Set.difference recoveredIds (Set.union oldCmdIds oldSuppIds)))
      -- A supplementary deck whose owner departed inside the subgame, for
      -- `recoveredCmd`'s reason.
      recoveredSupp = fromParent (Set.intersection recoveredIds oldSuppIds)
      backTo sub isKind = fmap toCommandCard (Map.union sub (Map.filterWithKey (\oid _ -> isKind oid parent) recoveredSupp))
      backedBack = backTo subBacked (\oid g -> Maybe.isJust (Game.sideDeckBack oid g))
      planarBack = backTo subPlanar Plane.isPlanarCard
      schemesBack = backTo subSchemes Scheme.isScheme
      ownedIn pool pid = Seq.fromList (Map.keys (Map.filter (\obj -> Object.owner obj == pid) pool))
      -- CR 901.15c: the communal planar deck takes back every planar card,
      -- whoever turned it up last (Planechase.turnUpTop).
      planarDecksBack
        | GameSettings.singlePlanarDeck (MatchScope.settings (GameState.match parent)) = fmap (const (Seq.fromList (Map.keys planarBack))) (Game.sideDecksOf SideDeck.Planar parent)
        | otherwise = Map.mapWithKey (\pid _ -> ownedIn planarBack pid) (Game.sideDecksOf SideDeck.Planar parent)
      backKind oid = Foldable.asum [Game.sideDeckBack oid finalSub, Game.sideDeckBack oid parent]
      backedDecks kind = Map.filter (not . Seq.null) (Map.fromList (fmap (\pid -> (pid, ownedIn (Map.filterWithKey (\oid _ -> backKind oid == Just kind) backedBack) pid)) (GameState.seating parent)))
      -- To the zone it left the parent from, not to a library: CR 730.1b keeps
      -- the subgame's departure from meaning anything in the main game.
      recoveredCmd = fmap toCommandCard (fromParent (Set.intersection recoveredIds oldCmdIds))
      allReturned = Map.union returned recovered
      toCommand = Map.union backFromSub recoveredCmd
      libraryOf pid = Seq.fromList (Map.keys (Map.filter (\obj -> Object.owner obj == pid) allReturned))
      keptParentObjects = Map.withoutKeys (GameState.objects parent) movedIds
      -- CR 400.11b / 730.5: a card a wish inside the subgame took out of a
      -- player's sideboard pool goes into their main-game library above. So the
      -- pool that comes back is the SUBGAME's, which already spent it; keeping
      -- the parent's would leave that card in the library and still outside the
      -- game at once.
      --
      -- Only that field, Player.givenOutside beside it and Player.commander, an attribute of the card
      -- (docs/decisions/whether-a-promoted-commander-stays-one-in-a-new-game.md),
      -- by CR 730.1b. What the subgame hands back differs from the parent's by the
      -- cards it spent, gave away (Event.giveOutside), put out there
      -- (Event.putOutside) or removed from the match (Removal.removeNamed), and
      -- `conspiraciesBack` refunds chooseConspiracies'.
      --
      -- A player who DEPARTED inside the subgame keeps the parent's pool
      -- instead, less what survived it (below): CR 800.4a's departure took
      -- every card they had wished in back OUT of the game (CR 400.11b). Where
      -- it goes then the CR does not say. The pool it came from is parun's
      -- choice, being exactly "outside the game" for a card with an owner (CR
      -- 400.11a).
      --
      -- This arm restores only what the sideboard road spent (CR 400.11a, CR
      -- 400.11c). A card the same player took from the MAIN GAME instead
      -- (Event.bringInFrom) comes back nowhere: CR 730.4a took it out of the
      -- main game and CR 800.4a out of the subgame before CR 730.5's funnel ran
      -- (Parun.SetupSpec's "CR 730.4a/800.4a a main-game card a departed player
      -- wished in"). CR 800.4n's ante cards are the exception: they stay in the
      -- subgame and come home in `returned`, so the pool gives up each one the
      -- subgame brought in from it (`keptInSub`).
      --
      -- Pooling a maindeck card here would make it fetchable by a later
      -- MAIN-GAME wish and corrupt CR 100.4a's combined deck-and-sideboard
      -- accounting.
      --
      -- What the departed player gave or was given out there stands (CR 108.3b):
      -- `ungiven` is their pool as it would be without it, for `spendKept`.
      carriedPools = Map.mapWithKey carryPool (GameState.players parent)
      -- CR 400.11a / 730.5: a card this player brought in from their pool
      -- during the subgame (minted above the parent's id supply, so with a
      -- serial no parent card has) that survived it, whoever owns it now.
      startedAt = Word64.toNatural (ObjectId.unwrap (Bookkeeping.nextObjectId (GameState.bookkeeping parent)))
      keptInSub pid =
        Map.fromListWith
          (+)
          ( do
              obj <- Map.elems returned
              Just identity <- [Object.identity obj]
              Monad.guard (CardIdentity.startingOwner identity == pid)
              Monad.guard (CardIdentity.serial identity >= startedAt)
              Just printingId <- [Game.printingIdOfSource (Object.source obj)]
              pure (printingId, 1 :: Natural.Type.Natural)
          )
      -- The parent's count less the copies spent in the subgame that are still
      -- in it; a spent copy that left with the player is back in the pool.
      spendKept pid subPool printingId n =
        let spent = Natural.minusSaturating n (Map.findWithDefault 0 printingId subPool)
         in Natural.minusSaturating n (min spent (Map.findWithDefault 0 printingId (keptInSub pid)))
      carryPool pid player = case Map.lookup pid (GameState.players finalSub) of
        Nothing -> player
        Just inSub -> case Player.status inSub of
          Status.Departed _ ->
            let given = Player.givenOutside inSub
                adjusted sign = Map.filter (> 0) . Map.map Integer.toNaturalSaturating . Map.unionWith (+) (fmap (* sign) given) . fmap toInteger
                ungiven = adjusted (-1) (Player.outsideTheGame inSub)
                -- What the subgame took out of the match stays out of it, a
                -- card given there among it.
                taken printingId = Map.findWithDefault 0 printingId (Removal.takenSince parent finalSub pid)
                untaken = Map.filter (> 0) . Map.mapWithKey (\printingId n -> Natural.minusSaturating n (taken printingId))
             in player {Player.commander = Player.commander inSub, Player.givenOutside = givenBack inSub player, Player.outsideTheGame = untaken (adjusted 1 (Map.mapWithKey (spendKept pid ungiven) (Player.outsideTheGame player)))}
          Status.Playing -> player {Player.commander = Player.commander inSub, Player.givenOutside = givenBack inSub player, Player.outsideTheGame = Map.unionWith (+) (Player.outsideTheGame inSub) (conspiraciesBack pid)}
      -- A game enclosing the parent counts the subgame's gifts too.
      givenBack inSub player = Map.unionWith (+) (Player.givenOutside inSub) (Player.givenOutside player)
      -- CR 730.5 / 400.11a: a conspiracy this player put into the subgame's
      -- command zone from their sideboard goes back to it. Only the sideboard can
      -- have put one there: CR 730.2 moves no main-game conspiracy in, and CR
      -- 315.3 lets nothing bring one. A departed player's is refunded by
      -- `spendKept`, since `returned` never holds the command zone.
      conspiraciesBack pid =
        Map.fromListWith
          (+)
          ( do
              (oid, obj) <- Map.toList (Map.restrictKeys (GameState.objects finalSub) subCmdIds)
              Monad.guard (Object.owner obj == pid)
              Monad.guard (Conspiracy.isConspiracy oid finalSub)
              Just printingId <- [Game.printingIdOfSource (Object.source obj)]
              pure (printingId, 1 :: Natural.Type.Natural)
          )
      objectsBack = Map.unions [allReturned, toCommand, backedBack, planarBack, schemesBack, keptParentObjects]
      -- A card the main game lent stays lent, unless the subgame changed its
      -- owner for good (CR 407.3).
      ownersIn objects = Map.fromList (fmap (\(owner, (_, identity)) -> (identity, owner)) (foldMap Ante.ownedCardsOf objects))
      stillLent identity _ = Map.lookup identity (ownersIn objectsBack) == Map.lookup identity (ownersIn (GameState.objects parent))
   in parent
        { GameState.objects = objectsBack,
          GameState.loanedCards = Map.filterWithKey stillLent (GameState.loanedCards parent),
          GameState.players = carriedPools,
          GameState.library = Map.fromList (fmap (\pid -> (pid, libraryOf pid)) (GameState.seating parent)),
          -- CR 730.5a; Engine.playSubgame shuffles them.
          GameState.sideDecks =
            Map.filter
              (not . Map.null)
              ( Map.fromList
                  [ (SideDeck.Attraction, backedDecks SideDeck.Attraction),
                    (SideDeck.Contraption, backedDecks SideDeck.Contraption),
                    (SideDeck.Planar, planarDecksBack),
                    (SideDeck.Scheme, Map.mapWithKey (\pid _ -> ownedIn schemesBack pid) (Game.sideDecksOf SideDeck.Scheme parent))
                  ]
              ),
          -- CR 730.5b / 730.5c.
          GameState.command = Set.union (Set.difference (GameState.command parent) oldCmdIds) (Map.keysSet toCommand),
          -- CR 708.9 / 702.106e: the subgame's end-of-game reveals, for the seats.
          GameState.history =
            (GameState.history parent)
              { History.endedGames = Map.insertWith (flip (<>)) (TurnRegisters.turnNumber (GameState.turn parent)) (Turn.endings finalSub) (History.endedGames (GameState.history parent))
              },
          GameState.bookkeeping =
            (GameState.bookkeeping parent)
              { Bookkeeping.nextObjectId = nextId,
                -- The returned cards name their printings by id, so the entries
                -- those ids name have to come back too. Union is unambiguous: the
                -- subgame INHERITED the table and the counter whole from `parent`,
                -- and minted every new id above the parent's.
                Bookkeeping.printings = KnownPrintings.fromMap (Map.union (KnownPrintings.byId (Bookkeeping.printings (GameState.bookkeeping finalSub))) (KnownPrintings.byId (Bookkeeping.printings (GameState.bookkeeping parent)))),
                Bookkeeping.printingIds = Map.union (Bookkeeping.printingIds (GameState.bookkeeping finalSub)) (Bookkeeping.printingIds (GameState.bookkeeping parent)),
                Bookkeeping.lookedUp = Set.union (Bookkeeping.lookedUp (GameState.bookkeeping finalSub)) (Bookkeeping.lookedUp (GameState.bookkeeping parent)),
                Bookkeeping.referenceNames = Map.union (Bookkeeping.referenceNames (GameState.bookkeeping finalSub)) (Bookkeeping.referenceNames (GameState.bookkeeping parent)),
                Bookkeeping.referenceCards = Map.union (Bookkeeping.referenceCards (GameState.bookkeeping finalSub)) (Bookkeeping.referenceCards (GameState.bookkeeping parent)),
                Bookkeeping.nextPrintingId = max (Bookkeeping.nextPrintingId (GameState.bookkeeping parent)) (Bookkeeping.nextPrintingId (GameState.bookkeeping finalSub)),
                Bookkeeping.nextTimestamp = max (Bookkeeping.nextTimestamp (GameState.bookkeeping parent)) (Bookkeeping.nextTimestamp (GameState.bookkeeping finalSub)),
                -- CR 104.4b: the subgame's events are not a stretch during which the
                -- parent's players could not act -- they were playing the subgame.
                -- Restarted, so the main game resumes owing nobody a choice.
                Bookkeeping.sinceQuestion = LoopTally.empty,
                Bookkeeping.sinceChoice = LoopTally.empty
              },
          GameState.match =
            (GameState.match parent)
              { -- CR 100.6a / 730.6: a subgame the subgame itself started is still a
                -- subgame of this match. subgameStateFrom inherited the parent's
                -- raised value, so the deeper tally is the larger.
                MatchScope.subgamesThisMatch = max (MatchScope.subgamesThisMatch (GameState.match parent)) (MatchScope.subgamesThisMatch (GameState.match finalSub)),
                -- CR 730.1a: the main game resumes as itself (its gameNumber), with
                -- the games the subgame began on the match's books.
                MatchScope.gamesThisMatch = max (MatchScope.gamesThisMatch (GameState.match parent)) (MatchScope.gamesThisMatch (GameState.match finalSub)),
                -- The subgame began with the parent's.
                MatchScope.removals = MatchScope.removals (GameState.match finalSub),
                MatchScope.banked = MatchScope.banked (GameState.match finalSub),
                -- docs/decisions/whether-a-subgame-is-a-game-of-the-match-for-losses-and-snap-judgment.md.
                MatchScope.losses = Map.unionWith (+) (MatchScope.losses (GameState.match finalSub)) (Map.fromList (fmap (\pid -> (pid, 1)) (losersOf finalSub))),
                MatchScope.wonBy = Foldable.asum [MatchScope.wonBy (GameState.match finalSub), Monad.guard (MatchScope.decides (GameState.match finalSub)) *> soleWinnerOf finalSub]
              }
        }
