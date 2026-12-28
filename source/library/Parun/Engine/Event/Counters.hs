{-# LANGUAGE Safe #-}

-- Counter placement and removal below the CR 614.16 loop: settling what
-- lands, entry counters, and CR 122's markers taken off (CR 122.6).
module Parun.Engine.Event.Counters where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.CounterRestriction as CounterRestriction
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.ActivePlayerEffect as ActivePlayerEffect
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.Expiry as Expiry.Type
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCountersRemoved as PlayerCountersRemoved
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

-- The counters a redirect puts on the object as it arrives, with who puts each
-- (`arrivingAfter`).
type Arriving = [(CounterCause.CounterCause, CounterKind.CounterKind Keyword.Type.Keyword, Natural.Type.Natural)]

-- The counters a row states for the object it moves. One arm per constructor
-- and no wildcard, `shufflesAfter`'s discipline below.
arrivalCounters :: ReplacementCandidate.ReplacementCandidate -> Maybe WithCounters.WithCounters
arrivalCounters candidate = case ReplacementCandidate.effect candidate of
  ReplacementEffect.ZoneChangeR zoneChangeR -> ZoneChangeR.counters zoneChangeR
  ReplacementEffect.EntryR {} -> Nothing
  ReplacementEffect.DamageR {} -> Nothing
  ReplacementEffect.DestructionR _ -> Nothing
  ReplacementEffect.CounterR {} -> Nothing
  ReplacementEffect.TokenR {} -> Nothing
  ReplacementEffect.TurnUpR {} -> Nothing
  ReplacementEffect.AttachR {} -> Nothing
  ReplacementEffect.TransformR {} -> Nothing
  ReplacementEffect.SetInMotionR {} -> Nothing
  ReplacementEffect.UntapR _ -> Nothing
  ReplacementEffect.LifeLossR {} -> Nothing
  ReplacementEffect.LifeGainR {} -> Nothing
  ReplacementEffect.CounterLossR {} -> Nothing
  ReplacementEffect.DrawR {} -> Nothing
  ReplacementEffect.DrawCountR {} -> Nothing
  ReplacementEffect.InstructionR {} -> Nothing
  ReplacementEffect.DieRollR {} -> Nothing
  ReplacementEffect.PerformerR {} -> Nothing
  ReplacementEffect.ManaR {} -> Nothing
  ReplacementEffect.GameLossR {} -> Nothing
  ReplacementEffect.CounteringR {} -> Nothing
  ReplacementEffect.PlaneswalkR {} -> Nothing
  ReplacementEffect.PhaseR _ -> Nothing

-- CR 614.1c: the counters the entering permanent turned out to be entering WITH,
-- placed once, after CR 616.1's loop has finished deciding how many that is.
--
-- Through settleCounters and NOT putCounters, because the CR 616.1 loop the
-- funnel's door opens has already run at the entry level -- see the CounterR arm
-- of `apply`. Going back through the door would offer every counter-scaling row a
-- second opportunity CR 614.5 has already spent.
--
-- One event however many kinds (CR 122.6, 603.2c): a kicked Voidpouncer's +1/+1
-- and trample counters trigger a kind-free "one or more counters" once. The
-- scenario cr-122-6a-the-kinds-a-creature-enters-with-are-put-in-one-event
-- proves it.
--
-- Each share by its own putter (Replacement.enteringPutter). Ascending by putter,
-- then kind, so the CountersPut events are ordered deterministically; no rule
-- fixes the order, and nothing between them can observe it, since a trigger scan
-- runs only once this whole entry finishes.
--
-- The id is deleted whether or not anything was pending, so a nested entry cannot
-- inherit an outer subject's leftovers.
flushEnteringCounters :: ObjectId.ObjectId -> Game.Type.Game ()
flushEnteringCounters oid = do
  pending <- takeEnteringCounters oid
  gs <- State.get
  Monad.unless (Map.null pending) . Record.simultaneously . Monad.void $
    settleCounters
      ( do
          (named, counters) <- Map.toAscList pending
          putter <- Maybe.maybeToList (Replacement.enteringPutter gs oid named)
          pure (putter, oid, counters)
      )

-- The counters pending for an entering object, cleared; a diverted one drops
-- them, since it never entered (CR 614.6).
takeEnteringCounters :: ObjectId.ObjectId -> Game.Type.Game (Map.Map (Maybe PlayerId.PlayerId) (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural))
takeEnteringCounters oid = do
  pending <- State.gets (Map.findWithDefault Map.empty oid . Scratch.enteringCounters . GameState.scratch)
  State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.enteringCounters = Map.delete oid (Scratch.enteringCounters (GameState.scratch gs)), Scratch.copyExceptionCounters = Map.delete oid (Scratch.copyExceptionCounters (GameState.scratch gs))}})
  pure pending

