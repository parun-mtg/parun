{-# LANGUAGE Safe #-}

-- What crosses a zone change with an object (CR 400.7's exceptions): links,
-- counters, watches, perpetual changes, and the order a melded pair's cards go into a zone.
module Parun.Engine.Event.Carry where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.RulePermission as RulePermission
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CarryOver as CarryOver
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- CR 713.8a: "if a melded permanent is put into its owner's graveyard or
-- library, that player may arrange the two cards in any order." Answers the
-- components in the order they are to be PUT INTO the zone;
-- Prompt.OrderComponentCards says how that maps onto which card ends up on top.
--
-- The OWNER is asked, which is the rule's "that player": the sentence's subject
-- is the melded permanent put into ITS OWNER's graveyard or library, and
-- changeZoneAttaching's `pid` is Object.owner for exactly the reason
-- Game.insertIntoZone keys those two zones by it (CR 400.3).
--
-- Read off `dest` and never off the source's identity: the two named zones are
-- the rule's own condition, and CR 731.3a restates the whole sentence for a
-- merged permanent, which reaches this through the same Seq.
--
-- Exile is NOT here. CR 713.8b gives that case to the EXILING player and asks
-- about relative timestamps rather than an arrangement, so it is a different
-- question of a different player, asked after the placements in
-- changeZoneAttaching (Restamp.orderFor).
--
-- Not asked for fewer than two cards, which is not an elision: with one card
-- there is one arrangement, and with none there is nothing to arrange.
--
-- FILTERED, NOT TRUSTED: Game.permute keeps the melded order for an answer that
-- is not a permutation of the offered indices.
arrangeComponents :: PlayerId.PlayerId -> Zone.Zone -> Seq.Seq MergeComponent.MergeComponent -> Game.Type.Game (Seq.Seq MergeComponent.MergeComponent)
arrangeComponents pid dest components =
  if Seq.length components < 2 || (dest /= Zone.Graveyard && dest /= Zone.Library)
    then pure components
    else do
      gs <- State.get
      let offered = Foldable.toList components
      -- The PROMPT names printings, which is what a player picking an order sees;
      -- the permutation is applied to the components themselves, so a token
      -- component keeps its kind through the arrangement.
      answer <- Game.choose (Prompt.OrderComponentCards (Decide.deciderFor pid gs) pid dest (fmap Game.printingOfComponent offered))
      pure (Seq.fromList (Game.permute offered answer))

-- CR 400.7a: effects that change a permanent spell's characteristics or
-- controller keep applying to the permanent it becomes. CR 400.7 mints a fresh
-- id for that permanent, so an effect stored against the SPELL's id would stop
-- naming it; this re-keys the ones that do.
--
-- THE INVARIANT: no case on any effect's identity. Every stored
-- ContinuousEffect qualifies by CLASSIFICATION -- Projection.layer puts each
-- modification in one of CR 613.1's layers, and every layer either changes a
-- characteristic (CR 109.3) or the controller (CR 613.1b), which are exactly
-- what this rule carries over.
--
-- Only Affected.TheseObjects is re-keyed, because that is the only arm a
-- resolution effect ever stores (CR 611.2c locks the set); the dynamic arms
-- belong to static abilities and are re-derived each projection.
--
-- CR 400.7c is the SECOND half, and rides the same re-keying: a prevention
-- effect that applies to damage from a permanent spell keeps applying to damage
-- from the permanent it becomes. CR 609.7a says the same thing from the choice's
-- side -- "if the player chooses a permanent spell, the effect will apply to any
-- damage dealt by that spell and any damage dealt by the permanent that spell
-- becomes when it resolves" -- and that is the rule the pool's producer plays
-- to: Auriok Replica's chosen source, since Resolve.damageSourceCandidates
-- offers the spells on the stack.
--
-- Called INSIDE changeZoneAttaching, before the CR 614.1c entry loop and only
-- where the settled destination is the battlefield, and Parun.Types.CarryOver is
-- how the move says whether CR 400.7's exception is the one it is making. Scoped
-- to Parun.Engine.Stack's two permanent-spell branches.
--
-- CR 400.7b rides it too where a permission's rider granted the ability: that
-- grant is STORED against the spell as it is cast (permissionRiders), so this
-- re-keys it like any other row. Parun.CastPermissionSpec's "CR 400.7b / 611.3d
-- the permanent a graveyard cast became keeps the rider past the Paragon"
-- proves it.
--
-- CR 607.2q rides it as well: `relink` below.
--
-- So does a floating entry replacement naming the spell by slot, though no CR
-- 400.7 exception is involved: `reenter` below.
--
-- So does a static ability's grant to the spell (The Caldaia's blitz):
-- Parun.Engine.Stack.carryGrants stores it against the spell just before the
-- move, and this re-keys it. Parun.PlanechaseSpec's "CR 400.7b" group proves it.
-- The one the spell was cast for is stored as it is cast (castForGrant).
--
-- CR 400.7d rides it too: the board the spell became cast on
-- (Snapshots.boardAsCast) is re-keyed to the permanent, whose own abilities
-- read "as you cast this spell" off it (`recast` below).
--
-- CR 400.7g is implemented on Parun.Engine.Cast.keywordsBefore and
-- Parun.Types.Object.castGrants rather than here.
--
-- A land play (CarryOver.Played) runs `reenter` alone: a card's own play
-- permission's "each land played this way enters tapped" watches that one entry, as Boreal
-- Outrider's row watches a spell's.
carryOver :: CarryOver.CarryOver -> ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game ()
carryOver carrying oldId newId = case carrying of
  CarryOver.NotCarried -> pure ()
  CarryOver.Played ->
    State.modify' $ \gs ->
      gs {GameState.stored = (GameState.stored gs) {StoredEffects.replacements = fmap (reenter oldId newId) (StoredEffects.replacements (GameState.stored gs))}}
  CarryOver.Carried ->
    State.modify' $ \gs ->
      let referred = recast oldId newId (referTo oldId newId gs)
       in referred {GameState.stored = (GameState.stored referred) {StoredEffects.replacements = fmap (reenter oldId newId) (StoredEffects.replacements (GameState.stored referred))}}

-- carryOver's CR 400.7d half for the board the spell became cast on: Orator of
-- Ojutai's and Scaleguard Sentinels' "as you cast this spell". Their scenarios
-- under data/scenarios prove it.
recast :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
recast oldId newId gs =
  let snapshots = GameState.snapshots gs
      boards = Snapshots.boardAsCast snapshots
   in case Map.lookup oldId boards of
        Nothing -> gs
        Just board -> gs {GameState.snapshots = snapshots {Snapshots.boardAsCast = Map.insert newId board (Map.delete oldId boards)}}

-- CR 601.2i: drops the board `oid` became cast on (Snapshots.boardAsCast)
-- unless `reader` picks one out of Projection.readsCastBoard's answer for
-- it: the permanent's half once it has entered as whatever it copied
-- (Parun.Engine.Stack), the spell's half as it leaves the stack for anything
-- else (Parun.Engine.Event.Core). Parun.Engine.Cast.fileCastBoard files every
-- permanent spell's board for a copy's sake; this keeps only the read ones.
forgetCastBoard :: ((Bool, Bool) -> Bool) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
forgetCastBoard reader oid gs =
  let snapshots = GameState.snapshots gs
      boards = Snapshots.boardAsCast snapshots
   in if not (Map.member oid boards) || reader (Projection.readsCastBoard (Projection.project oid gs))
        then gs
        else gs {GameState.snapshots = snapshots {Snapshots.boardAsCast = Map.delete oid boards}}

-- CR 702.140f: an effect referring to or modifying a mutating creature spell
-- refers to or modifies the permanent it merged with. carryOver's re-keying
-- without `reenter`, which `merge` runs: CR 731.2b's merge is no entry, so no
-- EntryR row watches it.
referTo :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
referTo oldId newId gs =
  gs
    { GameState.stored = (GameState.stored gs) {StoredEffects.continuousEffects = fmap (reanchor oldId (Set.singleton newId)) (StoredEffects.continuousEffects (GameState.stored gs)), StoredEffects.replacements = fmap (rewatch oldId newId) (StoredEffects.replacements (GameState.stored gs))},
      GameState.exiledWith = fmap (relink oldId newId) (GameState.exiledWith gs)
    }

-- carryOver's CR 607.2q half: a card exiled to pay the cost of a permanent spell
-- is linked to the permanent that spell becomes, so a link naming the spell
-- names the permanent instead, as the one a copy of the spell shares does for
-- its token (CR 707.10f). Parun.Engine.Cost.linkPaidExiles is the
-- writer; Parun.CostSpec's Champion of the Weird group and Skyway Robber's and
-- Fear of Abduction's scenarios are the proofs.
relink :: ObjectId.ObjectId -> ObjectId.ObjectId -> ExileLink.ExileLink -> ExileLink.ExileLink
relink oldId newId link =
  let renamed oid = if oid == oldId then newId else oid
   in link {ExileLink.source = renamed (ExileLink.source link), ExileLink.copies = Set.map renamed (ExileLink.copies link)}

-- carryOver's CR 614.1d half: "that creature enters with an additional +1/+1
-- counter on it" (Boreal Outrider) is a replacement from another source (CR
-- 614.12) watching ONE event, the spell becoming a permanent and entering (CR
-- 608.3a). CR 614.1 applies it as that event would happen, while its slot still
-- names the spell, so re-keying the slot onto the arrival before the entry loop
-- reads it is that reading -- not a CR 400.7 exception. Parun.ManaSymbolSpec's
-- BorealOutrider group proves it. A spell that leaves the stack any other way
-- is never found again: the scenario
-- cr-614-1-a-countered-spell-s-boreal-outrider-counter-never-finds-the-card-again
-- proves that no other move re-keys the row.
--
-- Only an EntryR row: a row of any other class watches an event about the spell
-- itself (a ZoneChangeR's "if that spell would be put into a graveyard"), which
-- the permanent, a new object (CR 400.7), never is. A regression fence: the
-- floating rows in data/cards/ naming a spell by slot outside an EntryR (Dire
-- Fleet Daredevil, Storm of Memories, Rod of Absorption; 2026-10-27) all name
-- an instant or sorcery spell, as Parun.Engine.Cast.installPermissionExile's
-- does for the one permission granting it (The Great Work).
reenter :: ObjectId.ObjectId -> ObjectId.ObjectId -> ActiveReplacement.ActiveReplacement -> ActiveReplacement.ActiveReplacement
reenter oldId newId row = case ActiveReplacement.effect row of
  ReplacementEffect.EntryR _ -> renameSlots oldId newId row
  _ -> row

-- A floating row's captured slots with every naming of `old` renamed to `new`:
-- the one rewrite behind `reenter` above and CR 400.7h's
-- Parun.Engine.Cast.followIntoSpell, which differ only in which rows they pick.
renameSlots :: ObjectId.ObjectId -> ObjectId.ObjectId -> ActiveReplacement.ActiveReplacement -> ActiveReplacement.ActiveReplacement
renameSlots old new row =
  row {ActiveReplacement.slots = fmap (Set.map (Binding.renameRecipientObject old new)) (ActiveReplacement.slots row)}

-- carryOver's damage-row half, and CR 400.7c's whole of it: a floating damage row
-- watching the spell watches the permanent instead. DamagePattern.whichSource is
-- the one field that can name a permanent spell -- CR 609.7a's chosen source is
-- baked into it, and the rule's own last sentence is what follows the choice
-- across the zone change. Its `whichRecipient` neighbour cannot hold one: CR
-- 120.3's recipient is a player or a permanent, and a spell is neither.
--
-- DamageR is the only arm of Parun.Types.ReplacementEffect carrying a
-- DamagePattern, which is what makes the fallthrough below exhaustive rather
-- than lazy -- a new arm would have to grow a baked id before it wanted one.
--
-- THE INVARIANT: no case on any effect's identity. DamageR is CR 614.1a's
-- CLASSIFICATION of a replacement -- which damage events it intercepts -- and
-- the arms below ask nothing else.
--
-- The row's TARGETED sibling in the same field (Dovin, Hand of Control's "dealt
-- by target permanent") is unreachable here rather than a second reading: a
-- target is declared on the stack against a permanent (CR 601.2c), so no id it
-- holds is ever a permanent spell's.
--
-- PlayerEffect.DamageCantBePrevented and its CR 614.17 twin carry the same
-- pattern type and are left alone: neither sentence is a prevention effect, so
-- CR 400.7c does not speak to them. Whippoorwill's stored prohibition does name
-- an object -- DamagePattern.whichRecipient, baked from a slot -- and it is a
-- RECIPIENT, which the paragraph above says a permanent spell can never be.
-- Lava Burst's Filter.IsSource is the other half of the same field and is
-- not re-keyed either -- it names a SORCERY spell, which becomes no permanent.
rewatch :: ObjectId.ObjectId -> ObjectId.ObjectId -> ActiveReplacement.ActiveReplacement -> ActiveReplacement.ActiveReplacement
rewatch oldId newId row = case ActiveReplacement.effect row of
  ReplacementEffect.DamageR damage
    | DamagePattern.whichSource (DamageR.matching damage) == Just oldId ->
        let pattern_ = DamageR.matching damage
         in row {ActiveReplacement.effect = ReplacementEffect.DamageR damage {DamageR.matching = pattern_ {DamagePattern.whichSource = Just newId}}}
  _ -> row

-- Alchemy's "perpetually": the stored effects that FOLLOW their objects across a
-- zone change, re-anchored to every incarnation that just arrived. No rule of the
-- CR names the word -- it is digital-only, and the printed sentence is the
-- authority -- so the citation here is for what the rules DO settle: CR 400.7
-- makes the arriving object a new one with no memory of the old, which is why
-- every other stored effect is left pointing at an id nothing answers to, and CR
-- 611.2c is why there is a FIXED id set here to rewrite rather than a filter to
-- re-derive. Neither rule licenses the rewrite; only the printed word does.
--
-- carryOver's shape and reanchor's rewrite, with two differences. It is not
-- gated on Parun.Types.CarryOver or on the destination, because the sentence
-- names neither: the effect follows the card onto the battlefield, into a
-- graveyard, into a hand and back out again. And it re-anchors only the
-- CONTINUOUS effects, not the replacements beside them -- CR 400.7c's carrier is
-- a different sentence, and no printed perpetual rider is a prevention effect.
--
-- Parun.Engine.Expiry.follows is asked rather than a case on the arm, since that
-- module is the only one that may case on Parun.Types.Expiry.
--
-- EVERY arrival and not just the leading one, which is CR 713.8c: "if an effect
-- can find the new object that a melded permanent becomes as it leaves the
-- battlefield, it finds both cards ... if that effect causes actions to be taken
-- upon those cards, the same actions are taken upon each of them". Following an
-- object across the zone change is finding what it became, so a CR 713.8a
-- arrangement's trailing card is named as well as its leading one. That is a
-- THIRD difference from carryOver beside it, which names the head alone because
-- CR 400.7a's exception is about the permanent a SPELL becomes and a spell melds
-- into nothing. data/scenarios/meld/'s CR 713.8c cases are the proof.
-- docs/decisions/how-perpetual-effects-follow-a-meld.md.
--
-- meld calls this too, one component at a time -- the same shape read backwards,
-- two departures with one arrival each. Its own comment has the reason.
perpetuate :: ObjectId.ObjectId -> Seq.Seq ObjectId.ObjectId -> Game.Type.Game ()
perpetuate oldId newIds = State.modify' (perpetuated oldId (Set.fromList (Foldable.toList newIds)))

-- perpetuate's rewrite on a bare state, for a new object minted without a zone
-- change (forgetShown), or come home from a subgame
-- (Parun.Engine.Setup.followHome).
perpetuated :: ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
perpetuated oldId arrivals gs =
  let follow eff =
        if Expiry.follows (ContinuousEffect.expiry eff)
          then reanchor oldId arrivals eff
          else eff
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.continuousEffects = fmap follow (StoredEffects.continuousEffects (GameState.stored gs))}}

