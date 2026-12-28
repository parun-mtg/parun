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
-- over. The ONE writer of that event, shared by the two roads that turn a
-- permanent over -- Parun.Engine.Resolve's CR 701.27a opcode and
-- Parun.Engine.Daytime's CR 702.145c/f sweep, which reaches it as a function
-- argument because this module already imports that one.
--
-- Called with the ids that ACTUALLY turned (Parun.Engine.Game.facesTurned), never
-- with the instruction's victims: CR 701.27d/d/f and CR 702.145b each leave an
-- instruction doing nothing, and CR 603.2 has no event to fire on then.
--
-- AFTER the write, which is what makes CR 701.27f's "immediately after it does
-- so" fall out twice over: the characteristics sampled here are the turned
-- permanent's, and recordEvent's own sample of the battlefield sees the back
-- face's abilities, so a trigger printed on the face just turned to is among the
-- candidates that fire.
--
-- ONE event group for the whole set (CR 608.2f): Moonmist transforms every Human
-- at once, and CR 603.10a must not be able to tell two of them apart.
-- CR 701.27i: the as-transforms abilities of what turned are applied first
-- (`transformed`), but one that runs effects is only queued there, so its drain
-- samples the event again (resampleTransformed).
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

-- | CR 702.145b's third static ability -- "this permanent can't transform except
-- due to its daybound ability" -- and CR 702.145e's second, its nightbound
-- mirror; or CR 101.2's printed prohibition (RestrictedAction.Transform, Bound
-- by Moonsilver). True when this permanent refuses an instruction's transform.
--
-- Stated as a question about the PERMANENT rather than about the instruction,
-- because that is how both rules are worded and because it is what makes the
-- exception fall out for free: the transform the rules DO permit is CR 702.145c's
-- and CR 702.145f's own sweep, Parun.Engine.Daytime's `turnDue`, which reaches
-- Parun.Engine.Game.turnFaceOver directly and never asks this. Every other road to
-- a turn goes through an instruction: Parun.Engine.Resolve.Common.turnsOver, or
-- a replacement's (transformSource).
--
-- Daybound and nightbound together, in one predicate, because the two rules
-- forbid the same thing in the same words and neither one's clause reads the
-- designation or the face: CR 702.145c and CR 702.145f do that, and they are
-- Parun.Engine.Daytime's `dueToTurn`. Which of the pair a permanent has decides
-- which of THOSE fires, and decides nothing here.
--
-- The PROJECTED keywords, as Parun.Engine.Daytime's sweep reads them: a
-- permanent stripped by Humility (CR 613.1f) has no daybound ability left, so it
-- has no restriction either -- the restriction IS part of the ability. A GRANTED
-- daybound brings its restriction with it by the same read.
--
-- Read by CR 701.28's convert too, and CR 701.28g is why it must be: "if a spell
-- or ability states that a permanent can't transform, that permanent also can't
-- convert". The two opcodes share one Parun.Engine.Resolve.Common.turnPermanentsOver, so
-- that holds by construction rather than by a second check.
--
-- The prohibition has no exception, so Parun.Engine.Daytime's sweep asks it too
-- (CR 101.2 beats CR 702.145c/f).
restrictsTransform :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> ObjectId.ObjectId -> Bool
restrictsTransform pcs gs oid =
  ( case Map.lookup oid pcs of
      Nothing -> False
      Just pc -> Map.member Keyword.Type.Daybound (PC.keywords pc) || Map.member Keyword.Type.Nightbound (PC.keywords pc)
  )
    || ObjectRestriction.prohibited RestrictedAction.Transform oid gs

-- CR 701.27f / 701.27i: an "as this transforms" row's effects are part of the
-- transform, so once its drain has run them (Olag, Ludevic's Hubris's copy) the
-- permanent's unscanned GameEvent.Transformed is sampled again, and its group's
-- CR 603.10 board with it, resampleEntry's posture. A permanent the effects took
-- off the battlefield keeps the first sample. data/scenarios/transform's Cult of
-- the Waxing Moon and Olag scenarios prove the event's resample; the board's is
-- a regression fence, no pool card's trigger riding on what Olag copies.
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
                resampled = LoggedEvent.MkLoggedEvent {LoggedEvent.group = group, LoggedEvent.event = GameEvent.Transformed (transformedAt oid gs)}
             in (Game.overTurn (\registers -> registers {TurnRegisters.events = Seq.update at resampled logged}) gs)
                  { GameState.snapshots = (GameState.snapshots gs) {Snapshots.battlefieldWhenTriggered = Map.Lazy.adjust (const (Trigger.battlefieldCandidates gs)) group (Snapshots.battlefieldWhenTriggered (GameState.snapshots gs))}
                  }