-- The WRITE-AND-EMIT half of putCounters, with no CR 616.1 loop in front of it:
-- the counters have already been settled and this records them, each placement a
-- putter, a permanent and its kinds, answering what landed. Its second caller
-- is flushEnteringCounters above, where CR 616.1 ran at the ENTRY level and running
-- it again here would let one row apply twice.
--
-- Not a second funnel. putCountersTogether is still the only door that both settles
-- and writes; this is that door's tail, shared rather than copied.
--
-- The placements are simultaneous (CR 608.2f), so what may land is asked of the
-- board before any of them.
settleCounters :: [(PlayerId.PlayerId, ObjectId.ObjectId, Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural)] -> Game.Type.Game [Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural]
settleCounters placements = do
  gs <- State.get
  let -- No write and no event for an object that is not there. Map.adjust on a
      -- missing id is a silent no-op, so proceeding would record a placement
      -- the state does not show.
      --
      -- CR 101.2 with CR 122.6: `prohibited` is a FENCE behind the two gates
      -- ahead of CR 616.1's loops -- putCountersTogether's, and Replacement's
      -- matchingEnteringCounters for the counters an object enters with, where
      -- a later entry row (a copy rewrite) may still change what the permanent
      -- is after a counter row was matched.
      --
      -- NOT a CR 614.16 replacement: that rule scales a placement that was
      -- possible, and these cards say "can't". See
      -- Parun.Types.CounterRestriction.
      lands target kind n = n > 0 && Maybe.isJust (Game.lookupObject target gs) && not (CounterRestriction.prohibited CounterAct.Put target kind gs)
      landing = fmap (\(putter, target, kinds) -> (putter, target, Map.filterWithKey (lands target) kinds)) placements
  written <- fmap Foldable.concat . Traversable.for landing $ \(putter, target, kinds) ->
    Traversable.for (Map.toAscList kinds) $ \(kind, n) -> do
      before <- State.gets (maybe 0 (Map.findWithDefault 0 kind . Object.counters) . Game.lookupObject target)
      -- CR 613.7c: the counters arriving get a timestamp, and the ones of
      -- that kind already there get the same one.
      ts <- State.state Game.freshTimestamp
      let bump o =
            o
              { Object.counters = Map.insertWith (+) kind n (Object.counters o),
                Object.counterTimestamps = Map.insert kind ts (Object.counterTimestamps o)
              }
      State.modify' (\g -> g {GameState.objects = Map.adjust bump target (GameState.objects g)})
      pure (target, CountersPlaced.MkCountersPlaced putter target kind before (before + n))
  -- CR 122.6's placement, recorded AFTER every write and from the SETTLED
  -- count, so a Doubling Season that turned one counter into two records
  -- the crossing the board actually saw. The before/after pair is what
  -- CR 715.2b's chapter ability reads.
  --
  -- CR 608.2i: and beside it the object as the counters landed.
  Foldable.for_ written $ \(target, placed) ->
    State.modify' $ \g ->
      maybe g (\snapshot -> Record.recordEvent (GameEvent.CountersPut (placed snapshot)) g) (Projection.objectSnapshot target g)
  pure (fmap (\(_, _, kinds) -> kinds) landing)

