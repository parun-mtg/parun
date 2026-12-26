{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- | Whether two objects are the same option -- the question a prompt has to
-- answer before it may offer one of them in place of both.
--
-- The engine never makes a player's choice, so an elision is legitimate only
-- where the options are genuinely indistinguishable. CR 733.2a puts a shortcut
-- in the hands of the player with priority rather than the game, so nothing in
-- the rules AUTHORISES this; what it does say is that a shortcut is sound only
-- when its results are predictable, which is the bar met here.
module Parun.Engine.Interchangeable where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Monoid as Monoid
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Filter as Filter.Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Interchangeable.Mentions as Mentions
import qualified Parun.Engine.Keyword as Keyword.Engine
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Stored as Stored
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.ActiveAttackProhibition as ActiveAttackProhibition
import qualified Parun.Types.ActiveAttackRequirement as ActiveAttackRequirement
import qualified Parun.Types.ActiveBlockRequirement as ActiveBlockRequirement
import qualified Parun.Types.ActiveCopy as ActiveCopy
import qualified Parun.Types.ActiveCopyCast as ActiveCopyCast
import qualified Parun.Types.ActiveEvasion as ActiveEvasion
import qualified Parun.Types.ActiveObjectProhibition as ActiveObjectProhibition
import qualified Parun.Types.ActivePlayerEffect as ActivePlayerEffect
import qualified Parun.Types.ActiveRuleWaiver as ActiveRuleWaiver
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.AttackedDuring as AttackedDuring
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.BattlefieldCandidate as BattlefieldCandidate
import qualified Parun.Types.BecameTarget as BecameTarget
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.BlockRoads as BlockRoads
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlocksDeclared as BlocksDeclared
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterLink as CounterLink
import qualified Parun.Types.Crewing as Crewing
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.EntryLink as EntryLink
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.History as History
import qualified Parun.Types.IgnoredAbility as IgnoredAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LoopPick as LoopPick
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.MeldSource as MeldSource
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.MonarchWatch as MonarchWatch
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PastActivation as PastActivation
import qualified Parun.Types.PastRoll as PastRoll
import qualified Parun.Types.PendingEntryEffect as PendingEntryEffect
import qualified Parun.Types.PendingSkipEffect as PendingSkipEffect
import qualified Parun.Types.PhasedOut as PhasedOut
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RepeatPicks as RepeatPicks
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.ReturnEnding as ReturnEnding
import qualified Parun.Types.ReturnWatch as ReturnWatch
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.ShownComponent as ShownComponent
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.StoredKind as StoredKind
import qualified Parun.Types.TappedToPay as TappedToPay
import qualified Parun.Types.TextBox as TextBox
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TriggeringMove as TriggeringMove
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

-- | Whether choosing between these two objects is choosing between options the
-- game cannot tell apart. Takes the projection rather than computing it, so a
-- caller enumerating candidates pays for one Parun.Engine.Projection.projectAll
-- and not one per pair.
--
-- CONSERVATIVE IN FOUR WAYS, because a wrong answer here silently makes a
-- player's choice for them.
--
--   * The objects are compared WHOLE, by Object's derived Eq over every field
--     but the timestamp, an identity's serial and, on a pair without echo, the
--     control clock. A field added to that record
--     is therefore compared by default, and can only ever make this answer
--     False -- the opposite posture to a hand-kept list of fields that must
--     agree, which a new field would leave unread. The timestamp and the serial
--     are the two fields two distinct objects never share; what reads the
--     timestamp is layeredBetween's question below, and what reads the serial
--     is the commander designation, compared beside them. The clock's one
--     reader is echo's own trigger (sameClock).
--   * The projections must agree, which is what an Equipment or an Aura shows up
--     in -- Bonesplitter's +2/+0 makes one Llanowar Elves a 3/1 and the other a
--     1/1. So must what their two Filter views read off the turn's log (CR
--     608.2i: attacked, dealt damage, entered this turn) and the damage each
--     dealt and was dealt, so no Filter or Quantity anywhere -- printed or
--     stored -- answers a look-back atom differently of the two;
--     what the log says OTHER objects did to each (actedOnBy), which a
--     relation atom reads off the other object's view; and what it says befell
--     each that no view carries (Happened).
--   * Nothing else may name either object: no other object (namedByAnother),
--     no id-keyed relation (namedByRelation), and no stored row or combat
--     assignment (namedByStored). Each of those SEARCHES for the two ids, so a
--     row about some third object leaves the pair alike.
--   * The board must be QUIET: the entry bookkeeping, which no traversal here
--     reads, is required EMPTY instead.
objects :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> Bool
objects pcs gs = objectsAmong pcs gs []

-- | objects, building each listed candidate's Lone once and sharing it across
-- every pair it is in, so N candidates cost N views rather than one per pair.
-- An id not listed has its Lone built per comparison, as objects does.
objectsAmong :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> [ObjectId.ObjectId] -> ObjectId.ObjectId -> ObjectId.ObjectId -> Bool
objectsAmong pcs gs candidates =
  let grants = Projection.View.controlGrants gs
      isQuiet = quiet gs
      parents = Map.union (Game.departures WhichTurn.ThisGame gs) (Game.remintedFrom gs)
      targeted = Game.playersTargeted gs
      stamps = applications pcs gs
      built = Map.fromList (fmap (\oid -> (oid, lone pcs grants parents targeted gs oid)) candidates)
      loneOf oid = Maybe.fromMaybe (lone pcs grants parents targeted gs oid) (Map.lookup oid built)
   in \a b -> a == b || (isQuiet && alike pcs stamps gs (loneOf a) (loneOf b))

-- What objects reads of one object alone. Every field is lazy, so a pair
-- rejected early builds no more of either than it reads.
data Lone = MkLone
  { loneId :: ObjectId.ObjectId,
    loneProjected :: Maybe PC.ProjectedCharacteristics,
    -- | Less its serials (withoutSerials).
    loneObject :: Maybe Object.Object,
    loneCommander :: [CardIdentity.CardIdentity],
    loneView :: Filter.Engine.View,
    loneBlockPartners :: [(AttackWindow.AttackWindow, BlockRoads.BlockRoads, BlockRole.BlockRole, ObjectSnapshot.ObjectSnapshot)],
    loneDealtAmounts :: [Map.Map Recipient.Recipient Natural.Natural],
    loneActedOnBy :: (Set.Set ObjectId.ObjectId, Set.Set ObjectId.ObjectId, Set.Set ObjectId.ObjectId, Set.Set (ObjectId.ObjectId, Maybe KeywordFamily.KeywordFamily)),
    loneBeforeRecord :: Maybe LastKnown.LastKnown,
    loneBeforeNamed :: Bool,
    -- | namedByRelation, namedByAnother or namedByStored.
    loneNamed :: Bool,
    lonePendingAttacks :: [(PlayerId.PlayerId, Bool)],
    -- | Game.playersTargeted: who its triggers targeted, which "that
    -- player" reads (CR 607.1). Compared rather than searched, so two
    -- permanents whose triggers targeted the same players stay alike.
    loneTargeted :: Map.Map (Acquisition.Acquisition, AbilityName.AbilityName) (Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId)),
    loneHappened :: Happened
  }

-- What the turn's log says befell one object that no Filter view carries,
-- compared rather than searched, so twins with one history stay alike: the
-- scenario cr-603-4-two-elves-that-each-became-tapped-once-this-turn-are-one-candidate
-- (data/scenarios/mana-source/) proves it. Hand-kept: a new per-object read of
-- the log owes a field here.
data Happened = MkHappened
  { -- | CR 608.2i: Quantity.TimesHappened's counts of its taps, attacks and
    -- regenerations. The attacks and regenerations are regression fences.
    times :: [Integer],
    -- | CR 601.2c: each time it became a target, less the target itself, which
    -- "for the first time each turn" reads (Event.Match.firstTargetingOf).
    targetings :: [BecameTarget.BecameTarget]
  }
  deriving (Eq)

happened :: ObjectId.ObjectId -> GameState.GameState -> Happened
happened oid gs =
  let events = Turn.eventsThisTurn gs
   in MkHappened
        { times = fmap (\reader -> Game.timesIn events reader oid) [Game.tappedOf, Game.declaredAttackerOf, Game.regeneratedOf],
          targetings = do
            GameEvent.BecameTarget t <- fmap LoggedEvent.event (Foldable.toList events)
            Monad.guard (Recipient.objectOf (BecameTarget.targeted t) == Just oid)
            pure t {BecameTarget.targeted = Recipient.ToObject (BecameTarget.source t)}
        }

