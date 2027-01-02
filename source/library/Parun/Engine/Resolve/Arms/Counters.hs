{-# LANGUAGE Safe #-}

-- applyOneEffect's arms from counter to takeExtraTurnArm, one function per
-- Effect constructor, apart so they compile in parallel. An arm that calls back
-- into Parun.Engine.Resolve.Effect takes that recursion as an argument.
module Parun.Engine.Resolve.Arms.Counters where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.AddedPhases as AddedPhases
import qualified Parun.Engine.Airbend as Airbend
import qualified Parun.Engine.Amass as Amass
import qualified Parun.Engine.Archenemy as Archenemy
import qualified Parun.Engine.Assimilate as Assimilate
import qualified Parun.Engine.Attraction as Attraction
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Blight as Blight
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Cloak as Cloak
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Contraption as Contraption
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.CounterKinds as CounterKinds
import qualified Parun.Engine.CounterRestriction as CounterRestriction
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Detain as Detain
import qualified Parun.Engine.Dungeon as Dungeon
import qualified Parun.Engine.Earthbend as Earthbend
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Choice as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Counters as Event
import qualified Parun.Engine.Event.Counterspell as Event
import qualified Parun.Engine.Event.Life as Event
import qualified Parun.Engine.Event.Meld as Event
import qualified Parun.Engine.Event.Outside as Event
import qualified Parun.Engine.Event.Propose as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Forage as Forage
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Goad as Goad
import qualified Parun.Engine.Learn as Learn
import qualified Parun.Engine.LinkReaders as LinkReaders
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.ManifestDread as ManifestDread
import qualified Parun.Engine.MoveDuration as MoveDuration
import qualified Parun.Engine.Phasing as Phasing
import qualified Parun.Engine.Planechase as Planechase
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Populate as Populate
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Recruit as Recruit
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Resolve.Common as Common
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Ring as Ring
import qualified Parun.Engine.Side as Side
import qualified Parun.Engine.Soulbond as Soulbond
import qualified Parun.Engine.Station as Station
import qualified Parun.Engine.Subtype as Subtype.Engine
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.TimeTravel as TimeTravel
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.TurnEffect as TurnEffect
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AddPhases as AddPhases
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Amass as Amass.Type
import qualified Parun.Types.AnnouncedChoice as AnnouncedChoice
import qualified Parun.Types.AnotherCounter as AnotherCounter
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.BindLeaders as BindLeaders
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BindPlayers as BindPlayers
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Blight as Blight.Type
import qualified Parun.Types.Bolster as Bolster
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChaosCause as ChaosCause
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChooseCardName as ChooseCardName
import qualified Parun.Types.ChooseCounterKind as ChooseCounterKind
import qualified Parun.Types.ChooseNumber as ChooseNumber
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Cloak as Cloak.Type
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControlSides as ControlSides
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterDestination as CounterDestination
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterKindFor as CounterKindFor
import qualified Parun.Types.CounterKindsFrom as CounterKindsFrom
import qualified Parun.Types.CounterSpread as CounterSpread
import qualified Parun.Types.CounteredEnd as CounteredEnd
import qualified Parun.Types.Divide as Divide
import qualified Parun.Types.DoesNotUntapNext as DoesNotUntapNext
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EarlierChoices as EarlierChoices
import qualified Parun.Types.Earthbend as Earthbend.Type
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EndTurnSignal as EndTurnSignal
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Expiry as Expiry.Type
import qualified Parun.Types.ExtraTurn as ExtraTurn
import qualified Parun.Types.ExtraTurnPlacement as ExtraTurnPlacement
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HeldShare as HeldShare
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KindStep as KindStep
import qualified Parun.Types.KindsPut as KindsPut
import qualified Parun.Types.LandedThrow as LandedThrow
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Links as Links
import qualified Parun.Types.LoopPool as LoopPool
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManifestDread as ManifestDread.Type
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Meld as Meld
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MoveSpread as MoveSpread
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.NameLikeness as NameLikeness
import qualified Parun.Types.NameReading as NameReading
import qualified Parun.Types.NumberFloor as NumberFloor
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PaidResource as PaidResource
import qualified Parun.Types.Pair as Pair
import qualified Parun.Types.PayAny as PayAny
import qualified Parun.Types.PendingReplacementEffect as PendingReplacementEffect
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseGrant as PhaseGrant
import qualified Parun.Types.PhaseOut as PhaseOut
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlanarRollCause as PlanarRollCause
import qualified Parun.Types.Planeswalk as Planeswalk
import qualified Parun.Types.PlaneswalkCause as PlaneswalkCause
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounters as PlayerCounters
import qualified Parun.Types.PlayerCountersPart as PlayerCountersPart
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.PutCounterOfEachKind as PutCounterOfEachKind
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersFrom as PutCountersFrom
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.QualitiesHeld as QualitiesHeld
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.RemovePlayerCounters as RemovePlayerCounters
import qualified Parun.Types.Resolution as Resolution
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Runner as Runner
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SecretChoice as SecretChoice
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SlotStep as SlotStep
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeChoice as SubtypeChoice
import qualified Parun.Types.TakeExtraTurn as TakeExtraTurn
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TapCause as TapCause
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Throw as Throw
import qualified Parun.Types.Transform as Transform
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Untap as Untap
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone

-- CR 608.1: each spell named resolves, in the order they are named. An ability
-- does not, nor what has left the stack (CR 608.2b).
resolveSpell :: Runner.Runner -> Resolution.Resolution -> ObjectRef.ObjectRef -> Game.Type.Game ()
resolveSpell runner resolution ref = do
  gs <- State.get
  Foldable.for_ (Slots.objectRefObjects resolution gs ref) (Runner.resolveSpell runner)

counter :: Settle.Settle -> Resolution.Resolution -> Counter.Counter -> Game.Type.Game ()
counter settle resolution (Counter.MkCounter ref mSlot mSources mInstead) = do
  gs <- State.get
  let named = Slots.objectRefObjects resolution gs ref
      -- CR 113.7: read BEFORE the funnel runs, since CR 701.6a makes a
      -- countered ability cease.
      sourceOf = Map.fromList (Maybe.mapMaybe (\oid -> fmap ((,) oid) (Game.abilitySourceOf oid gs)) named)
  -- CR 701.6a: counter each named object through the single funnel, as ONE
  -- batch (CR 608.2f). The funnel is handed THIS effect's source and
  -- controller, which a trigger reads off the event: by the CR 117.5 scan the
  -- controller can no longer be asked for exactly.
  --
  -- "Exile it ... instead" is a self-replacement effect (CR 614.15), which
  -- CR 616.1a applies before any other, so it is folded into the destination
  -- and the funnel offers the rest the replaced move.
  --
  -- Decided per spell off the board BEFORE the funnel. A copy of a spell is
  -- redirected too (CR 707.10; cr-616-1a-dissipate-exiles-a-copy-*); a card
  -- saying "that card" excludes copies in its `only`.
  let context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      viewOf = Slots.effectViewOf resolution gs
      applies destination oid = maybe True (\only -> maybe False (\view -> Filter.matches context view only) (viewOf oid)) (CounterDestination.only destination)
      -- CR 401.2: the countering spell's controller is asked for the end, and
      -- only once the funnel has passed the can't-be-countered gates.
      destinationOf oid = case mInstead of
        Just destination | applies destination oid -> case CounterDestination.position destination of
          CounteredEnd.Stated position -> pure (CounterDestination.zone destination, position)
          CounteredEnd.CounteringPlayerChooses
            | CounterDestination.zone destination == Zone.Library -> do
                g <- State.get
                position <- Game.choose (Prompt.ChooseLibraryEnd (Decide.deciderFor (Resolution.controller resolution) g) (Resolution.controller resolution) oid 0)
                pure (Zone.Library, position)
            | otherwise -> pure (CounterDestination.zone destination, LibraryPosition.defaultValue)
        _ -> pure (Zone.Graveyard, LibraryPosition.defaultValue)
  moved <- Event.counterReturning settle destinationOf (Resolution.resolving resolution) (Resolution.source resolution) (Resolution.controller resolution) named
  let countered = fmap fst moved
  -- CR 701.6a's "countered this way" is what the funnel COUNTERED, never what
  -- the sweep named. Bound even at zero.
  --
  -- The same slot's OBJECTS are the countered stack ids, for a copy from last
  -- known information (CR 608.2h). Unbound when nothing was countered
  -- (data/scenarios/psychic-rebuttal-*).
  Foldable.for_ mSlot $ \slot -> do
    State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) slot (Natural.length countered))
    Monad.unless (Foldable.null countered) (State.modify' (Common.overHolderBindings (Resolution.resolving resolution) (Map.insertWith Binding.mergeBinding slot (Binding.toObjects (Seq.fromList countered)))))
  -- The cards the countering put into the destination, bound as a GROUP. Read
  -- off the board after the funnel, so a move a replacement sent elsewhere, or
  -- an entry CR 101.2 refused, binds nothing.
  Foldable.for_ mInstead $ \destination -> Foldable.for_ (CounterDestination.slot destination) $ \slot -> do
    after <- State.get
    let landed oid = fmap Object.zone (Game.lookupObject oid after) == Just (CounterDestination.zone destination)
        arrived = Foldable.concatMap (filter landed . Foldable.toList . snd) moved
    Monad.unless (Foldable.null arrived) (State.modify' (Common.bindObjectsSlot (Resolution.resolving resolution) slot (Seq.fromList arrived)))
  -- CR 113.7: the PERMANENTS whose abilities the funnel countered. Read off the
  -- board AFTER the funnel, so a source that has left the battlefield is not
  -- bound; no test observes that conjunct.
  Foldable.for_ mSources $ \slot -> do
    after <- State.get
    let permanents = Set.toList (Set.fromList (filter (\src -> Set.member src (GameState.battlefield after)) (Maybe.mapMaybe (\oid -> Map.lookup oid sourceOf) countered)))
    Monad.unless (Foldable.null permanents) (State.modify' (Common.bindObjectsSlot (Resolution.resolving resolution) slot (Seq.fromList permanents)))

putCounters :: Settle.Settle -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PutCounters.PutCounters -> Game.Type.Game ()
putCounters settle resolution chosen put@PutCounters.MkPutCounters {PutCounters.totalAtMost = totalAtMost, PutCounters.slot = mSlot, PutCounters.putter = mPutter} = do
  -- Every part's objects, amounts and kinds are settled before any counter
  -- lands (CR 608.2d, 608.2h), so a part reads nothing an earlier one placed.
  asked <- fmap Foldable.fold . Traversable.for (PutCounters.parts put) $ \(PutCountersPart.MkPutCountersPart kind alternatives quantity ref) -> do
    -- CR 608.2c: the set is swept as this instruction is reached. A CR 608.2d
    -- choice is asked through askingObjects, and a permanent refusing every
    -- kind is no option (data/scenarios/counter-restriction's "Ajani Fells the
    -- Godsire's counter").
    targets <- Common.askingObjects (Common.Possible State.get (\oid board -> Common.takesAnyOf board (kind : alternatives) oid)) Nothing resolution chosen ref
    gs <- State.get
    let viewOf = Slots.effectViewOf resolution gs
        context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
        -- Per recipient against the one pre-effect state (CR 608.2h), so a
        -- division's part (Quantity.Share) is each member's own. An unevaluable
        -- or zero amount places nothing on that recipient.
        amountFor target =
          let sharing = context {Filter.shares = Binding.sharesOf (Recipient.ToObject target) (Slots.slotBindings (Resolution.resolving resolution) gs)}
           in Monad.mfilter (> 0) (Quantity.evaluateFor viewOf sharing gs (Resolution.resolving resolution) (Resolution.source resolution) quantity)
        amounts = Maybe.mapMaybe (\target -> fmap ((,) target . Integer.toNaturalSaturating) (amountFor target)) targets
        offered = ListUtils.nubOrd (kind : alternatives)
    -- The controller's kind for each permanent, every one chosen before any
    -- counter lands (CR 608.2d). A kind the permanent can't have is no option
    -- (counter-restriction/cr-608-2d-assaultron-dominator-is-not-offered-the-counter-blightbeetle-forbids).
    Traversable.for amounts $ \(target, n) ->
      fmap (\picked -> ((target, Maybe.fromMaybe kind picked), n)) (Game.chooseAmong (\decider who -> Prompt.ChooseCounterKind decider who (CounterKindFor.PlacedOn target)) (Resolution.controller resolution) (filter (Event.takes gs target) offered))
  -- Parts putting one kind on one permanent are one placement of the sum
  -- (docs/decisions/a-dragon-chosen-for-two-colours-gets-its-counters-in-one-placement.md),
  -- and every kind on it is one event, so Hardened Scales adds one counter
  -- (CR 614.5;
  -- river-heralds-boon-on-one-merfolk-is-one-placement-under-hardened-scales).
  let summed = Map.fromListWith (Map.unionWith (+)) (fmap (\((target, placedKind), n) -> (target, Map.singleton placedKind n)) asked)
      placements = Maybe.mapMaybe (\target -> fmap ((,) target) (Map.lookup target summed)) (ListUtils.nubOrd (fmap (fst . fst) asked))
  -- ONE event group for every part's PLACEMENTS (CR 608.2f), so an EachBatch
  -- counter trigger fires once for the sweep (CR 603.2c). Only where something
  -- is placed, so an instruction placing no counters spends no group.
  --
  -- The cause is Event.resolvingCounterCause's, since the put may be
  -- CR 118.12's cost. A putter naming nobody, or several where no printing
  -- writes one, puts nothing.
  --
  -- One member's part of a loop's placement is put with every other's as the
  -- pass ends (Common.poolFor), and binds nothing.
  gs <- State.get
  mCause <- traverse (State.gets . Event.resolvingCounterCause) (maybe (Just (Resolution.controller resolution)) (Common.oneSeat resolution gs) mPutter)
  placed <- case (mCause, Scratch.loopPool (GameState.scratch gs)) of
    (Just cause, Just (LoopPool.Counters earlier)) ->
      [] <$ State.modify' (Common.setPool (Just (LoopPool.Counters (earlier <> Seq.fromList (fmap (fmap (Map.singleton cause)) placements)))))
    (Just cause, _)
      | not (Foldable.null placements) -> do
          landed <- Event.simultaneously (Event.putCountersTogether settle totalAtMost cause placements)
          pure (filter ((> 0) . snd) (zip (fmap fst placements) (fmap Foldable.sum landed)))
    _ -> pure []
  -- "Fully station": the station ability's own placement alone, by its
  -- controller (CR 702.184a).
  Monad.when (Station.isStation (Resolution.resolving resolution) gs) $ do
    after <- State.get
    Foldable.for_ (filter (Station.unlocked gs after . fst) placed) $ \(target, _) ->
      State.modify' (Event.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.FullyStation target Nothing Nothing [Resolution.controller resolution] Nothing)))
  -- The recipients the funnel settled at least one counter on, and beside them
  -- the counters it settled in all, a replacement's included (CR 614.16). On
  -- `resolving` alone, never the source, so a later activation that places
  -- nothing reads no stale total. Each recipient's own settled count rides as
  -- the slot's division, read as Quantity.Share
  -- (shambling-swarm-removes-the-counters-vorinclex-doubled).
  Foldable.for_ mSlot $ \slot ->
    Monad.unless (Foldable.null placed) . State.modify' . Common.overHolderBindings (Resolution.resolving resolution) . Map.insert slot $
      (Binding.toObjects (Seq.fromList (fmap fst placed)))
        { Binding.Type.amount = Just (toInteger (Foldable.sum (fmap snd placed))),
          Binding.Type.division = Just (Map.fromListWith (+) (fmap (Bifunctor.first Recipient.ToObject) placed))
        }

-- CR 608.2d: the chooser picks which of the objects the ref names get a part
-- and how much, each chosen one at least one, the whole amount handed out.
-- Swept as this instruction is reached (CR 608.2c). "Any number" includes none
-- (CR 107.1c), so one candidate is asked about too, unless one must be chosen
-- (Divide.fewest). Dividing nothing binds nothing.
divide :: Resolution.Resolution -> Divide.Divide -> Game.Type.Game ()
divide resolution (Divide.MkDivide quantity among chooser fewest slot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      candidates = ListUtils.nubOrd (Slots.objectRefObjects resolution gs among)
  case (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity, NonEmpty.nonEmpty candidates) of
    (Just n, Just offered) | n > 0 -> do
      asked <- Common.askedChooser resolution chooser
      Foldable.for_ asked $ \pid -> do
        let total = Integer.toNaturalSaturating n
            -- An uncountable fewest asks for none (CR 107.2).
            needed = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) fewest)
            fallback = Map.singleton (NonEmpty.head offered) total
        division <- case offered of
          _ :| [] | needed > 0 -> pure fallback
          _ -> do
            now <- State.get
            answer <- Game.choose (Prompt.ChooseDistribution (Decide.deciderFor pid now) pid (Resolution.source resolution) needed total offered)
            -- An answer that does not divide the total among offered objects
            -- takes the replay default. No test observes it.
            pure (if Common.distributes needed total offered answer then answer else fallback)
        let members = filter (\x -> Map.member x division) candidates
            binding = (Binding.toObjects (Seq.fromList members)) {Binding.Type.division = Just (Map.mapKeys Recipient.ToObject division)}
        Monad.unless (Foldable.null members) $
          State.modify' (Common.overHolderBindings (Resolution.resolving resolution) (Map.insert slot binding))
    _ -> pure ()

putCountersFrom :: Settle.Settle -> Resolution.Resolution -> PutCountersFrom.PutCountersFrom -> Game.Type.Game ()
putCountersFrom settle resolution (PutCountersFrom.MkPutCountersFrom fromSlot kind ref mPutter) = do
  gs <- State.get
  -- CR 122.8: a PUT and nothing else, so none of CR 122.5's impossibilities
  -- apply: the first object's counters ceased to exist as it changed zones
  -- (CR 122.2), and what is read is the tally.
  let viewOf = Slots.effectViewOf resolution gs
      targets = Slots.objectRefObjects resolution gs ref
      tally = Common.countersHad viewOf (Resolution.resolving resolution) (Resolution.legal resolution) gs fromSlot kind
  -- ONE event for the placements (CR 608.2f), spent only when something
  -- crosses. Put by the player `putter` names
  -- (bold-plagiarist-s-copied-counters-are-put-by-the-opponent).
  Monad.unless (Map.null tally) . Foldable.for_ (maybe (Just (Resolution.controller resolution)) (Common.oneSeat resolution gs) mPutter) $ \pid ->
    Event.simultaneously $
      Event.putCountersTogether settle Nothing (CounterCause.ByEffect pid) (fmap (\target -> (target, tally)) targets)

-- CR 122.6: one counter of each kind `among` names, on what `ref` names: the
-- kinds on its permanents, those its trigger event bound, or the keyword
-- counters of its objects' keywords
-- (docs/decisions/whether-kathrils-hexproof-counters-go-on-one-creature.md).
-- The kinds are read once, as the instruction is reached (CR 608.2h).
--
-- `ref` is asked once per kind, in ascending kind order, every choice made
-- before any counter lands (CR 608.2d). A permanent that can't take the kind is
-- no option
-- (kathril-aspect-warper-puts-a-counter-for-each-hexproof-variant-in-the-graveyard).
--
-- KindsPut.OneChosen asks for one of the kinds, unasked at one; the pick is a
-- counter to look at and not one to put, so a kind nothing can take is offered.
-- KindsPut.MayEach offers each permanent, kind by kind, that kind or an
-- alternative, whichever it can take, or none; a kind taken twice is one
-- placement of the sum
-- (docs/decisions/a-dragon-chosen-for-two-colours-gets-its-counters-in-one-placement.md;
-- contractual-safeguard-*, aven-courier-*, bribe-taker-*).
putCounterOfEachKind :: Settle.Settle -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PutCounterOfEachKind.PutCounterOfEachKind -> Game.Type.Game ()
putCounterOfEachKind settle resolution chosen (PutCounterOfEachKind.MkPutCounterOfEachKind among put onlyLacking ref mTally) = do
  gs <- State.get
  let present = Set.toAscList $ case among of
        CounterKindsFrom.KindsOn objects -> foldMap (Set.fromList . Common.objectKinds gs) (Slots.objectRefObjects resolution gs objects)
        CounterKindsFrom.KindsBound slot -> foldMap Map.keysSet (Binding.kindsOf slot (Slots.resolvingBindings (Resolution.resolving resolution) gs))
        CounterKindsFrom.KeywordsOn designator objects -> Set.fromList (fmap CounterKind.Keyword (Common.keywordsNamed designator gs (Slots.objectRefObjects resolution gs objects)))
      offeredFor kind = case put of
        KindsPut.Every -> [kind]
        KindsPut.MayEach alternatives -> ListUtils.nubOrd (kind : alternatives)
        KindsPut.OneChosen -> [kind]
      lacks kind target = not (onlyLacking && Foldable.elem kind (Common.objectKinds gs target))
      each kind target = case put of
        KindsPut.Every -> pure (Just (target, kind))
        KindsPut.MayEach _ ->
          fmap ((,) target)
            <$> Game.mayChooseAmong (\decider who -> Prompt.ChooseCounterOrNone decider who Nothing target) (Resolution.controller resolution) (filter (\offered -> Common.takesAnyOf gs [offered] target) (offeredFor kind))
        KindsPut.OneChosen -> pure (Just (target, kind))
  kinds <- case put of
    KindsPut.Every -> pure present
    KindsPut.MayEach _ -> pure present
    KindsPut.OneChosen -> Foldable.toList <$> Game.chooseAmong (\decider who -> Prompt.ChooseCounterKind decider who (CounterKindFor.CopiedBy (Resolution.source resolution))) (Resolution.controller resolution) present
  picks <- fmap Foldable.concat . Traversable.for kinds $ \kind -> do
    targets <- Common.askingObjects (Common.Possible State.get (\oid board -> Common.takesAnyOf board (offeredFor kind) oid)) (Just kind) resolution chosen ref
    Maybe.catMaybes <$> Traversable.for (filter (lacks kind) targets) (each kind)
  cause <- State.gets (Event.resolvingCounterCause (Resolution.controller resolution))
  landed <-
    if Foldable.null picks
      then pure []
      else
        Event.simultaneously . Event.putCountersTogether settle Nothing cause . Map.toList $
          Map.fromListWith (Map.unionWith (+)) (fmap (\(target, kind) -> (target, Map.singleton kind 1)) picks)
  -- What the funnel settled, a replacement's counters included (CR 614.16),
  -- bound at zero too: a later instruction sums several of these.
  Foldable.for_ mTally $ \tally -> State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) tally (Foldable.sum (fmap Foldable.sum landed)))

-- CR 201.4: the players the PlayerRef names each name a card, in APNAP order
-- (CR 101.4). The names are stamped on the SOURCE (CR 113.7), each under its
-- chooser, for a later clause of the same resolution to read, or bound at the
-- instruction's own slot, which leaves another ability's choice standing
-- (CR 607.2d; the xantcha-contains-multitudes-* scenarios).
--
-- Without an `among` slot the answer is not filtered HERE: the engine holds no
-- card reference to judge it against (CR 201.4).
-- Parun.Interpreter.policingCardNames does.
--
-- CR 607.2d: whether the names replace those the source already carries is the
-- instruction's (ChooseCardName.earlier): "the chosen name" is the last alone,
-- "a name chosen" any.
chooseCardName :: Resolution.Resolution -> ChooseCardName.ChooseCardName -> Game.Type.Game ()
chooseCardName resolution (ChooseCardName.MkChooseCardName ref printed among selection earlier likeness bound) = do
  gs <- State.get
  -- CR 202.1 / 202.3 / 608.2h: the likeness as a number or a cost, read off the
  -- one object it names. An object with no mana cost is like no card
  -- (docs/decisions/maelstrom-archangel-avatar-and-no-mana-cost.md), and where
  -- the reference holds no such card there is no name to choose (CR 609.3), so
  -- one is asked for only where there is.
  let alike likened = do
        view <- case Slots.objectRefObjects resolution gs (NameLikeness.objectOf likened) of
          [oid] -> Projection.viewWithLastKnownAnywhere gs oid
          _ -> Nothing
        case likened of
          NameLikeness.SameManaCost _ -> fmap Filter.Type.HasManaCost (Filter.manaCost view)
          NameLikeness.SameManaValue _ -> fmap (Filter.Type.Measures . Measures.MkMeasures Measure.ManaValue Comparison.Exactly . Operand.Literal) (Filter.manaValue view)
      apart = case earlier of
        EarlierChoices.Distinct -> fmap (Filter.Type.Not . Filter.Type.HasName) (Common.chosenNames resolution gs)
        EarlierChoices.Forgotten -> []
        EarlierChoices.Kept -> []
      restriction = case Maybe.maybeToList (alike =<< likeness) <> apart of
        [] -> printed
        others -> Filter.Type.And (printed : others)
  someLike <- case likeness of
    Nothing -> pure True
    Just likened
      | Maybe.isNothing (alike likened) -> pure False
      | otherwise -> not . Foldable.null <$> Game.ask (Prompt.ReferenceNames NameReading.Choosable restriction)
  -- CR 201.4a: a slot confines the offer to the names of its cards the
  -- restriction admits. Every face's name, each judged by that face alone off
  -- the printed card, since the rule reads Oracle text (CR 201.4b/d, 716.5): an
  -- Adventure's name is offered and a land back face is not
  -- (alhammarret-high-arbiter-*).
  confined <- Traversable.for among $ \slot -> do
    members <- Common.fromAmongMembers (Resolution.legal resolution) (Resolution.resolving resolution) (Resolution.legal resolution) slot
    g <- State.get
    let context = Slots.effectContext g resolution (Slots.slotBindings (Resolution.resolving resolution) g)
        nameable card = fmap Face.name (filter (\face -> Filter.matches context ((Projection.viewOfCard face) {Filter.doubleFaced = Card.isDoubleFaced card}) restriction) (NonEmpty.toList (Card.Type.faces card)))
    pure (Set.toList (Set.fromList (foldMap nameable (Maybe.mapMaybe (\x -> Game.cardOf x g) (Common.stillPresent g members)))))
  -- CR 101.4b: each chooser is told the names the choosers before them chose.
  -- No test observes it here.
  --
  -- At random, the name is drawn among the names a choice would offer, the
  -- confined list or every name of the Oracle card reference the restriction
  -- admits (CR 201.4b-f). That reference is the interpreter's registry
  -- (CR 108.1), so a card the host loads no file for is one randomness cannot
  -- name.
  --
  -- CR 800.4g: another player names a card for one who has left.
  let ask made named = Players.answering (Resolution.controller resolution) (Resolution.source resolution) named >>= maybe (pure made) (askSeat made)
      askSeat made chooser = do
        g <- State.get
        picked <- case (selection, confined) of
          (CardSelection.ByChoice, Nothing) -> fmap Just (Game.choose (Prompt.ChooseCardName (Decide.deciderFor chooser g) chooser (Resolution.source resolution) restriction made) >>= Game.lookUpChosenName)
          (CardSelection.ByChoice, Just names) -> Common.chooseNameAmong chooser (Resolution.source resolution) made names
          (CardSelection.AtRandom, _) -> do
            names <- maybe (Game.ask (Prompt.ReferenceNames NameReading.Choosable restriction)) pure confined
            drawn <- Game.drawAmong Prompt.RandomCard (ListUtils.nubOrd names)
            traverse Game.lookUpChosenName drawn
        pure (maybe made (\name -> made |> (chooser, name)) picked)
  picked <- fmap (Map.fromList . fmap (fmap Set.singleton) . Foldable.toList) (Foldable.foldlM ask Seq.empty (if someLike then Common.apnapDecidersOf ref resolution gs else []))
  -- CR 101.3: a reference naming NOBODY skips the write, since assigning the
  -- empty set would clear a name an earlier instruction chose.
  --
  -- A source that has LEFT its zone gets the names on its last known
  -- information instead (CR 608.2h), where Game.choiceWithLastKnown reads them
  -- back (data/scenarios/resolve's Conundrum Sphinx scenario).
  let record standing = case earlier of
        EarlierChoices.Forgotten -> picked
        EarlierChoices.Kept -> joined standing
        EarlierChoices.Distinct -> joined standing
      joined standing = Map.unionWith Set.union picked (Maybe.fromMaybe Map.empty standing)
      stamp write = State.modify' (Game.recordChoice Chosen.Names (Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) gs (Resolution.source resolution)) write (Resolution.source resolution))
  case bound of
    Just slot -> State.modify' (Common.bindOrDetach (Resolution.resolving resolution) slot (Binding.toNames (Foldable.fold picked)))
    Nothing -> do
      -- Nor is a name an earlier resolution chose read as this one's.
      Monad.unless someLike $ stamp (const Nothing)
      Monad.unless (Map.null picked) $ stamp (Just . record)
  Foldable.for_ (Map.toList picked) $ \(chooser, names) -> Event.announce chooser (Resolution.source resolution) (fmap AnnouncedChoice.MkName (Set.toList names))

-- CR 608.2d: written to the SOURCE under the acquisition its reader asks for
-- (CR 607.5), and read back by the next instruction's freeze
-- (Projection.freezeQuantities), so a later activation's choice rewrites the
-- field without reaching an effect already stored
-- (cr-608-2d-persecute-discards-the-cards-of-the-color-chosen-as-it-resolves).
--
-- A permanent's ability keeps the choice only where another of its abilities
-- refers to it (ChooseQuality.linked, CR 607.2d); otherwise
-- Common.endOwnChoices ends it with the resolution.
chooseQuality :: Resolution.Resolution -> ChooseQuality.ChooseQuality -> Game.Type.Game ()
chooseQuality resolution choice = do
  gs <- State.get
  let heldBy :: (Ord a) => QualitiesHeld.QualitiesHeld -> (Filter.View -> Set.Set a) -> Game.Type.Game (Set.Set a)
      heldBy held traits = do
        members <- Common.fromAmongMembers (Resolution.legal resolution) (Resolution.resolving resolution) (Resolution.legal resolution) (QualitiesHeld.slot held)
        let tally = Map.unionsWith (+) (fmap (Map.fromSet (const (1 :: Int)) . traits) (Maybe.mapMaybe (Slots.effectViewOf resolution gs) members))
        -- A tie is the chooser's to break
        -- (docs/decisions/who-breaks-a-tie-for-the-most-prevalent-creature-type.md).
        pure (Map.keysSet (if QualitiesHeld.share held == HeldShare.MostCommon then Map.filter (== Foldable.foldl' max 0 tally) tally else tally))
  -- CR 205.3m / 608.2h: a slot confines the offer to the family's subtypes its
  -- objects have, or to the colours they are or aren't (CR 105.2); where that
  -- leaves none there is nothing to choose (CR 609.3).
  confined <- case (ChooseQuality.among choice, ChooseQuality.quality choice) of
    (Just held, ChosenQuality.Subtype subtypes) -> do
      let offered subtype = Subtype.Engine.inFamily (SubtypeChoice.family subtypes) subtype && maybe True (Foldable.elem subtype) (SubtypeChoice.among subtypes)
      had <- heldBy held (Set.filter offered . Filter.subtypes)
      pure (fmap (\offers -> ChosenQuality.Subtype subtypes {SubtypeChoice.among = Just offers}) (NonEmpty.nonEmpty (Set.toList had)))
    (Just held, ChosenQuality.Colors range colorless among selection) -> do
      let listed = maybe (Set.fromList Color.five) (Set.fromList . NonEmpty.toList) among
      had <- heldBy held (Set.intersection listed . Filter.colors)
      let offered = if QualitiesHeld.share held == HeldShare.None then Set.difference listed had else had
          atMost = min (Natural.length offered)
          fitting = ChooseBetween.MkChooseBetween (atMost (ChooseBetween.least range)) (atMost (ChooseBetween.most range))
      pure (fmap (\offers -> ChosenQuality.Colors fitting colorless (Just offers) selection) (NonEmpty.nonEmpty (Set.toList offered)))
    (_, quality) -> pure (Just quality)
  let acquisition = Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) gs (Resolution.source resolution)
      seats ref = Common.apnapDecidersOf ref resolution gs
  Foldable.for_ confined $ \offer -> case (ChooseQuality.chooser choice, offer) of
    (QualityChooser.EachPlayer ref distinct, ChosenQuality.Word offered) -> Event.chooseWordEach (seats ref) (ChooseQuality.secret choice) distinct offered acquisition (Resolution.source resolution)
    (QualityChooser.EachPlayer ref _, quality@ChosenQuality.Subtype {}) -> Event.chooseSubtypeEach (seats ref) quality (Slots.resolvingAbilityName (Resolution.resolving resolution) gs) acquisition (Resolution.source resolution)
    (QualityChooser.EachPlayer ref ChoiceDistinct.MayRepeat, ChosenQuality.Number ChoiceOrdinal.First least most CardSelection.ByChoice ChoiceDistinct.MayRepeat)
      | ChooseQuality.secret choice -> Event.chooseNumberEach (seats ref) least most acquisition (Resolution.source resolution)
    -- Unprinted (ChooseQuality.chooser): each player choosing another quality.
    (QualityChooser.EachPlayer _ _, _) -> pure ()
    -- CR 608.2d: the one seat the reference names, or CR 800.4g's substitute.
    --
    -- Unprinted: a ref naming several seats, which askedChooser narrows to
    -- one the controller picks, or skips. Parun.EffectLintSpec's
    -- "a ChooseQuality chooser names one seat" keeps it out of card data.
    (QualityChooser.Player ref, quality) -> do
      asked <- Common.askedChooser resolution ref
      Foldable.for_ asked $ \chooser -> do
        chosen <- Event.chooseQuality quality chooser (Slots.resolvingAbilityName (Resolution.resolving resolution) gs) acquisition (Resolution.source resolution)
        Monad.unless (ChooseQuality.secret choice) (Event.announce chooser (Resolution.source resolution) chosen)
        Monad.when (ChooseQuality.secret choice) . Foldable.for_ chosen $ \secret ->
          Event.recordSecretChoice acquisition (SecretChoice.MkSecretChoice chooser (Resolution.source resolution) secret) (Event.secretsOffered quality acquisition (Resolution.source resolution) gs)

-- CR 400.11c: the resolving controller brings in cards they own (CR 109.5), bound
-- for a later clause where the payload names a slot.
fromOutsideTheGame :: Resolution.Resolution -> FromOutsideTheGame.FromOutsideTheGame Keyword.Keyword -> Game.Type.Game ()
fromOutsideTheGame resolution payload =
  Common.bindObjects (Resolution.resolving resolution) (FromOutsideTheGame.slot payload)
    =<< Event.bringInto payload (Resolution.source resolution) (Resolution.controller resolution)

-- CR 608.2n: "Exile Burning Wish". finishSpell's move afterwards finds nothing,
-- CR 400.7 having minted a fresh incarnation in exile.
--
-- The faceOf gate makes an ability inert here: exiling CR 405.1's ability
-- object would take it off the stack in the middle of its own resolution.
exileThisSpell :: Settle.Settle -> ObjectId.ObjectId -> Game.Type.Game ()
exileThisSpell settle resolving = do
  gs <- State.get
  Monad.when (Maybe.isJust (Game.faceOf resolving gs)) (Event.changeZone settle resolving Zone.Exile)

-- CR 122: PutCounters' mirror, deliberately NOT through a CR 614.16 gate, which
-- is about placing. One instruction, one event group (CR 608.2f).
removeCounters :: Resolution.Resolution -> RemoveCounters.RemoveCounters -> Game.Type.Game ()
removeCounters resolution (RemoveCounters.MkRemoveCounters kind quantity ref mTally) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      targets = Slots.objectRefObjects resolution gs ref
      -- Per recipient, as in putCounters: Shambling Swarm's delayed removal
      -- reads what its placement settled on each creature.
      amountFor target =
        let sharing = context {Filter.shares = Binding.sharesOf (Recipient.ToObject target) (Slots.slotBindings (Resolution.resolving resolution) gs)}
         in fmap Integer.toNaturalSaturating (Quantity.evaluateFor viewOf sharing gs (Resolution.resolving resolution) (Resolution.source resolution) quantity)
      asked = Maybe.mapMaybe (\target -> fmap ((,) target) (amountFor target)) targets
      -- What the card's "that much" reads is the number that ACTUALLY came off,
      -- so it is measured against what was there: Event.removeCounters
      -- saturates. Read BEFORE the removal.
      present target = Map.findWithDefault 0 kind (CounterRestriction.removable gs target)
      removing = filter ((> 0) . snd) asked
  Monad.unless (Foldable.null removing) (Event.simultaneously (Foldable.for_ removing (\(target, n) -> Event.removeCounters (Just (Resolution.controller resolution)) target kind n)))
  -- Bound even where nothing came off, since "that much" is then 0. Unbound for
  -- an unevaluable quantity.
  let evaluable = if Foldable.null targets then Maybe.isJust (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity) else not (Foldable.null asked)
  Monad.when evaluable . Foldable.for_ mTally $ \tally ->
    State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) tally (Foldable.sum (fmap (\(target, n) -> min n (present target)) asked)))

removeCountersAmong :: Resolution.Resolution -> RemoveCountersAmong.RemoveCountersAmong -> Game.Type.Game ()
removeCountersAmong resolution (RemoveCountersAmong.MkRemoveCountersAmong count fromRef which mTally removers) = do
  -- CR 608.2d: the resolving controller divides the removal among the
  -- permanents the ObjectRef names. An answer that does not add up takes the
  -- least the card allows.
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      permanents = Slots.objectRefObjects resolution gs fromRef
      decider = Decide.deciderFor (Resolution.controller resolution) gs
      asked quantity = case Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity of
        Just n | n > 0 -> Integer.toNaturalSaturating n
        _ -> 0
  removed <- case which of
    _ | Just ref <- removers -> removeByEach resolution gs asked count which permanents (Common.apnapPlayersOf ref resolution gs)
    WhichCounters.OfKind kind -> do
      let offered = Common.carrying gs kind permanents
      division <- case count of
        RemovalCount.Exactly quantity
          -- CR 609.3 where fewer are there than the card names; elided where
          -- the division is the only one.
          | Foldable.sum offered <= asked quantity || Map.size offered == 1 -> pure (Cost.fillInOrder (asked quantity) offered)
          | otherwise -> do
              answer <- Game.choose (Prompt.ChooseCounterRemovalAmong decider (Resolution.controller resolution) (Resolution.source resolution) (asked quantity) offered)
              pure (if Cost.dividesRemoval (asked quantity) offered answer then answer else Cost.fillInOrder (asked quantity) offered)
        RemovalCount.UpTo quantity
          | asked quantity == 0 || Map.null offered -> pure Map.empty
          | otherwise -> do
              answer <- Game.choose (Prompt.ChooseCounterRemovalUpTo decider (Resolution.controller resolution) (Resolution.source resolution) (asked quantity) offered)
              pure (if Foldable.sum answer <= asked quantity && Cost.withinOffer offered answer then answer else Map.empty)
        RemovalCount.AnyNumber
          | Map.null offered -> pure Map.empty
          | otherwise -> do
              answer <- Game.choose (Prompt.ChooseCounterRemovalAtLeast decider (Resolution.controller resolution) (Resolution.source resolution) 0 offered)
              pure (if Cost.withinOffer offered answer then answer else Map.empty)
        RemovalCount.All -> pure offered
      Foldable.for_ (Map.toList (Map.filter (> 0) division)) (\(permanent, taken) -> Event.removeCounters (Just (Resolution.controller resolution)) permanent kind taken)
      pure (Foldable.sum division)
    -- CR 122.1: with no kind named, the division is by kind as well: at an
    -- exact count, at a floor of zero for "any number", under a ceiling for "up
    -- to", and "all" with nothing to divide.
    WhichCounters.OfAnyKind -> do
      let offered = Common.removableAmong gs which permanents
          -- CR 122.1: a player the slot names carries counters too.
          carried = Common.removableFromPlayers gs (Resolution.legal resolution) which fromRef
          -- An answer that does not add up takes the default division: none
          -- under a ceiling or a floor of zero.
          divideMixed spread owed = do
            division <- case Cost.onlyMixedDivision spread owed offered of
              Just only -> pure only
              Nothing -> do
                answer <- Game.choose (Prompt.ChooseMixedCounterRemoval decider (Resolution.controller resolution) (Resolution.source resolution) spread owed offered Seq.empty)
                pure (if Cost.dividesMixedRemoval spread owed offered answer then answer else Cost.fillMixedInOrder spread owed offered)
            let flat = Cost.flattenMixed division
            Foldable.for_ (Map.toList flat) (\((permanent, kind), taken) -> Event.removeCounters (Just (Resolution.controller resolution)) permanent kind taken)
            pure (Foldable.sum flat)
          takeFromPlayers division = Foldable.foldlM (\total ((pid, kind), taken) -> (total +) <$> State.state (Event.removePlayerCounters (Resolution.controller resolution) kind pid taken)) 0 (Map.toList (Cost.flattenMixed division))
          dividePlayers spread owed = do
            division <- case Cost.onlyMixedDivision spread owed carried of
              Just only -> pure only
              Nothing -> do
                answer <- Game.choose (Prompt.ChoosePlayerCounterRemoval decider (Resolution.controller resolution) (Resolution.source resolution) spread owed carried)
                pure (if Cost.dividesMixedRemoval spread owed carried answer then answer else Cost.fillMixedInOrder spread owed carried)
            takeFromPlayers division
          -- Unprinted: one division across a permanent and a player a slot
          -- names at once; the permanents' share is divided first and the
          -- players' out of what is left.
          divideAll spread owed = do
            fromPermanents <- if Map.null offered then pure 0 else divideMixed spread owed
            let left = case spread of
                  CounterSpread.FromAmongAtLeast -> owed
                  _ -> owed - min owed fromPermanents
            fromPlayers <- if Map.null carried then pure 0 else dividePlayers spread left
            pure (fromPermanents + fromPlayers)
      case count of
        RemovalCount.AnyNumber -> divideAll CounterSpread.FromAmongAtLeast 0
        RemovalCount.UpTo quantity -> divideAll CounterSpread.FromAmongAtMost (asked quantity)
        RemovalCount.All -> do
          Foldable.for_ (Map.toList offered) (\(permanent, kinds) -> Foldable.for_ (Map.toList kinds) (uncurry (Event.removeCounters (Just (Resolution.controller resolution)) permanent)))
          fromPlayers <- takeFromPlayers carried
          pure (Foldable.sum (fmap Foldable.sum offered) + fromPlayers)
        RemovalCount.Exactly quantity -> divideAll CounterSpread.FromAmong (asked quantity)
  -- Bound even where nothing came off.
  Foldable.for_ mTally $ \tally -> State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) tally removed)