-- | CR 614.1c's counter half, placed for every row that carries one:
-- EntryRewrite.WithCounters' whole payload, the kinds chosen from
-- EntryRewrite.ChoiceOfCounters' pool, and the counters
-- EntryRewrite.EntersWith prints beside its grants. Into the pending map
-- through addEnteringCounters, and NOT a direct write to Object.counters,
-- because CR 614.16 makes a counter-scaling replacement apply even when the
-- original event was not itself an effect -- so Doubling Season has to see
-- these. It sees them in THIS loop, as a row against the same WouldEnter event,
-- which is what lets CR 616.1 order the two.
--
-- CR 614.1c also admits a printed "a number of ... counters ... equal to"
-- (Undergrowth Scavenger), so the amount is a Quantity and is evaluated ONCE
-- here (CR 608.2h: information the effect requires is determined only once, when
-- the effect is applied), when the row applies, rather than per iteration of the
-- entry loop around it. CR 107.1b clamps a negative result to zero, which is
-- Integer.toNaturalSaturating.
--
-- The permanent is already materialized on the battlefield when this loop runs
-- (see runEntry), so the CR 613 projection answers for it. The Context is the
-- ROW's, through Replacement.candidateContext: CR 109.5's "you" is the row's
-- controller rather than the entrant's, and a floating row's captured slot
-- bindings ride along, which is what a bare Filter.contextFor would have
-- dropped.
--
-- The AMOUNT is CR 614.12's "how they apply", so it counts over
-- Projection.boardAsEntering rather than the live battlefield -- Squad
-- Captain's "a +1/+1 counter on it for each other creature you control" must
-- not count a creature arriving in the same batch, and Undergrowth Scavenger
-- returning from a graveyard counts itself there.
-- data/scenarios/entry-replacement's "CR 614.12 the two creatures reanimated in
-- the same sweep are not on the battlefield yet, so its own count is zero"
-- proves it. The VIEW is Projection.viewAsEntering's, so the entrant's own
-- static abilities reach no other object it reads.
--
-- The view answers a GONE object from last known information (CR 608.2h), since
-- a slot can name one: web-slinging's returned creature, a new object in a hand
-- (CR 400.7). The scenario
-- scarlet-spider-ben-reilly-web-slung-enters-with-counters-equal-to-the-returned-creatures-mana
-- proves it.
placeEntryCounters :: ReplacementCandidate.ReplacementCandidate -> ObjectId.ObjectId -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Quantity.Type.Quantity -> Game.Type.Game ()
placeEntryCounters candidate oid counters = do
  gs <- State.get
  let viewOf = Replacement.enteringViewOf gs
      announcedX = Game.announcedXOf oid gs
  Foldable.for_ (Map.toList counters) $ \(kind, quantity) ->
    case Replacement.entryAmount viewOf gs candidate oid (Quantity.substituteAnnouncedX announcedX quantity) of
      Nothing -> pure () -- unevaluable quantity: no counters (Resolve's PutCounters posture)
      Just n -> addEnteringCounters Nothing oid kind (Integer.toNaturalSaturating n)

-- CR 122.6a: the counters an effect's rider says `oid` enters with, into the
-- pending map through addEnteringCounters. Each kind's gate (EntryCounter.onlyIf)
-- reads the entrant as it would exist on the battlefield (CR 614.12), which is
-- the materialized object, and all of them before any is placed, so one kind
-- cannot admit another: Chief Montgomery Scott's creature Spacecraft gets both.
-- The scenario
-- chief-montgomery-scott-gives-a-spacecraft-that-enters-as-a-creature-both-kinds
-- proves it. Answers the gates that do not admit it yet, each with the counters
-- it withholds, for the entry loop to offer again (Core.changeZoneWithCause).
placeRiderCounters :: ObjectId.ObjectId -> Map.Map EntryCounter.EntryCounter Natural.Type.Natural -> Game.Type.Game [(Filter.Type.Filter Keyword.Type.Keyword, CounterKind.CounterKind Keyword.Type.Keyword, Natural.Type.Natural)]
placeRiderCounters oid entering = do
  gs <- State.get
  let admits = Foldable.all (Filter.matches (Projection.sourceContext gs Nothing oid) (Projection.viewOfObject oid gs)) . EntryCounter.onlyIf
      (admitted, withheld) = List.partition (admits . fst) (Map.toAscList entering)
      placed = Map.fromListWith (+) (fmap (Bifunctor.first EntryCounter.kind) admitted)
  Foldable.traverse_ (uncurry (addEnteringCounters Nothing oid)) (Map.toAscList placed)
  pure (Maybe.mapMaybe (\(key, n) -> fmap (\gate -> (gate, EntryCounter.kind key, n)) (EntryCounter.onlyIf key)) withheld)

-- CR 614.1c: this permanent is going to enter with n more counters of a kind than
-- it was a moment ago, put by `putter` -- Nothing for CR 122.6a's default, the
-- object's controller. Written to the pending map rather than to the object; see
-- Scratch.enteringCounters and flushEnteringCounters, which places them once the
-- entry's own CR 616.1 loop has finished saying how many that is.
--
-- The replacement for putOwnCounters at every ENTRY door. No batch of entering
-- siblings is passed and none is owed: CR 614.12's same-batch exclusion is the
-- entry loop's own `notSibling`, and it now covers these counters too, since the
-- row that would scale them is offered inside that loop.
addEnteringCounters :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> CounterKind.CounterKind Keyword.Type.Keyword -> Natural.Type.Natural -> Game.Type.Game ()
addEnteringCounters putter oid kind n =
  Monad.when (n > 0) . State.modify' $ \gs ->
    gs
      { GameState.scratch =
          (GameState.scratch gs)
            { Scratch.enteringCounters =
                Map.insertWith (Map.unionWith (Map.unionWith (+))) oid (Map.singleton putter (Map.singleton kind n)) (Scratch.enteringCounters (GameState.scratch gs))
            }
      }

-- CR 707.9e: addEnteringCounters for a copy effect's additional-counters
-- exception, remembering the share in Scratch.copyExceptionCounters so that a
-- copy effect applied to the same entry afterwards can take it back.
addCopyExceptionCounters :: ObjectId.ObjectId -> CounterKind.CounterKind Keyword.Type.Keyword -> Natural.Type.Natural -> Game.Type.Game ()
addCopyExceptionCounters oid kind n = do
  addEnteringCounters Nothing oid kind n
  Monad.when (n > 0) . State.modify' $ \gs ->
    gs
      { GameState.scratch =
          (GameState.scratch gs)
            { Scratch.copyExceptionCounters =
                Map.insertWith (Map.unionWith (+)) oid (Map.singleton kind n) (Scratch.copyExceptionCounters (GameState.scratch gs))
            }
      }

-- CR 707.9e: the earlier copy effect's exception does not happen, so its share
-- comes back off the pending map. Exact rather than approximate: CR 616.1c ranks
-- every copy effect ahead of a CR 616.1e counter scaler (Doubling Season), so
-- nothing can have rescaled the share between the two copy effects.
takeBackCopyException :: ObjectId.ObjectId -> Game.Type.Game ()
takeBackCopyException oid = State.modify' $ \gs ->
  let placed = Map.findWithDefault Map.empty oid (Scratch.copyExceptionCounters (GameState.scratch gs))
      takeBack pending = Map.differenceWith (\n m -> Monad.mfilter (> 0) (Just (Natural.minusSaturating n m))) pending placed
   in gs
        { GameState.scratch =
            (GameState.scratch gs)
              { Scratch.enteringCounters = Map.adjust (Map.adjust takeBack Nothing) oid (Scratch.enteringCounters (GameState.scratch gs)),
                Scratch.copyExceptionCounters = Map.delete oid (Scratch.copyExceptionCounters (GameState.scratch gs))
              }
        }

-- CR 122: take counters off an object, recording a CountersRemoved event from
-- the before/after pair so a trigger can read the crossing, and the remover it
-- is told (CounterChange.remover). That event's other producer is CR 120.3h's
-- and CR 120.3c's damage to a battle or a planeswalker; it belongs to no one
-- rule in particular. Two costs come through this door as
-- well: CR 606.4's loyalty (Parun.Engine.Cost's RemoveLoyaltyFromThis arm) and CR
-- 118.1's counter removal (its RemoveCountersFromThis arm).
--
-- NO CR 614.16 loop, unlike Core.putCounters: 614.16 replaces a PLACEMENT --
-- "if an effect would put one or more counters on a permanent" -- and the one
-- ReplacementEffect class pairing with a removal, CounterLossR, watches the
-- counters damage removes (resolveCounterLoss), which never come through here.
--
-- SATURATING: removing more than are present leaves the kind absent from the map
-- rather than negative, which is what keeps Object.counters a tally of what is
-- there. CR 122 states no rule making an over-large removal fail.
--
-- CR 101.2: nothing comes off where an effect says it can't
-- (CounterRestriction.prohibited), whoever asks. A fence: every road in the pool
-- that could meet one reads CounterRestriction.removable first.
--
-- CR 704.5q's annihilation IS a removal (rule 122.3 says so) and comes through
-- `removeCountersPure`, this door's pure core, from Parun.Engine.Sba's pure fold
-- inside the CR 704.3 single-event pass. CR 122.2's zone change is NOT one and
-- records nothing: "the counters are not 'removed'; they simply cease to
-- exist", so an event there would fire a counter-watching trigger off something
-- the rule denies happened.
removeCounters :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> CounterKind.CounterKind Keyword.Type.Keyword -> Natural.Type.Natural -> Game.Type.Game ()
removeCounters remover oid kind n = State.modify' (removeCountersPure remover oid kind n)