-- CR 603.10's "what the objects involved in the event look like", sampled off
-- the board the turn has just been written to: the projected characteristics, and
-- beside them the two axes CR 109.3 keeps out of them -- who controls the
-- permanent, and what is attached to it.
--
-- Both would otherwise be answered at the CR 117.5 scan, which runs AFTER
-- state-based actions: CR 704.5n unattaches an Equipment from a permanent that
-- has just turned into a noncreature, so Neglected Heirloom's "when equipped
-- creature transforms" would find nothing attached and never fire. The printed
-- ruling says it does fire and only then becomes unattached.
--
-- The attachers' IDS, not their views -- Parun.Types.Transformed says why -- and
-- Game.attachments rather than a projection read, the link living on the attached
-- permanent.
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

-- CR 110.5b: stamp a tap status onto an entering permanent, the write shared
-- by EntryRewrite.EntersTapState (CR 614.1d), by the declining half of
-- EntryRewrite.OrTapped (CR 614.1c), and
-- by the taking half of EntryRewrite.AsCopy's `tapped` (Vesuva) -- which is why
-- it is one function: those sentences differ in what they charge and not in what
-- they leave on the board.
--
-- ENTERS TAPPED, not "enters, then is tapped". The status goes straight onto the
-- object rather than through `Core.tap`, so the permanent never transitions from
-- untapped to tapped and nothing watching for that can fire. That is CR 603.2e in
-- as many words: an ability that triggers when a permanent "becomes tapped"
-- doesn't trigger if the permanent enters the battlefield in that state. See the
-- arms in `apply` for why stamping the already-materialized incarnation is
-- observationally the same as minting it tapped.
enterTapState :: TapState.TapState -> ObjectId.ObjectId -> Game.Type.Game ()
enterTapState status oid =
  State.modify' $ \gs ->
    let stamp obj = obj {Object.tapped = status}
     in gs {GameState.objects = Map.adjust stamp oid (GameState.objects gs)}

-- CR 701.40b / 701.40g and CR 701.58b / 701.58g: the card representing a
-- face-down permanent -- its face and its card types -- which is what those
-- rules show, price and reveal. Copy effects do not change the card: Soul
-- Summons' ruling turns a manifested creature face up "revealing that it's a
-- creature card (ignoring any copy effects or type-changing effects that might
-- be applying to it) and paying its mana cost". A conjured duplicate's values
-- (Object.duplicate) are the card's own, so those do count. Parun.FaceDownSpec's
-- "CR 701.40b a manifested creature under a copy is priced at its own card's
-- mana cost" proves a stored copy is ignored. The face is the printed card's
-- own (Game.resolveFace), never Game.faceUpFaceOf, whose Room and copied-half
-- arms read a copy STAMP: the scenario
-- data/scenarios/face-down/cr-701-40b-a-manifested-creature-stamped-a-copy-of-a-room-is-priced-at-its-own-card-s-mana.json
-- proves that. The printing is a
-- meld's result and a merged permanent's top component (Game.printingOfObject).
-- The duplicate arm is a regression fence: no test manifests a duplicate.
representingCardOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card, Set.Set CardType.CardType)
representingCardOf oid gs = do
  object <- Game.lookupObject oid gs
  printing <- Game.printingOfObject oid gs
  let face = Game.resolveFace (Game.shownFace object) (Printing.card printing)
  pure $ case Object.duplicate object of
    Nothing -> (face, TypeLine.types (Face.typeLine face))
    Just values -> (face {Face.manaCost = PC.manaCost values}, PC.cardTypes values)