-- One object's Lone, over a projection, grant list, Game.departures map and
-- Game.playersTargeted map taken of that same `gs`.
lone :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [Projection.View.ControlGrant] -> Map.Map ObjectId.ObjectId ObjectId.ObjectId -> Map.Map ObjectId.ObjectId (Map.Map (Acquisition.Acquisition, AbilityName.AbilityName) (Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId))) -> GameState.GameState -> ObjectId.ObjectId -> Lone
lone pcs grants parents targeted gs oid =
  let -- An identity's serial is bookkeeping, on the object and on each card a
      -- merged or melded one is made of, save for the one rule that reads it:
      -- CR 903.3's designation names one card (Commander.commanderCardsOf), so
      -- a commander is never alike with another copy of its printing, and two
      -- commanders are never alike either. The starting owner is compared,
      -- since Ante.ownershipChanges tells two cards apart by it.
      unserial identity = identity {CardIdentity.serial = 0}
      unserialCard card = card {ComponentCard.identity = fmap unserial (ComponentCard.identity card)}
      unserialMeld meld = meld {MeldSource.components = fmap unserialCard (MeldSource.components meld)}
      unserialComponent component = case component of
        MergeComponent.OfCard card -> MergeComponent.OfCard (unserialCard card)
        MergeComponent.OfMeld meld -> MergeComponent.OfMeld (unserialMeld meld)
        MergeComponent.OfToken _ -> component
      unserialSource source = case source of
        Source.OfMerge components -> Source.OfMerge (fmap (\shown -> shown {ShownComponent.component = unserialComponent (ShownComponent.component shown)}) components)
        Source.OfMeld meld -> Source.OfMeld (unserialMeld meld)
        Source.OfCard _ -> source
        Source.OfToken _ -> source
        Source.OfAbility _ -> source
        Source.OfTrigger _ -> source
        Source.OfEmblem _ -> source
        Source.OfSpellCopy _ -> source
        Source.OfCardCopy _ -> source
        Source.OfInherentTrigger _ -> source
      withoutSerials obj = obj {Object.identity = fmap unserial (Object.identity obj), Object.source = unserialSource (Object.source obj)}
      -- What Filter.BeforeMove's nest reads: the record of what it was before
      -- this turn's move, and any slot naming an earlier id, which no search
      -- for the two ids would find. Every earlier id the whole game's log
      -- knows, since a FromAnywhere ref follows a slot bound on an earlier
      -- turn (CR 400.7j, 603.7c): Rescue from the Underworld's upkeep return.
      -- The scenario pair
      -- rescue-from-the-underworld-returns-the-sacrificed-card-after-its-twin-pays-for-shock
      -- and rescue-from-the-underworld-returns-only-the-target-after-the-sacrificed-card-pays-for-shock
      -- proves the whole game's ids, named by the trigger on the stack, and
      -- rescue-from-the-underworld-returns-only-the-target-after-the-sacrificed-card-pays-in-time-walk
      -- the stored row's.
      before = Count.departedAs gs oid
      -- A logged move can name one id at both ends, so the walk stops at an
      -- id it has already seen.
      earlier = List.unfoldr (\(x, seen) -> Map.lookup x parents >>= \gone -> if Set.member gone seen then Nothing else Just (gone, (gone, Set.insert gone seen))) (oid, Set.singleton oid)
   in MkLone
        { loneId = oid,
          loneProjected = Map.lookup oid pcs,
          loneObject = fmap withoutSerials (Map.lookup oid (GameState.objects gs)),
          loneCommander = fmap snd (Commander.commanderCardsOf oid gs),
          loneView = Projection.viewOfObjectGiven pcs grants oid gs,
          loneBlockPartners = Count.blockPartnersThisTurn oid gs,
          -- What Quantity.DamageDealtThisTurn reads, which no View field carries: two
          -- objects that dealt damage to the same recipients but in different amounts.
          -- Per recipient, since GreatestPair and a named recipient read less than
          -- the total, and each one's CR 120.10 excess beside its amount.
          loneDealtAmounts = Game.damageDealtThisTurn <$> [minBound .. maxBound :: DamageDirection.DamageDirection] <*> [DamageEvent.amount, DamageEvent.excess] <*> [const True] <*> [gs] <*> [oid],
          loneActedOnBy = actedOnBy oid gs,
          loneBeforeRecord = before >>= \gone -> Map.lookup gone (Snapshots.lastKnown (GameState.snapshots gs)),
          loneBeforeNamed = Foldable.any (\gone -> namedByAnother gone gs || namedByStored gone gs) earlier,
          loneNamed = namedByRelation oid gs || namedByAnother oid gs || namedByStored oid gs,
          -- The queued entries rowNames leaves unsearched, keyed by their object.
          lonePendingAttacks = fmap (\row -> (PendingEntryEffect.controller row, PendingEntryEffect.attacking row)) (filter (\row -> (PendingEntryEffect.object row == oid) && Seq.null (PendingEntryEffect.effects row)) (Foldable.toList (StoredEffects.pendingEntryEffects (GameState.stored gs)))),
          loneTargeted = Map.findWithDefault Map.empty oid targeted,
          loneHappened = happened oid gs
        }

-- objects' answer for two distinct objects on a quiet board, from their Lones
-- and the applications of that same `gs`.
alike :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [Application] -> GameState.GameState -> Lone -> Lone -> Bool
alike pcs stamps gs x y =
  let a = loneId x
      b = loneId y
      sameObject = case (loneObject x, loneObject y) of
        -- Object.exposed is bookkeeping too: whether an id reached a seat
        -- changes no rule's answer, only which ids a shuffle re-mints
        -- (docs/decisions/whether-identical-cards-are-two-options-because-one-was-seen.md).
        (Just ox, Just oy) ->
          ox {Object.timestamp = Object.timestamp oy, Object.exposed = Object.exposed oy, Object.controlClock = if sameClock then Object.controlClock ox else Object.controlClock oy} == oy
            && loneCommander x == loneCommander y
        _ -> False
      -- CR 702.30a's window (Object.controlClock) is read only by
      -- Quantity.ControlGained's SinceLastUpkeep arm, which only echo's
      -- trigger asks, of its own source (Keyword.echo). The projections are
      -- compared below, so neither of a pair without echo has a reader, and a
      -- land played this turn cycle is the older one's twin. A new reader owes a
      -- line here. Compared where the projection is missing, which cannot make
      -- a player's choice.
      sameClock = maybe True (Foldable.any ((== Just KeywordFamily.Echo) . Keyword.Engine.familyOf) . Map.keys . Keyword.Engine.heldBy) (loneProjected x)
      -- Every View field Parun.Engine.Projection.View fills from the turn's log
      -- or the finished turns' (CR 608.2i), Game.damageBeforeThisTurn (CR 120.1) or
      -- TurnRegisters.couldAttackThisTurn (CR 508.1), but attackedInOwnLastTurns:
      -- namedByRelation's Game.attacksInOwnLastTurn arm already parts any object
      -- it holds (halls-of-mist's ...-a-distinct-mana-source scenario proves it).
      -- Hand-kept: a new look-back field owes a line here.
      lookBack l =
        let view = loneView l
         in ( -- Paired, and each block by its partner's snapshot (CR 608.2i): the
              -- live view laid over it differs only by what the id tells apart.
              (Filter.Engine.declaredThisTurn view, loneBlockPartners l),
              Filter.Engine.couldAttackThisTurn view,
              (Filter.Engine.leftLibraryThisTurn view, Filter.Engine.castOrdinal view),
              -- Less each event's recipient, which is the viewed object itself.
              -- Paired: the tuple is at its Eq instance's width.
              let unaddressed ev = ev {DamageEvent.target = Recipient.ToObject (DamageEvent.source ev)}
               in (fmap unaddressed (Filter.Engine.dealtDamageThisTurn view), fmap unaddressed (Filter.Engine.dealtDamageBeforeThisTurn view)),
              Filter.Engine.lostLifeThisTurn view,
              Filter.Engine.activatedThisTurn view,
              Filter.Engine.actedThisTurn view,
              -- Paired: the tuple is at its Eq instance's width.
              (Filter.Engine.arrivalThisTurn view, Filter.Engine.enteredUnderThisTurn view, Filter.Engine.discardedThisTurn view),
              -- The first less a hand's: a card reads only what reached a hand this
              -- turn (Quicksilver Servitor), which arrivalThisTurn above compares,
              -- and Parun.Codec.EnteredZone refuses any other window. The scenario
              -- cr-400-7-guides-drawn-on-different-earlier-turns-are-one-source-offered
              -- (data/scenarios/mana-source/) proves it.
              (Map.filter ((/= Zone.Hand) . MovedBetween.to) (Filter.Engine.arrivalSinceOwnLastTurn view), Filter.Engine.arrivalThisCombat view),
              Filter.Engine.actedOnThisTurn view,
              Filter.Engine.convokedThisTurn view,
              Filter.Engine.tappedToPayThisTurn view,
              Filter.Engine.countersMovedThisTurn view,
              Filter.Engine.dealtDamageTo view,
              Filter.Engine.dealtDamageEarlier view
            )
      sameBefore = loneBeforeRecord x == loneBeforeRecord y && not (loneBeforeNamed x) && not (loneBeforeNamed y)
      sameView = lookBack x == lookBack y && loneDealtAmounts x == loneDealtAmounts y && loneActedOnBy x == loneActedOnBy y && sameBefore
      -- Keyed by every permanent alike, so compared rather than searched. A
      -- CR 603.10 sample's attachers (BattlefieldCandidate.attached) are
      -- searched: a host's entry may name one of the two and not the other.
      sameSample :: (Eq v) => Map.Map ObjectId.ObjectId v -> Bool
      sameSample m = Map.lookup a m == Map.lookup b m
      namesOne candidate = Set.member a (BattlefieldCandidate.attached candidate) == Set.member b (BattlefieldCandidate.attached candidate)
      -- CR 305.1's GameState.cardsPlayed is never cleared, so it keys every
      -- permanent a play made; its one reader (Quantity.PlayedBy) asks only
      -- WHO played the object, so it is compared rather than searched too.
      sameSamples =
        sameSample (Snapshots.controlSample (GameState.snapshots gs))
          && sameSample (Snapshots.controlBarred (GameState.snapshots gs))
          && sameSample (GameState.cardsPlayed gs)
          && Foldable.all (\m -> sameSample m && Foldable.all namesOne m) (Map.elems (Snapshots.battlefieldWhenTriggered (GameState.snapshots gs)))
   in loneProjected x == loneProjected y
        && sameObject
        && sameView
        && sameSamples
        && not (loneNamed x)
        && not (loneNamed y)
        && lonePendingAttacks x == lonePendingAttacks y
        && loneTargeted x == loneTargeted y
        && loneHappened x == loneHappened y
        && not (layeredBetween pcs stamps a b gs)

-- CR 608.2i from the other end: which objects the turn's log, or an earlier
-- turn's (Game.damageBeforeThisTurn), says dealt this one damage (CR
-- 120.1), crewed it (CR 702.122c), convoked it or the spell it was (CR
-- 702.51c, 400.7d), and was tapped to pay for its abilities (CR 602.2b,
-- 702.171c). Each is a relation atom's
-- answer read off ANOTHER object's view with this one as the source --
-- DealtDamageTo's Source party, ActedOnThisTurn's Crew (an exploited creature is
-- gone, CR 702.110b, so never a candidate),
-- ConvokedSourceThisTurn, TappedToPaySourceThisTurn -- so two candidates whose own
-- views agree are still different options when these differ. Compared rather
-- than searched, so two objects the same creature damaged stay alike.
-- Parun.ManaSourceSpec's "CR 120.1 Elves damaged by different Bears" case
-- proves the damage arm, both ways; the other three are regression fences.
actedOnBy :: ObjectId.ObjectId -> GameState.GameState -> (Set.Set ObjectId.ObjectId, Set.Set ObjectId.ObjectId, Set.Set ObjectId.ObjectId, Set.Set (ObjectId.ObjectId, Maybe KeywordFamily.KeywordFamily))
actedOnBy oid gs =
  let events = fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs))
      damagers =
        Set.fromList
          ( do
              event@(GameEvent.DamageDealt dealt) <- events
              Monad.guard ((Game.damageRecipient event >>= Recipient.objectOf) == Just oid)
              pure (DamageEvent.source dealt)
          )
          <> Set.fromList
            (fmap DamageEvent.source (filter (\dealt -> Recipient.objectOf (DamageEvent.target dealt) == Just oid) (Foldable.toList (Game.damageBeforeThisTurn gs))))
      crewers =
        Set.unions
          ( do
              GameEvent.Crewed crewed <- events
              Monad.guard (Crewing.vehicle crewed == oid)
              pure (Crewing.crewedBy crewed)
          )
      convokers = Count.convokersOf oid events
      payers =
        Set.fromList
          ( do
              GameEvent.TappedToPay paid <- events
              Monad.guard (TappedToPay.source paid == oid)
              pure (TappedToPay.permanent paid, TappedToPay.keyword paid)
          )
   in (damagers, crewers, convokers, payers)

