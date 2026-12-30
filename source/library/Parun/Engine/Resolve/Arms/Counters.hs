{-# LANGUAGE Safe #-}

-- applyOneEffect's arms from counter to takeExtraTurnArm, one function per
-- Effect constructor, cut from Parun.Engine.Resolve.Effect along its order so the
-- arms compile in parallel. Each takes the recursion of Parun.Engine.Resolve.Effect
-- it calls back into, then the resolution parameters its body reads, then the
-- constructor's fields.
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
import qualified Parun.Engine.Event.Delayed as Event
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
import qualified Parun.Engine.Soulbond as Soulbond
import qualified Parun.Engine.Subtype as Subtype.Engine
import qualified Parun.Engine.TimeTravel as TimeTravel
import qualified Parun.Engine.Turn as Turn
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
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChooseCardName as ChooseCardName
import qualified Parun.Types.ChooseNumber as ChooseNumber
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Cloak as Cloak.Type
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
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KindStep as KindStep
import qualified Parun.Types.KindsPut as KindsPut
import qualified Parun.Types.LandedThrow as LandedThrow
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LoopPool as LoopPool
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManifestDread as ManifestDread.Type
import qualified Parun.Types.Meld as Meld
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MoveSpread as MoveSpread
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.NameReading as NameReading
import qualified Parun.Types.NumberFloor as NumberFloor
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PaidResource as PaidResource
import qualified Parun.Types.PayAny as PayAny
import qualified Parun.Types.PendingReplacementEffect as PendingReplacementEffect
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
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.PutCounterOfEachKind as PutCounterOfEachKind
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersFrom as PutCountersFrom
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.RemovePlayerCounters as RemovePlayerCounters
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Result as Result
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
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone

counter :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Counter.Counter -> Game.Type.Game ()
counter settle resolving source controller legal (Counter.MkCounter ref mSlot mSources mInstead) = do
  gs <- State.get
  let named = Slots.objectRefObjects legal resolving controller source gs ref
      -- CR 113.7: each named ability's source, read BEFORE the funnel runs --
      -- CR 701.6a makes a countered ability cease, so afterwards there is no
      -- object left to walk from.
      sourceOf = Map.fromList (Maybe.mapMaybe (\oid -> fmap ((,) oid) (Game.abilitySourceOf oid gs)) named)
  -- CR 701.6a: counter each named object through the single funnel, as ONE
  -- batch (CR 608.2f). A player recipient or an illegal target (CR 608.2b)
  -- counters nothing. The funnel is handed THIS effect's source and
  -- controller, which Baral, Chief of Compliance reads off the event: by the
  -- CR 117.5 trigger scan the controller can no longer be asked for exactly.
  --
  -- Delay's "exile it ... instead" is a self-replacement effect (CR 614.15),
  -- which CR 616.1a applies before any other, so it is folded into the
  -- destination and the funnel offers the rest the replaced move.
  --
  -- Decided per spell off the board BEFORE the funnel. A copy of a spell is a
  -- spell (CR 707.10) and is redirected too: the
  -- cr-616-1a-dissipate-exiles-a-copy-* scenario proves it. A card saying
  -- "that card" excludes copies in its `only`.
  let context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      viewOf = Slots.effectViewOf resolving source legal gs
      applies destination oid = maybe True (\only -> maybe False (\view -> Filter.matches context view only) (viewOf oid)) (CounterDestination.only destination)
      -- Hinder's "your choice of the top or bottom": the countering spell's
      -- controller is asked (CR 401.2's end), and only once the funnel has
      -- passed the can't-be-countered gates, so a spell that is not
      -- countered asks nobody.
      destinationOf oid = case mInstead of
        Just destination | applies destination oid -> case CounterDestination.position destination of
          CounteredEnd.Stated position -> pure (CounterDestination.zone destination, position)
          CounteredEnd.CounteringPlayerChooses
            | CounterDestination.zone destination == Zone.Library -> do
                g <- State.get
                position <- Game.choose (Prompt.ChooseLibraryEnd (Decide.deciderFor controller g) controller oid 0)
                pure (Zone.Library, position)
            | otherwise -> pure (CounterDestination.zone destination, LibraryPosition.defaultValue)
        _ -> pure (Zone.Graveyard, LibraryPosition.defaultValue)
  moved <- Event.counterReturning settle destinationOf resolving source controller named
  let countered = fmap fst moved
  -- CR 701.6a's "countered this way" is what the funnel COUNTERED, never what
  -- the sweep named. Bound even at zero.
  --
  -- The same slot's OBJECTS are the countered stack ids, for Psychic
  -- Rebuttal's copy of the spell from CR 608.2h's last known information
  -- (Snapshots.stackArchive). Unbound when nothing was countered.
  -- data/scenarios/psychic-rebuttal-* prove both.
  Foldable.for_ mSlot $ \slot -> do
    State.modify' (Common.bindAmountSlot resolving slot (Natural.length countered))
    Monad.unless (Foldable.null countered) (State.modify' (Common.overHolderBindings resolving (Map.insertWith Binding.mergeBinding slot (Binding.toObjects (Seq.fromList countered)))))
  -- Delay's "exile it with three time counters on it": the cards the
  -- countering put into the destination, bound onto `resolving` as a GROUP,
  -- Destroy's `buried` shape and for its reason. Read off the board after the
  -- funnel, so a move a replacement sent elsewhere, or an entry CR 101.2
  -- refused, binds nothing; nothing is bound when nothing qualifies.
  Foldable.for_ mInstead $ \destination -> Foldable.for_ (CounterDestination.slot destination) $ \slot -> do
    after <- State.get
    let landed oid = fmap Object.zone (Game.lookupObject oid after) == Just (CounterDestination.zone destination)
        arrived = Foldable.concatMap (filter landed . Foldable.toList . snd) moved
    Monad.unless (Foldable.null arrived) (State.modify' (Common.bindObjectsSlot resolving slot (Seq.fromList arrived)))
  -- CR 113.7: the PERMANENTS whose abilities the funnel countered (Green
  -- Slime). Read off the board AFTER the funnel, so a source that has left the
  -- battlefield is no permanent and is not bound. Bound as a GROUP; nothing is
  -- bound when nothing qualifies, so the rider does nothing. The battlefield
  -- conjunct is a REGRESSION FENCE: Event.destroy refuses a card in a
  -- graveyard on its own.
  Foldable.for_ mSources $ \slot -> do
    after <- State.get
    let permanents = Set.toList (Set.fromList (filter (\src -> Set.member src (GameState.battlefield after)) (Maybe.mapMaybe (\oid -> Map.lookup oid sourceOf) countered)))
    Monad.unless (Foldable.null permanents) (State.modify' (Common.bindObjectsSlot resolving slot (Seq.fromList permanents)))

putCounters :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PutCounters.PutCounters -> Game.Type.Game ()
putCounters resolving source controller legal chosen put@PutCounters.MkPutCounters {PutCounters.totalAtMost = totalAtMost, PutCounters.slot = mSlot, PutCounters.putter = mPutter} = do
  -- Every part's objects, amounts and kinds are settled before any counter
  -- lands (CR 608.2d, 608.2h), so a part reads nothing an earlier one placed.
  asked <- fmap Foldable.fold . Traversable.for (PutCounters.parts put) $ \(PutCountersPart.MkPutCountersPart kind alternatives quantity ref) -> do
    -- CR 608.2c: the set is swept as this instruction is reached, and an
    -- illegal slot (CR 608.2b) or a player recipient answers with nobody. A
    -- CR 608.2d choice is asked through askingObjects, ModifyTarget's reason:
    -- Phylactery Lich's "put a phylactery counter on an artifact you control".
    -- One refusing every kind is no option (CR 608.2d), proved by the scenario
    -- "CR 608.2d Ajani Fells the Godsire's counter is not offered to Melira's Keepers".
    targets <- Common.askingObjects (Common.Possible State.get (\oid board -> Common.takesAnyOf board (kind : alternatives) oid)) Nothing resolving source controller legal chosen ref
    gs <- State.get
    let viewOf = Slots.effectViewOf resolving source legal gs
        context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
        -- HOW MANY, read per recipient against the one pre-effect state, so a
        -- division's part (Quantity.Share, Effect.Divide's) is each member's
        -- own: DealDamage's amountFor. Every other quantity reads the same for
        -- every recipient, CR 608.2h's one evaluation for the whole set. An
        -- unevaluable or zero amount places nothing on that recipient.
        amountFor target =
          let sharing = context {Filter.shares = Binding.sharesOf (Recipient.ToObject target) (Slots.slotBindings resolving gs)}
           in Monad.mfilter (> 0) (Quantity.evaluateFor viewOf sharing gs resolving source quantity)
        amounts = Maybe.mapMaybe (\target -> fmap ((,) target . Integer.toNaturalSaturating) (amountFor target)) targets
        offered = ListUtils.nubOrd (kind : alternatives)
    -- PutCounters.alternatives: the controller's kind for each permanent, every
    -- one chosen before any counter lands (CR 608.2d), FILTERED, NOT TRUSTED
    -- (Game.chooseAmong), and not asked where one kind is offered. A kind the
    -- permanent can't have is no option (CR 608.2d), proved by the scenario
    -- counter-restriction/cr-608-2d-assaultron-dominator-is-not-offered-the-counter-blightbeetle-forbids.
    Traversable.for amounts $ \(target, n) ->
      fmap (\picked -> ((target, Maybe.fromMaybe kind picked), n)) (Game.chooseAmong (\decider who -> Prompt.ChooseCounterKind decider who (CounterKindFor.PlacedOn target)) controller (filter (Event.takes gs target) offered))
  -- Parts putting one kind on one permanent are one placement of the sum
  -- (docs/decisions/a-dragon-chosen-for-two-colours-gets-its-counters-in-one-placement.md),
  -- and every kind on it is one event (Event.putCountersTogether),
  -- so Hardened Scales adds one counter to a River Heralds' Boon whose two
  -- targets are one Merfolk (CR 614.5). The scenario
  -- river-heralds-boon-on-one-merfolk-is-one-placement-under-hardened-scales
  -- proves it.
  let summed = Map.fromListWith (Map.unionWith (+)) (fmap (\((target, placedKind), n) -> (target, Map.singleton placedKind n)) asked)
      placements = Maybe.mapMaybe (\target -> fmap ((,) target) (Map.lookup target summed)) (ListUtils.nubOrd (fmap (fst . fst) asked))
  -- ONE event group for every part's PLACEMENTS (CR 608.2f), so an EachBatch
  -- TriggerCondition.CountersChange fires once for the sweep (CR 603.2c). A
  -- per-placement CR 614 replacement opportunity is not a second event (CR
  -- 616.1g). Only where something is placed, so an instruction placing no
  -- counters spends no group.
  --
  -- The cause is Event.resolvingCounterCause's: Sphinx-Bone Wand's "you may
  -- put a charge counter" is CR 118.12's cost, and no effect. Its player is
  -- the one PutCounters.putter names (CR 608.2c). A putter naming nobody, or
  -- several where no printing writes one, puts nothing (Common.oneSeat).
  --
  -- One member's part of a loop's placement is put with every other's as the
  -- pass ends (Common.poolFor), and binds nothing.
  gs <- State.get
  mCause <- traverse (State.gets . Event.resolvingCounterCause) (maybe (Just controller) (Common.oneSeat legal resolving source controller gs) mPutter)
  placed <- case (mCause, Scratch.loopPool (GameState.scratch gs)) of
    (Just cause, Just (LoopPool.Counters earlier)) ->
      [] <$ State.modify' (Common.setPool (Just (LoopPool.Counters (earlier <> Seq.fromList (fmap (fmap (Map.singleton cause)) placements)))))
    (Just cause, _)
      | not (Foldable.null placements) -> do
          landed <- Event.simultaneously (Event.putCountersTogether totalAtMost cause placements)
          pure (filter ((> 0) . snd) (zip (fmap fst placements) (fmap Foldable.sum landed)))
    _ -> pure []
  -- PutCounters.slot: the recipients the funnel settled at least one counter
  -- on, and beside them the counters it settled in all, so Guinan, Ancient
  -- Advisor counts what a Hardened Scales added (CR 614.16). On `resolving`
  -- alone, never the source, so a later activation that places nothing reads
  -- no stale total. Each recipient's own settled count rides as the slot's
  -- division, read as Quantity.Share (the scenario
  -- shambling-swarm-removes-the-counters-vorinclex-doubled).
  Foldable.for_ mSlot $ \slot ->
    Monad.unless (Foldable.null placed) . State.modify' . Common.overHolderBindings resolving . Map.insert slot $
      (Binding.toObjects (Seq.fromList (fmap fst placed)))
        { Binding.Type.amount = Just (toInteger (Foldable.sum (fmap snd placed))),
          Binding.Type.division = Just (Map.fromListWith (+) (fmap (Bifunctor.first Recipient.ToObject) placed))
        }

-- CR 608.2d: the chooser picks which of the objects the ref names get a part
-- and how much, each chosen one at least one, the whole amount handed out.
-- Untargeted, so the set is swept as this instruction is reached (CR 608.2c).
-- Bound as a group carrying its division (Quantity.Share). "Any number"
-- includes none (CR 107.1c), so one candidate is asked about too, unless one
-- must be chosen (Divide.fewest). A zero amount, no candidate, no seat or none
-- chosen divides nothing and binds nothing.
divide :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Divide.Divide -> Game.Type.Game ()
divide resolving source controller legal (Divide.MkDivide quantity among chooser fewest slot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      candidates = ListUtils.nubOrd (Slots.objectRefObjects legal resolving controller source gs among)
  case (Quantity.evaluateFor viewOf context gs resolving source quantity, NonEmpty.nonEmpty candidates) of
    (Just n, Just offered) | n > 0 -> do
      asked <- Common.askedChooser resolving source controller legal chooser
      Foldable.for_ asked $ \pid -> do
        let total = Integer.toNaturalSaturating n
            -- An uncountable fewest asks for none (CR 107.2).
            needed = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs resolving source fewest)
            fallback = Map.singleton (NonEmpty.head offered) total
        division <- case offered of
          _ :| [] | needed > 0 -> pure fallback
          _ -> do
            now <- State.get
            answer <- Game.choose (Prompt.ChooseDistribution (Decide.deciderFor pid now) pid source needed total offered)
            -- An answer that does not divide the total among offered
            -- objects takes the replay default rather than a repair. A
            -- regression fence, not a proved behaviour: the scenario runner
            -- refuses an unoffered answer before it reaches here.
            pure (if Common.distributes needed total offered answer then answer else fallback)
        let members = filter (\x -> Map.member x division) candidates
            binding = (Binding.toObjects (Seq.fromList members)) {Binding.Type.division = Just (Map.mapKeys Recipient.ToObject division)}
        Monad.unless (Foldable.null members) $
          State.modify' (Common.overHolderBindings resolving (Map.insert slot binding))
    _ -> pure ()

putCountersFrom :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PutCountersFrom.PutCountersFrom -> Game.Type.Game ()
putCountersFrom resolving source controller legal (PutCountersFrom.MkPutCountersFrom fromSlot kind ref mPutter) = do
  gs <- State.get
  -- CR 122.8: put the counters the `from` object HAD onto every permanent the
  -- ref names. A PUT and nothing else, so none of the CR 122.5 arm's
  -- impossibilities apply: the first object's counters ceased to exist as it
  -- changed zones (CR 122.2), and what is read is the tally
  -- (Common.countersHad).
  let viewOf = Slots.effectViewOf resolving source legal gs
      -- CR 608.2c: the set is swept as this instruction is reached, and an
      -- illegal slot (CR 608.2b) or a player recipient answers with nobody.
      targets = Slots.objectRefObjects legal resolving controller source gs ref
      tally = Common.countersHad viewOf resolving legal gs fromSlot kind
  -- ONE event for the placements, the PutCounters arm's Event.simultaneously
  -- bracket and its reasons (CR 608.2f), spent only when something crosses.
  -- Put by the player `putter` names (CR 608.2c), the PutCounters arm's reading:
  -- the scenario bold-plagiarist-s-copied-counters-are-put-by-the-opponent
  -- proves it.
  Monad.unless (Map.null tally) . Foldable.for_ (maybe (Just controller) (Common.oneSeat legal resolving source controller gs) mPutter) $ \pid ->
    Event.simultaneously $
      Event.putCountersTogether Nothing (CounterCause.ByEffect pid) (fmap (\target -> (target, tally)) targets)

-- CR 122.6: one counter of each kind `among` names, on what `ref` names: the
-- kinds on its permanents, those its trigger event bound, or the keyword
-- counters of its objects' keywords
-- (docs/decisions/whether-kathrils-hexproof-counters-go-on-one-creature.md).
-- The kinds are read once, as the instruction is reached (CR 608.2h).
--
-- `ref` is asked once per kind, in ascending kind order, every choice made
-- before any counter lands (CR 608.2d). A permanent that can't take the kind
-- is no option, proved by the scenario
-- kathril-aspect-warper-puts-a-counter-for-each-hexproof-variant-in-the-graveyard.
-- Then ONE CR 608.2f bracket, the PutCounters arm's.
--
-- KindsPut.OneChosen asks for one of the kinds, unasked at one; the pick is a
-- counter to look at and not one to put, so a kind nothing can take is
-- offered. KindsPut.MayEach offers each permanent, kind by kind, that kind or
-- an alternative, whichever it can take, or none; a kind taken twice is one
-- placement of the sum
-- (docs/decisions/a-dragon-chosen-for-two-colours-gets-its-counters-in-one-placement.md).
-- The scenarios contractual-safeguard-*, aven-courier-* and bribe-taker-*
-- prove them.
putCounterOfEachKind :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PutCounterOfEachKind.PutCounterOfEachKind -> Game.Type.Game ()
putCounterOfEachKind resolving source controller legal chosen (PutCounterOfEachKind.MkPutCounterOfEachKind among put onlyLacking ref mTally) = do
  gs <- State.get
  let present = Set.toAscList $ case among of
        CounterKindsFrom.KindsOn objects -> foldMap (Set.fromList . Common.objectKinds gs) (Slots.objectRefObjects legal resolving controller source gs objects)
        CounterKindsFrom.KindsBound slot -> foldMap Map.keysSet (Binding.kindsOf slot (Slots.resolvingBindings resolving gs))
        CounterKindsFrom.KeywordsOn designator objects -> Set.fromList (fmap CounterKind.Keyword (Common.keywordsNamed designator gs (Slots.objectRefObjects legal resolving controller source gs objects)))
      -- What a permanent may be given for a kind (CR 608.2d).
      offeredFor kind = case put of
        KindsPut.Every -> [kind]
        KindsPut.MayEach alternatives -> ListUtils.nubOrd (kind : alternatives)
        KindsPut.OneChosen -> [kind]
      lacks kind target = not (onlyLacking && Foldable.elem kind (Common.objectKinds gs target))
      each kind target = case put of
        KindsPut.Every -> pure (Just (target, kind))
        KindsPut.MayEach _ ->
          fmap ((,) target)
            <$> Game.mayChooseAmong (\decider who -> Prompt.ChooseCounterOrNone decider who Nothing target) controller (filter (\offered -> Common.takesAnyOf gs [offered] target) (offeredFor kind))
        KindsPut.OneChosen -> pure (Just (target, kind))
  kinds <- case put of
    KindsPut.Every -> pure present
    KindsPut.MayEach _ -> pure present
    KindsPut.OneChosen -> Foldable.toList <$> Game.chooseAmong (\decider who -> Prompt.ChooseCounterKind decider who (CounterKindFor.CopiedBy source)) controller present
  picks <- fmap Foldable.concat . Traversable.for kinds $ \kind -> do
    targets <- Common.askingObjects (Common.Possible State.get (\oid board -> Common.takesAnyOf board (offeredFor kind) oid)) (Just kind) resolving source controller legal chosen ref
    Maybe.catMaybes <$> Traversable.for (filter (lacks kind) targets) (each kind)
  cause <- State.gets (Event.resolvingCounterCause controller)
  landed <-
    if Foldable.null picks
      then pure []
      else
        Event.simultaneously . Event.putCountersTogether Nothing cause . Map.toList $
          Map.fromListWith (Map.unionWith (+)) (fmap (\(target, kind) -> (target, Map.singleton kind 1)) picks)
  -- What the funnel settled, so a Doubling Season's counters count (CR 614.16),
  -- bound at zero too: a later instruction sums several of these.
  Foldable.for_ mTally $ \tally -> State.modify' (Common.bindAmountSlot resolving tally (Foldable.sum (fmap Foldable.sum landed)))

-- CR 201.4: the players the PlayerRef names each name a card, in APNAP order
-- (CR 101.4). The names are stamped on the SOURCE (CR 113.7), each under its
-- chooser, in the ObjectChoices.names CR 614.1c's as-enters twin writes, for a
-- later clause of the same resolution to read (Parun.Engine.Filter's
-- HasChosenName).
--
-- Without an `among` slot the prompt is raised unconditionally, since CR
-- 201.4's offer is every card in the Oracle card reference, and the answer is
-- not filtered HERE: the engine holds no reference to judge it against.
-- Parun.Interpreter.policingCardNames does, for this arm and the entry twin
-- alike.
--
-- CR 607.2d: whether the names replace those the source already carries is the
-- instruction's (ChooseCardName.earlier). "The chosen name" is the last alone,
-- so a second activation of Petra Sphinx forgets the first's; "a name chosen
-- for this enchantment" is any, so Day of the Moon's join.
chooseCardName :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ChooseCardName.ChooseCardName -> Game.Type.Game ()
chooseCardName resolving source controller legal (ChooseCardName.MkChooseCardName ref restriction among selection earlier) = do
  gs <- State.get
  -- CR 201.4a: a slot confines the offer to the names of its cards the
  -- restriction admits (Alhammarret, High Arbiter), Common.chooseNameAmong's
  -- list. Every face's name, each judged by that face alone off the printed
  -- card, since CR 201.4a reads Oracle text: CR 201.4b/d and 716.5, so an
  -- Adventure's name is offered and a land back face is not. data/scenarios'
  -- Alhammarret scenarios prove it.
  confined <- Traversable.for among $ \slot -> do
    members <- Common.fromAmongMembers legal resolving legal slot
    g <- State.get
    let context = Slots.effectContext g resolving controller source legal (Slots.slotBindings resolving g)
        nameable card = fmap Face.name (filter (\face -> Filter.matches context ((Projection.viewOfCard face) {Filter.doubleFaced = Card.isDoubleFaced card}) restriction) (NonEmpty.toList (Card.Type.faces card)))
    pure (Set.toList (Set.fromList (foldMap nameable (Maybe.mapMaybe (\x -> Game.cardOf x g) (Common.stillPresent g members)))))
  -- CR 101.4b: each chooser is told the names the choosers before them chose.
  -- No test reads the payload here; Null Chamber's entry twin in
  -- Parun.Engine.Event.Core is the proven one.
  --
  -- At random, the name is drawn among the names a choice would offer, the
  -- confined list or every name of the Oracle card reference the restriction
  -- admits (Prompt.ReferenceNames' Choosable reading, CR 201.4b-f), and looked
  -- up as a chosen name is. That reference is the interpreter's registry (CR
  -- 108.1, Parun.Interpreter.lookingUpCards), so a card the host loads no file
  -- for is one randomness cannot name. Discord, Lord of Disharmony's scenarios
  -- prove the draw.
  --
  -- CR 800.4g: another player names a card for one who has left.
  let ask made named = Players.answering controller source named >>= maybe (pure made) (askSeat made)
      askSeat made chooser = do
        g <- State.get
        picked <- case (selection, confined) of
          (CardSelection.ByChoice, Nothing) -> fmap Just (Game.choose (Prompt.ChooseCardName (Decide.deciderFor chooser g) chooser source restriction made) >>= Game.lookUpChosenName)
          (CardSelection.ByChoice, Just names) -> Common.chooseNameAmong chooser source made names
          (CardSelection.AtRandom, _) -> do
            names <- maybe (Game.ask (Prompt.ReferenceNames NameReading.Choosable restriction)) pure confined
            drawn <- Game.drawAmong Prompt.RandomCard (ListUtils.nubOrd names)
            traverse Game.lookUpChosenName drawn
        pure (maybe made (\name -> made |> (chooser, name)) picked)
  picked <- fmap (Map.fromList . fmap (fmap Set.singleton) . Foldable.toList) (Foldable.foldlM ask Seq.empty (Common.apnapDecidersOf ref legal resolving source controller gs))
  -- CR 101.3: a reference naming NOBODY skips the write, since assigning the
  -- empty set would clear a name an earlier instruction chose.
  --
  -- A source that has LEFT its zone gets the names on its last known
  -- information instead (CR 608.2h), where Game.choiceWithLastKnown reads them
  -- back (Conundrum Sphinx's CR 608.2h scenario under data/scenarios).
  let record standing = case earlier of
        EarlierChoices.Forgotten -> picked
        EarlierChoices.Kept -> Map.unionWith Set.union picked (Maybe.fromMaybe Map.empty standing)
  Monad.unless (Map.null picked) $
    State.modify' (Game.recordChoice Chosen.Names (Game.readingAcquisition resolving source gs source) (Just . record) source)
  -- CR 608.2d: each name announced.
  Foldable.for_ (Map.toList picked) $ \(chooser, names) -> Event.announce chooser source (fmap AnnouncedChoice.MkName (Set.toList names))

-- CR 608.2d: one seat's quality through Event.chooseQuality, or each player's
-- word (Event.chooseWordEach) or subtype (Event.chooseSubtypeEach). Written to
-- the SOURCE under the acquisition its reader asks for (CR 607.5), and read
-- back by the next instruction's freeze (Projection.freezeQuantities), so a
-- later activation's choice rewrites the field without reaching an effect
-- already stored. The scenario
-- cr-608-2d-persecute-discards-the-cards-of-the-color-chosen-as-it-resolves
-- proves a spell's read.
--
-- A permanent's ability keeps the choice only where another of its abilities
-- refers to it (ChooseQuality.linked, CR 607.2d); otherwise
-- Common.endOwnChoices ends it with the resolution.
chooseQuality :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ChooseQuality.ChooseQuality -> Game.Type.Game ()
chooseQuality resolving source controller legal choice = do
  gs <- State.get
  -- CR 205.3m / 608.2h: a slot confines the offer to the family's subtypes its
  -- objects have, a spell that has left the stack answering as it last was;
  -- where they have none there is nothing to choose (CR 609.3).
  confined <- case (ChooseQuality.among choice, ChooseQuality.quality choice) of
    (Just slot, ChosenQuality.Subtype subtypes) -> do
      members <- Common.fromAmongMembers legal resolving legal slot
      let offered subtype = Subtype.Engine.inFamily (SubtypeChoice.family subtypes) subtype && maybe True (Foldable.elem subtype) (SubtypeChoice.among subtypes)
          had = foldMap Filter.subtypes (Maybe.mapMaybe (Slots.effectViewOf resolving source legal gs) members)
      pure (fmap (\offers -> ChosenQuality.Subtype subtypes {SubtypeChoice.among = Just offers}) (NonEmpty.nonEmpty (Set.toList (Set.filter offered had))))
    (_, quality) -> pure (Just quality)
  let acquisition = Game.readingAcquisition resolving source gs source
      seats ref = Common.apnapDecidersOf ref legal resolving source controller gs
  Foldable.for_ confined $ \offer -> case (ChooseQuality.chooser choice, offer) of
    (QualityChooser.EachPlayer ref distinct, ChosenQuality.Word offered) -> Event.chooseWordEach (seats ref) (ChooseQuality.secret choice) distinct offered acquisition source
    (QualityChooser.EachPlayer ref _, quality@ChosenQuality.Subtype {}) -> Event.chooseSubtypeEach (seats ref) quality (Slots.resolvingAbilityName resolving gs) acquisition source
    -- Menacing Ogre's "each player secretly chooses a number", Expert-Level
    -- Safe's "you and target opponent each secretly choose".
    (QualityChooser.EachPlayer ref ChoiceDistinct.MayRepeat, ChosenQuality.Number least most CardSelection.ByChoice ChoiceDistinct.MayRepeat)
      | ChooseQuality.secret choice -> Event.chooseNumberEach (seats ref) least most acquisition source
    -- Unprinted (ChooseQuality.chooser): each player choosing another quality.
    (QualityChooser.EachPlayer _ _, _) -> pure ()
    -- CR 608.2d: the one seat the reference names, CR 800.4g's substitute
    -- for a departed one (Common.askedChooser); announced, unless secret.
    --
    -- Unprinted: a ref naming several seats, which askedChooser narrows to
    -- one the controller picks, or skips. Parun.EffectLintSpec's
    -- "a ChooseQuality chooser names one seat" keeps it out of card data.
    (QualityChooser.Player ref, quality) -> do
      asked <- Common.askedChooser resolving source controller legal ref
      Foldable.for_ asked $ \chooser -> do
        chosen <- Event.chooseQuality quality chooser (Slots.resolvingAbilityName resolving gs) acquisition source
        Monad.unless (ChooseQuality.secret choice) (Event.announce chooser source chosen)
        Monad.when (ChooseQuality.secret choice) . Foldable.for_ chosen $ \secret ->
          Event.recordSecretChoice acquisition (SecretChoice.MkSecretChoice chooser source secret)

-- CR 400.11c: the resolving controller, CR 109.5's "you", reveals a card they
-- own from outside the game matching the filter and puts it into their hand
-- (Burning Wish). The SOURCE goes along only for the filter's context (CR
-- 113.7).
fromOutsideTheGame :: ObjectId.ObjectId -> PlayerId.PlayerId -> FromOutsideTheGame.FromOutsideTheGame -> Game.Type.Game ()
fromOutsideTheGame source controller payload = Event.bringInto payload source controller

-- CR 608.2n: "Exile Burning Wish" -- the resolving SPELL goes to exile as this
-- instruction runs. finishSpell's move afterwards finds nothing, CR 400.7
-- having minted a fresh incarnation in exile.
--
-- The faceOf gate makes an ability inert here: exiling CR 405.1's ability
-- object would take it off the stack in the middle of its own resolution.
exileThisSpell :: Settle.Settle -> ObjectId.ObjectId -> Game.Type.Game ()
exileThisSpell settle resolving = do
  gs <- State.get
  Monad.when (Maybe.isJust (Game.faceOf resolving gs)) (Event.changeZone settle resolving Zone.Exile)

-- CR 122: PutCounters' mirror, deliberately NOT through a CR 614.16 gate,
-- which is about placing.
--
-- CR 608.2f: one instruction on every permanent the ref names, inside one
-- event group. The quantity is read once (CR 608.2h); an illegal slot (CR
-- 608.2b) or a player recipient names nothing.
removeCounters :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> RemoveCounters.RemoveCounters -> Game.Type.Game ()
removeCounters resolving source controller legal (RemoveCounters.MkRemoveCounters kind quantity ref mTally) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      targets = Slots.objectRefObjects legal resolving controller source gs ref
      -- HOW MANY, read per recipient against the one pre-effect state,
      -- PutCounters' amountFor, so a division's part (Quantity.Share) is each
      -- member's own: Shambling Swarm's delayed removal reads what its
      -- placement settled on each creature. An unevaluable quantity removes
      -- nothing from that recipient (the powerOf posture).
      amountFor target =
        let sharing = context {Filter.shares = Binding.sharesOf (Recipient.ToObject target) (Slots.slotBindings resolving gs)}
         in fmap Integer.toNaturalSaturating (Quantity.evaluateFor viewOf sharing gs resolving source quantity)
      asked = Maybe.mapMaybe (\target -> fmap ((,) target) (amountFor target)) targets
      -- What the card's "that much" reads is the number that ACTUALLY came
      -- off, so it is measured against what was there rather than against
      -- the instruction's own number -- Event.removeCounters saturates at
      -- the count on the object, and an "all" written as a stale reading
      -- would otherwise bind more than it removed. Read BEFORE the removal,
      -- there being nothing left to count after it.
      present target = Map.findWithDefault 0 kind (CounterRestriction.removable gs target)
      removing = filter ((> 0) . snd) asked
  Monad.unless (Foldable.null removing) (Event.simultaneously (Foldable.for_ removing (\(target, n) -> Event.removeCounters (Just controller) target kind n)))
  -- Bound even where nothing came off, which is the answer "that much"
  -- wants: Ashling the Pilgrim with no counters deals 0 damage rather
  -- than leaving the clause unanswered, and where nothing is named. Unbound
  -- for an unevaluable quantity.
  let evaluable = if Foldable.null targets then Maybe.isJust (Quantity.evaluateFor viewOf context gs resolving source quantity) else not (Foldable.null asked)
  Monad.when evaluable . Foldable.for_ mTally $ \tally ->
    State.modify' (Common.bindAmountSlot resolving tally (Foldable.sum (fmap (\(target, n) -> min n (present target)) asked)))

removeCountersAmong :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> RemoveCountersAmong.RemoveCountersAmong -> Game.Type.Game ()
removeCountersAmong resolving source controller legal (RemoveCountersAmong.MkRemoveCountersAmong count fromRef which mTally) = do
  -- CR 608.2d: the resolving controller divides the removal among the
  -- permanents the ObjectRef names that carry the kind, through the cost
  -- side's division prompts (Parun.Engine.Cost's RemoveCounters arm). An
  -- answer that does not add up is not repaired into another choice: it takes
  -- the least the card allows.
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      permanents = Slots.objectRefObjects legal resolving controller source gs fromRef
      decider = Decide.deciderFor controller gs
      asked quantity = case Quantity.evaluateFor viewOf context gs resolving source quantity of
        Just n | n > 0 -> Integer.toNaturalSaturating n
        _ -> 0
  removed <- case which of
    WhichCounters.OfKind kind -> do
      let offered = Common.carrying gs kind permanents
      division <- case count of
        RemovalCount.Exactly quantity
          -- CR 609.3 where fewer are there than the card names, which a "may"
          -- never reaches (effectIsImpossible); elided where the division is the
          -- only one.
          | Foldable.sum offered <= asked quantity || Map.size offered == 1 -> pure (Cost.fillInOrder (asked quantity) offered)
          | otherwise -> do
              answer <- Game.choose (Prompt.ChooseCounterRemovalAmong decider controller source (asked quantity) offered)
              pure (if Cost.dividesRemoval (asked quantity) offered answer then answer else Cost.fillInOrder (asked quantity) offered)
        RemovalCount.UpTo quantity
          | asked quantity == 0 || Map.null offered -> pure Map.empty
          | otherwise -> do
              answer <- Game.choose (Prompt.ChooseCounterRemovalUpTo decider controller source (asked quantity) offered)
              pure (if Foldable.sum answer <= asked quantity && Cost.withinOffer offered answer then answer else Map.empty)
        RemovalCount.AnyNumber
          | Map.null offered -> pure Map.empty
          | otherwise -> do
              answer <- Game.choose (Prompt.ChooseCounterRemovalAtLeast decider controller source 0 offered)
              pure (if Cost.withinOffer offered answer then answer else Map.empty)
        RemovalCount.All -> pure offered
      Foldable.for_ (Map.toList (Map.filter (> 0) division)) (\(permanent, taken) -> Event.removeCounters (Just controller) permanent kind taken)
      pure (Foldable.sum division)
    -- CR 122.1: with no kind named, the division is by kind as well, through
    -- the cost side's mixed prompt: at an exact count (Spinal Parasite), at a
    -- floor of zero for "any number" (Eventide's Shadow), under a ceiling for
    -- "up to" (Mabel, Bitter Recluse), and "all" (Suncleanser) takes every
    -- kind with nothing to divide.
    WhichCounters.OfAnyKind -> do
      let offered = Common.removableAmong gs which permanents
          -- CR 122.1: a player the slot names carries counters too (Price of
          -- Betrayal's "or opponent"), divided through the player prompt.
          carried = Common.removableFromPlayers gs legal which fromRef
          -- An answer that does not add up takes the default division, the
          -- one-kind arm's posture: none under a ceiling or a floor of zero.
          divideMixed spread owed = do
            division <- case Cost.onlyMixedDivision spread owed offered of
              Just only -> pure only
              Nothing -> do
                answer <- Game.choose (Prompt.ChooseMixedCounterRemoval decider controller source spread owed offered)
                pure (if Cost.dividesMixedRemoval spread owed offered answer then answer else Cost.fillMixedInOrder spread owed offered)
            let flat = Cost.flattenMixed division
            Foldable.for_ (Map.toList flat) (\((permanent, kind), taken) -> Event.removeCounters (Just controller) permanent kind taken)
            pure (Foldable.sum flat)
          takeFromPlayers division = Foldable.foldlM (\total ((pid, kind), taken) -> (total +) <$> State.state (Event.removePlayerCounters kind pid taken)) 0 (Map.toList (Cost.flattenMixed division))
          dividePlayers spread owed = do
            division <- case Cost.onlyMixedDivision spread owed carried of
              Just only -> pure only
              Nothing -> do
                answer <- Game.choose (Prompt.ChoosePlayerCounterRemoval decider controller source spread owed carried)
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
          Foldable.for_ (Map.toList offered) (\(permanent, kinds) -> Foldable.for_ (Map.toList kinds) (uncurry (Event.removeCounters (Just controller) permanent)))
          fromPlayers <- takeFromPlayers carried
          pure (Foldable.sum (fmap Foldable.sum offered) + fromPlayers)
        RemovalCount.Exactly quantity -> divideAll CounterSpread.FromAmong (asked quantity)
  -- Bound even where nothing came off, Effect.RemoveCounters' posture.
  Foldable.for_ mTally $ \tally -> State.modify' (Common.bindAmountSlot resolving tally removed)

moveCounters :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> MoveCounters.MoveCounters -> Game.Type.Game ()
moveCounters resolving source controller legal (MoveCounters.MkMoveCounters fromRef kinds mSlot toRef) = do
  -- CR 122.5: move counters off each permanent `from` names onto those `to`
  -- names. `kinds` holds who settles which kinds and how many. ATOMIC, so every
  -- impossibility the rule names is checked BEFORE either half runs; this is
  -- not a RemoveCounters followed by a PutCounters.
  --
  -- The third impossibility is a PROHIBITION (Parun.Engine.CounterRestriction),
  -- not a CR 614.16 row, and is asked PER KIND: a refused kind stays where it
  -- is and every other kind still crosses.
  --
  -- The halves go through Event.removeCounters and Event.putCounters, so both
  -- crossings are recorded (CR 122.7), and batch DIFFERENTLY: one removal per
  -- kind PER FIRST OBJECT, one placement PER DESTINATION (CR 608.2f).
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      -- CR 122.5's SECOND side, swept exactly as the first is and by the same
      -- reader: an ObjectRef, so a slot naming one target is one destination
      -- (CR 608.2b's re-read inside objectRefObjects), a slot bound to a group
      -- is every member of it, and Forgotten Ancient's "other creatures" is
      -- ObjectRef.EachMatching's battlefield fold.
      recipients = Slots.objectRefObjects legal resolving controller source gs toRef
      -- HOW MANY of the appropriate kind the card asks for -- Black Panther,
      -- Wakandan King's "all +1/+1 counters", written as the count of that kind
      -- on the object the `from` slot names. Zero for CR 107.2's undeterminable
      -- count and CR 107.1b's negative one alike, freezeRiders' posture.
      askedFor quantity = case Quantity.evaluateFor viewOf context gs resolving source quantity of
        Just n | n > 0 -> Integer.toNaturalSaturating n
        _ -> 0
      -- CR 122.5's pair, performed once per object the FIRST side names:
      -- Spike Cannibal's "from all creatures" sweeps a group, and every
      -- member is its own pair against the one destination, with the rule's
      -- four impossibilities asked afresh for each.
      movePair to from = case from of
        _
          -- "This may occur if the first and second objects are the same object".
          | Common.movablePair gs from to ->
              -- "... or if either object is no longer in the correct zone": the
              -- battlefield, every producer in data/cards/ naming permanents on
              -- both sides. The read also catches a phased-out `from`, which is
              -- off GameState.battlefield still bearing its counters (CR
              -- 702.26d): data/scenarios/move-counter's cr-702-26b scenario
              -- proves it, and its
              -- an-artifact-sacrificed-in-response-to-its-own-trigger-moves-nothing
              -- CR 122.2's.
              --
              -- "... if the first object doesn't have the appropriate kind of
              -- counter on it". `onFrom` also leaves out a kind that can't be
              -- removed (CR 101.2; Fear of Sleep Paralysis's ruling of
              -- 2024-09-20) and one the destination refuses.
              let onFrom = Common.movableCounters gs from to
                  -- CR 609.3 for a count larger than the object has. The clamp
                  -- is load-bearing: Event.removeCounters saturates where
                  -- Event.putCounters does not, so an unclamped pair would
                  -- place more counters than it took off.
                  -- data/scenarios/move-counter's "an answer asking for more
                  -- counters than the permanent has" case proves it. It also
                  -- subsumes CR 122.5's second impossibility, a kind the first
                  -- object does not have
                  -- (cr-122-5-simic-guildmage-moves-no-counter-off-a-creature-without-one).
                  --
                  -- The REMOVAL half alone, reporting per kind what it took
                  -- off THIS first object. The placement half happens once for
                  -- the whole instruction, below the sweep (CR 608.2f): one
                  -- placement of nine is one CR 614.16 opportunity and one CR
                  -- 122.7 arrival, where three placements are three of each.
                  move kind asked =
                    let taken = min asked (Map.findWithDefault 0 kind onFrom)
                     in if taken == 0
                          then pure Map.empty
                          else do
                            Event.removeCounters (Just controller) from kind taken
                            pure (Map.singleton kind taken)
               in case kinds of
                    -- "Move all counters": every kind the first object has, the whole
                    -- tally of each, with nothing asked and nothing to name. Ascending
                    -- (Map.toList), so a transcript is deterministic, and SUMMED,
                    -- since "moved this way" counts counters and not kinds.
                    MovedKinds.Every -> fmap (Map.unionsWith (+)) (traverse (uncurry move) (Map.toList onFrom))
                    -- The card named the kind, so the appropriate kind is that one
                    -- and NOTHING is asked: a prompt offering the single option the
                    -- card already settled would be the engine putting a decision
                    -- where the rules leave none.
                    MovedKinds.Named wanted quantity -> move wanted (askedFor quantity)
                    -- Spike Cannibal's "move all +1/+1 counters": the card named
                    -- the kind and asks nothing, Named's reason, and the count is
                    -- the whole tally THIS first object bears rather than a number
                    -- the sentence evaluates once. `onFrom` already dropped a kind
                    -- the destination refuses, so a wanted kind missing from it
                    -- answers zero and nothing crosses.
                    MovedKinds.EveryOfKind wanted -> move wanted (Map.findWithDefault 0 wanted onFrom)
                    -- No kind named: the kinds actually on it ARE the candidates, so
                    -- an object bearing none -- or bearing only kinds the
                    -- destination refuses -- leaves nothing to move and nothing to
                    -- ask. Ascending (Map.keys), so a transcript is deterministic.
                    --
                    -- The whole count comes out of the ONE kind picked; the sweep
                    -- behind that is Parun.Types.MovedKinds' haddock.
                    MovedKinds.Chosen quantity ->
                      -- A count of zero moves nothing and ASKS nothing: the prompt
                      -- below picks which kind crosses, and no kind crossing makes
                      -- that a question whose answer cannot matter. A REGRESSION
                      -- FENCE, not a proven behaviour -- the one producer reaching
                      -- THIS arm has a literal count of one, so a mutation dropping
                      -- this guard leaves the suite green.
                      let asked = askedFor quantity
                       in if asked == 0
                            then pure Map.empty
                            else do
                              -- Through Game.chooseAmong: one kind on the object
                              -- leaves nothing to decide.
                              picked <- Game.chooseAmong (\decider who -> Prompt.ChooseCounterKind decider who (CounterKindFor.MovedBetween from to)) controller (Map.keys onFrom)
                              maybe (pure Map.empty) (\x -> move x asked) picked
                    -- Resourceful Defense's "move any number of counters": ONE
                    -- prompt asks for both kind and count, and the answer may
                    -- spread across kinds. Ascending (Map.toList), so a
                    -- transcript is deterministic.
                    --
                    -- An object with no movable kind asks nothing. Everywhere
                    -- else the prompt IS raised, a lone counter included,
                    -- because "any number" includes none.
                    MovedKinds.AnyNumber ->
                      if Map.null onFrom
                        then pure Map.empty
                        else do
                          answer <- Game.choose (Prompt.ChooseMovedCounters (Decide.deciderFor controller gs) controller from to onFrom)
                          -- FILTERED, NOT TRUSTED, in `move` rather than here: it
                          -- already reads `onFrom` for the count, so a kind the object
                          -- does not have -- or one the destination refuses, which
                          -- `onFrom` dropped -- answers zero and moves nothing, and a
                          -- count above what the object holds is clamped to it. A
                          -- filter written here as well would have no observer.
                          fmap (Map.unionsWith (+)) (traverse (uncurry move) (Map.toList answer))
                    -- Goldberry, River-Daughter's "move one or more counters":
                    -- AnyNumber's question with the empty answer struck out.
                    -- Its own prompt, because an answerer that cannot see the
                    -- floor cannot answer within it. An object with no movable
                    -- kind moves nothing and asks nothing (CR 122.5).
                    MovedKinds.AtLeastOne ->
                      if Map.null onFrom
                        then pure Map.empty
                        else do
                          answer <- Game.choose (Prompt.ChooseMovedCountersAtLeastOne (Decide.deciderFor controller gs) controller from to onFrom)
                          -- FILTERED, NOT TRUSTED. Map.intersectionWith clamps
                          -- here rather than leaving it to `move`, because the
                          -- floor has to be read off the answer AS FILTERED:
                          -- one naming only kinds that are not there moves
                          -- nothing. An answer that then still moves nothing
                          -- is repaired to one counter of the first kind
                          -- offered (Map.lookupMin, so a transcript is
                          -- deterministic).
                          let clamped = Map.filter (> 0) (Map.intersectionWith min answer onFrom)
                              floored =
                                if Map.null clamped
                                  then foldMap (\(kind, _) -> Map.singleton kind 1) (Map.lookupMin onFrom)
                                  else clamped
                          fmap (Map.unionsWith (+)) (traverse (uncurry move) (Map.toList floored))
                    -- Scrounging Bandar's "move any number of +1/+1 counters":
                    -- AnyNumber's prompt, raised over the ONE kind the card
                    -- named, and the answer FILTERED by reading only that kind
                    -- out of it. A first object bearing none of that kind
                    -- moves nothing and asks nothing (CR 122.5). Everywhere
                    -- else the prompt IS raised, a lone counter included.
                    MovedKinds.AnyNumberOfKind wanted ->
                      case Map.lookup wanted onFrom of
                        Nothing -> pure Map.empty
                        Just available -> do
                          answer <- Game.choose (Prompt.ChooseMovedCounters (Decide.deciderFor controller gs) controller from to (Map.singleton wanted available))
                          move wanted (Map.findWithDefault 0 wanted answer)
                    -- Goldberry, River-Daughter's "a counter of each kind not
                    -- on Goldberry": one counter of every kind the FIRST
                    -- object has that the SECOND does not, with nothing to
                    -- ask. Ascending (Map.keys), so a transcript is
                    -- deterministic.
                    --
                    -- `onTo` is read from the SAME pre-move snapshot as
                    -- `onFrom`: the kinds are settled once for the whole
                    -- sentence. Kinds the destination holds at zero count as
                    -- absent, Object.counters keeping a key whose counters
                    -- have all been removed.
                    MovedKinds.EachAbsentKind ->
                      let onTo = Map.filter (> 0) (maybe Map.empty Object.counters (Game.lookupObject to gs))
                          absent = Map.keys (Map.withoutKeys onFrom (Map.keysSet onTo))
                       in fmap (Map.unionsWith (+)) (traverse (\x -> move x 1) absent)
                    -- Takesies' "move up to one counter from each permanent":
                    -- one counter of whichever kind is picked, or none.
                    -- Ascending (Map.keys), so a transcript is deterministic.
                    -- The prompt is raised for a SINGLE candidate too, since
                    -- "up to one" includes none.
                    MovedKinds.UpToOneChosen ->
                      -- FILTERED, NOT TRUSTED: an answer naming a kind that is
                      -- not on the object is read as declining, which is
                      -- Chosen's filter under a wording where declining is
                      -- itself legal -- there the answer had to fall back to a
                      -- kind, since rule 122.5 moves a counter wherever it can.
                      Game.mayChooseAmong (\decider who -> Prompt.ChooseCounterOrNone decider who (Just from) to) controller (Map.keys onFrom)
                        >>= maybe (pure Map.empty) (\x -> move x 1)
        -- Rule 122.5's impossibilities above: THIS pair moves nothing and the
        -- others in the sweep are untouched, the rule's all-or-nothing being
        -- stated about one pair. A destination that resolves to no object at
        -- all -- an illegal slot at resolution (CR 608.2b), a player recipient
        -- -- never reaches here, `recipients` being empty instead.
        _ -> pure Map.empty
      -- movePair's sibling for a destination naming a GROUP (Forgotten
      -- Ancient). CR 122.5's four impossibilities are asked afresh for each
      -- recipient.
      --
      -- WHERE each counter goes is the player's (Prompt's
      -- ChooseDistributedMovedCounters), and the prompt's MoveSpread states
      -- the total the answer must reach: anything up to the offered tallies
      -- for "any number"; at least one counter under a floor; every counter
      -- where the card settles the batch, since CR 122.5 forbids removing a
      -- counter that has nowhere to land; that many of one kind where the
      -- player picks the kind; at most one under "up to one counter".
      --
      -- Unprinted: a group destination under MovedKinds.EachAbsentKind, which
      -- moves nothing here. Parun.EffectLintSpec's "no card moves counters
      -- onto a group under a kinds arm the distribution cannot ask" keeps it
      -- out of card data.
      distributePair candidates fromOne =
        -- Rule 122.5's first and fourth impossibilities, per recipient: the
        -- first object is not its own destination, and both ends are on the
        -- battlefield. A recipient failing either is not a pair this move can
        -- make and is simply not offered.
        let others = NonEmpty.filter (\to -> to /= fromOne && Set.member to (GameState.battlefield gs)) candidates
            -- Rule 122.5's third impossibility, asked of one pair at a time.
            takes kind to = not (CounterRestriction.prohibited CounterAct.Put to kind gs)
         in if not (Set.member fromOne (GameState.battlefield gs))
              then pure Map.empty
              else case others of
                [] -> pure Map.empty
                firstTo : moreTo ->
                  -- movePair's `onFrom` read across the whole group: a kind is
                  -- appropriate here if SOME recipient can take it. Which
                  -- recipient may take which kind is then asked again as the
                  -- answer is filtered below.
                  let onFrom =
                        Map.filterWithKey
                          (\kind _ -> Foldable.any (takes kind) others)
                          (CounterRestriction.removable gs fromOne)
                      ofKind wanted = Map.restrictKeys onFrom (Set.singleton wanted)
                      question = case kinds of
                        MovedKinds.AnyNumber -> Just (MoveSpread.AnyNumber, onFrom)
                        MovedKinds.AnyNumberOfKind wanted -> Just (MoveSpread.AnyNumber, ofKind wanted)
                        MovedKinds.AtLeastOne -> Just (MoveSpread.AtLeastOne, onFrom)
                        -- The batch the card settles, movePair's arms of the
                        -- same names read across the group: every kind's whole
                        -- tally, one kind's whole tally, and the named kind
                        -- clamped to what is there (CR 609.3).
                        MovedKinds.Every -> Just (MoveSpread.Exactly, onFrom)
                        MovedKinds.EveryOfKind wanted -> Just (MoveSpread.Exactly, ofKind wanted)
                        MovedKinds.Named wanted quantity -> Just (MoveSpread.Exactly, Map.filter (> 0) (fmap (min (askedFor quantity)) (ofKind wanted)))
                        -- Agent's Toolkit's "move a counter" read across the
                        -- group: one kind the player picks and that many of
                        -- it. A lone kind on the first object leaves only the
                        -- recipients to ask, so the batch is settled; a count
                        -- of zero asks nothing, movePair's Chosen arm.
                        MovedKinds.Chosen quantity -> case Map.toList onFrom of
                          [(kind, held)] -> Just (MoveSpread.Exactly, Map.filter (> 0) (Map.singleton kind (min (askedFor quantity) held)))
                          _
                            | askedFor quantity == 0 -> Nothing
                            | otherwise -> Just (MoveSpread.OneKind (askedFor quantity), onFrom)
                        -- Takesies' "up to one counter": one counter of any
                        -- kind onto any recipient, or none.
                        MovedKinds.UpToOneChosen -> Just (MoveSpread.UpToOne, onFrom)
                        MovedKinds.EachAbsentKind -> Nothing
                      -- Places `owed` counters of each kind on the first
                      -- recipient, in offered order, that takes that kind --
                      -- one exists for every kind `onFrom` kept.
                      topUp owed acc =
                        Map.foldrWithKey
                          ( \kind n placed -> case filter (takes kind) others of
                              to : _ | n > 0 -> Map.insertWith (Map.unionWith (+)) to (Map.singleton kind n) placed
                              _ -> placed
                          )
                          acc
                          owed
                      -- Every offered kind that one recipient alone can take:
                      -- a settled batch then has one legal distribution.
                      --
                      -- The `takes` reads here and in `topUp` are a regression
                      -- fence: no prohibition in the pool refuses a kind on one
                      -- recipient alone.
                      forced offered = Foldable.all (\kind -> Foldable.length (filter (takes kind) others) == 1) (Map.keys offered)
                      -- The first `n` counters of an allocation, recipients in
                      -- offered order and kinds ascending, so a transcript is
                      -- deterministic.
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
                              -- Nothing is asked of a settled batch whose
                              -- every counter has one place to land.
                              allocated <-
                                if spread == MoveSpread.Exactly && forced offered
                                  then pure (topUp offered Map.empty)
                                  else do
                                    answer <- Game.choose (Prompt.ChooseDistributedMovedCounters (Decide.deciderFor controller gs) controller fromOne spread offered (firstTo :| moreTo))
                                    -- FILTERED, NOT TRUSTED: an object that was not offered is
                                    -- dropped (the fold is over `others`), a kind that was not
                                    -- offered is dropped, a kind the recipient itself refuses is
                                    -- dropped, and the tallies are clamped in offered order to
                                    -- what the first object actually holds (CR 609.3's "only as
                                    -- much as possible"). Clamping in an order rather than
                                    -- proportionally is what keeps a transcript deterministic; an
                                    -- honest answer never reaches it.
                                    let step (remaining, acc) to =
                                          let wanted = Map.restrictKeys (Map.findWithDefault Map.empty to answer) (Map.keysSet offered)
                                              granted = Map.filter (> 0) (Map.mapMaybeWithKey (\kind n -> if takes kind to then Just (min n (Map.findWithDefault 0 kind remaining)) else Nothing) wanted)
                                           in (Map.differenceWith (\held n -> Just (held - n)) remaining granted, if Map.null granted then acc else Map.insert to granted acc)
                                        (unplaced, filtered) = Foldable.foldl' step (offered, Map.empty) others
                                    -- An answer outside the spread is then REPAIRED, Chosen's
                                    -- fallback posture: a floor answered with nothing takes one
                                    -- counter of the first kind offered (Map.lookupMin); a
                                    -- settled batch places what the answer left over, each onto
                                    -- the first recipient taking it; one kind keeps the lowest
                                    -- kind answered (else the first offered), capped and topped
                                    -- up to its count; and "up to one" keeps the first counter
                                    -- answered.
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
                              -- The REMOVAL half, once per kind for this first object
                              -- however many recipients share it: movePair's batching, CR
                              -- 608.2f's first branch. The placements are below the sweep
                              -- with the single-destination ones, and cannot batch across
                              -- recipients, an arrival being on one object.
                              Foldable.for_ (Map.toList (Map.unionsWith (+) (Map.elems allocated))) $ \(kind, n) ->
                                Monad.when (n > 0) (Event.removeCounters (Just controller) fromOne kind n)
                              pure allocated
  -- The FIRST side is swept as this instruction is reached (CR 608.2c), and the
  -- removals run in the sweep's order, which only keeps a transcript
  -- deterministic. objectRefObjects takes EVERY recipient a slot holds, so
  -- neither side is a singular read. Every read inside movePair takes this one
  -- pre-sweep snapshot (CR 608.2h); no sibling pair can move what it asks
  -- about, nothing being placed until the sweep ends.
  let froms = Slots.objectRefObjects legal resolving controller source gs fromRef
  -- CR 608.2f's FIRST branch, and why the placement is not inside movePair:
  -- one written instruction puts ONE batch onto the destination however many
  -- first objects it took them off. Observable, since CR 614.16 replaces per
  -- placement and CR 122.7 sees each arrival:
  -- data/scenarios/move-counter/cr-608-2f-the-whole-sweep-arrives-as-one-placement-per-kind-not-one-per-giver.json
  -- proves it.
  --
  -- ANSWERS how many counters made the whole journey: a row that GREW the
  -- placement (CR 614.16) added counters that never came off a first object,
  -- so the minimum of the two halves.
  --
  -- A GROUP destination has the player say how many of each kind land on each
  -- recipient, so the placements are one per recipient. Ascending by recipient
  -- and then by kind (Map.toList), so a transcript is deterministic, and
  -- SUMMED, since "moved this way" counts counters and not kinds.
  --
  -- The cause is Event.resolvingCounterCause's: Goldberry, River-Daughter's
  -- "move ... If you do" is CR 118.12's cost, and CR 122.5's move a put.
  cause <- State.gets (Event.resolvingCounterCause controller)
  let place batches = fmap (Foldable.sum . fmap Foldable.sum . zipWith (Map.intersectionWith min) (fmap snd batches)) (Event.putCountersTogether Nothing cause batches)
  -- One written instruction is one CR 608.2f action, whatever the kinds that
  -- cross, so the whole move is one bracket: Captain Marvel, Apex Avenger sees
  -- Fate Transfer's two kinds arrive at once. The scenario
  -- cr-122-5-every-kind-moved-arrives-in-one-event proves it.
  moved <- Event.simultaneously $ case recipients of
    [to] -> do
      taken <- fmap (Map.unionsWith (+)) (traverse (movePair to) froms)
      place [(to, taken)]
    firstTo : secondTo : moreTo -> do
      allocated <- fmap (Map.unionsWith (Map.unionWith (+))) (traverse (distributePair (firstTo :| (secondTo : moreTo))) froms)
      place (Map.toList allocated)
    -- A destination naming no object at all: an illegal slot at resolution (CR
    -- 608.2b), a player recipient, or a filter nothing on the battlefield
    -- matches. Nothing crosses and nothing is asked, and the slot below is
    -- still bound -- to zero.
    [] -> pure 0
  -- "Counters moved this way", for a later effect of the same resolution to read
  -- as Quantity.InSlot -- Destroy's `slot` above in every respect, bound onto
  -- `resolving` and bound even when nothing moved, since zero is an
  -- answer where an unbound slot would leave the rider's gate unevaluable.
  Foldable.for_ mSlot $ \slot -> State.modify' (Common.bindAmountSlot resolving slot moved)

-- CR 701.34a: choose any number of permanents and/or players that have a
-- counter, then give each one more of every kind it already has. "Any number"
-- is why a lone candidate is still asked about.
--
-- Candidates and kinds are read BEFORE the prompt and before any counter lands
-- (CR 608.2h), so a CR 614 replacement cannot widen the kinds. The roster is
-- Game.stillPlaying, not the keys of GameState.players, whose departed seats
-- keep counters CR 800.4a does not remove.
--
-- CR 614.1a: the instruction is first proposed as WouldPerform, so a row like
-- Tekuthal, Inquiry Dominus's can make it several proliferates -- each its own
-- choice, read off the board the previous one left. A cancelled one
-- proliferates nothing.
--
-- A slot is the targeted form instead: its targets that CR 608.2b left
-- standing, read once. Not CR 701.34a's keyword action, so no WouldPerform and
-- no "whenever you proliferate" event. EachKind gives every kind there;
-- ChosenKind gives one kind its controller picks among those on each target,
-- asked only where two or more kinds make it a choice. The scenarios
-- dathon-his-heart-open-*, animation-module-* and clockspinning-* prove it.
--
-- AnotherCounter.Proliferated binds the permanents any of those proliferates
-- put a counter on, once each, onto `resolving` (CR 608.2c), and binds nothing
-- where none did: the scenarios ripples-of-potential-* prove it.
proliferate :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe AnotherCounter.AnotherCounter -> Game.Type.Game ()
proliferate resolving source controller legal targeted =
  let inSlot slot =
        let recipients = Set.toList (Map.findWithDefault Set.empty slot legal)
         in ( Maybe.mapMaybe Recipient.objectOf recipients,
              do
                Recipient.ToPlayer pid <- recipients
                pure pid
            )
      chosen = do
        outcome <- Event.applyReplacements (ProposedEvent.WouldPerform PlayerInstruction.Proliferate Nothing controller 1)
        given <- Traversable.for (outcome >>= Replacement.asPerformed PlayerInstruction.Proliferate) $ \(_, times) ->
          Common.inTurn (List.genericReplicate times (Common.proliferateOnce source controller))
        pure (ListUtils.nubOrd (foldMap Foldable.concat given))
   in case targeted of
        Nothing -> Monad.void chosen
        Just (AnotherCounter.Proliferated slot) -> do
          given <- chosen
          Monad.unless (Foldable.null given) (State.modify' (Common.bindObjectsSlot resolving slot (Seq.fromList given)))
        Just (AnotherCounter.EachKind (SlotStep.MkSlotStep slot step)) -> do
          gs <- State.get
          let (permanents, players) = inSlot slot
          case step of
            KindStep.Another -> Monad.void (Common.giveAnotherOfEachKind source controller gs permanents players)
            -- Unprinted: a player in an AnotherOrRemoveOne slot gets nothing, no
            -- printing offering a player's counters that choice; Parun.CardSpec's
            -- cardKindChoiceReachesPlayer keeps it out of card data.
            KindStep.AnotherOrRemoveOne ->
              -- Every kind is read before any counter moves (CR 608.2h).
              anotherOrRemoveOne source controller gs (fmap (\oid -> (oid, Common.objectKinds gs oid)) permanents)
        Just (AnotherCounter.ChosenKind (SlotStep.MkSlotStep slot step)) -> do
          gs <- State.get
          let (permanents, players) = inSlot slot
          -- Every kind is read before any counter moves (CR 608.2h), and the kind
          -- chosen is FILTERED, NOT TRUSTED (Game.chooseAmong), a player's among
          -- their own counters (CR 122.1).
          picks <- Traversable.for permanents $ \oid ->
            fmap ((,) oid) (Game.chooseAmong (\decider who -> Prompt.ChooseCounterKind decider who (CounterKindFor.AnotherOn oid)) controller (Common.objectKinds gs oid))
          playerPicks <- Traversable.for players $ \pid ->
            fmap ((,) pid) (Game.chooseAmong (\decider who -> Prompt.ChooseCounterKind decider who (CounterKindFor.AnotherOnPlayer pid)) controller (Common.playerKinds gs pid))
          case step of
            -- CR 122.6: through the single funnel, and a player's through theirs, one
            -- CR 608.2f bracket.
            KindStep.Another -> Event.simultaneously $ do
              Monad.void (Event.putCountersTogether Nothing (CounterCause.ByEffect controller) (Maybe.mapMaybe (\(oid, picked) -> fmap (\kind -> (oid, Map.singleton kind 1)) picked) picks))
              Event.putPlayerCounters
                ( do
                    (pid, Just kind) <- playerPicks
                    pure (pid, Map.singleton (CounterCause.ByEffect controller) (Map.singleton kind 1))
                )
            -- Clockspinning's: the one kind chosen above is the one kind offered
            -- (CR 608.2d). Unprinted: a player's pick gets nothing, as in
            -- EachKind's arm; cardKindChoiceReachesPlayer fences it.
            KindStep.AnotherOrRemoveOne ->
              anotherOrRemoveOne source controller gs (fmap (Bifunctor.second Foldable.toList) picks)

-- Which of the offered kinds lose one is asked once, before either half runs
-- (CR 608.2d), through the mixed removal prompt capped at one of each kind;
-- the kinds it leaves get another. An answer outside the offer removes
-- nothing. A kind that can't be removed is not offered and gets another, and
-- one that can be removed but not put is removed unasked (CR 101.2). The
-- scenarios
-- clockspinning-can-t-remove-an-opponent-s-stun-counter-under-fear-of-sleep-paralysis
-- and clockspinning-under-solemnity-removes-the-counter-unasked prove it.
anotherOrRemoveOne :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, [CounterKind.CounterKind Keyword.Keyword])] -> Game.Type.Game ()
anotherOrRemoveOne source controller gs candidates = do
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
        answer <- Game.choose (Prompt.ChooseMixedCounterRemoval (Decide.deciderFor controller gs) controller source CounterSpread.FromAmongAtMost owed offered)
        pure (Cost.flattenMixed (if Cost.dividesMixedRemoval CounterSpread.FromAmongAtMost owed offered answer then answer else Map.empty) <> forced)
  -- CR 122.6 for a counter put, one CR 608.2f bracket for both halves. The puts
  -- first, so their CR 616.1 loops read the board before the removals.
  Event.simultaneously $ do
    let kept oid = Map.filterWithKey (\kind _ -> not (Map.member (oid, kind) removed))
    Monad.void (Event.putCountersTogether Nothing (CounterCause.ByEffect controller) (filter (not . Map.null . snd) (Map.toList (Map.mapWithKey kept present))))
    Foldable.for_ (Map.keys removed) $ \(oid, kind) -> Event.removeCounters (Just controller) oid kind 1

-- CR 701.39a: "bolster N". The prompt is raised only for a TIE; CR 101.3
-- ignores the instruction when the pool is empty. A creature the projection
-- gives no toughness is dropped rather than sorted as zero, and the pool is
-- swept before the counters land (CR 608.2h).
bolster :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Bolster.Bolster -> Game.Type.Game ()
bolster resolving source controller legal (Bolster.MkBolster quantity mSlot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      -- Ascending, so the single-candidate shortcut and a transcript are
      -- deterministic.
      creatures = List.sort (filter (\oid -> Projection.isCreatureOf oid gs) (Projection.controls controller gs))
      measured = Maybe.mapMaybe (\oid -> fmap ((,) oid) (Projection.toughnessOf oid gs)) creatures
  case Quantity.evaluateFor viewOf context gs resolving source quantity of
    Nothing -> pure () -- unevaluable quantity: no-op (the powerOf posture)
    Just n -> case measured of
      -- CR 101.3: a player controlling no creature bolsters nothing.
      [] -> pure ()
      first : rest -> do
        let least = Foldable.minimum (fmap snd (first : rest))
            tied = fmap fst (filter ((== least) . snd) (first : rest))
        -- Through Game.chooseAmong. Nothing is unreachable by construction,
        -- `least` being the minimum OF this list; the fallback keeps the
        -- mandatory action mandatory.
        bolstered <- Maybe.fromMaybe (fst first) <$> Game.chooseAmong (\decider who -> Prompt.ChooseBolster decider who resolving) controller tied
        -- CR 122.6: through the single funnel, so CR 614.16's counter
        -- replacements get their opportunity.
        Monad.when (n > 0) . Monad.void $
          Event.putCounters (CounterCause.ByEffect controller) bolstered CounterKind.PlusOnePlusOne (Integer.toNaturalSaturating n)
        -- Bound off the CHOICE and not off the counters, blight's reason: a
        -- creature whose counters a replacement kept off was chosen all the same.
        Common.bindObjects resolving mSlot [bolstered]

-- CR 701.46a: "adapt N" -- the source, a permanent with no +1/+1 counters on
-- it, gets N of them; CR 609.4's "as though it had no +1/+1 counters on it"
-- (Parun.Engine.PlayerEffect.adaptIgnoringCounters) lifts the gate, and the
-- one-shot rows it reads are used up by this adapt either way. A source that
-- has left the battlefield adapts nothing (CR 400.7).
adapt :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Quantity.Type.Quantity -> Game.Type.Game ()
adapt resolving source controller legal quantity = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      onBattlefield = maybe False ((== Zone.Battlefield) . Object.zone) (Game.lookupObject source gs)
  case Quantity.evaluateFor viewOf context gs resolving source quantity of
    Just n | onBattlefield -> do
      let adapter = Maybe.fromMaybe controller (Projection.controllerOf source gs)
          (ignoring, spent) = PlayerEffect.adaptIgnoringCounters adapter source gs
          bare = maybe True ((== 0) . Map.findWithDefault 0 CounterKind.PlusOnePlusOne . Object.counters) (Game.lookupObject source gs)
      State.modify (PlayerEffect.consume spent)
      -- CR 122.6: through the single funnel, bolster's reason.
      Monad.when ((bare || ignoring) && n > 0) . Monad.void $
        Event.putCounters (CounterCause.ByEffect controller) source CounterKind.PlusOnePlusOne (Integer.toNaturalSaturating n)
    _ -> pure ()

-- CR 701.66a: "earthbend N", whose instructions Parun.Engine.Earthbend writes
-- as Effects and this arm runs through the SAME executor a card's own run
-- through. Nothing here reads which effects those are.
--
-- The card declares the target slot. An illegal or unfilled one leaves `lands`
-- empty and the ObjectRef sweeps inside the instructions empty too, so the
-- whole action is a no-op.
--
-- THE SWEEP IS REPEATED, once per instruction, where CR 608.2f would enumerate
-- once. Indistinguishable only here: there is ONE target, and no instruction
-- moves it, changes its controller or whether it is a land.
--
-- The land is bound under Binding.earthbentLand BEFORE the arming opcode and
-- after the counters: the delayed ability captures the resolving object's
-- environment (CR 603.7c), and its condition names this slot.
earthbendArm :: (Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Earthbend.Type.Earthbend -> Game.Type.Game ()
earthbendArm applyEffectWith runSubgame resolving source controller legal chosen earthbend = do
  gs <- State.get
  let lands = Slots.objectRefObjects legal resolving controller source gs (Earthbend.Type.ref earthbend)
  Foldable.for_ (Earthbend.instructions earthbend) (applyEffectWith runSubgame resolving source controller legal chosen)
  Foldable.for_ lands $ \land -> do
    State.modify' (Common.bindEarthbentLand resolving land)
    applyEffectWith runSubgame resolving source controller legal chosen Earthbend.arm
    -- CR 701.66b: written AFTER the arming opcode above, so the moment
    -- recorded is the creation of the delayed triggered ability and not its
    -- later resolution. The scenario "CR 701.66b Avatar Aang triggers as rule
    -- 701.66a's delayed ability is created, not when it returns the land"
    -- proves it. Inside the per-land loop, so one whose target CR 608.2b
    -- dropped earthbends not at all.
    State.modify' (Event.recordAct PlayerAction.Earthbend controller)

-- CR 701.65a: "airbend", whose exile Parun.Engine.Airbend writes as an Effect
-- and this arm runs through the SAME executor a card's own instructions run
-- through. Nothing here reads which effect that is.
--
-- The reference may be a target slot or a sweep. An illegal or unfilled slot
-- exiles nothing and the read-back below is empty.
--
-- The arrivals are read back off Binding.airbentObjects rather than off the
-- ObjectRef, whose ids are gone (CR 400.7). Read through Binding.slotObjects
-- and not ObjectRef.InSlot, since the move binds ONE arrival as a target and
-- several as a group, and only that reader answers both shapes.
airbend :: (Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
airbend applyEffectWith runSubgame resolving source controller legal chosen ref = do
  let airbent g = Map.findWithDefault Set.empty Binding.airbentObjects (Binding.slotObjects (Slots.slotBindings resolving g))
  before <- State.gets airbent
  applyEffectWith runSubgame resolving source controller legal chosen (Airbend.exile ref)
  exiled <- State.gets airbent
  State.modify' (\g -> Foldable.foldr (Airbend.grant source) g exiled)
  -- CR 701.65b: the airbend as a game event, and only when THIS exile moved
  -- one or more objects -- the binding accumulates across a resolution, so an
  -- earlier airbend's arrivals are not this one's. A regression fence: no
  -- card in data/cards/ airbends twice in one resolution.
  Monad.unless (Set.null (Set.difference exiled before)) (State.modify' (Event.recordAct PlayerAction.Airbend controller))

-- CR 701.72a / 701.72b: "assimilate", whose instructions
-- Parun.Engine.Assimilate writes as Effects and this arm runs through the SAME
-- executor a card's own run through. Nothing here reads which effects those
-- are.
--
-- The reference is asked or read ONCE, before anything moves (CR 608.2d, CR
-- 608.2h), and each object it names is sorted by where it is now: a permanent
-- takes CR 701.72a's instructions and a card in any other zone CR 701.72b's.
-- Each group is placed in this arm's own `legal` under its reserved slot. An
-- illegal or unfilled slot names nothing.
--
-- CR 701.72c's link for the permanents is written here, after the instructions
-- and only for those still on the battlefield; CR 701.72b's move writes its
-- own (Parun.Engine.Assimilate.cardInstruction).
assimilate :: (Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
assimilate applyEffectWith runSubgame resolving source controller legal chosen ref = do
  named <- Common.askingObjects Common.Present Nothing resolving source controller legal chosen ref
  onBattlefield <- State.gets (\g oid -> Set.member oid (GameState.battlefield g))
  let (permanents, cards) = List.partition onBattlefield named
      bound slot oids = Map.insert slot (Set.fromList (fmap Recipient.ToObject oids))
      assimilating = bound Binding.assimilatedPermanents permanents (bound Binding.assimilatedCards cards legal)
      run = applyEffectWith runSubgame resolving source controller assimilating chosen
  Monad.unless (Foldable.null permanents) $ do
    Foldable.for_ Assimilate.permanentInstructions run
    State.modify' (\g -> Foldable.foldr (Common.linkEntrant resolving source) g (filter (\x -> Set.member x (GameState.battlefield g)) permanents))
  Monad.unless (Foldable.null cards) (run Assimilate.cardInstruction)

-- CR 702.189a's mana through AddMana's own arm, then CR 702.189b's marker:
-- this is a firebending ability resolving, and `controller` is who controls it.
firebend :: (Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ManaAddition.ManaAddition -> Game.Type.Game ()
firebend applyEffectWith runSubgame resolving source controller legal chosen addition = do
  applyEffectWith runSubgame resolving source controller legal chosen (Effect.AddMana addition)
  State.modify' (Event.recordAct PlayerAction.Firebend controller)

-- CR 701.47a / 701.71a: each player the PlayerRef names amasses or empowers
-- Jace, APNAP (CR 101.4); the keyword action is Parun.Engine.Amass.amass's, and
-- this arm evaluates only the printed N, once (CR 608.2h). A reference naming
-- nobody (Azog, Moria's Ruin with no target) amasses nothing.
--
-- Targetless: no CR 608.2b legality to re-check.
amass :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Amass.Type.Amass -> Game.Type.Game ()
amass settle resolving source controller legal (Amass.Type.MkAmass ref quantity kind mSlot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      amassers = Common.apnapPlayersOf ref legal resolving source controller gs
  case Quantity.evaluateFor viewOf context gs resolving source quantity of
    Nothing -> pure () -- unevaluable quantity: no-op (the powerOf posture)
    Just n -> do
      chose <- Traversable.for amassers $ \pid -> Amass.amass settle pid source resolving kind (Integer.toNaturalSaturating n)
      -- CR 701.47c: "the amassed Army" is the creature chosen, whether or not it
      -- received counters -- so this is bound off the choice and not off the
      -- counters, and an amass whose pool was empty (CR 701.47b) binds nothing.
      -- Onto `resolving`, which is bindObjects' contract: both resolution loops
      -- re-read the stack object's bindings before each effect (CR 608.2c), so
      -- the next clause sees it.
      Common.bindObjects resolving mSlot (Maybe.catMaybes chose)

-- CR 701.68a: each player the PlayerRef names puts N -1/-1 counters on a
-- creature they control. A MANDATORY blight's pool is Blight.instructed's, and
-- an empty one is CR 101.3's no-op. One a later "If you do" names is CR
-- 118.12's cost (Event.payingOnResolution): its pool is Blight.payable's (CR
-- 701.68b) and its cause Event.resolvingCounterCause's, so Doubling Season
-- leaves Grub, Notorious Auntie's blight alone.
--
-- Each seat is prompted in APNAP order, knowing what the seats before it chose
-- (CR 101.4b). The actions are simultaneous (CR 101.4) only as one
-- Event.simultaneously group: a seat's counters are written before the next
-- seat is asked. Unobservable, since the quantity is evaluated off the
-- pre-loop `gs`, the candidates are the asked seat's OWN creatures, CR 704.3
-- holds state-based actions, and no replacement in data/cards reads a counter
-- tally across permanents.
blight :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Blight.Type.Blight -> Game.Type.Game ()
blight resolving source controller legal (Blight.Type.MkBlight ref quantity mSlot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      blighters = Common.apnapPlayersOf ref legal resolving source controller gs
      pool = if Scratch.payingOnResolution (GameState.scratch gs) then Blight.payable else Blight.instructed
  blightedCreatures <- Event.simultaneously . fmap Maybe.catMaybes . Traversable.for blighters $ \pid ->
    case Common.evaluateForRecipient viewOf context gs resolving source pid quantity of
      Nothing -> pure Nothing -- unevaluable quantity: no-op (the powerOf posture)
      Just n -> Blight.blight Nothing pool (Event.resolvingCounterCause pid gs) resolving (Integer.toNaturalSaturating n)
  -- CR 701.68c: "the blighted creature", bound for a later clause of this same
  -- resolution to read (CR 608.2c). Bound off the CHOICE and not off the
  -- counters: a blight of zero, and one whose counters a replacement kept off,
  -- name a creature just the same.
  --
  -- ACROSS blighters, one chosen creature takes the single binding every
  -- singular reader can see, several take the group. A seat that could not
  -- blight (CR 701.68b) contributes nothing.
  Common.bindObjects resolving mSlot blightedCreatures

-- CR 701.54a: the Ring tempts the resolving controller; the keyword action is
-- Parun.Engine.Ring.tempt's.
temptWithTheRing :: PlayerId.PlayerId -> Game.Type.Game ()
temptWithTheRing = Ring.tempt

openAttraction :: Settle.Settle -> PlayerId.PlayerId -> Game.Type.Game ()
openAttraction = Attraction.open

-- The Unstable FAQ: the assembling permanent is the one the ObjectRef names
-- as this instruction is reached (CR 608.2c), or none where the player
-- assembles; Steamflogger Boss's row reads it.
assemble :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe ObjectRef.ObjectRef -> Game.Type.Game ()
assemble settle resolving source controller legal ref = do
  gs <- State.get
  let assembler = ref >>= \r -> Maybe.listToMaybe (Maybe.mapMaybe Recipient.objectOf (Common.objectRefRecipients legal resolving controller source gs r))
  Contraption.assemble settle assembler controller

-- The Unstable FAQ's reassemble over the permanents the ObjectRef names. The
-- control gain is Effect.GainControl's arm over the one permanent, bound to
-- Binding.reassembledContraption, and Duration.Indefinite because the FAQ
-- states no duration (CR 611.2a), as Parun.Engine.Assimilate's.
reassemble :: (Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
reassemble applyEffectWith runSubgame resolving source controller legal chosen ref = do
  gs <- State.get
  let slot = Binding.reassembledContraption
      takeControl oid =
        applyEffectWith runSubgame resolving source controller (Map.insert slot (Set.singleton (Recipient.ToObject oid)) legal) chosen $
          Effect.GainControl (GainControl.MkGainControl Duration.Indefinite (ObjectRef.InSlot slot) Nothing (PlayerRef.Relative PlayerRelation.You))
  Contraption.reassemble takeControl controller (Slots.objectRefObjects legal resolving controller source gs ref)

-- The Unstable FAQ's crank, by an instruction rather than the upkeep.
crank :: PlayerId.PlayerId -> Game.Type.Game ()
crank = Contraption.crank

-- CR 701.31c: the cause is the planar die's exactly when this is CR 901.8's
-- planeswalking ability resolving.
planeswalk :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Planeswalk.Planeswalk -> Game.Type.Game ()
planeswalk resolving source controller legal p = do
  gs <- State.get
  let cause = if Planechase.isPlaneswalkingAbility resolving gs then PlaneswalkCause.PlanarDie else PlaneswalkCause.Instruction
  Planechase.planeswalk cause (Planeswalk.away p) (fmap (Slots.objectRefObjects legal resolving controller source gs) (Planeswalk.to p)) controller

-- CR 311.7: chaos ensues, or ensues for each object the ObjectRef names as
-- this instruction is reached (CR 608.2c), one event each.
chaosEnsues :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe ObjectRef.ObjectRef -> Game.Type.Game ()
chaosEnsues resolving source controller legal ref = case ref of
  Nothing -> State.modify' (Event.recordEvent (GameEvent.ChaosEnsued Nothing))
  Just r -> do
    gs <- State.get
    Foldable.traverse_ (State.modify' . Event.recordEvent . GameEvent.ChaosEnsued . Just) (Slots.objectRefObjects legal resolving controller source gs r)

-- CR 901.9: the resolving controller rolls the planar die, which CR 901.9's
-- cost does not count.
rollPlanarDie :: (Throw.Throw -> Game.Type.Game (LandedThrow.LandedThrow [Natural.Type.Natural])) -> PlayerId.PlayerId -> Game.Type.Game ()
rollPlanarDie throw = Planechase.rollFor throw PlanarRollCause.Instruction

abandon :: ObjectId.ObjectId -> Game.Type.Game ()
abandon = Archenemy.abandon

-- CR 701.32b: the resolving controller sets each scheme the reference names
-- in motion.
setInMotion :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
setInMotion resolving source controller legal ref = do
  gs <- State.get
  Foldable.for_ (Maybe.mapMaybe Recipient.objectOf (Common.objectRefRecipients legal resolving controller source gs ref)) $ \scheme ->
    Archenemy.setInMotion (Just scheme) controller

-- CR 702.159b: the prize's actions are the effects after this one, so the
-- claim itself is only the event "whenever you claim the prize" reads.
claimPrize :: PlayerId.PlayerId -> Game.Type.Game ()
claimPrize controller = State.modify' (Event.recordAct PlayerAction.ClaimPrize controller)

-- CR 701.61a: the resolving controller forages; the keyword action is
-- Parun.Engine.Forage.forage's, prompts and all. A Food is a candidate where
-- this resolution can have it sacrificed (CR 608.2d; The Master, Multiplied):
-- Yasharn, Implacable Earth's 2020-09-25 ruling leaves a resolving effect's
-- sacrifice alone. The treetop-sentries-forages-no-food scenario proves it.
forage :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
forage settle resolving source controller = do
  admitted <- State.gets (flip (Common.sacrificeable Sacrificer.EffectController resolving source controller))
  Monad.void (Forage.forage settle admitted controller resolving)

-- CR 701.36a: the resolving controller populates; the keyword action is
-- Parun.Engine.Populate.populate's, prompt and all. The slot binds every token
-- created, Common.bindObjects' reading for Create.
populate :: Settle.Settle -> ObjectId.ObjectId -> PlayerId.PlayerId -> Maybe SlotName.SlotName -> Game.Type.Game ()
populate settle resolving controller mSlot = Populate.populate settle controller resolving >>= Common.bindObjects resolving mSlot

-- CR 701.56a: the resolving controller time travels, one procedure in
-- Parun.Engine.TimeTravel. Targetless: no CR 608.2b legality to re-check.
timeTravel :: ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
timeTravel resolving controller = TimeTravel.timeTravel controller resolving

-- CR 701.70a: the resolving controller recruits; the keyword action is
-- Parun.Engine.Recruit.recruit's, prompt and token alike.
recruit :: Settle.Settle -> PlayerId.PlayerId -> Game.Type.Game ()
recruit = Recruit.recruit

-- CR 701.48a: the resolving controller learns; the keyword action is
-- Parun.Engine.Learn.learn's, prompts and all. `source` is the object the
-- card brought in from outside the game is credited to (CR 400.11c).
learn :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
learn settle resolving source controller = Learn.learn settle controller resolving source

-- CR 701.58a: the instructed players each cloak the top card of their own
-- library, or the cards the payload names, in APNAP order. The slot gathers
-- every permanent cloaked.
--
-- Named cards are asked or read ONCE, before any is cloaked (CR 608.2d), and
-- cloaked one at a time out of a single library (CR 701.58e), together
-- otherwise (CR 608.2f; the Expose the Culprit and Satoru scenario proves it),
-- in the order the ref names them, or in the order Prompt.Shuffle answers when
-- the payload shuffles them. A cloak takes only a card not yet on the
-- battlefield, so a named card goes to the first instructed player alone. The
-- board each cloak leaves is filed before the next (CR 603.4):
-- data/scenarios/trigger's Hide in Plain Sight scenario proves it. An EMPTY
-- LIBRARY cloaks nothing (CR 609.3).
cloak :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Cloak.Type.Cloak -> Game.Type.Game ()
cloak settle resolving source controller legal chosen (Cloak.Type.MkCloak who cards shuffled tapped mSlot) = do
  gs <- State.get
  let inApnapOrder ref = Common.apnapPlayersOf ref legal resolving source controller gs
  asked <- traverse (Common.askingObjects Common.Present Nothing resolving source controller legal chosen) cards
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
  Common.bindObjects resolving mSlot (Foldable.concat cloaked)

-- CR 701.62a: the named players each manifest dread this many times, in APNAP
-- order.
--
-- Each time is its own action and its own event, never one CR 608.2f batch (CR
-- 701.62b, Valgavoth's Onslaught's ruling), so the board each leaves is filed
-- before the next (CR 603.4), which data/scenarios/trigger's Valgavoth's
-- Onslaught scenario proves. The slot gathers every permanent manifested, the
-- Blight arm's one/many split.
manifestDread :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ManifestDread.Type.ManifestDread -> Game.Type.Game ()
manifestDread settle resolving source controller legal (ManifestDread.Type.MkManifestDread ref quantity mSlot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
  manifested <- Traversable.for (Common.apnapPlayersOf ref legal resolving source controller gs) $ \pid ->
    case Common.evaluateForRecipient viewOf context gs resolving source pid quantity of
      Nothing -> pure [] -- unevaluable quantity: no-op (the powerOf posture)
      Just n -> Foldable.concat <$> Monad.replicateM (Integer.toIntSaturating (max 0 n)) (ManifestDread.manifestDread settle source pid <* State.modify' Trigger.fileBoards)
  Common.bindObjects resolving mSlot (Foldable.concat manifested)

-- CR 701.49: the whole keyword action, which Parun.Engine.Dungeon owns.
venture :: PlayerId.PlayerId -> Maybe Subtype.Subtype -> Game.Type.Game ()
venture = Dungeon.venture

gainPlayerCounters :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerCounters.PlayerCounters -> Game.Type.Game ()
gainPlayerCounters resolving source controller legal gain = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      -- In APNAP order (CR 616.1): the scenario
      -- cr-616-1-two-players-poison-counters-are-replaced-in-turn-order proves it.
      recipients = Replacement.bySeat gs Just (Slots.playerRefPlayers legal resolving source controller gs (PlayerCounters.player gain))
  -- CR 122 / 107.14: the amount is read per recipient off the one pre-effect
  -- `gs`, then CR 122.6's funnel, a placement per recipient holding every
  -- kind (CR 608.2f), in one batch, so a counter-scaling replacement gets its
  -- CR 614 opportunity against each player's gain and a sibling's bar meets
  -- every other (CR 810.10). ONE event, the PutCounters arm's bracket and its
  -- reasons: a counter trigger joins a player's kinds (CR 603.2c).
  Event.simultaneously $
    Event.putPlayerCounters
      ( do
          pid <- recipients
          let given = Map.fromListWith (+) $ do
                PlayerCountersPart.MkPlayerCountersPart kind quantity <- Foldable.toList (PlayerCounters.parts gain)
                Just n <- [Common.evaluateForRecipient viewOf context gs resolving source pid quantity]
                Monad.guard (n > 0)
                pure (kind, Integer.toNaturalSaturating n)
          Monad.guard (not (Map.null given))
          pure (pid, Map.singleton (CounterCause.ByEffect controller) given)
      )

removePlayerCounters :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> RemovePlayerCounters.RemovePlayerCounters -> Game.Type.Game ()
removePlayerCounters resolving source controller legal (RemovePlayerCounters.MkRemovePlayerCounters ref kind quantity mTally) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      recipients = Slots.playerRefPlayers legal resolving source controller gs ref
  lost <- Traversable.for recipients $ \pid ->
    case Common.evaluateForRecipient viewOf context gs resolving source pid quantity of
      -- CR 122: GainPlayerCounters' mirror, through no funnel for
      -- Effect.RemoveCounters' reason.
      Just n | n > 0 -> State.state (Event.removePlayerCounters kind pid (Integer.toNaturalSaturating n))
      _ -> pure 0
  -- The tally is what the players lost, Leeches' "that much", bound even where
  -- nothing came off, RemoveCountersAmong's posture: Mutated Cultist sums one
  -- per kind.
  Foldable.for_ mTally $ \slot -> State.modify' (Common.bindAmountSlot resolving slot (Foldable.sum lost))

-- CR 107.14 / 119.4 / 118.3: "you may pay any amount of {E}", life or mana, or
-- "{1}{W} any number of times". The payer is the ONE seat the payload's
-- reference names (Common.oneSeat). The amount is theirs to name, capped at
-- what they can pay (Event.mostLifePayable, Common.mostManaPayable) and at a
-- printed cap read as the offer is made (CR 608.2h). An answer above the bound
-- is clamped rather than trusted, unlike CR 601.2b's announcement. A cap that
-- cannot be evaluated offers nothing. Paying 0 is how the printed "may" is
-- declined. The scenarios
-- intrepid-adversary-naming-more-times-than-payable-pays-what-it-can and
-- tranquil-frillback-naming-past-three-times-pays-three prove the bounds.
--
-- Mana goes through `payMana`, the dispatcher's CR 118.12 payment of the
-- unit's mana cost N times (Resolve.Effect.payManaUnits). A mana payment that
-- fails is reversed and the payer asked again (CR 734.1, Common.payAgain),
-- keyed on the amount and the payment's answers. The liege-of-the-hollows-*
-- scenarios prove it.
--
-- The offer is skipped at a bound of 0, proven by
-- data/scenarios/counter-keyword-trigger/cr-118-3-a-payer-with-no-e-is-not-asked-how-much-to-pay.json.
--
-- What is bound is the life the payer LOST, which a replacement can change (CR
-- 614.6): docs/decisions/how-much-life-a-replaced-payment-pays.md.
-- Cost.spendPlayerCounters runs no replacement, so energy paid is the amount chosen.
-- The Plague of Vermin scenarios with Ashiok, Wicked Manipulator and
-- Bloodletter of Aclazotz prove it.
--
-- A linked payment (CR 607.2d) records the amount PAID on the source for
-- Quantity.ChosenNumber to read; even at zero, so a later reading finds 0
-- rather than an earlier payment. data/scenarios/vanguard's Maralen of the
-- Mornsong Avatar scenarios prove it.
payAny :: Settle.Settle -> (PlayerId.PlayerId -> ManaCost.ManaCost -> Natural.Type.Natural -> Game.Type.Game (Bool, [Response.Response])) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PayAny.PayAny -> Game.Type.Game ()
payAny settle payMana resolving source controller legal (PayAny.MkPayAny resource slot linked payerRef upTo) = do
  gs0 <- State.get
  paid <- case Common.oneSeat legal resolving source controller gs0 payerRef of
    Nothing -> pure 0
    Just payer ->
      let offer failed = do
            gs <- State.get
            let cap = flip fmap upTo $ \quantity ->
                  let viewOf = Slots.effectViewOf resolving source legal gs
                      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
                   in maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs resolving source quantity)
                capped n = maybe n (min n) cap
                energy = capped (Game.energyOf payer gs)
                -- Nothing where they could pay any amount.
                have = case resource of
                  PaidResource.Energy -> Just energy
                  PaidResource.Life -> Just (capped (Event.mostLifePayable payer gs))
                  PaidResource.Mana unit -> maybe cap (Just . capped) (Common.mostManaPayable legal payer source unit gs)
                ask = case resource of
                  PaidResource.Energy -> Prompt.ChoosePaidEnergy (Decide.deciderFor payer gs) payer resolving energy
                  PaidResource.Life -> number
                  PaidResource.Mana _ -> number
                number = Prompt.ChooseNumber (Decide.deciderFor payer gs) payer resolving 0 NumberFloor.Least have Set.empty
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
  -- Bound onto `resolving` even when nothing was paid, Effect.Destroy's
  -- count for its reason: zero is an answer, where an unbound slot would leave a
  -- later clause's quantity unevaluable instead.
  State.modify' (Common.bindAmountSlot resolving slot paid)
  Monad.when linked $
    State.modify' (\g -> Game.recordChoice Chosen.Number (Game.readingAcquisition resolving source g source) (const (Just (pure paid))) source g)

-- CR 107.1c: "any number" is any natural, so the answer is taken as given: a
-- number past what a later instruction can act on is that instruction's CR
-- 609.3 shortfall. Bound even at zero.
--
-- CR 608.2d: an answer past the bound, or below the floor (Mindblaze's
-- "greater than 0"), is clamped to it. A bound at the floor leaves nothing to
-- ask; one below it leaves no legal number and binds nothing (CR 101.3), as
-- does one that cannot be evaluated.
--
-- The chooser is askedChooser's one seat (CR 608.2c / 800.4g); a reference
-- naming none binds nothing. At random nobody chooses: the number is
-- Prompt.RandomNumber's, from zero to the bound, asked once.
--
-- A chosen number is announced, so Choice of Damnations's caster knows it
-- before deciding (its 2005-06-01 ruling).
--
-- Unprinted: an unbounded random number, which binds nothing here;
-- Parun.Types.ChooseNumber's selection names the lint keeping it out.
chooseNumber :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ChooseNumber.ChooseNumber -> Game.Type.Game ()
chooseNumber resolving source controller legal (ChooseNumber.MkChooseNumber slot least upTo chooser selection) = do
  gs0 <- State.get
  let bound g = case upTo of
        Nothing -> Just Nothing
        Just quantity ->
          let viewOf = Slots.effectViewOf resolving source legal g
              context = Slots.effectContext g resolving controller source legal (Slots.slotBindings resolving g)
           in fmap (Just . Integer.toNaturalSaturating) (Quantity.evaluateFor viewOf context g resolving source quantity)
      bind n = State.modify' (Common.bindAmountSlot resolving slot n)
  case selection of
    CardSelection.AtRandom -> Foldable.for_ (Monad.join (bound gs0)) $ \most ->
      case most of
        0 -> bind 0
        _ -> Game.ask (Prompt.RandomNumber 0 most) >>= bind . min most
    CardSelection.ByChoice -> do
      asked <- Common.askedChooser resolving source controller legal chooser
      Foldable.for_ asked $ \pid -> do
        gs <- State.get
        let settle n = do
              bind n
              Event.announce pid source [AnnouncedChoice.MkNumber n]
            ask most = do
              answer <- Game.choose (Prompt.ChooseNumber (Decide.deciderFor pid gs) pid resolving least NumberFloor.Least most Set.empty)
              settle (maybe id min most (max least answer))
        Foldable.for_ (bound gs) $ \most -> case most of
          Just only | only <= least -> Monad.when (only == least) (settle only)
          _ -> ask most

-- CR 608.2h: the quantity is read once, here, against the source or its last
-- known information. Bound even at zero; a quantity that cannot be evaluated
-- binds nothing. A negative quantity stays negative, for a comparison to use
-- (CR 107.1b); an instruction reading it as its amount takes 0. The scenario
-- lena-selfless-champion-compares-with-her-own-negative-power proves it, and
-- ratchet-bomb-destroys-each-nonland-permanent-with-mana-value-equal-to-its-charge-counters
-- the last known read.
bindAmount :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> BindAmount.BindAmount -> Game.Type.Game ()
bindAmount resolving source controller legal (BindAmount.MkBindAmount quantity slot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
  Foldable.for_ (Quantity.evaluateFor viewOf context gs resolving source quantity) $ \n ->
    State.modify' (Common.bindOrDetach resolving slot (Binding.toSignedAmount n))

-- CR 608.2c: the players read once, here, and bound even where they are
-- nobody, so a later instruction reading the slot names nobody rather than
-- what an earlier binding left. Timesifter's scenarios prove it.
bindPlayers :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> BindPlayers.BindPlayers -> Game.Type.Game ()
bindPlayers resolving source controller legal (BindPlayers.MkBindPlayers who slot) = do
  gs <- State.get
  State.modify' (Common.bindPlayerSlot resolving slot (Set.fromList (Slots.playerRefPlayers legal resolving source controller gs who)))

-- CR 608.2c: the objects named once, here, through askingObjects, so a choice
-- the ref asks -- Truth or Tale's pile (CR 700.3) -- is asked once and its
-- answer bound; nothing named binds nothing. Proved by the Truth or Tale
-- scenarios.
bindObjects :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> BindObjects.BindObjects -> Game.Type.Game ()
bindObjects resolving source controller legal chosen (BindObjects.MkBindObjects ref slot act) =
  Common.bindObjects resolving (Just slot) =<< Common.askingObjects (Common.offeredFor act legal resolving source controller) Nothing resolving source controller legal chosen ref

-- CR 608.2c: each player's measure is the greatest among the objects the slot
-- holds that they own (CR 108.3), read off the projection, and the players
-- whose measure is the greatest of all are bound, ties included. A player
-- owning none of them has no measure and is not among the leaders, which
-- Timesifter's ruling ("If a player fails to exile a card, they can't take the
-- extra turn") forces; nobody is bound where no object is measured. The
-- scenarios named timesifter prove it.
bindLeaders :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> BindLeaders.BindLeaders -> Game.Type.Game ()
bindLeaders resolving source controller legal (BindLeaders.MkBindLeaders among measure slot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      measured =
        Map.fromListWith
          max
          ( do
              oid <- Slots.objectRefObjects legal resolving controller source gs (ObjectRef.InSlot among)
              -- CR 701.9c: a card discarded unrevealed into a library measures
              -- nothing, so its owner is not ranked:
              -- docs/decisions/whether-an-undefined-mana-value-rivals-the-greatest.md.
              Monad.guard (Count.findableAfterMove gs oid)
              owner <- Maybe.maybeToList (Game.ownerWithLastKnown oid gs)
              n <- Maybe.maybeToList (Filter.measureOf measure =<< viewOf oid)
              pure (owner, n)
          )
      leaders = if Map.null measured then Set.empty else Map.keysSet (Map.filter (== Foldable.maximum measured) measured)
  State.modify' (Common.bindPlayerSlot resolving slot leaders)

-- CR 701.26a: turn each named permanent sideways. The victims are enumerated
-- ONCE (CR 608.2f), off the board as it stands before any of them is tapped.
--
-- Through Parun.Engine.Event.Core.tap rather than a direct write, which makes
-- each one a becomes-tapped event, for untapped permanents alone.
--
-- The `tapped` slot binds what this turned sideways, in sweep order; excluding
-- one already tapped is a regression fence.
--
-- The tapper is the player the instruction tells to tap (CR 608.2c), Power
-- Sink's "they"; the power-sink scenario against Icewrought Sentry proves it.
-- A tapper who has left the game credits the controller
-- (docs/decisions/whether-another-player-may-choose-a-departed-players-tap.md).
--
-- Implementation-defined: so does a tapper naming nobody, or several.
tap :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Tap.Tap -> Game.Type.Game ()
tap resolving source controller legal (Tap.MkTap ref mTapped mTapper) = do
  gs <- State.get
  let victims = ListUtils.nubOrd (Slots.objectRefObjects legal resolving controller source gs ref)
      tappedIn g oid = fmap Object.tapped (Game.lookupObject oid g) == Just TapState.Tapped
      tapper = case foldMap (Slots.playerRefPlayers legal resolving source controller gs) mTapper of
        [one] -> one
        _ -> controller
  -- One event group, CR 608.2f.
  Event.simultaneously (Foldable.for_ victims (Event.tap TapCause.OtherTap tapper))
  after <- State.get
  Foldable.for_ mTapped $ \slot -> do
    let turned = filter (\oid -> not (tappedIn gs oid) && tappedIn after oid) victims
    Monad.unless (Foldable.null turned) (State.modify' (Common.bindObjectsSlot resolving slot (Seq.fromList turned)))

-- CR 701.26b: rotate each named permanent back upright. The victims are
-- enumerated ONCE (CR 608.2f), off the board as it stands before any of them
-- is untapped, through askingObjects, so CR 608.2d's "untap up to two lands"
-- is asked rather than read.
--
-- Through Parun.Engine.Event.Propose.untap rather than a direct write, where
-- CR 122.1d's replacement is offered the event.
--
-- Unprinted: a OneOrMore untap trigger outside CR 502.3's untap step, which
-- would need these untaps bracketed as one event group, as Effect.Tap's are.
-- Parun.FilterPositionLintSpec's "no card writes a batched untap trigger
-- outside the untap step" keeps it out of card data.
untap :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
untap resolving source controller legal chosen ref = do
  victims <- Common.askingObjects Common.Present Nothing resolving source controller legal chosen ref
  Foldable.for_ victims Event.untap

detain :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
detain resolving source controller legal ref =
  State.modify' $ \gs ->
    -- CR 701.35a: detain each named permanent until the next turn of this
    -- resolution's `controller` (CR 109.5), sampled once, since the sweep that
    -- ends the detain (Parun.Engine.Expiry.dropAtTurnOf) has no resolution left
    -- to read it off. The victims are enumerated ONCE (CR 608.2f). Nothing is
    -- stored anywhere but on the victim, so an already-detained permanent is
    -- detained again with no count kept -- see Object.detainedUntil.
    Foldable.foldr (Detain.detain controller) gs (Slots.objectRefObjects legal resolving controller source gs ref)

goad :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
goad resolving source controller legal ref =
  State.modify' $ \gs ->
    -- CR 701.15a: goad each named permanent until the next turn of this
    -- resolution's `controller` (CR 109.5), sampled once, for the reason
    -- Effect.Detain samples it. The victims are enumerated ONCE (CR 608.2f).
    -- An already-goaded permanent goaded again by the same player keeps one
    -- entry, which is CR 701.15d -- see Object.goadedBy.
    Foldable.foldr (Goad.goad controller) gs (Slots.objectRefObjects legal resolving controller source gs ref)

pair :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
pair resolving source controller legal chosen ref = do
  -- CR 702.95a: pair this effect's SOURCE with the permanent the ObjectRef
  -- names. Exactly one partner: a ref that named none, or several, pairs
  -- nothing (CR 101.3). CR 702.95c's recheck and CR 702.95d's limit are
  -- Soulbond.pair's, read off the board as the effect applies.
  --
  -- Through askingObjects and not the pure sweep: CR 608.2d's choice is an
  -- ask.
  partners <- Common.askingObjects Common.Present Nothing resolving source controller legal chosen ref
  State.modify' $ \gs -> case partners of
    [partner] -> Soulbond.pair controller source partner gs
    _ -> gs

doesNotUntapNext :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> DoesNotUntapNext.DoesNotUntapNext -> Game.Type.Game ()
doesNotUntapNext resolving source controller legal payload =
  State.modify' $ \gs ->
    -- CR 502.3's untap prohibition, as a one-shot; the victims are enumerated
    -- ONCE (CR 608.2f). No duration is stored: each victim carries how many of
    -- its controller's untap steps are still to skip, and Engine.untapAll
    -- counts one off at each. The LARGER count is kept, never the sum: every
    -- prohibition runs from the next step, so two over the same step expire
    -- together (CR 701.43b says it of exert).
    let steps = DoesNotUntapNext.steps payload
        mark o = o {Object.doesNotUntapFor = max steps (Object.doesNotUntapFor o)}
     in gs
          { GameState.objects =
              Foldable.foldr (Map.adjust mark) (GameState.objects gs) (Slots.objectRefObjects legal resolving controller source gs (DoesNotUntapNext.ref payload))
          }

-- CR 502.3's untap step does the return (Engine.untapAll); this only marks the
-- permanents named, enumerated ONCE (CR 608.2f), with the resolution's
-- controller, whose untap step "your next untap step" names (CR 109.5). On the
-- victim for Object.doesNotUntapFor's reason: the mark is per-incarnation (CR
-- 400.7).
returnDuringNextUntap :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
returnDuringNextUntap resolving source controller legal ref =
  State.modify' $ \gs ->
    let mark o = o {Object.returnsDuringUntap = Set.insert controller (Object.returnsDuringUntap o)}
     in gs {GameState.objects = Foldable.foldr (Map.adjust mark) (GameState.objects gs) (Slots.objectRefObjects legal resolving controller source gs ref)}

transform :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
transform resolving source controller legal chosen = Common.turnPermanentsOver legal chosen resolving controller source

-- CR 701.28a routes a convert through rules 701.27a-g unchanged, so it is the
-- SAME call and not a similar one. The two opcodes stay distinct in the card
-- data (Parun.Types.Effect.Convert) and identical in behaviour here.
convert :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
convert resolving source controller legal chosen = Common.turnPermanentsOver legal chosen resolving controller source

flipArm :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
flipArm resolving source controller legal ref =
  State.modify' $ \gs ->
    -- CR 710.2: flip each named permanent. Unlike turnPermanentsOver, no
    -- already-turned gate (CR 710.4 makes flipping one-way, so a second flip
    -- assigns the value already there) and no CR 613.7m ordering, CR 613.7
    -- granting a flip no new timestamp.
    --
    -- Through Game.flipPermanent, which carries CR 110.5d's battlefield gate
    -- and the layout classification, so a permanent with no alternative
    -- characteristics is left alone.
    Foldable.foldr Game.flipPermanent gs (Slots.objectRefObjects legal resolving controller source gs ref)

meld :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Meld.Meld Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
meld settle resolving source controller legal (Meld.MkMeld ref resultCard riders) = do
  gs <- State.get
  -- An ordinary read of the ref (CR 608.2c), not a question: the cards were
  -- named an instruction earlier, by the slot the ability's own "exile them"
  -- bound (CR 400.7j).
  --
  -- Event.meld is the whole of CR 701.42a, gate included: it refuses (CR
  -- 701.42b, or a CR 101.2 "can't enter") by writing nothing (CR 701.42c). A
  -- redirect (CR 614.6) moves the cards itself, and answers no permanent
  -- either. No slot is filled: no printing names the melded permanent later in
  -- its own instruction list.
  --
  -- CR 508.4's rider ("It enters tapped and attacking"), read ONCE off the
  -- pre-meld board (CR 608.2h) and applied after the entry loop:
  -- Parun.Engine.Combat decides CR 506.3's no-op cases, and CR 508.3a's attack
  -- triggers see nothing.
  let mAttack = Common.entryAttack legal resolving riders gs
  melded <- Event.meld settle controller (Slots.objectRefObjects legal resolving controller source gs ref) resultCard (EntryRiders.tapped riders)
  Foldable.for_ melded (\newId -> Foldable.for_ mAttack (\x -> Combat.putOntoBattlefieldAttacking x newId))

phaseOut :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PhaseOut.PhaseOut -> Game.Type.Game ()
phaseOut resolving source controller legal payload = do
  gs <- State.get
  -- CR 702.26b: each named permanent phases out. The whole set goes to
  -- Phasing.phaseOutSet in one call, because CR 702.26g and CR 702.26h both
  -- ask whether a permanent's HOST is leaving in this same event. `controller`
  -- is only its fallback for a permanent the projection can no longer place;
  -- CR 702.26a schedules the return by who controlled IT.
  --
  -- CR 610.4b / 610.4c: an "until" whose event has already happened declines
  -- the phase-out.
  let duration = PhaseOut.duration payload
      declined = Foldable.any (\lasting -> MoveDuration.hasHappened lasting resolving source legal controller gs) duration
      ending = duration >>= \lasting -> MoveDuration.endingOf lasting source legal controller
      named = Set.fromList (Slots.objectRefObjects legal resolving controller source gs (PhaseOut.ref payload))
      -- Time and Tide's "simultaneously, all phased-out creatures phase in":
      -- read off the same board as `named`, so a creature phasing in here is
      -- not also phasing out (the card's "simultaneously"), and the filter sees
      -- each phased-out permanent through Projection.phasedOutViews.
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      viewOf = Projection.phasedOutViews gs
      returning = foldMap (\f -> Phasing.returningOf (Phasing.phasedOutMatching (\oid -> Filter.matches context (viewOf oid) f) gs) gs) (PhaseOut.phasingIn payload)
      after = if declined then gs else Phasing.phaseTogether controller ending (PhaseOut.phasesIn payload) named returning gs
      -- Out of Time's "each creature that phased out this way": the named
      -- permanents that left the battlefield for GameState.phasedOut here, so
      -- a declined phase-out counts 0.
      phased oid = Set.member oid (GameState.battlefield gs) && Map.member oid (GameState.phasedOut after)
      tally = Natural.length (Set.filter phased named)
  -- Bound on `resolving`, Destroy's `slot`.
  State.put (maybe after (\slot -> Common.bindAmountSlot resolving slot tally after) (PhaseOut.slot payload))

-- CR 500.8: add the phases directly after the specified phase
-- (Turn.splicePhases), or none when the turn holds no such phase, or when
-- "you get" them on another player's turn (CR 500.10a). A combat phase already
-- named by its place in the schedule keeps its name (Turn.recountCombatPhase).
addPhases :: PlayerId.PlayerId -> AddPhases.AddPhases -> Game.Type.Game ()
addPhases controller added =
  State.modify' $ \gs ->
    let turn = GameState.turn gs
        elsewhere = AddPhases.grant added == PhaseGrant.YouGet && TurnRegisters.activePlayer turn /= controller
        begun = Turn.mainPhasesBegun gs
        spliced = Turn.splicePhases added begun (TurnRegisters.phase turn) (TurnRegisters.remaining turn)
        recount = Turn.recountCombatPhase added begun (TurnRegisters.phase turn) (TurnRegisters.remaining turn)
        extended phases = Event.recountCombatPhases recount (Expiry.recountCombatPhases recount gs {GameState.turn = turn {TurnRegisters.remaining = phases}})
     in if elsewhere then gs else maybe gs extended spliced

-- CR 500.9: add the step directly after the one this is resolving in, which is
-- the head of `remaining`.
addStep :: Phase.Phase -> Game.Type.Game ()
addStep step =
  State.modify' $ \gs ->
    gs
      { GameState.turn =
          (GameState.turn gs)
            { TurnRegisters.remaining = Turn.spliceStep step (TurnRegisters.remaining (GameState.turn gs))
            }
      }

-- CR 725.1: end the turn (Time Stop). Rule 725.1's six steps, in its own order,
-- and deliberately NOT the CR 608 process the fold around this is running.
endTurn :: (Game.Type.Game Result.Result -> PendingReplacementEffect.PendingReplacementEffect -> Game.Type.Game ()) -> (Game.Type.Game Result.Result -> Game.Type.Game ()) -> Game.Type.Game Result.Result -> Game.Type.Game ()
endTurn runDamageRewriteEffect runReplacementEffects runSubgame = do
  -- CR 725.1a: an ability that triggered before this process began but is not
  -- yet on the stack ceases to exist. A pending trigger is DERIVED from
  -- TurnRegisters.events behind the CR 117.5 watermark, so this is a watermark
  -- bump; everything recorded after this line triggered DURING the process (CR
  -- 725.1f) and stays unscanned until the cleanup step settles.
  -- data/scenarios/turn/cr-725-1a-a-trigger-pending-when-the-turn-ends-ceases-to-exist.json
  -- proves it.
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
  -- resolving, which Stack.resolveTopWith leaves on TurnRegisters.stack until
  -- CR 608.2n moves it. A real zone change, so an ability that triggers off
  -- one is CR 725.1f's.
  --
  -- An ability ceases to exist HERE rather than at CR 725.1c's check, which is
  -- indistinguishable: nothing happens between the two. A token, and a copy of
  -- a spell, DO go through the exile, Parun.Engine.Sba implementing CR 704.5d
  -- and CR 704.5e for them.
  --
  -- finishSpell still runs when this fold returns, and is a no-op: CR 400.7
  -- minted a fresh incarnation in exile, so changeZone's lookup of the old id
  -- finds nothing.
  --
  -- In Grand Melee, the stack and turn of Time Stop's own marker
  -- (docs/decisions/which-stack-and-turn-a-resolving-grand-melee-object-names.md).
  Common.exileStack
  -- CR 725.1c: check state-based actions, granting no priority and putting no
  -- triggered ability on the stack -- so Parun.Engine.Sba's own pass and not
  -- Engine.performSettle, which places triggers.
  --
  -- Repeated to a fixpoint (CR 704.3): CR 704.5m's Aura falls off only on the
  -- pass after the creature it enchanted died. A loss the pass replaced runs
  -- its effects inside the pass (runDamageRewriteEffect), and a pass that
  -- replaces it forever is CR 104.4b's draw (Departure.checkMandatoryLoop).
  Common.checkWithoutPriority runDamageRewriteEffect runReplacementEffects runSubgame
  -- CR 725.1d. What ends the step is Engine.endStep, reached once the signal
  -- below stops the priority round, which runs CR 500.5's expiries and CR
  -- 703.4q's mana emptying as usual.
  --
  -- The PHASE-scoped half of CR 500.5 is taken here: Turn.phaseEndingAt
  -- answers from the last step alone, and the step this ends is not it, so an
  -- "until end of combat" effect would otherwise outlive a turn ended during
  -- combat. The phase does NOT end when the jump stays inside it, as when the
  -- turn ends during the end step (CR 512.1).
  State.modify' $ \gs ->
    let phase = TurnRegisters.phase (GameState.turn gs)
        cleared = case phase of
          Phase.Combat _ -> Combat.clearCombat gs
          _ -> gs
        -- Both sweeps, for the same reason: a mana unit's "until end of combat"
        -- retention carries no Expiry, so Expiry.dropAtEndOf cannot reach it
        -- (CR 500.5a). The mana itself is taken by the CR 500.5 sweep this
        -- step's own end runs in Engine.endStep, once this has made
        -- the units ordinary.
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
  -- reads this and returns without settling and without granting another round,
  -- so the exiles above stay unscanned until the cleanup step's own CR 514.3a
  -- settle puts them on the stack. Engine.runStep lowers it there.
  State.modify'
    ( \gs ->
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.endTurnSignal = EndTurnSignal.Ended
                }
          }
    )

-- CR 725.2: end the combat phase (Mandate of Peace). Rule 725.2's seven steps,
-- in its own order, and deliberately NOT the CR 608 process around it. The arm
-- above is its sibling and not its implementation: the two agree on 725.2a-c
-- and differ on what 725.2d leaves at the head of the schedule.
endCombatPhase :: (Game.Type.Game Result.Result -> PendingReplacementEffect.PendingReplacementEffect -> Game.Type.Game ()) -> (Game.Type.Game Result.Result -> Game.Type.Game ()) -> Game.Type.Game Result.Result -> Game.Type.Game ()
endCombatPhase runDamageRewriteEffect runReplacementEffects runSubgame = do
  phase <- State.gets (TurnRegisters.phase . GameState.turn)
  case phase of
    -- CR 725.2g: at a time that is not a combat phase, nothing happens, not
    -- even the exile of the stack. No CAST reaches it today, Mandate of
    -- Peace's own rider admitting only a combat phase; Parun.TurnSpec's CR
    -- 725.2g case applies the effect directly.
    Phase.Combat _ -> do
      -- CR 725.2a, exactly as CR 725.1a: a watermark bump rather than a queue
      -- flush, which is also what makes 725.2f's exception fall out. UNOBSERVED
      -- for the same reason the arm above says: resolution follows a settle, so
      -- nothing is pending here.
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
      -- CR 725.2b: exile every object on the stack, the resolving one included.
      -- Shared with the arm above down to the CR 400.7 detail that leaves
      -- finishSpell a no-op afterwards. In Grand Melee, its own marker's stack
      -- (docs/decisions/which-stack-and-turn-a-resolving-grand-melee-object-names.md).
      Common.exileStack
      -- CR 725.2c: check state-based actions, granting no priority and putting
      -- no triggered ability on the stack. To a fixpoint on CR 704.3's
      -- authority, as above.
      Common.checkWithoutPriority runDamageRewriteEffect runReplacementEffects runSubgame
      -- CR 725.2d, in the rule's own sentence order.
      --
      -- The expiry is this rule's, not CR 500.5's through Engine.endStep: that
      -- sweep asks Turn.phaseEndingAt, which answers from the phase's last
      -- step, and CR 725.2e says the end of combat step never runs. EQUALITY
      -- on PhaseSelector.CombatPhase, so an "until end of turn" effect
      -- installed by the same card survives (Expiry.dropAtEndOf says why).
      --
      -- Where the game lands is whatever `remaining` holds after this phase; a
      -- CR 500.8 extra combat phase later in the turn is untouched,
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
            Mana.endRetentionAtEndOf PhaseSelector.CombatPhase (Expiry.dropAtEndOf PhaseSelector.CombatPhase skipped)
      -- CR 725.2f: no player gets priority during this process. The SAME signal
      -- CR 725.1f raises, because the two rules want the same thing of
      -- Engine.priorityLoop -- return without settling and without granting
      -- another round -- and differ only in which step Engine.runStep lowers it
      -- at. CR 725.1d leaves the cleanup step at the head of the schedule and
      -- CR 725.2d the following phase, so "the abilities that triggered during
      -- this process are put onto the stack there" is one mechanism, not two.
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

-- Exactly one new controller or nothing: a slot CR 608.2b emptied names
-- nobody to give the object to.
gainControl :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GainControl.GainControl -> Game.Type.Game ()
gainControl resolving source controller legal (GainControl.MkGainControl duration ref mSlot to) = do
  board <- Common.actionBoard resolving source
  State.modify' $ \gs -> case Slots.playerRefPlayers legal resolving source controller gs to of
    [recipient] -> Common.installControl legal resolving controller source recipient duration ref mSlot board gs
    _ -> gs

-- CR 701.12b: each of the two sides goes to the other's controller. TWO stored
-- effects, one per side, because Modification.SetController names one
-- controller; both read the PROJECTED controller off the same pre-swap `gs`
-- (Common.exchangeSides), which makes the halves simultaneous rather than a
-- chain.
exchangeControl :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ControlSides.ControlSides -> Game.Type.Game ()
exchangeControl resolving source controller legal sides =
  State.modify' $ \gs -> case Common.exchangeSides legal resolving controller source sides gs of
    -- CR 701.12a: if the entire exchange can't be completed, no part of it
    -- occurs.
    Nothing -> gs
    Just ((ones, first), (twos, second)) ->
      let (ts, gs1) = Game.freshTimestamp gs
          -- CR 611.2c / 613.1b: one layer-2 effect per side, both at the one
          -- timestamp -- they affect disjoint objects, so no CR 613.7 order
          -- between them is observable.
          swap oids pid =
            ContinuousEffect.MkContinuousEffect
              { ContinuousEffect.source = source,
                ContinuousEffect.timestamp = ts,
                -- Indefinite: Expiry.arm's Duration.Indefinite answer, and the
                -- printed reminder ("This effect lasts indefinitely",
                -- Legerdemain).
                ContinuousEffect.expiry = Expiry.Type.Never,
                ContinuousEffect.modification = Modification.SetController pid,
                ContinuousEffect.textBoxes = Nothing,
                ContinuousEffect.affected = Affected.TheseObjects (Set.fromList oids)
              }
       in gs1
            { GameState.stored = (GameState.stored gs1) {StoredEffects.continuousEffects = swap ones second : swap twos first : StoredEffects.continuousEffects (GameState.stored gs1)}
            }

-- CR 101.4 with Aeon Engine's rulings: flip the turn order the game began
-- with, so a second reversal restores it. Seating, TurnRegisters.turnAnchor and
-- the extra turns already waiting are untouched: the next ordinary turn is the
-- next seat in the new order after the anchor (Engine.walkToNextTurn).
reverseTurnOrder :: Game.Type.Game ()
reverseTurnOrder = State.modify' (\gs -> gs {GameState.turnOrderReversed = not (GameState.turnOrderReversed gs)})

takeExtraTurnArm :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> TakeExtraTurn.TakeExtraTurn -> Game.Type.Game ()
takeExtraTurnArm resolving source controller legal takeExtraTurn = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      -- How many extra turns each named player is given, read ONCE: Ral
      -- Zarek's "for each coin that comes up heads" is the tally the flip
      -- before it bound. CR 107.2's posture for a quantity that cannot be
      -- evaluated: no turns at all.
      turns = Integer.toNaturalSaturating (Maybe.fromMaybe 0 (Quantity.evaluateFor viewOf context gs resolving source (TakeExtraTurn.count takeExtraTurn)))
      -- CR 500.7: extra turns are added one at a time in APNAP order (CR
      -- 101.4). A departed player gets none.
      --
      -- CR 805.8: under the shared team turns option one effect giving several
      -- players on a team the same turn gives that team one, so the team's
      -- first player in APNAP order takes the entry. Proved by
      -- data/scenarios/team's "CR 805.8 one effect gives a team one extra
      -- turn".
      takers = Foldable.foldl' (\kept pid -> if Foldable.any (Turn.sharesTurn gs pid) kept then kept else kept <> [pid]) [] (Common.apnapPlayersOf (TakeExtraTurn.player takeExtraTurn) legal resolving source controller gs)
  -- CR 500.7: the most recently created turn is taken first, so each taker is
  -- pushed onto the head. `turns` rounds, each pushing one turn per taker in
  -- APNAP order; whether the rounds nest inside the APNAP walk is observable
  -- only for an effect giving SEVERAL players SEVERAL turns, which no card in
  -- data/cards/ prints.
  --
  -- CR 500.11 / 614.10: the skips ride ALONG on each entry;
  -- Engine.takeNextTurn installs them as the turn begins. Each turn is stamped
  -- as it is created, the identity Onset.FromThatExtraTurn names it by.
  let push g pid =
        let (stamp, g1) = Game.freshTimestamp g
            entry = ExtraTurn.MkExtraTurn {ExtraTurn.taker = pid, ExtraTurn.source = source, ExtraTurn.skipped = TakeExtraTurn.skips takeExtraTurn, ExtraTurn.createdAt = stamp}
         in case TakeExtraTurn.after takeExtraTurn of
              ExtraTurnPlacement.ThisTurn -> g1 {GameState.extraTurns = entry : GameState.extraTurns g1}
              ExtraTurnPlacement.TakersNextTurn -> g1 {GameState.awaitingExtraTurns = entry : GameState.awaitingExtraTurns g1}
      pushRound g = Foldable.foldl' push g takers
  State.modify' (\g -> Foldable.foldl' (\acc _ -> pushRound acc) g [1 .. turns])
