{-# LANGUAGE Safe #-}

-- An object's last-known record and its leaving the game or the battlefield
-- (CR 608.2h, 800.4a, 611.2a).
module Parun.Engine.Event.Leave where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Event.Copy as Copy
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.LinkReaders as LinkReaders
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.BecameUnattached as BecameUnattached
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.Expiry as Expiry.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlaysLand as PlaysLand
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TokenCopy as TokenCopy
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- CR 604.2 ends a static ability's continuous effect the moment its permanent
-- leaves the battlefield. A card whose own text overrides that -- Titania's
-- Song's "If this enchantment leaves the battlefield, this effect continues
-- until end of turn" -- needs the effect to outlive the ability generating it,
-- and the only way an effect outlives its source is to become a STORED one (CR
-- 611.2). So the abilities this permanent prints with a StaticAbility.lingers
-- duration are handed over here, as it goes.
--
-- Everything is read from `gs`, the board the permanent is still on and still
-- projecting from, so what is handed over is the effect that was actually
-- applying. Its set is then fixed for good
-- (docs/decisions/whether-a-lingering-static-effects-set-is-fixed-as-its-permanent-leaves.md):
-- the noncreature artifacts Titania's Song names at THIS instant, never the
-- live filter -- an artifact that enters after the Song is gone is not
-- animated. The scenario
-- expiry/cr-611-2a-whole-card-the-animation-outlives-titania-s-song-and-ends-at-cleanup
-- proves both halves, and its Humility sibling
-- expiry/cr-604-2-an-ordinary-static-ability-does-not-linger-past-its-permanent
-- is the control for the gate: an ability with no such clause hands over
-- nothing and ends at once.
--
-- The timestamp is the departing permanent's own, the one CR 613.7a already gave
-- this effect, rather than a fresh one: the card says "this effect CONTINUES",
-- so it is the same effect and nothing reorders it against its neighbours within
-- its layers. CR 613.7b's fresh timestamp belongs to an effect the resolution of
-- a spell or ability creates, and nothing resolved here.
--
-- ONE stored effect per PART, since a stored effect carries a single
-- modification. CR 613.6's "one set for the whole effect" survives that split by
-- construction: frozenStaticParts freezes every part of an ability to the same
-- objects, so asking each of them separately can only get the same answer back.
--
-- `lastController` is CR 109.5's "you" for the arming, read from the same
-- pre-departure board.
--
-- THREE roads reach this, because a permanent leaves the battlefield three ways:
-- Core.changeZoneAttaching for a zone change, and two that take it out of the
-- GAME without one -- Parun.Engine.Departure.objectsLeaveWith for CR 800.4a's
-- first clause, and Parun.Engine.Setup.applyCrossings for CR 730.4a's card a
-- subgame brought in. No gate is written here: this function is asked about a
-- permanent that has already been decided to be leaving, and each caller decides
-- that its own way -- the funnel off Object.zone, and both roads out of the game
-- off GameState.battlefield membership, which is CR 702.26b on those: a
-- phased-out permanent is treated as though it does not exist, so it was
-- generating no effect to continue -- CR 702.26k still takes it out of the game
-- with its owner.
--
-- Short-circuited on the cheap COPIABLE read (Projection.staticAbilitiesOf,
-- which is projection-free), so an ordinary zone change -- every one in the pool
-- but this card's -- never pays for the projection frozenStaticParts spends.
--
-- That read and not the printed face, because `n` is CR 613.6's index into the
-- list Projection.permanentParts tagged, and that walk reads the copiable list
-- (CR 707.2a). Indexing a different list here would join the wrong ability's
-- duration onto the frozen part, with no type error to say so.
lingeringHandover :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [ContinuousEffect.ContinuousEffect Card.Type.Card]
lingeringHandover oid lastController gs =
  let lingering :: [(Natural.Type.Natural, Duration.Duration)]
      lingering = do
        (n, sa) <- zip [0 ..] (Projection.staticAbilitiesOf oid gs)
        duration <- Maybe.maybeToList (StaticAbility.lingers sa)
        pure (n, duration)
   in if Foldable.null lingering
        then []
        else do
          (n, ts, modification, frozen) <- Projection.frozenStaticParts oid gs
          duration <- fmap snd (filter ((== n) . fst) lingering)
          -- No bindings to bake a CR 611.2b condition against: this duration is
          -- a PRINTED static ability's, and no resolution chose anything for it.
          expiry <- Maybe.maybeToList (Expiry.arm Nothing Map.empty lastController oid duration gs)
          pure
            ContinuousEffect.MkContinuousEffect
              { ContinuousEffect.source = oid,
                ContinuousEffect.timestamp = ts,
                ContinuousEffect.expiry = expiry,
                ContinuousEffect.modification = modification,
                ContinuousEffect.textBoxes = Nothing,
                ContinuousEffect.affected = Affected.TheseObjects frozen
              }

-- CR 611.3d, with CR 400.7h / 400.7i to find the object: the effects `src`'s
-- Affected.PlayedThisWay abilities store against `played`, the card its play
-- permission was just used for -- Serra Paragon's "if you do, it gains". Asked
-- of `gs`, the board the permission was offered on, so a source that a cost of
-- the same cast took off the battlefield still hands its rider over.
--
-- STORED rather than derived, which is CR 611.3d's own exception to CR 611.3a:
-- the ability lasts as long as the rider says, or to the end of the game, and
-- neither the source leaving nor the spell becoming a permanent ends it. The
-- spell-to-permanent half is carryOver's re-keying of a TheseObjects row (CR
-- 400.7b).
--
-- The timestamp is the source's, lingeringHandover's reason: CR 613.7a gave this
-- effect that timestamp, and nothing resolved to give it a fresh one.
--
-- Short-circuited on the copiable read for lingeringHandover's reason, and
-- indexed through it for the same one.
permissionRiders :: ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> [ContinuousEffect.ContinuousEffect Card.Type.Card]
permissionRiders src gs played =
  let riders :: [(Natural.Type.Natural, Duration.Duration)]
      riders = do
        (n, sa) <- zip [0 ..] (Projection.staticAbilitiesOf src gs)
        case StaticAbility.affected sa of
          Affected.PlayedThisWay duration -> pure (n, duration)
          _ -> []
      controller = Projection.controllerOf src gs
   in if Foldable.null riders
        then []
        else do
          (n, ts, modification, _) <- Projection.frozenStaticParts src gs
          duration <- fmap snd (filter ((== n) . fst) riders)
          you <- Maybe.maybeToList controller
          expiry <- Maybe.maybeToList (Expiry.arm Nothing Map.empty you src duration gs)
          pure
            ContinuousEffect.MkContinuousEffect
              { ContinuousEffect.source = src,
                ContinuousEffect.timestamp = ts,
                ContinuousEffect.expiry = expiry,
                ContinuousEffect.modification = modification,
                ContinuousEffect.textBoxes = Nothing,
                ContinuousEffect.affected = Affected.TheseObjects (Set.singleton played)
              }

