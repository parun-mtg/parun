{-# LANGUAGE Safe #-}

-- Minting an object into a zone: a fresh card, a conjured card, an emblem
-- (CR 114), or a stand-in the loop may divert.
module Parun.Engine.Event.Mint where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Event.Copy as Copy
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.AttackChoice as AttackChoice
import qualified Parun.Types.BlockChoice as BlockChoice
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.DeferredLot as DeferredLot
import qualified Parun.Types.EntryRefusal as EntryRefusal
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Source as Source
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- Insert a freshly-built object into `dest` under a new id and timestamp, and
-- return that id. The common tail of changeZone (a moved incarnation) and
-- createTokens (a token from nothing). `mkObj` receives the fresh timestamp so the
-- object records when it entered (CR 613.7d). The Moved event is emitted by the
-- CALLER: only it knows which state the CR 608.2h snapshot must be taken against.
--
-- `position` is CR 401.2's end for a LIBRARY destination and is inert for every
-- other one; see Game.insertIntoZone, which is the only thing that reads it.
placeObject :: PlayerId.PlayerId -> (Timestamp.Timestamp -> Object.Object) -> Zone.Zone -> LibraryPosition.LibraryPosition -> Game.Type.Game ObjectId.ObjectId
placeObject pid mkObj dest position = do
  gs <- State.get
  let (newId, gs1) = Game.freshObjectId gs
      (ts, gs2) = Game.freshTimestamp gs1
      obj = mkObj ts
      gs3 = gs2 {GameState.objects = Map.insert newId obj (GameState.objects gs2)}
  State.put (Game.insertIntoZone dest position pid newId gs3)
  pure newId

-- Mint a CARD -- an object backed by Source.OfCard -- straight into a zone,
-- with no zone change, because it was in no zone to leave.
--
-- Two roads reach it and they are not the same rule. CR 400.11c's wish brings in
-- a card the player already owned outside the game, which rule 400.11 says is
-- not a zone; Alchemy's conjure creates a card that was in nobody's deck, which
-- no rule of the CR covers at all. Both end here, and sharing
-- this function is what keeps the two from drifting.
--
-- Not routed through Event.changeZone for that shared reason: a zone change
-- would announce a departure from a zone the card was never in.
-- docs/decisions/whether-conjuring-a-card-is-a-zone-change.md.
--
-- The MATERIALIZATION only. A battlefield destination is an entry as well, and
-- CR 616.1's loop and the CR 603.6a scan run after this rather than inside it --
-- see conjureOntoBattlefield, which is the one caller passing that zone.
--
-- `position` is CR 401.2's end for a LIBRARY destination and inert elsewhere,
-- placeObject's own note; Game.insertIntoZone is the only reader.
--
-- Sickness.Sick either way: CR 302.6 asks whether the permanent has been under
-- its controller's control continuously since their most recent turn began, and
-- a card minted straight onto the battlefield has not; one minted into any other
-- zone is settled by the entry that eventually puts it there.
--
-- `under` is CR 110.2a's controller for a BATTLEFIELD mint -- "if an effect
-- instructs a player to put an object onto the battlefield, that object enters
-- the battlefield under that player's control" -- and Nothing for every other
-- zone, where CR 110.2 leaves the object no controller to record.
--
-- `tapped` is CR 110.5b's status, supplied by the caller rather than defaulted
-- here for createTokens' reason: a card tapped after the mint would sit untapped
-- for the instant its own CR 616.1 loop and the CR 603.6a scan of its entry read
-- it. Inert for every other zone, CR 110.5d denying a card outside the
-- battlefield a status at all, and every road but conjureOntoBattlefield's hands
-- it the rule's untapped default.
mintCard :: PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> PrintingId.PrintingId -> Zone.Zone -> LibraryPosition.LibraryPosition -> TapState.TapState -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
mintCard pid under printingId dest position tapped gs =
  let (oid, gs1) = Game.freshObjectId gs
      (ts, gs2) = Game.freshTimestamp gs1
      obj = (Game.cardObject oid pid printingId dest ts) {Object.enteredUnder = under, Object.tapped = tapped}
   in ( oid,
        Game.insertIntoZone
          dest
          position
          pid
          oid
          gs2 {GameState.objects = Map.insert oid obj (GameState.objects gs2)}
      )

-- CR 707.13 / 400.11: a copy of this printing created outside the game, owned
-- by the player told to create it (CR 112.2a). In `objects` and
-- GameState.outsideCopies, in no zone's membership; Object.zone holds
-- Zone.Graveyard as a placeholder that every reader on the offer and cast road
-- bypasses through Game.zoneOf.
mintOutside :: PlayerId.PlayerId -> PrintingId.PrintingId -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
mintOutside pid printingId gs =
  let (oid, gs1) = Game.freshObjectId gs
      (ts, gs2) = Game.freshTimestamp gs1
      obj = Object.new pid (Source.OfCardCopy printingId) Zone.Graveyard ts
   in ( oid,
        gs2
          { GameState.objects = Map.insert oid obj (GameState.objects gs2),
            GameState.outsideCopies = Set.insert oid (GameState.outsideCopies gs2)
          }
      )

-- CR 707.2: the copiable values of this printing, read off a counterfactual
-- board holding a copy of it minted outside the game (mintOutside), which is
-- thrown away with the read: what a copy of a reference card copies.
outsideSnapshot :: PlayerId.PlayerId -> PrintingId.PrintingId -> GameState.GameState -> PC.ProjectedCharacteristics
outsideSnapshot pid printingId gs = let (oid, board) = mintOutside pid printingId gs in Copy.copiedSnapshot oid board

-- | CR 108.1: the reference card of this name, interned, provided the filter
-- admits it -- an answer outside what the filter admits is not taken.
admittedReferenceCard :: Filter.Type.Filter Keyword.Type.Keyword -> Maybe Integer -> CardName.CardName -> Game.Type.Game (Maybe PrintingId.PrintingId)
admittedReferenceCard predicate amount answer = do
  found <- Game.lookUpCard answer
  g <- State.get
  pure $ do
    printingId <- found
    card <- Game.cardOfPrinting printingId g
    Monad.guard (Projection.referenceAdmits (Game.teams g) amount predicate card)
    Just printingId

-- Alchemy's conjure keyword action: create the given card out of nothing and put
-- it into the conjuring player's zone.
--
-- DIGITAL-ONLY, so there is no rule to cite -- data/comprehensive-rules.txt has
-- no "conjure". What the CR settles is what this is NOT: CR 111.1's token is
-- not a card, where a conjured object is one, so this interns a Printing and
-- mints Source.OfCard rather than Source.OfToken, and the result is castable
-- and shufflable like any other card.
--
-- Here rather than in Parun.Engine.Resolve, createEmblem's placement: the mint is
-- what the two roads into mintCard share, and an opcode arm is not the place to
-- decide what an object minted from a card looks like.
--
-- CR 800.4d: "If an object that would be owned by a player who has left the game
-- would be created in any zone, it isn't created." A conjured card is owned by
-- the conjuring player, so a departed one creates nothing -- and the check is
-- ahead of Game.intern, since a printing interned for a card that is never
-- minted is a row nothing points at. Not CR 800.4b's third sentence
-- (createTokens cites the second): that rule leaves the object in its current
-- zone, and a conjured card is in no zone to remain in.
--
-- Nothing is this funnel's word for a card that was not created, the empty Seq's
-- twin in Create.conjureOntoBattlefield.
--
-- `copied` is the CR 707.2 snapshot the minted card carries at layer 1a, and it
-- is Nothing for every conjure that names its card outright: a card written out
-- in the card file is its own copiable values. A DUPLICATE hands one over
-- (Parun.Types.ConjureCards.Duplicate), because what is duplicated is the named
-- object's copiable values rather than the card printed under it -- a Clone
-- copying an Ornithopter duplicates as an Ornithopter. Written to
-- Object.duplicate rather than stamped through Binding.setCopy: they are the
-- card's own values, so every incarnation keeps them (CR 400.7 forgets a
-- stamp), and Game.copyStampOf reads them wherever a stamp is read, so the two
-- cannot disagree about what a copy is.
conjure :: PlayerId.PlayerId -> Card.Type.Card -> Maybe PC.ProjectedCharacteristics -> Zone.Zone -> LibraryPosition.LibraryPosition -> Game.Type.Game (Maybe ObjectId.ObjectId)
conjure pid card copied dest position = do
  gs <- State.get
  if Foldable.notElem pid (Game.stillPlaying gs)
    then pure Nothing
    else do
      printingId <- State.state (Game.intern (Printing.ofCard card))
      oid <- State.state (mintCard pid Nothing printingId dest position TapState.Untapped)
      Foldable.for_ copied (markDuplicate oid)
      -- Toralf's Disciple's ruling (2024-11-08): a conjured card is "put" into
      -- its zone.
      Record.recordExiled True dest [oid]
      pure (Just oid)

