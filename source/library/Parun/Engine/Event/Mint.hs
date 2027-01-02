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
import qualified Parun.Engine.Binding as Binding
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
import qualified Parun.Types.ExileLooker as ExileLooker
import qualified Parun.Types.ExiledCopy as ExiledCopy
import qualified Parun.Types.Face as Face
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
import qualified Parun.Types.TokenCopy as TokenCopy
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- Insert a freshly-built object into `dest` under a new id and timestamp (CR
-- 613.7d). The Moved event is emitted by the CALLER: only it knows which state
-- the CR 608.2h snapshot must be taken against.
--
-- `position` is CR 401.2's end for a LIBRARY destination, inert elsewhere.
placeObject :: PlayerId.PlayerId -> (Timestamp.Timestamp -> Object.Object) -> Zone.Zone -> LibraryPosition.LibraryPosition -> Game.Type.Game ObjectId.ObjectId
placeObject pid mkObj dest position = do
  gs <- State.get
  let (newId, gs1) = Game.freshObjectId gs
      (ts, gs2) = Game.freshTimestamp gs1
      obj = mkObj ts
      gs3 = gs2 {GameState.objects = Map.insert newId obj (GameState.objects gs2)}
  State.put (Game.insertIntoZone dest position pid newId gs3)
  pure newId

-- Mint a CARD straight into a zone, with no zone change, because it was in no
-- zone to leave: CR 400.11c's wish, or Alchemy's conjure. Not routed through
-- Event.changeZone, which would announce a departure:
-- docs/decisions/whether-conjuring-a-card-is-a-zone-change.md.
--
-- The MATERIALIZATION only: for a battlefield destination, CR 616.1's loop and
-- the CR 603.6a scan run after this, and read `tapped` (CR 110.5b, 110.5d).
-- `position` is CR 401.2's end for a LIBRARY destination, inert elsewhere, and
-- `under` CR 110.2a's controller for a BATTLEFIELD mint, Nothing elsewhere (CR
-- 110.2).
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
-- by the player told to create it (CR 112.2a), in no zone's membership.
-- Object.zone holds Zone.Graveyard as a placeholder: the offer and cast road
-- must read Game.zoneOf instead.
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

-- CR 707.2 / 101.1: a copy created in exile, owned by its creator (CR 112.2a)
-- and standing there while it has suspend (Prepare.copyStands;
-- docs/decisions/what-tokens-created-in-exile-are.md).
--
-- On its front face, whichever the original showed (CR 712.6a). Values that are
-- the card's own are left to the card, whose every face may then be cast (CR
-- 712.8b; split-into-three-parts-casts-a-copy-as-its-back-face); only others
-- are stamped.
--
-- No zone-change event, and none of a token's creation: see the decision.
mintExiledCopy :: PlayerId.PlayerId -> Card.Type.Card -> TokenCopy.TokenCopy -> Game.Type.Game ObjectId.ObjectId
mintExiledCopy pid card copied = do
  printingId <- State.state (Game.intern (Printing.ofCard card))
  gs <- State.get
  let (front, back) = case (TokenCopy.face copied, TokenCopy.turned copied) of
        (Just _, Just turned) -> (turned, Just (TokenCopy.values copied))
        (_, turned) -> (TokenCopy.values copied, turned)
      stamped
        | front == outsideSnapshot pid printingId gs = Map.empty
        | otherwise = Binding.setTurnedCopy back (Binding.setOwnCopy front Map.empty)
      copy ts = (Object.new pid (Source.OfCardCopy printingId) Zone.Exile ts) {Object.bindings = stamped, Object.exiledCopy = Just ExiledCopy.Suspended}
  placeObject pid copy Zone.Exile LibraryPosition.defaultValue

-- CR 707.2: the copiable values of this printing, read off a counterfactual
-- board that is thrown away with the read.
outsideSnapshot :: PlayerId.PlayerId -> PrintingId.PrintingId -> GameState.GameState -> PC.ProjectedCharacteristics
outsideSnapshot pid printingId gs = let (oid, board) = mintOutside pid printingId gs in Copy.copiedSnapshot oid board

-- CR 707.2 / 712.8b: outsideSnapshot of the printing showing its face `name`.
outsideSnapshotOf :: PlayerId.PlayerId -> CardName.CardName -> PrintingId.PrintingId -> GameState.GameState -> PC.ProjectedCharacteristics
outsideSnapshotOf pid name printingId gs =
  let (oid, board) = mintOutside pid printingId gs
   in Copy.copiedSnapshot oid board {GameState.objects = Map.adjust (\o -> o {Object.face = Just name}) oid (GameState.objects board)}