-- CR 607.2h / 611.3d: does a play of `oid` by `pid` under `src`'s permission
-- give what one under another object's does not -- a rider (permissionRiders), or
-- a trigger of `src`'s that watches its own permission and admits the card? Asked
-- of `gs`, the board the play is proposed on, the card read as its player's.
--
-- Of the trigger, the Filter alone: a zone, a turn or a "while" that will not
-- hold is not asked, so the player may be offered a choice that changes nothing,
-- never denied one that does. The scenario
-- cr-607-2h-an-equipment-cast-under-galea-attaches-itself-beside-an-older-future-sight
-- proves the cast; the land arm is a regression fence, every land permission
-- in data/cards/ with such a trigger being budgeted.
permissionLinked :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> Bool
permissionLinked pid src gs oid =
  let admits = Filter.matches (Projection.sourceContext gs (Projection.controllerOf src gs) src) (Projection.viewOfSpell pid oid gs)
      watches condition = case condition of
        TriggerCondition.AnyOf conditions -> Foldable.any watches conditions
        TriggerCondition.SpellCast cast | SpellCast.thisWay cast -> case SpellCast.spell cast of
          ActingPermanent.Self -> False
          ActingPermanent.Matching f -> admits f
        TriggerCondition.PlayerPlaysLand played | PlaysLand.thisWay played -> admits (PlaysLand.filter played)
        _ -> False
   in not (Foldable.null (permissionRiders src gs oid))
        || Foldable.any (watches . TriggeredAbility.condition) (Projection.triggeredAbilitiesOf src gs)