-- Write a duplicate's CR 707.2 snapshot onto an object already minted, the one
-- line `conjure` above and `Create.conjureOntoBattlefield` share. Between the
-- mint and the entry for the battlefield road, so CR 616.1's loop and CR
-- 603.6a's trigger scan read the duplicated values rather than the printed ones.
--
-- Not written where the minted card has those values already: a stamp is one
-- set of values, and would hide the card's other half or face
-- (docs/decisions/whether-a-duplicate-of-a-two-sided-card-has-both-sides.md).
-- What the snapshot leaves out, and what it is of a face-down or prototyped
-- permanent:
-- docs/decisions/whether-a-duplicate-keeps-the-originals-perpetual-changes.md,
-- docs/decisions/what-a-duplicate-of-a-face-down-or-prototyped-permanent-is.md.
markDuplicate :: ObjectId.ObjectId -> PC.ProjectedCharacteristics -> Game.Type.Game ()
markDuplicate oid snapshot =
  State.modify' $ \g ->
    if Copy.copiedSnapshot oid g == snapshot
      then g
      else g {GameState.objects = Map.adjust (\o -> o {Object.duplicate = Just snapshot}) oid (GameState.objects g)}

-- CR 114.2: a player gets an emblem with the given abilities, put into the
-- command zone and both owned and controlled by them. CR 613.7a: its entry
-- timestamp is what the projection reads when ordering the continuous effect of
-- any static ability it carries.
--
-- Here rather than in Parun.Engine.Resolve, because there are two minting sites
-- and only one of them is an opcode: Effect.CreateEmblem is what a CARD says,
-- and Parun.Engine.Ring.tempt is what CR 701.54c says. An emblem built two ways
-- would be an emblem that could differ.
--
-- Inert per-incarnation fields (an emblem is never tapped, damaged or
-- countered): harmless, nothing reads them here. `enteredUnder = Nothing` is
-- what makes Projection.defaultControllerOf answer the owner, which is CR
-- 109.4c and so CR 114.2's last sentence.
--
-- CR 800.4d's roster read, the conjure funnels above and Create.createTokens
-- make the same one. An emblem is an object (CR 109.1) owned by the player who
-- gets it (CR 114.2), so a departed one gets nothing -- and the check is ahead
-- of Game.intern, since a printing interned for an emblem that is never minted
-- is a row nothing points at. Not CR 800.4b's third sentence (the token
-- funnel cites the second): that rule speaks of the battlefield and the stack, and an
-- emblem goes to the command zone.
--
-- Nothing is this funnel's word for an emblem that was not created, `conjure`'s
-- above; both callers already discarded the id. Inline rather than delegating
-- the mint to a second top-level name, which is conjureOntoBattlefield's reason:
-- the project writes no export lists, so that name would be a public door past
-- the check.
--
-- Neither road into this funnel hands it a departed player: Ring.tempt's is a
-- resolving controller, who by CR 800.4a controls nothing once they have left,
-- and Effect.CreateEmblem's players are read through Players.resolution, whose
-- roster is the players still in the game. So the guard is reachable only by
-- driving the funnel -- which is what Parun.EventSpec's "CR 800.4d no emblem is
-- created for a player who has left the game" does, as the conjure and token
-- cases beside it do.
createEmblem :: PlayerId.PlayerId -> Card.Type.Card -> Game.Type.Game (Maybe ObjectId.ObjectId)
createEmblem pid card = do
  gs <- State.get
  if Foldable.notElem pid (Game.stillPlaying gs)
    then pure Nothing
    else do
      -- An emblem's characteristics are effect-defined (CR 114.3), so its entry is
      -- minted here rather than coming from a deck -- interned once for the one
      -- object it backs, and carrying no print-level data because an emblem is not
      -- a card (CR 114.5).
      emblemId <- State.state (Game.intern (Printing.ofCard card))
      Just <$> placeObject pid (Object.newSettled pid (Source.OfEmblem emblemId) Zone.Command) Zone.Command LibraryPosition.defaultValue

