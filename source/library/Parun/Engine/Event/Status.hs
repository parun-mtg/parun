{-# LANGUAGE Safe #-}

-- Tapping, turning face up (CR 110.5), transforming and unlocking, recorded or
-- gated outside the loop.
module Parun.Engine.Event.Status where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Lazy as Map.Lazy
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.ObjectRestriction as ObjectRestriction
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.HalfUnlocked as HalfUnlocked
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.RestrictedAction as RestrictedAction
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.TapCause as TapCause
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Transformed as Transformed
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnUpEvent as TurnUpEvent
import qualified Parun.Types.TypeLine as TypeLine

-- | CR 701.27a, recorded: one GameEvent.Transformed per permanent that turned
-- over. The ONE writer of that event.
--
-- Called with the ids that ACTUALLY turned, never with the instruction's victims
-- (CR 701.27d/f, CR 702.145b).
--
-- AFTER the write (CR 701.27f), so the characteristics and battlefield sampled
-- here have the turned permanent's back face.
--
-- ONE event group for the whole set (CR 608.2f), which CR 603.10a must not tell
-- apart. CR 701.27i: the as-transforms abilities of what turned are applied
-- first, but one that runs effects is only queued there, so its drain samples
-- the event again (resampleTransformed).
recordTransformed :: [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
recordTransformed oids gs = case oids of
  [] -> gs
  _ ->
    Record.simultaneouslyPure
      ( \g0 ->
          Foldable.foldl'
            (\g oid -> Record.recordEvent (GameEvent.Transformed (transformedAt oid g)) g)
            g0
            oids
      )
      gs

-- | CR 702.145b's third static ability and CR 702.145e's second, its nightbound
-- mirror; or CR 101.2's printed prohibition. True when this permanent refuses an
-- instruction's transform.
--
-- The transform the rules DO permit is CR 702.145c's and CR 702.145f's own
-- sweep, which reaches Parun.Engine.Game.turnFaceOver directly and never asks
-- this. The prohibition has no exception, so that sweep asks it itself (CR
-- 101.2).
--
-- Daybound and nightbound together: neither clause reads the designation or the
-- face.
--
-- The PROJECTED keywords: a permanent stripped of daybound (CR 613.1f) has no
-- restriction, and a GRANTED daybound brings its own.
--
-- Read by CR 701.28's convert too (CR 701.28g).
restrictsTransform :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> ObjectId.ObjectId -> Bool
restrictsTransform pcs gs oid =
  ( case Map.lookup oid pcs of
      Nothing -> False
      Just pc -> Map.member Keyword.Type.Daybound (PC.keywords pc) || Map.member Keyword.Type.Nightbound (PC.keywords pc)
  )
    || ObjectRestriction.prohibited RestrictedAction.Transform oid gs

-- CR 701.27f / 701.27i: an "as this transforms" row's effects are part of the
-- transform, so once its drain has run them the permanent's unscanned
-- GameEvent.Transformed is sampled again, and its group's CR 603.10 board with
-- it. A permanent the effects took off the battlefield keeps the first sample.
-- (data/scenarios/transform's Cult of the Waxing Moon and Olag scenarios, the
-- event's resample alone)
resampleTransformed :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
resampleTransformed oid gs =
  let logged = TurnRegisters.events (GameState.turn gs)
      scanned = Natural.toIntSaturating (TurnRegisters.scannedThrough (GameState.turn gs))
      unscanned = Seq.drop scanned logged
      ours entry = case LoggedEvent.event entry of
        GameEvent.Transformed t -> Transformed.object t == oid
        _ -> False
   in if Set.notMember oid (GameState.battlefield gs)
        then gs
        else case Seq.findIndexR ours unscanned of
          Nothing -> gs
          Just i ->
            let at = scanned + i
                group = LoggedEvent.group (Seq.index logged at)
                resampled = LoggedEvent.MkLoggedEvent {LoggedEvent.group = group, LoggedEvent.event = GameEvent.Transformed (transformedAt oid gs), LoggedEvent.audience = Nothing}
             in (Game.overTurn (\registers -> registers {TurnRegisters.events = Seq.update at resampled logged}) gs)
                  { GameState.snapshots = (GameState.snapshots gs) {Snapshots.battlefieldWhenTriggered = Map.Lazy.adjust (const (Trigger.battlefieldCandidates gs)) group (Snapshots.battlefieldWhenTriggered (GameState.snapshots gs))}
                  }

-- CR 603.10's "what the objects involved in the event look like", sampled off
-- the board the turn has just been written to.
--
-- The CR 117.5 scan runs AFTER state-based actions, too late for the controller
-- and the attachments: CR 704.5n unattaches an Equipment from a permanent that
-- has just turned into a noncreature (Neglected Heirloom's ruling).
--
-- The attachers' IDS, not their views; Parun.Types.Transformed says why.
transformedAt :: ObjectId.ObjectId -> GameState.GameState -> Transformed.Transformed
transformedAt oid gs =
  let characteristics = Projection.project oid gs
   in Transformed.MkTransformed
        { Transformed.object = oid,
          Transformed.characteristics = characteristics,
          Transformed.controller = Projection.controllerOf oid gs,
          Transformed.attachments = Game.attachments oid gs,
          Transformed.lapsedGrants = Projection.lapsedGrantsOf (Projection.fullView gs) characteristics oid gs
        }

-- CR 110.5b: stamp a tap status onto an entering permanent (CR 614.1c,
-- 614.1d).
--
-- Not through `Core.tap`: it ENTERS TAPPED, so nothing watching for a permanent
-- becoming tapped fires (CR 603.2e).
enterTapState :: TapState.TapState -> ObjectId.ObjectId -> Game.Type.Game ()
enterTapState status oid =
  State.modify' $ \gs ->
    let stamp obj = obj {Object.tapped = status}
     in gs {GameState.objects = Map.adjust stamp oid (GameState.objects gs)}

-- CR 701.40b / 701.40g and CR 701.58b / 701.58g: the card representing a
-- face-down permanent, its face and its card types. Copy effects do not change
-- the card (Soul Summons' ruling), but a conjured duplicate's values
-- (Object.duplicate) are the card's own. (Parun.FaceDownSpec's "CR 701.40b a
-- manifested creature under a copy is priced at its own card's mana cost")
--
-- The face is Game.resolveFace's, never Game.faceUpFaceOf's, whose Room and
-- copied-half arms read a copy STAMP:
-- data/scenarios/face-down/cr-701-40b-a-manifested-creature-stamped-a-copy-of-a-room-is-priced-at-its-own-card-s-mana.json
representingCardOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card, Set.Set CardType.CardType)
representingCardOf oid gs = do
  object <- Game.lookupObject oid gs
  printing <- Game.printingOfObject oid gs
  let face = Game.resolveFace (Game.shownFace object) (Printing.card printing)
  pure $ case Object.duplicate object of
    Nothing -> (face, TypeLine.types (Face.typeLine face))
    Just values -> (face {Face.manaCost = PC.manaCost values}, PC.cardTypes values)

-- CR 701.40g and CR 701.58g: a manifested or cloaked permanent represented by
-- an instant or sorcery card is revealed and left face down instead of
-- turning face up.
--
-- The reason on the status is asked (CR 708.6), since a morph-cast permanent is
-- not covered. EnteredFaceDown joins them on Magar of the Magic Strings' ruling
-- (2022-10-07), and Yedora, Grave Gardener's by the same reading.
--
-- CR 731.2g is the same replacement for a face-down MERGED permanent, asked of
-- every card component with no reason at all, and read off each card's own
-- characteristics.
revealsInsteadOfTurningUp :: ObjectId.ObjectId -> GameState.GameState -> Bool
revealsInsteadOfTurningUp oid gs =
  let instantOrSorcery = Set.fromList [CardType.Instant, CardType.Sorcery]
      isInstantOrSorcery = not . Set.null . Set.intersection instantOrSorcery
      object = Game.lookupObject oid gs
      reason = fmap (Facing.reasonOf . Object.facing) object
      manifested =
        (reason == Just (Just FaceDownReason.Manifested) || reason == Just (Just FaceDownReason.Cloaked) || reason == Just (Just FaceDownReason.EnteredFaceDown))
          && maybe False (isInstantOrSorcery . snd) (representingCardOf oid gs)
      components = foldMap (Seq.filter (not . Game.componentIsToken) . Game.componentsOf . Object.source) object
      merged =
        maybe False (Facing.isFaceDown . Object.facing) object
          && Foldable.any (maybe False (isInstantOrSorcery . TypeLine.types . Face.typeLine . Card.combined) . (\x -> Game.cardOfPrinting x gs) . Game.printingOfComponent) components
   in manifested || merged

-- CR 101.2 / 508.1f: may `cause` tap `oid` past the TapExceptAttacking
-- prohibitions in force?
tapPermitted :: TapCause.TapCause -> ObjectId.ObjectId -> GameState.GameState -> Bool
tapPermitted cause oid gs = case cause of
  TapCause.DeclaredAsAttacker -> True
  TapCause.OtherTap -> Set.null (RestrictedCreatures.prohibited Prohibition.TapExceptAttacking [oid] gs)

-- CR 614.1a / Illusionary Mask: does this permanent's face-down status turn it
-- face up before this event? The read of the funnels that apply it without a
-- proposed event; Projection.turnUpOf mints the damage half as rows.
turnsUpBefore :: TurnUpEvent.TurnUpEvent -> ObjectId.ObjectId -> GameState.GameState -> Bool
turnsUpBefore event oid gs = case fmap Object.facing (Game.lookupObject oid gs) of
  Just (Facing.FaceDown state) -> Set.member event (FaceDownState.turnsUpBefore state)
  _ -> False

-- CR 701.43a: `pid` exerts the permanent, which untapAll applies at that seat's
-- untap step and CR 701.43b expires. `linked` names the CR 701.43d paragraph it
-- was made through, if any (CR 607.2h).
exert :: PlayerId.PlayerId -> Maybe AbilityName.AbilityName -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
exert pid linked oid gs =
  Record.recordEvent
    (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Exert oid Nothing Nothing [] linked))
    gs {GameState.objects = Map.adjust (\o -> o {Object.exertedBy = Set.insert pid (Object.exertedBy o)}) oid (GameState.objects gs)}

-- The write itself. Over the OBJECT MAP, which lets CR 502.3's batch fold it
-- across a set inside one State.modify' and so untap them simultaneously.
writeUntappedIn :: ObjectId.ObjectId -> Map.Map ObjectId.ObjectId Object.Object -> Map.Map ObjectId.ObjectId Object.Object
writeUntappedIn = Map.adjust (\o -> o {Object.tapped = TapState.Untapped})

-- CR 709.5f / 709.5c: give this permanent the unlocked designations for the
-- halves named -- the single door every unlock goes through, and the only
-- writer of Object.unlockedHalves after the entry designation (CR 709.5d).
--
-- A SET and not one half: CR 709.5i's second branch needs a write that gives
-- both at once. Every designation lands in one State.modify', so nothing can
-- observe the permanent midway.
--
-- ONE EVENT PER DESIGNATION, since CR 709.5h asks about a particular half; CR
-- 709.5i's flag rides on exactly one of them, for the reason
-- Parun.Types.HalfUnlocked's own comment gives.
--
-- IDEMPOTENT by CR 709.5h: an effect that unlocks without choosing a LOCKED half
-- can reach this with a door already open.
--
-- The ACTOR is CR 709.5h/709.5i's "a player unlocks": CR 709.5e's payer, or the
-- controller of the object carrying out CR 709.5f's instruction.
unlockHalves :: PlayerId.PlayerId -> ObjectId.ObjectId -> Set.Set CardName.CardName -> Game.Type.Game ()
unlockHalves actor oid halves = do
  gs <- State.get
  -- CR 709.5b: the halves the permanent HAS, a copied Room's and not the card
  -- printed underneath it. The names become CR 709.5c's positions.
  case (Game.lookupObject oid gs, Game.halvesOf oid gs) of
    (Just obj, Just card) -> do
      let chosen = Set.fromList (Maybe.mapMaybe (\x -> Card.halfPositionOf x card) (Set.toList halves))
          given = Set.difference chosen (Object.unlockedHalves obj)
          opened = Set.union (Object.unlockedHalves obj) given
      Monad.unless (Set.null given) $ do
        State.modify' $ \g ->
          let open o = o {Object.unlockedHalves = opened}
           in g {GameState.objects = Map.adjust open oid (GameState.objects g)}
        let fully = fullyUnlockedAfter opened (Just card)
        Foldable.for_ (Set.toAscList given) $ \position ->
          Foldable.for_ (Card.halfNameAt position card) $ \half ->
            State.modify' (Record.recordEvent (GameEvent.HalfUnlocked (HalfUnlocked.MkHalfUnlocked oid actor half (fully && Set.lookupMax given == Just position))))
    _ -> pure ()

-- CR 709.5g: take one unlocked designation back away, the single door every
-- lock goes through.
--
-- NO EVENT: CR 709.5h and 709.5i ask only about GAINING a designation. So
-- unguarded too, the deletion being idempotent.
lockHalf :: ObjectId.ObjectId -> CardName.CardName -> Game.Type.Game ()
lockHalf oid half =
  State.modify' $ \g -> case Game.halvesOf oid g >>= Card.halfPositionOf half of
    Nothing -> g
    Just position ->
      let shut o = o {Object.unlockedHalves = Set.delete position (Object.unlockedHalves o)}
       in g {GameState.objects = Map.adjust shut oid (GameState.objects g)}

-- CR 709.5i's "fully unlocks", answered about the designations a permanent has
-- ONCE a write has landed.
--
-- Both writers of Object.unlockedHalves hand over the set they are about to
-- store. Only unlockHalves reaches CR 709.5i's second branch, since an entry
-- gives at most one designation (CR 709.5d) (data/scenarios/room's "CR 709.5i a
-- Room that gains both designations at once fires once"). Computed AT THE WRITE:
-- by the time a trigger is matched the board has moved on.
--
-- BOTH designations, which a copy of one half never gets. False for a card with
-- no shared type line, which has no halves (CR 709.5), and for no card at all.
fullyUnlockedAfter :: Set.Set RoomHalf.RoomHalf -> Maybe Card.Type.Card -> Bool
fullyUnlockedAfter halves card = case card of
  Nothing -> False
  Just c -> Card.hasSharedTypeLine c && Foldable.all (\half -> Set.member half halves) [minBound .. maxBound]