-- CR 400.7b: what other objects' static abilities are granting `spell` right
-- now, one stored row per part (Projection.staticPartsOn), each at the granting
-- ability's timestamp (CR 613.7a). Expiry.Never is CR 611.3d's "if no duration
-- is stated, it lasts until the end of the game".
--
-- A keyword granted at the spell's own mana cost is priced at the cost it has
-- HERE, the cost Object.castUsing records if it is paid: CR 702.152b's "that
-- blitz ability" is the instance paid for, so a permanent that becomes a copy
-- of something else keeps Henzie "Toolbox" Torre's blitz as paid. Parun.CastSpec's
-- "Henzie" group proves it with a Clone.
staticGrantsTo :: ObjectId.ObjectId -> GameState.GameState -> [ContinuousEffect.ContinuousEffect Card.Type.Card]
staticGrantsTo spell gs =
  let priced modification = case modification of
        Modification.GainKeywordAtManaCost keyword -> Modification.GainKeyword (Keyword.withCost keyword (Just (Projection.project spell gs)))
        _ -> modification
      row (src, ts, modification) =
        ContinuousEffect.MkContinuousEffect
          { ContinuousEffect.source = src,
            ContinuousEffect.timestamp = ts,
            ContinuousEffect.expiry = Expiry.Type.Never,
            ContinuousEffect.modification = priced modification,
            ContinuousEffect.textBoxes = Nothing,
            ContinuousEffect.affected = Affected.TheseObjects (Set.singleton spell)
          }
   in fmap row (Projection.staticPartsOn spell gs)

-- CR 611.3d: the row for the keyword `castFor` that `spell` is being cast for,
-- where a static ability grants it and part of it functions on the battlefield:
-- that part lasts past the granter, so it is stored as the spell is cast.
-- Ashling, the Limitless's ruling (2025-11-17) states it for evoke. One row,
-- one alternative cost being paid (CR 601.2b): of two equal grants, the one
-- `instanced` names (Object.castInstance). An additional cost allows no
-- cast, so its keyword is not stored
-- (docs/decisions/whether-a-granted-offspring-outlives-its-granter.md).
--
-- While the granter stays, the spell has the keyword from this row and from the
-- live ability both; nothing on the stack reads the second, and
-- Parun.Engine.Stack.carryGrants stores no second row for the permanent.
-- Parun.Engine.Stack.armBecame, asking what the spell itself still has, reads
-- past this row (withoutCastForGrant).
castForGrant :: Maybe Keyword.Type.Keyword -> Maybe KeywordInstance.KeywordInstance -> ObjectId.ObjectId -> GameState.GameState -> [ContinuousEffect.ContinuousEffect Card.Type.Card]
castForGrant castFor instanced spell gs =
  let paidFor row = case instanced of
        Just (KeywordInstance.Granted src ts _) -> ContinuousEffect.source row == src && ContinuousEffect.timestamp row == ts
        Just (KeywordInstance.Own _) -> False
        Nothing -> True
   in case castFor of
        Just keyword
          | Keyword.functionsOnBattlefield keyword ->
              take 1 (filter (\row -> ContinuousEffect.modification row == Modification.GainKeyword keyword && paidFor row) (staticGrantsTo spell gs))
        _ -> []

-- CR 611.3a-b: the board without the row castForGrant stored for `spell`, cast
-- for `castFor`: what grants the spell that keyword while it is on the stack,
-- CR 611.3d keeping only a part that "functions only on the battlefield".
--
-- The row is known by its shape. A resolved effect's grant lasting as long
-- would read alike, but nothing gives a spell the keyword it was already cast
-- for; Alchemy's "perpetually" is Expiry.Perpetual and stays.
withoutCastForGrant :: Maybe Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
withoutCastForGrant castFor spell gs = case castFor of
  Nothing -> gs
  Just keyword ->
    let isCastForGrant row =
          ContinuousEffect.modification row == Modification.GainKeyword keyword
            && ContinuousEffect.affected row == Affected.TheseObjects (Set.singleton spell)
            && ContinuousEffect.expiry row == Expiry.Type.Never
        stored = GameState.stored gs
     in gs {GameState.stored = stored {StoredEffects.continuousEffects = filter (not . isCastForGrant) (StoredEffects.continuousEffects stored)}}