-- | CR 108.1: the reference card of this name, interned, provided the filter
-- admits it.
admittedReferenceCard :: Filter.Type.Filter Keyword.Type.Keyword -> Maybe Integer -> CardName.CardName -> Game.Type.Game (Maybe PrintingId.PrintingId)
admittedReferenceCard predicate amount answer = do
  found <- Game.lookUpCard answer
  g <- State.get
  pure $ do
    printingId <- found
    card <- Game.cardOfPrinting printingId g
    Monad.guard (Projection.referenceAdmits (Game.teams g) amount predicate card)
    Just printingId

-- Alchemy's conjure keyword action: create the given card out of nothing and
-- put it into the conjuring player's zone. DIGITAL-ONLY, so there is no rule to
-- cite. A conjured object is a card, not CR 111.1's token.
--
-- CR 800.4d: a departed player conjures nothing. Checked ahead of Game.intern,
-- which would otherwise leave a printing nothing points at.
--
-- `copied` is the CR 707.2 snapshot of a DUPLICATE, and Nothing for a conjure
-- that names its card. Written to Object.duplicate rather than stamped through
-- Binding.setCopy: they are the card's own values, so every incarnation keeps
-- them (CR 400.7 forgets a stamp).
--
-- `concealed` exiles it face down for these players alone to look at (CR 406.3),
-- before the arrival is recorded, so no watcher sees it face up. Nothing for
-- every other conjure.
conjure :: PlayerId.PlayerId -> Card.Type.Card -> Maybe PC.ProjectedCharacteristics -> Zone.Zone -> LibraryPosition.LibraryPosition -> Maybe (Set.Set PlayerId.PlayerId) -> Game.Type.Game (Maybe ObjectId.ObjectId)
conjure pid card copied dest position concealed = do
  gs <- State.get
  if Foldable.notElem pid (Game.stillPlaying gs)
    then pure Nothing
    else do
      printingId <- State.state (Game.intern (Printing.ofCard card))
      oid <- State.state (mintCard pid Nothing printingId dest position TapState.Untapped)
      Foldable.for_ copied (markDuplicate oid)
      Foldable.for_ concealed $ \lookers -> State.modify' (conceal lookers oid)
      -- Toralf's Disciple's ruling (2024-11-08): a conjured card is "put" into
      -- its zone.
      Record.recordPlaced True dest [oid]
      pure (Just oid)

-- CR 406.3: a card minted into exile lies face down there, for these players
-- alone to look at.
conceal :: Set.Set PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
conceal lookers oid gs = gs {GameState.objects = Map.adjust (\o -> o {Object.exiledFaceDown = True, Object.exileLookers = Set.map ExileLooker.ThePlayer lookers}) oid (GameState.objects gs)}

-- Write a duplicate's CR 707.2 snapshot onto an object already minted. Between
-- the mint and the entry for the battlefield road, so CR 616.1's loop and CR
-- 603.6a's trigger scan read the duplicated values.
--
-- Not written where the minted card has those values already, on either face of
-- a double-faced card or as one half of it on the stack (CR 709.3b, 721.3b): a
-- stamp is one set of values, and would hide the card's other half or face. So
-- a duplicate of a permanent with its back face up shows its front (CR 712.6a),
-- and one of a spell cast as an Omen is the omen card (CR 721.4,
-- docs/decisions/whether-a-duplicate-of-a-two-sided-card-has-both-sides.md).
-- What the snapshot leaves out, and what it is of a face-down or prototyped
-- permanent:
-- docs/decisions/whether-a-duplicate-keeps-the-originals-perpetual-changes.md,
-- docs/decisions/what-a-duplicate-of-a-face-down-or-prototyped-permanent-is.md.
markDuplicate :: ObjectId.ObjectId -> PC.ProjectedCharacteristics -> Game.Type.Game ()
markDuplicate oid snapshot =
  State.modify' $ \g ->
    let onObject f = g {GameState.objects = Map.adjust f oid (GameState.objects g)}
        faces = foldMap (fmap (Just . Face.name) . Foldable.toList . Card.Type.faces) (Game.cardOf oid g)
        ownValues = fmap (\shown -> Copy.copiedSnapshot oid (onObject (\o -> o {Object.face = shown}))) (Nothing : faces)
     in if Foldable.elem snapshot ownValues
          then g
          else onObject (\o -> o {Object.duplicate = Just snapshot})