-- CR 101.4: each of these players in turn divides a removal of that many among
-- the permanents they control, knowing what was chosen before, and then every
-- counter chosen comes off at once (Largepox's ruling, 2019-11-12). Answers how
-- many did.
removeByEach :: Resolution.Resolution -> GameState.GameState -> (Quantity.Type.Quantity -> Natural.Type.Natural) -> RemovalCount.RemovalCount -> WhichCounters.WhichCounters Keyword.Keyword -> [ObjectId.ObjectId] -> [PlayerId.PlayerId] -> Game.Type.Game Natural.Type.Natural
removeByEach resolution gs asked count which permanents players = do
  let pickFor made pid = do
        let offered = Common.removableAmong gs which (filter (\oid -> Projection.controllerOf oid gs == Just pid) permanents)
            splitBy spread owed = case Cost.onlyMixedDivision spread owed offered of
              Just only -> pure only
              Nothing -> do
                answer <- Game.choose (Prompt.ChooseMixedCounterRemoval (Decide.deciderFor pid gs) pid (Resolution.source resolution) spread owed offered made)
                pure (if Cost.dividesMixedRemoval spread owed offered answer then answer else Cost.fillMixedInOrder spread owed offered)
        picked <- case count of
          RemovalCount.Exactly quantity -> splitBy CounterSpread.FromAmong (min (asked quantity) (Foldable.sum (fmap Foldable.sum offered)))
          RemovalCount.UpTo quantity -> splitBy CounterSpread.FromAmongAtMost (asked quantity)
          RemovalCount.AnyNumber -> splitBy CounterSpread.FromAmongAtLeast 0
          RemovalCount.All -> pure offered
        pure (made |> (pid, picked))
  chosen <- Foldable.foldlM pickFor Seq.empty players
  let taken = fmap (fmap Cost.flattenMixed) chosen
  Event.simultaneously (Foldable.for_ taken (\(pid, flat) -> Foldable.for_ (Map.toList flat) (\((permanent, kind), n) -> Event.removeCounters (Just pid) permanent kind n)))
  pure (Foldable.sum (fmap (Foldable.sum . snd) taken))

moveCounters :: Settle.Settle -> Resolution.Resolution -> MoveCounters.MoveCounters -> Game.Type.Game ()
moveCounters settle resolution (MoveCounters.MkMoveCounters fromRef kinds mSlot becoming toRef) = do
  -- CR 122.5: move counters off each permanent `from` names onto those `to`
  -- names. ATOMIC, so every impossibility the rule names is checked BEFORE
  -- either half runs; this is not a RemoveCounters followed by a PutCounters.
  --
  -- The third impossibility is a PROHIBITION (Parun.Engine.CounterRestriction),
  -- not a CR 614.16 row, and is asked PER KIND: a refused kind stays where it
  -- is and every other kind still crosses.
  --
  -- The halves go through Event.removeCounters and Event.putCountersTogether,
  -- so both crossings are recorded (CR 122.7), and batch DIFFERENTLY: one
  -- removal per kind PER FIRST OBJECT, one placement PER DESTINATION
  -- (CR 608.2f).
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      recipients = Slots.objectRefObjects resolution gs toRef
      -- Zero for CR 107.2's undeterminable count and CR 107.1b's negative one
      -- alike.
      askedFor quantity = case Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity of
        Just n | n > 0 -> Integer.toNaturalSaturating n
        _ -> 0
      -- CR 122.5's pair, performed once per object the FIRST side names, the
      -- rule's four impossibilities asked afresh for each.
      movePair to from = case from of
        _
          -- "This may occur if the first and second objects are the same object".
          | Common.movablePair gs from to ->
              -- "... or if either object is no longer in the correct zone": the
              -- battlefield, every producer in data/cards/ naming permanents on
              -- both sides. The read also catches a phased-out `from`, which is
              -- off GameState.battlefield still bearing its counters
              -- (CR 702.26d; data/scenarios/move-counter's CR 702.26b
              -- scenario).
              --
              -- `onFrom` leaves out a kind that can't be removed (CR 101.2;
              -- Fear of Sleep Paralysis's ruling of 2024-09-20) and one the
              -- destination refuses.
              let onFrom = Common.movableCounters gs from to becoming
                  -- CR 609.3 for a count larger than the object has. The clamp
                  -- is load-bearing: Event.removeCounters saturates where the
                  -- placement does not, so an unclamped pair would place more
                  -- counters than it took off (data/scenarios/move-counter's
                  -- "an answer asking for more counters"). It also subsumes
                  -- CR 122.5's second impossibility, a kind the first object
                  -- does not have.
                  --
                  -- The REMOVAL half alone: the placement half happens once for
                  -- the whole instruction, below the sweep (CR 608.2f), as one
                  -- CR 614.16 opportunity and one CR 122.7 arrival.
                  move kind asked =
                    let taken = min asked (Map.findWithDefault 0 kind onFrom)
                     in if taken == 0
                          then pure Map.empty
                          else do
                            landing <- landed kind taken
                            Event.removeCounters (Just (Resolution.controller resolution)) from kind taken
                            pure landing
                  -- What they land as, one at a time where that is a choice
                  -- (CR 608.2d).
                  landed kind taken = case Common.landingKinds gs to becoming kind of
                    [only] -> pure (Map.singleton only taken)
                    landings -> do
                      picks <- traverse (Game.chooseAmong (\decider who -> Prompt.ChooseCounterKind decider who (CounterKindFor.PlacedOn to)) (Resolution.controller resolution)) (List.genericReplicate taken landings)
                      pure (Map.fromListWith (+) (fmap (\landing -> (landing, 1)) (Maybe.catMaybes picks)))
               in case kinds of
                    MovedKinds.Every -> fmap (Map.unionsWith (+)) (traverse (uncurry move) (Map.toList onFrom))
                    MovedKinds.Named wanted quantity -> move wanted (askedFor quantity)
                    -- The whole tally THIS first object bears, not a number the
                    -- sentence evaluates once.
                    MovedKinds.EveryOfKind wanted -> move wanted (Map.findWithDefault 0 wanted onFrom)
                    -- The whole count comes out of the ONE kind picked; the
                    -- sweep behind that is Parun.Types.MovedKinds' haddock.
                    MovedKinds.Chosen quantity ->
                      -- A count of zero ASKS nothing. No test observes this
                      -- guard.
                      let asked = askedFor quantity
                       in if asked == 0
                            then pure Map.empty
                            else do
                              picked <- Game.chooseAmong (\decider who -> Prompt.ChooseCounterKind decider who (CounterKindFor.MovedBetween from to)) (Resolution.controller resolution) (Map.keys onFrom)
                              maybe (pure Map.empty) (\x -> move x asked) picked
                    -- An object with no movable kind asks nothing. Everywhere
                    -- else the prompt IS raised, a lone counter included,
                    -- because "any number" includes none.
                    MovedKinds.AnyNumber ->
                      if Map.null onFrom
                        then pure Map.empty
                        else do
                          answer <- Game.choose (Prompt.ChooseMovedCounters (Decide.deciderFor (Resolution.controller resolution) gs) (Resolution.controller resolution) from to onFrom)
                          -- FILTERED, NOT TRUSTED, in `move`: a kind missing
                          -- from `onFrom` answers zero, and a count above what
                          -- the object holds is clamped.
                          fmap (Map.unionsWith (+)) (traverse (uncurry move) (Map.toList answer))
                    -- AnyNumber's question with the empty answer struck out, on
                    -- its own prompt, because an answerer that cannot see the
                    -- floor cannot answer within it.
                    MovedKinds.AtLeastOne ->
                      if Map.null onFrom
                        then pure Map.empty
                        else do
                          answer <- Game.choose (Prompt.ChooseMovedCountersAtLeastOne (Decide.deciderFor (Resolution.controller resolution) gs) (Resolution.controller resolution) from to onFrom)
                          -- FILTERED, NOT TRUSTED. Clamped here rather than
                          -- left to `move`, because the floor has to be read
                          -- off the answer AS FILTERED. An answer that then
                          -- moves nothing is repaired to one counter of the
                          -- first kind offered.
                          let clamped = Map.filter (> 0) (Map.intersectionWith min answer onFrom)
                              floored =
                                if Map.null clamped
                                  then foldMap (\(kind, _) -> Map.singleton kind 1) (Map.lookupMin onFrom)
                                  else clamped
                          fmap (Map.unionsWith (+)) (traverse (uncurry move) (Map.toList floored))
                    -- AnyNumber's prompt over the ONE kind the card named.
                    MovedKinds.AnyNumberOfKind wanted ->
                      case Map.lookup wanted onFrom of
                        Nothing -> pure Map.empty
                        Just available -> do
                          answer <- Game.choose (Prompt.ChooseMovedCounters (Decide.deciderFor (Resolution.controller resolution) gs) (Resolution.controller resolution) from to (Map.singleton wanted available))
                          move wanted (Map.findWithDefault 0 wanted answer)
                    -- One counter of every kind the FIRST object has that the
                    -- SECOND does not.
                    --
                    -- `onTo` is read from the SAME pre-move snapshot as
                    -- `onFrom`. Kinds the destination holds at zero count as
                    -- absent, Object.counters keeping a key whose counters have
                    -- all been removed.
                    MovedKinds.EachAbsentKind ->
                      let onTo = Map.filter (> 0) (Projection.countersOn to gs)
                          absent = Map.keys (Map.withoutKeys onFrom (Map.keysSet onTo))
                       in fmap (Map.unionsWith (+)) (traverse (\x -> move x 1) absent)
                    -- The prompt is raised for a SINGLE candidate too, since
                    -- "up to one" includes none.
                    MovedKinds.UpToOneChosen ->
                      -- FILTERED, NOT TRUSTED: an answer naming a kind not on
                      -- the object is read as declining.
                      Game.mayChooseAmong (\decider who -> Prompt.ChooseCounterOrNone decider who (Just from) to) (Resolution.controller resolution) (Map.keys onFrom)
                        >>= maybe (pure Map.empty) (\x -> move x 1)
        -- THIS pair moves nothing and the others in the sweep are untouched,
        -- CR 122.5 being all-or-nothing about one pair.
        _ -> pure Map.empty
      -- movePair's sibling for a destination naming a GROUP. CR 122.5's four
      -- impossibilities are asked afresh for each recipient.
      --
      -- WHERE each counter goes is the player's, and the prompt's MoveSpread
      -- states the total the answer must reach. Where the card settles the
      -- batch every counter must land, since CR 122.5 forbids removing a
      -- counter that has nowhere to go.
      --
      -- Unprinted: a group destination under MovedKinds.EachAbsentKind, which
      -- moves nothing here. Parun.EffectLintSpec's "no card moves counters
      -- onto a group under a kinds arm the distribution cannot ask" keeps it
      -- out of card data.
      distributePair candidates fromOne =
        -- CR 122.5's first and fourth impossibilities, per recipient.
        let others = NonEmpty.filter (\to -> to /= fromOne && Set.member to (GameState.battlefield gs)) candidates
            -- CR 122.5's third impossibility, one pair at a time.
            takes kind to = not (CounterRestriction.prohibited CounterAct.Put to kind gs)
         in if not (Set.member fromOne (GameState.battlefield gs))
              then pure Map.empty
              else case others of
                [] -> pure Map.empty
                firstTo : moreTo ->
                  -- A kind is appropriate here if SOME recipient can take it;
                  -- which one may is asked again as the answer is filtered
                  -- below.
                  let onFrom =
                        Map.filterWithKey
                          (\kind _ -> Foldable.any (takes kind) others)
                          (CounterRestriction.removable gs fromOne)
                      ofKind wanted = Map.restrictKeys onFrom (Set.singleton wanted)
                      question = case kinds of
                        -- Unprinted: a move onto a group that changes the kind
                        -- (Parun.Types.MoveCounters).
                        _ | Maybe.isJust becoming -> Nothing
                        MovedKinds.AnyNumber -> Just (MoveSpread.AnyNumber, onFrom)
                        MovedKinds.AnyNumberOfKind wanted -> Just (MoveSpread.AnyNumber, ofKind wanted)
                        MovedKinds.AtLeastOne -> Just (MoveSpread.AtLeastOne, onFrom)
                        -- The batch the card settles, clamped to what is there
                        -- (CR 609.3).
                        MovedKinds.Every -> Just (MoveSpread.Exactly, onFrom)
                        MovedKinds.EveryOfKind wanted -> Just (MoveSpread.Exactly, ofKind wanted)
                        MovedKinds.Named wanted quantity -> Just (MoveSpread.Exactly, Map.filter (> 0) (fmap (min (askedFor quantity)) (ofKind wanted)))
                        -- A lone kind leaves only the recipients to ask, so the
                        -- batch is settled; a count of zero asks nothing.
                        MovedKinds.Chosen quantity -> case Map.toList onFrom of
                          [(kind, held)] -> Just (MoveSpread.Exactly, Map.filter (> 0) (Map.singleton kind (min (askedFor quantity) held)))
                          _
                            | askedFor quantity == 0 -> Nothing
                            | otherwise -> Just (MoveSpread.OneKind (askedFor quantity), onFrom)
                        MovedKinds.UpToOneChosen -> Just (MoveSpread.UpToOne, onFrom)
                        MovedKinds.EachAbsentKind -> Nothing
                      -- Places `owed` counters of each kind on the first
                      -- recipient that takes that kind; one exists for every
                      -- kind `onFrom` kept.
                      topUp owed acc =
                        Map.foldrWithKey
                          ( \kind n placed -> case filter (takes kind) others of
                              to : _ | n > 0 -> Map.insertWith (Map.unionWith (+)) to (Map.singleton kind n) placed
                              _ -> placed
                          )
                          acc
                          owed
                      -- Every offered kind that one recipient alone can take: a
                      -- settled batch then has one legal distribution.
                      --
                      -- No test observes the `takes` reads here and in `topUp`:
                      -- no prohibition in the pool refuses a kind on one
                      -- recipient alone.
                      forced offered = Foldable.all (\kind -> Foldable.length (filter (takes kind) others) == 1) (Map.keys offered)
                      -- The first `n` counters of an allocation, in a fixed
                      -- order so a transcript is deterministic.
                      capAt n allocation =
                        let keep (left, acc) to =
                              let (left', kept) = Map.mapAccum (\held wanted -> let taken = min held wanted in (held - taken, taken)) left (Map.findWithDefault Map.empty to allocation)
                                  kept' = Map.filter (> 0) kept
                               in (left', if Map.null kept' then acc else Map.insert to kept' acc)
                         in snd (Foldable.foldl' keep (n, Map.empty) others)
                   in case question of
                        Nothing -> pure Map.empty
                        Just (spread, offered)
                          | Map.null offered -> pure Map.empty
                          | otherwise -> do
                              -- Nothing is asked of a settled batch whose every
                              -- counter has one place to land.
                              allocated <-
                                if spread == MoveSpread.Exactly && forced offered
                                  then pure (topUp offered Map.empty)
                                  else do
                                    answer <- Game.choose (Prompt.ChooseDistributedMovedCounters (Decide.deciderFor (Resolution.controller resolution) gs) (Resolution.controller resolution) fromOne spread offered (firstTo :| moreTo))
                                    -- FILTERED, NOT TRUSTED: an object or kind
                                    -- not offered, or a kind the recipient
                                    -- refuses, is dropped, and the tallies are
                                    -- clamped to what the first object holds
                                    -- (CR 609.3), in offered order so a
                                    -- transcript is deterministic.
                                    let step (remaining, acc) to =
                                          let wanted = Map.restrictKeys (Map.findWithDefault Map.empty to answer) (Map.keysSet offered)
                                              granted = Map.filter (> 0) (Map.mapMaybeWithKey (\kind n -> if takes kind to then Just (min n (Map.findWithDefault 0 kind remaining)) else Nothing) wanted)
                                           in (Map.differenceWith (\held n -> Just (held - n)) remaining granted, if Map.null granted then acc else Map.insert to granted acc)
                                        (unplaced, filtered) = Foldable.foldl' step (offered, Map.empty) others
                                    -- An answer outside the spread is then
                                    -- REPAIRED: a floor answered with nothing
                                    -- takes one counter of the first kind
                                    -- offered; a settled batch places what the
                                    -- answer left over; one kind keeps the
                                    -- lowest kind answered (else the first
                                    -- offered), capped and topped up to its
                                    -- count; and "up to one" keeps the first
                                    -- counter answered.
                                    pure $ case spread of
                                      MoveSpread.AnyNumber -> filtered
                                      MoveSpread.AtLeastOne
                                        | Map.null filtered -> topUp (foldMap (\(kind, _) -> Map.singleton kind 1) (Map.lookupMin offered)) Map.empty
                                        | otherwise -> filtered
                                      MoveSpread.Exactly -> topUp (Map.filter (> 0) unplaced) filtered
                                      MoveSpread.OneKind n ->
                                        case Foldable.asum [Map.lookupMin (Map.unionsWith (+) (Map.elems filtered)), Map.lookupMin offered] of
                                          Nothing -> Map.empty
                                          Just (kind, _) ->
                                            let owed = min n (Map.findWithDefault 0 kind offered)
                                                kept = capAt owed (Map.filter (not . Map.null) (fmap (\x -> Map.restrictKeys x (Set.singleton kind)) filtered))
                                             in topUp (Map.singleton kind (owed - Foldable.sum (fmap Foldable.sum kept))) kept
                                      MoveSpread.UpToOne -> capAt 1 filtered
                              -- The REMOVAL half, once per kind for this first
                              -- object however many recipients share it. The
                              -- placements are below the sweep.
                              Foldable.for_ (Map.toList (Map.unionsWith (+) (Map.elems allocated))) $ \(kind, n) ->
                                Monad.when (n > 0) (Event.removeCounters (Just (Resolution.controller resolution)) fromOne kind n)
                              pure allocated
  -- CR 608.2c / 608.2h: every read inside movePair takes this one pre-sweep
  -- snapshot; no sibling pair can move what it asks about, nothing being placed
  -- until the sweep ends.
  let froms = Slots.objectRefObjects resolution gs fromRef
  -- CR 608.2f, and why the placement is not inside movePair: one written
  -- instruction puts ONE batch onto the destination however many first objects
  -- it took them off. Observable, since CR 614.16 replaces per placement and
  -- CR 122.7 sees each arrival
  -- (data/scenarios/move-counter/cr-608-2f-the-whole-sweep-arrives-as-one-placement-per-kind-not-one-per-giver.json).
  --
  -- ANSWERS how many counters made the whole journey: a row that GREW the
  -- placement (CR 614.16) added counters that never came off a first object, so
  -- the minimum of the two halves. SUMMED, since "moved this way" counts
  -- counters and not kinds.
  --
  -- The cause is Event.resolvingCounterCause's, since the move may be
  -- CR 118.12's cost, and CR 122.5's move is a put.
  cause <- State.gets (Event.resolvingCounterCause (Resolution.controller resolution))
  let place batches = fmap (Foldable.sum . fmap Foldable.sum . zipWith (Map.intersectionWith min) (fmap snd batches)) (Event.putCountersTogether settle Nothing cause batches)
  -- One written instruction is one CR 608.2f action, whatever the kinds that
  -- cross, so the whole move is one bracket
  -- (cr-122-5-every-kind-moved-arrives-in-one-event).
  moved <- Event.simultaneously $ case recipients of
    [to] -> do
      taken <- fmap (Map.unionsWith (+)) (traverse (movePair to) froms)
      place [(to, taken)]
    firstTo : secondTo : moreTo -> do
      allocated <- fmap (Map.unionsWith (Map.unionWith (+))) (traverse (distributePair (firstTo :| (secondTo : moreTo))) froms)
      place (Map.toList allocated)
    -- The slot below is still bound, to zero.
    [] -> pure 0
  -- Bound even when nothing moved: an unbound slot would leave a later gate
  -- unevaluable.
  Foldable.for_ mSlot $ \slot -> State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) slot moved)

-- CR 701.34a: "any number" is why a lone candidate is still asked about.
--
-- Candidates and kinds are read BEFORE the prompt and before any counter lands
-- (CR 608.2h), so a CR 614 replacement cannot widen the kinds. The roster is
-- Game.stillPlaying, not the keys of GameState.players, whose departed seats
-- keep counters CR 800.4a does not remove.
--
-- A slot is the targeted form instead: its targets that CR 608.2b left
-- standing, read once. Not CR 701.34a's keyword action, so no WouldPerform and
-- no "whenever you proliferate" event (dathon-his-heart-open-*,
-- animation-module-*, clockspinning-*).
--
-- AnotherCounter.Proliferated binds the permanents any of those proliferates
-- put a counter on, once each, and nothing where none did
-- (ripples-of-potential-*).
proliferate :: Settle.Settle -> Resolution.Resolution -> Maybe AnotherCounter.AnotherCounter -> Game.Type.Game ()
proliferate settle resolution targeted =
  let inSlot slot =
        let recipients = Set.toList (Map.findWithDefault Set.empty slot (Resolution.legal resolution))
         in ( Maybe.mapMaybe Recipient.objectOf recipients,
              do
                Recipient.ToPlayer pid <- recipients
                pure pid
            )
      chosen = Common.proliferate settle (Resolution.source resolution) (Resolution.controller resolution)
   in case targeted of
        Nothing -> Monad.void chosen
        Just (AnotherCounter.Proliferated slot) -> do
          given <- chosen
          Monad.unless (Foldable.null given) (State.modify' (Common.bindObjectsSlot (Resolution.resolving resolution) slot (Seq.fromList given)))
        Just (AnotherCounter.EachKind (SlotStep.MkSlotStep slot step)) -> do
          gs <- State.get
          let (permanents, players) = inSlot slot
          case step of
            KindStep.Another -> Monad.void (Common.giveAnotherOfEachKind settle (Resolution.source resolution) (Resolution.controller resolution) gs permanents players)
            -- Unprinted: a player in an AnotherOrRemoveOne slot gets nothing, no
            -- printing offering a player's counters that choice; Parun.CardSpec's
            -- cardKindChoiceReachesPlayer keeps it out of card data.
            KindStep.AnotherOrRemoveOne ->
              -- CR 608.2h: read before any counter moves.
              anotherOrRemoveOne settle (Resolution.source resolution) (Resolution.controller resolution) gs (fmap (\oid -> (oid, Common.objectKinds gs oid)) permanents)
        Just (AnotherCounter.ChosenKind (SlotStep.MkSlotStep slot step)) -> do
          gs <- State.get
          let (permanents, players) = inSlot slot
          -- CR 608.2h: every kind is read before any counter moves.
          picks <- Traversable.for permanents $ \oid ->
            fmap ((,) oid) (Game.chooseAmong (\decider who -> Prompt.ChooseCounterKind decider who (CounterKindFor.AnotherOn oid)) (Resolution.controller resolution) (Common.objectKinds gs oid))
          playerPicks <- Traversable.for players $ \pid ->
            fmap ((,) pid) (Game.chooseAmong (\decider who -> Prompt.ChooseCounterKind decider who (CounterKindFor.AnotherOnPlayer pid)) (Resolution.controller resolution) (Common.playerKinds gs pid))
          case step of
            -- CR 122.6: through the funnels, in one CR 608.2f bracket.
            KindStep.Another -> Event.simultaneously $ do
              Monad.void (Event.putCountersTogether settle Nothing (CounterCause.ByEffect (Resolution.controller resolution)) (Maybe.mapMaybe (\(oid, picked) -> fmap (\kind -> (oid, Map.singleton kind 1)) picked) picks))
              Event.putPlayerCounters
                ( do
                    (pid, Just kind) <- playerPicks
                    pure (pid, Map.singleton (CounterCause.ByEffect (Resolution.controller resolution)) (Map.singleton kind 1))
                )
            -- Clockspinning's: the one kind chosen above is the one kind offered
            -- (CR 608.2d). Unprinted: a player's pick gets nothing, as in
            -- EachKind's arm; cardKindChoiceReachesPlayer fences it.
            KindStep.AnotherOrRemoveOne ->
              anotherOrRemoveOne settle (Resolution.source resolution) (Resolution.controller resolution) gs (fmap (Bifunctor.second Foldable.toList) picks)

-- Which of the offered kinds lose one is asked once, before either half runs
-- (CR 608.2d); the kinds it leaves get another. An answer outside the offer
-- removes nothing. A kind that can't be removed is not offered and gets
-- another, and one that can be removed but not put is removed unasked
-- (CR 101.2;
-- clockspinning-can-t-remove-an-opponent-s-stun-counter-under-fear-of-sleep-paralysis,
-- clockspinning-under-solemnity-removes-the-counter-unasked).
anotherOrRemoveOne :: Settle.Settle -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, [CounterKind.CounterKind Keyword.Keyword])] -> Game.Type.Game ()
anotherOrRemoveOne settle source controller gs candidates = do
  let present =
        Map.fromList
          ( do
              (oid, kinds) <- candidates
              Monad.guard (not (Foldable.null kinds))
              pure (oid, Map.fromList (fmap (\kind -> (kind, 1 :: Natural.Type.Natural)) kinds))
          )
      losable = Map.mapWithKey (\oid kinds -> Map.intersection kinds (CounterRestriction.removable gs oid)) present
      choosing wanted = Map.filter (not . Map.null) (Map.mapWithKey (\oid -> Map.filterWithKey (\kind _ -> Event.takes gs oid kind == wanted)) losable)
      offered = choosing True
      forced = Cost.flattenMixed (choosing False)
      owed = Foldable.sum (Cost.flattenMixed offered)
  removed <-
    if Map.null offered
      then pure forced
      else do
        answer <- Game.choose (Prompt.ChooseMixedCounterRemoval (Decide.deciderFor controller gs) controller source CounterSpread.FromAmongAtMost owed offered Seq.empty)
        pure (Cost.flattenMixed (if Cost.dividesMixedRemoval CounterSpread.FromAmongAtMost owed offered answer then answer else Map.empty) <> forced)
  -- CR 608.2f: one bracket for both halves. The puts first, so their CR 616.1
  -- loops read the board before the removals.
  Event.simultaneously $ do
    let kept oid = Map.filterWithKey (\kind _ -> not (Map.member (oid, kind) removed))
    Monad.void (Event.putCountersTogether settle Nothing (CounterCause.ByEffect controller) (filter (not . Map.null . snd) (Map.toList (Map.mapWithKey kept present))))
    Foldable.for_ (Map.keys removed) $ \(oid, kind) -> Event.removeCounters (Just controller) oid kind 1

-- CR 701.39a: "bolster N", prompting only for a TIE. A creature the projection
-- gives no toughness is dropped rather than sorted as zero, and the pool is
-- swept before the counters land (CR 608.2h).
bolster :: Resolution.Resolution -> Bolster.Bolster -> Game.Type.Game ()
bolster resolution (Bolster.MkBolster quantity mSlot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      creatures = List.sort (filter (\oid -> Projection.isCreatureOf oid gs) (Projection.controls (Resolution.controller resolution) gs))
      measured = Maybe.mapMaybe (\oid -> fmap ((,) oid) (Projection.toughnessOf oid gs)) creatures
  case Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity of
    Nothing -> pure () -- unevaluable quantity: no-op (the powerOf posture)
    Just n -> case measured of
      -- CR 101.3.
      [] -> pure ()
      first : rest -> do
        let least = Foldable.minimum (fmap snd (first : rest))
            tied = fmap fst (filter ((== least) . snd) (first : rest))
        -- Nothing is unreachable by construction, `least` being the minimum OF
        -- this list.
        bolstered <- Maybe.fromMaybe (fst first) <$> Game.chooseAmong (\decider who -> Prompt.ChooseBolster decider who (Resolution.resolving resolution)) (Resolution.controller resolution) tied
        Monad.when (n > 0) . Monad.void $
          Event.putCounters (CounterCause.ByEffect (Resolution.controller resolution)) bolstered CounterKind.PlusOnePlusOne (Integer.toNaturalSaturating n)
        -- Bound off the CHOICE and not off the counters, which a replacement
        -- may keep off.
        Common.bindObjects (Resolution.resolving resolution) mSlot [bolstered]

-- CR 701.46a: "adapt N". CR 609.4's "as though it had no +1/+1 counters on it"
-- lifts the gate, and the one-shot rows it reads are used up by this adapt
-- either way. A source that has left the battlefield adapts nothing (CR 400.7).
adapt :: Resolution.Resolution -> Quantity.Type.Quantity -> Game.Type.Game ()
adapt resolution quantity = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      onBattlefield = maybe False ((== Zone.Battlefield) . Object.zone) (Game.lookupObject (Resolution.source resolution) gs)
  case Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity of
    Just n | onBattlefield -> do
      let adapter = Maybe.fromMaybe (Resolution.controller resolution) (Projection.controllerOf (Resolution.source resolution) gs)
          (ignoring, spent) = PlayerEffect.adaptIgnoringCounters adapter (Resolution.source resolution) gs
          bare = maybe True ((== 0) . Map.findWithDefault 0 CounterKind.PlusOnePlusOne . Object.counters) (Game.lookupObject (Resolution.source resolution) gs)
      State.modify (PlayerEffect.consume spent)
      Monad.when ((bare || ignoring) && n > 0) . Monad.void $
        Event.putCounters (CounterCause.ByEffect (Resolution.controller resolution)) (Resolution.source resolution) CounterKind.PlusOnePlusOne (Integer.toNaturalSaturating n)
    _ -> pure ()

-- CR 701.66a: "earthbend N", whose instructions Parun.Engine.Earthbend writes
-- as Effects and this arm runs through the SAME executor a card's own run
-- through. Nothing here reads which effects those are.
--
-- THE SWEEP IS REPEATED, once per instruction, where CR 608.2f would enumerate
-- once. Indistinguishable only here: there is ONE target, and no instruction
-- moves it, changes its controller or whether it is a land.
--
-- The land is bound under Binding.earthbentLand BEFORE the arming opcode: the
-- delayed ability captures the resolving object's environment (CR 603.7c), and
-- its condition names this slot.
earthbendArm :: (Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) -> Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Earthbend.Type.Earthbend -> Game.Type.Game ()
earthbendArm applyEffectWith runSubgame resolution chosen earthbend = do
  gs <- State.get
  let lands = Slots.objectRefObjects resolution gs (Earthbend.Type.ref earthbend)
  Foldable.for_ (Earthbend.instructions earthbend) (applyEffectWith runSubgame resolution chosen)
  Foldable.for_ lands $ \land -> do
    State.modify' (Common.bindEarthbentLand (Resolution.resolving resolution) land)
    applyEffectWith runSubgame resolution chosen Earthbend.arm
    -- CR 701.66b: written AFTER the arming opcode above, so the moment recorded
    -- is the creation of the delayed triggered ability and not its later
    -- resolution. Inside the per-land loop, so one whose target CR 608.2b
    -- dropped earthbends not at all.
    State.modify' (Event.recordAct PlayerAction.Earthbend (Resolution.controller resolution))

-- CR 701.65a: "airbend", whose exile Parun.Engine.Airbend writes as an Effect,
-- run as in earthbendArm.
--
-- The arrivals are read back off Binding.airbentObjects rather than off the
-- ObjectRef, whose ids are gone (CR 400.7). Read through Binding.slotObjects
-- and not ObjectRef.InSlot, since the move binds ONE arrival as a target and
-- several as a group, and only that reader answers both shapes.
airbend :: (Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) -> Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
airbend applyEffectWith runSubgame resolution chosen ref = do
  let airbent g = Map.findWithDefault Set.empty Binding.airbentObjects (Binding.slotObjects (Slots.slotBindings (Resolution.resolving resolution) g))
  before <- State.gets airbent
  applyEffectWith runSubgame resolution chosen (Airbend.exile ref)
  exiled <- State.gets airbent
  State.modify' (\g -> Foldable.foldr (Airbend.grant (Resolution.source resolution)) g exiled)
  -- CR 701.65b: only when THIS exile moved something: the binding accumulates
  -- across a resolution, so an earlier airbend's arrivals are not this one's.
  -- No card in data/cards/ airbends twice in one resolution.
  Monad.unless (Set.null (Set.difference exiled before)) (State.modify' (Event.recordAct PlayerAction.Airbend (Resolution.controller resolution)))

-- CR 701.72a / 701.72b: "assimilate", whose instructions
-- Parun.Engine.Assimilate writes as Effects, run as in earthbendArm.
--
-- The reference is asked or read ONCE, before anything moves (CR 608.2d,
-- 608.2h), and each object it names is sorted by where it is now: a permanent
-- takes CR 701.72a's instructions and a card in any other zone CR 701.72b's.
--
-- CR 701.72c's link for the permanents is written here, after the instructions
-- and only for those still on the battlefield; CR 701.72b's move writes its own
-- (Parun.Engine.Assimilate.cardInstruction).
assimilate :: (Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) -> Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
assimilate applyEffectWith runSubgame resolution chosen ref = do
  named <- Common.askingObjects Common.Present Nothing resolution chosen ref
  onBattlefield <- State.gets (\g oid -> Set.member oid (GameState.battlefield g))
  let (permanents, cards) = List.partition onBattlefield named
      bound slot oids = Map.insert slot (Set.fromList (fmap Recipient.ToObject oids))
      assimilating = bound Binding.assimilatedPermanents permanents (bound Binding.assimilatedCards cards (Resolution.legal resolution))
      run = applyEffectWith runSubgame (resolution {Resolution.legal = assimilating}) chosen
  Monad.unless (Foldable.null permanents) $ do
    Foldable.for_ Assimilate.permanentInstructions run
    State.modify' (\g -> Foldable.foldr (Common.linkEntrant (Resolution.resolving resolution) (Resolution.source resolution)) g (filter (\x -> Set.member x (GameState.battlefield g)) permanents))
  Monad.unless (Foldable.null cards) (run Assimilate.cardInstruction)

-- CR 702.189a's mana, then CR 702.189b's marker.
firebend :: (Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) -> Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ManaAddition.ManaAddition -> Game.Type.Game ()
firebend applyEffectWith runSubgame resolution chosen addition = do
  applyEffectWith runSubgame resolution chosen (Effect.AddMana addition)
  State.modify' (Event.recordAct PlayerAction.Firebend (Resolution.controller resolution))

-- CR 701.47a / 701.71a: each player the PlayerRef names amasses or empowers
-- Jace, in APNAP order (CR 101.4), the printed N evaluated once (CR 608.2h).
amass :: Settle.Settle -> Resolution.Resolution -> Amass.Type.Amass -> Game.Type.Game ()
amass settle resolution (Amass.Type.MkAmass ref quantity kind mSlot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      amassers = Common.apnapPlayersOf ref resolution gs
  case Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity of
    Nothing -> pure () -- unevaluable quantity: no-op (the powerOf posture)
    Just n -> do
      chose <- Traversable.for amassers $ \pid -> Amass.amass settle pid (Resolution.source resolution) (Resolution.resolving resolution) kind (Integer.toNaturalSaturating n)
      -- CR 701.47c: bound off the choice and not off the counters, so an amass
      -- whose pool was empty (CR 701.47b) binds nothing.
      Common.bindObjects (Resolution.resolving resolution) mSlot (Maybe.catMaybes chose)

-- CR 701.68a: each player the PlayerRef names blights. A MANDATORY blight's
-- pool is Blight.instructed's. One a later "If you do" names is CR 118.12's
-- cost (Event.payingOnResolution): its pool is Blight.payable's (CR 701.68b)
-- and its cause Event.resolvingCounterCause's, so no effect-only replacement
-- touches it.
--
-- Each seat is prompted in APNAP order, knowing what the seats before it chose
-- (CR 101.4b). The actions are simultaneous (CR 101.4) only as one
-- Event.simultaneously group: a seat's counters are written before the next
-- seat is asked. Unobservable, since the quantity is evaluated off the pre-loop
-- `gs`, the candidates are the asked seat's OWN creatures, CR 704.3 holds
-- state-based actions, and no replacement in data/cards reads a counter tally
-- across permanents.
blight :: Resolution.Resolution -> Blight.Type.Blight -> Game.Type.Game ()
blight resolution (Blight.Type.MkBlight ref quantity mSlot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      blighters = Common.apnapPlayersOf ref resolution gs
      pool = if Scratch.payingOnResolution (GameState.scratch gs) then Blight.payable else Blight.instructed
  blightedCreatures <- Event.simultaneously . fmap Maybe.catMaybes . Traversable.for blighters $ \pid ->
    case Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity of
      Nothing -> pure Nothing -- unevaluable quantity: no-op (the powerOf posture)
      Just n -> Blight.blight Nothing pool (Event.resolvingCounterCause pid gs) (Resolution.resolving resolution) (Integer.toNaturalSaturating n)
  -- CR 701.68c: "the blighted creature", bound off the CHOICE and not off the
  -- counters: a blight of zero, and one whose counters a replacement kept off,
  -- name a creature just the same.
  Common.bindObjects (Resolution.resolving resolution) mSlot blightedCreatures

-- CR 701.54a.
temptWithTheRing :: PlayerId.PlayerId -> Game.Type.Game ()
temptWithTheRing = Ring.tempt

openAttraction :: Settle.Settle -> PlayerId.PlayerId -> Game.Type.Game ()
openAttraction = Attraction.open

-- The Unstable FAQ: the assembling permanent is the one the ObjectRef names as
-- this instruction is reached (CR 608.2c), or none where the player assembles.
assemble :: Settle.Settle -> Resolution.Resolution -> Maybe ObjectRef.ObjectRef -> Game.Type.Game ()
assemble settle resolution ref = do
  gs <- State.get
  let assembler = ref >>= \r -> Maybe.listToMaybe (Maybe.mapMaybe Recipient.objectOf (Common.objectRefRecipients resolution gs r))
  Contraption.assemble settle assembler (Resolution.controller resolution)

-- The Unstable FAQ's reassemble. The control gain is Duration.Indefinite
-- because the FAQ states no duration (CR 611.2a).
reassemble :: (Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) -> Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
reassemble applyEffectWith runSubgame resolution chosen ref = do
  gs <- State.get
  let slot = Binding.reassembledContraption
      takeControl oid =
        applyEffectWith runSubgame (resolution {Resolution.legal = Map.insert slot (Set.singleton (Recipient.ToObject oid)) (Resolution.legal resolution)}) chosen $
          Effect.GainControl (GainControl.MkGainControl Duration.Indefinite (ObjectRef.InSlot slot) Nothing (PlayerRef.Relative PlayerRelation.You))
  Contraption.reassemble takeControl (Resolution.controller resolution) (Slots.objectRefObjects resolution gs ref)

-- The Unstable FAQ's crank, by an instruction rather than the upkeep.
crank :: PlayerId.PlayerId -> Game.Type.Game ()
crank = Contraption.crank

-- CR 701.31c: the cause is the planar die's exactly when this is CR 901.8's
-- planeswalking ability resolving.
planeswalk :: Resolution.Resolution -> Planeswalk.Planeswalk -> Game.Type.Game ()
planeswalk resolution p = do
  gs <- State.get
  let cause = if Planechase.isPlaneswalkingAbility (Resolution.resolving resolution) gs then PlaneswalkCause.PlanarDie else PlaneswalkCause.Instruction
  Planechase.planeswalk cause (Planeswalk.away p) (fmap (Slots.objectRefObjects resolution gs) (Planeswalk.to p)) (Resolution.controller resolution)

-- CR 311.7: chaos ensues, or ensues for each object the ObjectRef names, one
-- event each.
chaosEnsues :: Resolution.Resolution -> Maybe ObjectRef.ObjectRef -> Game.Type.Game ()
chaosEnsues resolution ref = case ref of
  Nothing -> State.modify' (Event.recordEvent (GameEvent.ChaosEnsued (ChaosCause.Instruction Nothing)))
  Just r -> do
    gs <- State.get
    Foldable.traverse_ (State.modify' . Event.recordEvent . GameEvent.ChaosEnsued . ChaosCause.Instruction . Just) (Slots.objectRefObjects resolution gs r)

-- CR 901.9: a roll by instruction, which the rule's cost does not count.
rollPlanarDie :: (Throw.Throw -> Game.Type.Game (LandedThrow.LandedThrow [Natural.Type.Natural])) -> PlayerId.PlayerId -> Game.Type.Game ()
rollPlanarDie throw = Planechase.rollFor throw PlanarRollCause.Instruction

abandon :: ObjectId.ObjectId -> Game.Type.Game ()
abandon = Archenemy.abandon

-- CR 700.2b: forgets the modes chosen for the ability resolving, the one being
-- resolved included.
--
-- Unprinted: an activated ability resetting its modes after a text change, whose
-- printed form, the memory's key, is not frozen on the stack.
resetModes :: ObjectId.ObjectId -> Game.Type.Game ()
resetModes resolving =
  State.modify' $ \gs ->
    maybe gs (\(source, ability) -> Target.forgetModes ability source gs) (Game.stackedAbilityOf . Object.source =<< Game.lookupObject resolving gs)

-- CR 701.32b.
setInMotion :: Resolution.Resolution -> ObjectRef.ObjectRef -> Game.Type.Game ()
setInMotion resolution ref = do
  gs <- State.get
  Foldable.for_ (Maybe.mapMaybe Recipient.objectOf (Common.objectRefRecipients resolution gs ref)) $ \scheme ->
    Archenemy.setInMotion (Just scheme) (Resolution.controller resolution)

-- CR 702.159b: the prize's actions are the effects after this one, so the
-- claim itself is only the event "whenever you claim the prize" reads.
claimPrize :: PlayerId.PlayerId -> Game.Type.Game ()
claimPrize controller = State.modify' (Event.recordAct PlayerAction.ClaimPrize controller)

-- CR 701.61a: a Food is a candidate where this resolution can have it
-- sacrificed (CR 608.2d), which Yasharn, Implacable Earth does not stop (its
-- 2020-09-25 ruling; treetop-sentries-forages-no-food).
forage :: Settle.Settle -> Resolution.Resolution -> Game.Type.Game ()
forage settle resolution = do
  admitted <- State.gets (flip (Common.sacrificeable Sacrificer.EffectController resolution))
  Monad.void (Forage.forage settle admitted (Resolution.controller resolution) (Resolution.resolving resolution))

-- CR 701.36a: the slot binds every token created.
populate :: Settle.Settle -> ObjectId.ObjectId -> PlayerId.PlayerId -> Maybe SlotName.SlotName -> Game.Type.Game ()
populate settle resolving controller mSlot = Populate.populate settle controller resolving >>= Common.bindObjects resolving mSlot

-- CR 701.56a.
timeTravel :: ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
timeTravel resolving controller = TimeTravel.timeTravel controller resolving

-- CR 611.2b: nothing where the source is no longer tapped on the battlefield,
-- or where no such effect exists (Grand Marshal Macie's rulings of 2022-10-07).
holdTurnEffect :: Resolution.Resolution -> Game.Type.Game ()
holdTurnEffect resolution = do
  gs <- State.get
  let holder = Resolution.source resolution
      you = Resolution.controller resolution
  Monad.when (Expiry.remainsTapped gs holder) . Foldable.for_ (NonEmpty.nonEmpty (TurnEffect.offered gs)) $ \offered -> do
    answer <- case offered of
      _ :| [] -> pure 0
      _ -> Game.choose (Prompt.ChooseTurnEffect (Decide.deciderFor you gs) you holder (fmap TurnEffect.shown offered))
    let chosen = Maybe.fromMaybe (NonEmpty.head offered) (Maybe.listToMaybe (List.genericDrop answer (NonEmpty.toList offered)))
    State.modify' (TurnEffect.hold holder chosen)

-- CR 701.70a.
recruit :: Settle.Settle -> PlayerId.PlayerId -> Game.Type.Game ()
recruit = Recruit.recruit

-- CR 701.48a: `source` is the object the card brought in from outside the game
-- is credited to (CR 400.11c).
learn :: Settle.Settle -> Resolution.Resolution -> Game.Type.Game ()
learn settle resolution = Learn.learn settle (Resolution.controller resolution) (Resolution.resolving resolution) (Resolution.source resolution)

-- CR 701.58a: the instructed players each cloak the top card of their own
-- library, or the cards the payload names, in APNAP order.
--
-- Named cards are asked or read ONCE, before any is cloaked (CR 608.2d), and
-- cloaked one at a time out of a single library (CR 701.58e), together
-- otherwise (CR 608.2f). A cloak takes only a card not yet on the battlefield,
-- so a named card goes to the first instructed player alone. The board each
-- cloak leaves is filed before the next (CR 603.4; data/scenarios/trigger's
-- Hide in Plain Sight scenario).
cloak :: Settle.Settle -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Cloak.Type.Cloak -> Game.Type.Game ()
cloak settle resolution chosen (Cloak.Type.MkCloak who cards shuffled tapped mSlot) = do
  gs <- State.get
  let inApnapOrder ref = Common.apnapPlayersOf ref resolution gs
  asked <- traverse (Common.askingObjects Common.Present Nothing resolution chosen) cards
  ordered <- case asked of
    Just batch@(_ : _ : _) | shuffled -> Just . Game.honourShuffle batch <$> Game.ask (Prompt.Shuffle batch)
    _ -> pure asked
  let uncloaked card g = maybe False ((/= Zone.Battlefield) . Object.zone) (Game.lookupObject card g)
      oneLibrary cards_ g = case ListUtils.nubOrd (Maybe.mapMaybe (\card -> fmap (\obj -> (Object.zone obj, Object.owner obj)) (Game.lookupObject card g)) cards_) of
        [(Zone.Library, _)] -> True
        _ -> False
      cloakNamed cloaker named = do
        ready <- State.gets (\g -> filter (\card -> uncloaked card g) named)
        apart <- State.gets (oneLibrary ready)
        if apart || Foldable.length ready < 2
          then cloakEach cloaker ready
          else Cloak.cloakTogether settle tapped cloaker ready <* State.modify' Trigger.fileBoards
      cloakEach cloaker = fmap Foldable.concat . traverse (\card -> State.gets (uncloaked card) >>= \ok -> if ok then Cloak.cloak settle tapped cloaker card <* State.modify' Trigger.fileBoards else pure [])
  cloaked <- Traversable.for (inApnapOrder who) $ \cloaker -> case ordered of
    Nothing -> State.gets (take 1 . Game.cardsIn Zone.Library cloaker) >>= cloakEach cloaker
    Just named -> cloakNamed cloaker named
  Common.bindObjects (Resolution.resolving resolution) mSlot (Foldable.concat cloaked)

-- CR 701.62a: the named players each manifest dread this many times, in APNAP
-- order.
--
-- Each time is its own action and its own event, never one CR 608.2f batch
-- (CR 701.62b, Valgavoth's Onslaught's ruling), so the board each leaves is
-- filed before the next (CR 603.4; data/scenarios/trigger's Valgavoth's
-- Onslaught scenario).
manifestDread :: Settle.Settle -> Resolution.Resolution -> ManifestDread.Type.ManifestDread -> Game.Type.Game ()
manifestDread settle resolution (ManifestDread.Type.MkManifestDread ref quantity mSlot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
  manifested <- Traversable.for (Common.apnapPlayersOf ref resolution gs) $ \pid ->
    case Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity of
      Nothing -> pure [] -- unevaluable quantity: no-op (the powerOf posture)
      Just n -> Foldable.concat <$> Monad.replicateM (Integer.toIntSaturating (max 0 n)) (ManifestDread.manifestDread settle (Resolution.source resolution) pid <* State.modify' Trigger.fileBoards)
  Common.bindObjects (Resolution.resolving resolution) mSlot (Foldable.concat manifested)

-- CR 701.49.
venture :: PlayerId.PlayerId -> Maybe Subtype.Subtype -> Game.Type.Game ()
venture = Dungeon.venture

gainPlayerCounters :: Resolution.Resolution -> PlayerCounters.PlayerCounters -> Game.Type.Game ()
gainPlayerCounters resolution gain = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      -- CR 616.1: in APNAP order
      -- (cr-616-1-two-players-poison-counters-are-replaced-in-turn-order).
      recipients = Replacement.bySeat gs Just (Slots.playerRefPlayers resolution gs (PlayerCounters.player gain))
  -- CR 122 / 107.14: the amount is read per recipient off the one pre-effect
  -- `gs`, then a placement per recipient holding every kind, in one batch, so a
  -- counter-scaling replacement gets its CR 614 opportunity against each
  -- player's gain and a sibling's bar meets every other (CR 810.10). ONE event
  -- (CR 608.2f), so a counter trigger joins a player's kinds (CR 603.2c).
  Event.simultaneously $
    Event.putPlayerCounters
      ( do
          pid <- recipients
          let given = Map.fromListWith (+) $ do
                PlayerCountersPart.MkPlayerCountersPart kind quantity <- Foldable.toList (PlayerCounters.parts gain)
                Just n <- [Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity]
                Monad.guard (n > 0)
                pure (kind, Integer.toNaturalSaturating n)
          Monad.guard (not (Map.null given))
          pure (pid, Map.singleton (CounterCause.ByEffect (Resolution.controller resolution)) given)
      )

removePlayerCounters :: Resolution.Resolution -> RemovePlayerCounters.RemovePlayerCounters -> Game.Type.Game ()
removePlayerCounters resolution (RemovePlayerCounters.MkRemovePlayerCounters ref kind quantity mTally) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      recipients = Slots.playerRefPlayers resolution gs ref
  lost <- Traversable.for recipients $ \pid ->
    case Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity of
      -- CR 122: through no replacement funnel, like removeCounters.
      Just n | n > 0 -> State.state (Event.removePlayerCounters (Resolution.controller resolution) kind pid (Integer.toNaturalSaturating n))
      _ -> pure 0
  -- What the players lost, bound even where nothing came off.
  Foldable.for_ mTally $ \slot -> State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) slot (Foldable.sum lost))

-- CR 107.14 / 119.4 / 118.3: "you may pay any amount of {E}", life or mana, or
-- "{1}{W} any number of times". The amount is the payer's to name, capped at
-- what they can pay and at a printed cap read as the offer is made (CR 608.2h).
-- An answer above the bound is clamped rather than trusted, unlike CR 601.2b's
-- announcement. A cap that cannot be evaluated offers nothing. Paying 0 is how
-- the printed "may" is declined
-- (intrepid-adversary-naming-more-times-than-payable-pays-what-it-can,
-- tranquil-frillback-naming-past-three-times-pays-three).
--
-- Mana goes through `payMana`, the dispatcher's CR 118.12 payment of the unit's
-- mana cost N times. A mana payment that fails is reversed and the payer asked
-- again (CR 734.1), keyed on the amount and the payment's answers
-- (liege-of-the-hollows-*).
--
-- The offer is skipped at a bound of 0
-- (data/scenarios/counter-keyword-trigger/cr-118-3-a-payer-with-no-e-is-not-asked-how-much-to-pay.json).
--
-- What is bound is the life the payer LOST, which a replacement can change
-- (CR 614.6): docs/decisions/how-much-life-a-replaced-payment-pays.md.
-- Cost.spendPlayerCounters runs no replacement, so energy paid is the amount
-- chosen.
--
-- A linked payment (CR 607.2d) records the amount PAID on the source, even at
-- zero, so a later reading finds 0 rather than an earlier payment
-- (data/scenarios/vanguard's Maralen of the Mornsong Avatar scenarios).
payAny :: Settle.Settle -> (PlayerId.PlayerId -> ManaCost.ManaCost -> Natural.Type.Natural -> Game.Type.Game (Bool, [Response.Response])) -> Resolution.Resolution -> PayAny.PayAny -> Game.Type.Game ()
payAny settle payMana resolution (PayAny.MkPayAny resource slot linked payerRef upTo) = do
  gs0 <- State.get
  paid <- case Common.oneSeat resolution gs0 payerRef of
    Nothing -> pure 0
    Just payer ->
      let offer failed = do
            gs <- State.get
            let cap = flip fmap upTo $ \quantity ->
                  let viewOf = Slots.effectViewOf resolution gs
                      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
                   in maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity)
                capped n = maybe n (min n) cap
                energy = capped (Game.energyOf payer gs)
                have = case resource of
                  PaidResource.Energy -> Just energy
                  PaidResource.Life -> Just (capped (Event.mostLifePayable payer gs))
                  PaidResource.Mana unit -> maybe cap (Just . capped) (Common.mostManaPayable (Resolution.legal resolution) payer (Resolution.source resolution) unit gs)
                ask = case resource of
                  PaidResource.Energy -> Prompt.ChoosePaidEnergy (Decide.deciderFor payer gs) payer (Resolution.resolving resolution) energy
                  PaidResource.Life -> number
                  PaidResource.Mana _ -> number
                number = Prompt.ChooseNumber (Decide.deciderFor payer gs) payer (Resolution.resolving resolution) 0 NumberFloor.Least have Set.empty
            chosen <-
              if have == Just 0
                then pure 0
                else fmap (\n -> maybe n (min n) have) (Game.choose ask)
            case resource of
              PaidResource.Energy -> chosen <$ Cost.spendPlayerCounters PlayerCounterKind.Energy payer chosen
              PaidResource.Life -> Event.payLife settle payer chosen
              PaidResource.Mana unit -> do
                (went, answered) <- payMana payer unit chosen
                Common.payAgain failed (chosen, answered) (if went then Just chosen else Nothing) (Maybe.fromMaybe 0) offer
       in offer Set.empty
  -- Bound even when nothing was paid: an unbound slot would leave a later
  -- clause's quantity unevaluable.
  State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) slot paid)
  Monad.when linked $
    State.modify' (\g -> Game.recordChoice Chosen.Number (Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) g (Resolution.source resolution)) (const (Just (pure paid))) (Resolution.source resolution) g)

-- CR 107.1c: "any number" is any natural, so a number past what a later
-- instruction can act on is that instruction's CR 609.3 shortfall. Bound even
-- at zero.
--
-- CR 608.2d: an answer past the bound, or below the floor, is clamped to it. A
-- bound at the floor leaves nothing to ask; one below it leaves no legal number
-- and binds nothing (CR 101.3), as does one that cannot be evaluated.
--
-- A reference naming no chooser binds nothing. At random nobody chooses: the
-- number is Prompt.RandomNumber's.
--
-- A chosen number is announced, so Choice of Damnations's caster knows it
-- before deciding (its 2005-06-01 ruling).
--
-- Unprinted: an unbounded random number, which binds nothing here;
-- Parun.Types.ChooseNumber's selection names the lint keeping it out.
chooseNumber :: Resolution.Resolution -> ChooseNumber.ChooseNumber -> Game.Type.Game ()
chooseNumber resolution (ChooseNumber.MkChooseNumber slot least upTo chooser selection) = do
  gs0 <- State.get
  let bound g = case upTo of
        Nothing -> Just Nothing
        Just quantity ->
          let viewOf = Slots.effectViewOf resolution g
              context = Slots.effectContext g resolution (Slots.slotBindings (Resolution.resolving resolution) g)
           in fmap (Just . Integer.toNaturalSaturating) (Quantity.evaluateFor viewOf context g (Resolution.resolving resolution) (Resolution.source resolution) quantity)
      bind n = State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) slot n)
  case selection of
    CardSelection.AtRandom -> Foldable.for_ (Monad.join (bound gs0)) $ \most ->
      if most <= least
        then Monad.when (most == least) (bind least)
        else Game.ask (Prompt.RandomNumber least most) >>= bind . min most . max least
    CardSelection.ByChoice -> do
      asked <- Common.askedChooser resolution chooser
      Foldable.for_ asked $ \pid -> do
        gs <- State.get
        let settle n = do
              bind n
              Event.announce pid (Resolution.source resolution) [AnnouncedChoice.MkNumber n]
            ask most = do
              answer <- Game.choose (Prompt.ChooseNumber (Decide.deciderFor pid gs) pid (Resolution.resolving resolution) least NumberFloor.Least most Set.empty)
              settle (maybe id min most (max least answer))
        Foldable.for_ (bound gs) $ \most -> case most of
          Just only | only <= least -> Monad.when (only == least) (settle only)
          _ -> ask most

-- CR 608.2d: the kind is bound as one counter of it, read as a slot's own tally
-- (Common.countersHad, Common.freezeRiders). One kind offered is no choice.
--
-- The offer is not narrowed to what a permanent could take: nothing is placed
-- yet, and the chooser is not told what will be
-- (docs/decisions/whether-mad-labs-choosers-are-told-what-they-choose-for.md).
chooseCounterKind :: Resolution.Resolution -> ChooseCounterKind.ChooseCounterKind -> Game.Type.Game ()
chooseCounterKind resolution (ChooseCounterKind.MkChooseCounterKind slot among chooser) = do
  asked <- Common.askedChooser resolution chooser
  Foldable.for_ asked $ \pid -> do
    picked <- Game.chooseAmong (\decider who -> Prompt.ChooseCounterKind decider who (CounterKindFor.NamedFor (Resolution.source resolution))) pid (maybe CounterKinds.printed NonEmpty.toList among)
    Foldable.for_ picked $ \kind -> do
      State.modify' (Common.bindOrDetach (Resolution.resolving resolution) slot (Binding.toKinds (Map.singleton kind 1)))
      Event.announce pid (Resolution.source resolution) [AnnouncedChoice.MkCounterKind kind]

-- CR 608.2h: the quantity is read once, here, against the source or its last
-- known information
-- (ratchet-bomb-destroys-each-nonland-permanent-with-mana-value-equal-to-its-charge-counters).
-- A quantity that cannot be evaluated binds nothing. A negative quantity stays
-- negative, for a comparison to use (CR 107.1b;
-- lena-selfless-champion-compares-with-her-own-negative-power).
bindAmount :: Resolution.Resolution -> BindAmount.BindAmount -> Game.Type.Game ()
bindAmount resolution (BindAmount.MkBindAmount quantity slot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
  Foldable.for_ (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity) $ \n ->
    State.modify' (Common.bindOrDetach (Resolution.resolving resolution) slot (Binding.toSignedAmount n))

-- CR 608.2c: read once, here, and bound even where they are nobody, so a later
-- instruction reading the slot does not name what an earlier binding left
-- (data/scenarios/timesifter-*).
bindPlayers :: Resolution.Resolution -> BindPlayers.BindPlayers -> Game.Type.Game ()
bindPlayers resolution (BindPlayers.MkBindPlayers who slot) = do
  gs <- State.get
  State.modify' (Common.bindPlayerSlot (Resolution.resolving resolution) slot (Set.fromList (Slots.playerRefPlayers resolution gs who)))

-- CR 608.2c: the objects named once, here, through askingObjects, so a choice
-- the ref asks (CR 700.3) is asked once and its answer bound (truth-or-tale-*).
bindObjects :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> BindObjects.BindObjects -> Game.Type.Game ()
bindObjects resolution chosen (BindObjects.MkBindObjects ref slot act) =
  Common.bindObjects (Resolution.resolving resolution) (Just slot) =<< Common.askingObjects (Common.offeredFor act resolution) Nothing resolution chosen ref

-- CR 608.2c: each player's measure is the greatest among the objects the slot
-- holds that they own (CR 108.3), and the players whose measure is the greatest
-- of all are bound, ties included. A player owning none of them is not among
-- the leaders (Timesifter's ruling: "If a player fails to exile a card, they
-- can't take the extra turn"; data/scenarios/timesifter-*).
bindLeaders :: Resolution.Resolution -> BindLeaders.BindLeaders -> Game.Type.Game ()
bindLeaders resolution (BindLeaders.MkBindLeaders among measure slot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      measured =
        Map.fromListWith
          max
          ( do
              oid <- Slots.objectRefObjects resolution gs (ObjectRef.InSlot among)
              -- CR 701.9c: a card discarded unrevealed into a library measures
              -- nothing:
              -- docs/decisions/whether-an-undefined-mana-value-rivals-the-greatest.md.
              Monad.guard (Count.findableAfterMove gs oid)
              owner <- Maybe.maybeToList (Game.ownerWithLastKnown oid gs)
              n <- Maybe.maybeToList (Filter.measureOf measure =<< viewOf oid)
              pure (owner, n)
          )
      leaders = if Map.null measured then Set.empty else Map.keysSet (Map.filter (== Foldable.maximum measured) measured)
  State.modify' (Common.bindPlayerSlot (Resolution.resolving resolution) slot leaders)

-- CR 608.2c: the player an instruction tells to tap or untap, the controller
-- where it names nobody. One who has left the game credits the controller
-- (docs/decisions/whether-another-player-may-choose-a-departed-players-tap.md).
--
-- Implementation-defined: so does a reference naming nobody, or several.
instructedTo :: Resolution.Resolution -> Maybe PlayerRef.PlayerRef -> GameState.GameState -> PlayerId.PlayerId
instructedTo resolution named gs = case foldMap (Slots.playerRefPlayers resolution gs) named of
  [one] -> one
  _ -> Resolution.controller resolution

-- CR 701.26a: tap each named permanent. The victims are enumerated ONCE
-- (CR 608.2f), before any of them is tapped, through askingObjects, since "tap X
-- creatures" is a CR 608.2d choice, and go through Event.tap rather than a
-- direct write, for the becomes-tapped events.
--
-- The `tapped` slot binds what this turned sideways, in sweep order; no test
-- observes the exclusion of one already tapped.
--
-- The tapper is `instructedTo`'s.
tap :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Tap.Tap -> Game.Type.Game ()
tap resolution chosen (Tap.MkTap ref mTapped mTapper) = do
  victims <- fmap (ListUtils.nubOrd . Foldable.toList) (Common.askingObjects Common.Present Nothing resolution chosen ref)
  gs <- State.get
  let tappedIn g oid = fmap Object.tapped (Game.lookupObject oid g) == Just TapState.Tapped
      tapper = instructedTo resolution mTapper gs
  Event.simultaneously (Foldable.for_ victims (Event.tap TapCause.OtherTap tapper))
  after <- State.get
  Foldable.for_ mTapped $ \slot -> do
    let turned = filter (\oid -> not (tappedIn gs oid) && tappedIn after oid) victims
    Monad.unless (Foldable.null turned) (State.modify' (Common.bindObjectsSlot (Resolution.resolving resolution) slot (Seq.fromList turned)))

-- CR 701.26b: untap each named permanent, enumerated ONCE (CR 608.2f), through
-- askingObjects, since "up to two lands" is a CR 608.2d choice. Through
-- Event.untap rather than a direct write, which offers CR 122.1d's replacement
-- the event.
--
-- Unprinted: a OneOrMore untap trigger outside CR 502.3's untap step, which
-- would need these untaps bracketed as one event group, as Effect.Tap's are.
-- Parun.FilterPositionLintSpec's "no card writes a batched untap trigger
-- outside the untap step" keeps it out of card data.
untap :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Untap.Untap -> Game.Type.Game ()
untap resolution chosen (Untap.MkUntap ref named) = do
  victims <- Common.askingObjects Common.Present Nothing resolution chosen ref
  untapper <- State.gets (instructedTo resolution named)
  Foldable.for_ victims (Event.untap untapper)

detain :: Resolution.Resolution -> ObjectRef.ObjectRef -> Game.Type.Game ()
detain resolution ref =
  State.modify' $ \gs ->
    -- CR 701.35a: until the next turn of this resolution's `controller`
    -- (CR 109.5), sampled here, since the sweep that ends the detain
    -- (Parun.Engine.Expiry.dropAtTurnOf) has no resolution left to read it off.
    Foldable.foldr (Detain.detain (Resolution.controller resolution)) gs (Slots.objectRefObjects resolution gs ref)

goad :: Resolution.Resolution -> ObjectRef.ObjectRef -> Maybe SlotName.SlotName -> Game.Type.Game ()
goad resolution ref named = do
  -- CR 101.2: a creature that can't be goaded is neither goaded nor "goaded this
  -- way"; one goaded already is
  -- (docs/decisions/a-creature-you-had-already-goaded-is-still-goaded-this-way.md).
  goaded <- State.gets (\gs -> filter (Goad.goadable gs) (Slots.objectRefObjects resolution gs ref))
  -- CR 701.15a: until the next turn of this resolution's `controller` (CR
  -- 109.5), sampled here for detain's reason. The same player goading again
  -- keeps one entry (CR 701.15d).
  State.modify' (\gs -> Foldable.foldr (Goad.goad (Resolution.controller resolution)) gs goaded)
  -- Bound even where nothing was goaded, over the slot's last naming.
  Foldable.for_ named (\slot -> State.modify' (Common.bindObjectsSlot (Resolution.resolving resolution) slot (Seq.fromList goaded)))

-- Each object's own controller chooses, in the order the ref names them: the
-- card's loop over the players is what sets whose turn it is to choose.
chooseSides :: Resolution.Resolution -> ObjectRef.ObjectRef -> Game.Type.Game ()
chooseSides resolution ref = do
  creatures <- State.gets (\gs -> Slots.objectRefObjects resolution gs ref)
  Foldable.for_ creatures $ \creature -> do
    gs <- State.get
    Foldable.for_ (Projection.controllerOf creature gs) $ \controller -> Side.choose (Resolution.source resolution) controller creature

pair :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Pair.Pair -> Game.Type.Game ()
pair resolution chosen payload = do
  -- CR 702.95a: pair this effect's SOURCE with the permanent the ObjectRef
  -- names. A ref that named none, or several, pairs nothing (CR 101.3).
  -- CR 702.95c's recheck and CR 702.95d's limit are Soulbond.pair's.
  partners <- Common.askingObjects Common.Present Nothing resolution chosen (Pair.partner payload)
  State.modify' $ \gs -> case partners of
    [partner] -> Soulbond.pair (Resolution.controller resolution) (Pair.partnerType payload) (Resolution.source resolution) partner gs
    _ -> gs

doesNotUntapNext :: Resolution.Resolution -> DoesNotUntapNext.DoesNotUntapNext -> Game.Type.Game ()
doesNotUntapNext resolution payload =
  State.modify' $ \gs ->
    -- CR 502.3's untap prohibition, as a one-shot. Each victim carries how many
    -- of its controller's untap steps are still to skip, and Engine.untapAll
    -- counts one off at each. The LARGER count is kept, never the sum: every
    -- prohibition runs from the next step, so two over the same step expire
    -- together (CR 701.43b says it of exert).
    let steps = DoesNotUntapNext.steps payload
        mark o = o {Object.doesNotUntapFor = max steps (Object.doesNotUntapFor o)}
     in gs
          { GameState.objects =
              Foldable.foldr (Map.adjust mark) (GameState.objects gs) (Slots.objectRefObjects resolution gs (DoesNotUntapNext.ref payload))
          }

-- CR 502.3's untap step does the return (Engine.untapAll); this only marks the
-- permanents named with the resolution's controller, whose untap step "your
-- next untap step" names (CR 109.5).
returnDuringNextUntap :: Resolution.Resolution -> ObjectRef.ObjectRef -> Game.Type.Game ()
returnDuringNextUntap resolution ref =
  State.modify' $ \gs ->
    let mark o = o {Object.returnsDuringUntap = Set.insert (Resolution.controller resolution) (Object.returnsDuringUntap o)}
     in gs {GameState.objects = Foldable.foldr (Map.adjust mark) (GameState.objects gs) (Slots.objectRefObjects resolution gs ref)}

transform :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Transform.Transform Card.Type.Card -> Game.Type.Game ()
transform = Common.turnPermanentsOver

-- CR 701.28a routes a convert through rules 701.27a-g unchanged.
convert :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
convert resolution chosen = Common.turnPermanentsOver resolution chosen . Transform.plain

flipArm :: Resolution.Resolution -> ObjectRef.ObjectRef -> Game.Type.Game ()
flipArm resolution ref =
  State.modify' $ \gs ->
    -- CR 710.2: flip each named permanent. Unlike turnPermanentsOver, no
    -- already-turned gate (CR 710.4) and no CR 613.7m ordering, a flip getting
    -- no new timestamp (CR 613.7).
    --
    -- Through Game.flipPermanent, which carries CR 110.5d's battlefield gate
    -- and leaves alone a permanent with no alternative characteristics.
    Foldable.foldr Game.flipPermanent gs (Slots.objectRefObjects resolution gs ref)

meld :: Settle.Settle -> Resolution.Resolution -> Meld.Meld Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
meld settle resolution (Meld.MkMeld ref result riders) = do
  gs <- State.get
  -- An ordinary read of the ref (CR 608.2c), not a question: the cards were
  -- bound an instruction earlier (CR 400.7j).
  --
  -- Event.meld is the whole of CR 701.42a, gate included: it refuses
  -- (CR 701.42b, or a CR 101.2 "can't enter") by writing nothing (CR 701.42c).
  -- A redirect (CR 614.6) answers no permanent either. No slot is filled: no
  -- printing names the melded permanent later in its own instruction list.
  --
  -- CR 508.4's rider, read ONCE off the pre-meld board (CR 608.2h) and applied
  -- after the entry loop: Parun.Engine.Combat decides CR 506.3's no-op cases,
  -- and CR 508.3a's attack triggers see nothing.
  let mAttack = Common.entryAttack (Resolution.legal resolution) (Resolution.resolving resolution) riders gs
  --
  -- With no combined back face the cards are not melded but put there combined
  -- (Event.combine), which refuses no pair.
  let entering = maybe Event.combine (\card s who cards -> Event.meld s who cards card) result
  melded <- entering settle (Resolution.controller resolution) (Slots.objectRefObjects resolution gs ref) (EntryRiders.tapped riders)
  Foldable.for_ melded (\newId -> Foldable.for_ mAttack (\x -> Combat.putOntoBattlefieldAttacking x newId))

phaseOut :: Resolution.Resolution -> PhaseOut.PhaseOut -> Game.Type.Game ()
phaseOut resolution payload = do
  gs <- State.get
  -- CR 702.26b: the whole set goes to Phasing.phaseOutSet in one call, because
  -- CR 702.26g and 702.26h ask whether a permanent's HOST is leaving in this
  -- same event. `controller` is only its fallback for a permanent the
  -- projection can no longer place (CR 702.26a).
  --
  -- CR 610.4b / 610.4c: an "until" whose event has already happened declines
  -- the phase-out.
  let duration = PhaseOut.duration payload
      declined = Foldable.any (\lasting -> MoveDuration.hasHappened lasting resolution gs) duration
      ending = duration >>= \lasting -> MoveDuration.endingOf lasting resolution
      named = Set.fromList (Slots.objectRefObjects resolution gs (PhaseOut.ref payload))
      -- Read off the same board as `named`, so a creature phasing in here is
      -- not also phasing out (Time and Tide's "simultaneously").
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      viewOf = Projection.phasedOutViews gs
      returning = foldMap (\f -> Phasing.returningOf (Phasing.phasedOutMatching (\oid -> Filter.matches context (viewOf oid) f) gs) gs) (PhaseOut.phasingIn payload)
      after = if declined then gs else Phasing.phaseTogether (Resolution.controller resolution) ending (PhaseOut.phasesIn payload) named returning gs
      -- "Phased out this way": a declined phase-out counts 0.
      phased oid = Set.member oid (GameState.battlefield gs) && Map.member oid (GameState.phasedOut after)
      left = Set.filter phased named
      tally = Natural.length left
      source = Resolution.source resolution
      -- For SourceLink.PhasedOutWith: what the effect named, not what rode on it
      -- (docs/decisions/whether-a-permanent-that-phased-out-indirectly-was-phased-out-with-an-attraction.md).
      linked g
        | Set.null left || not (LinkReaders.readsOwnLinks g source) = g
        | otherwise = g {GameState.links = (GameState.links g) {Links.phasedOutWith = Map.unionWith Set.union (Map.fromSet (const (Set.singleton source)) left) (Links.phasedOutWith (GameState.links g))}}
  State.put (linked (maybe after (\slot -> Common.bindAmountSlot (Resolution.resolving resolution) slot tally after) (PhaseOut.slot payload)))

-- CR 500.8: AddedPhases.splice, or nothing when "you get" the phases on another
-- player's turn (CR 500.10a).
addPhases :: PlayerId.PlayerId -> AddPhases.AddPhases -> Game.Type.Game ()
addPhases controller added =
  State.modify' $ \gs ->
    if AddPhases.grant added == PhaseGrant.YouGet && TurnRegisters.activePlayer (GameState.turn gs) /= controller
      then gs
      else AddedPhases.splice added gs

-- CR 500.9: directly after the step this is resolving in, the head of
-- `remaining`.
addStep :: Phase.Phase -> Game.Type.Game ()
addStep step =
  State.modify' $ \gs ->
    gs
      { GameState.turn =
          (GameState.turn gs)
            { TurnRegisters.remaining = Turn.spliceStep step (TurnRegisters.remaining (GameState.turn gs))
            }
      }

-- CR 725.1: end the turn. Its six steps, in its own order, and deliberately NOT
-- the CR 608 process the fold around this is running.
endTurn :: (Runner.Runner -> PendingReplacementEffect.PendingReplacementEffect -> Game.Type.Game ()) -> (Runner.Runner -> Game.Type.Game ()) -> Runner.Runner -> Game.Type.Game ()
endTurn runDamageRewriteEffect runReplacementEffects runSubgame = do
  -- CR 725.1a: an ability that triggered before this process began but is not
  -- yet on the stack ceases to exist. A pending trigger is DERIVED from
  -- TurnRegisters.events behind the CR 117.5 watermark, so this is a watermark
  -- bump; everything recorded after this line triggered DURING the process
  -- (CR 725.1f) and stays unscanned until the cleanup step settles
  -- (data/scenarios/turn/cr-725-1a-a-trigger-pending-when-the-turn-ends-ceases-to-exist.json).
  State.modify' $ \gs ->
    gs
      { GameState.turn =
          (GameState.turn gs)
            { TurnRegisters.scannedThrough = Natural.length (TurnRegisters.events (GameState.turn gs))
            },
        GameState.snapshots =
          (GameState.snapshots gs)
            { Snapshots.boardAfterEvent = Map.empty,
              Snapshots.boardBeforeEvent = Map.empty,
              Snapshots.battlefieldWhenTriggered = Map.empty,
              Snapshots.heldBoards = []
            }
      }
  -- CR 725.1b: exile every object on the stack, INCLUDING the one that is
  -- resolving, which stays there until CR 608.2n moves it. A real zone change,
  -- so an ability that triggers off one is CR 725.1f's.
  --
  -- An ability ceases to exist HERE rather than at CR 725.1c's check, which is
  -- indistinguishable: nothing happens between the two. A token, and a copy of
  -- a spell, DO go through the exile, for CR 704.5d and 704.5e.
  --
  -- finishSpell still runs when this fold returns, and is a no-op: CR 400.7
  -- minted a fresh incarnation in exile.
  --
  -- In Grand Melee, the stack and turn of the ending effect's own marker
  -- (docs/decisions/which-stack-and-turn-a-resolving-grand-melee-object-names.md).
  Common.exileStack
  -- CR 725.1c: check state-based actions, granting no priority and putting no
  -- triggered ability on the stack, so not Engine.performSettle, which places
  -- triggers.
  --
  -- Repeated to a fixpoint (CR 704.3): CR 704.5m's Aura falls off only on the
  -- pass after the creature it enchanted died. A loss the pass replaced runs
  -- its effects inside the pass, and a pass that replaces it forever is
  -- CR 104.4b's draw.
  Common.checkWithoutPriority runDamageRewriteEffect runReplacementEffects runSubgame
  -- CR 725.1d. What ends the step is Engine.endStep, reached once the signal
  -- below stops the priority round, which runs CR 500.5's expiries and
  -- CR 703.4q's mana emptying as usual.
  --
  -- The PHASE-scoped half of CR 500.5 is taken here: Turn.phaseEndingAt answers
  -- from the last step alone, and the step this ends is not it, so an "until
  -- end of combat" effect would otherwise outlive a turn ended during combat.
  -- The phase does NOT end when the jump stays inside it, as when the turn ends
  -- during the end step (CR 512.1).
  State.modify' $ \gs ->
    let phase = TurnRegisters.phase (GameState.turn gs)
        cleared = case phase of
          Phase.Combat _ -> Combat.clearCombat gs
          _ -> gs
        -- Both sweeps: a mana unit's "until end of combat" retention carries no
        -- Expiry, so Expiry.dropAtEndOf cannot reach it (CR 500.5a). The mana
        -- itself is taken by Engine.endStep's CR 500.5 sweep, once this has
        -- made the units ordinary.
        expired = case phase of
          Phase.Ending _ -> cleared
          _ -> maybe cleared (\ending -> Mana.endRetentionAtEndOf ending (Expiry.dropAtEndOf ending cleared)) (Turn.wholePhaseOf phase)
        reversed = TurnRegisters.phasesReversed (GameState.turn gs)
        jumped = case phase of
          Phase.Ending EndingStep.Cleanup | not reversed -> Turn.spliceStep (Phase.Ending EndingStep.Cleanup) (TurnRegisters.remaining (GameState.turn gs))
          _ -> Turn.jumpToCleanup reversed (TurnRegisters.remaining (GameState.turn gs))
     in expired
          { GameState.turn =
              (GameState.turn expired)
                { TurnRegisters.remaining = jumped
                }
          }
  -- CR 725.1f: no player gets priority during this process. Engine.priorityLoop
  -- reads this and returns without settling, so the exiles above stay unscanned
  -- until the cleanup step's own CR 514.3a settle puts them on the stack.
  -- Engine.runStep lowers it there.
  State.modify'
    ( \gs ->
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.endTurnSignal = EndTurnSignal.Ended
                }
          }
    )

-- CR 725.2: end the combat phase. Its seven steps, in its own order, and
-- deliberately NOT the CR 608 process around it. It agrees with endTurn on
-- CR 725.2a-c and differs on what CR 725.2d leaves at the head of the schedule.
endCombatPhase :: (Runner.Runner -> PendingReplacementEffect.PendingReplacementEffect -> Game.Type.Game ()) -> (Runner.Runner -> Game.Type.Game ()) -> Runner.Runner -> Game.Type.Game ()
endCombatPhase runDamageRewriteEffect runReplacementEffects runSubgame = do
  phase <- State.gets (TurnRegisters.phase . GameState.turn)
  case phase of
    -- CR 725.2g: at a time that is not a combat phase, nothing happens, not
    -- even the exile of the stack. No cast reaches it (Parun.TurnSpec's
    -- CR 725.2g case).
    Phase.Combat _ -> do
      -- CR 725.2a, as CR 725.1a: a watermark bump, which is also what makes
      -- CR 725.2f's exception fall out. No test observes it.
      State.modify' $ \gs ->
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.scannedThrough = Natural.length (TurnRegisters.events (GameState.turn gs))
                },
            GameState.snapshots =
              (GameState.snapshots gs)
                { Snapshots.boardAfterEvent = Map.empty,
                  Snapshots.boardBeforeEvent = Map.empty,
                  Snapshots.battlefieldWhenTriggered = Map.empty,
                  Snapshots.heldBoards = []
                }
          }
      -- CR 725.2b, as CR 725.1b
      -- (docs/decisions/which-stack-and-turn-a-resolving-grand-melee-object-names.md).
      Common.exileStack
      -- CR 725.2c, as CR 725.1c.
      Common.checkWithoutPriority runDamageRewriteEffect runReplacementEffects runSubgame
      -- CR 725.2d, in the rule's own sentence order.
      --
      -- The expiry is this rule's, not CR 500.5's through Engine.endStep: that
      -- sweep answers from the phase's last step, and CR 725.2e says the end of
      -- combat step never runs. EQUALITY on PhaseSelector.CombatPhase, so an
      -- "until end of turn" effect installed by the same card survives
      -- (Expiry.dropAtEndOf says why).
      --
      -- A CR 500.8 extra combat phase later in the turn is untouched,
      -- Turn.dropRestOfPhase being positional.
      State.modify' $ \gs ->
        let cleared = Combat.clearCombat gs
            skipped =
              cleared
                { GameState.turn =
                    (GameState.turn cleared)
                      { TurnRegisters.remaining = Turn.dropRestOfPhase phase (TurnRegisters.remaining (GameState.turn gs))
                      }
                }
         in -- Both sweeps, the CR 725.1d arm's reason above: an "until end of
            -- combat" mana retention rides the UNIT and carries no Expiry, so
            -- the phase ending here has to end it too. The mana goes with this
            -- step's own CR 500.5 sweep in Engine.endStep.
            -- Aggressive reads this end of the phase as any other.
            AddedPhases.aggressive (Mana.endRetentionAtEndOf PhaseSelector.CombatPhase (Expiry.dropAtEndOf PhaseSelector.CombatPhase skipped))
      -- CR 725.2f: the SAME signal CR 725.1f raises. Engine.runStep lowers it
      -- at whichever step heads the schedule: the cleanup step under CR 725.1d,
      -- the following phase under CR 725.2d.
      State.modify'
        ( \gs ->
            gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.endTurnSignal = EndTurnSignal.Ended
                    }
              }
        )
    _ -> pure ()

-- Exactly one new controller or nothing.
gainControl :: Resolution.Resolution -> GainControl.GainControl -> Game.Type.Game ()
gainControl resolution (GainControl.MkGainControl duration ref mSlot to) = do
  board <- Common.actionBoard (Resolution.resolving resolution) (Resolution.source resolution)
  State.modify' $ \gs -> case Slots.playerRefPlayers resolution gs to of
    [recipient] -> donating resolution gs (Common.installControl resolution recipient duration ref mSlot board gs)
    _ -> gs

-- What a resolving spell or ability donates, `after` being `before` with the
-- control effect it makes: each permanent its controller controlled and another
-- player now does, one act each, all at once (CR 608.2f):
-- docs/decisions/what-donating-a-permanent-is.md.
donating :: Resolution.Resolution -> GameState.GameState -> GameState.GameState -> GameState.GameState
donating resolution before after =
  let donor = Resolution.controller resolution
      given = filter (\oid -> Foldable.any (/= donor) (Projection.controllerOf oid after)) (Projection.controls donor before)
   in if Foldable.null given
        then after
        else Event.simultaneouslyPure (\gs -> Foldable.foldl' (\g _ -> Event.recordAct PlayerAction.Donate donor g) gs given) after

-- CR 701.12b: each of the two sides goes to the other's controller. TWO stored
-- effects, one per side, both reading the PROJECTED controller off the same
-- pre-swap `gs`, which makes the halves simultaneous rather than a chain.
exchangeControl :: Resolution.Resolution -> ControlSides.ControlSides -> Game.Type.Game ()
exchangeControl resolution sides =
  State.modify' $ \gs -> case Common.exchangeSides resolution sides gs of
    -- CR 701.12a: all or nothing.
    Nothing -> gs
    Just ((ones, first), (twos, second)) ->
      donating resolution gs $
        let (ts, gs1) = Game.freshTimestamp gs
            -- CR 611.2c / 613.1b: both at the one timestamp: they affect disjoint
            -- objects, so no CR 613.7 order between them is observable.
            swap oids pid =
              ContinuousEffect.MkContinuousEffect
                { ContinuousEffect.source = Resolution.source resolution,
                  ContinuousEffect.timestamp = ts,
                  ContinuousEffect.expiry = Expiry.Type.Never,
                  ContinuousEffect.modification = Modification.SetController pid,
                  ContinuousEffect.textBoxes = Nothing,
                  ContinuousEffect.affected = Affected.TheseObjects (Set.fromList oids)
                }
         in gs1
              { GameState.stored = (GameState.stored gs1) {StoredEffects.continuousEffects = swap ones second : swap twos first : StoredEffects.continuousEffects (GameState.stored gs1)}
              }

-- CR 101.4 with Aeon Engine's rulings: a second reversal restores the order.
-- Seating, TurnRegisters.turnAnchor and the extra turns already waiting are
-- untouched: the next ordinary turn is the next seat in the new order after the
-- anchor.
reverseTurnOrder :: Game.Type.Game ()
reverseTurnOrder = State.modify' (\gs -> gs {GameState.turnOrderReversed = not (GameState.turnOrderReversed gs)})

takeExtraTurnArm :: Resolution.Resolution -> TakeExtraTurn.TakeExtraTurn -> Game.Type.Game ()
takeExtraTurnArm resolution takeExtraTurn = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      -- Read ONCE; no turns for a quantity that cannot be evaluated (CR 107.2).
      turns = Integer.toNaturalSaturating (Maybe.fromMaybe 0 (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) (TakeExtraTurn.count takeExtraTurn)))
      -- CR 500.7: one at a time in APNAP order (CR 101.4).
      --
      -- CR 805.8: under the shared team turns option one effect giving several
      -- players on a team the same turn gives that team one, so the team's
      -- first player in APNAP order takes the entry (data/scenarios/team's "one
      -- effect gives a team one extra turn").
      --
      -- CR 101.2: nor a turn withheld from a player (Object.extraTurnsWithheldFrom),
      -- a teammate's shared one included.
      withheld = Game.lookupObject (Resolution.resolving resolution) gs >>= Object.extraTurnsWithheldFrom
      admitted pid = not (Foldable.any (Turn.sharesTurn gs pid) withheld)
      takers = Foldable.foldl' (\kept pid -> if Foldable.any (Turn.sharesTurn gs pid) kept then kept else kept <> [pid]) [] (filter admitted $ Common.apnapPlayersOf (TakeExtraTurn.player takeExtraTurn) resolution gs)
  -- CR 500.7: the most recently created turn is taken first, so each taker is
  -- pushed onto the head. Whether the rounds nest inside the APNAP walk is
  -- observable only for an effect giving SEVERAL players SEVERAL turns, which
  -- no card in data/cards/ prints.
  --
  -- CR 500.11 / 614.10: the skips ride ALONG on each entry; Engine.takeNextTurn
  -- installs them as the turn begins. Each turn is stamped as it is created,
  -- the identity Onset.FromThatExtraTurn names it by.
  let push g pid =
        let (stamp, g1) = Game.freshTimestamp g
            entry = ExtraTurn.MkExtraTurn {ExtraTurn.taker = pid, ExtraTurn.source = Resolution.source resolution, ExtraTurn.skipped = TakeExtraTurn.skips takeExtraTurn, ExtraTurn.createdAt = stamp}
         in case TakeExtraTurn.after takeExtraTurn of
              ExtraTurnPlacement.ThisTurn -> g1 {GameState.extraTurns = entry : GameState.extraTurns g1}
              ExtraTurnPlacement.TakersNextTurn -> g1 {GameState.awaitingExtraTurns = entry : GameState.awaitingExtraTurns g1}
      pushRound g = Foldable.foldl' push g takers
  State.modify' (\g -> Foldable.foldl' (\acc _ -> pushRound acc) g [1 .. turns])