-- Stop being an object at all, the CR 701.42a half of melding that
-- Game.removeFromZones alone does not do: the id leaves its zone AND the object
-- table, so nothing can look it up afterwards. Unknown ids are left alone.
--
-- CR 608.2h's record is filed in the same write, from the same pre-removal board,
-- for changeZoneAttaching's reason: this is the last moment the object's
-- information is known, and the id it is filed under is the id an ability on the
-- stack still carries as its source (CR 113.7). Every field is read exactly as
-- that funnel reads them, off `obj` rather than off any incarnation, since nothing
-- survives this write to read them from.
forgetObject :: GameState.GameState -> ObjectId.ObjectId -> GameState.GameState
forgetObject gs oid = case lastKnownRecord gs oid of
  Nothing -> gs
  Just known ->
    let cleared = Game.deleteObject oid gs
     in cleared {GameState.snapshots = (GameState.snapshots cleared) {Snapshots.lastKnown = Map.insert oid known (Snapshots.lastKnown (GameState.snapshots cleared))}}

-- | CR 400.9: turn a face-up command-zone card face down and put it on the
-- bottom of this holder's supplementary deck of this kind, a new object. The
-- old id's CR 608.2h record is filed for an ability of it still on the stack.
-- Unknown ids are left alone.
turnFaceDownToBottom :: SideDeck.SideDeck -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
turnFaceDownToBottom kind holder oid gs = case Game.lookupObject oid gs of
  Nothing -> gs
  Just obj ->
    let (fresh, minted) = Game.freshObjectId gs
     in (Game.overSideDecks kind (Map.insertWith (flip (<>)) holder (Seq.singleton fresh)) minted)
          { GameState.command = Set.delete oid (GameState.command minted),
            GameState.objects = Map.insert fresh (Object.newIncarnation obj) (Map.delete oid (GameState.objects minted)),
            GameState.snapshots = (GameState.snapshots minted) {Snapshots.lastKnown = maybe id (Map.insert oid) (lastKnownRecord gs oid) (Snapshots.lastKnown (GameState.snapshots minted))}
          }

-- | CR 608.2h: what an object was, read off one board -- the record filed as it
-- ceases, under the id it had while it existed. Nothing for an id that board
-- does not hold.
--
-- The ONE builder of a LastKnown: the zone-change funnel, forgetObject,
-- leaveTheGame and counterOne's countered ability all file what this answers,
-- so no road out of a zone, off the stack or out of the game can come to
-- remember an object differently.
lastKnownRecord :: GameState.GameState -> ObjectId.ObjectId -> Maybe LastKnown.LastKnown
lastKnownRecord gs oid = fmap (lastKnownFrom gs oid) (Game.lookupObject oid gs)