-- Run `body`, a creation with these CR 508.4 / 509.4 riders, marking the lots
-- it defers inside enteringAtOnce with them. Answers the tokens it deferred,
-- which its caller leaves to enteringAtOnce's `afterEntry` to put into combat.
deferringRiders :: Maybe AttackChoice.AttackChoice -> Maybe BlockChoice.BlockChoice -> Game.Type.Game a -> Game.Type.Game (a, Set.Set ObjectId.ObjectId)
deferringRiders attacking blocking body = do
  before <- State.gets (fmap Seq.length . Scratch.deferredLots . GameState.scratch)
  result <- body
  case before of
    Nothing -> pure (result, Set.empty)
    Just n -> do
      lots <- State.gets (Maybe.fromMaybe Seq.empty . Scratch.deferredLots . GameState.scratch)
      let (earlier, own) = Seq.splitAt n lots
          ridden = fmap (\lot -> lot {DeferredLot.attacking = attacking, DeferredLot.blocking = blocking}) own
      State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.deferredLots = Just (earlier <> ridden)}})
      pure (result, Set.fromList (Foldable.concatMap DeferredLot.tokens own))

-- Run `body` with enteringAtOnce's scope suspended, so the tokens it creates
-- enter before it goes on: a caller that acts on the tokens it creates.
enteringNow :: Game.Type.Game a -> Game.Type.Game a
enteringNow body = do
  saved <- State.gets (Scratch.deferredLots . GameState.scratch)
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.deferredLots = Nothing}})
  result <- body
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.deferredLots = saved}})
  pure result