-- CR 114.2: a player gets an emblem with the given abilities, its timestamp CR
-- 613.7a's. `enteredUnder = Nothing` makes the owner its controller (CR 109.4c).
--
-- CR 800.4d: an emblem is an object (CR 109.1) owned by the player who gets it,
-- so a departed one gets nothing, checked ahead of Game.intern as in `conjure`.
-- The mint is inline: a second top-level name would be a public door past the
-- check.
--
-- Neither road here hands it a departed player: Ring.tempt's (CR 701.54c) is a
-- resolving controller (CR 800.4a), and Effect.CreateEmblem's are read through
-- Players.resolution. (Parun.EventSpec's "CR 800.4d no emblem is created for a
-- player who has left the game")
createEmblem :: PlayerId.PlayerId -> Card.Type.Card -> Game.Type.Game (Maybe ObjectId.ObjectId)
createEmblem pid card = do
  gs <- State.get
  if Foldable.notElem pid (Game.stillPlaying gs)
    then pure Nothing
    else do
      -- CR 114.3, 114.5: interned for the one object it backs, with no
      -- print-level data.
      emblemId <- State.state (Game.intern (Printing.ofCard card))
      Just <$> placeObject pid (Object.newSettled pid (Source.OfEmblem emblemId) Zone.Command) Zone.Command LibraryPosition.defaultValue

-- A plane or scheme that is in no deck, face up in the command zone under this
-- owner (CR 311.2, 314.2). Object.identity stays Nothing, no card representing it
-- (Seek Bolas's Counsel's ruling, 2019-11-12). Turning it up is the caller's next
-- instruction, so nothing is recorded. CR 800.4d, as in `createEmblem`.
makeFaceUp :: PlayerId.PlayerId -> Card.Type.Card -> Game.Type.Game (Maybe ObjectId.ObjectId)
makeFaceUp pid card = do
  gs <- State.get
  if Foldable.notElem pid (Game.stillPlaying gs)
    then pure Nothing
    else do
      printingId <- State.state (Game.intern (Printing.ofCard card))
      Just <$> placeObject pid (Object.newSettled pid (Source.OfCard printingId) Zone.Command) Zone.Command LibraryPosition.defaultValue

-- Run `body`, a creation with these CR 508.4 / 509.4 riders, marking the lots
-- it defers inside enteringAtOnce with them. Answers the tokens it deferred,
-- which its caller leaves to enteringAtOnce to put into combat.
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
-- enter before it goes on.
enteringNow :: Game.Type.Game a -> Game.Type.Game a
enteringNow body = do
  saved <- State.gets (Scratch.deferredLots . GameState.scratch)
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.deferredLots = Nothing}})
  result <- body
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.deferredLots = saved}})
  pure result

-- The zone change divertEntry asks the redirects about.
enteringFrom :: Zone.Zone -> ObjectId.ObjectId -> ProposedEvent.ProposedEvent
enteringFrom from oid = ProposedEvent.WouldChangeZone (ZoneChange.MkZoneChange oid oid from Zone.Battlefield) Nothing LibraryPosition.defaultValue False

-- An entry a CR 614.6 redirect took, which runEntry has placed when minted.
isDiverted :: EntryRefusal.EntryRefusal -> Bool
isDiverted refusal = case refusal of
  EntryRefusal.Diverted {} -> True
  EntryRefusal.Unpaid -> False
  EntryRefusal.Unhosted -> False
  EntryRefusal.Prohibited -> False
  EntryRefusal.Merged _ -> False

-- A minted object a redirect took is put straight into the redirect's zone. CR
-- 614.6: the modified event occurs, so the arrival is logged as
-- recordMintedArrival's pseudo-move, which a trigger naming an origin does not
-- see, nor one printing "from anywhere", and one asking no origin does. A token
-- there ceases to exist by CR 111.7.
-- (hallowed-moonlight-exiles-a-card-conjured-onto-the-battlefield)
placeDiverted :: ObjectId.ObjectId -> Zone.Zone -> LibraryPosition.LibraryPosition -> Game.Type.Game ()
placeDiverted oid zone position = do
  placed <- State.gets (Game.lookupObject oid)
  Foldable.for_ placed $ \obj -> do
    State.modify' $ \g ->
      let g1 = Game.removeFromZones oid g
          arrived = (Object.newIncarnation obj) {Object.zone = zone}
       in Game.insertIntoZone zone position (Object.owner obj) oid g1 {GameState.objects = Map.insert oid arrived (GameState.objects g1)}
    -- A land played from outside the game is the one object placed here that
    -- was not created.
    Record.recordMintedArrival (Maybe.isNothing (Object.landPlayedBy obj)) zone oid

-- CR 614.1a on the two roads that MINT onto the battlefield: an object whose
-- EntryRewrite.PayToEnter went unpaid, or whose ExileFromGraveyard with
-- `orGraveyard` could not exile its count, never entered, so it is removed, as
-- is one that became an Aura with nothing to enchant (CR 303.4g). A refused
-- token never passes through its owner's graveyard (CR 704.5d); nothing in
-- data/cards/ could tell.
unmake :: ObjectId.ObjectId -> Game.Type.Game ()
unmake oid = State.modify' (Game.deleteObject oid)