-- CR 701.40g and CR 701.58g, one sentence each and the same sentence: "if a
-- manifested [cloaked] permanent that's represented by an instant or sorcery
-- card would turn face up, its controller reveals it and leaves it face down".
--
-- TWO conjuncts and both are the rules' own words. MANIFESTED OR CLOAKED, so the
-- reason on the status is asked (CR 708.6) and a morph-cast permanent is not
-- covered; and the CARD it is REPRESENTED BY is an instant or a sorcery, so the
-- read is representingCardOf's, the one CR 701.40b's guard takes.
--
-- performTurnFaceUp performs the reveal, by the permanent's controller, and
-- leaves the permanent face down.
--
-- EnteredFaceDown joins them on Magar of the Magic Strings' ruling (2022-10-07),
-- which gives its face-down instant or sorcery card the same treatment. Yedora,
-- Grave Gardener's EnteredFaceDown returns whatever card died, so a manifested
-- Divination it brings back stays face down by the same reading.
--
-- CR 731.2g is the same replacement for a face-down MERGED permanent, asked of
-- every card component (Game.componentsOf) with no reason at all, and read off
-- each card's own characteristics (Card.combined) rather than the permanent's.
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
-- face up before this event (FaceDownState.turnsUpBefore)? The read the two
-- funnels that apply it without a proposed event share -- `Core.tap` and
-- Parun.Engine.Damage.gatherCombatDamage's CR 510.1 assignment -- beside
-- Parun.Engine.Projection.turnUpOf, which mints the damage half as rows.
turnsUpBefore :: TurnUpEvent.TurnUpEvent -> ObjectId.ObjectId -> GameState.GameState -> Bool
turnsUpBefore event oid gs = case fmap Object.facing (Game.lookupObject oid gs) of
  Just (Facing.FaceDown state) -> Set.member event (FaceDownState.turnsUpBefore state)
  _ -> False

-- CR 701.43a: `pid` exerts the permanent, joining Object.exertedBy, which
-- Parun.Engine.Engine.untapAll applies at that seat's untap step and CR 701.43b
-- expires. `linked` names the CR 701.43d paragraph it was made through, if any
-- (CR 607.2h). The one write CR 508.1g's attack cost
-- (Parun.Engine.Combat) and an activation cost (Parun.Engine.Cost) both make.
exert :: PlayerId.PlayerId -> Maybe AbilityName.AbilityName -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
exert pid linked oid gs =
  Record.recordEvent
    (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Exert oid Nothing Nothing [] linked))
    gs {GameState.objects = Map.adjust (\o -> o {Object.exertedBy = Set.insert pid (Object.exertedBy o)}) oid (GameState.objects gs)}

-- The write itself, shared by `untap` and CR 502.3's batch so the two cannot
-- disagree about what untapping is. Over the OBJECT MAP rather than the whole
-- state, which is what lets Engine.untapAll fold it across a set inside one
-- State.modify' and so untap them simultaneously.
writeUntappedIn :: ObjectId.ObjectId -> Map.Map ObjectId.ObjectId Object.Object -> Map.Map ObjectId.ObjectId Object.Object
writeUntappedIn = Map.adjust (\o -> o {Object.tapped = TapState.Untapped})