-- carryOver's and perpetuate's per-effect half: swap oldId for the arriving ids
-- in a locked affected set that names it, and leave every other effect alone. A
-- SET of new ids rather than one, because CR 713.8's split makes a single
-- departure into two arrivals; carryOver passes a singleton, since the road it
-- gates is the one a melded permanent cannot take -- CR 713.8's own condition is
-- a departure FROM the battlefield, and carryOver runs only for an arrival ONTO
-- it.
reanchor :: ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> ContinuousEffect.ContinuousEffect Card.Type.Card -> ContinuousEffect.ContinuousEffect Card.Type.Card
reanchor oldId newIds eff = case ContinuousEffect.affected eff of
  Affected.TheseObjects oids
    | Set.member oldId oids ->
        eff {ContinuousEffect.affected = Affected.TheseObjects (Set.union newIds (Set.delete oldId oids))}
  _ -> eff

-- CR 400.7 / 614.6: an entry undone, the continuous effects its loop stored
-- since `since` naming `oid` no more, as unenter does for a moved card. A minted
-- object a redirect took keeps its id, so without this a creature type or
-- keyword an EntersWith row gave it (Master Biomancer's Mutant) stayed on the
-- card in exile. The scenario
-- hallowed-moonlight-exiles-a-conjured-card-master-biomancer-made-a-mutant
-- proves it.
forgetSince :: Timestamp.Timestamp -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
forgetSince since oid gs =
  let forget eff = if ContinuousEffect.timestamp eff < since then Just eff else unname oid eff
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.continuousEffects = Maybe.mapMaybe forget (StoredEffects.continuousEffects (GameState.stored gs))}}

