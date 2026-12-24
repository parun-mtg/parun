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
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CarryOver as CarryOver
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility.Type
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- CR 712.11b: would an instruction with these riders to put the card onto the
-- battlefield put it there face up with an instant or sorcery face up?
staysAsDoubleFaced :: EntryRiders.EntryRiders count ability -> Card.Type.Card -> Bool
staysAsDoubleFaced riders card = Maybe.isNothing (EntryRiders.faceDown riders) && Card.staysWhenPutOntoBattlefield card

-- CR 400.4a, 712.11a, 712.11b, 713.1: does the card itself bar an instruction
-- with these riders from putting it onto the battlefield? The move below refuses
-- it, and Parun.Engine.Resolve.Common.canEnter offers no pick of it (CR 608.2d).
--
-- CR 708.3 turns a face-down entry over BEFORE it enters, so neither the
-- front face (CR 712.11b, 712.12) nor the card type (CR 400.4a) is asked
-- of it: a face-down instant enters with only its listed characteristics
-- -- manifest's 2/2 (CR 701.40a), cloak's 2/2 with ward {2} (CR 701.58a),
-- Magar's 3/3.
--
-- CR 400.4a / 304.4 / 307.4: an instant or sorcery card entering face up
-- stays where it was -- Flicker of Fate returning the card under Magar's
-- 3/3 (rulings, 2022-10-07) -- unless the instruction overrides the rule
-- (CR 101.1, EntryRiders.admitsInstantOrSorcery): Animate Spell, proved by
-- data/scenarios/animate-spell-leaving-lets-the-owner-cast-the-animated-card.json.
cardStaysPut :: EntryRiders.EntryRiders count ability -> Card.Type.Card -> Bool
cardStaysPut riders card =
  let transformed = EntryRiders.transformed riders
      turned = transformed && Maybe.isJust (Card.backFace card)
      faceUpEntry = Maybe.isNothing (EntryRiders.faceDown riders)
      instantOrSorcery = Foldable.any (\x -> Set.member x (TypeLine.types (Face.typeLine (Card.combined card)))) [CardType.Instant, CardType.Sorcery]
   in staysAsDoubleFaced riders card
        || (faceUpEntry && not (EntryRiders.admitsInstantOrSorcery riders) && instantOrSorcery && not turned) -- CR 400.4a
        || (transformed && not turned && not (Card.isDoubleFaced card)) -- CR 712.11a, 713.1

-- changeZoneReturning for a move whose effect says how the object ENTERS -- CR
-- 110.5b's tap and flip states, CR 712.11a's transformed face, CR 708.3's
-- face-down entry and CR 110.2a's controller -- rather than taking the rules' defaults.
--
-- A separate door rather than a fifth parameter on changeZone, as changeZoneInBatch
-- is: the ~30 callers moving under the default have no tap state to name. Handed
-- to the funnel rather than applied after it, so a permanent an effect says is
-- tapped is never untapped for an instant, and so a permanent an effect says
-- enters under someone's control never belongs to its owner for an instant --
-- CR 614.1c's entry replacements run inside this call and read both.
--
-- CR 712.11a is the other rule this door is the only one for: "If a spell or
-- ability puts a double-faced card onto the battlefield 'transformed' or
-- 'converted', it enters the battlefield with its back face up." Which face that
-- is comes from the card's layout (Card.backFace), so the rider stays a Bool and
-- the engine never learns which card is entering. The rule's SECOND sentence is
-- the same refusal CR 712.11b gets below -- "if a player is instructed to put a
-- card that isn't a double-faced card onto the battlefield transformed or
-- converted, that card stays in its current zone" -- read here as a card that
-- isn't double-faced (Card.isDoubleFaced), a meld card among them (CR 713.1).
--
-- CR 712.11a and NOT CR 702.145b's entering-transformed ability, which is a
-- different mechanism: an ability causing a permanent to enter transformed is a
-- replacement effect, CR 616.1d's own bucket, and no rider on a move can express
-- it -- EntryRewrite.EntersTransformed is that one, applied by `Core.apply`.
-- (CR 701.27j is neither: it is the resolving double-faced spell's own rule.)
--
-- The one door CR 712.11b applies to, and that is what the rule's own wording
-- picks out: "If a player is INSTRUCTED to put a double-faced card onto the
-- battlefield with an instant or sorcery face up, that card stays in its current
-- zone." An instruction to put an object onto the battlefield is
-- exactly the move that names how it enters, so the other doors are out of the
-- rule's scope rather than exempted from it -- a permanent spell RESOLVING (CR
-- 712.10, Parun.Engine.Stack) and a land PLAYED (CR 712.9, Parun.Engine.Engine)
-- both reach the battlefield without any instruction to put them there.
--
-- The empty answer, the same one a CR 616.1 replacement that cancelled the move
-- gives, so every caller already handles it: "the card stays in its current
-- zone" and "nothing entered" are the same fact. Asked BEFORE the funnel, because CR
-- 712.11b is not a replacement effect -- there is no event for CR 616.1 to
-- choose among, and running the entry loop first would fire CR 614.1c's
-- as-enters abilities for a card that never enters.
changeZoneEntering :: Settle.Settle -> ObjectId.ObjectId -> Zone.Zone -> LibraryPosition.LibraryPosition -> EntryRiders.EntryRiders Natural.Type.Natural (GrantedAbility.Type.GrantedAbility Card.Type.Card) -> Maybe PlayerId.PlayerId -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneEntering settle oid zone position riders under = changeZoneEnteringIn settle Nothing Set.empty Nothing Nothing oid oid zone position riders under Nothing