-- Modification.LoyaltyIsToughness: are these counters this permanent's loyalty,
-- which its toughness is
-- (docs/decisions/what-a-toughness-that-is-loyalty-does.md)? Then no counter
-- moves, and `moveToughness` does instead.
loyaltyAsToughness :: ObjectId.ObjectId -> CounterKind.CounterKind Keyword.Type.Keyword -> GameState.GameState -> Bool
loyaltyAsToughness oid kind gs =
  kind == CounterKind.Loyalty
    && Set.member oid (GameState.battlefield gs)
    && PC.loyaltyIsToughness (Projection.project oid gs)

-- CR 101.2 / 122.6: can a counter of this kind be put on this permanent?
-- Core.putCountersTogether's gate, a loyalty that is toughness moving no counter
-- to refuse.
takes :: GameState.GameState -> ObjectId.ObjectId -> CounterKind.CounterKind Keyword.Type.Keyword -> Bool
takes gs oid kind = loyaltyAsToughness oid kind gs || not (CounterRestriction.prohibited CounterAct.Put oid kind gs)

-- CR 613.4c: a layer 7c change to this permanent's toughness that lasts (CR
-- 611.2a), timestamped now (CR 613.7a); the permanent is its own source.
moveToughness :: ObjectId.ObjectId -> Integer -> GameState.GameState -> GameState.GameState
moveToughness oid delta gs =
  let (ts, gs2) = Game.freshTimestamp gs
      effect =
        ContinuousEffect.MkContinuousEffect
          { ContinuousEffect.source = oid,
            ContinuousEffect.timestamp = ts,
            ContinuousEffect.expiry = Expiry.Type.Never,
            ContinuousEffect.modification = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Type.Literal 0) (Quantity.Type.Literal delta)),
            ContinuousEffect.textBoxes = Nothing,
            ContinuousEffect.affected = Affected.TheseObjects (Set.singleton oid)
          }
   in gs2 {GameState.stored = (GameState.stored gs2) {StoredEffects.continuousEffects = effect : StoredEffects.continuousEffects (GameState.stored gs2)}}