-- `eff` with `oid` out of its locked affected set, and gone once the set is
-- empty.
unname :: ObjectId.ObjectId -> ContinuousEffect.ContinuousEffect Card.Type.Card -> Maybe (ContinuousEffect.ContinuousEffect Card.Type.Card)
unname oid eff = case ContinuousEffect.affected eff of
  Affected.TheseObjects oids
    | Set.member oid oids ->
        let rest = Set.delete oid oids
         in if Set.null rest then Nothing else Just eff {ContinuousEffect.affected = Affected.TheseObjects rest}
  _ -> Just eff

-- CR 614.6 / 616.1e: a card's entry a redirect took, unmade for the card alone,
-- so what the entry loop applied before the redirect stands (Wood Elemental's
-- sacrifice): `newId` is gone, and `oid` is back where `unentered` held it, with
-- what the move re-keyed to `newId` (carryOver, perpetuate) re-keyed back. A
-- stored effect made inside the loop names `newId` no more. Proved by the
-- scenarios hallowed-moonlight-exiles-a-wood-elemental-card-after-it-sacrifices
-- and hallowed-moonlight-exiles-a-card-that-enters-as-a-copy-of-a-creature.
unenter :: GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
unenter unentered oid newId gs =
  let restore field = Map.alter (const (Map.lookup oid (field unentered))) oid
      unanchor eff
        | ContinuousEffect.timestamp eff < Bookkeeping.nextTimestamp (GameState.bookkeeping unentered) = Just (reanchor newId (Set.singleton oid) eff)
        | otherwise = unname newId eff
      deleted = Game.deleteObject newId gs
      placed = maybe deleted (\origin -> Game.returnToOrigin oid origin deleted) (Game.entryOriginOf oid unentered)
      stacked = case List.elemIndex oid (TurnRegisters.stack (GameState.turn unentered)) of
        Just index -> let (above, below) = List.splitAt index (TurnRegisters.stack (GameState.turn placed)) in above <> (oid : below)
        Nothing -> TurnRegisters.stack (GameState.turn placed)
   in placed
        { GameState.objects = restore GameState.objects (GameState.objects placed),
          GameState.turn =
            (GameState.turn placed)
              { TurnRegisters.stack = stacked,
                TurnRegisters.stackedIn = restore (TurnRegisters.stackedIn . GameState.turn) (TurnRegisters.stackedIn (GameState.turn placed))
              },
          GameState.snapshots =
            (GameState.snapshots placed)
              { Snapshots.lastKnown = restore (Snapshots.lastKnown . GameState.snapshots) (Snapshots.lastKnown (GameState.snapshots placed)),
                Snapshots.stackArchive = restore (Snapshots.stackArchive . GameState.snapshots) (Snapshots.stackArchive (GameState.snapshots placed))
              },
          GameState.stored = (GameState.stored placed) {StoredEffects.continuousEffects = Maybe.mapMaybe unanchor (StoredEffects.continuousEffects (GameState.stored placed)), StoredEffects.replacements = fmap (rewatch newId oid . reenter newId oid) (StoredEffects.replacements (GameState.stored placed))},
          GameState.exiledWith = fmap (relink newId oid) (GameState.exiledWith placed)
        }

-- CR 122.2: `arriving`, what the object `oid` becomes as it moves, with the
-- counters an ability of its own says remain on it (RulePermission.keepsCounters,
-- asked of `asOf`, the board the move began on). "Any zone other than a
-- player's hand or library" is CR 400.2's public zones. They are not put on it,
-- so nothing is recorded and no CR 614.16 row sees them, and each kind keeps
-- the timestamp of its last placement (CR 613.7c).
--
-- Every object a melded or merged permanent becomes keeps them all: the
-- ability's effect finds each (CR 713.8c, 731.3c), and CR 123.5c's choice of
-- one is stickers' alone.
keepingCounters :: GameState.GameState -> ObjectId.ObjectId -> Object.Object -> Object.Object -> Object.Object
keepingCounters asOf oid departing =
  let held = Map.filter (> 0) (Object.counters departing)
      kept = not (Map.null held) && RulePermission.keepsCounters oid asOf
   in \arriving ->
        if kept && not (Game.isHiddenZone (Object.zone arriving))
          then arriving {Object.counters = held, Object.counterTimestamps = Map.restrictKeys (Object.counterTimestamps departing) (Map.keysSet held)}
          else arriving
