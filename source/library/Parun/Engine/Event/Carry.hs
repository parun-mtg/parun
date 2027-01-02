{-# LANGUAGE Safe #-}

-- What crosses a zone change with an object (CR 400.7's exceptions): links,
-- counters, watches, perpetual changes, and the order a melded pair's cards go into a zone.
module Parun.Engine.Event.Carry where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Attach as Attach
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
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
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Links as Links
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- CR 713.8a, 731.3a: the order an owner arranges a melded or merged permanent's
-- cards in, as they are put into a graveyard or library. Answers the order they
-- are to be PUT INTO the zone; Prompt.OrderComponentCards says which ends up on
-- top. Not exile: CR 713.8b asks the EXILING player, after the placements
-- (Restamp.orderFor).
--
-- Game.permute keeps the melded order for an answer that is no permutation.
--
-- Each owner arranges their own (ComponentCard.owner), `pid` the permanent's and
-- first.
arrangeComponents :: PlayerId.PlayerId -> Zone.Zone -> Seq.Seq MergeComponent.MergeComponent -> Game.Type.Game (Seq.Seq MergeComponent.MergeComponent)
arrangeComponents pid dest components =
  let ownerOf = Game.ownerOfComponent pid
      owners = ListUtils.nubOrd (pid : fmap ownerOf (Foldable.toList components))
   in Foldable.fold <$> traverse (\owner -> arrangeOwn owner dest (Seq.filter ((== owner) . ownerOf) components)) owners

arrangeOwn :: PlayerId.PlayerId -> Zone.Zone -> Seq.Seq MergeComponent.MergeComponent -> Game.Type.Game (Seq.Seq MergeComponent.MergeComponent)
arrangeOwn pid dest components =
  if Seq.length components < 2 || (dest /= Zone.Graveyard && dest /= Zone.Library)
    then pure components
    else do
      gs <- State.get
      let offered = Foldable.toList components
      -- The prompt names printings; the permutation is applied to the
      -- components, so a token component keeps its kind.
      answer <- Game.choose (Prompt.OrderComponentCards (Decide.deciderFor pid gs) pid dest (fmap Game.printingOfComponent offered))
      pure (Seq.fromList (Game.permute offered answer))

-- CR 400.7a: re-keys every effect stored against the SPELL's id to the
-- permanent it becomes. Only Affected.TheseObjects, the one arm a resolution
-- effect stores (CR 611.2c); the dynamic arms are re-derived each projection.
--
-- Called INSIDE changeZoneWithCause, before the CR 614.1c entry loop and only
-- where the settled destination is the battlefield.
--
-- The same re-keying carries:
--
-- - a prevention effect on the spell's damage (CR 400.7c, 609.7a; `rewatch`);
-- - an ability a permission's rider granted, stored as the spell is cast (CR
--   400.7b) (Parun.CastPermissionSpec's "CR 400.7b / 611.3d the permanent a
--   graveyard cast became keeps the rider past the Paragon");
-- - a static ability's grant to the spell, which Parun.Engine.Stack.carryGrants
--   stores just before the move, or castForGrant at the cast
--   (Parun.PlanechaseSpec's "CR 400.7b" group);
-- - CR 607.2q's link (`relink`);
-- - a floating entry replacement naming the spell by slot (`reenter`), which is
--   no CR 400.7 exception;
-- - the board the spell became cast on (CR 400.7d; `recast`).
--
-- CR 400.7g is on Parun.Engine.Cast.keywordsBefore and
-- Parun.Types.Object.castGrants instead.
--
-- A land play (CarryOver.Played) runs `reenter` alone, for a play permission's
-- "each land played this way enters tapped".
carryOver :: CarryOver.CarryOver -> ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game ()
carryOver carrying oldId newId =
  let played gs = gs {GameState.stored = (GameState.stored gs) {StoredEffects.replacements = fmap (reenter oldId newId) (StoredEffects.replacements (GameState.stored gs))}}
   in case carrying of
        CarryOver.NotCarried -> pure ()
        CarryOver.Played -> State.modify' played
        CarryOver.PlayedAsCopy -> State.modify' played
        CarryOver.Carried ->
          State.modify' $ \gs ->
            let referred = recast oldId newId (referTo oldId newId gs)
             in referred {GameState.stored = (GameState.stored referred) {StoredEffects.replacements = fmap (reenter oldId newId) (StoredEffects.replacements (GameState.stored referred))}}

-- carryOver's CR 400.7d half, the board the spell became cast on (Orator of
-- Ojutai's and Scaleguard Sentinels' scenarios under data/scenarios).
recast :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
recast oldId newId gs =
  let snapshots = GameState.snapshots gs
      boards = Snapshots.boardAsCast snapshots
   in case Map.lookup oldId boards of
        Nothing -> gs
        Just board -> gs {GameState.snapshots = snapshots {Snapshots.boardAsCast = Map.insert newId board (Map.delete oldId boards)}}

-- CR 601.2i: drops the board `oid` became cast on unless `reader` picks one out
-- of Projection.readsCastBoard's answer: the permanent's half once it has
-- entered as whatever it copied (Parun.Engine.Stack), the spell's half as it
-- leaves the stack for anything else (Parun.Engine.Event.Core).
forgetCastBoard :: ((Bool, Bool) -> Bool) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
forgetCastBoard reader oid gs =
  let snapshots = GameState.snapshots gs
      boards = Snapshots.boardAsCast snapshots
   in if not (Map.member oid boards) || reader (Projection.readsCastBoard (Projection.project oid gs))
        then gs
        else gs {GameState.snapshots = snapshots {Snapshots.boardAsCast = Map.delete oid boards}}

-- CR 702.140f: carryOver's re-keying for a mutating creature spell and the
-- permanent it merged with. No `reenter`: a merge is no entry (CR 731.2b), so
-- no EntryR row watches it.
referTo :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
referTo oldId newId gs =
  gs
    { GameState.stored = (GameState.stored gs) {StoredEffects.continuousEffects = fmap (reanchor oldId (Set.singleton newId)) (StoredEffects.continuousEffects (GameState.stored gs)), StoredEffects.replacements = fmap (rewatch oldId newId) (StoredEffects.replacements (GameState.stored gs))},
      GameState.links = (GameState.links gs) {Links.exiledWith = fmap (relink oldId newId) (Links.exiledWith (GameState.links gs))}
    }

-- carryOver's CR 607.2q half: a link naming the spell names the permanent it
-- becomes instead, or a copy of the spell its token (CR 707.10f).
-- (Parun.CostSpec's Champion of the Weird group; Skyway Robber's and Fear of
-- Abduction's scenarios)
relink :: ObjectId.ObjectId -> ObjectId.ObjectId -> ExileLink.ExileLink -> ExileLink.ExileLink
relink oldId newId link =
  let renamed oid = if oid == oldId then newId else oid
   in link {ExileLink.source = renamed (ExileLink.source link), ExileLink.copies = Set.map renamed (ExileLink.copies link)}

-- carryOver's CR 614.1d half: a replacement from another source (CR 614.12)
-- watching the spell enter (CR 608.3a) names the spell in its slot, so the slot
-- is re-keyed onto the arrival before the entry loop reads it.
-- (Parun.ManaSymbolSpec's BorealOutrider group;
-- cr-614-1-a-countered-spell-s-boreal-outrider-counter-never-finds-the-card-again)
--
-- Only an EntryR row: any other class watches an event about the spell itself,
-- which the permanent, a new object (CR 400.7), never is. A regression fence.
reenter :: ObjectId.ObjectId -> ObjectId.ObjectId -> ActiveReplacement.ActiveReplacement -> ActiveReplacement.ActiveReplacement
reenter oldId newId row = case ActiveReplacement.effect row of
  ReplacementEffect.EntryR _ -> renameSlots oldId newId row
  _ -> row

-- A floating row's captured slots with every naming of `old` renamed to `new`.
renameSlots :: ObjectId.ObjectId -> ObjectId.ObjectId -> ActiveReplacement.ActiveReplacement -> ActiveReplacement.ActiveReplacement
renameSlots old new row =
  row {ActiveReplacement.slots = fmap (Set.map (Binding.renameRecipientObject old new)) (ActiveReplacement.slots row)}

-- carryOver's CR 400.7c half: a floating damage row watching the spell watches
-- the permanent instead. DamagePattern.whichSource (CR 609.7a) is the one field
-- that can name a permanent spell; `whichRecipient` cannot (CR 120.3). DamageR
-- is the only arm of Parun.Types.ReplacementEffect carrying a DamagePattern, so
-- the fallthrough misses none.
--
-- PlayerEffect.DamageCantBePrevented and its CR 614.17 twin carry the same
-- pattern type and are left alone: neither is a prevention effect.
rewatch :: ObjectId.ObjectId -> ObjectId.ObjectId -> ActiveReplacement.ActiveReplacement -> ActiveReplacement.ActiveReplacement
rewatch oldId newId row = case ActiveReplacement.effect row of
  ReplacementEffect.DamageR damage
    | DamagePattern.whichSource (DamageR.matching damage) == Just oldId ->
        let pattern_ = DamageR.matching damage
         in row {ActiveReplacement.effect = ReplacementEffect.DamageR damage {DamageR.matching = pattern_ {DamagePattern.whichSource = Just newId}}}
  _ -> row

-- Alchemy's "perpetually", digital-only and in no CR rule: the stored effects
-- that FOLLOW their objects across a zone change, re-anchored to every
-- incarnation that just arrived (CR 400.7, 611.2c).
--
-- Unlike carryOver, not gated on Parun.Types.CarryOver or the destination, the
-- printed sentence naming neither; and only the CONTINUOUS effects, no printed
-- perpetual rider being a prevention effect.
--
-- Only Parun.Engine.Expiry may case on Parun.Types.Expiry, hence
-- Expiry.follows.
--
-- EVERY arrival and not just the leading one (CR 713.8c;
-- docs/decisions/how-perpetual-effects-follow-a-meld.md)
-- (data/scenarios/meld's CR 713.8c cases). `meld` calls this one component at a
-- time, two departures with one arrival each.
perpetuate :: ObjectId.ObjectId -> Seq.Seq ObjectId.ObjectId -> Game.Type.Game ()
perpetuate oldId newIds = State.modify' (perpetuated oldId (Set.fromList (Foldable.toList newIds)))

-- Commander enchantment (Taught by Serra), an exception to CR 400.7 its reminder
-- text states: each Aura with it on `oldId` is on the commander among
-- `arrivals`. Nothing became attached or unattached (CR 701.3d), so no event and
-- no new timestamp. An arrival in a hidden zone or face down is not followed, and
-- CR 704.5m takes the Aura.
-- docs/decisions/which-moves-commander-enchantment-follows.md
--
-- Two commanders of one melded or merged permanent leave as two arrivals, and
-- the Aura's controller says which keeps it (CR 303.4d).
keepEnchanted :: ObjectId.ObjectId -> Seq.Seq ObjectId.ObjectId -> Game.Type.Game ()
keepEnchanted oldId arrivals = do
  gs <- State.get
  let hosts = filter (\oid -> Commander.isFaceUpCommander oid gs) (Foldable.toList arrivals)
  Monad.unless (Foldable.null hosts) . Foldable.for_ (commanderEnchantments oldId gs) $ \aura ->
    Foldable.for_ (Projection.controllerOf aura gs) $ \chooser -> do
      chosen <- Attach.chooseHost chooser aura hosts
      Foldable.for_ chosen (State.modify' . reseat aura)

-- The Auras with Commander enchantment attached to `host`.
commanderEnchantments :: ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
commanderEnchantments host gs = Set.filter (\aura -> Projection.hasKeyword Keyword.CommanderEnchantment aura gs) (Game.attachments host gs)

-- keepEnchanted for a commander home from a subgame (CR 730.5c), which took it
-- out of the command zone or, by a wish, another (CR 730.4a).
keptHome :: ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
keptHome oldId arrivals gs = case filter (\oid -> Commander.isFaceUpCommander oid gs) (Set.toList arrivals) of
  [] -> gs
  host : _ -> Foldable.foldr (\aura -> reseat aura host) gs (commanderEnchantments oldId gs)

-- `aura` attached to `host`, written and nothing more.
reseat :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
reseat aura host gs = gs {GameState.objects = Map.adjust (\obj -> obj {Object.attachedTo = Just (Recipient.ToObject host)}) aura (GameState.objects gs)}

-- perpetuate's rewrite on a bare state, for a new object minted without a zone
-- change or come home from a subgame.
perpetuated :: ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
perpetuated oldId arrivals gs =
  let follow eff =
        if Expiry.follows (ContinuousEffect.expiry eff)
          then reanchor oldId arrivals eff
          else eff
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.continuousEffects = fmap follow (StoredEffects.continuousEffects (GameState.stored gs))}}

-- Swap oldId for the arriving ids in a locked affected set that names it, and
-- leave every other effect alone. A SET of new ids, because CR 713.8's split
-- makes one departure into two arrivals; carryOver passes a singleton, since
-- that split is of a departure FROM the battlefield and carryOver runs only for
-- an arrival ONTO it.
reanchor :: ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> ContinuousEffect.ContinuousEffect Card.Type.Card -> ContinuousEffect.ContinuousEffect Card.Type.Card
reanchor oldId newIds eff = case ContinuousEffect.affected eff of
  Affected.TheseObjects oids
    | Set.member oldId oids ->
        eff {ContinuousEffect.affected = Affected.TheseObjects (Set.union newIds (Set.delete oldId oids))}
  _ -> eff

-- CR 400.7 / 614.6: an entry undone, the continuous effects its loop stored
-- since `since` naming `oid` no more, as `unenter` does for a moved card. A
-- minted object a redirect took keeps its id, so without this what an
-- EntersWith row gave it would stay on it in exile.
-- (hallowed-moonlight-exiles-a-conjured-card-master-biomancer-made-a-mutant)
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
-- so what the entry loop applied before the redirect stands: `newId` is gone,
-- and `oid` is back where `unentered` held it, with what the move re-keyed to
-- `newId` (carryOver, perpetuate, keepEnchanted) re-keyed back. A stored effect
-- made inside the loop names `newId` no more.
-- (hallowed-moonlight-exiles-a-wood-elemental-card-after-it-sacrifices,
-- hallowed-moonlight-exiles-a-card-that-enters-as-a-copy-of-a-creature)
unenter :: GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
unenter unentered oid newId gs =
  let restore field = Map.alter (const (Map.lookup oid (field unentered))) oid
      unanchor eff
        | ContinuousEffect.timestamp eff < Bookkeeping.nextTimestamp (GameState.bookkeeping unentered) = Just (reanchor newId (Set.singleton oid) eff)
        | otherwise = unname newId eff
      deleted = Foldable.foldr (\aura -> reseat aura oid) (Game.deleteObject newId gs) (Game.attachments newId gs)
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
          GameState.links = (GameState.links placed) {Links.exiledWith = fmap (relink newId oid) (Links.exiledWith (GameState.links placed))}
        }

-- CR 122.2: `arriving`, what the object `oid` becomes as it moves, with the
-- counters an ability of its own says remain on it, asked of `asOf`, the board
-- the move began on. They are not put on it, so nothing is recorded and no CR
-- 614.16 row sees them, and each kind keeps the timestamp of its last placement
-- (CR 613.7c).
--
-- Every object a melded or merged permanent becomes keeps them all (CR 713.8c,
-- 731.3c), unlike stickers (CR 123.5c).
keepingCounters :: GameState.GameState -> ObjectId.ObjectId -> Object.Object -> Object.Object -> Object.Object
keepingCounters asOf oid departing =
  let held = Map.filter (> 0) (Object.counters departing)
      kept = not (Map.null held) && RulePermission.keepsCounters oid asOf
   in \arriving ->
        if kept && not (Game.isHiddenZone (Object.zone arriving))
          then arriving {Object.counters = held, Object.counterTimestamps = Map.restrictKeys (Object.counterTimestamps departing) (Map.keysSet held)}
          else arriving
