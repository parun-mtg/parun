{-# LANGUAGE Safe #-}

-- The zone-change variants that say how an object enters, is shown or is cast,
-- over Parun.Engine.Event.Core's funnel.
module Parun.Engine.Event.Move where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Attach as Attach
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Event.Core as Core
import qualified Parun.Engine.Event.Mint as Mint
import qualified Parun.Engine.Event.Outside as Outside
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility.Type
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Links as Links
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Relocation as Relocation
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- CR 712.11b: would these riders put the card onto the battlefield face up with
-- an instant or sorcery face up?
staysAsDoubleFaced :: EntryRiders.EntryRiders count ability -> Card.Type.Card -> Bool
staysAsDoubleFaced riders card = Maybe.isNothing (EntryRiders.faceDown riders) && Card.staysWhenPutOntoBattlefield card

-- CR 400.4a, 712.11a, 712.11b, 713.1: does the card itself bar an instruction
-- with these riders from putting it onto the battlefield?
--
-- CR 708.3 turns a face-down entry over BEFORE it enters, so neither the front
-- face (CR 712.11b, 712.12) nor the card type (CR 400.4a) is asked of it.
--
-- CR 400.4a / 304.4 / 307.4: an instant or sorcery card entering face up stays
-- where it was unless the instruction overrides the rule (CR 101.1,
-- EntryRiders.admitsInstantOrSorcery).
-- (data/scenarios/animate-spell-leaving-lets-the-owner-cast-the-animated-card.json)
-- `types` is what the card is where it moves from, an effect's additions
-- included (visitor-from-planet-q-keeps-a-flash-creature-in-the-graveyard).
cardStaysPut :: EntryRiders.EntryRiders count ability -> Set.Set CardType.CardType -> Card.Type.Card -> Bool
cardStaysPut riders types card =
  let transformed = EntryRiders.transformed riders
      turned = transformed && Maybe.isJust (Card.backFace card)
      faceUpEntry = Maybe.isNothing (EntryRiders.faceDown riders)
      instantOrSorcery = Foldable.any (\x -> Set.member x types || Set.member x (TypeLine.types (Face.typeLine (Card.combined card)))) [CardType.Instant, CardType.Sorcery]
   in staysAsDoubleFaced riders card
        || (faceUpEntry && not (EntryRiders.admitsInstantOrSorcery riders) && instantOrSorcery && not turned) -- CR 400.4a
        || (transformed && not turned && not (Card.isDoubleFaced card)) -- CR 712.11a, 713.1

-- changeZoneReturning for a move whose effect says how the object ENTERS -- CR
-- 110.5b's tap and flip states, CR 712.11a's transformed face, CR 708.3's
-- face-down entry and CR 110.2a's controller.
--
-- Handed to the funnel rather than applied after it: CR 614.1c's entry
-- replacements run inside this call and read the status and the controller.
--
-- CR 712.11a: a card that isn't double-faced stays in its current zone
-- (Card.isDoubleFaced, a meld card among them, CR 713.1). CR 702.145b's ability
-- is a replacement effect instead (EntryRewrite.EntersTransformed).
--
-- CR 712.11b applies to this door alone: only an INSTRUCTION to put a card onto
-- the battlefield refuses an instant or sorcery face, not a spell resolving (CR
-- 712.10) or a land played (CR 712.9).
--
-- A refusal answers empty, as a cancelled move does. Asked BEFORE the funnel,
-- since CR 712.11b is no replacement effect for CR 616.1 to choose among, and
-- the entry loop would fire CR 614.1c's as-enters abilities for a card that
-- never enters.
changeZoneEntering :: Settle.Settle -> ObjectId.ObjectId -> Zone.Zone -> LibraryPosition.LibraryPosition -> EntryRiders.EntryRiders Natural.Type.Natural (GrantedAbility.Type.GrantedAbility Card.Type.Card) -> Maybe PlayerId.PlayerId -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneEntering settle oid zone position riders under = changeZoneEnteringIn settle Nothing Set.empty Nothing Nothing oid oid zone position riders under Nothing

-- changeZoneEntering for ONE MEMBER of a CR 608.2f batch: `asOf` and `batch`
-- are applyReplacementsIn's. `source` is the source of the CR 611.2e effects the
-- riders' `characteristics` create; the lone doors' riders carry none, so they
-- pass the moving object. `seed` is the host an Aura enters attached to where CR
-- 303.4f's choice is already made, and `seat` Entry.seatEnteringAura's, that
-- choice for what is an Aura only as it enters. `under` is whose control it
-- enters under (Nothing for its owner's) and `putter` who puts it there (CR
-- 110.2a, Holder.Putter; Nothing for that same player).
changeZoneEnteringIn :: Settle.Settle -> Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> Maybe Recipient.Recipient -> Maybe (ObjectId.ObjectId -> GameState.GameState -> [Recipient.Recipient] -> Game.Type.Game (Maybe Recipient.Recipient)) -> ObjectId.ObjectId -> ObjectId.ObjectId -> Zone.Zone -> LibraryPosition.LibraryPosition -> EntryRiders.EntryRiders Natural.Type.Natural (GrantedAbility.Type.GrantedAbility Card.Type.Card) -> Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneEnteringIn settle asOf batch seed seat source oid requestedDest position riders under putter = do
  -- CR 614.12b: moving now, so it no longer owes anything to an earlier
  -- member's choice (see amongPending).
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.enteringPending = Map.delete oid (Scratch.enteringPending (GameState.scratch g))}})
  gs <- State.get
  let mCard = Game.cardOf oid gs
      onto = requestedDest == Zone.Battlefield
      -- CR 712.11a. Nothing also means a card that isn't double-faced or a meld
      -- card (CR 713.1c), so the rider and the layout are read alongside it.
      mBack = if EntryRiders.transformed riders then mCard >>= Card.backFace else Nothing
      refused = onto && Foldable.any (cardStaysPut riders (Projection.cardTypesOf oid gs)) mCard
      -- CR 712.11: front face up by default, which is Nothing (CR 712.6c).
      shown = if onto then fmap Face.name mBack else Nothing
      -- CR 708.3: turned face down BEFORE entering, so the CR 614.1c entry
      -- loop, the CR 603.2g Moved event and every trigger scanning it see CR
      -- 708.2a's 2/2 with no abilities. (The Thragtusk scenario in
      -- data/scenarios/face-down)
      --
      -- BATTLEFIELD-ONLY (CR 110.5d), and gated at this door: mkObj's `facing`
      -- write serves the stack too (CR 708.4, changeZoneCasting).
      -- Parun.CardSpec lints a card stating the rider on a move anywhere else.
      --
      -- CR 708.2's characteristics and CR 708.6's allower come off the rider,
      -- whose reason opens CR 701.40b's procedure for a manifest and nothing
      -- for CR 708.3's plain putting.
      facing = if onto then maybe Facing.FaceUp Facing.FaceDown (EntryRiders.faceDown riders) else Facing.FaceUp
      -- CR 110.5b: never unflipped, so the CR 614.1c entry loop sees the
      -- alternative half (CR 710.2). Battlefield-only (CR 110.5d).
      -- (data/scenarios' Homura, Human Ascendant scenario)
      flipped = onto && EntryRiders.flipped riders
      -- CR 707.14: the card being moved, read BEFORE the move.
      noted = if EntryRiders.noted riders then Game.lookupObject oid gs >>= Game.printingIdOfSource . Object.source else Nothing
  if refused
    then do
      -- CR 712.11b's last sentence: from the stack, to its owner's graveyard. (data/scenarios/modal-double-faced/cr-712-11b-animate-spell-sends-a-sorcery-faced-double-faced-card-to-the-graveyard.json)
      Monad.when (Foldable.any (staysAsDoubleFaced riders) mCard && fmap Object.zone (Game.lookupObject oid gs) == Just Zone.Stack) (Core.changeZone settle oid Zone.Graveyard)
      pure Seq.empty
    else do
      entered <-
        Core.puttingBy putter . Core.changeZoneWithCause settle seat $
          (Relocation.plain oid requestedDest)
            { Relocation.position = position,
              Relocation.asOf = asOf,
              Relocation.batch = batch,
              Relocation.host = seed,
              Relocation.tapped = EntryRiders.tapped riders,
              Relocation.tappedIf = EntryRiders.tappedIf riders,
              Relocation.counters = EntryRiders.counters riders,
              Relocation.under = under,
              Relocation.shown = shown,
              Relocation.facing = facing,
              Relocation.flipped = flipped,
              Relocation.exiledFaceDown = EntryRiders.exiledFaceDown riders,
              Relocation.characteristics = fmap ((,) source) (EntryRiders.characteristics riders)
            }
      Foldable.for_ noted $ \printingId ->
        State.modify' $ \g -> g {GameState.links = (GameState.links g) {Links.notedCards = Foldable.foldr (\x -> Map.insert x printingId) (Links.notedCards (GameState.links g)) entered}}
      pure entered

-- CR 601.2a's move onto the stack. The caster is carried BY THE MOVE, or a
-- reader inside the move (a CR 616.1 replacement, a trigger scanned over the
-- arrival) would see a spell controlled by whoever owns the card.
--
-- A CR 616.1 redirect that lands the move in any zone but the stack or the
-- battlefield drops the stamp (CR 109.4).
--
-- A CR 707.13 copy outside the game is in no zone, so `castFromOutside` takes
-- it.
changeZoneCasting :: Settle.Settle -> PlayerId.PlayerId -> ObjectId.ObjectId -> Zone.Zone -> Maybe CardName.CardName -> Facing.Facing -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneCasting settle caster oid requestedDest shown facing = do
  gs <- State.get
  if Set.member oid (GameState.outsideCopies gs)
    then castFromOutside caster oid requestedDest shown facing
    else Core.changeZoneWithCause settle Nothing (Relocation.plain oid requestedDest) {Relocation.under = Just caster, Relocation.shown = shown, Relocation.facing = facing}

-- CR 601.2a from outside the game (CR 400.11). The CR 614 loop runs, since a
-- replacement keyed on the destination still applies; none in the pool reads the
-- origin, which is the placeholder Object.zone here. The new incarnation is
-- minted where the loop settled, with no ZoneChanged: nothing left a zone.
castFromOutside :: PlayerId.PlayerId -> ObjectId.ObjectId -> Zone.Zone -> Maybe CardName.CardName -> Facing.Facing -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
castFromOutside caster oid requestedDest shown facing = do
  gs <- State.get
  case Game.lookupObject oid gs of
    Nothing -> pure Seq.empty
    Just obj -> do
      (resolved, _, _) <- Core.resolveZoneChange Nothing Nothing LibraryPosition.defaultValue False (ZoneChange.MkZoneChange oid oid (Object.zone obj) requestedDest)
      case resolved of
        Nothing -> pure Seq.empty
        Just settled -> do
          let dest = ZoneChange.to settled
              arrived = dest == requestedDest
              mkObj ts =
                (Object.newIncarnation obj)
                  { Object.zone = dest,
                    Object.timestamp = ts,
                    Object.enteredUnder = if dest == Zone.Stack || dest == Zone.Battlefield then Just caster else Nothing,
                    Object.face = if arrived then shown else Nothing,
                    Object.facing = if arrived then facing else Facing.FaceUp
                  }
          -- CR 400.11b / 730.4a: a stand-in's card is brought in, so it is spent;
          -- a `standInCopies` copy spends the one cast its row allows
          -- (docs/decisions/how-many-copies-discord-lord-of-disharmonys-permission-casts.md).
          let spend g = maybe g (\card -> Outside.spendOutside (Object.owner obj) card g) (Map.lookup oid (GameState.outsideFinds g))
              spendRow g = maybe g (\x -> Outside.dropCopyCast x g) (Map.lookup oid (GameState.copyStandIns g))
          State.modify' $ \g ->
            (spendRow (spend g))
              { GameState.objects = Map.delete oid (GameState.objects g),
                GameState.outsideCopies = Set.delete oid (GameState.outsideCopies g),
                GameState.outsideFinds = Map.delete oid (GameState.outsideFinds g),
                GameState.copyStandIns = Map.delete oid (GameState.copyStandIns g)
              }
          fmap Seq.singleton (Mint.placeObject (Object.owner obj) mkObj dest LibraryPosition.defaultValue)

-- CR 702.6e: `attach` with Attach.attachmentAsThoughCreature's legality test.
attachAsThoughCreature :: ObjectId.ObjectId -> Recipient.Recipient -> Game.Type.Game ()
attachAsThoughCreature = Core.attachVia Attach.attachmentAsThoughCreature