-- CR 709.5f / 709.5c: give this permanent the unlocked designations for the
-- halves named -- the single door every unlock goes through, and the only writer
-- of Object.unlockedHalves after the entry designation the move itself writes
-- (CR 709.5d, changeZoneAttaching's mkObj).
--
-- A SET and not one half, which is CR 709.5i's second branch: "when it has
-- neither designation and gains both" is a transition only a write that gives
-- both at once can produce, and rule 709.5f's own singular wording is the
-- instruction's shape rather than this writer's. Every designation lands in one
-- State.modify', so nothing can observe the permanent midway.
--
-- ONE EVENT PER DESIGNATION, since CR 709.5h asks its question about a
-- particular half; CR 709.5i's flag rides on exactly one of them, for the reason
-- Parun.Types.HalfUnlocked's own comment gives.
--
-- IDEMPOTENT, and that is CR 709.5h rather than defensiveness: the trigger fires
-- "when that permanent IS GIVEN the appropriate unlocked designation", so a
-- permanent that already has it is given nothing and nothing fires. CR 709.5e's
-- special action and CR 709.5f's keyword action both choose a LOCKED half, so
-- neither reaches this with a door already open; an effect that unlocks without
-- choosing can, and the difference is filtered out here rather than by a caller.
--
-- The EVENT is recorded here rather than by the caller, so the two cannot drift:
-- CR 709.5h is a fact about the designation being given, and this is where it is
-- given.
--
-- The ACTOR is CR 709.5h/709.5i's "a player unlocks", passed in because only the
-- caller knows it: rule 709.5e's payer, or the controller of the resolving
-- object carrying out rule 709.5f's instruction.
--
-- CR 709.5g's LOCK is lockHalf below, this function's inverse.
unlockHalves :: PlayerId.PlayerId -> ObjectId.ObjectId -> Set.Set CardName.CardName -> Game.Type.Game ()
unlockHalves actor oid halves = do
  gs <- State.get
  -- CR 709.5b: the halves the permanent HAS, which for one that copied a Room
  -- are the copied Room's (Game.halvesOf) and not the card printed underneath
  -- it. The chosen names become CR 709.5c's positions against them.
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

-- CR 709.5g: take one unlocked designation back away -- "that permanent loses
-- the appropriate unlocked designation". unlockHalves's inverse and the single
-- door every lock goes through, so the two writers of Object.unlockedHalves that
-- ADD a designation have exactly one that removes one.
--
-- NO EVENT, unlike unlockHalves: rules 709.5h and 709.5i are the only rules that
-- ask a trigger about an unlocked designation and both ask about GAINING one, so
-- there is nothing for a lock to fire. GameEvent.HalfUnlocked's own comment
-- carries that argument for the type.
--
-- Unguarded, where unlockHalves guards: the deletion is idempotent on its own, and
-- with no event to suppress there is no transition to detect. CR 709.5g's own
-- "chooses an unlocked half" is what keeps a caller from reaching this with a
-- door already shut.
lockHalf :: ObjectId.ObjectId -> CardName.CardName -> Game.Type.Game ()
lockHalf oid half =
  State.modify' $ \g -> case Game.halvesOf oid g >>= Card.halfPositionOf half of
    Nothing -> g
    Just position ->
      let shut o = o {Object.unlockedHalves = Set.delete position (Object.unlockedHalves o)}
       in g {GameState.objects = Map.adjust shut oid (GameState.objects g)}

-- CR 709.5i's "fully unlocks", answered about the designations a permanent has
-- ONCE a write has landed: "such an ability triggers when that permanent has one
-- of the two unlocked designations and gets the other, or when it has neither
-- designation and gains both."
--
-- Taking the designation set rather than the object, so both writers of
-- Object.unlockedHalves -- unlockHalves above and changeZoneAttaching's mkObj
-- below, which is CR 709.5d's entry designation -- can hand over the set they are
-- about to store rather than re-reading a GameState that has or has not been
-- modified yet. THE SAME helper at both, so the two cannot drift apart about what
-- "fully" means; that shared call is the only cover the ENTRY site has, and no
-- board can change that -- CR 709.3 makes a player cast one half, so rule 709.5d
-- gives at most one designation and a two-door Room can never arrive fully
-- unlocked. Only unlockHalves reaches CR 709.5i's second branch, which
-- data/scenarios/room's "CR 709.5i a Room that gains both designations at once fires
-- once" proves. Computed AT THE WRITE and carried on GameEvent.HalfUnlocked for
-- the reason that event's own comment gives: by the time a trigger is matched the
-- board has moved on.
--
-- ALL the halves and not merely two, though CR 709.5 knows only a left and a
-- right: the question the rule asks is whether any half is still locked (CR
-- 709.5c), and asking it of every face is the same answer for a two-faced card
-- and an honest one for anything else. `all` and not `any` is the whole content
-- of this function -- one designation on a two-door Room is exactly the case CR
-- 709.5i does not fire on.
--
-- False for a card with no shared type line, which is CR 709.5's own scope: a
-- card with one face would otherwise be "fully unlocked" by having no locked
-- halves, and it has no halves at all. Nothing calls this for one, but the guard
-- is the rule rather than defensiveness.
--
-- Nothing -- an object with no halves (Game.halvesOf) -- answers False, there
-- being no faces to compare against.
fullyUnlockedAfter :: Set.Set RoomHalf.RoomHalf -> Maybe Card.Type.Card -> Bool
fullyUnlockedAfter halves card = case card of
  Nothing -> False
  Just c -> Card.hasSharedTypeLine c && Foldable.all fst (Card.withOpenness halves c)