-- lastKnownRecord for an object already in hand, which must be the one `gs`
-- holds under `oid`.
lastKnownFrom :: GameState.GameState -> ObjectId.ObjectId -> Object.Object -> LastKnown.LastKnown
lastKnownFrom gs oid obj =
  let -- CR 305.7's strip written in, so the record says what the land had.
      characteristics = Projection.withRulesTextStrip oid gs (Projection.project oid gs)
      copied = Copy.liveCopiedToken oid gs
      forced snapshot =
        seq (ObjectSnapshot.characteristics snapshot)
          . seq (Foldable.foldl' (flip seq) () (ObjectSnapshot.controller snapshot))
          . seq (ObjectSnapshot.owner snapshot)
          . seq (ObjectSnapshot.zone snapshot)
          . seq (ObjectSnapshot.home snapshot)
          . seq (ObjectSnapshot.lapsedGrants snapshot)
   in LastKnown.MkLastKnown
        characteristics
        -- CR 613.1b, and the reason this record is what a departure's trigger is
        -- read from: control is not a characteristic (CR 109.3), so it cannot ride
        -- the projection, and CR 603.3a asks who controlled a source that is
        -- already gone. The Object.owner fallback is unreachable rather than a
        -- guess: Projection.controllerOf answers `Just` for any id that resolves.
        (Maybe.fromMaybe (Object.owner obj) (Projection.controllerOf oid gs))
        -- CR 108.3, which no projection moves: read straight off the object.
        (Object.owner obj)
        (Object.source obj)
        -- CR 122.2: counters cease to exist on the zone change, so this is the last
        -- moment they can be recorded.
        (Object.counters obj)
        -- CR 123.1: the stickers, per-incarnation like the counters.
        (Object.stickers obj)
        -- CR 613.1a's layer, read off the copy binding and face `obj` carries,
        -- with CR 707.8a's other face and shown face beside it. The other face is
        -- forced as deep as the strict fields force the rest: a thunk under its
        -- Just would retain this board.
        (TokenCopy.values copied)
        ((\pc -> seq pc (Just pc)) =<< TokenCopy.turned copied)
        (TokenCopy.face copied)
        -- CR 303.4b / 301.5a with the arrow turned round, taken while the answer
        -- still exists (CR 603.10a). Each forced as deep as the strict fields
        -- force the rest, TokenCopy.turned's reason above.
        (Map.fromDistinctAscList (Maybe.mapMaybe (\x -> fmap (\snapshot -> forced snapshot (x, snapshot)) (Projection.objectSnapshot x gs)) (Set.toAscList (Game.attachments oid gs))))
        -- CR 303.4b in its own direction: what it was attached to (CR 608.2h).
        (Object.attachedTo obj)
        (Object.chosen obj)
        -- CR 607.5: which of its abilities' links a leave trigger reads.
        (Game.acquisitionOf oid gs)
        -- CR 508.1k / 509.1g.
        (Game.isAttacking oid gs)
        (Game.attackingAloneAmong oid gs)
        (Game.attackTargetOf oid gs)
        (Game.blockingOf oid gs)
        (Game.isBlockingAlone oid gs)
        -- CR 702.22c, for the same reason (CR 608.2h).
        (Game.bandmatesOf oid (TurnRegisters.combat (GameState.turn gs)))
        -- CR 310.9a: Nothing for everything that is not a battle.
        (Object.protector obj)
        -- CR 400.7d's cost record.
        (Object.paidCosts obj)
        (Object.castUsing obj)
        -- CR 601.2a's origin, for the same reason.
        (Object.castFrom obj)
        -- CR 702.47a's record, for the same reason.
        (Object.spliced obj)
        -- CR 115.1's targets, read while the spell is still on the stack.
        (Projection.targetSlotsOfStackObject gs oid)
        (Object.enteredUsing obj)
        -- CR 719.3d's record, for the same reason.
        (Object.prototyped obj)
        -- CR 107.3m's, for the same reason.
        (Object.announcedX obj)
        -- CR 601.2h's, for the same reason.
        (Object.manaSpent obj)
        (Object.manaSpentOnX obj)
        -- CR 700.2b's memory, per-incarnation (CR 400.7).
        (Object.chosenModes obj)
        -- CR 702.30a's echo window: per-incarnation, so this is the last moment it
        -- exists.
        (Object.controlClock obj)
        (Object.zone obj)
        -- CR 113.6p's home, read while the object is still on the board it asks.
        (Vanguard.homeZoneOf oid gs)
        -- CR 400.1: the pile it left.
        (Game.pileHolderOf oid gs)
        -- The "as long as" clauses (CR 611.3a), asked while there is still a board
        -- to ask them of.
        (Projection.lapsedGrantsOf (Projection.fullView gs) characteristics oid gs)
        (Game.isTapped oid gs)
        -- Unprinted: a face-down spell or exiled card leaving its zone is filed
        -- face up here, so IsFaceDown asked of its record is unsupported; the lint
        -- is Parun.FilterPositionLintSpec's "CR 608.2h no card asks IsFaceDown of
        -- an object that left a zone other than the battlefield".
        (Game.isFaceDownPermanent oid gs)
        -- CR 701.60b's marks and their kin, per-incarnation (CR 400.7).
        (Object.designations obj)
        (Object.designationValues obj)
        -- CR 701.15b's goaded, per-incarnation (CR 400.7) like the designations.
        (Object.goadedBy obj)
        -- CR 903.3's designation, read while the object still names its card.
        (Commander.isCommander oid gs)
        -- CR 400.7d's and CR 702.82b's records, per-incarnation (CR 400.7).
        (Binding.permanentRecord (Object.bindings obj))
        -- CR 106.7, asked while there is still a board to run its abilities on.
        (if Object.zone obj == Zone.Battlefield then Production.couldProduce gs oid else Set.empty)
        -- Before Carry.perpetuate hands them to the new object, each forced so
        -- the record keeps no board.
        (let followers = Expiry.following oid gs in Foldable.foldl' (flip seq) followers followers)
        -- Event.Reveal.remint's to write.
        Nothing

-- | An object leaves the GAME rather than a zone -- CR 800.4a's first clause,
-- or CR 730.4a's crossing into a subgame -- at the instant `asOf` describes,
-- applied to the running state `g`. The one step both roads share: CR 608.2h's
-- record and CR 604.2's handover are read off `asOf`, then the object is deleted
-- from `g` with everything keyed on it.
--
-- What goes with it, each keyed on the departing id:
--
--   * its combat entries -- CR 506.4 removes a permanent from combat as it
--     leaves the battlefield, and Game.ceaseCombat keeps CR 508.5's defending
--     player for it;
--   * GameState.movedUntil (CR 610.3), GameState.haunting (CR 702.55b),
--     GameState.encoded (CR 702.99b), GameState.exiledWith (CR 607.2a)
--     but where the link's source counts it (LinkReaders.countsOwnExiles),
--     GameState.exilePiles (CR 406.4) and GameState.exiledBeforeGame (CR
--     607.2n).
--
-- Only an entry whose KEY is the departing object goes. One whose VALUE names it
-- stays: a source-leaves watch then returns its object once the event is over, which
-- is what rule 610.3 asks for; rule 702.55b keeps naming the object a haunt
-- ability targeted after it is gone; CR 702.99c's encoding is checked where it
-- is read; and CR 607.2a's link keeps naming the object whose ability exiled a
-- card, which is the whole of what Hoarding Dragon's dies trigger reads.
--
-- CR 604.2: a permanent leaving the game has left the battlefield, so a card
-- whose text says its effect continues anyway -- Titania's Song -- hands that
-- effect over as it goes. Gated on GameState.battlefield membership rather than
-- Object.zone, which is CR 702.26b: a phased-out permanent was generating no
-- effect there is anything to continue.
--
-- Records no event: when each departure's events are recorded, and which zones
-- they name, is the caller's (leavingReveals is the CR 708.9 one,
-- leavingUnattachment CR 701.3d's).
leaveTheGame :: GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> GameState.GameState
leaveTheGame asOf g oid = case lastKnownRecord asOf oid of
  Nothing -> g
  Just known ->
    let handover
          | Set.member oid (GameState.battlefield asOf) = lingeringHandover oid (LastKnown.controller known) asOf
          | otherwise = []
        g1 = Game.ceaseCombat oid (Game.deleteObject oid g)
        combat = TurnRegisters.combat (GameState.turn g1)
     in g1
          { GameState.snapshots = (GameState.snapshots g1) {Snapshots.lastKnown = Map.insert oid known (Snapshots.lastKnown (GameState.snapshots g1))},
            GameState.stored = (GameState.stored g1) {StoredEffects.continuousEffects = handover <> StoredEffects.continuousEffects (GameState.stored g1)},
            GameState.turn =
              (GameState.turn g1)
                { TurnRegisters.combat = combat {Combat.struckFirst = fmap (Set.delete oid) (Combat.struckFirst combat)}
                },
            GameState.movedUntil = Map.delete oid (GameState.movedUntil g1),
            GameState.haunting = Map.delete oid (GameState.haunting g1),
            GameState.encoded = Map.delete oid (GameState.encoded g1),
            GameState.exiledWith = Map.update (\link -> if LinkReaders.countsOwnExiles g (ExileLink.source link) then Just link else Nothing) oid (GameState.exiledWith g1),
            GameState.exilePiles = Map.delete oid (GameState.exilePiles g1),
            GameState.exiledBeforeGame = Map.delete oid (GameState.exiledBeforeGame g1)
          }

-- | CR 701.3d: the unattachment of an Aura, Equipment or Fortification leaving
-- the game off the battlefield, read off `asOf`; the board CR 603.10c looks back
-- to is the caller's to file. None for a phased-out one (CR 702.26k), which
-- GameState.battlefield does not hold: a fence, since such an object's own
-- ability is offered only off the LeftTheGame it does not record either.
leavingUnattachment :: GameState.GameState -> ObjectId.ObjectId -> Maybe GameEvent.GameEvent
leavingUnattachment asOf oid
  | Set.member oid (GameState.battlefield asOf) =
      fmap (GameEvent.BecameUnattached . BecameUnattached.MkBecameUnattached oid) (Game.lookupObject oid asOf >>= Object.attachedTo)
  | otherwise = Nothing