-- changeZoneEntering for ONE MEMBER of a CR 608.2f batch: `asOf` and `batch` are
-- applyReplacementsIn's, and Parun.Engine.Resolve's Effect.MoveToZone arm and
-- Parun.Engine.Cloak.cloakTogether are the callers that supply either. A separate door rather than two more
-- parameters on changeZoneEntering, changeZoneInBatch's shape one door over: the
-- lone moves have no batch to name. `source` is the instructing effect's, the
-- source of the CR 611.2e effects the riders' `characteristics` create; the lone
-- doors' riders are built by rules and carry none, so they pass the moving object.
-- `seed` is changeZoneAttaching's, the host an Aura enters attached to where the
-- MoveToZone arm already made CR 303.4f's choice (EntryHost.Chosen), and `seat`
-- is Entry.seatEnteringAura's, that choice for what is an Aura only as it enters. `under`
-- is whose control it enters under (Nothing for its owner's) and `putter` who
-- puts it there (CR 110.2a, Holder.Putter; Nothing for that same player): the
-- MoveToZone arm reads both off EntryRiders.under.
changeZoneEnteringIn :: Settle.Settle -> Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> Maybe Recipient.Recipient -> Maybe (ObjectId.ObjectId -> GameState.GameState -> [Recipient.Recipient] -> Game.Type.Game (Maybe Recipient.Recipient)) -> ObjectId.ObjectId -> ObjectId.ObjectId -> Zone.Zone -> LibraryPosition.LibraryPosition -> EntryRiders.EntryRiders Natural.Type.Natural (GrantedAbility.Type.GrantedAbility Card.Type.Card) -> Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneEnteringIn settle asOf batch seed seat source oid requestedDest position riders under putter = do
  -- CR 614.12b: this member is moving now, so it no longer owes anything to an
  -- earlier member's choice (see amongPending).
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.enteringPending = Map.delete oid (Scratch.enteringPending (GameState.scratch g))}})
  gs <- State.get
  let mCard = Game.cardOf oid gs
      onto = requestedDest == Zone.Battlefield
      -- CR 712.11a's back face, asked only of a move the effect says is
      -- transformed. Nothing means one of three things, which is why the rider
      -- and the layout are read alongside it below: a card that isn't
      -- double-faced, a meld card (CR 713.1c ignores the instruction, so it
      -- enters front face up), or no instruction to turn at all.
      mBack = if EntryRiders.transformed riders then mCard >>= Card.backFace else Nothing
      refused = onto && Foldable.any (cardStaysPut riders) mCard
      -- CR 712.11: "A double-faced card put onto the battlefield from a zone
      -- other than the stack enters the battlefield with its front face up by
      -- default", which Object.face records as Nothing (CR 712.6c).
      shown = if onto then fmap Face.name mBack else Nothing
      -- CR 708.3: "objects that are put onto the battlefield face down are
      -- turned face down BEFORE they enter the battlefield". Handed to the
      -- funnel rather than written after it for the tap state's reason, and the
      -- rule's whole content is that ordering -- the funnel writes the status in
      -- mkObj, so the CR 614.1c entry loop, the CR 603.2g Moved event and every
      -- trigger scanning it see CR 708.2a's 2/2 with no abilities, and "the
      -- permanent's enters-the-battlefield abilities won't trigger (if
      -- triggered) or have any effect (if static)" needs no branch of its own.
      -- Manifest (CR 701.40a) is what prints it; the Thragtusk scenario in
      -- data/scenarios/face-down is the proof (Soul Summons manifests it, and its
      -- "you gain 5 life" enters trigger stays silent).
      --
      -- BATTLEFIELD-ONLY, which is CR 110.5d's scope for the status and this
      -- door's own responsibility: mkObj's `facing` write serves the stack too
      -- (CR 708.4, changeZoneCasting), so the gate cannot live there. A card
      -- stating the rider on a move anywhere else says something no rule reads,
      -- which Parun.CardSpec lints.
      -- CR 708.2 and CR 708.6 both come off the rider rather than being minted
      -- here: the effect that put the permanent onto the battlefield face down
      -- is what LISTS its characteristics (CR 708.2a's "unless otherwise
      -- specified") and what CR 708.6 names as the allower, so this door only
      -- says WHERE the value applies. Soul Summons and Cloudform write CR
      -- 701.40a's manifest -- the reason that opens CR 701.40b's turn-face-up
      -- procedure (Parun.Engine.FaceDown.canTurnFaceUp) -- and Yedora, Grave
      -- Gardener writes CR 708.3's plain putting, which opens nothing.
      facing = if onto then maybe Facing.FaceUp Facing.FaceDown (EntryRiders.faceDown riders) else Facing.FaceUp
      -- CR 110.5b's flipped status, handed to the funnel for `facing`'s reason:
      -- the permanent never exists unflipped, so the CR 614.1c entry loop sees
      -- the alternative half (CR 710.2). Battlefield-only, CR 110.5d's scope for
      -- any status. data/scenarios' Homura, Human Ascendant scenario proves it:
      -- the Essence enters untapped under Authority of the Consuls.
      flipped = onto && EntryRiders.flipped riders
      -- CR 707.14: the card noted is the one being moved, read BEFORE the move
      -- -- a card in a graveyard, whose copiable values are its printed ones.
      noted = if EntryRiders.noted riders then Game.lookupObject oid gs >>= Game.printingIdOfSource . Object.source else Nothing
  if refused
    then do
      -- CR 712.11b's last sentence: a double-faced card refused from the stack goes to its owner's graveyard instead. Proved by the scenario data/scenarios/modal-double-faced/cr-712-11b-animate-spell-sends-a-sorcery-faced-double-faced-card-to-the-graveyard.json (Animate Spell on Zof Consumption).
      Monad.when (Foldable.any (staysAsDoubleFaced riders) mCard && fmap Object.zone (Game.lookupObject oid gs) == Just Zone.Stack) (Core.changeZone settle oid Zone.Graveyard)
      pure Seq.empty
    else do
      entered <- Core.puttingBy putter (Core.changeZoneWithCause settle Nothing (EntryRiders.tappedIf riders) seat asOf batch oid requestedDest position seed (EntryRiders.tapped riders) (EntryRiders.counters riders) under shown facing flipped (EntryRiders.exiledFaceDown riders) CarryOver.NotCarried False (fmap ((,) source) (EntryRiders.characteristics riders)))
      Foldable.for_ noted $ \printingId ->
        State.modify' $ \g -> g {GameState.notedCards = Foldable.foldr (\x -> Map.insert x printingId) (GameState.notedCards g) entered}
      pure entered

-- changeZoneReturning for a move that carries ONE NAMED HALF of the card into
-- its destination: CR 709.3's choice of which half of a split card is being
-- cast, which the rule makes "before putting it onto the stack", so the move is
-- what carries it. CR 712.8b words the modal double-faced card's version of the
-- same choice identically, and CR 712.8c its version of CR 709.3a, so both
-- layouts come through this door.
--
-- A HALF and not always a face that is up, which is CR 709.5d's use of the same
-- parameter: a Room permanent shows both halves at once, so changeZoneAttaching
-- spends the name on an unlocked designation, placed by position against the
-- halves (CR 709.5c), and leaves Object.face empty. Every
-- other caller's half IS the face the object arrives showing.
--
-- The name is a MAYBE, because the third rule asking for this door does not
-- always have one to give: CR 712.10 carries a resolving double-faced spell's
-- face onto the battlefield, and Parun.Engine.Stack asks that of every permanent
-- spell it resolves, most of which show nothing (Parun.Engine.Card.enteringFace).
-- Nothing here is exactly changeZoneReturning.
--
-- A separate door rather than a seventh parameter on changeZone, as
-- changeZoneEntering is: the ~30 callers moving an object that shows whatever its
-- layout gives it (CR 709.4's combined view, a single-face card's one face) have
-- no face to name.
--
-- Handed to the funnel rather than written onto the object the move returned,
-- for the reason CR 709.3a states: "only that half is considered to be put onto
-- the stack", so the CR 400.7 incarnation must never exist without it -- and,
-- since only a writer inside the move knows where the move actually landed, a
-- CR 616.1 redirect to another zone drops the face instead of carrying it there.
-- See the `face` note in changeZoneAttaching's mkObj, and
-- Parun.CastRestrictionSpec's "a cast redirected off the stack keeps both halves"
-- for the case that proves it.
--
-- CR 110.2's entry controller rides along, because the one caller is a LAND
-- PLAY and rule 305.1's player is not always the card's owner: Sen Triplets lets
-- alice play a land out of bob's hand, and the CR 108.4a fallback this used to
-- pass would have handed bob the permanent; see #2169. Identical wherever the two
-- seats coincide, which is every other land play.
--
-- CarryOver.Played follows the entry row a permission's rider installed for
-- this play onto the arriving land (Parun.Engine.Cast.installLandEntry).
changeZoneShowing :: Settle.Settle -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Zone.Zone -> Maybe CardName.CardName -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneShowing settle under oid requestedDest shown = Core.changeZoneAttaching settle Nothing Set.empty oid requestedDest LibraryPosition.defaultValue Nothing TapState.Untapped Map.empty under shown Facing.FaceUp False False CarryOver.Played False Seq.empty

-- changeZoneShowing for a move that puts the object into its destination FACE
-- DOWN -- the CR 110.5b "unless a spell or ability says otherwise" that morph is.
--
-- The two rules that need it are the two ends of one cast. CR 708.4: "Objects
-- that are cast face down are turned face down BEFORE they are put onto the
-- stack, so effects that care about the characteristics of a spell will see only
-- the face-down spell's characteristics" -- so the facing is part of the move
-- and not a stamp applied to what it hands back, exactly as CR 709.3a's chosen
-- half is. And that rule's last sentence, "the permanent the spell becomes will
-- be a face-down permanent", which is the stack-to-battlefield move
-- Parun.Engine.Stack makes. CR 708.3's permanent PUT onto the battlefield face
-- down does NOT come through here: it is a move whose effect says how the object
-- enters, riders and all, so it is changeZoneEntering's faceDown rider.
--
-- A separate door rather than an eighth parameter on changeZoneShowing, as
-- changeZoneEntering is: the ordinary move leaves CR 110.5b's default standing
-- and has no facing to name.
--
-- The face name goes along, and is not in tension with CR 708.2a's "no name":
-- Object.face records WHICH HALF of the card is underneath, not what the object
-- is called, and the substitution that empties the name reads it (faceOf) rather
-- than being stored. Turning the permanent face up is what makes it observable
-- again (CR 708.8).
changeZoneFaceDown :: Settle.Settle -> ObjectId.ObjectId -> Zone.Zone -> Maybe CardName.CardName -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneFaceDown settle oid requestedDest shown = Core.changeZoneAttaching settle Nothing Set.empty oid requestedDest LibraryPosition.defaultValue Nothing TapState.Untapped Map.empty Nothing shown (Facing.faceDown FaceDownReason.Morphed) False False CarryOver.NotCarried False Seq.empty

-- CR 601.2a's move: the card goes onto the stack and "that player becomes its
-- controller". The caster is carried BY THE MOVE, for the reason CR 709.3a
-- states about the chosen half above -- the CR 400.7 incarnation must never exist
-- without it, or a reader inside the move (a CR 616.1 replacement, a trigger
-- scanned over the arrival) would see a spell controlled by whoever happens to
-- own the card.
--
-- One caller, Parun.Engine.Cast. The other route a CARD takes onto the stack is
-- changeZoneEntering, which carries a player too: Effect.CopyStackObject's
-- carrier, Ertai's Meddling's card put onto the stack as a copy, uncast. No
-- Effect.MoveToZone in the pool names the stack, and CR 800.4b's "put onto the
-- stack under the control of" says such a move would have a controller to name
-- if one did.
--
-- A CR 616.1 redirect that lands the move in any zone but the stack or the
-- battlefield drops the stamp, exactly as it drops the face, because CR 109.4
-- gives an object there no controller to record.
--
-- A CR 707.13 copy outside the game (GameState.outsideCopies) takes
-- `castFromOutside` instead: it is in no zone, so nothing leaves one.
changeZoneCasting :: Settle.Settle -> PlayerId.PlayerId -> ObjectId.ObjectId -> Zone.Zone -> Maybe CardName.CardName -> Facing.Facing -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneCasting settle caster oid requestedDest shown facing = do
  gs <- State.get
  if Set.member oid (GameState.outsideCopies gs)
    then castFromOutside caster oid requestedDest shown facing
    else Core.changeZoneAttaching settle Nothing Set.empty oid requestedDest LibraryPosition.defaultValue Nothing TapState.Untapped Map.empty (Just caster) shown facing False False CarryOver.NotCarried False Seq.empty

-- CR 601.2a from outside the game (CR 400.11): "moves that copy of a card from
-- where it is to the stack". The CR 614 loop runs, since a replacement keyed on
-- the destination (Synthetic Stack Interdiction) still applies; none in the pool
-- reads the origin, which is the placeholder Object.zone here. Then the new
-- incarnation is minted where the loop settled, with no ZoneChanged: nothing
-- left a zone, and Event.bringIn's road into the game records none either.
castFromOutside :: PlayerId.PlayerId -> ObjectId.ObjectId -> Zone.Zone -> Maybe CardName.CardName -> Facing.Facing -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
castFromOutside caster oid requestedDest shown facing = do
  gs <- State.get
  case Game.lookupObject oid gs of
    Nothing -> pure Seq.empty
    Just obj -> do
      (resolved, _, _, _, _, _) <- Core.resolveZoneChange Nothing Nothing LibraryPosition.defaultValue False (ZoneChange.MkZoneChange oid oid (Object.zone obj) requestedDest)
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
          -- CR 400.11b / 730.4a: a stand-in's card (`offerOutside`) is
          -- brought in, so it is spent; a `standInCopies` copy spends the one
          -- cast its row allows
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

-- changeZoneReturning for CR 608.2n's own move, "as the final part of an instant
-- or sorcery spell's resolution". The ONE door that stamps
-- Moved.duringResolution, which is the only thing telling that move apart from a
-- countered spell's (CR 701.6a) or a fizzled one's (CR 608.2b): all three run
-- stack-to-graveyard, the ZoneChange carries no cause, and Moved.causedBy is
-- Nothing for a fizzle and for this move alike.
--
-- A separate door rather than a parameter on changeZoneReturning, for the reason
-- changeZoneInBatch is one: the caller is Parun.Engine.Resolve.finishSpell alone.
changeZoneResolvingReturning :: Settle.Settle -> ObjectId.ObjectId -> Zone.Zone -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneResolvingReturning settle oid requestedDest = Core.changeZoneAttaching settle Nothing Set.empty oid requestedDest LibraryPosition.defaultValue Nothing TapState.Untapped Map.empty Nothing Nothing Facing.FaceUp False False CarryOver.NotCarried True Seq.empty

-- CR 702.6e: `attach` with Attach.attachmentAsThoughCreature's legality test,
-- Effect.AttachAsThoughCreature's funnel.
attachAsThoughCreature :: ObjectId.ObjectId -> Recipient.Recipient -> Game.Type.Game ()
attachAsThoughCreature = Core.attachVia Attach.attachmentAsThoughCreature