-- The zone change divertEntry asks the redirects about: the entering object, from
-- the zone it leaves to the battlefield.
enteringFrom :: Zone.Zone -> ObjectId.ObjectId -> ProposedEvent.ProposedEvent
enteringFrom from oid = ProposedEvent.WouldChangeZone (ZoneChange.MkZoneChange oid oid from Zone.Battlefield) Nothing LibraryPosition.defaultValue False

-- An entry a CR 614.6 redirect took, which runEntry has placed when minted.
isDiverted :: EntryRefusal.EntryRefusal -> Bool
isDiverted refusal = case refusal of
  EntryRefusal.Diverted {} -> True
  EntryRefusal.Unpaid -> False
  EntryRefusal.Unhosted -> False
  EntryRefusal.Prohibited -> False

-- A minted object a redirect took is put straight into the redirect's zone. CR
-- 614.6: the modified event occurs, so the arrival is logged as
-- recordMintedArrival's pseudo-move, which a trigger naming an origin does not
-- see (Ketramose, the New Dawn), nor one printing "from anywhere" (The War
-- Doctor), and one asking no origin does (Stonebinder's Familiar). Proved by
-- the scenario hallowed-moonlight-exiles-a-card-conjured-onto-the-battlefield. A
-- token there ceases to exist by CR 111.7.
placeDiverted :: ObjectId.ObjectId -> Zone.Zone -> LibraryPosition.LibraryPosition -> Game.Type.Game ()
placeDiverted oid zone position = do
  placed <- State.gets (Game.lookupObject oid)
  Foldable.for_ placed $ \obj -> do
    State.modify' $ \g ->
      let g1 = Game.removeFromZones oid g
          arrived = (Object.newIncarnation obj) {Object.zone = zone}
       in Game.insertIntoZone zone position (Object.owner obj) oid g1 {GameState.objects = Map.insert oid arrived (GameState.objects g1)}
    -- A land played from outside the game (Create.playFromOutside) is the one
    -- object placed here that was not created.
    Record.recordMintedArrival (Maybe.isNothing (Object.landPlayedBy obj)) zone oid

-- CR 614.1a on the two roads that MINT onto the battlefield: an object whose
-- EntryRewrite.PayToEnter went unpaid, or whose ExileFromGraveyard with
-- `orGraveyard` could not exile its count, never entered, so it is removed --
-- as is one that became an Aura with nothing to enchant, which CR 303.4g's last
-- sentence says "isn't created".
-- A refused token (Astral Dragon's copy of Heart of Yavimaya) never passes
-- through its owner's graveyard, where it would cease to exist (CR 704.5d).
-- Nothing in data/cards/ could tell: each ability reading what is "put into a
-- graveyard from anywhere" reads a card or its own source. No card there
-- conjures onto the battlefield a card carrying either row, which would stay in
-- the graveyard.
unmake :: ObjectId.ObjectId -> Game.Type.Game ()
unmake oid = State.modify' (Game.deleteObject oid)