-- `removeCounters` over a bare state, for a caller inside a pure fold.
--
-- Modification.LoyaltyIsToughness: loyalty counters this permanent would lose
-- lower its toughness instead, putCountersTogether's redirect.
removeCountersPure :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> CounterKind.CounterKind Keyword.Type.Keyword -> Natural.Type.Natural -> GameState.GameState -> GameState.GameState
removeCountersPure remover oid kind n gs
  | n == 0 = gs
  | loyaltyAsToughness oid kind gs = moveToughness oid (negate (toInteger n)) gs
  | otherwise =
      -- ONE lookup answers both questions -- whether the object is there, and how
      -- many of the kind it has -- for putCounters' reason: Map.adjust on a
      -- missing id is a silent no-op, so proceeding would record a removal the
      -- state does not show.
      case Game.lookupObject oid gs of
        Nothing -> gs
        Just obj ->
          let before = Map.findWithDefault 0 kind (Object.counters obj)
              after = if n >= before then 0 else before - n
              drop_ o =
                o
                  { Object.counters =
                      if after == 0
                        then Map.delete kind (Object.counters o)
                        else Map.insert kind after (Object.counters o)
                  }
              dropped = gs {GameState.objects = Map.adjust drop_ oid (GameState.objects gs)}
           in -- Nothing to remove is nothing to record: an event for a removal that
              -- did not happen would fire a counter-watching trigger off nothing,
              -- which is the guard putCounters puts on its own write.
              -- The snapshot is the object as the counters left, before the
              -- write, as putCounters' is the object as they landed.
              case Projection.objectSnapshot oid gs of
                Just snapshot | before > 0 && not (CounterRestriction.prohibited CounterAct.Remove oid kind gs) -> Record.recordEvent (GameEvent.CountersRemoved (CounterChange.MkCounterChange oid kind before after snapshot remover)) dropped
                _ -> gs