-- | One candidate per interchangeability class, keeping the FIRST of each in the
-- order it was offered. Deterministic, because Parun.Engine.Replay.defaultAnswer
-- and several callers read the head of a candidate list.
--
-- `picked` is what the caller's own choices single out and no state records
-- (Parun.Engine.Cost.pickedBy); a picked candidate is a class of its own.
representatives :: (ObjectId.ObjectId -> Bool) -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> NonEmpty.NonEmpty ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId
representatives picked pcs gs candidates =
  let same = objectsAmong pcs gs (NonEmpty.toList candidates)
      keep kept oid = if not (picked oid) && Foldable.any (\x -> not (picked x) && same oid x) kept then kept else kept <> [oid]
   in case Foldable.foldl' keep [] (NonEmpty.toList candidates) of
        -- Unreachable: keep drops nothing it has not already got a class for.
        [] -> candidates
        first : rest -> first :| rest

-- Whether the board stores no entry bookkeeping, the one thing this module
-- does not search.
--
-- The lists here, in namedByRelation and in namedByStored are HAND-KEPT, and
-- nothing forces a new GameState field into any of them, so the account below
-- covers the rest of the record. The fields NOT read anywhere in this module,
-- and why each is safe to leave unread:
--
--   * The zones and GameState.objects hold every object symmetrically, and what
--     one object says about another is namedByAnother's question.
--   * GameState.players, GameState.pendingControl,
--     GameState.control (keyed by a player, and every PlayerControl on the stack
--     names a Decider, a lifetime and rule 724.7's restriction -- no object),
--     GameState.crowns, GameState.initiative, GameState.drewFromEmpty,
--     GameState.loopInvolvement, GameState.extraTurns,
--     GameState.awaitingExtraTurns, GameState.turnMarkers,
--     TurnRegisters.turnResume
--     and the per-player
--     counters (landsPlayed, departedThisTurn, turnsBegun,
--     resolvedNames, expiredLastTurns) are keyed by or valued
--     at a PLAYER and name no object.
--   * Snapshots.lastKnown is about objects that have LEFT, bar the host each
--     record names, which namedByAnother searches, and what a re-minted library
--     card became (LastKnown.remintedAs), which lone follows back.
--     Snapshots.stackArchive is keyed by stack objects that have left too, and
--     its bindings are read on behalf of a stack object or a delayed trigger
--     (CR 608.2h), which namedByAnother and namedByStored already cover, bar
--     Game.targetedBy's read by a trigger's source, which loneTargeted
--     compares. GameState.departedCards holds cards that have left the game (CR
--     800.4a), read only by the ownership report and CR 730.5's return.
--   * Snapshots.boardAsCast is keyed by permanents (CR 400.7d), but is read
--     only for the source of an ability reading Quantity.AsCast
--     (Projection.withCastBoard), and the one battlefield reader is a
--     triggered ability (Orator of Ojutai) whose source binding names that
--     permanent, so namedByAnother already separates it.
--   * Snapshots.waitingPeriods is keyed by stack objects, and a condition in it
--     names only what that object's bindings do, which namedByAnother searches.
--   * Snapshots.handSights is keyed by cards that are or were in hands and is
--     bookkeeping, as Object.exposed is: who has seen a card changes no rule's
--     answer
--     (docs/decisions/whether-identical-cards-are-two-options-because-one-was-seen.md).
--   * GameState.damagePreventedBy is read only for the source of the ability
--     resolving, a spell already gone from the stack, never for a candidate.
--   * TurnRegisters.drawsThisTurn names cards, and is read here through the same two
--     views (Filter.LeftLibraryThisTurn), where a draw shows as a look-back.
--   * TurnRegisters.events is read here through the two Filter views objects
--     compares, which is where a Filter's look-back atoms read it, and through
--     actedOnBy, the relations those views hold from the other end, and
--     Happened, which no view holds; an event
--     the choice itself writes names whichever object was chosen, alike.
--     Its rider triggerings are read by namedByRelation too, for the granter
--     their ability is named for (Binding.acquiredFrom), as are the counted
--     activations of TurnRegisters.activatedThisTurn and Object.activatedOnce.
--     TurnRegisters.couldAttackThisTurn is read through the same two views.
--     Snapshots.controlSample (CR 603.2's control diff), Snapshots.controlBarred,
--     Snapshots.battlefieldWhenTriggered (CR 603.10's look-back) and
--     GameState.cardsPlayed (CR 305.1, every permanent a play made) are keyed
--     by permanents alike, so objects COMPARES the two entries in each
--     rather than searching for the ids, and searches only a sample's
--     attachers.
--   * GameState.parkedTurns holds each parked Grand Melee turn's copy of the
--     turn fields (CR 807.4b), read beside the live ones by namedByStored,
--     namedByRelation and actedOnBy; its stacks are a zone, as
--     TurnRegisters.stack is. The two views read its look-back fields too, a
--     history read taking every running turn's (Turn.eventsThisTurn).
--   * History.pastTurns holds every finished turn's log. Its newest is read
--     by the per-seat view and by the "last turn" tallies (Quantity's
--     SpellsCast and LifeChanged), which count per PLAYER and name no object,
--     so no choice between objects can turn on it. The older ones are read
--     for their casts (Game.castsThisGame), which are about objects that have
--     LEFT: their spells were cast on an earlier turn, and CR 500.2 ends no
--     step while the stack holds one. They are read for their damage too
--     (Game.damageBeforeThisTurn), through the two views objects compares
--     and through actedOnBy. Each player's own last turn
--     (Game.ownLastTurn) is read for its attacks, and every turn since each
--     player's last upkeep for its attacks and blocks (CR 503.1), by
--     namedByRelation. Every
--     one is read, through Game.turnLog ThisGame, for its mutations
--     (Quantity's TimesHappened Mutated), which are keyed by a merged
--     permanent still on the battlefield, so Mentions' turnHistory reads
--     them as a history read; and for its discards (TurnTally.CardsDiscarded),
--     which count per PLAYER. The newest is read for its arrivals too
--     (Count's Scope.InHistory CardArrivedIn, its turn LastTurn, through
--     Game.turnLog LastTurn), which no choice this turn can change and which
--     name an object only through IsSource, the reading ability's source:
--     Ephara, God of the Polis's upkeep trigger, read as it triggers, when no
--     choice is open, and as it resolves, when its source binding names that
--     permanent, so namedByAnother already separates it. Every one is read
--     for its arrivals by a FromAnywhere ref (Game.currentIncarnations and
--     publicIncarnations, through Game.turnLog ThisGame; CR 400.7j), which a
--     delayed trigger reads on a later turn (CR 603.7c, Rescue from the
--     Underworld): lone follows each candidate back through the same log
--     (Game.departures) and shuffles (Game.remintedFrom), and asks whether
--     another object or a stored row names any earlier id. Nothing else reads them yet; a reader owes a line here.
--   * History.endedGames, the final turns' logs of the games that ended into
--     this one (CR 728.1, 730.1a), is read by the per-seat view alone, so no
--     choice can turn on it.
--   * TurnRegisters.asTurnBegan is keyed by every permanent and hand card, but no
--     choice this turn can change it and its objects are read only by a Count
--     over the whole record, so what two candidates' entries say cannot separate
--     them. Its life totals and designations name players and no object.
--   * Snapshots.departedHoldings can key a permanent its departed controller only
--     borrowed, and is read as asTurnBegan is, by a Count over a whole record.
--   * GameState.outsideObjects (CR 730.4) is keyed by ids belonging to a game
--     this one is nested inside, and its value names no object -- an owner, a
--     printing and a face-up/face-down status (CR 110.5); the id supplies of
--     the two games are disjoint (Setup.funnelBack takes the max), so no key of
--     it can be a candidate.
--   * Scratch.ambientAmounts is keyed by slot and valued at a number, and
--     Bookkeeping.referenceNames and Bookkeeping.referenceCards are keyed by a
--     Filter and valued at names and printings.
--   * Scratch.putting names a player and no object (CR 110.2a), and is empty
--     outside a door, as Scratch.enteringPutters is outside an entry loop.
--   * The turn, phase, priority, result, daytime, signal, supply, printing,
--     event-group, scan-cursor, subgame and die-roll fields describe the GAME
--     rather than any object.
--
-- StoredEffects.evasions and StoredEffects.ruleWaivers are searched
-- (namedByStored) although their rows name a class rather than an object (CR
-- 611.2c): the class is a Filter, and filterNames answers for it.
--
-- Scratch.enteringCounters, Scratch.copyExceptionCounters,
-- Scratch.enteringPutters, Scratch.enteringTogether, Scratch.arrivals,
-- Scratch.enteredFrom, Scratch.contested, GameState.detachedBindings and
-- GameState.broughtIn are listed below because each holds ObjectIds, and NOT
-- because any board reaches this with one of them non-empty: the first three
-- are empty outside an entry loop, the next three outside a CR 608.2f action or
-- an arrival, the seventh outside a state-based action check, and the last two are CR 730's subgame
-- bookkeeping. They are in the list rather than in the account above because
-- requiring a field empty is the direction that cannot make a player's choice,
-- so an unreachable row is the cheap side to be wrong on.
--
-- Scratch.arrivals is required to hold no arrival rather than to be closed: an
-- open scope with none names no object, and every simultaneous move opens one
-- (Event.simultaneously), Restamp.order's batches included. Scratch.owedDraws
-- likewise, which every damage batch opens (Event.holdingDraws).
quiet :: GameState.GameState -> Bool
quiet gs =
  Seq.null (GameState.broughtIn gs)
    && Set.null (Scratch.enteringBeside (GameState.scratch gs))
    && Map.null (Scratch.enteringSubjects (GameState.scratch gs))
    && Map.null (Scratch.enteringPutters (GameState.scratch gs))
    && Map.null (Scratch.enteringSpells (GameState.scratch gs))
    && Map.null (Scratch.enteredFrom (GameState.scratch gs))
    && Map.null (Scratch.enteringPending (GameState.scratch gs))
    && Maybe.isNothing (Scratch.enteringSince (GameState.scratch gs))
    && Maybe.isNothing (Scratch.deferredLots (GameState.scratch gs))
    && Maybe.isNothing (Scratch.refusedEntries (GameState.scratch gs))
    && Map.null (Scratch.enteringCounters (GameState.scratch gs))
    && Map.null (Scratch.copyExceptionCounters (GameState.scratch gs))
    && Map.null (GameState.detachedBindings gs)
    && Maybe.isNothing (Scratch.enteringTogether (GameState.scratch gs))
    && Foldable.all Seq.null (Scratch.arrivals (GameState.scratch gs))
    && Foldable.all Seq.null (Scratch.owedDraws (GameState.scratch gs))
    && Map.null (Scratch.contested (GameState.scratch gs))

-- Whether a stored row, or the combat in progress, MIGHT name this object.
-- "Might", because a slot read with no environment to search answers True --
-- the side that cannot make a player's choice.
--
-- Every row type is matched POSITIONALLY, so a field added to one is an arity
-- error here rather than an ObjectId this silently stops reading.
--
-- A row's SOURCE is read alongside its subject, since the source frames the
-- row's Filters (IsSource, the source comparisons) and a row whose source is
-- one of the two treats the pair differently through it.
--
-- The trees a row holds -- an effect, an ability, a condition, a cost -- are
-- read through Parun.Engine.Interchangeable.Mentions. A replacement, a delayed
-- trigger, a later payment and the three pending queues store the environment
-- their slots read (a pending entry effect reads none), which the same traversal
-- searches, so they are asked as `searched`;
-- every other row stores none, so a slot it reads might name anything
-- (`unread`).
--
-- Parun.ManaSourceSpec proves the replacement arm (Mending Hands, through
-- DamagePattern's recipient) and the delayed-trigger arm (Salt Road Skirmish,
-- through its bindings); guardian-angel-a-creature-it-names-is-not-interchangeable
-- proves the later payment's. The pending queues are regression fences: no board
-- in the suite reaches a mana-source window with one non-empty. They are
-- searched by construction, since rowNames answers every kind of row.
namedByStored :: ObjectId.ObjectId -> GameState.GameState -> Bool
namedByStored oid gs =
  combatNames oid (TurnRegisters.combat (GameState.turn gs))
    || Foldable.any (combatNames oid . TurnRegisters.combat) (GameState.parkedTurns gs)
    || Monoid.getAny (Stored.foldRows (rowNames oid gs) (GameState.stored gs))

-- Whether one stored row might name this object: namedByStored's question,
-- asked of every Parun.Types.StoredKind in one exhaustive case, so a new kind
-- of row is a build error here until it says how it is searched.
rowNames :: ObjectId.ObjectId -> GameState.GameState -> StoredKind.StoredKind r -> r -> Monoid.Any
rowNames oid gs kind row = case kind of
  StoredKind.Continuous -> Monoid.Any (continuousNames oid gs row)
  StoredKind.Copy -> Monoid.Any (copyNames oid row)
  StoredKind.PlayerEffect -> Monoid.Any (playerEffectRowNames oid row)
  StoredKind.BlockRequirement -> Monoid.Any (blockRequirementNames oid row)
  StoredKind.AttackRequirement -> Monoid.Any (attackRequirementNames oid row)
  StoredKind.ObjectProhibition -> Monoid.Any (objectProhibitionNames oid row)
  StoredKind.AttackProhibition -> Monoid.Any (attackProhibitionNames oid row)
  StoredKind.Evasion -> Monoid.Any (evasionNames oid row)
  StoredKind.RuleWaiver -> Monoid.Any (ruleWaiverNames oid row)
  StoredKind.IgnoredAbility -> Monoid.Any (ignoredNames oid row)
  StoredKind.Replacement -> Mentions.activeReplacementNames (searched oid) row
  StoredKind.DelayedTrigger -> Mentions.delayedTriggerNames (searched oid) row
  StoredKind.LaterPayment -> Mentions.activeLaterPaymentNames (searched oid) row
  -- Names its source, its granting resolution and the ability its recopy
  -- copies, none a filter or a slot.
  StoredKind.CopyCast -> Monoid.Any (ExilePlayPermission.source (ActiveCopyCast.permission row) == oid || ExilePlayPermission.resolution (ActiveCopyCast.permission row) == Just oid || ActiveCopyCast.ability row == oid)
  StoredKind.PendingPreventionRider -> Mentions.preventionNames (searched oid) row
  StoredKind.PendingReplacementEffect -> Mentions.pendingDamageEffectNames (searched oid) row
  StoredKind.PendingSkipEffect -> Mentions.pendingDamageEffectNames (searched oid) (PendingSkipEffect.pending row)
  -- One that runs nothing names only its own entering object, so it is
  -- compared in `objects` (pendingAttacks) rather than searched: twin tokens
  -- entering attacking under Kira Nerys, Firebrand each hold one.
  StoredKind.PendingEntryEffect
    | Seq.null (PendingEntryEffect.effects row) -> Monoid.Any False
    | otherwise -> Mentions.pendingEntryEffectNames (searched oid) row

-- The question asked of a row that stores the environment its slots read --
-- searched alongside the row's trees, so a slot read is answered there.
searched :: ObjectId.ObjectId -> Mentions.Asking Monoid.Any
searched oid = (unread oid) {Mentions.context = mempty}

-- The question asked of a row that stores no environment, so every slot read
-- might name the object. A history read names none, the look-back atoms that
-- single an object out answering through Mentions.keyed.
unread :: ObjectId.ObjectId -> Mentions.Asking Monoid.Any
unread oid =
  Mentions.MkAsking
    { Mentions.names = \named -> Monoid.Any (named oid),
      Mentions.context = Monoid.Any True,
      Mentions.slotRead = const mempty,
      Mentions.keyed = Monoid.Any True,
      Mentions.history = mempty,
      Mentions.prevention = mempty,
      Mentions.sourceLinks = mempty,
      Mentions.exilePile = mempty,
      Mentions.exileTally = mempty,
      Mentions.defending = mempty,
      Mentions.host = mempty,
      Mentions.aimed = const mempty,
      Mentions.status = mempty,
      Mentions.ownStatus = mempty,
      Mentions.melded = id
    }

-- CR 613.7a: an object's static abilities apply at its own timestamp, so what
-- is stamped strictly BETWEEN the two can apply after one's abilities and
-- before the other's -- and which of the two is left once the other is gone can
-- then change what the board projects. A stored layered row is asked whether or
-- not either object has a static ability at all; another object's application
-- only where it shares a layer with one of theirs. Conservative: two effects of
-- one layer may still commute.
--
-- A twin of the pair standing between them is passed over: the same effects
-- applied in any order are the same.
layeredBetween :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [Application] -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
layeredBetween pcs stamps a b gs = case (Map.lookup a (GameState.objects gs), Map.lookup b (GameState.objects gs)) of
  (Just x, Just y) ->
    let lo = min (Object.timestamp x) (Object.timestamp y)
        hi = max (Object.timestamp x) (Object.timestamp y)
        between ts = lo < ts && ts < hi
        own = layersOf pcs gs a x <> layersOf pcs gs b y
        -- Less what no effect's order turns on: when it arrived, which card it
        -- is, and whether it is tapped.
        settled obj = obj {Object.timestamp = Object.timestamp x, Object.exposed = Object.exposed x, Object.controlClock = Object.controlClock x, Object.tapped = Object.tapped x, Object.identity = Object.identity x, Object.source = Object.source x}
        isTwin oid = Map.lookup oid pcs == Map.lookup a pcs && Projection.View.controllerOf oid gs == Projection.View.controllerOf a gs && fmap settled (Map.lookup oid (GameState.objects gs)) == Just x
        parts application = between (appliedAt application) && Set.member (appliedIn application) own && not (isTwin (appliedBy application))
     in Foldable.any (between . ContinuousEffect.timestamp) (StoredEffects.continuousEffects (GameState.stored gs))
          || Foldable.any (between . ActiveCopy.timestamp) (StoredEffects.copyEffects (GameState.stored gs))
          || (not (Set.null own) && Foldable.any parts stamps)
  _ -> True

-- One object's effect applying in one layer, at one timestamp (CR 613.7).
data Application = MkApplication
  { appliedBy :: ObjectId.ObjectId,
    appliedAt :: Timestamp.Timestamp,
    appliedIn :: Layer.Layer
  }

-- Every object's applications but a stored continuous or copy effect's, which
-- layeredBetween reads itself: its abilities' (CR 613.7a), its counters' (CR
-- 613.7c), its stickers', what the rules give it, and a stored player effect's.
-- The scenarios data/scenarios/mana-source/cr-613-* prove the abilities; the
-- rest are regression fences.
applications :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> [Application]
applications pcs gs =
  let ofAbilities (oid, obj) = fmap (MkApplication oid (Object.timestamp obj)) (Set.toList (layersOf pcs gs oid obj))
      ofPart part = MkApplication (Projection.gSource part) (Projection.gTimestamp part) (Projection.gLayer part)
      ofRow row = MkApplication (ActivePlayerEffect.source row) (ActivePlayerEffect.timestamp row) Layer.Rules
   in foldMap ofAbilities (Map.toList (GameState.objects gs))
        <> foldMap (fmap ofPart . ($ gs)) [Projection.counterGathered, Projection.stickerGathered, Projection.designationGathered, Projection.bestowGathered, Projection.castGrantGathered, Projection.encodedGathered]
        <> fmap ofRow (Foldable.toList (StoredEffects.playerEffects (GameState.stored gs)))

-- The layers an object's own static abilities apply in where it is (CR 113.6),
-- an ability affecting players counting as CR 613.11's. Read off the abilities
-- rather than the effects in force, so one a condition or a removal silences
-- counts. Not a characteristic-defining one, which CR 613.3 applies first.
layersOf :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> ObjectId.ObjectId -> Object.Object -> Set.Set Layer.Layer
layersOf pcs gs oid obj =
  let functions sa = case Object.zone obj of
        Zone.Battlefield -> Projection.View.functionsFromZone Zone.Battlefield sa
        Zone.Stack -> Projection.View.functionsFromZone Zone.Stack sa
        Zone.Command -> Projection.statesZone Zone.Command sa || (Projection.View.functionsFromZone Zone.Command sa && Vanguard.functionsFromCommandZone oid gs)
        zone -> Projection.statesZone zone sa
      granted = foldMap (fmap snd . PC.grantedStaticAbilities) (Map.lookup oid pcs) <> fmap snd (Projection.View.grantedStaticAbilitiesOf oid gs)
      statics = filter (\sa -> functions sa && not (StaticAbility.characteristicDefining sa)) (Projection.View.staticAbilitiesOf oid gs) <> fmap Projection.asGranted granted
      rulesModifying = Foldable.any (PlayerEffect.functionsIn oid gs) (PlayerEffect.playerAbilitiesOf oid gs) || Foldable.any (not . Foldable.null . PC.grantedPlayerAbilities) (Map.lookup oid pcs)
   in Set.fromList (foldMap (fmap Projection.layer . NonEmpty.toList . Projection.staticParts []) statics <> (Layer.Rules <$ Monad.guard rulesModifying))

-- Whether the combat in progress names this object, as an attacker, a blocker
-- or an attacked planeswalker or battle (CR 506.4, 508, 509). Positional, so
-- a new Combat field is an arity error here.
combatNames :: ObjectId.ObjectId -> Combat.Combat -> Bool
combatNames oid combat = case combat of
  Combat.MkCombat attackers blockers struckFirst joinedUnder attackedUnder attackedControlledBy attackedProtectedBy attacked declaredAttacked declaredAttackedBy declaredAttackedThisStep declaredAttackers declaredBlockers hadToAttack _blockersDeclared attackingNothing blockingNothing removedDefending _defenders _barred bands pileBlocks blockedBy ->
    Map.member oid attackers
      || Foldable.any (attackTargetNames oid) (Map.elems attackers)
      || Map.member oid blockers
      || Foldable.any (Set.member oid) (Map.elems blockers)
      || maybe False (Set.member oid) struckFirst
      || Map.member oid joinedUnder
      || Map.member oid attackedUnder
      || Map.member oid attackedControlledBy
      || Map.member oid attackedProtectedBy
      || Foldable.any (attackTargetNames oid) attacked
      || Foldable.any (attackTargetNames oid) declaredAttacked
      || Foldable.any (Foldable.any (attackTargetNames oid)) (Map.elems declaredAttackedBy)
      || Foldable.any (attackTargetNames oid) declaredAttackedThisStep
      || Set.member oid declaredAttackers
      || Set.member oid declaredBlockers
      || Set.member oid hadToAttack
      || Set.member oid attackingNothing
      || Set.member oid blockingNothing
      || Map.member oid removedDefending
      || Foldable.any (Set.member oid) bands
      || maybe False (\piles -> Map.member oid piles || Foldable.any (Set.member oid) piles) pileBlocks
      || Map.member oid blockedBy
      || Foldable.any (Set.member oid) (Map.elems blockedBy)

attackTargetNames :: ObjectId.ObjectId -> AttackTarget.AttackTarget -> Bool
attackTargetNames oid target = case target of
  AttackTarget.OfPlayer _player -> False
  AttackTarget.OfPlaneswalker walker -> walker == oid
  AttackTarget.OfBattle battle -> battle == oid

continuousNames :: ObjectId.ObjectId -> GameState.GameState -> ContinuousEffect.ContinuousEffect Card.Card -> Bool
continuousNames oid gs row = case row of
  ContinuousEffect.MkContinuousEffect source _timestamp expiry modification affected textBoxes ->
    -- copyNames' reading of a snapshot.
    let boxNames box = TextBox.holder box == oid || Monoid.getAny (Mentions.projectedCharacteristicsNames (idOnly oid) (TextBox.text box))
     in source == oid || Foldable.any (Foldable.any boxNames) textBoxes || Monoid.getAny (Mentions.expiryNames (unread oid) expiry) || Monoid.getAny (Mentions.modificationNames (unread oid) (Mentions.grantedAbilityNames (unread oid) (const mempty)) modification) || affectedNames oid source gs affected

-- CR 707.2: the snapshot is copiable values, which hold printed text and no
-- runtime id but a copied token's creator (CR 201.5a, textNames).
copyNames :: ObjectId.ObjectId -> ActiveCopy.ActiveCopy -> Bool
copyNames oid row = case row of
  ActiveCopy.MkActiveCopy source _timestamp expiry covers snapshot turned up ->
    source == oid || Monoid.getAny (Mentions.expiryNames (unread oid) expiry) || Foldable.any (Monoid.getAny . Mentions.projectedCharacteristicsNames (idOnly oid)) (snapshot : Maybe.catMaybes [turned, up]) || case covers of
      CopyCoverage.These copied -> Set.member oid copied
      CopyCoverage.SourceHost overtaken -> Map.member oid overtaken
      CopyCoverage.Attachment host -> oid == host

playerEffectRowNames :: ObjectId.ObjectId -> ActivePlayerEffect.ActivePlayerEffect -> Bool
playerEffectRowNames oid row = case row of
  ActivePlayerEffect.MkActivePlayerEffect source _controller _choices _timestamp _began expiry _scope effect ability slots ->
    source == oid || Monoid.getAny (Mentions.expiryNames (unread oid) expiry) || Monoid.getAny (Mentions.playerEffectNames (unread oid) effect) || Foldable.any (Binding.isAcquiredFrom oid) ability || Foldable.any (Set.member oid) slots

blockRequirementNames :: ObjectId.ObjectId -> ActiveBlockRequirement.ActiveBlockRequirement -> Bool
blockRequirementNames oid row = case row of
  ActiveBlockRequirement.MkActiveBlockRequirement source _controller _timestamp expiry blocker attacker _arity ->
    source == oid || Monoid.getAny (Mentions.expiryNames (unread oid) expiry) || restrictedNames oid blocker || Foldable.any (restrictedNames oid) attacker

attackRequirementNames :: ObjectId.ObjectId -> ActiveAttackRequirement.ActiveAttackRequirement -> Bool
attackRequirementNames oid row = case row of
  ActiveAttackRequirement.MkActiveAttackRequirement source _controller _timestamp expiry attacker defender ->
    source == oid || Monoid.getAny (Mentions.expiryNames (unread oid) expiry) || restrictedNames oid attacker || Foldable.any (attackTargetNames oid) defender

objectProhibitionNames :: ObjectId.ObjectId -> ActiveObjectProhibition.ActiveObjectProhibition -> Bool
objectProhibitionNames oid row = case row of
  ActiveObjectProhibition.MkActiveObjectProhibition source _controller _timestamp expiry _what affected ->
    source == oid || Monoid.getAny (Mentions.expiryNames (unread oid) expiry) || restrictedNames oid affected

-- AimedAt names players and target kinds, and objects only through its
-- permanents filter.
attackProhibitionNames :: ObjectId.ObjectId -> ActiveAttackProhibition.ActiveAttackProhibition -> Bool
attackProhibitionNames oid row = case row of
  ActiveAttackProhibition.MkActiveAttackProhibition source _controller _timestamp expiry affected aimedAt ->
    source == oid || Monoid.getAny (Mentions.expiryNames (unread oid) expiry) || restrictedNames oid affected || maybe False (aimedAtNames oid) aimedAt

aimedAtNames :: ObjectId.ObjectId -> AimedAt.AimedAt -> Bool
aimedAtNames oid aimed = case aimed of
  AimedAt.MkAimedAt defenders _kinds permanents ->
    let players = case defenders of
          AimedPlayers.Scoped _scope -> False
          AimedPlayers.EachInSlot _slot -> False
          AimedPlayers.BoundPlayer _player -> False
     in players || Foldable.any (Monoid.getAny . Mentions.filterNames (unread oid)) permanents

evasionNames :: ObjectId.ObjectId -> ActiveEvasion.ActiveEvasion -> Bool
evasionNames oid row = case row of
  ActiveEvasion.MkActiveEvasion source _controller _timestamp expiry affected barred _allowed ->
    source == oid || Monoid.getAny (Mentions.expiryNames (unread oid) expiry) || Monoid.getAny (Mentions.filterNames (unread oid) affected) || Monoid.getAny (Mentions.filterNames (unread oid) barred)

ruleWaiverNames :: ObjectId.ObjectId -> ActiveRuleWaiver.ActiveRuleWaiver -> Bool
ruleWaiverNames oid row = case row of
  ActiveRuleWaiver.MkActiveRuleWaiver source _controller _timestamp expiry affected _waives while ->
    source == oid || Monoid.getAny (Mentions.expiryNames (unread oid) expiry) || Monoid.getAny (Mentions.filterNames (unread oid) affected) || Monoid.getAny (foldMap (Mentions.conditionNames (unread oid)) while)

-- CR 116.2d: the ignored ability is its source's, so the source is the subject.
ignoredNames :: ObjectId.ObjectId -> IgnoredAbility.IgnoredAbility -> Bool
ignoredNames oid row = case row of
  IgnoredAbility.MkIgnoredAbility _player source _ability expiry ->
    source == oid || Monoid.getAny (Mentions.expiryNames (unread oid) expiry)

restrictedNames :: ObjectId.ObjectId -> RestrictedCreatures.RestrictedCreatures ObjectId.ObjectId -> Bool
restrictedNames oid restricted = case restricted of
  RestrictedCreatures.Named named -> named == oid
  RestrictedCreatures.Matching criterion -> Monoid.getAny (Mentions.filterNames (unread oid) criterion)

-- CR 611.2c: who a stored continuous effect applies to. A fixed set is
-- searched; a predicate is filterNames' question; CR 303.4m's "enchanted"
-- reads the source's host, which namedByAnother also reads from the other end.
affectedNames :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Affected.Affected -> Bool
affectedNames oid source gs affected = case affected of
  Affected.TheseObjects held -> Set.member oid held
  Affected.Matching criterion -> Monoid.getAny (Mentions.filterNames (unread oid) criterion)
  Affected.MatchingAnywhere criterion -> Monoid.getAny (Mentions.filterNames (unread oid) criterion)
  Affected.MatchingOffBattlefield criterion _ amount -> Monoid.getAny (Mentions.filterNames (unread oid) criterion <> foldMap (Mentions.quantityNames (unread oid)) amount)
  Affected.Attached -> Game.hostOf source gs == Just oid
  Affected.AttachedPlayerControls criterion -> Monoid.getAny (Mentions.filterNames (unread oid) criterion)
  -- CR 611.3d: applied by storing a TheseObjects row (Event.permissionRiders),
  -- and Parun.Engine.Projection applies this template to nothing.
  Affected.PlayedThisWay _duration -> False

-- Whether one of the board's ID-KEYED RELATIONS names this object. Each is
-- a Map from an object to what the game remembers about it, so the ids a row
-- names are its KEY plus whatever ids its value holds -- and both are read here,
-- which is what makes searching them exact rather than merely likely.
--
--   * GameState.phasedOut (CR 702.26b), keyed by the phased-out permanent, its
--     value the player it phased out under and, for a CR 610.4 row, the event
--     that phases it in.
--   * GameState.movedUntil (CR 610.3), keyed by the object a move with a
--     duration put in another zone, its value the event that brings it back --
--     a source leaving the battlefield, or CR 726's watching player and whether
--     the crown has moved -- plus the zone it came from.
--   * GameState.haunting (CR 702.55b), keyed by the haunting card in exile, its
--     value the object that card haunts.
--   * GameState.encoded (CR 702.99b), keyed by the card with cipher in exile,
--     its value the creature it is encoded on.
--   * GameState.exiledWith (CR 607.2), keyed by the exiled card, its value
--     naming the object CR 607.2a's or CR 607.2b's link names.
--   * GameState.exilePiles (CR 406.4), keyed by the card in exile face down, its
--     value the stamp of the pile it is in.
--   * GameState.exiledBeforeGame (CR 607.2n), keyed by the card in exile, its
--     value a card name. A fence, as exilePiles' arm is.
--   * GameState.enteredWith (CR 400.7), keyed by the permanent, its values
--     naming the sources whose effects put it onto the battlefield or
--     assimilated it.
--   * GameState.counteredWith (CR 607.1), keyed by the object, its values
--     naming the sources whose effects moved counters on it.
--   * The per-object budgets and notes: TurnRegisters.activatedThisTurn (CR
--     602.5b), castPermissionsUsedThisTurn (CR 601.3), rollModifiersUsedThisTurn
--     (CR 706.2), freeCastsUsedThisTurn (CR 118.9), namedCopyChoices (CR
--     707.13), notedCards (CR 707.14), notes (CR 607.1, 607.2e), keptFaceDown
--     (CR 121.8), announcedTops and actionTops (CR 401.5), loopPicks (CR
--     101.4b), repeatPicks (CR 733.3), revealedTops (CR 401.6) and
--     outsideCopies (CR 400.11), each keyed by the object it is about; and
--     the logs triggeredThisGame (a "triggers only once" rider's spent
--     triggerings), instructionsTakenThisTurn (CR 603.2h),
--     activationsThisTurn (CR 602.2), rollsThisTurn (CR 706.1) and each
--     player's own last turn's attacks
--     (Game.attacksInOwnLastTurn, CR 508.1a) and the earlier turns' attacks,
--     blocks and blocked attackers since each player's last upkeep
--     (declaredBeforeThisTurn, CR 503.1) and each player's last combat's
--     attacks (CR 506.1), by the object each entry names.
--
-- phasedOut and a crowning or planeswalk watch can never name a CANDIDATE
-- through their keys in the one caller (Parun.Engine.Cost's mana-source window):
-- each keys on an object not on the battlefield, and only a source-leaves ending
-- holds an object at all. A source-leaves watch is the opposite case on its value side and the reason it is searched
-- rather than assumed inert: the source it names IS on the battlefield while the
-- watch stands, so a permanent that owes an exiled card its return is not
-- interchangeable with one that owes nothing. They are searched
-- rather than required empty all the same, because "this row is about some other
-- object" is the honest reading of the rule and requiring emptiness makes an
-- unrelated phased-out permanent decide a pair it says nothing about.
--
-- The haunting arm's VALUE side is the proved one: the scenario "an Elf a
-- haunting card in exile haunts is a candidate of its own" (data/scenarios/mana-source/) is a
-- haunt row naming one of three otherwise identical Elves, beside "a haunt row
-- that names no Elf leaves the elision standing", which is the same board with
-- the row's value moved.
--
-- The KEY side is a regression fence rather than a proof, and so is exiledWith's
-- value side, encoded's whole arm, exilePiles' whole arm and counteredWith's
-- whole arm. Every one of these relations but enteredWith and counteredWith
-- keys on an object that is not on the battlefield -- an exiled incarnation, or a permanent
-- GameState.battlefield excludes (CR 702.26b) -- so no such key can ever be a
-- mana-source candidate, and neutering `key == oid` below leaves the whole suite
-- green. The line stays because a row does name its key; do not read the green as
-- coverage. The per-object budgets, the other notes and logs are fences too: no
-- board in the suite gives one of two otherwise identical mana sources such a
-- row, but the last turn's attacks, which halls-of-mist's
-- ...-a-distinct-mana-source scenario proves. GameState.notes' is proved by the
-- scenario
-- cr-607-2e-a-sigardas-splendor-is-a-mana-source-of-its-own-by-the-life-total-it-noted
-- (data/scenarios/mana-source/). A note a mana source's own activation makes
-- (Ice Cauldron, Jeweled Amulet) never decides this line: the charge counter
-- put beside the note carries a fresh timestamp (Object.counterTimestamps, CR
-- 613.7c).
namedByRelation :: ObjectId.ObjectId -> GameState.GameState -> Bool
namedByRelation oid gs =
  let relates :: (v -> Set.Set ObjectId.ObjectId) -> Map.Map ObjectId.ObjectId v -> Bool
      relates names = Foldable.any (\(key, value) -> key == oid || Set.member oid (names value)) . Map.toList
      keyed :: Map.Map ObjectId.ObjectId v -> Bool
      keyed = Map.member oid
      parked = Map.elems (GameState.parkedTurns gs)
   in relates phasedOutNames (GameState.phasedOut gs)
        || relates returnWatchNames (GameState.movedUntil gs)
        || relates Set.singleton (GameState.haunting gs)
        || relates Set.singleton (GameState.encoded gs)
        || relates (\link -> Binding.linkHolders link <> ExileLink.tokens link) (GameState.exiledWith gs)
        || relates pileNames (GameState.exilePiles gs)
        || keyed (GameState.exiledBeforeGame gs)
        || relates (Set.map EntryLink.source) (GameState.enteredWith gs)
        || relates (Set.map CounterLink.source) (GameState.counteredWith gs)
        || keyed (TurnRegisters.activatedThisTurn (GameState.turn gs))
        -- CR 610.3a: keyed by a stack object, which is never a candidate.
        || keyed (TurnRegisters.stackedIn (GameState.turn gs))
        || keyed (TurnRegisters.castPermissionsUsedThisTurn (GameState.turn gs))
        || keyed (TurnRegisters.rollModifiersUsedThisTurn (GameState.turn gs))
        || keyed (TurnRegisters.freeCastsUsedThisTurn (GameState.turn gs))
        || keyed (TurnRegisters.notedThisTurn (GameState.turn gs))
        || keyed (GameState.namedCopyChoices gs)
        || keyed (GameState.notedCards gs)
        || keyed (GameState.notes gs)
        || maybe False keyed (Scratch.keptFaceDown (GameState.scratch gs))
        || maybe False (Foldable.elem oid) (Scratch.announcedTops (GameState.scratch gs))
        || maybe False (Foldable.elem oid) (Scratch.actionTops (GameState.scratch gs))
        || maybe False (Foldable.any (Set.member oid . LoopPick.picked)) (Scratch.loopPicks (GameState.scratch gs))
        || maybe False (\picks -> Foldable.any (Set.member oid) (RepeatPicks.picked picks) || Foldable.any (Set.member oid) (RepeatPicks.refused picks)) (Bookkeeping.repeatPicks (GameState.bookkeeping gs))
        || Foldable.elem oid (GameState.revealedTops gs)
        || Set.member oid (GameState.outsideCopies gs)
        || keyed (GameState.copyStandIns gs)
        || Foldable.any (triggeredNames oid) (History.triggeredThisGame (GameState.history gs))
        || Foldable.any (triggeredNames oid) (TurnRegisters.instructionsTakenThisTurn (GameState.turn gs))
        || Foldable.any
          (triggeredNames oid)
          ( do
              GameEvent.AbilityTriggered record <- fmap LoggedEvent.event (Foldable.toList (TurnRegisters.events (GameState.turn gs)))
              pure record
          )
        || Foldable.any (Foldable.any (spentActivationNames oid . snd) . Map.keys) (Map.elems (TurnRegisters.activatedThisTurn (GameState.turn gs)))
        || Foldable.any (Foldable.any (spentActivationNames oid . snd) . Map.keys . Object.activatedOnce) (Map.elems (GameState.objects gs))
        || Foldable.any (activationNames oid) (TurnRegisters.activationsThisTurn (GameState.turn gs))
        || Foldable.any (castNames oid . LoggedEvent.event) (TurnRegisters.events (GameState.turn gs))
        || Foldable.any (rollNames oid) (TurnRegisters.rollsThisTurn (GameState.turn gs))
        -- CR 807.4b: each parked Grand Melee turn's own, as the fields above.
        || Foldable.any (keyed . TurnRegisters.activatedThisTurn) parked
        || Foldable.any (keyed . TurnRegisters.stackedIn) parked
        || Foldable.any (keyed . TurnRegisters.castPermissionsUsedThisTurn) parked
        || Foldable.any (keyed . TurnRegisters.rollModifiersUsedThisTurn) parked
        || Foldable.any (keyed . TurnRegisters.freeCastsUsedThisTurn) parked
        || Foldable.any (keyed . TurnRegisters.notedThisTurn) parked
        || Foldable.any (Foldable.any (triggeredNames oid) . TurnRegisters.instructionsTakenThisTurn) parked
        || Foldable.any
          (triggeredNames oid)
          ( do
              r <- parked
              GameEvent.AbilityTriggered record <- fmap LoggedEvent.event (Foldable.toList (TurnRegisters.events r))
              pure record
          )
        || Foldable.any (Foldable.any (Foldable.any (spentActivationNames oid . snd) . Map.keys) . Map.elems . TurnRegisters.activatedThisTurn) parked
        || Foldable.any (Foldable.any (activationNames oid) . TurnRegisters.activationsThisTurn) parked
        || Foldable.any (Foldable.any (castNames oid . LoggedEvent.event) . TurnRegisters.events) parked
        || Foldable.any (Foldable.any (rollNames oid) . TurnRegisters.rollsThisTurn) parked
        || Foldable.any (Foldable.any (attackedLastTurnNames oid) . Game.attacksInOwnLastTurn gs) (GameState.seating gs)
        || Foldable.any (Foldable.any (declaredEarlierNames oid . LoggedEvent.event) . declaredBeforeThisTurn gs) (GameState.seating gs)
        -- CR 500.11: with combats skipped, a player's last combat may lie before
        -- both windows above. Proved by the scenario
        -- cr-500-11-a-combat-before-a-skipped-one-makes-a-distinct-mana-source.
        || Foldable.any (Foldable.any (attackedLastTurnNames oid) . Game.attacksInLog . Game.declarationWindow gs AttackedDuring.TheirLastCombat) (GameState.seating gs)
        -- CR 106.3: a unit naming its producer (ManaUnit.producer), in a pool
        -- or among what paid for an object (CR 601.2h).
        || Foldable.any (producedBy oid) (Map.elems (GameState.manaPool gs))
        || Foldable.any (producedBy oid . Object.manaSpent) (Map.elems (GameState.objects gs))

-- Does some unit of this mana name the object as its producer?
producedBy :: ObjectId.ObjectId -> Mana.Mana -> Bool
producedBy oid = Foldable.any ((== Just oid) . ManaUnit.producer) . Mana.unwrap

-- The objects a GameState.phasedOut row names BEYOND its key: none, since CR
-- 702.26a's stored value is the player the permanent phased out under, bar a CR
-- 610.4 ending's source (endingNames).
--
-- Total over PhasedOut's constructors and POSITIONAL, so a field added to any of
-- them is an arity error here rather than an ObjectId this silently stops
-- reading -- the failure mode a `_` arm or a `{}` pattern would hide.
phasedOutNames :: PhasedOut.PhasedOut -> Set.Set ObjectId.ObjectId
phasedOutNames row = case row of
  PhasedOut.Directly _under -> Set.empty
  PhasedOut.Indirectly _under -> Set.empty
  PhasedOut.Orphaned _under -> Set.empty
  PhasedOut.Until _under ending _phasesIn -> foldMap endingNames ending

-- The objects a GameState.movedUntil row names beyond its key: CR 610.3's
-- source, whose leaving the battlefield ends the move, and CR 607.5's, whose
-- effect made it (a CR 726 crowning watch's ending names none). Positional for
-- phasedOutNames' reason.
returnWatchNames :: ReturnWatch.ReturnWatch -> Set.Set ObjectId.ObjectId
returnWatchNames watch = case watch of
  ReturnWatch.MkReturnWatch ending _zone link _putter -> Set.insert (EntryLink.source link) (endingNames ending)

-- The objects an "until" ending names: CR 610.3's and CR 610.4's watched object, and
-- nothing for a crowning or a planeswalk, whose values are a player and an
-- event group. Positional for phasedOutNames' reason.
endingNames :: ReturnEnding.ReturnEnding -> Set.Set ObjectId.ObjectId
endingNames ending = case ending of
  ReturnEnding.Leaves watched -> Set.singleton watched
  ReturnEnding.OpponentCrowned (MonarchWatch.MkMonarchWatch _controller _due) -> Set.empty
  ReturnEnding.Planeswalked _due -> Set.empty

-- The objects a GameState.exilePiles row names beyond its key: none. Its value is
-- CR 406.4's pile stamp, which names a pile rather than an object. Positional for
-- phasedOutNames' reason.
pileNames :: Timestamp.Timestamp -> Set.Set ObjectId.ObjectId
pileNames stamp = case stamp of
  Timestamp.MkTimestamp _n -> Set.empty

-- Whether a spent "triggers only once" triggering names this object as its
-- source, or as the granter its ability is named for (Binding.acquiredFrom).
-- Positional for phasedOutNames' reason. The granter read, and
-- spentActivationNames below, are a REGRESSION FENCE: no rider granter in
-- data/cards/ is itself a mana source, the one kind of candidate asked.
triggeredNames :: ObjectId.ObjectId -> AbilityTriggered.AbilityTriggered -> Bool
triggeredNames oid entry = case entry of
  AbilityTriggered.MkAbilityTriggered source _controller ability stackObject causers _printed _acquisition ->
    Foldable.any (Binding.isAcquiredFrom oid) (TriggeredAbility.name ability) || stackObject == Just oid || Foldable.or (Map.mapWithKey (\move causer -> causerNames move && Set.member oid causer) causers) || case source of
      TriggerSource.OfObject object -> object == oid
      TriggerSource.Sourceless -> False

-- Whether a causer recorded under this move names it: an attacker does, read
-- by id by WatchedAbility.CausedByOwnAttack (CR 508.3), while CR 603.6a's
-- entrant does not: WatchedAbility.CausedByEntry reads it only in the gather
-- Engine.reactions runs as it writes the record, or for the record's own
-- source, which triggeredNames names already; proved by
-- data/scenarios/mana/cr-601-2g-two-plains-whose-entry-triggered-landfall-are-one-mana-source.json.
causerNames :: TriggeringMove.TriggeringMove -> Bool
causerNames move = case move of
  TriggeringMove.Attacking -> True
  TriggeringMove.Entering -> False
  TriggeringMove.Dying -> False
  TriggeringMove.Leaving -> False
  TriggeringMove.GainingLife -> False
  TriggeringMove.CastingOrCopying -> False
  TriggeringMove.Drawing -> False
  TriggeringMove.TurningFaceUp -> False
  TriggeringMove.DealingCombatDamageToPlayer -> False
  TriggeringMove.BeingDealtDamage -> False

-- Whether a counted activation (CR 602.5b) spent an ability named for this
-- object as its granter (Binding.acquiredFrom).
spentActivationNames :: ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Bool
spentActivationNames oid ability = Foldable.any (Binding.isAcquiredFrom oid) (ActivatedAbility.name ability)

-- Whether a CR 602.2 activation this turn names this object, as its source or
-- among its targets. Positional for phasedOutNames' reason.
activationNames :: ObjectId.ObjectId -> PastActivation.PastActivation -> Bool
activationNames oid entry = case entry of
  PastActivation.MkPastActivation _activator source _ability _kind targets _loggedAt ->
    Foldable.any (\snapshot -> ObjectSnapshot.object snapshot == oid) (source : targets)

-- Whether a CR 601.2i cast this turn names this object, among its recorded
-- targets (SpellWasCast.targets) or as the producer of mana spent on it (CR
-- 601.2h, SpellWasCast.manaSpent), activationNames' twin. The producer read is
-- a regression fence: no card in data/cards/ asks it of a past cast.
castNames :: ObjectId.ObjectId -> GameEvent.GameEvent -> Bool
castNames oid event = case event of
  GameEvent.SpellCast cast -> Foldable.any (\snapshot -> ObjectSnapshot.object snapshot == oid) (SpellWasCast.targets cast) || producedBy oid (SpellWasCast.manaSpent cast)
  _ -> False

-- Whether a roll an ability made this turn (CR 706.1) names this object, as
-- the ability's source or its object on the stack. Positional for
-- phasedOutNames' reason.
rollNames :: ObjectId.ObjectId -> PastRoll.PastRoll -> Bool
rollNames oid entry = case entry of
  PastRoll.MkPastRoll ability resolution _roller _total ->
    resolution == oid || case ability of
      Source.OfAbility activated -> ActivatedAbilitySource.source activated == oid
      Source.OfTrigger triggered -> TriggeredAbilitySource.source triggered == oid
      _ -> False

-- CR 503.1: the earlier turns' part of a player's since-last-upkeep window
-- (Game.declarationWindow), this turn's being read through the two views.
declaredBeforeThisTurn :: GameState.GameState -> PlayerId.PlayerId -> Seq.Seq LoggedEvent.LoggedEvent
declaredBeforeThisTurn gs pid =
  let window = Game.declarationWindow gs AttackedDuring.SinceTheirLastUpkeep pid
   in Seq.take (Seq.length window - Seq.length (Turn.eventsThisTurn gs)) window

-- Whether a declaration of an earlier turn (CR 508.1a, 509.1a, 509.1h) names
-- this object, as the attacker, the planeswalker or battle attacked, the
-- blocker, or the creature blocked. The last is read apart from the
-- attacker's declaration: a creature attacking without being declared (CR
-- 508.4) and then blocked has no other row here, and GameState.enteredWith
-- cannot tell two such put by one source apart. A fence: no board in the
-- suite reaches it.
declaredEarlierNames :: ObjectId.ObjectId -> GameEvent.GameEvent -> Bool
declaredEarlierNames oid event = case event of
  GameEvent.AttackerDeclared entry -> attackedLastTurnNames oid entry
  GameEvent.BlocksDeclared (BlocksDeclared.MkBlocksDeclared blocker _blocked) -> blocker == oid
  _ -> Game.blockedAttacker event == Just oid

-- Whether an attack declared in its player's last turn (CR 508.1a) names this
-- object, as the attacker or the planeswalker or battle attacked. Positional
-- for phasedOutNames' reason; the snapshot names the attacker again.
attackedLastTurnNames :: ObjectId.ObjectId -> AttackerDeclared.AttackerDeclared -> Bool
attackedLastTurnNames oid entry = case entry of
  AttackerDeclared.MkAttackerDeclared attacker _defender target _count _attackingPlayer _snapshot ->
    attacker == oid || attackTargetNames oid target

-- Whether any OTHER object names this one: an Aura or Equipment attached to it,
-- which Object.attachedTo stores on the rider rather than on the host, an emblem
-- it created (CR 607.1d, Object.creator), a copy of its prepare spell (CR
-- 723.3c, Object.preparedCopyOf), a creature it marked damage on (CR
-- 120.3e, Object.damageBySource), an object whose text names it as a
-- token's creator (CR 201.5a, textNames), a spell or ability on the stack that
-- took it as a target (CR 601.2c) or that named it as something an instruction
-- produced, and a spell whose gift promise is for the instance it grants (CR
-- 702.174a, Parun.Types.KeywordInstance) or that was cast for the blitz it
-- grants (CR 702.152b, Object.castInstance). Binding's other three fields carry no
-- object -- an amount, a Seq of mode indices, and a copiable-values snapshot,
-- but for a copied or merged token's creator, which textNames reads off the
-- stamp.
--
-- The promise arm is a REGRESSION FENCE: the one elision asking this is a mana
-- source's (Cost.chooseSource), and no board in the suite taps one of two
-- granters of a promised gift for mana, so dropping it leaves the suite green.
-- So is the creator arm: no board in the suite chooses between two mana
-- sources one of which created an emblem. So is the damage arm: no board
-- chooses between two sources one of which damaged an Ogre Enforcer. So is the
-- blitz arm: no board chooses between two sources one of which granted it.
--
-- A spell's targets reach Object.bindings at CR 601.2c (Cast.castProposed), so
-- the window CR 601.2g opens for that same cast sees them, as it does every
-- earlier spell's. Parun.ManaSourceSpec's "an Elf a spell on the stack targets
-- is a candidate of its own" case drives an earlier spell's.
--
-- The ATTACHMENT arm is proved rather than a fence, and Betrayal ({U} Aura,
-- "Whenever enchanted creature becomes tapped, you draw a card") is what proves
-- it: it changes nothing about its host, so the enchanted permanent projects
-- exactly like the one beside it, and only this line tells the two apart.
-- The scenario "an Elf enchanted by an Aura that changes nothing about it is
-- still a candidate of its own" (data/scenarios/mana-source/) is the case: the
-- three Elves project identically, so the offer of two sources is the attachment's.
--
-- The attachment of an object that has LEFT too: CR 608.2h hands an ability
-- whose Aura is gone the host the Aura had (Parun.Types.LastKnown.host), so
-- Bewitching Leechcraft's enters trigger still taps the creature it enchanted.
-- Every record is searched, not only those a pending ability's source names,
-- which can only keep a choice the engine would otherwise have elided.
namedByAnother :: ObjectId.ObjectId -> GameState.GameState -> Bool
namedByAnother oid gs =
  let names (other, obj) =
        other /= oid
          && ( (Object.attachedTo obj >>= Recipient.objectOf) == Just oid
                 || Foldable.any (bindingNames oid) (Map.elems (Object.bindings obj))
                 || Foldable.any (Monoid.getAny . Mentions.playerChoiceNames (unread oid)) (foldMap Map.keys (ObjectChoices.players (Object.chosen obj)))
                 || Foldable.any (Monoid.getAny . Mentions.keywordInstanceNames (unread oid)) (Object.castInstance obj)
                 || Foldable.any (Set.member oid) (ObjectChoices.objects (Object.chosen obj))
                 || Object.creator obj == Just oid
                 || Object.preparedCopyOf obj == Just oid
                 || Map.member oid (Object.damageBySource obj)
                 || textNames oid gs obj
             )
   in Foldable.any names (Map.toList (GameState.objects gs))
        || Foldable.any (\lk -> (LastKnown.host lk >>= Recipient.objectOf) == Just oid) (Snapshots.lastKnown (GameState.snapshots gs))

-- CR 201.5a: whether an object's text names this object as the creator of a
-- token, baked in by id (Projection.bakeCreator): a token's own, or copiable
-- values copied from one (CR 707.2) or merged with one on top (CR 731.2a), both
-- stamped where Game.copyStampOf reads them. Only the id is asked after: the
-- text's slot and history reads are the object's own, compared through its
-- projection. Parun.ManaSourceSpec's "CR 201.5a / 601.2g an Elf a token's text
-- names as its creator is a candidate of its own" proves the token half, and
-- data/scenarios' "a merged permanent whose topmost component is Gutter Grime's
-- Ooze still names that Gutter Grime" the stamp half; copyNames' snapshot is a
-- regression fence.
textNames :: ObjectId.ObjectId -> GameState.GameState -> Object.Object -> Bool
textNames oid = textAnswers (idOnly oid)

-- | CR 201.5a: the object a token's text names as its creator (textNames),
-- among the objects still in the game (CR 400.7). Only text holding an id
-- outright is searched.
textCreator :: GameState.GameState -> Object.Object -> Maybe ObjectId.ObjectId
textCreator gs obj = do
  -- idOnly's question, answered by any id at all.
  Monad.guard (textAnswers (idOnly (ObjectId.MkObjectId 0)) {Mentions.names = const (Monoid.Any True)} gs obj)
  Foldable.find (\x -> textNames x gs obj) (Map.keys (GameState.objects gs))

-- textNames' question, asked of a token's own text and of a stamp.
textAnswers :: Mentions.Asking Monoid.Any -> GameState.GameState -> Object.Object -> Bool
textAnswers asking gs obj =
  let printed = case Object.source obj of
        Source.OfToken printing -> Foldable.any (Monoid.getAny . Mentions.cardNames asking) (Game.cardOfPrinting printing gs)
        _ -> False
   in printed || Foldable.any (Monoid.getAny . Mentions.projectedCharacteristicsNames asking) (Game.copyStampOf obj)

-- | Whether a cost component holds this object's id outright, as one built for
-- a permanent chosen at CR 601.2b does (Filter.IsObject).
componentNames :: ObjectId.ObjectId -> CostComponent.CostComponent Keyword.Keyword -> Bool
componentNames oid = Monoid.getAny . Mentions.costComponentNames (idOnly oid)

-- The question asked of text: only an id it holds outright names the object.
idOnly :: ObjectId.ObjectId -> Mentions.Asking Monoid.Any
idOnly oid = (unread oid) {Mentions.context = mempty, Mentions.keyed = mempty}

-- Whether one slot's binding names this object.
bindingNames :: ObjectId.ObjectId -> Binding.Binding -> Bool
bindingNames oid binding =
  Foldable.any (\recipient -> Recipient.objectOf recipient == Just oid) (Maybe.fromMaybe Set.empty (Binding.targets binding))
    || Foldable.elem oid (Maybe.fromMaybe Seq.empty (Binding.objects binding))
    || Foldable.any (\recipient -> Recipient.objectOf recipient == Just oid) (foldMap Map.keys (Binding.perMember binding))