-- CR 122.1 / 810.10b: remove up to this many counters of this kind from this
-- player, floored at what they have, off the team's shared count where every
-- sharer holds it (Game.counterSharers), recording GameEvent.PlayerCountersRemoved
-- for the player named, where any came off. The count removed, then the result.
-- Every removal of a player's counters goes through here, paid (CR 107.14) or not.
removePlayerCounters :: PlayerCounterKind.PlayerCounterKind -> PlayerId.PlayerId -> Natural.Type.Natural -> GameState.GameState -> (Natural.Type.Natural, GameState.GameState)
removePlayerCounters kind pid n gs =
  let held = maybe 0 (Map.findWithDefault 0 kind . Player.counters) (Map.lookup pid (GameState.players gs))
      lost = min held n
      lose p = p {Player.counters = Map.adjust (\had -> had - min had lost) kind (Player.counters p)}
      dropped = gs {GameState.players = Foldable.foldl' (flip (Map.adjust lose)) (GameState.players gs) (Game.counterSharers kind pid gs)}
      removed = PlayerCountersRemoved.MkPlayerCountersRemoved {PlayerCountersRemoved.player = pid, PlayerCountersRemoved.kind = kind, PlayerCountersRemoved.amount = lost}
   in if lost == 0 then (0, gs) else (lost, Record.recordEvent (GameEvent.PlayerCountersRemoved removed) dropped)

-- CR 101.2 / 514.2: `pid` can't get counters of `kind` until cleanup, a
-- CounterR's barsAdditional. The row's controller controls the effect, the
-- receiving player when it has none; either way it names `pid` alone.
barPlayerCounters :: ReplacementCandidate.ReplacementCandidate -> PlayerId.PlayerId -> PlayerCounterKind.PlayerCounterKind -> GameState.GameState -> GameState.GameState
barPlayerCounters candidate pid kind gs =
  let src = ReplacementCandidate.source candidate
      (ts, gs2) = Game.freshTimestamp gs
      active =
        ActivePlayerEffect.MkActivePlayerEffect
          { ActivePlayerEffect.source = src,
            ActivePlayerEffect.controller = Maybe.fromMaybe pid (ReplacementCandidate.controller candidate),
            ActivePlayerEffect.choices = SourceContext.choicesOf (Game.acquisitionOf src gs) src gs,
            ActivePlayerEffect.timestamp = ts,
            ActivePlayerEffect.began = Bookkeeping.nextEventGroup (GameState.bookkeeping gs),
            ActivePlayerEffect.expiry = Expiry.Type.AtCleanup,
            ActivePlayerEffect.scope = AffectedPlayers.Named pid,
            ActivePlayerEffect.effect = PlayerEffect.Type.CantGetCounters (Just kind),
            ActivePlayerEffect.ability = Nothing,
            ActivePlayerEffect.slots = Map.empty
          }
   in gs2 {GameState.stored = (GameState.stored gs2) {StoredEffects.playerEffects = active : StoredEffects.playerEffects (GameState.stored gs2)}}
