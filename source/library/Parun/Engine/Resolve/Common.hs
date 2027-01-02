{-# LANGUAGE Safe #-}

-- What applyOneEffect's arms share that never recurses into resolving an
-- effect, so the arm modules compile against it in parallel.
module Parun.Engine.Resolve.Common where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence (ViewR ((:>)), (|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Archenemy as Archenemy
import qualified Parun.Engine.Attach as Attach
import qualified Parun.Engine.Attraction as Attraction
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Blight as Blight
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Claim as Claim
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.CostAdjustments as CostAdjustments.Engine
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.CounterKinds as CounterKinds
import qualified Parun.Engine.CounterRestriction as CounterRestriction
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Daytime as Daytime
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Departure as Departure
import qualified Parun.Engine.EntryRestriction as EntryRestriction
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Choice as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Counters as Event
import qualified Parun.Engine.Event.Library as Event
import qualified Parun.Engine.Event.Life as Event
import qualified Parun.Engine.Event.LoopOutcome as LoopOutcome
import qualified Parun.Engine.Event.LoopProgress as LoopProgress
import qualified Parun.Engine.Event.Mint as Event
import qualified Parun.Engine.Event.Move as Event
import qualified Parun.Engine.Event.Outside as Event
import qualified Parun.Engine.Event.Propose as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Event.Status as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Forage as Forage
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Goad as Goad
import qualified Parun.Engine.HighMark as HighMark
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.LinkReaders as LinkReaders
import qualified Parun.Engine.LoopTally as LoopTally
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.MoveDuration as MoveDuration
import qualified Parun.Engine.ObjectRestriction as ObjectRestriction
import qualified Parun.Engine.Phasing as Phasing
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.Planechase as Planechase
import qualified Parun.Engine.PlayerDesignation as PlayerDesignation
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Prepare as Prepare
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Restamp as Restamp
import qualified Parun.Engine.Ring as Ring
import qualified Parun.Engine.Room as Room
import qualified Parun.Engine.Sba as Sba
import qualified Parun.Engine.Soulbond as Soulbond
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.Star as Star
import qualified Parun.Engine.StickerSupply as StickerSupply
import qualified Parun.Engine.Summoning as Summoning
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.UntapRestriction as UntapRestriction
import qualified Parun.Engine.WaitingPeriod as WaitingPeriod
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Ante as Ante
import qualified Parun.Types.AnyNumberDiscard as AnyNumberDiscard
import qualified Parun.Types.AnyNumberMatching as AnyNumberMatching
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.ArrangedArrival as ArrangedArrival
import qualified Parun.Types.AttachAll as AttachAll
import qualified Parun.Types.AttachBound as AttachBound
import qualified Parun.Types.AttachTarget as AttachTarget
import qualified Parun.Types.AttackChoice as AttackChoice
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Ballot as Ballot
import qualified Parun.Types.BecomeCopy as BecomeCopy
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Blight as Blight.Type
import qualified Parun.Types.BlockChoice as BlockChoice
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardAbilities as CardAbilities
import qualified Parun.Types.CardGuess as CardGuess
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.ChangeCount as ChangeCount
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChooseDamageSource as ChooseDamageSource
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.Chooser as Chooser
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ChosenAhead as ChosenAhead
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ColorScope as ColorScope
import qualified Parun.Types.Consequence as Consequence
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControlSides as ControlSides
import qualified Parun.Types.ControlSlots as ControlSlots
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostBasis as CostBasis
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostStep as CostStep
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterLink as CounterLink
import qualified Parun.Types.CounterLinked as CounterLinked
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.DeferredLot as DeferredLot
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestructionCause as DestructionCause
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Dividing as Dividing
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EnclosingEvent as EnclosingEvent
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryBlock as EntryBlock
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryDivision as EntryDivision
import qualified Parun.Types.EntryHost as EntryHost
import qualified Parun.Types.EntryLink as EntryLink
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ExchangeCardZones as ExchangeCardZones
import qualified Parun.Types.ExchangeSides as ExchangeSides
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Feasibility as Feasibility
import qualified Parun.Types.Fight as Fight
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FromAnywhere as FromAnywhere
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GateX as GateX
import qualified Parun.Types.GiveFromOutsideTheGame as GiveFromOutsideTheGame
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Guess as Guess
import qualified Parun.Types.GuessSubject as GuessSubject
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.History as History
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordHolders as KeywordHolders
import qualified Parun.Types.KeywordTally as KeywordTally
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.LentCards as LentCards
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeExchange as LifeExchange
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LimitedAct as LimitedAct
import qualified Parun.Types.Links as Links
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.LoopPick as LoopPick
import qualified Parun.Types.LoopPool as LoopPool
import qualified Parun.Types.LosableDesignation as LosableDesignation
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.NumberFloor as NumberFloor
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OnePer as OnePer
import qualified Parun.Types.OpenThrow as OpenThrow
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.OutsideDestination as OutsideDestination
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayOffer as PayOffer
import qualified Parun.Types.PayerAnswer as PayerAnswer
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PendingReplacementEffect as PendingReplacementEffect
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.Types.PickedAct as PickedAct
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerControl as PlayerControl
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounters as PlayerCounters
import qualified Parun.Types.PlayerCountersPart as PlayerCountersPart
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PreventionRider as PreventionRider
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersFrom as PutCountersFrom
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.PutSticker as PutSticker
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.RandomCardInGraveyard as RandomCardInGraveyard
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Relocation as Relocation
import qualified Parun.Types.Removal as Removal
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.RepeatPicks as RepeatPicks
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.Resolution as Resolution
import qualified Parun.Types.RestrictedAction as RestrictedAction
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.RiderObligation as RiderObligation
import qualified Parun.Types.RollCause as RollCause
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.Runner as Runner
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SetHalfLocked as SetHalfLocked
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SourceAbilities as SourceAbilities
import qualified Parun.Types.SpendTrigger as SpendTrigger
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.StoredResult as StoredResult
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TapCause as TapCause
import qualified Parun.Types.TapForTotalPower as TapForTotalPower
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.ThrownBeside as ThrownBeside
import qualified Parun.Types.ThrownDie as ThrownDie
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.TotalPowerAct as TotalPowerAct
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Undesignate as Undesignate
import qualified Parun.Types.Untap as Untap
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Voted as Voted
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Types.ZoneScope as ZoneScope

-- CR 603.7c / 608.2c: bind the objects an instruction made, moved, drew or
-- chose under the slot the effect names. For a creation that is EVERY token
-- minted, whatever the printed count (CR 614.16; Anointed Procession's ruling,
-- 2017-04-18).
--
-- A single object keeps the singular shape because Resolve.slotOne and legalOne
-- read Binding.targets, which a group never fills.
bindObjects :: ObjectId.ObjectId -> Maybe SlotName.SlotName -> [ObjectId.ObjectId] -> Game.Type.Game ()
bindObjects resolving mSlot named = State.modify' (objectsBound resolving mSlot named)

objectsBound :: ObjectId.ObjectId -> Maybe SlotName.SlotName -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
objectsBound resolving mSlot named = case (mSlot, named) of
  (Nothing, _) -> id
  -- No slot names an empty set.
  (Just _, []) -> id
  (Just slot, [only]) -> bindSlot resolving slot only
  (Just slot, several) -> bindObjectsSlot resolving slot (Seq.fromList several)

-- CR 508.4 / 509.4: run `create` with these riders and put its tokens into
-- combat once they have entered: here for those it entered, and as
-- Event.enteringAtOnce ends for those it deferred (intoCombatAfterEntry). After
-- the entry loops, since CR 614.16's replacement settles the COUNT first.
creatingIntoCombat :: Maybe AttackChoice.AttackChoice -> Maybe BlockChoice.BlockChoice -> Game.Type.Game [ObjectId.ObjectId] -> Game.Type.Game [ObjectId.ObjectId]
creatingIntoCombat attacking blocking create = do
  (made, deferred) <- Event.deferringRiders attacking blocking create
  intoCombat attacking blocking (filter (\x -> Set.notMember x deferred) made)
  pure made

-- Event.enteringAtOnce's `afterEntry` (creatingIntoCombat).
intoCombatAfterEntry :: DeferredLot.DeferredLot -> [ObjectId.ObjectId] -> Game.Type.Game ()
intoCombatAfterEntry lot = intoCombat (DeferredLot.attacking lot) (DeferredLot.blocking lot)

-- CR 508.4 / 509.4. The defending player's choice and the CR 506.3e / 509.4a
-- no-op conditions are Parun.Engine.Combat's.
intoCombat :: Maybe AttackChoice.AttackChoice -> Maybe BlockChoice.BlockChoice -> [ObjectId.ObjectId] -> Game.Type.Game ()
intoCombat attacking blocking made = do
  Foldable.for_ attacking (\specified -> Foldable.traverse_ (Combat.putOntoBattlefieldAttacking specified) made)
  Foldable.for_ blocking (\blocked -> Foldable.traverse_ (Combat.putOntoBattlefieldBlocking blocked) made)

-- CR 608.2c / 608.2e: a search's shuffle is the card's next instruction, so one
-- made while an event was open (a ForEach pass) waits for it to close, then
-- shuffles each library once
-- (data/scenarios/land-equilibrium/cr-614-6-natural-balance-shuffles-in-the-land-wheel-of-sun-and-moon-put-on-the-bottom.json).
-- So does a redirected entry's shuffle (Event.shuffleForEntry).
runPendingShuffles :: Game.Type.Game ()
runPendingShuffles = do
  open <- State.gets Event.eventOpen
  pending <- State.gets (Scratch.pendingShuffles . GameState.scratch)
  Monad.unless (open || Seq.null pending) $ do
    State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.pendingShuffles = Seq.empty}})
    Foldable.for_ (ListUtils.nubOrdOn snd (Foldable.toList pending)) (\(cause, pid) -> Event.causedBy cause (Event.shuffleLibrary pid))

-- `bound` without the objects in `gone`, the tokens an action minted that did
-- not enter. A binding left naming nothing is dropped, as objectsBound never
-- writes one.
withoutObjects :: Set.Set ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName Binding.Type.Binding
withoutObjects gone
  | Set.null gone = id
  | otherwise = Map.mapMaybe $ \binding ->
      let kept = Set.filter (maybe True (\x -> Set.notMember x gone) . Recipient.objectOf)
          scrubbed =
            binding
              { Binding.Type.targets = Monad.mfilter (not . Set.null) (fmap kept (Binding.Type.targets binding)),
                Binding.Type.objects = Monad.mfilter (not . Seq.null) (fmap (Seq.filter (\x -> Set.notMember x gone)) (Binding.Type.objects binding))
              }
       in if scrubbed == Binding.Type.empty then Nothing else Just scrubbed

-- CR 111.3: the values the creating effect defines become the token's text, so
-- a computed power or toughness is stamped as a literal. Left as a quantity it
-- would be re-read on every projection, and TurnRegisters.events is cleared at
-- the turn handoff, so the token would lose its P/T.
--
-- A box holding CR 208.2's STAR is left standing for
-- Projection.seedCharacteristicPT to substitute into at layer 7a
-- (consuming-blob-ooze-token-keeps-its-star-plus-one-box). Everything else is
-- settled, as 0 when it cannot be evaluated (CR 208.2a).
--
-- A negative value is kept, not floored (CR 111.3, 208.4a, 107.1b;
-- the-skullspore-nexus-sets-a-negative-total-power-as-its-tokens-base-power-and-toughness).
--
-- `defined` is the Create's `characteristics` rider, frozen (freezeRiders),
-- written as copiable values (CR 111.3) rather than a layer effect, so a copy
-- of the token has them
-- (data/scenarios/activate/riptide-replicator-token-of-the-chosen-color-and-type-is-copiable.json).
-- A default name follows its subtypes (CR 111.4). Parun.EffectLintSpec fences
-- every other modification, and either in addition, off a Create.
bakeTokenCharacteristics :: (Quantity.Type.Quantity -> Maybe Integer) -> Seq.Seq (Modification.Modification ability) -> Card.Type.Card -> Card.Type.Card
bakeTokenCharacteristics eval defined card =
  let bake quantity =
        if Star.containsStar quantity
          then quantity
          else Quantity.Type.Literal (Quantity.determineWith eval quantity)
      bakeFace face =
        Foldable.foldl'
          defineOnToken
          face
            { Face.power = fmap (Power.MkPower . bake . Power.unwrap) (Face.power face),
              Face.toughness = fmap (Toughness.MkToughness . bake . Toughness.unwrap) (Face.toughness face)
            }
          defined
   in card {Card.Type.faces = fmap bakeFace (Card.Type.faces card)}

-- CR 608.2h / 707.9b: a copy effect's exceptions with their numbers measured,
-- once, since they become copiable values. An undeterminable number is 0, and a
-- negative one stands (CR 107.1b).
settleCopyExceptions :: (Quantity.Type.Quantity -> Maybe Integer) -> [CopyException.CopyException Quantity.Type.Quantity ability] -> [CopyException.CopyException Integer ability]
settleCopyExceptions eval = fmap (Identity.runIdentity . Children.copyExceptionChildren (Identity.Identity . Quantity.determineWith eval) Children.copyLeaves)

-- CR 111.3 / 111.4: one modification a Create's rider defines, written onto the
-- token's face (bakeTokenCharacteristics).
defineOnToken :: Face.Face card -> Modification.Modification ability -> Face.Face card
defineOnToken face modification =
  let line = Face.typeLine face
      named subtypes = Text.unwords (Maybe.mapMaybe Subtype.creatureTypeWord subtypes <> [Text.pack "Token"])
      retype subtypes =
        face
          { Face.typeLine = line {TypeLine.subtypes = subtypes},
            Face.name = if CardName.unwrap (Face.name face) == named (TypeLine.subtypes line) then CardName.MkCardName (named subtypes) else Face.name face
          }
   in case modification of
        Modification.Colors ColorScope.AsCharacteristic ChangeMode.Replace colors -> face {Face.colorIndicator = colors}
        Modification.CreatureSubtype ChangeMode.Replace subtype -> retype (filter (Maybe.isNothing . Subtype.creatureTypeWord) (TypeLine.subtypes line) <> [subtype])
        _ -> face

-- CR 608.2c: one clause's instructions, in written order, carrying whether the
-- previous one HAPPENED, which a CR 603.12 reflexive ability armed after it
-- asks (CR 701.28f). Answered off the board, never the opcode
-- (`happenedBetween`, `instructionDone`; data/scenarios/transform's "an ignored
-- convert arms no reflexive", data/scenarios/resolve's "a choice that records
-- no event still arms").
--
-- Effect.ForEach's body runs through `applyClauseStep` per member
-- (Parun.ResolveSpec's "a reflexive armed inside a ForEach").
--
-- Only the instruction IMMEDIATELY before the arm is asked about; a reflexive
-- naming an earlier one is its own clause, gated on what that one bound. A
-- choice written as its own opcode ahead of the act on it
-- (Children.choiceAhead) counts with the act.
--
-- Two rulings settle what the board difference cannot, for CR 603.12 alone
-- (Resolve.recordTaken is CR 118.12's). An "any number" choice is done whatever
-- it picks
-- (yotia-declares-war-tapping-zero-artifacts-still-arms-its-reflexive). A draw
-- or mill that found too few cards (`Bookkeeping.fellShort`) is not
-- (royal-scions-drawing-two-of-four-arms-no-reflexive).
applyClauseEffects ::
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  (Maybe GameState.GameState -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) ->
  [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] ->
  Game.Type.Game ()
applyClauseEffects resolving source applyOne =
  Monad.void . Foldable.foldlM (\previous effect -> fmap Just (applyClauseStep resolving source applyOne previous effect)) Nothing

-- A clause's instructions, one CR 608.2f event where the clause says they are
-- (Clause.simultaneous): a loop pass's bracket, board and aftermath
-- (Parun.Engine.Resolve.Arms.Zones.forEach;
-- cr-608-2f-reins-of-power-leaves-purphoros-turned-on-by-the-creatures-it-takes).
applyClause ::
  Settle.Settle ->
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  (Maybe GameState.GameState -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) ->
  Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) ->
  Game.Type.Game ()
applyClause settle resolving source applyOne clause =
  let run one = applyClauseEffects resolving source one (Foldable.toList (Clause.effects clause))
   in if Clause.simultaneous clause
        then do
          board <- State.get
          Event.simultaneously . Event.together $ Event.asPartOf board DestructionCause.ByEffect (run (\began effect -> applyOne began effect <* Event.noteDeparted))
          -- A regression fence: no card tells Reins of Power's two control
          -- effects at two timestamps from one.
          State.modify' (asOneControlEffect board)
          Settle.entryEffects settle (const True)
          observeAction settle (Just resolving)
          State.modify' Trigger.fileBoards
        else run applyOne

-- One step of applyClauseEffects' fold: `effect` run after `previous`. Apart
-- from the fold for CR 608.2e's loop (Parun.Engine.Resolve.Arms.Zones.forEach),
-- which carries a `previous` per member.
--
-- CR 608.2h / 611.2c / 611.2d: a change joined to the one before it ("gains
-- trample and gets +X/+0") is told the board the first of them began on, so
-- what it reads is read once
-- (fatal-frenzy-reads-its-x-before-the-trample-costs-a-petroglyphs-bonus).
applyClauseStep ::
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  (Maybe GameState.GameState -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) ->
  Maybe Asked ->
  Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) ->
  Game.Type.Game Asked
applyClauseStep resolving source applyOne previous effect = do
  arms <- State.gets (armsReflexive resolving source effect)
  before <- State.get
  let skipped = arms && maybe False (not . instructionDone) previous
      change = changeOf effect
      joined = previous >>= \asked -> if Maybe.isJust change && askedChange asked == change then Just (askedBegan asked) else Nothing
  Monad.unless skipped (applyOne joined effect)
  after <- State.get
  let ahead = maybe False (\asked -> aheadOfNext asked && admitsNone asked) previous
  pure (MkAsked (carriedOut [effect] before after) before after (ahead || choosesAnyNumber effect) (Children.choiceAhead effect) change (Maybe.isJust joined) (Maybe.fromMaybe before joined))

-- One instruction of applyClauseEffects' fold, as the next one asks about it:
-- whether it happened, the states it ran between, whether its choice, or one
-- written ahead of it (Children.choiceAhead), admitted choosing none, and
-- whether it is itself such a choice.
data Asked = MkAsked
  { happened :: Bool,
    askedBefore :: GameState.GameState,
    askedAfter :: GameState.GameState,
    admitsNone :: Bool,
    aheadOfNext :: Bool,
    askedChange :: Maybe (ObjectRef.ObjectRef, Duration.Duration),
    -- Whether it is a change joined to the one before it, and the board the
    -- first of them began on.
    askedJoined :: Bool,
    askedBegan :: GameState.GameState
  }

-- A loop's pass began on one board for all its members, unless the change it
-- made is joined to the pass before's.
beganBy :: GameState.GameState -> Asked -> Asked
beganBy board asked = if askedJoined asked then asked else asked {askedBegan = board}

-- CR 611.2: what a change to objects is a change to, and for how long.
-- Neighbours that agree on both are one effect the DSL writes a part at a time.
changeOf :: Effect.Effect card ability -> Maybe (ObjectRef.ObjectRef, Duration.Duration)
changeOf effect = case effect of
  Effect.ModifyTarget modify -> Just (ModifyTarget.ref modify, ModifyTarget.duration modify)
  _ -> Nothing

-- CR 603.12's "when you do", asked of the instruction before an arm.
instructionDone :: Asked -> Bool
instructionDone asked =
  admitsNone asked
    || ( happened asked
           && Bookkeeping.fellShort (GameState.bookkeeping (askedAfter asked)) == Bookkeeping.fellShort (GameState.bookkeeping (askedBefore asked))
       )

-- CR 107.1c: does this instruction choose "any number", so that choosing none
-- is a full answer? "Up to N" is not (Nihiloor's 2021-07-23 ruling). Only
-- ChoosePermanents and ChosenCardInHand
-- (invasion-of-tarkir-revealing-no-dragons-still-deals-two) are observed; the
-- other arms are a REGRESSION FENCE, since no card in data/cards/ puts them
-- ahead of a mandatory "when you do".
choosesAnyNumber :: Effect.Effect card ability -> Bool
choosesAnyNumber effect =
  let anyNumber howMany = howMany == HowMany.UpTo Nothing
      refChoosesAnyNumber ref = case ref of
        ObjectRef.ChosenPermanents chosen -> anyNumber (ChosenPermanents.count chosen)
        ObjectRef.ChosenCardFromAmong chosen -> anyNumber (ChosenCardFromAmong.count chosen)
        ObjectRef.ChosenCardInHand chosen -> anyNumber (ChosenCardInHand.count chosen)
        ObjectRef.ChosenCardInGraveyard chosen -> anyNumber (ChosenCardInGraveyard.count chosen)
        ObjectRef.AllOf refs -> Foldable.any refChoosesAnyNumber refs
        _ -> False
   in Foldable.any refChoosesAnyNumber (Slots.effectObjectRefs effect) || case effect of
        Effect.ChoosePermanents choice -> anyNumber (ChosenPermanents.count (ChoosePermanents.permanents choice))
        Effect.Discard (Discard.AnyNumber discard) -> Maybe.isNothing (AnyNumberMatching.atMost (AnyNumberDiscard.cards discard))
        Effect.RemoveCountersAmong removal -> case RemoveCountersAmong.count removal of
          RemovalCount.Exactly {} -> False
          RemovalCount.UpTo {} -> False
          RemovalCount.AnyNumber -> True
          RemovalCount.All -> False
        _ -> False

-- CR 608.2f: does this instruction's action reach the destroy, sacrifice,
-- MoveToZone or control funnel, each of which reads the board the action began
-- on?
readsOneBoard :: Effect.Effect card ability -> Bool
readsOneBoard effect = case effect of
  Effect.Destroy {} -> True
  Effect.GainControl {} -> True
  Effect.MoveToZone {} -> True
  Effect.Sacrifice {} -> True
  Effect.PlayerSacrifices {} -> True
  _ -> False

-- CR 608.2f: run `act`, a loop's one action over all its members, against the
-- one board it began on, where it destroys, sacrifices, moves or gives control:
-- last known information (CR 608.2h), the replacements and entry prohibitions
-- in force and the hosts an Aura may take are those from before any member's
-- went, or from the start of the event the loop is itself part of
-- (joinsPayments).
-- (data/scenarios/entry-restriction/cr-614-17a-show-and-tell-puts-a-land-in-beside-worms-of-the-earth.json,
-- data/scenarios/aura/cr-303-4f-retether-returns-rancor-beside-tattoo-ward.json,
-- cr-608-2f-guardian-beast-given-away-first-still-keeps-its-controllers-artifact)
--
-- What poolFor pools is made for every member as the pass ends instead.
onOneBoard :: Settle.Settle -> Effect.Effect card ability -> Game.Type.Game a -> Game.Type.Game a
onOneBoard settle effect act = case poolFor effect of
  -- Pooled around the pass's bracket instead (dealingTogether).
  Just (LoopPool.Damage {}) -> act
  Just pool -> pooling pool act (settlePool settle (\_ -> pure ()))
  Nothing
    | readsOneBoard effect -> do
        board <- State.get
        if Maybe.isJust (Snapshots.enclosingEvent (GameState.snapshots board))
          then act
          else Event.asPartOf board DestructionCause.ByEffect act
    | otherwise -> act

-- CR 608.2f: run `act`, a loop's one action over all its members, with the
-- damage it deals dealt by `deal` as one batch once the pass's event bracket
-- has closed: each source's lifelink is a life gain event of its own
-- (CR 702.15e; rakdos-charm-with-two-lifelinkers-is-two-life-gain-events).
dealingTogether :: ([DamageEvent.DamageEvent] -> Game.Type.Game ()) -> Effect.Effect card ability -> Game.Type.Game a -> Game.Type.Game a
dealingTogether deal effect act = case poolFor effect of
  Just pool@(LoopPool.Damage {}) -> pooling pool act (settlePool Settle.none deal)
  _ -> act

-- CR 608.2f: the empty pool a loop's pass over this instruction fills, one part
-- per member, where it happens for every member at once; Nothing for any other.
-- Each part is measured as it joins, before anything pooled has happened
-- (CR 608.2h). One that records what it did for its own member must know that
-- now, so it is not pooled.
--
-- Unprinted: damage or a life loss that does so, or a limit on counters, in a
-- loop processed together; Parun.CardSpec's "CR 608.2f no loop tallies what its
-- members do together" keeps them out of card data.
poolFor :: Effect.Effect card ability -> Maybe LoopPool.LoopPool
poolFor effect = case effect of
  Effect.LoseLife loss | Maybe.isNothing (LifeLoss.tally loss) -> Just (LoopPool.Losses (LifeLoss.cause loss) Map.empty)
  Effect.GainLife {} -> Just (LoopPool.Gains Map.empty)
  Effect.DealDamage damage | Foldable.all Maybe.isNothing [DealDamage.tally damage, DealDamage.damaged damage, DealDamage.excessTally damage] -> Just (LoopPool.Damage Seq.empty)
  Effect.PutCounters put | Maybe.isNothing (PutCounters.slot put), Maybe.isNothing (PutCounters.totalAtMost put) -> Just (LoopPool.Counters Seq.empty)
  Effect.LoseGame {} -> Just (LoopPool.Losers Set.empty)
  Effect.AttachAll {} -> Just (LoopPool.Attachments Seq.empty)
  Effect.AttachBound {} -> Just (LoopPool.Attachments Seq.empty)
  Effect.AttachTarget {} -> Just (LoopPool.Attachments Seq.empty)
  _ -> Nothing

-- CR 608.2f: does a loop's pass over this instruction come out the same in any
-- order, since it happens for every member at once (poolFor, or a control
-- change recording nothing for its own member) and asks nothing as each part
-- joins? An instruction whose reference might ask keeps the order's prompt.
orderless :: Effect.Effect card ability -> Bool
orderless effect =
  let swept ref = case ref of
        ObjectRef.InSlot {} -> True
        ObjectRef.EachMatching {} -> True
        ObjectRef.EachCardFromAmong {} -> True
        ObjectRef.HostOfBound {} -> True
        ObjectRef.Players {} -> True
        _ -> False
      asks = case effect of
        Effect.PutCounters put -> not (Foldable.all (Foldable.null . PutCountersPart.alternatives) (PutCounters.parts put))
        -- Each part's destination may be a choice (CR 608.2d).
        Effect.AttachAll {} -> True
        Effect.AttachTarget {} -> True
        _ -> False
      together = case effect of
        Effect.GainControl gain -> Maybe.isNothing (GainControl.slot gain)
        _ -> Maybe.isJust (poolFor effect)
   in together && not asks && Foldable.all swept (Slots.effectObjectRefs effect)

-- Run `act` with `pool` open, then, with it closed again, `settling` over what
-- it put there.
pooling :: LoopPool.LoopPool -> Game.Type.Game a -> (LoopPool.LoopPool -> Game.Type.Game ()) -> Game.Type.Game a
pooling pool act settling = do
  outer <- State.gets (Scratch.loopPool . GameState.scratch)
  State.modify' (setPool (Just pool))
  result <- act
  filled <- State.gets (Maybe.fromMaybe pool . Scratch.loopPool . GameState.scratch)
  State.modify' (setPool outer)
  settling filled
  pure result

setPool :: Maybe LoopPool.LoopPool -> GameState.GameState -> GameState.GameState
setPool pool gs = gs {GameState.scratch = (GameState.scratch gs) {Scratch.loopPool = pool}}

-- CR 608.2f: make what a pass pooled happen, for every member at once. Damage
-- is one event per source and recipient
-- (docs/decisions/whether-one-instruction-naming-a-recipient-twice-deals-one-damage-event.md),
-- and counters one placement per permanent, each putter's share its own
-- (docs/decisions/a-dragon-chosen-for-two-colours-gets-its-counters-in-one-placement.md).
settlePool :: Settle.Settle -> ([DamageEvent.DamageEvent] -> Game.Type.Game ()) -> LoopPool.LoopPool -> Game.Type.Game ()
settlePool settle deal pool = case pool of
  LoopPool.Losses cause losses -> Monad.void (Event.loseTogether settle cause losses)
  LoopPool.Gains gains -> Event.holdingDraws settle (Event.gainTogether settle gains)
  LoopPool.Damage events -> deal (Replacement.oneEventPerRecipient (Foldable.toList events))
  LoopPool.Counters shares -> do
    let summed = Map.fromListWith (Map.unionWith (Map.unionWith (+))) (Foldable.toList shares)
        placements = Maybe.mapMaybe (\oid -> fmap ((,) oid) (Map.lookup oid summed)) (ListUtils.nubOrd (fmap fst (Foldable.toList shares)))
    Monad.unless (Foldable.null placements) . Monad.void . Event.simultaneously $ Event.putSharesTogether Nothing placements
  LoopPool.Losers losers -> loseGameTogether losers
  LoopPool.Attachments moves -> attachTogether (Foldable.toList moves)

-- CR 104.3e / 104.4a: these players lose at once, leaving in APNAP order
-- (CR 608.2f).
loseGameTogether :: Set.Set PlayerId.PlayerId -> Game.Type.Game ()
loseGameTogether losers = do
  gs <- State.get
  let alive = Set.fromList (Game.stillPlaying gs)
  Departure.leaveGameTogether True Departure.Type.Lost (filter (\pid -> Set.member pid losers && Set.member pid alive) (Game.apnapOrder gs))

-- CR 608.2f: the board the action now processed is judged on: the enclosing
-- event's where one is open (onOneBoard), else the live one, with the
-- resolution's bindings always live. A permanent the action already took is
-- still on it, so a caller offering a choice must drop those (stillPresent).
-- (oath-of-lim-dul-s-second-sacrifice-is-not-the-creature-the-first-let-go,
-- goblin-assassin-sacrificed-to-its-own-ability-still-counts-bob-s-flip) An
-- ability's own bindings are a regression fence: no loop in data/cards/
-- sacrifices what an ability's earlier instruction bound.
actionBoard :: ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game GameState.GameState
actionBoard resolving source = State.gets $ \live ->
  case Snapshots.enclosingEvent (GameState.snapshots live) of
    Nothing -> live
    Just enclosing -> boardAsOf resolving source (EnclosingEvent.board enclosing) live

-- `board`, an earlier one of this resolution, under what the resolution has
-- bound since (`live`).
boardAsOf :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState -> GameState.GameState
boardAsOf resolving source board live =
  let under now was = was {Object.bindings = Object.bindings now}
      -- One the board lacks is taken as it is live.
      carried oid = maybe id (\now -> Map.insertWith (\_ was -> under now was) oid now) (Game.lookupObject oid live)
   in board
        { GameState.objects = carried source (carried resolving (GameState.objects board)),
          GameState.detachedBindings = GameState.detachedBindings live,
          GameState.scratch = GameState.scratch live,
          GameState.snapshots = (GameState.snapshots board) {Snapshots.stackArchive = Snapshots.stackArchive (GameState.snapshots live)}
        }

-- CR 608.2e: a loop body cut into its actions, each the choices written ahead
-- of it and the instruction that acts on them, if any.
loopActions :: [Effect.Effect card ability] -> [([Effect.Effect card ability], Maybe (Effect.Effect card ability))]
loopActions effects = case span Children.choosesOnly effects of
  ([], []) -> []
  (choices, []) -> [(choices, Nothing)]
  (choices, action : rest) -> (choices, Just action) : loopActions rest

-- CR 603.12: record that an instruction did fewer than the number it named.
fallShort :: Game.Type.Game ()
fallShort = State.modify' (\gs -> gs {GameState.bookkeeping = (GameState.bookkeeping gs) {Bookkeeping.fellShort = Bookkeeping.fellShort (GameState.bookkeeping gs) + 1}})

-- CR 603.12: did the instruction that took the game from `before` to `after`
-- HAPPEN? Also CR 118.12's "started to pay a mandatory cost", for
-- Resolve.recordTaken. Yes when it recorded a game event, or when the board
-- changed: this is the implementation's test for both rules, not a reading.
-- GameState.bookkeeping and GameState.snapshots are skipped whole
-- (data/scenarios/transform's "an ignored convert arms no reflexive",
-- data/scenarios/aura's "Thorin's Equipment go to its target"), so a field
-- added to either is not a difference; a field added anywhere else is.
--
-- What is left are board fields an instruction writes whether or not it did
-- anything, each skipped here by name (data/scenarios/resolve's "a choice that
-- records no event still arms", Parun.ResolveSpec's "Victimize with no creature
-- to sacrifice"):
--
--  - CR 121.4's drewFromEmpty, an attempted draw: a regression fence, since no
--    card in data/cards/ hangs an "if you do" off a mandatory draw alone.
--  - CR 607.2a's exiledWith and CR 406.4's exilePiles, which applyEffectWith
--    prunes after EVERY instruction.
--  - CR 702.30a's Object.controlClock, stamped by the control sample
--    applyEffectWith retakes after every instruction.
--  - Every bound AMOUNT, since a tally binds zero for an instruction that did
--    nothing, and a slot holding nothing else is dropped, so a FIRST zero bind
--    is no difference either (detachedBindings: Parun.OutsideTheGameSpec's "a
--    zero tally a wish-taken spell files"). A vote tally is compared, as the
--    vote arm binds one only once a ballot is cast.
--  - Every slot Bookkeeping.loopGroups lists for its holder, which an object
--    loop clears and fills (Arms.Zones.forEach) whether or not its body did
--    anything.
--
-- Compared, as no instruction changes them without an act: damagePreventedBy,
-- Scratch.ambientAmounts (restored before the arms that set it return) and
-- CR 701.24a's Object.exposed.
happenedBetween :: GameState.GameState -> GameState.GameState -> Bool
happenedBetween before after =
  let tallyless :: Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName Binding.Type.Binding
      tallyless = Map.filter (/= Binding.Type.empty) . Map.map (\binding -> binding {Binding.Type.amount = Nothing})
      groups = Bookkeeping.loopGroups (GameState.bookkeeping after)
      groupless oid x = Map.withoutKeys x (Map.findWithDefault Set.empty oid groups)
      objectTallyless :: Map.Map ObjectId.ObjectId Object.Object -> Map.Map ObjectId.ObjectId Object.Object
      objectTallyless = Map.mapWithKey (\oid obj -> obj {Object.bindings = tallyless (groupless oid (Object.bindings obj)), Object.controlClock = Map.empty})
      comparable gs =
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.events = Seq.empty,
                  TurnRegisters.wouldCreateTokens = Set.empty,
                  TurnRegisters.wouldDraw = Set.empty,
                  TurnRegisters.wayBehind = Set.empty,
                  TurnRegisters.mostOnStack = 0
                },
            GameState.bookkeeping = GameState.bookkeeping before,
            GameState.snapshots = GameState.snapshots before,
            -- Written only at the turn handoff, which no instruction spans;
            -- `before`'s on both sides, so the comparison does not walk the game.
            GameState.history = (GameState.history gs) {History.pastTurns = History.pastTurns (GameState.history before)},
            GameState.drewFromEmpty = GameState.drewFromEmpty before,
            GameState.links = (GameState.links gs) {Links.exiledWith = Links.exiledWith (GameState.links before), Links.exilePiles = Links.exilePiles (GameState.links before)},
            GameState.objects = objectTallyless (GameState.objects gs),
            GameState.detachedBindings = Map.filter (not . Map.null) (fmap tallyless (GameState.detachedBindings gs))
          }
   in Seq.length (TurnRegisters.events (GameState.turn after)) > Seq.length (TurnRegisters.events (GameState.turn before))
        || comparable before /= comparable after

-- Whether these instructions happened between the two states, as "if you do"
-- and "when you do" ask it: `happenedBetween`, except where every one only
-- offers a cast or a play, whether a spell became cast (CR 601.2i) or a land
-- was played. A cast taken back is no cast, though the mana abilities CR 734.1
-- lets its player keep are a difference
-- (cr-601-2-helmut-zemo-gets-no-counter-for-a-cast-taken-back). And where every
-- one shuffles objects in, whether one moved, wherever a replacement sent it
-- (CR 118.11): shuffling the library alone (CR 701.24c) is not the cost
-- (docs/decisions/whether-if-you-do-follows-a-shuffle-with-nothing-to-shuffle-in.md).
carriedOut :: (Foldable t) => t (Effect.Effect card ability) -> GameState.GameState -> GameState.GameState -> Bool
carriedOut effects before after =
  let logged = TurnRegisters.events . GameState.turn
      recorded p = Foldable.any (p . LoggedEvent.event) (Seq.drop (Seq.length (logged before)) (logged after))
      every p = not (Foldable.null effects) && Foldable.all p effects
      isShuffle event = case event of
        GameEvent.PlayerActed PlayerActed.MkPlayerActed {PlayerActed.action = PlayerAction.Shuffle} -> True
        _ -> False
      isPlay event = case event of
        GameEvent.SpellCast {} -> True
        GameEvent.LandPlayed {} -> True
        _ -> False
   in if every Children.offersPlay
        then recorded isPlay
        else if every Children.shufflesIn then recorded (not . isShuffle) else happenedBetween before after

-- CR 603.12: does this instruction create a REFLEXIVE triggered ability?
-- Resolved as the arm itself resolves it, and answered by the created ability's
-- trigger condition, never by which card armed it.
armsReflexive :: ObjectId.ObjectId -> ObjectId.ObjectId -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> GameState.GameState -> Bool
armsReflexive resolving source effect gs = case effect of
  Effect.ArmDelayedTrigger arm ->
    maybe
      False
      ((== TriggerCondition.Reflexive) . TriggeredAbility.condition)
      (Foldable.asum [Projection.armedDelayedAbility resolving source arm gs, Keyword.mintedDelayedAbility (ArmDelayedTrigger.name arm)])
  _ -> False

-- The players a PlayerRef names, in CR 101.4's APNAP order; playerRefPlayers
-- answers in PlayerId order.
apnapPlayersOf :: PlayerRef.PlayerRef -> Resolution.Resolution -> GameState.GameState -> [PlayerId.PlayerId]
apnapPlayersOf ref resolution gs =
  let named = Slots.playerRefPlayers resolution gs ref
   in filter (\pid -> Foldable.elem pid named) (Game.apnapOrder gs)

-- The players a PlayerRef names as DECIDERS (a payer, CR 118.12; a "may" asker,
-- CR 603.5; a chooser, CR 608.2d), read WITHOUT Players.resolution's CR 801.10
-- cut, which is for players the effect affects. A departed decider stays named,
-- so CR 800.4f and 800.4g can answer for them. In PlayerId order.
decidersOf :: Resolution.Resolution -> GameState.GameState -> PlayerRef.PlayerRef -> [PlayerId.PlayerId]
decidersOf resolution gs ref =
  Maybe.fromMaybe [] (Players.named (Slots.resolutionReads resolution gs) {Players.reaches = const True} gs ref)

-- decidersOf in CR 101.4's APNAP order, each seat once. CR 801.5c: a named
-- decider outside the range is still the one asked
-- (data/scenarios/range-of-influence/cr-801-10-a-payer-outside-the-controller-s-range-is-still-offered-the-payment.json).
apnapDecidersOf :: PlayerRef.PlayerRef -> Resolution.Resolution -> GameState.GameState -> [PlayerId.PlayerId]
apnapDecidersOf ref resolution gs =
  let named = decidersOf resolution gs ref
   in filter (\pid -> Foldable.elem pid named) (Game.apnapOrder gs)

-- The ONE seat a PlayerRef names, for a designation only one player has
-- (CR 726.3, 727.3); one naming nobody or several moves nothing (CR 101.3).
oneSeat :: Resolution.Resolution -> GameState.GameState -> PlayerRef.PlayerRef -> Maybe PlayerId.PlayerId
oneSeat resolution gs ref = case Slots.playerRefPlayers resolution gs ref of
  [pid] -> Just pid
  _ -> Nothing

-- CR 110.2a: whose control each object a move puts onto the battlefield enters
-- under (Nothing for its owner), and who puts it there (Nothing for that same
-- player, Holder.Putter). A stated control leaves the resolving controller the
-- putter, and a division its own. A reference naming no one player moves
-- nothing (CR 101.3).
entryHandover :: Resolution.Resolution -> GameState.GameState -> EntryController.EntryController -> Maybe (ObjectId.ObjectId -> (Maybe PlayerId.PlayerId, Maybe PlayerId.PlayerId))
entryHandover resolution gs under =
  let seat = oneSeat resolution gs
      handedTo putter who = (Just who, if who == putter then Nothing else Just putter)
   in case under of
        EntryController.Instructed who -> fmap (\pid -> const (Just pid, Nothing)) (seat who)
        EntryController.EachOwner -> Just (const (Nothing, Nothing))
        EntryController.Stated Nothing -> Just (const (Nothing, Just (Resolution.controller resolution)))
        EntryController.Stated (Just who) -> fmap (\pid -> const (Just pid, Just (Resolution.controller resolution))) (seat who)
        EntryController.Divided (EntryDivision.MkEntryDivision putterRef slot underRef) -> do
          putter <- seat putterRef
          other <- seat underRef
          let handed = Map.findWithDefault Set.empty slot (Filter.slotObjects (Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)))
          Just (\oid -> handedTo putter (if Set.member oid handed then other else putter))

-- CR 101.4b: the picks made so far in the enclosing loop that this seat knows
-- of, each beside its chooser: not another player's secret ones, unless
-- Decide.privyTo lets it see them.
earlierPicks :: PlayerId.PlayerId -> GameState.GameState -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId)
earlierPicks who gs =
  let known pick = not (LoopPick.secret pick) || Set.member who (Decide.privyTo (LoopPick.chooser pick) gs)
   in fmap (\pick -> (LoopPick.chooser pick, LoopPick.picked pick)) (Seq.filter known (Maybe.fromMaybe Seq.empty (Scratch.loopPicks (GameState.scratch gs))))

-- CR 101.4b: a pick joins the enclosing loop's record; outside one, nothing.
recordLoopPick :: LoopPick.LoopPick -> GameState.GameState -> GameState.GameState
recordLoopPick pick gs = gs {GameState.scratch = (GameState.scratch gs) {Scratch.loopPicks = fmap (|> pick) (Scratch.loopPicks (GameState.scratch gs))}}

-- CR 608.2d: what a guess at a secretly chosen permanent offers its guesser.
guessedAmong :: Filter.Type.Filter Keyword.Type.Keyword -> PlayerRef.PlayerRef -> ChosenPermanents.ChosenPermanents
guessedAmong among guesser =
  ChosenPermanents.MkChosenPermanents
    { ChosenPermanents.filter = among,
      ChosenPermanents.chooser = guesser,
      ChosenPermanents.count = HowMany.one,
      ChosenPermanents.total = Nothing,
      ChosenPermanents.zone = Zone.Battlefield,
      ChosenPermanents.ownZones = Set.empty,
      ChosenPermanents.selection = CardSelection.ByChoice,
      ChosenPermanents.differentIn = Set.empty
    }

-- CR 608.2d's choice in a shared zone, one asker for every opcode: the
-- candidates are read before the instruction acts (CR 608.2c), under the
-- ability's own reading of the Filter whoever chooses (CR 109.5). Answers the
-- seat asked beside the picks, nobody for a random one.
--
-- A seat is offered only what `offered` says the instruction can act on; a
-- random pick is not narrowed (Tyrant of Discord's ruling).
chosenPermanents :: Members -> AnyNumberOf.AnyNumberOf -> Resolution.Resolution -> ChosenPermanents.ChosenPermanents -> Game.Type.Game (Maybe PlayerId.PlayerId, [ObjectId.ObjectId])
chosenPermanents offered purpose resolution choice = do
  gs <- boardOf offered
  live <- State.get
  let candidates = stillPresent live (Slots.chosenCandidates resolution gs choice)
      chooser = ChosenPermanents.chooser choice
      count = ChosenPermanents.count choice
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      viewOf = Slots.effectViewOf resolution gs
      amount = maybe 0 Integer.toNaturalSaturating . Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution)
      weighs = Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution)
      differentIn = ChosenPermanents.differentIn choice
      -- CR 608.2d: no pick shares a differentIn value with one before it.
      apart taken oid = Foldable.length (differing differentIn gs (oid : taken)) == Foldable.length taken + 1
      bounds =
        Foldable.toList (fmap (withinTotal weighs amount) (ChosenPermanents.total choice)) <> (Monad.guard (not (Set.null differentIn)) *> [apart])
      admits = if Foldable.null bounds then Nothing else Just (\taken oid -> Foldable.all (\bound -> bound taken oid) bounds)
  case ChosenPermanents.selection choice of
    -- Randomness asks no seat; a ceiling is drawn in full.
    --
    -- Unprinted: a random pick beside a chooser other than the resolving
    -- controller, or beside an "up to" count, would need a reading of who
    -- draws and how many; Parun.EffectLintSpec's "no random permanent pick
    -- names a chooser or an up-to count" keeps it out of card data.
    CardSelection.AtRandom -> (,) Nothing <$> Game.drawDistinct Prompt.RandomObject (maybe (List.genericLength candidates) amount (HowMany.quantity count)) candidates
    -- CR 406.4: a face-down exiled candidate is offered by pile
    -- (cr-406-4-blight-herder-names-a-face-down-pile-twice-and-draws-each-card-at-random).
    CardSelection.ByChoice ->
      pickByChooser
        resolution
        chooser
        (\who -> let earlier = earlierPicks who gs in Target.onePiled (Resolution.source resolution) earlier (\decider asked pool -> Prompt.ChoosePermanent decider asked (Resolution.source resolution) pool earlier Nothing) who)
        (\decider who pool ceiling_ -> Prompt.ChooseAnyNumber decider who (Resolution.source resolution) purpose pool ceiling_ (earlierPicks who gs))
        amount
        count
        admits
        (case offered of Possible _ can -> filter (\oid -> can oid gs) candidates; Present -> candidates; LastKnown -> candidates)

-- CR 608.2d: may a candidate join the picks so far under a TotalCap? Each is
-- weighed against its own projection, a negative weight counting as it is
-- (CR 107.1b; Destined Confrontation's ruling, 2025-10-02;
-- cr-107-1b-destined-confrontation-counts-a-negative-power-as-it-is) and an
-- unevaluable one as zero (CR 107.2).
withinTotal :: (ObjectId.ObjectId -> Quantity.Type.Quantity -> Maybe Integer) -> (Quantity.Type.Quantity -> Natural.Type.Natural) -> TotalCap.TotalCap -> [ObjectId.ObjectId] -> ObjectId.ObjectId -> Bool
withinTotal weighs amount (TotalCap.MkTotalCap weight most) taken oid =
  Foldable.sum (fmap (\pick -> Maybe.fromMaybe 0 (weighs pick weight)) (oid : taken)) <= toInteger (amount most)

-- Game.pickCounted with the seat a chooser ref names. CR 801.5a under a limited
-- range: the seat is settled FIRST and offered only what is `choosable` by it
-- (data/scenarios/range-of-influence/cr-801-5a-a-chooser-handed-the-choice-names-only-permanents-in-their-own-range.json,
-- data/scenarios/planechase/cr-801-18-a-phenomenon-s-chooser-names-a-creature-outside-their-range.json).
-- Under an unlimited range the seat is asked only where a real choice remains.
--
-- CR 733.3 inside a RepeatIf (Bookkeeping.repeatPicks): the seat is settled
-- first here too, and offered nothing it is refused.
pickByChooser ::
  Resolution.Resolution ->
  PlayerRef.PlayerRef ->
  (PlayerId.PlayerId -> [ObjectId.ObjectId] -> Game.Type.Game (Maybe ObjectId.ObjectId)) ->
  (Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Maybe Natural.Type.Natural -> Prompt.Prompt (Set.Set ObjectId.ObjectId)) ->
  (Quantity.Type.Quantity -> Natural.Type.Natural) ->
  HowMany.HowMany ->
  Maybe ([ObjectId.ObjectId] -> ObjectId.ObjectId -> Bool) ->
  [ObjectId.ObjectId] ->
  Game.Type.Game (Maybe PlayerId.PlayerId, [ObjectId.ObjectId])
pickByChooser resolution chooser one_ several amount count admits candidates = do
  gs <- State.get
  let named = namesChooser resolution gs chooser
      asked = askedChooser resolution chooser
      unlimited = Map.null (RangeOfInfluence.unwrap (GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs))))
      refusals = maybe Map.empty RepeatPicks.refused (Bookkeeping.repeatPicks (GameState.bookkeeping gs))
  (seat, picked) <-
    if unlimited && Map.null refusals
      then Game.pickCounted named asked one_ several amount count admits candidates
      else do
        seat <- if named then asked else pure Nothing
        now <- State.get
        let reachable = choosable (Resolution.source resolution) (Resolution.controller resolution) now
            offered who oid = reachable who oid && not (Set.member oid (Map.findWithDefault Set.empty who refusals))
        case seat of
          Nothing -> pure (Nothing, [])
          Just who -> Game.pickCounted True (pure (Just who)) one_ several amount count admits (filter (offered who) candidates)
  -- CR 733.3: a pick a seat was asked for joins its RepeatIf run's record.
  Foldable.for_ seat $ \who ->
    Monad.unless (Foldable.null picked) $
      State.modify' (\g -> g {GameState.bookkeeping = (GameState.bookkeeping g) {Bookkeeping.repeatPicks = fmap (\picks -> picks {RepeatPicks.picked = Map.insertWith Set.union who (Set.fromList picked) (RepeatPicks.picked picks)}) (Bookkeeping.repeatPicks (GameState.bookkeeping g))}})
  pure (seat, picked)

-- | CR 801.5a: may `who` be offered this object by an instruction of
-- `controller`'s `source`? A permanent within the chooser's range (CR 801.2d).
-- A card nobody controls where its owner is in the CONTROLLER's range instead
-- (CR 801.10, 108.4a;
-- data/scenarios/range-of-influence/cr-801-5c-an-opponent-out-of-range-of-fact-or-fiction-s-*).
-- Anything for a planar source (CR 801.18), and for an object that is gone
-- (CR 608.2h).
choosable :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> Bool
choosable source controller gs =
  let grants = Projection.controlGrants gs
      ranger who oid = if Set.member oid (GameState.battlefield gs) then who else controller
   in \who oid ->
        not (Map.member oid (GameState.objects gs))
          || Foldable.all (\you -> Projection.objectInRangeGiven grants you oid gs) (Plane.rangePerspective source (ranger who oid) gs)

-- Whether askedChooser would name a seat, without the ask.
namesChooser :: Resolution.Resolution -> GameState.GameState -> PlayerRef.PlayerRef -> Bool
namesChooser resolution gs ref = case ref of
  PlayerRef.Relative relation -> not (Foldable.null (Players.chooserOffer (Resolution.controller resolution) gs relation))
  _ -> Foldable.length (decidersOf resolution gs ref) == 1

-- The ONE seat a choice opcode's chooser reference names. A RELATION goes
-- through Players.chooserOffer (CR 801.5c); any other reference naming nobody
-- or several answers Nothing (CR 101.3).
--
-- CR 800.4g: a departed chooser is replaced by a seat the controller picks
-- (data/scenarios/departure/cr-800-4g-a-dead-defending-player-s-choice-for-drana-is-made-by-another-opponent.json).
-- For a COST CR 800.4f leaves it unpaid instead (payGatePaidBy).
askedChooser :: Resolution.Resolution -> PlayerRef.PlayerRef -> Game.Type.Game (Maybe PlayerId.PlayerId)
askedChooser resolution ref = do
  gs <- State.get
  case (ref, decidersOf resolution gs ref) of
    (PlayerRef.Relative relation, _) -> Players.chooseOne (Resolution.controller resolution) (Resolution.source resolution) Nothing (Players.chooserOffer (Resolution.controller resolution) gs relation)
    (_, [named]) -> Players.answering (Resolution.controller resolution) (Resolution.source resolution) named
    _ -> pure Nothing

-- CR 701.3a for several movers going to their destinations together. A loop's
-- wait for its pass to end (poolFor), so every member's pick is made before
-- anything moves. A mover named for several destinations goes to the one its
-- controller picks (CR 301.5c / 303.4d;
-- reckless-crew-attaches-an-equipment-picked-twice-to-one-dwarf-and-sacrifices-neither).
--
-- CR 608.2f: every move is judged on the board before the first
-- (data/scenarios/aura/cr-303-4j-bruna-gathers-an-aura-beside-tattoo-ward.json).
--
-- CR 613.7m: they take CR 701.3c's stamps in APNAP order, each seat choosing
-- its own, asked before the fold that mints them and only of the movers the
-- move will restamp (CR 701.3b; data/scenarios/restamp's "orders Auras attached
-- together" pair).
attachTogether :: [(ObjectId.ObjectId, Recipient.Recipient)] -> Game.Type.Game ()
attachTogether moves = do
  gs <- State.get
  case Scratch.loopPool (GameState.scratch gs) of
    Just (LoopPool.Attachments earlier) -> State.modify' (setPool (Just (LoopPool.Attachments (earlier <> Seq.fromList moves))))
    _ -> do
      settled <- Traversable.for (ListUtils.nubOrd (fmap fst moves)) $ \mover ->
        case ListUtils.nubOrd (fmap snd (filter ((== mover) . fst) moves)) of
          [only] -> pure (Just (mover, only))
          several -> fmap ((,) mover . Recipient.ToObject) <$> Attach.arbitrate mover (Maybe.mapMaybe Recipient.objectOf several)
      let judged mover recipient _ = Attach.attachmentFor mover recipient gs
          moving = filter (\(mover, recipient) -> Maybe.isJust (Attach.moveFor judged mover recipient gs)) (Maybe.catMaybes settled)
      ordered <- Restamp.order (fmap fst moving)
      Foldable.for_ (Maybe.mapMaybe (\mover -> Foldable.find ((== mover) . fst) moving) ordered) (uncurry (Event.attachVia judged))

-- | Which members of a bound group a "from among them" choice offers.
data Members
  = -- | CR 400.7: those still in the game, for an instruction acting on its pick.
    Present
  | -- | CR 608.2h: every one, a departed member by last known information, for an instruction only reading its pick; a sweep's are also what a departed player it names controlled (CR 800.4i).
    LastKnown
  | -- | CR 608.2d: those still in the game, a pick offered only those the predicate says the instruction can act on, both read off the board given.
    Possible (Game.Type.Game GameState.GameState) (ObjectId.ObjectId -> GameState.GameState -> Bool)

-- The board an ask reads its candidates off (actionBoard for a sacrifice).
boardOf :: Members -> Game.Type.Game GameState.GameState
boardOf offered = case offered of
  Present -> State.get
  LastKnown -> State.get
  Possible board _ -> board

-- CR 608.2d: the candidates an ask may offer, those the instruction can act on.
possibleAmong :: Members -> GameState.GameState -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
possibleAmong offered gs = case offered of
  Present -> id
  LastKnown -> id
  Possible _ can -> filter (\oid -> can oid gs)

-- CR 608.2d: could a move with these riders put the object onto the
-- battlefield? Not where an entry prohibition bars it, nor where the card
-- itself does, nor where it is a token off the battlefield (CR 111.8), nor
-- where it is an Aura with nothing to enchant among the hosts CR 303.4f gives
-- it, or those the riders name (CR 303.4g, 303.4i; the cr-303-4i-* scenarios).
-- Shared by the MoveToZone arm and effectIsImpossible, so the offer and the
-- pick cannot disagree.
canEnter ::
  Resolution.Resolution ->
  EntryRiders.EntryRiders count ability ->
  ObjectId.ObjectId ->
  GameState.GameState ->
  Bool
canEnter resolution entry target g =
  let barred = maybe False (\from -> EntryRestriction.prohibited target from g) (Game.zoneOf target g)
      shown = if EntryRiders.transformed entry then Attach.showingFace (fmap Face.name (Game.cardOf target g >>= Card.backFace)) target g else g
      asItself = Maybe.isNothing (EntryRiders.faceDown entry) && Seq.null (EntryRiders.characteristics entry)
      staysPut = Foldable.any (Event.cardStaysPut entry (Projection.cardTypesOf target g)) (Game.cardOf target g) || Foldable.any Game.tokenHasLeftTheBattlefield (Game.lookupObject target g)
      owner = fmap Object.owner (Game.lookupObject target g)
      chooser = entryHandover resolution g (EntryRiders.under entry) >>= \seats -> fst (seats target) Applicative.<|> owner
      hostless = case chooser of
        Just who -> asItself && Set.member (Subtype.Listed ListedSubtype.Aura) (Projection.subtypesOf target shown) && Foldable.null (hostsNamed resolution entry g shown (Attach.entryHostsFor who target shown))
        Nothing -> False
      refused = asItself && EntryRestriction.prohibitedArrival chooser target shown
   in not barred && not staysPut && not refused && not hostless

-- CR 608.2d: may an Effect.Search naming no library, which is a card's "put"
-- rather than a search (CR 701.23b), offer the card? Not where it would put it
-- onto the battlefield and it can't enter (canEnter). A search of a library
-- finds the card all the same (CR 701.23a), and so does a put attached to a
-- fixed host (Danitha, Benalia's Hope's ruling, 2022-09-09). Shared by the
-- Search arm and effectIsImpossible, so the offer and the pick cannot disagree.
-- (cr-608-2d-swift-warkite-under-grafdiggers-cage-offers-only-the-hand-s-creature)
mayBePut ::
  Resolution.Resolution ->
  Set.Set Zone.Zone ->
  SearchDestination.SearchDestination ->
  Maybe EntryController.EntryController ->
  PlayerId.PlayerId ->
  ObjectId.ObjectId ->
  GameState.GameState ->
  Bool
mayBePut resolution zones destination under searcher oid gs =
  let riders = EntryRiders.defaultValue {EntryRiders.under = Maybe.fromMaybe (EntryController.Instructed (PlayerRef.Specific searcher)) under}
      puts = Foldable.elem destination [SearchDestination.Battlefield, SearchDestination.BattlefieldTapped]
   in Set.member Zone.Library zones || not puts || canEnter resolution riders oid gs

-- CR 608.2d: the view with Filter.View.canEnterBattlefield answered, canEnter
-- asked with the default riders under each player still in the game.
asEntrant ::
  Resolution.Resolution ->
  GameState.GameState ->
  ObjectId.ObjectId ->
  Filter.View ->
  Filter.View
asEntrant resolution gs oid view =
  view {Filter.canEnterBattlefield = Foldable.any (\pid -> canEnter (resolution {Resolution.controller = pid}) EntryRiders.defaultValue oid gs) (Game.stillPlaying gs)}

-- Slots.matchingFromAmong for a ChosenCardFromAmong's own filter, which may ask
-- Filter.CanEnterBattlefield (Thieves' Auction's 2004 ruling;
-- thieves-auction-ends-with-a-land-worms-of-the-earth-bars-left-in-exile).
choosableFromAmong ::
  Resolution.Resolution ->
  GameState.GameState ->
  Filter.Type.Filter Keyword.Type.Keyword ->
  [ObjectId.ObjectId] ->
  [ObjectId.ObjectId]
choosableFromAmong resolution gs =
  Slots.matchingFromAmongWith (asEntrant resolution gs) resolution gs

-- CR 303.4f, 303.4i: those of `hosts` the riders let the entering permanent be
-- attached to: every one where they name none, else those the effect's filter
-- describes (objects, never players) or the slot names. Shared by the
-- MoveToZone arm and canEnter. The slot is read off `live`, the filter on
-- `board`, which shows the permanent as it will enter.
hostsNamed ::
  Resolution.Resolution ->
  EntryRiders.EntryRiders count ability ->
  GameState.GameState ->
  GameState.GameState ->
  [Recipient.Recipient] ->
  [Recipient.Recipient]
hostsNamed resolution entry live board hosts =
  let among named = filter (\host -> Foldable.elem host named) hosts
   in case EntryRiders.attachedTo entry of
        Nothing -> hosts
        Just (EntryHost.Chosen _ _ filter_) -> among (fmap Recipient.ToObject (Slots.matchingFromAmong resolution board filter_ (Maybe.mapMaybe Recipient.objectOf hosts)))
        Just (EntryHost.Specified _ slot) ->
          let objects = filter (not . Count.lostToHiddenZone live) (Maybe.fromMaybe [] (boundMembers (Resolution.legal resolution) (Resolution.resolving resolution) slot live))
           in among (fmap Recipient.ToObject objects <> playersIn slot (Resolution.legal resolution))

-- | CR 303.4i / 608.2b: the players a slot names, those still legal, as hosts.
playersIn :: SlotName.SlotName -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> [Recipient.Recipient]
playersIn slot legal = filter (Maybe.isJust . Recipient.playerOf) (Slots.legalMany slot legal)

-- The objects an ObjectRef names, for every opcode whose ref may be a CR 608.2d
-- question: the asking arms are answered here in the Game monad, every other
-- arm is objectRefObjects' pure sweep (CR 608.2c). The ONE asker, so no two
-- opcodes can ask a ref differently; which (opcode, arm) pairs a card may write
-- is Parun.EffectLintSpec's inertChoosers.
--
-- Every ask reads its candidates off the board before the instruction acts and
-- filters the answer rather than trusting it. `forKind` is the counter kind the
-- pick is for, read by the chosen OneAmong arm alone.
askingObjects ::
  Members ->
  Maybe (CounterKind.CounterKind Keyword.Type.Keyword) ->
  Resolution.Resolution ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  ObjectRef.ObjectRef ->
  Game.Type.Game [ObjectId.ObjectId]
askingObjects offered forKind resolution chosen ref =
  let swept :: Game.Type.Game [ObjectId.ObjectId]
      swept = fmap (\gs -> Slots.objectRefObjects resolution gs ref) (boardOf offered)
      -- CR 400.7j: a slot's discarded card a hidden zone holds is not found
      -- (malcolm-alluring-scoundrel-offers-no-cast-*).
      findable = (\gs -> filter (not . Count.lostToHiddenZone gs)) <$> State.get <*> swept
   in case ref of
        ObjectRef.ChosenCardInGraveyard fromGraveyard -> chosenCardsInGraveyard offered resolution fromGraveyard
        ObjectRef.ChosenCardInHand inHand -> chooseCardsInHand offered resolution inHand
        ObjectRef.ChosenCardFromAmong from -> chooseCardFromAmong offered resolution chosen from
        ObjectRef.RandomCard random -> randomCards [] resolution random
        ObjectRef.RandomCardInGraveyard random -> randomCardsInGraveyard resolution random
        -- The pool is read or asked first, then one drawn from it. The pool's
        -- InSlot reads `legal`, so a target CR 608.2b made illegal is not among
        -- them. By choice it is the controller's pick (CR 608.2d), offered only
        -- what is `choosable`
        -- (data/scenarios/range-of-influence/cr-801-5a-ruin-processor-is-not-offered-an-exiled-card-owned-outside-the-range.json),
        -- a face-down exiled card by pile (CR 406.4).
        --
        -- `offered` narrows the pool for a draw too: one instruction both picks
        -- and acts (Chaos Defiler's 2022-10-07 ruling). A card choosing at
        -- random in an instruction of its own writes ChoosePermanents, whose
        -- draw chosenPermanents leaves whole.
        ObjectRef.OneAmong selection inner -> do
          named <- askingObjects offered Nothing resolution chosen inner
          pool <- fmap (\gs -> possibleAmong offered gs named) (boardOf offered)
          Maybe.maybeToList <$> case selection of
            CardSelection.AtRandom -> Game.drawAmong Prompt.RandomObject pool
            CardSelection.ByChoice -> do
              reachable <- State.gets (\gs -> choosable (Resolution.source resolution) (Resolution.controller resolution) gs (Resolution.controller resolution))
              Target.onePiled (Resolution.source resolution) Seq.empty (\decider who candidates -> Prompt.ChoosePermanent decider who (Resolution.source resolution) candidates Seq.empty forKind) (Resolution.controller resolution) (filter reachable pool)
        ObjectRef.ChosenPermanents choice -> snd <$> chosenPermanents offered AnyNumberOf.Permanents resolution choice
        -- Each asked or read in the order written, before anything moves.
        ObjectRef.AllOf refs -> allOf (askingObjects offered forKind resolution chosen) resolution refs
        -- Exhaustive with no `_`: a new asking arm falling through to
        -- objectRefObjects would name nothing.
        ObjectRef.InSlot _ -> findable
        ObjectRef.EachMatching filter_ -> case offered of
          LastKnown -> fmap (<>) swept <*> State.gets (\gs -> Slots.departedMatching resolution gs filter_)
          Present -> swept
          Possible _ _ -> swept
        ObjectRef.EachCardInGraveyard _ -> swept
        ObjectRef.EachCardInYourHand -> swept
        ObjectRef.EachCardInHiddenZone _ -> swept
        ObjectRef.EachCard _ -> swept
        ObjectRef.EachCommander _ -> swept
        ObjectRef.EachAnywhere _ -> swept
        ObjectRef.EachCardInExiledPile _ -> swept
        ObjectRef.EachCardEncodedOnSource _ -> swept
        ObjectRef.EachSpell _ -> swept
        ObjectRef.EachAbility _ -> swept
        ObjectRef.EachOnStack _ -> swept
        ObjectRef.Players _ -> swept
        ObjectRef.TopOfLibrary _ -> swept
        ObjectRef.TopOfLibraryUntil _ -> swept
        ObjectRef.TopOfGraveyard _ -> swept
        ObjectRef.EachCardFromAmong _ -> findable
        ObjectRef.AttachedToBound _ -> swept
        ObjectRef.AttackedBy _ -> swept
        ObjectRef.HostOfBound _ -> swept
        ObjectRef.LastDamagerController _ -> swept
        ObjectRef.DamageSources _ -> swept
        ObjectRef.FromAnywhere _ -> swept
        ObjectRef.AtGrant _ -> swept
        ObjectRef.Specific _ -> swept

-- CR 608.2f: the members Effect.ForEach runs its body over, swept once. A card
-- chosen from among a bound group or from a hand is asked here
-- (chandra-pyromaster-casts-three-copies-of-an-exiled-spell);
-- Parun.EffectLintSpec's inertChoosers keeps a card from writing any other
-- chooser here.
loopMembers :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game [Recipient.Recipient]
loopMembers resolution chosen ref = case ref of
  ObjectRef.ChosenCardFromAmong _ -> fmap Recipient.ToObject <$> askingObjects Present Nothing resolution chosen ref
  ObjectRef.ChosenCardInHand _ -> fmap Recipient.ToObject <$> askingObjects Present Nothing resolution chosen ref
  _ -> State.gets (\gs -> objectRefRecipients resolution gs ref)

-- CR 701.9a's move for every Effect.Discard arm, once the cards are named. One
-- event group across the seats (CR 101.4), whose close asks CR 401.4's and
-- CR 404.3's arrangements. A CR 118.12 cost is no effect
-- (Event.resolvingDiscardCause). `selection` is whether the instruction drew
-- the cards at random (CR 701.9b).
buryDiscards :: CardSelection.CardSelection -> Settle.Settle -> ObjectId.ObjectId -> Maybe SlotName.SlotName -> [(PlayerId.PlayerId, [ObjectId.ObjectId])] -> Game.Type.Game ()
buryDiscards selection settle resolving mDiscarded doomed = do
  cause <- State.gets Event.resolvingDiscardCause
  moved <-
    Event.simultaneously $ do
      buried <- Traversable.for doomed $ \(victim, oids) ->
        fmap ((,) victim . Foldable.concatMap Foldable.toList) (traverse (Event.discardReturning settle cause Nothing victim) oids)
      -- Once per seat: a seat's cards can come one entry each (Discard.These).
      Foldable.for_ (Map.toAscList (Map.fromListWith (<>) buried)) (uncurry (Event.discardedBy selection))
      pure (Foldable.concatMap snd buried)
  -- The cards "discarded this way": the CR 400.7 incarnations the funnel
  -- MINTED, never the hand ids it was handed, which no reader of the
  -- destination zone could match.
  --
  -- Not filtered by destination: CR 701.9c counts a card put elsewhere as
  -- discarded, and whether a later part can FIND it is the reader's question
  -- (CR 400.7j).
  --
  -- Bound onto `resolving` as a GROUP, which the NEXT clause's gate reads
  -- through slotBindings; a single binding would land in the target half of the
  -- context, which gateHolds does not read. Nothing is bound when nothing
  -- moved, so the "if" is false.
  Foldable.for_ mDiscarded $ \bound ->
    Monad.unless (Foldable.null moved) (State.modify' (bindObjectsSlot resolving bound (Seq.fromList moved)))

-- CR 701.27a and CR 701.28a: turn each named permanent over. ONE function for
-- both opcodes, since a convert follows transform's rules.
turnPermanentsOver ::
  Resolution.Resolution ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  ObjectRef.ObjectRef ->
  Game.Type.Game ()
turnPermanentsOver resolution chosen ref = do
  -- CR 608.2f: gathered BEFORE the turn.
  victims <- askingObjects Present Nothing resolution chosen ref
  -- CR 613.7m: the victims that will ACTUALLY take a stamp, ordered by their
  -- controllers. Asked BEFORE the write and off the pre-turn board (CR 608.2f).
  gs0 <- State.get
  ordered <- Restamp.orderTurning (filter (turnsOver (Projection.projectAll gs0) (Resolution.resolving resolution) gs0) victims)
  gs <- State.get
  -- CR 701.27b: the event is recorded over the victims that ACTUALLY turned.
  -- AFTER the fold, and the order is load-bearing: a transformed permanent has
  -- only the SHOWN face's abilities, so a trigger printed on the face just
  -- turned to is among recordEvent's candidates only once the write has
  -- happened (data/scenarios/transform/cr-701-27g-a-turn-that-was-ignored-*).
  --
  -- ONE fresh timestamp for the whole instruction (CR 701.27g), minted even
  -- when nothing turns over. CR 613.7g's per-permanent stamp is a second thing,
  -- minted inside Game.turnFaceOver.
  --
  -- LEFT fold: the earlier CR 613.7g stamp must go to the permanent CR 613.7m
  -- put first.
  let (now, g1) = Game.freshTimestamp gs
      g2 = Foldable.foldl' (flip (Game.turnFaceOver now)) g1 ordered
  State.put g2
  Event.transformed (Game.facesTurned (GameState.objects g1) (GameState.objects g2) ordered)

-- CR 701.27a over ONE object, asked rather than performed. Adds to Game.turnsTo
-- the gates that belong to an INSTRUCTION rather than to the act: CR 701.27g's
-- already-turned check, and Parun.Engine.Event.Status.restrictsTransform
-- (CR 702.145b/e, 101.2).
--
-- Asked of the PRE-TURN board (CR 608.2f), so no member of the batch is judged
-- on a board a sibling has already turned over on; `pcs` is that board's
-- projection.
turnsOver :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> Bool
turnsOver pcs resolving frozen oid =
  not (alreadyTurnedFor resolving oid frozen)
    && not (Event.restrictsTransform pcs frozen oid)
    && Maybe.isJust (Game.turnsTo oid frozen)

-- CR 701.27g. True when this instruction must be ignored: the resolving object
-- is an ability whose SOURCE is the very permanent being turned over
-- (CR 113.7a), and that permanent's last turn is later than the moment the
-- ability is measured from.
--
-- An ordinary ability is measured from its own CR 613.7d timestamp, a DELAYED
-- triggered one from when it was CREATED
-- (data/scenarios/transform/cr-701-27g-a-delayed-transform-is-measured-from-when-the-ability-was-created.json).
-- Every stamp comes from Bookkeeping.nextTimestamp, so equality cannot arise.
alreadyTurnedFor :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
alreadyTurnedFor resolving victim gs =
  -- Nothing unless the object is an ability OF the victim, otherwise the moment
  -- to measure from. CR 726.2's inherent trigger has no source.
  let startedAt ability = case Object.source ability of
        Source.OfAbility activated
          | ActivatedAbilitySource.source activated == victim -> Just (Object.timestamp ability)
          | otherwise -> Nothing
        Source.OfTrigger triggered
          | TriggeredAbilitySource.source triggered == victim ->
              -- CR 603.7a's creation moment when there is one.
              Just (Maybe.fromMaybe (Object.timestamp ability) (TriggeredAbilitySource.createdAt triggered))
          | otherwise -> Nothing
        Source.OfCard _ -> Nothing
        Source.OfMeld _ -> Nothing
        Source.OfMerge _ -> Nothing
        Source.OfToken _ -> Nothing
        Source.OfEmblem _ -> Nothing
        Source.OfSpellCopy _ -> Nothing
        Source.OfCardCopy _ -> Nothing
        Source.OfInherentTrigger _ -> Nothing
   in case Game.lookupObject resolving gs of
        Nothing -> False
        Just ability -> case startedAt ability of
          Nothing -> False
          Just started -> maybe False (> started) (Game.lookupObject victim gs >>= Object.turnedOverAt)

-- The cards in the named graveyards matching the filter. A card in a graveyard
-- has no controller, so Filter.HeldBy Holder.Controller is vacuously False.
-- APNAP (CR 101.4) then ascending ObjectId, not the pile order (CR 404.2),
-- which no rule makes a batch's processing order.
graveyardCards :: Filter.Context -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> ZoneScope.ZoneScope -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
graveyardCards context bindings source controller gs scope filter_ =
  -- CR 608.2d: an OfEachOtherCandidate operand compares across every graveyard
  -- named (cr-608-2d-desecrator-hag-returns-the-greatest-power-creature-card).
  Filter.amongCandidates context (Projection.viewsOf gs) filter_ $
    Foldable.concatMap (\pid -> List.sort (Game.cardsIn Zone.Graveyard pid gs)) (Target.zoneScopePlayers (Plane.rangePerspective source controller gs) (Just controller) bindings scope gs)

-- One-card picks folded into one set per run of a single chooser, the shape
-- Prompt.ChooseAnyNumber names earlier picks in.
byChooser :: Seq.Seq (PlayerId.PlayerId, ObjectId.ObjectId) -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId)
byChooser =
  let join runs (who, oid) = case Seq.viewr runs of
        rest :> (last_, taken) | last_ == who -> rest |> (who, Set.insert oid taken)
        _ -> runs |> (who, Set.singleton oid)
   in Foldable.foldl' join Seq.empty

-- askingObjects' ChosenCardInGraveyard arm. CR 608.2d: a pick is offered only
-- what `offered` says the instruction can act on
-- (data/scenarios/entry-restriction/cr-608-2d-rise-of-the-witch-king-under-the-cage-offers-no-creature-card.json).
chosenCardsInGraveyard :: Members -> Resolution.Resolution -> ChosenCardInGraveyard.ChosenCardInGraveyard -> Game.Type.Game [ObjectId.ObjectId]
chosenCardsInGraveyard offered resolution (ChosenCardInGraveyard.MkChosenCardInGraveyard chooser scope filter_ count total differentIn) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      amount = maybe 0 Integer.toNaturalSaturating . Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution)
      -- An up-to count's total weighs each chooser's own picks (withinTotal),
      -- beside chosenPermanents' differentIn bound (lively-dirge-*,
      -- eerie-ultimatum-*).
      apart taken oid = Foldable.length (differing differentIn gs (oid : taken)) == Foldable.length taken + 1
      bounds =
        Foldable.toList (fmap (withinTotal (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution)) amount) total) <> (Monad.guard (not (Set.null differentIn)) *> [apart])
      admits = if Foldable.null bounds then Nothing else Just (\taken oid -> Foldable.all (\bound -> bound taken oid) bounds)
      -- `made` is every card taken so far, beside who took it, which CR 101.4b
      -- lets a later chooser know.
      pickExactly made asked n candidates
        | n <= (0 :: Natural.Type.Natural) = pure made
        | otherwise = do
            picked <- Game.chooseAmong (\decider who pool -> Prompt.ChooseCardInGraveyard decider who (Resolution.source resolution) pool made) asked candidates
            case picked of
              Nothing -> pure made
              Just taken -> pickExactly (made |> (asked, taken)) asked (n - 1) (List.delete taken candidates)
      -- "Up to" is one ask over every candidate, naming the earlier picks
      -- grouped by chooser (CR 101.4b).
      pick made asked candidates = case count of
        HowMany.Exactly q -> pickExactly made asked (amount q) candidates
        HowMany.UpTo _ ->
          (\(_, taken) -> made <> Seq.fromList (fmap ((,) asked) taken))
            <$> Game.pickCounted
              True
              (pure (Just asked))
              (Game.chooseAmong (\decider who pool -> Prompt.ChooseCardInGraveyard decider who (Resolution.source resolution) pool made))
              (\decider who pool ceiling_ -> Prompt.ChooseAnyNumber decider who (Resolution.source resolution) AnyNumberOf.CardsInGraveyards pool ceiling_ (byChooser made))
              amount
              count
              admits
              candidates
      offerable = possibleAmong offered gs
      ask asked = fmap (fmap snd . Foldable.toList) . pick Seq.empty asked
  case chooser of
    Chooser.TheController -> ask (Resolution.controller resolution) (offerable (graveyardCards context (Resolution.legal resolution) (Resolution.source resolution) (Resolution.controller resolution) gs scope filter_))
    Chooser.EachInScope ->
      fmap (fmap snd . Foldable.toList) . Foldable.foldlM (\made pid -> pick made pid (offerable (Slots.graveyardCardsOf context gs pid filter_))) Seq.empty $
        Target.zoneScopePlayers (Plane.rangePerspective (Resolution.source resolution) (Resolution.controller resolution) gs) (Just (Resolution.controller resolution)) (Resolution.legal resolution) scope gs
    Chooser.TheControllerInEach ->
      fmap (fmap snd . Foldable.toList) . Foldable.foldlM (\made pid -> pick made (Resolution.controller resolution) (offerable (Slots.graveyardCardsOf context gs pid filter_))) Seq.empty $
        Target.zoneScopePlayers (Plane.rangePerspective (Resolution.source resolution) (Resolution.controller resolution) gs) (Just (Resolution.controller resolution)) (Resolution.legal resolution) scope gs
    -- A departed chooser has CR 800.4g's substitute (askedChooser;
    -- data/scenarios/departure/cr-800-4g-a-dead-defending-player-s-choice-for-o-kagachi-is-made-by-another-opponent.json),
    -- and an empty pool asks for none. An unfilled, illegal, non-player or
    -- many-valued slot asks nobody, so nothing moves (CR 101.3).
    Chooser.BoundInSlot slot ->
      case offerable (graveyardCards context (Resolution.legal resolution) (Resolution.source resolution) (Resolution.controller resolution) gs scope filter_) of
        [] -> pure []
        pool -> askedChooser resolution (PlayerRef.InSlot slot) >>= maybe (pure []) (\pid -> ask pid pool)

-- The seats an ObjectRef.ChosenCardInHand asks, and an ObjectRef.RandomCard
-- reads, in APNAP order. One list, not a chooser plus a scope: CR 402.3 lets a
-- player look only at their own hand. An unfilled, illegal or non-player slot
-- names nobody (CR 101.3, 608.2b).
handChoosers :: Resolution.Resolution -> GameState.GameState -> PlayerRef.PlayerRef -> [PlayerId.PlayerId]
handChoosers resolution gs player =
  apnapPlayersOf player resolution gs

-- CR 608.2d and CR 401.4: turn the effect's LibraryPlacement into the END each
-- moving object arrives at, and hand back the batch in the order the moves must
-- then be PERFORMED in. Both questions are asked before anything moves
-- (CR 608.2f): CR 608.2d once per object, of its OWNER unless the effect names
-- who picks the end; CR 401.4 once per (owner, end) group of two or more, of
-- the owner, unless the effect states a RANDOM order (CR 701.24a) or names who
-- orders it.
--
-- The arrangement answer names the cards from the chosen end INWARD, and
-- Game.insertIntoZone puts every arrival AT that end, so the batch is performed
-- in REVERSE of the arranged order.
--
-- Each arrival comes back with the number of cards to leave ABOVE it, nonzero
-- only at the top, read through `depthOf` once for the whole batch (CR 608.2h).
-- moveOne arrives it on top and sinks it that far, so a depth group arranged
-- from the top inward lands in that order.
settleArrivals :: (PlayerRef.PlayerRef -> Game.Type.Game (Maybe PlayerId.PlayerId)) -> (Quantity.Type.Quantity -> Natural.Type.Natural) -> Zone.Zone -> LibraryPlacement.LibraryPlacement -> [ObjectId.ObjectId] -> Game.Type.Game [(ObjectId.ObjectId, (LibraryPosition.LibraryPosition, Natural.Type.Natural))]
settleArrivals chooserOf depthOf zone placement targets =
  let upperOrBottom above chooser oid gs = do
        position <- Game.choose (Prompt.ChooseLibraryEnd (Decide.deciderFor chooser gs) chooser oid above)
        pure $ case position of
          LibraryPosition.Top -> (LibraryPosition.Top, above)
          LibraryPosition.Bottom -> (LibraryPosition.Bottom, 0)
      settleEnd named oid = do
        gs <- State.get
        case fmap Object.owner (Game.lookupObject oid gs) of
          -- Already gone (CR 603.7c), so nobody to ask.
          Nothing -> pure ((Nothing, (LibraryPosition.defaultValue, 0)), oid)
          Just owner -> do
            spot <- case placement of
              LibraryPlacement.Stated stated -> pure (stated, 0)
              LibraryPlacement.RandomOrder stated -> pure (stated, 0)
              LibraryPlacement.ArrangedBy arrival -> pure (ArrangedArrival.position arrival, 0)
              LibraryPlacement.EndChosenBy _ -> upperOrBottom 0 (Maybe.fromMaybe owner named) oid gs
              LibraryPlacement.Beneath quantity -> pure (LibraryPosition.Top, depthOf quantity)
              LibraryPlacement.BeneathOrBottom quantity -> upperOrBottom (depthOf quantity) owner oid gs
            pure ((Just owner, spot), oid)
      arrange settled key = do
        let batch = fmap snd (filter (\(k, _) -> k == key) settled)
            (mOwner, spot) = key
            position = fst spot
        case (mOwner, batch) of
          (Just owner, _ : _ : _) -> do
            ordered <- case placement of
              -- The effect states the order, so CR 401.4's owner is not asked.
              -- Game.honourShuffle refuses an answer that is not a permutation
              -- of the batch, which keeps a random order from inventing or
              -- destroying cards.
              LibraryPlacement.RandomOrder _ -> do
                answer <- Game.ask (Prompt.Shuffle batch)
                pure (Game.honourShuffle batch answer)
              _ -> do
                -- CR 608.2c / 608.2d: a named player orders the batch; a
                -- chooser naming nobody leaves it the owner's.
                named <- case placement of
                  LibraryPlacement.ArrangedBy arrival -> chooserOf (ArrangedArrival.chooser arrival)
                  _ -> pure Nothing
                let arranger = Maybe.fromMaybe owner named
                gs <- State.get
                answer <- Game.choose (Prompt.ArrangeLibraryArrivals (Decide.deciderFor arranger gs) arranger position batch)
                pure (Game.permute batch answer)
            pure (fmap (\oid -> (oid, spot)) (reverse ordered))
          _ -> pure (fmap (\oid -> (oid, spot)) batch)
   in case zone of
        Zone.Library -> do
          -- CR 608.2d: a named end chooser is read once for the batch, and only
          -- when something is left to move; naming nobody leaves each end to
          -- its object's owner.
          gs <- State.get
          named <- case placement of
            LibraryPlacement.EndChosenBy (Just chooser)
              | Foldable.any (\oid -> Maybe.isJust (Game.lookupObject oid gs)) targets -> chooserOf chooser
            _ -> pure Nothing
          settled <- traverse (settleEnd named) targets
          fmap Foldable.concat (traverse (arrange settled) (ListUtils.nubOrd (fmap fst settled)))
        -- No other destination has ends.
        _ -> pure (fmap (\oid -> (oid, (LibraryPosition.defaultValue, 0))) targets)

-- CR 608.2h: the players a player Filter admits, in the order given, read as
-- the effect executes; Nothing admits every one.
playersWho :: Count.ViewOf -> Filter.Context -> GameState.GameState -> Maybe (Filter.Type.Filter Keyword.Type.Keyword) -> [PlayerId.PlayerId] -> [PlayerId.PlayerId]
playersWho viewOf context gs who = filter (\pid -> Foldable.all (\f -> Count.playerMatches viewOf context gs f pid) who)

-- What an ObjectRef names as RECIPIENTS: objectRefObjects' sweep, with the
-- players damage may be dealt to (CR 115.4, 120.1), whom no ObjectId can name.
objectRefRecipients :: Resolution.Resolution -> GameState.GameState -> ObjectRef.ObjectRef -> [Recipient.Recipient]
objectRefRecipients resolution gs ref =
  let reached = Players.reaches (Slots.resolutionReads resolution gs)
   in case ref of
        ObjectRef.InSlot slot -> case Slots.slotGroup slot (Resolution.resolving resolution) gs of
          -- A group is objects; a player is something only a TARGET slot can hold.
          Just group -> fmap Recipient.ToObject (Foldable.toList group)
          -- CR 102.1 / 801.10: a player who has left, or is out of range, is
          -- dealt nothing
          -- (data/scenarios/departure/cr-120-1-fate-unraveler-deals-nothing-to-a-player-who-has-left.json).
          Nothing -> filter (Foldable.all reached . Recipient.playerOf) (Slots.legalMany slot (Resolution.legal resolution))
        ObjectRef.EachMatching _ -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.EachCardInGraveyard {} -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.EachCardInYourHand -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.EachCardInHiddenZone _ -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.EachCard _ -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.EachCommander _ -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.EachAnywhere _ -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.EachCardInExiledPile _ -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.EachCardEncodedOnSource {} -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.TopOfLibrary {} -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.TopOfLibraryUntil {} -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.TopOfGraveyard _ -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.EachSpell _ -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.EachAbility _ -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.EachOnStack _ -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        -- CR 120.3a: a player is a damage recipient, in APNAP order
        -- (CR 608.2f), with CR 801.10's range and CR 102.1's departed seat cut
        -- (data/scenarios/range-of-influence's Fanatic of Mogis scenarios,
        -- data/scenarios/departure's Fanatic of Mogis scenarios). The player Filter and
        -- the Condition narrow them as the effect executes (CR 608.2h;
        -- cr-608-2c-disorder-deals-damage-to-each-player-who-controls-a-white-creature,
        -- outpace-oblivion-deals-two-to-each-player-without-max-speed),
        -- PlayerRef.Candidate read as each.
        ObjectRef.Players (PlayersWho.MkPlayersWho playerRef who whose) ->
          let context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
              viewOf = Slots.effectViewOf resolution gs
              holdsFor pid = Foldable.all (Condition.holds viewOf context gs (Resolution.source resolution) . Condition.forCandidate pid) whose
           in fmap Recipient.ToPlayer (filter holdsFor (playersWho viewOf context gs who (apnapPlayersOf playerRef resolution gs)))
        -- No recipients: the chooser must be asked, which askingObjects does.
        ObjectRef.ChosenCardInGraveyard {} -> []
        ObjectRef.ChosenCardInHand {} -> []
        ObjectRef.ChosenCardFromAmong {} -> []
        ObjectRef.EachCardFromAmong {} -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.RandomCard _ -> []
        ObjectRef.RandomCardInGraveyard _ -> []
        ObjectRef.OneAmong _ _ -> []
        ObjectRef.ChosenPermanents _ -> []
        ObjectRef.AttachedToBound _ -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.HostOfBound _ -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        -- CR 120.3a: the attacked player, or the attacked planeswalker by its
        -- own CR 115.4 tag.
        ObjectRef.AttackedBy slot -> filter (Foldable.all reached . Recipient.playerOf) (Slots.attackedBy resolution gs slot)
        -- CR 120.1 / 608.2h: the latest of this turn's damage to the resolving
        -- controller whose source the Filter admits as it dealt the damage, and
        -- who controlled that source then, within the controller's range
        -- (CR 801.10).
        ObjectRef.LastDamagerController by ->
          let context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
              admitted dealt = Filter.matches context (Filter.dealtByView dealt) by
              latest = Maybe.listToMaybe (reverse (filter admitted (Count.damageThisTurn ((== Just (Resolution.controller resolution)) . Game.damagedPlayer) gs)))
           in fmap Recipient.ToPlayer (filter reached (Maybe.maybeToList (latest >>= DamageEvent.dealtByController)))
        ObjectRef.DamageSources _ -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.FromAnywhere _ -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.AtGrant _ -> []
        ObjectRef.Specific _ -> fmap Recipient.ToObject (Slots.objectRefObjects resolution gs ref)
        ObjectRef.AllOf refs -> ListUtils.nubOrd (Foldable.concatMap (objectRefRecipients resolution gs) refs)

-- The order for a per-object batch: CR 608.2f's, and CR 701.44d's. Primary key:
-- APNAP over recipientSeat. Imposed here rather than in objectRefRecipients,
-- whose InSlot arm answers in Recipient (set) order.
--
-- The second key is a CHOICE, asked once per seat's group of two or more, in
-- APNAP order of the groups. `chooserFor` answers who is asked, given the
-- group's own seat: CR 608.2f names the RESOLVING CONTROLLER, CR 701.44d the
-- player who controls the permanents themselves.
--
-- A recipient the board no longer holds may have no controller and sorts last,
-- which is reachable rather than defensive (CR 400.7).
--
-- `start` names the seat a card says to start with; then the seats' order is
-- Game.walkFrom from that seat.
forEachOrder :: ObjectId.ObjectId -> ObjectId.ObjectId -> Maybe (PlayerId.PlayerId, Maybe SeatSide.SeatSide) -> (Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId) -> [Recipient.Recipient] -> Game.Type.Game [Recipient.Recipient]
forEachOrder resolving source start chooserFor recipients = do
  gs <- State.get
  let order = maybe (Game.apnapOrder gs) (\(seat, toward) -> Game.walkFrom toward seat gs) start
      last_ = Foldable.length order
      seatOf = recipientSeat source gs
      rank recipient = maybe last_ (\pid -> Maybe.fromMaybe last_ (List.elemIndex pid order)) (seatOf recipient)
      groups = List.groupBy (\a b -> rank a == rank b) (List.sortOn (\recipient -> (rank recipient, recipient)) recipients)
      pick group = case Maybe.listToMaybe group >>= chooserFor . seatOf of
        Just chooser -> askOrder resolving chooser id group
        Nothing -> pure group
  fmap Foldable.concat (traverse pick groups)

-- The order `chooser` puts these in, each shown as the recipient it stands for.
askOrder :: ObjectId.ObjectId -> PlayerId.PlayerId -> (a -> Recipient.Recipient) -> [a] -> Game.Type.Game [a]
askOrder resolving chooser shown members = case members of
  _ : _ : _ -> do
    gs <- State.get
    fmap (Game.permute members) (Game.choose (Prompt.OrderForEach (Decide.deciderFor chooser gs) chooser resolving (fmap shown members)))
  _ -> pure members

-- WHOSE a recipient is: a player recipient is that seat, an object's is its
-- controller (CR 110.2), or its last known one (CR 608.2h, 701.44c), which is
-- reachable: Effect.ForEach walks the permanents a destruction already removed.
-- Must read as playerRefPlayers does (Projection.controllerAsMoved), so the
-- order and the printed "its controller" agree about a stolen creature's exiled
-- card.
recipientSeat :: ObjectId.ObjectId -> GameState.GameState -> Recipient.Recipient -> Maybe PlayerId.PlayerId
recipientSeat source gs recipient = case recipient of
  Recipient.ToPlayer pid -> Just pid
  _ -> Recipient.objectOf recipient >>= \oid -> Projection.controllerAsMoved source oid gs

-- CR 701.21a: which player one Effect.Sacrifice instructs for each member.
-- Names the pair and performs nothing: the whole sweep goes to
-- Event.sacrificeAll as one CR 608.2f batch.
--
-- EffectController and PermanentOwner let that funnel REFUSE a permanent the
-- player doesn't control (data/scenarios/resolve's "a stolen token is not
-- sacrificed"). PermanentController is read off the board the BATCH was swept
-- from, the same one the funnel judges against (CR 608.2f).
sacrificerFor :: Sacrificer.Sacrificer -> PlayerId.PlayerId -> GameState.GameState -> ObjectId.ObjectId -> Maybe (PlayerId.PlayerId, ObjectId.ObjectId)
sacrificerFor sacrificer controller gs oid = case sacrificer of
  Sacrificer.EffectController -> Just (controller, oid)
  Sacrificer.PermanentController -> fmap (\pid -> (pid, oid)) (Projection.controllerOf oid gs)
  Sacrificer.PermanentOwner -> fmap (\obj -> (Object.owner obj, oid)) (Game.lookupObject oid gs)

-- The ONE object bound at a slot, read live off the resolving object rather
-- than out of `chosen`, which holds only CR 608.2b-legal targets. CR 700.2d
-- keeps two instances of one repeated mode apart by emptying the name around
-- each (Resolve.withDefinedSlots) rather than by a rename.
--
-- Nothing when the slot is unbound, holds a group, names several targets, or
-- names a player.
slotOne :: SlotName.SlotName -> ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
slotOne slot resolving gs = do
  obj <- Game.lookupObject resolving gs
  Map.lookup slot (Binding.objectSlots (Object.bindings obj))

-- slotOne for a player (CR 115.1).
slotOnePlayer :: SlotName.SlotName -> ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
slotOnePlayer slot resolving gs = do
  obj <- Game.lookupObject resolving gs
  Map.lookup slot (Binding.playerSlots (Object.bindings obj))

-- The ONE player a slot names, from CR 608.2b's surviving recipients first and
-- from the resolving object's own bindings otherwise. Both are needed:
-- CR 608.2f's loop binds its member into the handed-down maps and never onto
-- the object, and a slot an earlier effect defined is only on the object.
onePlayerNamed :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
onePlayerNamed legal slot resolving gs = case Maybe.mapMaybe Recipient.playerOf (Slots.legalMany slot legal) of
  [pid] -> Just pid
  _ -> slotOnePlayer slot resolving gs

-- CR 508.4: what an entry rider says the arriving creature attacks. A specified
-- target (CR 702.49c) whose object has left is read through CR 608.2h; a slot
-- naming no creature that was attacking specifies nothing.
--
-- AttackChoice.Under is CR 702.116a's narrowing to a PLAYER; a slot naming none
-- (CR 800.4a) narrows to nobody, so nothing enters attacking.
--
-- EntryAttack.ThatPlayer names the player alone, not their planeswalkers
-- (shark-shredders-creature-attacks-the-damaged-player-not-their-planeswalker).
entryAttack :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> EntryRiders.EntryRiders count ability -> GameState.GameState -> Maybe AttackChoice.AttackChoice
entryAttack legal resolving entry gs = case EntryRiders.attacking entry of
  Nothing -> Nothing
  Just EntryAttack.Chosen -> Just AttackChoice.Any
  Just (EntryAttack.SameAs slot) -> do
    named <- slotOne slot resolving gs
    fmap AttackChoice.Specified (Game.attackTargetWithLastKnown named gs)
  Just (EntryAttack.UnderPlayer slot) -> fmap AttackChoice.Under (onePlayerNamed legal slot resolving gs)
  Just (EntryAttack.ThatPlayer slot) -> fmap (AttackChoice.Specified . AttackTarget.OfPlayer) (onePlayerNamed legal slot resolving gs)

-- CR 509.4: what an entry rider says the arriving creature blocks, through
-- fromAmongMembers, so a targeted slot and a bound one read the same way.
-- Exactly one object or nothing; one that blocked and has left is read through
-- CR 608.2h.
entryBlock :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> EntryRiders.EntryRiders count ability -> Game.Type.Game (Maybe BlockChoice.BlockChoice)
entryBlock legal resolving chosen entry = case EntryRiders.blocking entry of
  Nothing -> pure Nothing
  -- CR 509.4's main clause: Combat asks the controller.
  Just EntryBlock.Chosen -> pure (Just BlockChoice.AnyAttacker)
  Just (EntryBlock.Specified slot) -> do
    named <- fromAmongMembers legal resolving chosen slot
    pure $ case named of
      [attacker] -> Just (BlockChoice.Among (Set.singleton attacker))
      _ -> Nothing
  Just (EntryBlock.SameAs slot) -> do
    gs <- State.get
    pure (fmap BlockChoice.Among (slotOne slot resolving gs >>= \named -> Game.blockingWithLastKnown named gs))

-- CR 707.12: the copy `offerCast` offers in the original's place, created in
-- the original's zone, so the original stays where it lies
-- (data/scenarios/copy's Mizzix's Mastery scenario). Source.OfCardCopy, not
-- OfCard, so CR 704.5e sweeps it.
--
-- The SAME PRINTING as the original, its CR 707.2 snapshot riding along where
-- it has one, a REGRESSION FENCE.
--
-- Its OWNER is the caster (CR 112.2a), but it is put into the pile the original
-- lies in, whoever's that is, and cast from there (Reversal of Fortune's ruling
-- of 2004-12-01;
-- vega-the-watcher-draws-for-a-copy-reversal-of-fortune-casts-from-an-opponent-s-hand).
--
-- No zone-change event: the copy is CREATED in that zone.
--
-- A SPELL that has left the stack is copied from Snapshots.stackArchive
-- (CR 608.2h), and its copy is created in exile, since an object in no zone has
-- no "same zone" (CR 702.192a). Any other object that has left is copied from
-- its last known information, in the zone it left (God-Eternal Kefnet's ruling,
-- 2019-05-03).
castableCopy :: PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game (Maybe ObjectId.ObjectId)
castableCopy caster original = do
  gs <- State.get
  let found = case Game.lookupObject original gs of
        Just obj -> Just (Just obj, Object.source obj, Object.zone obj, Maybe.fromMaybe caster (Game.pileHolderOf original gs))
        Nothing -> case Map.lookup original (Snapshots.stackArchive (GameState.snapshots gs)) of
          Just obj -> Just (Just obj, Object.source obj, Zone.Exile, caster)
          Nothing -> fmap (\known -> (Nothing, LastKnown.source known, LastKnown.zone known, LastKnown.owner known)) (Map.lookup original (Snapshots.lastKnown (GameState.snapshots gs)))
  case found of
    Nothing -> pure Nothing
    Just (mObj, source, zone, holder) -> case Game.printingIdOfSource source of
      Nothing -> pure Nothing
      Just printingId -> do
        let (copyId, gs1) = Game.freshObjectId gs
            (ts, gs2) = Game.freshTimestamp gs1
            -- CR 707.12 / 108.2: a copy of a card is no card.
            copy = case mObj of
              Just obj ->
                (Game.setSource (Source.OfCardCopy printingId) (Object.newIncarnation obj))
                  { Object.owner = caster,
                    Object.zone = zone,
                    Object.timestamp = ts,
                    Object.bindings = Binding.keptCopy (Game.copyStampOf obj) (Object.bindings obj)
                  }
              Nothing -> Object.new caster (Source.OfCardCopy printingId) zone ts
        State.put (Game.insertIntoZone zone LibraryPosition.Top holder copyId gs2 {GameState.objects = Map.insert copyId copy (GameState.objects gs2)})
        pure (Just copyId)

-- CR 615.5: a shield's additional effect, baked with the environment the rider
-- runs in long after the installing resolution is gone.
--
-- From `legal`: a target CR 608.2b dropped is not affected by the rider either,
-- and legality is not checked again when the damage is prevented
-- (acolytes-reward-*).
preventionRider :: Resolution.Resolution -> Maybe StackObjectKind.StackObjectKind -> RiderObligation.RiderObligation -> Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Maybe PreventionRider.PreventionRider
preventionRider resolution kind obligation riderEffects =
  if Seq.null riderEffects
    then Nothing
    else
      Just
        PreventionRider.MkPreventionRider
          { PreventionRider.effects = riderEffects,
            PreventionRider.targets = Resolution.legal resolution,
            PreventionRider.controller = Resolution.controller resolution,
            PreventionRider.source = Resolution.source resolution,
            PreventionRider.kind = kind,
            PreventionRider.obligation = obligation,
            PreventionRider.eachSource = False
          }

-- CR 615.3: install one floating damage row, for a duration, shared by
-- CR 615.7's countdown, CR 615.1's unbounded shield, CR 615.8's single use and
-- CR 614.9's redirection.
--
-- One shield PER RECIPIENT the caller's ObjectRef NAMES, so callers fold this
-- over that set, fixed by the resolution (CR 615.11, 601.2c). A recipient side
-- the card DESCRIBES must not be folded: `describedRecipient` is written onto
-- ONE row, which CR 615.7 makes a single pool over every recipient it admits.
--
-- The folded argument is the recipient the row covers and the source it
-- watches, Nothing meaning EVERY one. The source half carries both the printed
-- properties and the id, so a row cannot be given an id without CR 615.9's
-- recheck (CR 609.7b); a TARGETED source passes the trivial predicate.
--
-- `printed` is CR 609.7b's properties written on the card, conjoined with the
-- pair's filter.
installDamageRow :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set ObjectId.ObjectId) -> Duration.Duration -> Maybe DamageKind.DamageKind -> DamageRewrite.DamageRewrite (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool -> Uses.Uses -> Maybe PreventionRider.PreventionRider -> Filter.Type.Filter Keyword.Type.Keyword -> (Maybe (Filter.Type.Filter Keyword.Type.Keyword), Maybe PlayerRelation.PlayerRelation) -> GameState.GameState -> (Maybe Recipient.Recipient, Maybe (Filter.Type.Filter Keyword.Type.Keyword, ObjectId.ObjectId)) -> GameState.GameState
installDamageRow resolution slots duration kind rewrite optional uses rider printed describedRecipient g (recipient, sourceChoice) = case Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) duration g of
  -- CR 611.2b: the duration never started, so no shield is installed.
  Nothing -> g
  Just expiry ->
    let (ts, g1) = Game.freshTimestamp g
        re =
          ReplacementEffect.DamageR
            ( DamageR.MkDamageR
                DamagePattern.MkDamagePattern
                  { -- PRINTED, not assumed: Nothing takes combat and
                    -- noncombat alike, Just Combat only the former.
                    DamagePattern.whichKind = kind,
                    -- CR 615.9's recheck at the damage event (CR 609.7a,
                    -- 609.7b). The mana that paid for this resolution is baked,
                    -- since the recheck outlives the object that records it.
                    DamagePattern.whatSource = Filter.bakeSpentColors (Slots.spentColorsOf (Resolution.resolving resolution) g) $ case filter (/= Filter.Type.And []) (printed : Maybe.maybeToList (fmap fst sourceChoice)) of
                      [only] -> only
                      named -> Filter.Type.And named,
                    -- CR 611.2c: read live at each damage event, since a
                    -- prevention effect changes no characteristic and no
                    -- controller, so it reaches objects it did not reach when
                    -- it began. Both halves are Nothing for a row whose
                    -- recipient is BAKED below.
                    DamagePattern.whatRecipient = fst describedRecipient,
                    DamagePattern.whoRecipient = fmap ControllerRelation.Related (snd describedRecipient),
                    DamagePattern.whichRecipient = recipient,
                    -- CR 609.7a's chosen source or CR 601.2c's targeted one,
                    -- fixed when this effect was created.
                    DamagePattern.whichSource = fmap snd sourceChoice,
                    -- The recipient is already baked in whichRecipient.
                    DamagePattern.boundRecipient = Nothing,
                    DamagePattern.whatAmount = Nothing
                  }
                rewrite
                -- CR 615.5's rider is the snapshotted one on the row below.
                Seq.empty
                -- CR 614.9's optional redirection.
                optional
                -- As the rider: PreventionRider.eachSource is on the row below.
                False
            )
        active =
          ActiveReplacement.MkActiveReplacement
            { ActiveReplacement.effect = re,
              ActiveReplacement.source = Resolution.source resolution,
              -- CR 109.5.
              ActiveReplacement.controller = Resolution.controller resolution,
              ActiveReplacement.timestamp = ts,
              ActiveReplacement.expiry = expiry,
              -- CR 615.7's countdown shield is spent in DAMAGE, so its callers
              -- pass Unlimited. CR 615.8's counts APPLICATIONS and passes Once.
              ActiveReplacement.uses = uses,
              -- CR 614.15: none of these rows replaces the damage its OWN
              -- resolution deals, not even one whose CR 609.7a choice landed on
              -- this very source.
              ActiveReplacement.origin = ReplacementOrigin.Other,
              ActiveReplacement.spellExile = Nothing,
              -- The prevention opcodes carry no printed "if".
              ActiveReplacement.condition = Nothing,
              ActiveReplacement.rider = rider,
              -- The installing resolution's slot bindings, captured because
              -- that resolution is about to end (CR 603.7c) and the row's
              -- filters are re-asked at every damage event
              -- (Parun.Engine.Replacement.candidateContext).
              --
              -- NARROWED to the slots THIS ROW names, because the map is also
              -- read as CR 609.7a's third class (referredToSources), and a slot
              -- an unrelated earlier effect bound is not something this row
              -- refers to.
              ActiveReplacement.slots = fmap (Set.map Recipient.ToObject) (Map.restrictKeys slots namedSlots),
              -- CR 608.2h: a colour chosen as THIS resolution ran, under the
              -- acquisition it froze (CR 607.5).
              ActiveReplacement.choices = SourceContext.choicesOf (Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) g (Resolution.source resolution)) (Resolution.source resolution) g
            }
        -- Every slot name the row above can name, plus the objects of
        -- CR 615.5's rider, to which the effect still refers.
        namedSlots = Map.keysSet (Slots.replacementRowSlots re) <> foldMap (Map.keysSet . PreventionRider.targets) rider
     in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.replacements = active : StoredEffects.replacements (GameState.stored g1)}}

-- CR 601.2c / 608.2b: an InSlot names the players this resolution's slot holds,
-- baked into Among as the row is installed; every other relation is read as the
-- event happens. A slot naming nobody bakes to nobody.
bakeRelation :: Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId) -> ControllerRelation.ControllerRelation -> ControllerRelation.ControllerRelation
bakeRelation players rel = case rel of
  ControllerRelation.InSlot slot -> ControllerRelation.Among (Map.findWithDefault Set.empty slot players)
  ControllerRelation.Related _ -> rel
  ControllerRelation.NamedBySource _ -> rel
  ControllerRelation.Among _ -> rel
  ControllerRelation.Neighbor _ _ -> rel

-- CR 608.2h: every Filter.HeldByBound a floating row's filters carry, baked to
-- the one player its slot named, since the slot dies with this resolution.
-- Objects are left to the row's captured slots, which CR 400.7h re-keys.
bakeRowPlayers :: Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId) -> ReplacementEffect.ReplacementEffect card ability effect -> ReplacementEffect.ReplacementEffect card ability effect
bakeRowPlayers players =
  let one named = case Set.toList named of
        [pid] -> Just pid
        _ -> Nothing
      bake = Identity.Identity . Filter.bakeBound (Map.mapMaybe one players) Map.empty Map.empty (const Nothing)
      damage =
        Children.MkDamagePatternChildren
          { Children.damageFilter = bake,
            Children.damageRecipient = pure,
            Children.damageObject = pure,
            Children.damageSlot = pure,
            Children.damageWhose = pure,
            Children.damageQuantity = pure
          }
   in Identity.runIdentity
        . Children.replacementEffectChildren
          Children.replacementLeaves
            { Children.replacementFilter = bake,
              Children.replacementDamage = Children.damagePatternChildren damage
            }

-- CR 611.2c: a combat restriction's stored class, every slot it names baked
-- since the slots die with this resolution, and the colour and subtype its
-- source has chosen. Read live afterwards, so a permanent arriving later is in
-- the class.
storedClass :: Resolution.Resolution -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> Filter.Type.Filter Keyword.Type.Keyword
storedClass resolution gs =
  let bindings = Slots.slotBindings (Resolution.resolving resolution) gs
      context = Slots.effectContext gs resolution bindings
      related pids relation = Set.fromList (filter (\q -> Foldable.any (\p -> PlayerRelation.holds (Game.teams gs) relation p q) pids) (Game.stillPlaying gs))
   in Filter.bakeChosen context
        . Filter.bakeBound
          (Map.union (Binding.playersIn (Resolution.legal resolution)) (Binding.playerSlots bindings))
          (Binding.objectsBySlot (Resolution.legal resolution) bindings)
          (fmap related (Filter.slotControllers context))
          (Filter.boundOperand context)

-- CR 611.2c / 109.5: a rules-modifying continuous effect's class, storedClass's
-- bake with its HeldBy relations read from the resolving controller too, where
-- the projection would read its source's, a card that may have left the
-- battlefield since (the-kingpin-of-crime-s-effect-outlasts-the-kingpin).
liveClass :: Resolution.Resolution -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> Filter.Type.Filter Keyword.Type.Keyword
liveClass resolution gs =
  Filter.bakeRelations (\relation -> filter (PlayerRelation.holds (Game.teams gs) relation (Resolution.controller resolution)) (Game.stillPlaying gs))
    . storedClass resolution gs

-- CR 601.2c / 615.12: a stored damage row, or CR 615.12 or CR 614.17
-- prohibition, whose DamagePattern.boundRecipient names a SLOT gets the
-- recipient that slot named, written into DamagePattern.whichRecipient, which
-- every reader of the pattern asks about.
--
-- ONE PATTERN PER RECIPIENT, and an EMPTY answer where the slot named nobody
-- (CR 608.2b), which stores no effect at all.
bakeDamagePatternRecipient :: Resolution.Resolution -> GameState.GameState -> DamagePattern.DamagePattern -> [DamagePattern.DamagePattern]
bakeDamagePatternRecipient resolution gs pattern_ = case DamagePattern.boundRecipient pattern_ of
  Nothing -> [pattern_]
  Just slot ->
    fmap
      (\recipient -> pattern_ {DamagePattern.whichRecipient = Just recipient, DamagePattern.boundRecipient = Nothing})
      (Maybe.mapMaybe (Damage.watchedRecipient gs) (objectRefRecipients resolution gs (ObjectRef.InSlot slot)))

-- `bakeDamagePatternRecipient` over a floating replacement row, which only a
-- damage row's pattern gives a recipient to bake.
bakeRowRecipient :: Resolution.Resolution -> GameState.GameState -> ReplacementEffect.ReplacementEffect card ability effect -> [ReplacementEffect.ReplacementEffect card ability effect]
bakeRowRecipient resolution gs re = case re of
  ReplacementEffect.DamageR r -> fmap (\pattern_ -> ReplacementEffect.DamageR r {DamageR.matching = pattern_}) (bakeDamagePatternRecipient resolution gs (DamageR.matching r))
  _ -> [re]

-- CR 609.7a: choose the SOURCE a prevention or redirection effect names, and
-- answer the pair installDamageRow bakes. Nothing both for a row naming no
-- source and where the pool held nothing the properties admit; the caller tells
-- them apart by whether it passed a Filter.
--
-- CHOOSE, not target (CR 601.2c): no CR 608.2b legality to re-check at the
-- damage event, only the source's PROPERTIES (CR 615.9).
chooseDamageSource :: PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Context -> GameState.GameState -> Maybe (Filter.Type.Filter Keyword.Type.Keyword) -> Game.Type.Game (Maybe (Filter.Type.Filter Keyword.Type.Keyword, ObjectId.ObjectId))
chooseDamageSource controller resolving context gs filter_ = case filter_ of
  Nothing -> pure Nothing
  Just f -> fmap ((,) f) <$> Game.chooseAmong (\decider who -> Prompt.ChooseDamageSource decider who resolving) controller (damageSourceCandidates context gs f)

-- CR 609.7a's candidate set, its four classes in the rule's own order, narrowed
-- to the properties the card printed. SPELLS on the stack, not the whole zone:
-- an ability falls under none of the four classes.
--
-- Read off the PROJECTION, with CR 608.2h's fallback onto last known
-- information, since the third class admits a departed object, which projects
-- blank (data/scenarios/prevention's "narrowed by its last known information").
-- Must match the read Parun.Engine.Replacement.matchesDamageSource rechecks
-- with (CR 609.7b), or the choice and the recheck read one source two ways.
damageSourceCandidates :: Filter.Context -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
damageSourceCandidates context gs filter_ =
  let faceUp oid = fmap Object.facing (Game.lookupObject oid gs) == Just Facing.FaceUp
      viewOf oid = Maybe.fromMaybe (Projection.viewOfObject oid gs) (Projection.viewWithLastKnownAnywhere gs oid)
      pool =
        Set.fromList
          ( Set.toList (GameState.battlefield gs)
              <> filter (\oid -> Game.isSpell oid gs) (Game.allStacks gs)
              <> referredToSources gs
              <> filter faceUp (Set.toList (GameState.command gs))
          )
   in filter (\oid -> Filter.matches context (viewOf oid) filter_) (Set.toAscList pool)

-- CR 609.7a's third class, off the three carriers the sentence names: every
-- object on the stack, every row of StoredEffects.replacements waiting to
-- apply, and every entry of StoredEffects.delayedTriggers waiting to trigger.
-- What each REFERS TO is the object it names as its source (CR 113.7a) plus the
-- objects its bindings or slots hold (data/scenarios/prevention).
--
-- NO ZONE TEST anywhere in here: damageSourceCandidates reads a departed id
-- through CR 608.2h's last known information.
--
-- A waiting ROW refers to its source, the SLOTS its own pattern and rewrite
-- name, which is all its captured map holds, and the ids a resolution BAKED
-- into it (referentsOfReplacement).
--
-- A spend trigger's source is a regression fence: Pyromancer's Goggles deals no
-- damage, and leaving while its mana floats is the only way it is not already a
-- candidate.
referredToSources :: GameState.GameState -> [ObjectId.ObjectId]
referredToSources gs =
  foldMap (\oid -> foldMap referentsOfObject (Game.lookupObject oid gs)) (Game.allStacks gs)
    <> foldMap (\row -> ActiveReplacement.source row : (referentsOfReplacement (ActiveReplacement.effect row) <> foldMap (Maybe.mapMaybe Recipient.objectOf . Set.toList) (ActiveReplacement.slots row))) (StoredEffects.replacements (GameState.stored gs))
    <> foldMap (\entry -> DelayedTrigger.source entry : Binding.referents (DelayedTrigger.bindings entry)) (StoredEffects.delayedTriggers (GameState.stored gs))
    -- CR 106.6a's spend triggers wait on the unspent units that carry them.
    <> foldMap (Maybe.mapMaybe (fmap SpendTrigger.source . ManaUnit.spendTrigger) . Mana.Type.unwrap) (GameState.manaPool gs)

-- The objects a waiting row names BY ID, which no Filter and no captured slot
-- holds. Only the damage arm has any: CR 609.7a's chosen source or CR 601.2c's
-- targeted one, CR 611.2c's named recipient, and CR 614.9's baked destination.
-- PLAYER recipients drop out: the rule's classes are all objects.
--
-- No wildcard: an arm of Parun.Types.ReplacementEffect that later bakes an id
-- must answer here, or its object silently leaves the pool.
referentsOfReplacement :: ReplacementEffect.ReplacementEffect card ability effect -> [ObjectId.ObjectId]
referentsOfReplacement re = case re of
  ReplacementEffect.ZoneChangeR _ -> []
  ReplacementEffect.EntryR _ -> []
  ReplacementEffect.DamageR (DamageR.MkDamageR pat rewrite _ _ _) ->
    Maybe.maybeToList (DamagePattern.whichSource pat)
      <> Maybe.mapMaybe Recipient.objectOf (Maybe.maybeToList (DamagePattern.whichRecipient pat) <> damageRewriteRecipients rewrite)
  ReplacementEffect.DestructionR _ -> []
  ReplacementEffect.CounterR _ -> []
  ReplacementEffect.TokenR _ -> []
  ReplacementEffect.TurnUpR _ -> []
  ReplacementEffect.AttachR _ -> []
  ReplacementEffect.TransformR _ -> []
  ReplacementEffect.SetInMotionR _ -> []
  ReplacementEffect.UntapR _ -> []
  ReplacementEffect.LifeLossR _ -> []
  ReplacementEffect.LifeGainR _ -> []
  ReplacementEffect.CounterLossR _ -> []
  ReplacementEffect.DrawR _ -> []
  ReplacementEffect.DrawCountR _ -> []
  ReplacementEffect.InstructionR _ -> []
  ReplacementEffect.DieRollR _ -> []
  ReplacementEffect.PerformerR _ -> []
  ReplacementEffect.ManaR _ -> []
  ReplacementEffect.BonusR _ -> []
  ReplacementEffect.GameLossR _ -> []
  ReplacementEffect.CounteringR _ -> []
  ReplacementEffect.PlaneswalkR _ -> []
  ReplacementEffect.PhaseR _ -> []

-- The recipients a damage REWRITE bakes: CR 614.9's redirect destination. No
-- wildcard, so a later rewrite naming a recipient must answer here.
damageRewriteRecipients :: DamageRewrite.DamageRewrite effect -> [Recipient.Recipient]
damageRewriteRecipients rewrite = case rewrite of
  DamageRewrite.RedirectMatching _ -> []
  -- A ControllerOf destination is read at the event: no baked recipient.
  DamageRewrite.Redirect destination -> Foldable.toList destination
  DamageRewrite.RedirectNext _ destination -> Foldable.toList destination
  DamageRewrite.PreventAll -> []
  DamageRewrite.PreventRemovingShieldCounter -> []
  DamageRewrite.PreventRemovingCounters _ -> []
  DamageRewrite.PreventNext _ -> []
  DamageRewrite.PreventAllBut _ -> []
  DamageRewrite.PreventUpTo {} -> []
  DamageRewrite.PreventHalf _ -> []
  DamageRewrite.Scale _ -> []
  -- The nested effects name objects through SLOTS, which replacementRowSlots
  -- reports.
  DamageRewrite.RunEffects _ _ -> []
  DamageRewrite.TurnFaceUp -> []
  DamageRewrite.AlsoToSourceController -> []
  DamageRewrite.AddDieRoll _ -> []
  DamageRewrite.HealSourceFirst -> []

-- What one object on the stack refers to (CR 113.7).
referentsOfObject :: Object.Object -> [ObjectId.ObjectId]
referentsOfObject obj = sourceObjectOf (Object.source obj) <> Binding.referents (Object.bindings obj)

-- The object a Source names (CR 113.7), with no wildcard: a future arm that
-- names an object must answer here. The card-shaped arms ARE the object rather
-- than naming another, and CR 726.2's inherent trigger has none.
sourceObjectOf :: Source.Source -> [ObjectId.ObjectId]
sourceObjectOf src = case src of
  Source.OfCard _ -> []
  Source.OfMeld _ -> []
  Source.OfMerge _ -> []
  Source.OfToken _ -> []
  Source.OfAbility a -> [ActivatedAbilitySource.source a]
  Source.OfTrigger t -> [TriggeredAbilitySource.source t]
  Source.OfEmblem _ -> []
  Source.OfSpellCopy _ -> []
  Source.OfCardCopy _ -> []
  Source.OfInherentTrigger _ -> []

-- CR 608.2h for an entry rider's counts: the card writes a Quantity per counter
-- kind (CR 122.6, 107.3), and the funnel takes numbers settled here, once.
--
-- Against the CALLER'S OWN context: one built in the funnel would have an empty
-- slot map and no source, so a Filter.IsBound would be false and a
-- Quantity.AgainstSlot unanswered, silently.
--
-- Zero for an unevaluable count (CR 107.2) and a negative one (CR 107.1b). A
-- zero-count kind is DROPPED, so CR 614.16's replacements are never offered an
-- event that places no counter.
freezeRiders ::
  (ObjectId.ObjectId -> Maybe Filter.View) ->
  Filter.Context ->
  GameState.GameState ->
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  EntryRiders.EntryRiders Quantity.Type.Quantity ability ->
  EntryRiders.EntryRiders Natural.Type.Natural ability
freezeRiders viewOf context gs resolving source riders =
  -- A slot binding kinds of its own (Effect.ChooseCounterKind) names no object,
  -- as in countersHad.
  let tallyOf slot = case Binding.kindsOf slot (Slots.resolvingBindings resolving gs) of
        Just bound -> Just bound
        Nothing -> fmap Filter.counters (Filter.soleInSlot Filter.slotObjects slot context >>= viewOf)
   in riders
        { -- CR 122.6 / 122.2: EntryRiders.countersOf's tally, read off the slot's
          -- object as it last existed and folded in kind by kind, a kind recorded
          -- at zero dropped as freezeCounters drops a zero count.
          EntryRiders.counters =
            Map.unionWith
              (+)
              (freezeCounters viewOf context gs resolving source (EntryRiders.counters riders))
              (maybe Map.empty (Map.mapKeys EntryCounter.unconditional . Map.filter (> 0)) (EntryRiders.countersOf riders >>= tallyOf)),
          EntryRiders.countersOf = Nothing,
          -- CR 608.2h / 611.2d: a quantity that cannot be evaluated now leaves its
          -- effect unstored.
          EntryRiders.characteristics = Seq.fromList (Maybe.mapMaybe (Projection.freezeQuantities viewOf gs resolving source context) (Foldable.toList (EntryRiders.characteristics riders)))
        }

-- freezeRiders' counts alone, for a carrier that is not an EntryRiders.
freezeCounters ::
  (ObjectId.ObjectId -> Maybe Filter.View) ->
  Filter.Context ->
  GameState.GameState ->
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  Map.Map kind Quantity.Type.Quantity ->
  Map.Map kind Natural.Type.Natural
freezeCounters viewOf context gs resolving source =
  Map.mapMaybe $ \quantity -> case Quantity.evaluateFor viewOf context gs resolving source quantity of
    Just n | n > 0 -> Just (Integer.toNaturalSaturating n)
    _ -> Nothing

-- CR 113.10 / 608.2h: an ability a resolution grants with its AtGrant
-- references baked: a PlayerRef's to the one seat `seat` reads it as naming as
-- the grant applies, and an ObjectRef's to the objects `named` reads it as
-- naming then. A PlayerRef naming no one seat is left standing and names
-- nobody.
--
-- Unprinted: an AtGrant anywhere but a granted triggered ability's trigger, a
-- granted ability's "may" and either-or askers and its effects' player and
-- object references, or one around a choice or a random pick (CR 608.2d), left
-- standing too; Parun.FilterPositionLintSpec's AtGrant sweep keeps both out of
-- card data.
bakeAtGrant :: (PlayerRef.PlayerRef -> Maybe PlayerId.PlayerId) -> (ObjectRef.ObjectRef -> [ObjectId.ObjectId]) -> Modification.Modification (GrantedAbility.GrantedAbility Card.Type.Card) -> Modification.Modification (GrantedAbility.GrantedAbility Card.Type.Card)
bakeAtGrant seat named modification =
  let granted = Identity.runIdentity . Children.grantedAbilityChildren Children.abilityLeaves {Children.abilityTrigger = Identity.Identity . trigger, Children.abilityModal = Identity.Identity . modal}
      player ref = case ref of
        PlayerRef.AtGrant inner -> maybe ref PlayerRef.Specific (seat inner)
        _ -> ref
      trigger = Identity.runIdentity . Children.triggerConditionChildren Children.triggerLeaves {Children.triggerTurn = \scope -> Identity.Identity (case scope of TurnScope.PlayersTurn whose -> TurnScope.PlayersTurn (player whose); TurnScope.FirstTurnOfGame -> scope), Children.triggerPlayer = Identity.Identity . player, Children.triggerNested = Identity.Identity . trigger}
      modal = Identity.runIdentity . Children.modalChildren Children.modalLeaves {Children.modalPlayer = Identity.Identity . player, Children.modalEffect = Identity.Identity . effect}
      effect = Identity.runIdentity . Children.effectChildren Children.effectLeaves {Children.onPlayer = Identity.Identity . player, Children.onObjectRef = Identity.Identity . objectRef, Children.onEffect = Identity.Identity . effect}
      objectRef ref = case ref of
        ObjectRef.AtGrant inner | Slots.namesWithoutChoice inner -> ObjectRef.Specific (Set.fromList (named inner))
        _ -> Identity.runIdentity (Children.objectRefChildren Children.objectRefLeaves {Children.refPlayer = Identity.Identity . player, Children.refNested = Identity.Identity . objectRef} ref)
   in case modification of
        Modification.GainAbility ability -> Modification.GainAbility (granted ability)
        _ -> modification

-- The amount ONE RECIPIENT of a per-player instruction reads. For
-- Effect.DealDamage the set may hold objects too, and recipientSeat says whose
-- an object's amount is.
--
-- A card asks it two ways: Filter.HeldByRecipient reads Filter.Context's
-- `recipient`, and Quantity.forCandidate substitutes PlayerRef.Candidate. Pass
-- the same pre-effect GameState for every recipient (CR 608.2f).
evaluateForRecipient ::
  (ObjectId.ObjectId -> Maybe Filter.View) ->
  Filter.Context ->
  GameState.GameState ->
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  PlayerId.PlayerId ->
  Quantity.Type.Quantity ->
  Maybe Integer
evaluateForRecipient viewOf context gs announcedOn source pid quantity =
  Quantity.evaluateFor
    viewOf
    (context {Filter.recipient = Just pid})
    gs
    announcedOn
    source
    (Quantity.forCandidate pid quantity)

-- The objects a slot holds as a BINDING: the whole GROUP an earlier effect of
-- this resolution bound, or the single object bound in its place. Nothing where
-- the slot holds neither.
--
-- Read AHEAD of the caller's legal-target map: a group binding is a definition,
-- never a target (CR 115.10a), so it owes CR 608.2b nothing. A slot the
-- `chosen` map mentions was targeted, so it is left to the target path behind
-- CR 608.2b's re-validation.
slotBoundObjects :: ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game (Maybe [ObjectId.ObjectId])
slotBoundObjects resolving chosen slot = do
  group <- State.gets (Slots.slotGroup slot resolving)
  case group of
    Just objects -> pure (Just (Foldable.toList objects))
    Nothing -> do
      bound <- if Map.member slot chosen then pure Nothing else State.gets (slotOne slot resolving)
      pure (fmap (: []) bound)

-- The members a "from among them" slot offers: slotBoundObjects, or, where the
-- slot was targeted rather than defined, every recipient CR 608.2b left legal.
-- Shared so the matched half, the chosen card and "the rest" cannot see
-- different groups.
--
-- The fallback is not only for targets: a reveal or a look that named exactly
-- ONE card binds the singular shape, which slotBoundObjects reports only while
-- the slot is absent from `chosen`, and the per-effect re-read of
-- Object.bindings (CR 608.2c) puts it there. Without it, Commune with the Gods
-- over a one-card library would offer nothing and bury the card.
--
-- Less a discarded card in a hidden zone, which nothing can find (CR 400.7j).
fromAmongMembers :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game [ObjectId.ObjectId]
fromAmongMembers legal resolving chosen slot = do
  bound <- slotBoundObjects resolving chosen slot
  gs <- State.get
  pure . filter (not . Count.lostToHiddenZone gs) $ case bound of
    Just objects -> objects
    Nothing -> Maybe.mapMaybe Recipient.objectOf (Slots.legalMany slot legal)

-- fromAmongMembers' three reads, pure and unfiltered; a slot nothing has bound
-- yet is Nothing.
boundMembers :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> SlotName.SlotName -> GameState.GameState -> Maybe [ObjectId.ObjectId]
boundMembers legal resolving slot gs = case Slots.slotGroup slot resolving gs of
  Just objects -> Just (Foldable.toList objects)
  Nothing
    | Map.member slot legal -> Just (Maybe.mapMaybe Recipient.objectOf (Slots.legalMany slot legal))
    | otherwise -> fmap (: []) (slotOne slot resolving gs)

-- | CR 108.1: up to @count@ distinct cards of the Oracle reference the pick
-- admits, chosen at random and interned. The interpreter answers which cards
-- the filter and set admit, off the pre-effect board, and each answer is
-- filtered back, its set taken on trust (Prompt.ReferenceCards): a reference
-- admitting nothing yields nothing (CR 609.3).
drawReferenceCards :: Resolution.Resolution -> Natural.Type.Natural -> FromReference.FromReference -> Game.Type.Game [PrintingId.PrintingId]
drawReferenceCards resolution count = pickReferenceCards resolution (Game.drawDistinct Prompt.RandomCard count)

-- | CR 201.4a / 707.13: the card of the Oracle reference whose name the
-- resolving controller chooses among those the pick admits.
chooseReferenceCard :: Resolution.Resolution -> FromReference.FromReference -> Game.Type.Game [PrintingId.PrintingId]
chooseReferenceCard resolution =
  pickReferenceCards resolution (fmap Maybe.maybeToList . chooseNameAmong (Resolution.controller resolution) (Resolution.source resolution) Seq.empty)

-- What the two above share: ask the interpreter, pick, and intern what is
-- picked.
pickReferenceCards :: Resolution.Resolution -> ([CardName.CardName] -> Game.Type.Game [CardName.CardName]) -> FromReference.FromReference -> Game.Type.Game [PrintingId.PrintingId]
pickReferenceCards resolution pick from = do
  gs <- State.get
  let predicate = FromReference.filter from
      amount = referenceAmount resolution from gs
  names <- Game.ask (Prompt.ReferenceCards predicate amount (FromReference.set from))
  picked <- pick (ListUtils.nubOrd names)
  Maybe.catMaybes <$> traverse (Event.admittedReferenceCard predicate amount) picked

-- The bound a reference pick's filter reads.
referenceAmount :: Resolution.Resolution -> FromReference.FromReference -> GameState.GameState -> Maybe Integer
referenceAmount resolution from gs =
  let context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
   in FromReference.amount from >>= evaluateForRecipient (Slots.effectViewOf resolution gs) context gs (Resolution.resolving resolution) (Resolution.source resolution) (Resolution.controller resolution)

-- | CR 201.4: the names chosen for the resolution's source, by whoever chose.
chosenNames :: Resolution.Resolution -> GameState.GameState -> [CardName.CardName]
chosenNames resolution gs =
  let source = Resolution.source resolution
      acquisition = Game.readingAcquisition (Resolution.resolving resolution) source gs source
   in ListUtils.nubOrd (foldMap (foldMap Set.toList . Map.elems) (Game.choiceWithLastKnown Chosen.Names acquisition source gs))

-- CR 201.4a: a card name chosen from a list the engine holds (CR 707.13). None
-- chooses nothing (CR 609.3), and one is chosen unasked. An answer off the list
-- chooses nothing.
chooseNameAmong :: PlayerId.PlayerId -> ObjectId.ObjectId -> Seq.Seq (PlayerId.PlayerId, CardName.CardName) -> [CardName.CardName] -> Game.Type.Game (Maybe CardName.CardName)
chooseNameAmong chooser source made names = case names of
  [] -> pure Nothing
  [only] -> pure (Just only)
  _ -> do
    gs <- State.get
    answer <- Game.choose (Prompt.ChooseCardName (Decide.deciderFor chooser gs) chooser source (Filter.Type.Or (fmap Filter.Type.HasName names)) made)
    pure (Foldable.find (== answer) names)

-- CR 724.1a: the new control goes ON TOP of any already running on that player
-- rather than replacing it; see
-- docs/decisions/whether-a-later-player-controlling-effect-ends-an-earlier-one.md.
-- Parun.Engine.Decide.effective reads the end of the list.
pushControl :: PlayerId.PlayerId -> PlayerControl.PlayerControl -> GameState.GameState -> GameState.GameState
pushControl pid row gs =
  let after new old = old <> new
   in gs {GameState.control = Map.insertWith after pid (pure row) (GameState.control gs)}

-- pushControl's inverse for a row its installer lifts itself: the latest
-- matching row goes, and a player left with none loses the key.
popControl :: PlayerId.PlayerId -> PlayerControl.PlayerControl -> GameState.GameState -> GameState.GameState
popControl pid row gs =
  let lift rows = NonEmpty.nonEmpty (reverse (List.delete row (reverse (NonEmpty.toList rows))))
   in gs {GameState.control = Map.update lift pid (GameState.control gs)}

-- Opposition Agent's "they exile each card they find": the cards are linked to
-- the object whose row exiled them (CR 607.1c), not to the searching ability,
-- whose recordExiledWith keeps a link already filed. Bound to no slot: the
-- ruling has an instruction naming the found cards fail to see them in exile.
--
-- The play permission (CR 601.3), with CR 609.4b's mana rider, goes on each
-- card rather than being read off the Agent, since it outlasts the Agent and
-- ends only as the card leaves exile (CR 400.7).
exileFoundFor :: ObjectId.ObjectId -> Seq.Seq ObjectId.ObjectId -> Game.Type.Game ()
exileFoundFor agent exiled =
  State.modify' $ \gs ->
    let link = ExileLink.MkExileLink {ExileLink.source = agent, ExileLink.ability = Nothing, ExileLink.acquisition = Game.acquisitionOf agent gs, ExileLink.chosen = False, ExileLink.controller = Projection.controllerWithLastKnown agent gs, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty}
        file oid = Map.insert oid link
        permission you = (ExilePlayPermission.defaultValue you agent) {ExilePlayPermission.spending = ManaSpending.AnyColor ManaFilter.Any}
        grant you o = o {Object.playPermissions = Object.playPermissions o <> [permission you]}
        granted = case Projection.controllerOf agent gs of
          Just you -> Foldable.foldr (Map.adjust (grant you)) (GameState.objects gs) exiled
          Nothing -> GameState.objects gs
     in gs {GameState.links = (GameState.links gs) {Links.exiledWith = Foldable.foldr file (Links.exiledWith (GameState.links gs)) exiled}, GameState.objects = granted}

-- CR 724.1 / 805.8: the players an effect making `controller` control `target`
-- reaches: `target`, and under the shared team turns option each of their
-- teammates but `controller`. `target` itself stays even when it is
-- `controller` (CR 724.1a).
controlledTeam :: PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
controlledTeam controller target gs =
  filter (\pid -> pid == target || (pid /= controller && Turn.sharesTurn gs target pid)) (GameState.seating gs)

-- askingObjects' ChosenCardInHand arm. CR 402.3 with a CR 608.2d choice: each
-- hand the reference names is offered to its OWN owner, who picks the ref's
-- count of DISTINCT cards matching the filter (CR 101.3, 609.3), in APNAP order
-- (CR 608.2e, 101.4). Every card comes back in ONE list, so the instruction
-- moves them as one event (CR 608.2f). A pick is offered only what `offered`
-- says the instruction can act on (CR 608.2d;
-- data/scenarios/entry-restriction/cr-608-2d-elvish-piper-under-worms-offers-no-land-creature-card.json).
chooseCardsInHand ::
  Members ->
  Resolution.Resolution ->
  ChosenCardInHand.ChosenCardInHand ->
  Game.Type.Game [ObjectId.ObjectId]
chooseCardsInHand offered resolution (ChosenCardInHand.MkChosenCardInHand player filter_ count onePer) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      amount = maybe 0 Integer.toNaturalSaturating . Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution)
      pick pid =
        snd
          <$> Game.pickCounted
            True
            (pure (Just pid))
            (Game.chooseAmong (\decider who -> Prompt.ChooseCardInHand decider who (Resolution.source resolution)))
            (\decider who pool ceiling_ -> Prompt.ChooseAnyNumber decider who (Resolution.source resolution) AnyNumberOf.CardsInHand pool ceiling_ Seq.empty)
            amount
            count
            (fmap (onePerAdmits resolution gs) onePer)
            (possibleAmong offered gs (Slots.handCardsOf context gs pid filter_))
  fmap Foldable.concat . traverse pick $ handChoosers resolution gs player

-- CR 608.2d: may a candidate join the picks so far under a OnePer? Each pick
-- answers for one value of its own that no other pick answers for: the colors
-- (CR 105.1) of the permanents a ColorAmong's Filter matches, or every card
-- type (CR 205.2a), or those among a CardType tally's members. A card of two of
-- them answers for either (CR 105.2b, 205.2a).
onePerAdmits :: Resolution.Resolution -> GameState.GameState -> OnePer.OnePer -> [ObjectId.ObjectId] -> ObjectId.ObjectId -> Bool
onePerAdmits resolution gs per =
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      weighs = Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution)
      colorsOf = foldMap Filter.colors . viewOf
   in case per of
        OnePer.ColorAmong among ->
          let palette = foldMap colorsOf (Slots.battlefieldMatching resolution gs among)
           in \taken oid -> distinctlyAssigned (fmap (Set.toList . Set.intersection palette . colorsOf) (oid : taken))
        -- The player whose the card is (CR 108.3), and so whose library or
        -- graveyard gave it (CR 400.3).
        OnePer.Owner ->
          let ownersOf oid = foldMap (pure . Object.owner) (Game.lookupObject oid gs)
           in \taken oid -> distinctlyAssigned (fmap ownersOf (oid : taken))
        OnePer.CardType among ->
          let present (KeywordTally.MkKeywordTally within inner) cardType = maybe False (> 0) (weighs (Resolution.source resolution) (Quantity.Type.Count (Count.Type.MkCount within (Filter.Type.And [inner, Filter.Type.HasCardType cardType]) Aggregation.Members)))
              answerable = maybe id (\tally -> Set.intersection (Set.fromList (List.filter (present tally) [minBound .. maxBound]))) among
           in \taken oid -> distinctlyAssigned (fmap (Set.toList . answerable . foldMap Filter.cardTypes . viewOf) (oid : taken))

-- The printed "from among them", a CR 608.2d choice: the candidates are the
-- members of a GROUP an earlier clause of this resolution bound rather than a
-- zone's contents, so a batch a reveal or a look left in the LIBRARY
-- (CR 701.20b) is reachable.
--
-- The candidates are read from the state the instruction is reached in
-- (CR 608.2c), narrowed by the ref's own Filter in THIS EFFECT's context
-- (CR 109.5).
--
-- WHO is asked is the ref's own chooser, ONE seat, through askedChooser.
--
-- HOW MANY is the ref's count, read HERE (CR 608.2h); one that will not
-- evaluate, or is negative, is zero (CR 107.2, 107.1b).
--
-- AtRandom asks nobody (getaway-barrel-*).
chooseCardFromAmong ::
  Members ->
  Resolution.Resolution ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  ChosenCardFromAmong.ChosenCardFromAmong ->
  Game.Type.Game [ObjectId.ObjectId]
chooseCardFromAmong offered resolution chosen (ChosenCardFromAmong.MkChosenCardFromAmong slot filter_ count total onePer differentIn chooser pileChooser faceUpPile selection rest) = do
  members <- fromAmongMembers (Resolution.legal resolution) (Resolution.resolving resolution) chosen slot
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      amount = maybe 0 Integer.toNaturalSaturating . Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution)
      -- A departed member is matched off CR 608.2h's record,
      -- matchingFromAmong's read (twilight-diviner-*).
      candidates = case offered of
        Present -> stillPresent gs members
        LastKnown -> members
        Possible _ _ -> stillPresent gs members
      matching = choosableFromAmong resolution gs filter_ candidates
      weighs = Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution)
      oneEach = onePerAdmits resolution gs
      apart taken oid = Foldable.length (differing differentIn gs (oid : taken)) == Foldable.length taken + 1
      bounds =
        Foldable.toList (fmap (withinTotal weighs amount) total) <> Foldable.toList (fmap oneEach onePer) <> (Monad.guard (not (Set.null differentIn)) *> [apart])
      admits = if Foldable.null bounds then Nothing else Just (\taken oid -> Foldable.all (\bound -> bound taken oid) bounds)
      pick purpose = case selection of
        CardSelection.AtRandom -> \pool -> (,) Nothing <$> Game.drawDistinct Prompt.RandomObject (maybe (List.genericLength pool) amount (HowMany.quantity count)) pool
        CardSelection.ByChoice -> byChoice purpose
      byChoice purpose =
        pickByChooser
          resolution
          chooser
          (Game.chooseAmong (\decider who -> Prompt.ChooseCardFromAmong decider who (Resolution.source resolution)))
          (\decider who pool ceiling_ -> Prompt.ChooseAnyNumber decider who (Resolution.source resolution) purpose pool ceiling_ Seq.empty)
          amount
          count
          admits
      -- The matching members the pick leaves out where the ref names the rest
      -- (deliver-unto-evil-*).
      named picked = if rest then filter (\x -> Foldable.notElem x picked) matching else picked
      -- CR 608.2d: a card the move cannot put onto the battlefield is no
      -- choice, and stays among the rest (Genesis Ultimatum's rulings). A
      -- choice made before the put is a BindObjects pick, not filtered here.
      offerable = case selection of
        CardSelection.ByChoice -> possibleAmong offered gs
        CardSelection.AtRandom -> id
      -- CR 731.3c / 713.8c: Binding.became holds what departed permanents
      -- became, so a pick there is of a permanent: the first of its cards
      -- stands for all of them in the offer, and the pick names each. Any other
      -- slot holds cards, each its own (CR 713.8e;
      -- rinoa-angel-wing-picks-a-melded-attacker-over-another-and-returns-both-cards).
      parents = Game.departures WhichTurn.ThisGame gs
      permanentOf oid = Map.findWithDefault oid oid parents
      (leads, whole)
        | slot == Binding.became = (ListUtils.nubOrdOn permanentOf, foldMap (\oid -> filter ((== permanentOf oid) . permanentOf) matching))
        | otherwise = (id, id)
  fmap named $ case pileChooser of
    Nothing -> fmap (whole . snd) (pick AnyNumberOf.CardsFromAmong (leads (offerable matching)))
    -- CR 700.3: the chooser separates and the pile chooser takes a pile
    -- (cr-700-3-sphinx-of-uthuun-*).
    Just pileRef -> do
      (asked, split) <- case matching of
        [_] | not faceUpPile -> pure (Nothing, matching)
        _ -> pick AnyNumberOf.IntoPile matching
      State.modify' (recordPiles resolution chooser asked matching)
      -- The face-up pile is shown as a reveal is, the other staying with those
      -- who looked (cr-700-3-curator-of-destinies-*).
      Monad.when faceUpPile (Foldable.traverse_ (Event.revealResolving (Resolution.resolving resolution) (Resolution.controller resolution)) split)
      takePile resolution pileRef matching split

-- CR 700.3: the seat the ref names, or the one asked, grouped the objects into
-- piles. No object is no pile
-- (docs/decisions/whether-separating-nothing-groups-cards-into-a-pile.md).
recordPiles :: Resolution.Resolution -> PlayerRef.PlayerRef -> Maybe PlayerId.PlayerId -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
recordPiles resolution ref asked objects gs =
  if Foldable.null objects then gs else recordInstructedBy resolution InstructedAct.GroupIntoPile ref asked gs

-- CR 608.2i: the seat asked did this, or the one the ref names where nobody had
-- to be; a ref naming nobody has nobody do it (CR 101.3).
recordInstructedBy :: Resolution.Resolution -> InstructedAct.InstructedAct -> PlayerRef.PlayerRef -> Maybe PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
recordInstructedBy resolution act ref asked gs =
  let named = case decidersOf resolution gs ref of
        [seat] -> Just seat
        _ -> Nothing
      made = Maybe.isJust asked || namesChooser resolution gs ref
   in if made then Event.recordInstructed act (Foldable.asum [asked, named]) (Resolution.resolving resolution) gs else gs

-- CR 700.3: the separating player's pick is one pile and the rest of the
-- matching objects the other (CR 700.3a), either possibly empty (CR 700.3d),
-- and the seat the ref names takes one, which is what this answers. Piles alike
-- (none matched) are not offered. A ref naming nobody takes nothing (CR 101.3).
--
-- CR 101.4b: the prompt carries earlierPicks, and a nonempty take joins it
-- beside its taker (Parun.BoardEffectSpec's "the later defending player is
-- told").
takePile :: Resolution.Resolution -> PlayerRef.PlayerRef -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> Game.Type.Game [ObjectId.ObjectId]
takePile resolution pileRef matching split = do
  let first = Set.fromList split
      rest = Set.difference (Set.fromList matching) first
      piles = if rest == first then [first] else [first, rest]
  seat <- askedChooser resolution pileRef
  gs <- State.get
  taken <- case seat of
    Nothing -> pure Nothing
    Just who -> Game.chooseAmong (\decider asked offered -> Prompt.ChoosePile decider asked (Resolution.source resolution) offered (earlierPicks who gs)) who piles
  Foldable.for_ ((,) <$> seat <*> taken) $ \(who, pile) ->
    Monad.unless (Set.null pile) (State.modify' (recordLoopPick (LoopPick.MkLoopPick who pile False)))
  pure (foldMap Set.toList taken)

-- What each ref names, by `naming`, in the order written. A card one names is
-- none a later seek draws: "a Mountain card, a Forest card" are two cards.
-- (data/scenarios/song-of-seasons-finds-a-second-card-where-the-first-is-both-types.json)
allOf :: (ObjectRef.ObjectRef -> Game.Type.Game [ObjectId.ObjectId]) -> Resolution.Resolution -> NonEmpty.NonEmpty ObjectRef.ObjectRef -> Game.Type.Game [ObjectId.ObjectId]
allOf naming resolution refs =
  let next named ref =
        fmap (named <>) $ case ref of
          ObjectRef.RandomCard random -> randomCards named resolution random
          _ -> naming ref
   in ListUtils.nubOrd <$> Foldable.foldlM next [] refs

-- askingObjects' RandomCard arm. CR 701.20a / 701.9b: the cards randomness
-- names out of each hand or library the ref reaches. The question goes to the
-- INTERPRETER, and the count names DISTINCT cards, none of them `except`.
--
-- Seek over a library looks at nothing, reveals nothing and shuffles nothing.
randomCards ::
  [ObjectId.ObjectId] ->
  Resolution.Resolution ->
  RandomCard.RandomCard ->
  Game.Type.Game [ObjectId.ObjectId]
randomCards except resolution (RandomCard.MkRandomCard zone player filter_ count) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      wanted = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) count)
  fmap Foldable.concat . traverse (\pid -> Game.drawDistinct Prompt.RandomObject wanted (filter (\oid -> Foldable.notElem oid except) (Slots.hiddenCardsOf zone context gs pid filter_))) $
    handChoosers resolution gs player

-- askingObjects' RandomCardInGraveyard arm (CR 404.1 / 608.2c). randomCards
-- over a PUBLIC zone (CR 400.2), so the graveyards come from a ZoneScope rather
-- than from handChoosers.
randomCardsInGraveyard ::
  Resolution.Resolution ->
  RandomCardInGraveyard.RandomCardInGraveyard ->
  Game.Type.Game [ObjectId.ObjectId]
randomCardsInGraveyard resolution (RandomCardInGraveyard.MkRandomCardInGraveyard scope filter_ count) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      wanted = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) count)
  fmap Foldable.concat . traverse (\pid -> Game.drawDistinct Prompt.RandomObject wanted (Slots.graveyardCardsOf context gs pid filter_)) $
    Target.zoneScopePlayers (Plane.rangePerspective (Resolution.source resolution) (Resolution.controller resolution) gs) (Just (Resolution.controller resolution)) (Resolution.legal resolution) scope gs

-- CR 702.167c: the cards exiled to pay the cost of the craft ability resolving
-- as `resolving`, linked to the permanent it put onto the battlefield as
-- `entered`, under Binding.craftLink so the craft readers tell them from what
-- that permanent's other abilities exile. Only those still in exile
-- (Parun.ActivateSpec's Mastercraft Raptor case).
linkCraftMaterials :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
linkCraftMaterials resolving entered gs =
  let paid = foldMap Set.toList (Map.lookup Binding.craftMaterials (Binding.targetsOf (Slots.slotBindings resolving gs)))
      materials = filter (\x -> Set.member x (GameState.exile gs)) (Maybe.mapMaybe Recipient.objectOf paid)
      link = ExileLink.MkExileLink {ExileLink.source = entered, ExileLink.ability = Just Binding.craftLink, ExileLink.acquisition = Acquisition.Own, ExileLink.chosen = False, ExileLink.controller = Projection.controllerWithLastKnown resolving gs, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty}
   in gs {GameState.links = (GameState.links gs) {Links.exiledWith = Foldable.foldr (\x -> Map.insert x link) (Links.exiledWith (GameState.links gs)) materials}}

-- CR 607.1: the counters this instruction's effect put on or removed from each
-- object, filed against `source` off the counter events it logged after the
-- first `logged`: a difference over the log rather than a case over the opcode.
-- A counter another source's effect moved inside the window, a mana ability
-- paying mid-resolution (CR 605.3a), is filed against `source` too.
recordCounteredWith :: ObjectId.ObjectId -> Acquisition.Acquisition -> Int -> GameState.GameState -> GameState.GameState
recordCounteredWith source acquisition logged gs =
  let link moved = CounterLink.MkCounterLink {CounterLink.source = source, CounterLink.acquisition = acquisition, CounterLink.moved = moved}
      moves logEntry = case LoggedEvent.event logEntry of
        GameEvent.CountersPut placed
          | CountersPlaced.after placed > CountersPlaced.before placed -> [(CountersPlaced.object placed, CounterLinked.PutWith (CountersPlaced.kind placed))]
        GameEvent.CountersRemoved change
          | CounterChange.before change > CounterChange.after change -> [(CounterChange.object change, CounterLinked.RemovedWith (CounterChange.kind change))]
        _ -> []
      filed = Foldable.concatMap moves (Seq.drop logged (TurnRegisters.events (GameState.turn gs)))
      -- Forced, as nothing may read it for a turn, and the thunk holds `gs`.
      links = Foldable.foldr (\(oid, moved) -> Map.insertWith Set.union oid (Set.singleton (link moved))) (Links.counteredWith (GameState.links gs)) filed
   in seq links gs {GameState.links = (GameState.links gs) {Links.counteredWith = links}}

-- CR 609.1's cause for an instruction of the spell or ability resolving as
-- `resolving`, which Event.causedBy stamps on the moves and discards it makes.
--
-- CR 615.5 / 609.1: off the stack, an instruction of the effect being performed
-- (Scratch.causing) from the same source and controller keeps its kind, so a
-- prevention's additional effect stays its installing spell's instruction
-- (firesong-and-sunspeaker-triggers-on-the-life-reverse-damage-gains-from-a-prevented-bolt).
causeOf :: Resolution.Resolution -> GameState.GameState -> Cause.Cause
causeOf resolution gs =
  let riding = case Scratch.causing (GameState.scratch gs) of
        Just outer
          | Resolution.resolving resolution == Resolution.source resolution,
            Cause.source outer == Resolution.source resolution,
            Cause.controller outer == Resolution.controller resolution ->
              Cause.kind outer
        _ -> Nothing
   in Cause.MkCause
        { Cause.controller = Resolution.controller resolution,
          Cause.source = Resolution.source resolution,
          Cause.keyword = Event.keywordOf (Resolution.resolving resolution) gs,
          Cause.kind = Foldable.asum [onStackKind (Resolution.resolving resolution) gs, riding]
        }

-- CR 706.1: what a die an instruction of this resolution rolls is rolled for.
-- Nothing where `resolving` is not on the stack: a mana ability's (CR 605.3b), or
-- a static ability's replacement effect.
rollCauseOf :: Resolution.Resolution -> GameState.GameState -> Maybe RollCause.RollCause
rollCauseOf resolution gs =
  let resolving = Resolution.resolving resolution
   in RollCause.Resolving resolving <$ onStackKind resolving gs

-- `gs` as the resolution's instructions see it, for a question asked ahead of
-- one: Parun.Engine.Cost.withoutForbiddenPayments then takes out of a CR 118.12
-- cost what this resolution can't cause (CR 101.2; Tamiyo, Collector of Tales'
-- ruling of 2019-05-03), so such an option is never offered.
asCausedBy :: Resolution.Resolution -> GameState.GameState -> GameState.GameState
asCausedBy resolution gs = gs {GameState.scratch = (GameState.scratch gs) {Scratch.causing = Just (causeOf resolution gs)}}

-- CR 101.2 / 608.2d: those of `candidates` no effect says this resolution can't
-- cause `performer` to perform `act` on.
causable :: CausedAct.CausedAct -> PlayerId.PlayerId -> Resolution.Resolution -> GameState.GameState -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
causable act performer resolution gs candidates = case PlayerEffect.forbiddenCausing act performer (causeOf resolution gs) gs of
  Nothing -> candidates
  Just forbidden -> filter (not . forbidden) candidates

-- CR 101.2 / 608.2d: may this resolution have `act` performed on `oid`? By the
-- player the act's rule names: a permanent's controller sacrifices it (CR
-- 701.21a), a card's owner discards it (CR 701.9a), and an effect's controller
-- exiles (Event.exileProhibited) and destroys, where the permanent can be
-- destroyed (CR 702.12b). A designation asks only the permanent.
mayBeActedOn :: CausedAct.CausedAct -> Resolution.Resolution -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayBeActedOn act resolution oid gs =
  let by performer = not (Foldable.null (causable act performer resolution gs [oid]))
   in case act of
        CausedAct.Discard -> Foldable.all (by . Object.owner) (Game.lookupObject oid gs)
        CausedAct.Sacrifice -> not (ObjectRestriction.cantBeSacrificed oid gs) && Foldable.all by (Projection.controllerOf oid gs)
        CausedAct.Exile -> by (Resolution.controller resolution)
        CausedAct.Destroy -> Event.destructible oid gs && by (Resolution.controller resolution)
        CausedAct.Designate designation -> mayGainDesignation designation oid gs

-- CR 608.2d: can what a later instruction does with a chosen object be done to
-- `oid`? An attach is judged by Event.attach's Attach.moveFor (CR 701.3b), over
-- the executing arms' own destinations. A counter nothing can take is put on
-- nothing:
-- docs/decisions/whether-promise-of-loyalty-spares-a-creature-that-cant-take-its-counter.md.
-- A put onto the battlefield is judged as one with no entry riders.
mayBePickedFor :: PickedAct.PickedAct -> Resolution.Resolution -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayBePickedFor act resolution oid gs = case act of
  PickedAct.Caused caused -> mayBeActedOn caused resolution oid gs
  PickedAct.AttachTo slot -> anyMoves Attach.attachmentFor [oid] (Slots.attachDestinations slot (Resolution.resolving resolution) (Resolution.legal resolution) gs) gs
  PickedAct.AttachSource -> anyMoves Attach.attachmentFor [Resolution.source resolution] [Recipient.ToObject oid] gs
  PickedAct.PutCounter kind -> takesAnyOf gs [kind] oid
  PickedAct.PutOntoBattlefield -> canEnter resolution EntryRiders.defaultValue oid gs

-- CR 701.21a: a ref naming what to sacrifice, each choice in it taking what
-- PlayerEffect.sacrificeFilterForEach adds. Everything else it names is named
-- outright and stands.
sacrificing :: GameState.GameState -> ObjectRef.ObjectRef -> ObjectRef.ObjectRef
sacrificing gs ref = case ref of
  ObjectRef.ChosenPermanents choice -> ObjectRef.ChosenPermanents (choiceToSacrifice gs choice)
  ObjectRef.AllOf refs -> ObjectRef.AllOf (fmap (sacrificing gs) refs)
  _ -> ref

choiceToSacrifice :: GameState.GameState -> ChosenPermanents.ChosenPermanents -> ChosenPermanents.ChosenPermanents
choiceToSacrifice gs choice = choice {ChosenPermanents.filter = PlayerEffect.sacrificeFilterForEach gs (ChosenPermanents.filter choice)}

-- The choice a ChoosePermanents makes, widened where its pick is sacrificed.
choiceFor :: Maybe PickedAct.PickedAct -> GameState.GameState -> ChosenPermanents.ChosenPermanents -> ChosenPermanents.ChosenPermanents
choiceFor act gs = if act == Just (PickedAct.Caused CausedAct.Sacrifice) then choiceToSacrifice gs else id

-- CR 608.2d: the candidates a pick for the act may offer.
offeredFor :: Maybe PickedAct.PickedAct -> Resolution.Resolution -> Members
offeredFor picked resolution = case picked of
  Nothing -> Present
  Just act -> Possible State.get (mayBePickedFor act resolution)

-- CR 701.3b: would attaching some mover to some destination do anything?
anyMoves :: (ObjectId.ObjectId -> Recipient.Recipient -> GameState.GameState -> Maybe Recipient.Recipient) -> [ObjectId.ObjectId] -> [Recipient.Recipient] -> GameState.GameState -> Bool
anyMoves legality movers destinations gs =
  Foldable.any (\mover -> Foldable.any (\destination -> Maybe.isJust (Attach.moveFor legality mover destination gs)) destinations) movers

-- What an Effect.AttachAll of `movers` offers as their one destination: only
-- one within the controller's range (CR 801.5a), every one for a planar source
-- (CR 801.18).
groupDestinations :: Resolution.Resolution -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId] -> GameState.GameState -> [ObjectId.ObjectId]
groupDestinations resolution filter_ movers gs =
  let grants = Projection.controlGrants gs
      inReach oid = Foldable.all (\you -> Projection.objectInRangeGiven grants you oid gs) (Plane.rangePerspective (Resolution.source resolution) (Resolution.controller resolution) gs)
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
   in filter inReach (Attach.groupHostsFor context movers filter_ gs)

-- CR 701.3b: would an Effect.AttachAll of `movers` move any of them, to some
-- destination it offers?
groupAttaches :: Resolution.Resolution -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId] -> GameState.GameState -> Bool
groupAttaches resolution filter_ movers gs =
  anyMoves Attach.attachmentFor movers (fmap Recipient.ToObject (groupDestinations resolution filter_ movers gs)) gs

-- Can the permanent gain the designation? Not one that already has it
-- (CR 701.60d, 723.3a), one that can't have it (Prepare.mayGain), or one an
-- effect keeps from it (CR 101.2;
-- airtight-alibi-keeps-the-enchanted-creature-from-becoming-suspected). Shared
-- by Objects.designate and the CR 608.2d offers and choices of what to mark.
mayGainDesignation :: Designation.Designation -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayGainDesignation designation oid gs =
  -- A stage is moved to from another (Loopy Lobster); any other mark is had once.
  maybe False (\obj -> designation == Designation.Stage || Set.notMember designation (Object.designations obj)) (Game.lookupObject oid gs)
    && Prepare.mayGain designation oid gs
    && not (ObjectRestriction.prohibited (RestrictedAction.BecomeDesignated designation) oid gs)

-- CR 608.2d / 701.21a: may this resolution have the player its instruction
-- addresses (sacrificerFor) sacrifice `oid`? Only a permanent that player
-- controls, so one that has left the battlefield is none.
sacrificeable :: Sacrificer.Sacrificer -> Resolution.Resolution -> ObjectId.ObjectId -> GameState.GameState -> Bool
sacrificeable sacrificer resolution oid gs = case sacrificerFor sacrificer (Resolution.controller resolution) gs oid of
  Just (pid, _) -> Projection.controllerOf oid gs == Just pid && mayBeActedOn CausedAct.Sacrifice resolution oid gs
  Nothing -> False

-- CR 702.110a / 608.2d: the creatures this exploit may sacrifice, read by the
-- offer and the executing arm alike.
exploitable :: Resolution.Resolution -> GameState.GameState -> [ObjectId.ObjectId]
exploitable resolution gs =
  filter
    (\oid -> sacrificeable Sacrificer.EffectController resolution oid gs)
    (Slots.battlefieldMatching resolution gs (Filter.Type.And [Filter.Type.HasCardType CardType.Creature, Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]))

-- CR 112.1 / 113.3: what `resolving` resolves as; Nothing off the stack, as a
-- mana ability resolves (CR 605.3b) and no spell does.
onStackKind :: ObjectId.ObjectId -> GameState.GameState -> Maybe StackObjectKind.StackObjectKind
onStackKind resolving gs = if Game.zoneOf resolving gs == Just Zone.Stack then Game.stackObjectKind resolving gs else Nothing

-- CR 607.2a's link, filed as the instruction that made it finishes: every card
-- that ARRIVED in exile while the effect ran is filed against that effect's
-- source and the ability's name.
--
-- A DIFFERENCE over GameState.exile rather than a case over the opcode, so the
-- rules core stays off effect identity. New IDS and not new cards, so an
-- arrival cannot be confused with a card already in exile (CR 400.7).
-- RESTRICTED to what is still in exile, so the map cannot grow over a game, but
-- for the rows of a source that counts every card it has exiled
-- (LinkReaders.countsOwnExiles).
--
-- insertWith keeps the earlier filing, and that is load-bearing. The INNERMOST
-- window wins, since applyEffectWith recurses. So does CR 614.14's link, filed
-- as an entry replacement applies inside this window, and CR 607.2b's, which
-- Parun.Engine.Event.Core files at the move itself: a card somebody else's
-- replacement effect redirected here was not exiled by the resolving ability
-- (data/scenarios/leaves-trigger/cr-607-2b-the-card-rest-in-peace-exiles-is-linked-to-it-not-to-promise.json).
--
-- Filed for a SPELL's effects too: a spell ability is an ability (CR 113.3a),
-- so "exiled by an ability you controlled" admits the card.
--
-- A filing is the moment DurationEvent.SourceExiledCard ends at. Only a NEW key
-- counts: an outer window re-seeing an inner one's arrival would end the
-- permission the inner window's next instruction just granted. The new-key half
-- is a regression fence: every printed wording exiles and grants in two
-- instructions of one clause.
recordExiledWith :: ExileLink.ExileLink -> Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
recordExiledWith link before gs =
  let arrived = Set.difference (GameState.exile gs) before
      file oid = Map.insertWith (\_ inner -> inner) oid link
      kept oid row = Set.member oid (GameState.exile gs) || LinkReaders.countsOwnExiles gs (ExileLink.source row)
      -- Forced, as in recordCounteredWith.
      links = Map.filterWithKey kept (Foldable.foldr file (Links.exiledWith (GameState.links gs)) arrived)
      filed = seq links gs {GameState.links = (GameState.links gs) {Links.exiledWith = links}}
   in if Set.null (Set.difference arrived (Map.keysSet (Links.exiledWith (GameState.links gs))))
        then filed
        else Expiry.sweep (Expiry.ExiledWith (ExileLink.source link) (ExileLink.controller link)) filed

-- CR 406.4's separate piles, filed off the same window: every card that arrived
-- in exile FACE DOWN while one effect ran shares one stamp.
--
-- Taken here rather than in the zone-change funnel, which moves one card and so
-- would put every card in a pile of its own, effectively naming it to the
-- chooser.
--
-- Only cards NOT already stamped, so a nested application's filing stands
-- (applyEffectWith recurses) and no stamp is drawn by an effect that exiled
-- nothing face down. The nesting half is a regression fence: no card in
-- `data/cards/` exiles face down from inside another effect.
--
-- RESTRICTED to what is still in exile: CR 400.7 gives a card that left a new
-- id.
recordExilePile :: Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
recordExilePile before gs =
  let kept = Map.restrictKeys (Links.exilePiles (GameState.links gs)) (GameState.exile gs)
      unstamped =
        filter
          (\oid -> not (Map.member oid kept) && maybe False Object.exiledFaceDown (Game.lookupObject oid gs))
          (Set.toList (Set.difference (GameState.exile gs) before))
   in case unstamped of
        [] -> gs {GameState.links = (GameState.links gs) {Links.exilePiles = kept}}
        _ ->
          let (stamp, gs1) = Game.freshTimestamp gs
           in gs1 {GameState.links = (GameState.links gs1) {Links.exilePiles = Foldable.foldr (\oid -> Map.insert oid stamp) kept unstamped}}

-- CR 725.1c / 725.2c: state-based action passes to a fixpoint (CR 704.3),
-- placing no trigger. A state trigger armed on the board before a pass has
-- triggered (CR 603.8), and 725.1f / 725.2f put it on the stack at the next
-- settle, off the board the pass held
-- (data/scenarios/turn/cr-725-1f-a-state-trigger-matched-only-before-the-check-goes-on-the-stack-in-cleanup.json).
checkWithoutPriority :: (Runner.Runner -> PendingReplacementEffect.PendingReplacementEffect -> Game.Type.Game ()) -> (Runner.Runner -> Game.Type.Game ()) -> Runner.Runner -> Game.Type.Game ()
checkWithoutPriority runDamageRewriteEffect runReplacementEffects runSubgame =
  let go = do
        performed <- fst <$> Sba.performStateBasedActions (runDamageRewriteEffect runSubgame)
        runReplacementEffects runSubgame
        Departure.checkAfterPass
        ended <- State.gets (Maybe.isJust . GameState.result)
        Monad.when (performed && not ended) go
   in Departure.countingPasses go

-- CR 725.1b / 725.2b: exile every object on the stack, the resolving one
-- included, as one event (CR 608.2f), so an ability triggering whenever one or
-- more cards are exiled triggers once (CR 603.2c;
-- data/scenarios/moves-together's Time Stop scenario). An ability ceases to
-- exist instead: filed into exile it would be a phantom that Parun.Engine.Sba's
-- cease pass does not remove.
exileStack :: Game.Type.Game ()
exileStack = do
  gs <- State.get
  let leavesByZoneChange oid = maybe False (exiledFromStack . Object.source) (Game.lookupObject oid gs)
      (exiled, ceasing) = List.partition leavesByZoneChange (TurnRegisters.stack (GameState.turn gs))
  Monad.void (Event.changeZonesTogether Settle.none (fmap (\oid -> (oid, Zone.Exile)) exiled))
  Foldable.for_ ceasing (State.modify' . Game.cease)

-- CR 725.1b: whether an object of this source leaves the stack by a zone change
-- when an effect ends the turn, rather than ceasing to exist where it is. A
-- COPY, of a spell or of a card (CR 707.10a, 723.3c), is exiled with the cards,
-- and CR 704.5e removes it at the next check.
--
-- No wildcard: a new kind of stack object must answer here.
exiledFromStack :: Source.Source -> Bool
exiledFromStack source = case source of
  Source.OfCard _ -> True
  Source.OfToken _ -> True
  Source.OfSpellCopy _ -> True
  Source.OfCardCopy _ -> True
  Source.OfAbility _ -> False
  Source.OfTrigger _ -> False
  Source.OfInherentTrigger _ -> False
  -- Never on the stack (CR 701.42a, 731.2, 114.1).
  Source.OfMeld _ -> False
  Source.OfMerge _ -> False
  Source.OfEmblem _ -> False

-- CR 707.10: what a copy of this object's Source would be, and which of
-- CR 707.10's nouns the copy is, or Nothing when the object is neither a spell
-- nor an ability.
--
-- A copy of a SPELL gets a Source of its own (CR 112.1a), while a copy of an
-- ABILITY must keep the original's Source unchanged (CR 707.10b): that payload
-- is also the key Parun.Engine.Resolve.recordAbilityResolution files a
-- resolution under, so the copy counts as the same ability
-- (data/scenarios/copy/cr-707-10b-a-copied-activated-ability-keeps-its-source-and-the-copy-is-not.json).
--
-- A copy of a copy answers with the copy's own printing (CR 707.2).
copyOnStackOf :: Source.Source -> Maybe (Source.Source, StackObjectKind.StackObjectKind)
copyOnStackOf source = case source of
  Source.OfCard pid -> Just (Source.OfSpellCopy pid, StackObjectKind.Spell)
  Source.OfSpellCopy pid -> Just (Source.OfSpellCopy pid, StackObjectKind.Spell)
  -- CR 723.3c's copy is a spell once cast, so its copy is a copy of a SPELL
  -- (CR 723.3d; data/scenarios/preparation's "Twincast copies the cast Jump").
  Source.OfCardCopy pid -> Just (Source.OfSpellCopy pid, StackObjectKind.Spell)
  Source.OfAbility a -> Just (Source.OfAbility a, StackObjectKind.ActivatedAbility)
  Source.OfTrigger t -> Just (Source.OfTrigger t, StackObjectKind.TriggeredAbility)
  -- CR 726.2: a triggered ability all the same.
  Source.OfInherentTrigger t -> Just (Source.OfInherentTrigger t, StackObjectKind.TriggeredAbility)
  -- Never on the stack (CR 701.42a, 731.2, 111.1, 114.1).
  Source.OfMeld _ -> Nothing
  Source.OfMerge _ -> Nothing
  Source.OfToken _ -> Nothing
  Source.OfEmblem _ -> Nothing

-- CR 707.10e: ONE copy, every one of whose targets is the player or object the
-- effect names
-- (cr-707-10e-zevlor-copies-bolt-at-a-chosen-permanent-and-an-unasked-opponent).
-- Answers the empty list where the copy isn't created.
--
-- A ref naming none also answers the empty list. A ref naming several, which a
-- replacement effect makes of "that token", has `copier` choose one of those
-- that are legal targets. Each map comes paired with whether a player chose it
-- (BecameTarget.chosen): that choice, or a ref naming a loop member a player
-- picked (Scratch.choosingLoops).
--
-- TWO SEATS: the ref is the effect's text, read from `controller`, and rule
-- 707.10e's "legal target" is the copy's, judged from `copier`, its controller.
-- A REGRESSION FENCE: Ivy's copier is the effect's controller.
--
-- Judged off `unminted`, the board with the copy not yet created: a
-- characteristic the original has from a non-copiable effect (CR 707.2) is not
-- the copy's.
copyStatedTargets :: Resolution.Resolution -> PlayerId.PlayerId -> (GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)) -> ObjectRef.ObjectRef -> Game.Type.Game [(Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Bool)]
copyStatedTargets resolution copier unminted newRef = do
  gs <- State.get
  let (copy, board) = unminted gs
      picks = Slots.copyRetargets copier copy board (objectRefRecipients resolution gs newRef)
  chosen <- Game.chooseAmong (\decider who -> Prompt.ChooseCardFromAmong decider who (Resolution.resolving resolution)) copier (Maybe.mapMaybe (Recipient.objectOf . fst) picks)
  let picked = case newRef of
        ObjectRef.InSlot slot -> Set.member slot (Scratch.choosingLoops (GameState.scratch gs))
        _ -> False
  pure $ case picks of
    [(_, slots)] -> [(slots, picked)]
    _ ->
      take
        1
        (fmap (\(_, slots) -> (slots, True)) (filter (\(new, _) -> Recipient.objectOf new == chosen) picks))

-- The objects an Effect.CopyStackObject names: objectRefObjects' live answer,
-- plus CR 608.2h's last known information for the ABILITY'S OWN SOURCE where
-- the ref names it and it has left the stack (CR 702.40a, 113.7a).
--
-- The SOURCE alone is added here: every other object this opcode can name is a
-- target CR 608.2b re-checks, a slot objectRefObjects already answers once the
-- spell has left, or a sweep of what is on the stack NOW.
--
-- EachSpell needs no CR 112.1 narrowing: the effect's own source is never an
-- ability (CR 113.7).
copyStackSubjects :: Resolution.Resolution -> GameState.GameState -> ObjectRef.ObjectRef -> [ObjectId.ObjectId]
copyStackSubjects resolution gs ref =
  let live = Slots.objectRefObjects resolution gs ref
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      named filter_ =
        if Map.member (Resolution.source resolution) (Snapshots.stackArchive (GameState.snapshots gs)) && Maybe.maybe False (\view -> Filter.matches context view filter_) (Projection.viewWithLastKnownAnywhere gs (Resolution.source resolution))
          then [Resolution.source resolution]
          else []
      stated = case ref of
        ObjectRef.EachOnStack filter_ -> named filter_
        ObjectRef.EachSpell filter_ -> named filter_
        _ -> []
   in if Foldable.elem (Resolution.source resolution) live then live else stated <> live

-- CR 707.10d: the copies' targets, one map per candidate, in the order their
-- controller chose.
--
-- Less what the original targets, which is the printed "OTHER": every printing
-- that copies per candidate reads "for each other ..." (Scryfall o:"could
-- target", 2026-10-01). A printing without the "other" would refute this. A
-- cast trigger means the target its spell was cast with
-- (Binding.castSpellTargets), wherever the spell was redirected since
-- (docs/decisions/which-objects-a-cast-triggers-those-creatures-names.md); an
-- effect watching no cast means the target it has now.
--
-- CR 707.10d states no primary key for the order, so one Prompt.OrderForEach
-- covers the whole list rather than forEachOrder's APNAP groups.
--
-- THREE SEATS (data/scenarios/copy's Precursor Golem case). `controller` reads
-- the effect's own text. `copier` controls the copies (CR 707.10), so orders
-- them (Precursor Golem's ruling, 2011-01-01). And "could target" is the
-- ORIGINAL's, judged from ITS controller (CR 109.5; Ink-Treader Nephilim's
-- ruling).
copyForEachTargets :: Resolution.Resolution -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectRef.ObjectRef -> Game.Type.Game [Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)]
copyForEachTargets resolution copier original candidateRef = do
  live <- State.get
  let gs = Slots.lastKnownOriginal original live
      caster = fmap (\obj -> Maybe.fromMaybe (Projection.defaultControllerOf obj) (Projection.controllerOf original gs)) (Game.lookupObject original gs)
      bound = Slots.slotBindings (Resolution.resolving resolution) live
      targeted = Maybe.fromMaybe (Foldable.fold (Slots.targetsOnStack original gs)) (Map.lookup Binding.castSpellTargets (Binding.recipientsBySlot (Binding.targetsOf bound) bound))
      other candidate = not (Foldable.any (Recipient.sameReferent candidate) targeted)
      candidates = filter other (objectRefRecipients resolution live candidateRef)
      picks = foldMap (\seat -> Slots.copyRetargets seat original gs candidates) caster
  fmap (fmap snd) (askOrder (Resolution.resolving resolution) copier fst picks)

-- CR 707.10c: a target may be left unchanged even if it would be illegal, and a
-- changed one must be legal. CR 115.7d says the same of an original, which
-- Effect.ChooseNewTargets re-aims.
--
-- TWO SEATS (data/scenarios/target's Redirect scenarios): `chooser` is asked
-- and draws any CR 406.4 pile; `controller`, the object's own, is CR 109.5's
-- "you" that legality is judged from. A changed target must also lie in the
-- range of `chooser`, asked for an effect of `source` (CR 801.5a).
--
-- ONE prompt, not a "may" followed by a choice: leaving every target where it
-- is is an answer to the same question.
--
-- The OFFERED set per slot is the recipients legal NOW, unioned with what the
-- object already targets. The count is what the original announced or, where
-- `unannounced`, the count its text fixes. Not raised when no slot can be
-- answered any other way.
--
-- CR 601.2c: the offer is the UNION over what a sibling slot could take, so two
-- slots that exclude each other pass `wellFormed`, and only the joint check
-- judges them together. Asked on the DRAWN answer, the card CR 406.4 picked out
-- of a pile.
--
-- A malformed or illegal answer leaves the old targets standing (CR 734.1).
-- Never re-asked: a pure decider would loop on a stubborn answer.
chooseNewTargetsFor :: Bool -> ObjectId.ObjectId -> PlayerId.PlayerId -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
chooseNewTargetsFor unannounced source chooser controller copyId = do
  gs <- State.get
  Foldable.for_ (Game.lookupObject copyId gs) $ \copy -> do
    let slots = Slots.stackTargetSlots copy copyId gs
        -- TARGET slots only: the reserved slots are not CR 707.10c's to change.
        current = Slots.targetsOnStack copyId gs
        -- `unannounced`: the object became a copy of a card and so announced
        -- nothing (Transcantation's ruling). Each slot whose text fixes its
        -- count is offered that many, and leaving it empty is leaving it
        -- unchanged. Never for a copy CR 707.10 made, whose empty slot is a
        -- count its original announced.
        blank = if unannounced then Map.withoutKeys (Map.mapMaybe Target.fixedCount slots) (Map.keysSet current) else Map.empty
        -- Against the CURRENT board: a fresh choice, not CR 608.2b's re-check.
        --
        -- Seeded with the copy's own bindings, since CR 707.10c changes targets
        -- and nothing else. No test drives the seed: a bound reading the
        -- announced X stands without it, and it matters only to the other slot
        -- atoms (Shares Name Bound, IsBound, ZoneScope.InSlot).
        --
        -- The slots being re-chosen are dropped from it: a sibling read must
        -- not be answered off the target it is about to replace. The second
        -- pass below relates one re-chosen slot to another.
        seed = Map.withoutKeys (Object.bindings copy) (Map.keysSet slots)
        -- CR 113.7: the slots are judged against the ability's SOURCE, and a
        -- copied ability keeps its original's. A spell copy is its own source.
        -- (data/scenarios/target/cr-707-10c-a-lithoform-engine-copy-of-the-paladin-s-ability-aims-at-the-chosen-colour.json)
        aimer = Maybe.fromMaybe copyId (Game.abilitySourceOf copyId gs)
        -- A target the object already has keeps the tag it was chosen under, so
        -- one whose types have changed is offered once (CR 115.3;
        -- cr-707-10c-a-copy-offers-a-target-whose-types-changed-once-and-may-keep-it).
        asChosen slot = Set.map (\r -> Maybe.fromMaybe r (Foldable.find (Recipient.sameReferent r) (Map.findWithDefault Set.empty slot current)))
        fresh = Map.mapWithKey asChosen . Target.withoutItself copyId $ Target.legalSets (Slots.resolvingKind copyId gs) (Slots.resolvingAbilityName copyId gs) (Slots.resolvingRequirements copyId gs) (Just controller) False seed aimer slots gs
        -- CR 406.4: what this player may not name specifically is offered as
        -- its pile. The targets already CHOSEN are offered unchanged
        -- (CR 707.10c).
        piled slot n = Target.piledOffer (Just n) (Just chooser) gs (Target.inChooserRange source chooser gs (Map.findWithDefault Set.empty slot fresh))
        offer slot (n, recipients) = (n, Set.union recipients (piled slot n))
        asked = Map.mapWithKey offer (Map.union (fmap (\recipients -> (Natural.length recipients, recipients)) current) (fmap (\n -> (n, Set.empty)) blank))
        held = Map.union current (Set.empty <$ blank)
        settled slot = Set.isSubsetOf (piled slot (maybe 0 fst (Map.lookup slot asked)))
        -- CR 115.7e / 115.7f: a current target legal now may take another's
        -- place, so its part can move even when the set does not change (Goblin
        -- Flectomancer's ruling of 2006-02-01). reaimDivisions asks.
        movable = Map.intersectionWith Set.intersection current fresh
        unasked = Foldable.and (Map.elems (Map.mapWithKey settled held))
    Monad.unless (unasked && not (Foldable.any (divisionMoves (Object.bindings copy) movable) (Map.keys current))) $ do
      answer <- if unasked then pure held else Game.choose (Prompt.ChooseTargets (PlayerEffect.targetDecider chooser gs) chooser copyId asked)
      let admits slot (n, offered) picked = picked == Map.findWithDefault Set.empty slot current || (Natural.length picked == n && Set.isSubsetOf picked offered)
          wellFormed =
            Map.keysSet answer == Map.keysSet asked
              && Foldable.and (Map.elems (Map.intersectionWith id (Map.mapWithKey admits asked) answer))
      Monad.when wellFormed $ do
        -- CR 406.4's draw, run on the ANSWER: a pile the player named becomes
        -- the card randomness picked out of it before any target is recorded.
        -- Implementation-defined: the card it picked is shown to nobody. CR
        -- 406.4 orders a reveal only for casting and activating.
        drawn <- traverse (fmap fst . Target.drawFromPiles (Just chooser)) answer
        -- CR 707.10c: asked of the DRAWN answer, since CR 406.4 draws from the
        -- whole pile and can name a card this slot refuses. An unchanged target
        -- is admitted whatever it is. (Parun.ExileSpec's "a copy whose
        -- re-choice draws a card it refuses")
        --
        -- CR 115.7d: the joint check refuses only what was NOT already refused
        -- under the object's current targets (data/scenarios/target's Bioshift
        -- scenarios).
        let stands slot picked = Set.isSubsetOf picked (Set.union (Map.findWithDefault Set.empty slot current) (Map.findWithDefault Set.empty slot fresh))
            already = Target.jointlyIllegal (Slots.resolvingKind copyId gs) (Slots.resolvingAbilityName copyId gs) (Slots.resolvingRequirements copyId gs) (Just controller) seed aimer slots current gs
            caused slot refused = not (Set.isSubsetOf refused (Map.findWithDefault Set.empty slot already))
            coherent = not (Foldable.or (Map.mapWithKey caused (Target.jointlyIllegal (Slots.resolvingKind copyId gs) (Slots.resolvingAbilityName copyId gs) (Slots.resolvingRequirements copyId gs) (Just controller) seed aimer slots drawn gs)))
        Monad.when (Foldable.and (Map.elems (Map.mapWithKey stands drawn)) && coherent) $ do
          rebound <- reaimDivisions chooser copyId movable (Object.bindings copy) (Map.filter (not . Set.null) drawn)
          Foldable.for_ rebound $ \bindings -> do
            let write o = o {Object.bindings = Map.union bindings (Object.bindings o)}
            State.modify' (\g -> g {GameState.objects = Map.adjust write copyId (GameState.objects g)})

-- Over each named spell or ability still on the stack, `reaim` is given the
-- object's own controller, whom legality is judged from; whom it asks is the
-- caller's. `picked` is retargetOne's. Answers what each re-aim did.
retargetEach :: (PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game a) -> Bool -> Resolution.Resolution -> ObjectRef.ObjectRef -> Game.Type.Game [a]
retargetEach reaim picked resolution ref = do
  gs <- State.get
  Maybe.catMaybes <$> traverse (retargetOne reaim picked (Resolution.source resolution)) (Slots.objectRefObjects resolution gs ref)

-- One spell or ability still on the stack re-aimed by `source`'s effect.
-- `picked` is whether a player picks the new targets (BecameTarget.chosen), not
-- a draw at random or the effect naming them.
retargetOne :: (PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game a) -> Bool -> ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game (Maybe a)
retargetOne reaim picked source oid = do
  g <- State.get
  fmap Monad.join . Traversable.for (Foldable.find ((== Zone.Stack) . Object.zone) (Game.lookupObject oid g)) $ \obj ->
    Traversable.for (copyOnStackOf (Object.source obj)) $ \(_, kind) -> do
      let aimer = Maybe.fromMaybe (Projection.defaultControllerOf obj) (Projection.controllerOf oid g)
          before = Slots.targetsOnStack oid g
      answer <- reaim aimer oid
      -- A recipient CR 115.7 newly chose becomes a target of the object, so
      -- CR 702.21a's ward fires on it. Only what CHANGED, per slot
      -- (docs/decisions/which-targets-trigger-psychic-battle.md), compared by
      -- object since a kept target's types may have changed
      -- (cr-115-7e-a-target-kept-among-new-ones-is-not-targeted-anew-though-its-types-changed).
      -- Stamped with `source`, the change's own, not the object's.
      -- (data/scenarios/psychic-battle's Grip of Chaos case)
      after <- State.get
      let changed = Map.differenceWith (\new old -> let fresh = Recipient.withoutReferents new old in if Set.null fresh then Nothing else Just fresh) (Slots.targetsOnStack oid after) before
      Monad.unless (Map.null changed) (Event.becameTarget after oid kind aimer (Just source) picked changed)
      pure answer

-- CR 115.7a: each target may be changed only to another legal one, and if they
-- cannot all be, none is. `chooser` is asked; `controller`, the object's own,
-- is who legality is judged from.
--
-- A one-target slot's OFFER is the recipients legal now less its target. A slot
-- of more offers every legal recipient, its own targets included: CR 115.7e
-- judges only the final set, and any such set has an assignment moving every
-- target (Goblin Flectomancer's ruling of 2006-02-01; data/scenarios/target's
-- "Goblin Flectomancer moves Frost Breath's"). A slot offering fewer than its
-- count leaves every target unchanged, unasked. Not raised when every slot's
-- offer is exactly its count.
--
-- An answer outside the offer, a CR 406.4 draw landing on a refused or current
-- target, or a final set CR 601.2c's joint check refuses leaves every target
-- unchanged (Parun.ExileSpec's "a change of target that draws a card").
--
-- `named` narrows every new target, under any count, to the recipients it
-- admits.
--
-- AtRandom under Every draws each slot's targets among every recipient legal in
-- it now, the current ones included, and asks no one (Grip of Chaos's rulings
-- of 2004-10-04). A slot offering fewer than its count keeps its targets while
-- the others are redrawn (Chef's Kiss's rulings of 2021-06-18). A draw that
-- makes the final set jointly illegal leaves every target unchanged; no test
-- drives that. Answers whether any target was so drawn.
-- (data/scenarios/grip-of-chaos, data/scenarios/chefs-kiss)
--
-- Unprinted: AtRandom under One or EveryAlike; Parun.EffectLintSpec's "no card
-- changes one target, or every target alike, at random" keeps both out of card
-- data.
changeTargetsFor :: ChangeCount.ChangeCount -> (Recipient.Recipient -> Bool) -> CardSelection.CardSelection -> ObjectId.ObjectId -> PlayerId.PlayerId -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game Bool
changeTargetsFor count named selection source chooser controller oid = do
  gs <- State.get
  fmap (Maybe.fromMaybe False) . Traversable.for (Game.lookupObject oid gs) $ \obj -> do
    let slots = Slots.stackTargetSlots obj oid gs
        current = Map.filter (not . Set.null) (Slots.targetsOnStack oid gs)
        seed = Map.withoutKeys (Object.bindings obj) (Map.keysSet slots)
        aimer = Maybe.fromMaybe oid (Game.abilitySourceOf oid gs)
        fresh = Target.withoutItself oid (Target.legalSets (Slots.resolvingKind oid gs) (Slots.resolvingAbilityName oid gs) (Slots.resolvingRequirements oid gs) (Just controller) False seed aimer slots gs)
        another old recipients = Recipient.withoutReferents recipients old
        refused = Target.jointlyIllegal (Slots.resolvingKind oid gs) (Slots.resolvingAbilityName oid gs) (Slots.resolvingRequirements oid gs) (Just controller) seed aimer slots
        already = refused current gs
        swapsIn slot olds = Set.filter named (Target.inChooserRange source chooser gs (another olds (Map.findWithDefault Set.empty slot fresh)))
        causes picked = Foldable.or (Map.mapWithKey (\slot r -> not (Set.isSubsetOf r (Map.findWithDefault Set.empty slot already))) (refused picked gs))
        rebind divide picked = do
          rebound <- divide (Object.bindings obj) picked
          Foldable.for_ rebound $ \bindings -> do
            let write o = o {Object.bindings = Map.union bindings (Object.bindings o)}
            State.modify' (\g -> g {GameState.objects = Map.adjust write oid (GameState.objects g)})
    case count of
      -- CR 115.7b: each OPTION is the current targets with one of them swapped
      -- for a recipient `named` admits, legal now in that slot and not already
      -- among its targets. Which target is the chooser's (Mizzium Meddler's
      -- ruling, 2015-06-22). None means nothing changes (CR 115.7a;
      -- spellskite-change-is-not-dodged-by-answering-the-targets-unchanged).
      --
      -- CR 115.7d / 115.7e: the joint check refuses only what the current set
      -- did not already refuse.
      --
      -- One option is taken unasked, the "may" being the clause's (CR 603.5).
      -- The change is mandatory once reached, so an answer that is not an
      -- option, "unchanged" included, takes the first.
      ChangeCount.One -> fmap (const False) $ do
        let options =
              Set.toList . Set.fromList $
                do
                  (slot, olds) <- Map.toList current
                  new <- Set.toList (swapsIn slot olds)
                  old <- Set.toList olds
                  let picked = Map.insert slot (Set.insert new (Set.delete old olds)) current
                  Monad.guard (not (causes picked))
                  pure picked
            asked = Map.mapWithKey (\slot olds -> (Natural.length olds, Set.union olds (swapsIn slot olds))) current
        case options of
          [] -> pure ()
          [only] -> rebind (reaimDivisions chooser oid Map.empty) only
          first : _ -> do
            answer <- Game.choose (Prompt.ChooseTargets (PlayerEffect.targetDecider chooser gs) chooser oid asked)
            rebind (reaimDivisions chooser oid Map.empty) (if Foldable.elem answer options then answer else first)
      -- docs/decisions/whether-changing-the-target-keeps-one-target.md: each
      -- OPTION moves every slot to one recipient legal in all of them, matched
      -- by referent since two slots can tag it differently, with CR 115.7e's
      -- final set legal. So one slot is asked for them all. An answer that is
      -- no option takes the first: the change is mandatory (Torchling's ruling
      -- of 2007-02-01). No test drives the count comparison: a spell targeting
      -- only one thing holds one target per slot. (data/scenarios/target's
      -- Torchling case)
      ChangeCount.EveryAlike -> fmap (const False) . Foldable.for_ (Map.lookupMin (Map.mapWithKey swapsIn current)) $ \(asked, offered) -> do
        let options = Map.mapMaybe alike (Map.fromSet id offered)
            alike new = do
              picked <- traverse (fmap Set.singleton . Foldable.find (Recipient.sameReferent new)) (Map.mapWithKey swapsIn current)
              Monad.guard (fmap Set.size picked == fmap Set.size current && Foldable.all Set.null (refused picked gs))
              pure picked
        case Map.elems options of
          [] -> pure ()
          [only] -> rebind (changeDivisions chooser oid) only
          first : _ -> do
            answer <- Game.choose (Prompt.ChooseTargets (PlayerEffect.targetDecider chooser gs) chooser oid (Map.singleton asked (1, Map.keysSet options)))
            let chosen = do
                  new <- Set.lookupMin =<< Map.lookup asked answer
                  Map.lookup new options
            rebind (changeDivisions chooser oid) (Maybe.fromMaybe first chosen)
      ChangeCount.Every | selection == CardSelection.AtRandom -> do
        let offer slot old = (Natural.length old, Set.toAscList (Target.inChooserRange source chooser gs (Set.filter named (Map.findWithDefault Set.empty slot fresh))))
            asked = Map.filter (\(n, offered) -> Natural.length offered >= n) (Map.mapWithKey offer current)
        drawn <- traverse (\(n, offered) -> fmap Set.fromList (Game.drawDistinct Prompt.RandomTarget n offered)) asked
        -- A slot redrawn onto its own targets is left out: changeDivisions
        -- refuses one, and with it every other slot. No test drives this.
        let moved = Map.filterWithKey (\slot new -> fmap (Set.map Recipient.referent) (Map.lookup slot current) /= Just (Set.map Recipient.referent new)) drawn
        Monad.unless (causes (Map.union moved current)) (rebind (changeDivisions chooser oid) moved)
        pure (not (Foldable.all Set.null drawn))
      ChangeCount.Every -> fmap (const False) $ do
        let -- CR 406.4's draws capped at the slot's count, chooseNewTargetsFor's
            -- cap. A REGRESSION FENCE: no test drives a pile through this road.
            offer slot old = (Natural.length old, Target.piledOffer (Just (Natural.length old)) (Just chooser) gs (Target.inChooserRange source chooser gs (Set.filter named (candidates old (Map.findWithDefault Set.empty slot fresh)))))
            candidates old = if Set.size old > 1 then id else another old
            asked = Map.mapWithKey offer current
            enough (n, offered) = Natural.length offered >= n
            settled (n, offered) = Natural.length offered == n
        Monad.when (not (Map.null asked) && Foldable.all enough asked) $ do
          answer <-
            if Foldable.all settled asked
              then pure (fmap snd asked)
              else Game.choose (Prompt.ChooseTargets (PlayerEffect.targetDecider chooser gs) chooser oid asked)
          let admits (n, offered) picked = Natural.length picked == n && Set.isSubsetOf picked offered
              wellFormed =
                Map.keysSet answer == Map.keysSet asked
                  && Foldable.and (Map.elems (Map.intersectionWith admits asked answer))
          Monad.when wellFormed $ do
            -- Implementation-defined: the card CR 406.4's draw picked is shown
            -- to nobody. The rule orders a reveal only for casting and activating.
            drawn <- traverse (fmap fst . Target.drawFromPiles (Just chooser)) answer
            let stands slot picked =
                  Set.isSubsetOf picked (Map.findWithDefault Set.empty slot fresh)
                    && Foldable.all named picked
                    && candidates (Map.findWithDefault Set.empty slot current) picked == picked
                coherent = Foldable.all Set.null (Target.jointlyIllegal (Slots.resolvingKind oid gs) (Slots.resolvingAbilityName oid gs) (Slots.resolvingRequirements oid gs) (Just controller) seed aimer slots drawn gs)
            Monad.when (Foldable.and (Map.elems (Map.mapWithKey stands drawn)) && coherent) (rebind (changeDivisions chooser oid) drawn)

-- CR 115.7f: each re-aimed slot's new binding. A target left standing keeps its
-- part; the parts of the replaced targets go to the new ones, as the chooser
-- hands them out where they differ (Goblin Flectomancer's ruling of 2006-02-01,
-- Lutri's of 2020-04-17). A `movable` target still in the final set (CR 115.7e)
-- has its part handed out and is handed one. An answer that does not hand out
-- exactly those parts reverses the whole re-aim. (data/scenarios/divide's
-- "Forked Lightning's parts" case)
reaimDivisions :: PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game (Maybe (Map.Map SlotName.SlotName Binding.Type.Binding))
reaimDivisions chooser oid movable bindings picked =
  fmap sequenceA . flip Map.traverseWithKey picked $ \slot new ->
    case Binding.Type.division =<< Map.lookup slot bindings of
      Nothing -> pure (Just (Binding.toRecipients new))
      Just division -> do
        let kept = Map.withoutKeys (Map.restrictKeys division new) (Map.findWithDefault Set.empty slot movable)
            dividedAs parts = Just ((Binding.toRecipients new) {Binding.Type.division = Just (Map.union kept parts)})
        case (NonEmpty.nonEmpty (List.sort (Map.elems (Map.withoutKeys division (Map.keysSet kept)))), NonEmpty.nonEmpty (Set.toList (Set.difference new (Map.keysSet kept)))) of
          (Just parts, Just added)
            | Foldable.any (/= NonEmpty.head parts) parts -> do
                gs <- State.get
                let dividing = Dividing.Parts parts
                answer <- Game.choose (Prompt.ChooseDivision (Decide.deciderFor chooser gs) chooser oid dividing added)
                pure (if Target.divides dividing added answer then dividedAs answer else Nothing)
            | otherwise -> pure (dividedAs (Map.fromList (fmap (\r -> (r, NonEmpty.head parts)) (NonEmpty.toList added))))
          _ -> pure (dividedAs Map.empty)

-- CR 115.7a / 115.7f: each re-aimed slot's new binding under a change of all
-- its targets. Every target moves to a different one and takes its part along,
-- so the new division is the old parts carried by a bijection from the old
-- targets to the new that fixes none (Goblin Flectomancer's ruling of
-- 2006-02-01).
--
-- Which part each new target CAN take is read off directly: the part of any old
-- target other than itself, unless the two left over would then be one target
-- fixed in place. Where every new target can take just one, the division is
-- forced and taken unasked; otherwise an answer no such bijection carries
-- leaves every target unchanged. Within one part's size the bijection is free,
-- so an answer is carried unless some size is held by one old target and handed
-- to that same target alone.
-- (data/scenarios/divide/goblin-flectomancer-hands-forked-lightning-s-first-part-to-its-second-target)
changeDivisions :: PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game (Maybe (Map.Map SlotName.SlotName Binding.Type.Binding))
changeDivisions chooser oid bindings picked =
  fmap sequenceA . flip Map.traverseWithKey picked $ \slot new ->
    case Binding.Type.division =<< Map.lookup slot bindings of
      Nothing -> pure (Just (Binding.toRecipients new))
      Just division -> do
        let olds = Map.toList division
            news = Set.toList new
            dividedAs parts = Just ((Binding.toRecipients new) {Binding.Type.division = Just parts})
            leftOver x y = case (filter (/= x) (fmap fst olds), filter (/= y) news) of
              ([o], [m]) -> Recipient.sameReferent o m
              _ -> False
            canTake y =
              Set.fromList
                (fmap snd (filter (\(x, _) -> not (Recipient.sameReferent x y) && not (leftOver x y)) olds))
            single s = case Set.toList s of
              [part] -> Just part
              _ -> Nothing
            lone answer part = case (Map.keys (Map.filter (== part) division), Map.keys (Map.filter (== part) answer)) of
              ([x], [y]) -> Recipient.sameReferent x y
              _ -> False
            carried answer = not (Foldable.any (lone answer) (Map.elems division))
        case (Foldable.length olds == Foldable.length news, traverse (single . canTake) news) of
          (False, _) -> pure Nothing
          (True, Just forced) -> pure (dividedAs (Map.fromList (zip news forced)))
          (True, Nothing) -> case (NonEmpty.nonEmpty (List.sort (Map.elems division)), NonEmpty.nonEmpty news) of
            (Just parts, Just added) | not (Foldable.any (Set.null . canTake) news) -> do
              gs <- State.get
              let dividing = Dividing.Parts parts
              answer <- Game.choose (Prompt.ChooseDivision (Decide.deciderFor chooser gs) chooser oid dividing added)
              pure (if Target.divides dividing added answer && carried answer then dividedAs answer else Nothing)
            _ -> pure Nothing

-- Whether CR 115.7e lets `slot`'s parts change hands among the targets it
-- already holds: two `movable` targets with different parts.
divisionMoves :: Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Bool
divisionMoves bindings movable slot =
  maybe False ((> 1) . Set.size . Set.fromList . Map.elems . flip Map.restrictKeys (Map.findWithDefault Set.empty slot movable)) (Binding.Type.division =<< Map.lookup slot bindings)

-- CR 707.2: a spell on the stack that becomes a copy acquires the original's
-- choices, replacing its own, and has none when the original is not on the
-- stack (Transcantation's ruling), where it is Object.unannounced. The object
-- stays, so the decisions are named: every binding but the reserved ones that
-- are the subject's own, and the cast records CR 707.2 lists.
-- (data/scenarios/copy's "a spell that becomes a copy of a Bolt")
acquireChoices :: Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Acquisition.Acquisition -> Maybe Object.Object -> Object.Object -> Object.Object
acquireChoices copiedSpell acquisition mOriginal subject =
  let own = Set.fromList [Binding.you, Binding.triggerSource, Binding.copySource, Binding.ownCopySource, Binding.turnedCopySource, Binding.upMergeSource, Binding.shownMergeSource, Binding.beneathShape]
      -- CR 700.2: a spell that is not modal has no mode to choose, so the copy
      -- of one from off the stack still resolves its text.
      forced = Modal.forcedSelection (Set.fromList (fmap ModeIndex.MkModeIndex (take (Seq.length (Modal.Type.modes copiedSpell)) [0 ..]))) (Modal.Type.selection copiedSpell)
      decisions = maybe (maybe Map.empty (Binding.fromChoices Map.empty Nothing) forced) (\o -> Map.withoutKeys (Object.bindings o) own) mOriginal
   in subject
        { Object.bindings = Map.union (Map.restrictKeys (Object.bindings subject) own) decisions,
          Object.announcedX = mOriginal >>= Object.announcedX,
          Object.paidCosts = maybe Map.empty Object.paidCosts mOriginal,
          Object.chosen =
            (Object.chosen subject)
              { -- The opponents its gift costs were promised to, the paid costs' own
                -- record (CR 702.174a), noted for the abilities the subject now
                -- has (`acquisition`, CR 607.5).
                ObjectChoices.players = maybe Map.empty (\o -> Map.filter (not . Map.null) (Map.singleton acquisition (Map.findWithDefault Map.empty (Object.acquisition o) (ObjectChoices.players (Object.chosen o))))) mOriginal,
                -- The type a Behold cost chose, likewise (data/scenarios/cost's
                -- "acquires the chosen type").
                ObjectChoices.subtype = maybe Map.empty (\o -> maybe Map.empty (Map.singleton acquisition) (Map.lookup (Object.acquisition o) (ObjectChoices.subtype (Object.chosen o)))) mOriginal,
                -- The number a cost chose (CostComponent.ChooseQuality),
                -- likewise (data/scenarios/cost's "acquires the chosen
                -- number").
                ObjectChoices.number = maybe Map.empty (\o -> maybe Map.empty (Map.singleton acquisition) (Map.lookup (Object.acquisition o) (ObjectChoices.number (Object.chosen o)))) mOriginal
              },
          Object.boughtBack = Foldable.any Object.boughtBack mOriginal,
          -- CR 601.2b: the cards spliced onto the original, whose targets came
          -- over with the bindings. With no original on the stack the subject's
          -- own splice stands, a text change made to it (CR 702.47c;
          -- data/scenarios/cast's "acquires the spliced text").
          Object.spliced = maybe (Object.spliced subject) Object.spliced mOriginal,
          Object.unannounced = Maybe.isNothing mOriginal,
          Object.castUsing = mOriginal >>= Object.castUsing,
          Object.castInstance = mOriginal >>= Object.castInstance
        }

-- CR 702.34a / 702.127a / 702.133a / 702.180a: the exile-as-it-leaves-the-stack
-- ability is the SPELL's own, conditioned on its cast record, so a spell that
-- became a copy (CR 707.2) answers with the copied keywords and the acquired
-- record, not the ones armed at cast. Aftermath asks where the spell was cast
-- from, the subject's own history. (data/scenarios/copy's "a flashed-back spell
-- that becomes a copy")
--
-- Unprinted: a spell printing jump-start and cast using it at another keyword's
-- cost, whose record names that keyword alone (CandidateCost.permittedBy).
rearmStackExile :: ObjectId.ObjectId -> PC.ProjectedCharacteristics -> Object.Object -> GameState.GameState -> GameState.GameState
rearmStackExile subject copied obj gs =
  let armed r = ActiveReplacement.source r == subject && ActiveReplacement.effect r == Keyword.castFromGraveyardExile
      keywords = Map.keysSet (PC.keywords copied)
      eligible = if Object.castFrom obj == Just (CastOrigin.FromZone Zone.Graveyard) then keywords else Set.delete Keyword.Type.Aftermath keywords
   in Cast.installCastFromGraveyard (Projection.defaultControllerOf obj) eligible (Object.castUsing obj) subject gs {GameState.stored = (GameState.stored gs) {StoredEffects.replacements = filter (not . armed) (StoredEffects.replacements (GameState.stored gs))}}

-- CR 702.128b: the marks a token has from being created by this resolving
-- object, read off the keyword that minted it (ActivatedAbility.keyword).
resolvingMarks :: ObjectId.ObjectId -> GameState.GameState -> Set.Set Designation.Designation
resolvingMarks resolving gs = case thisAbilitySource resolving gs of
  Just (Source.OfAbility minted) -> foldMap Keyword.createdMarks (ActivatedAbility.keyword (ActivatedAbilitySource.ability minted))
  _ -> Set.empty

-- CR 400.7: the keyword that minted this resolving ability, activated or
-- triggered, for Object.enteredUsing.
resolvingKeyword :: ObjectId.ObjectId -> GameState.GameState -> Maybe Keyword.Type.Keyword
resolvingKeyword resolving gs = case thisAbilitySource resolving gs of
  Just (Source.OfAbility minted) -> ActivatedAbility.keyword (ActivatedAbilitySource.ability minted)
  Just (Source.OfTrigger minted) -> TriggeredAbility.keyword (TriggeredAbilitySource.ability minted)
  _ -> Nothing

-- What CR 707.9a's "this ability" points at: the RESOLVING object's own source,
-- since CR 602.2a and 603.3 put the ability's text on the stack object.
thisAbilitySource :: ObjectId.ObjectId -> GameState.GameState -> Maybe Source.Source
thisAbilitySource resolving gs = fmap Object.source (Game.lookupObject resolving gs)

-- CR 113.2c / 707.9a: `armed`, a delayed ability `resolving` creates, with
-- "this ability" in its copy exceptions settled as the ability that creates it:
-- the printed paragraph is one ability, and the delayed one is no ability of
-- the object. The settled ability's arms carry their text, since the copy's own
-- declarations no longer hold the names
-- (a-clone-of-aurora-shifter-s-copy-pays-and-copies-too). A spell's delayed
-- ability is left as it is.
--
-- An activated armer is a regression fence: Aurora Shifter is the one printing
-- whose delayed ability says "this ability" of a copy (MTGJSON 2026-12-24).
settlingThisAbility :: ObjectId.ObjectId -> GameState.GameState -> TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
settlingThisAbility resolving gs armed =
  let carried source = case source of
        Source.OfTrigger t ->
          let ability = TriggeredAbilitySource.ability t
           in Source.OfTrigger t {TriggeredAbilitySource.ability = ability {TriggeredAbility.modal = modalCarryingDelayed (TriggeredAbility.name ability) (TriggeredAbilitySource.delayed t) (TriggeredAbility.modal ability)}}
        Source.OfAbility a ->
          let ability = ActivatedAbilitySource.ability a
           in Source.OfAbility a {ActivatedAbilitySource.ability = ability {ActivatedAbility.modal = modalCarryingDelayed (ActivatedAbility.name ability) (ActivatedAbilitySource.delayed a) (ActivatedAbility.modal ability)}}
        _ -> source
      settledException exception = case exception of
        CopyException.GainThisAbility -> maybe exception CopyException.GainAbility (thisAbilitySource resolving gs >>= Projection.thisAbility . carried)
        _ -> exception
      settled = Identity.runIdentity . Children.effectChildren Children.effectLeaves {Children.onEffect = Identity.Identity . settled, Children.onCopyException = const (Identity.Identity . settledException)}
   in armed {TriggeredAbility.modal = Identity.runIdentity (Children.modalChildren Children.modalLeaves {Children.modalEffect = Identity.Identity . settled} (TriggeredAbility.modal armed))}

-- The name a conjure's candidate is offered under and its answer matched back
-- against: the FRONT face's (CR 712.6a).
conjuredName :: Card.Type.Card -> CardName.CardName
conjuredName card = Face.name (NonEmpty.head (Card.Type.faces card))

-- CR 107.2: does this clause tell its players to sacrifice no permanents at
-- all, a number they can always manage? One naming no player asks nobody, and is
-- not done.
asksForNone :: Resolution.Resolution -> GameState.GameState -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
asksForNone resolution gs clause =
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      none effect = case effect of
        Effect.PlayerSacrifices edict ->
          let victims = playersWho viewOf context gs (PlayerSacrifices.who edict) (Slots.playerRefPlayers resolution gs (PlayerSacrifices.players edict))
              asked victim = evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) victim (PlayerSacrifices.quantity edict)
           in not (Foldable.null victims) && Foldable.all (Foldable.any (<= 0) . asked) victims
        _ -> False
   in not (Foldable.null (Clause.effects clause)) && Foldable.all none (Clause.effects clause)

-- CR 608.2d: can this clause's instructions not be carried out AT ALL on this
-- board, so that it is no option to offer?
--
-- ALL its effects and not any: an option some of whose instructions can happen
-- is still an option (CR 609.3), save for offersForbiddenAct's. A draw that
-- only FOLLOWS the choice is no part of the option, and is written as a later
-- clause.
--
-- An instruction acting only on what an EARLIER instruction of the same clause
-- binds is left out of that test, its fate being its definer's
-- (data/scenarios/mass-effect's "Carth the Lion's reveal is not offered"). A
-- PlayerRef naming no slot ("you") leaves the instruction dependent
-- (Parun.MassEffectSpec's "a GainControl to you of a slot"); one naming a slot
-- is a read of its own, so the instruction is weighed.
--
-- Nor does a choice of whom or what the rest acts on keep the clause possible
-- when nothing else in it is
-- (data/scenarios/vislor-turlough-killed-in-response-asks-for-no-opponent.json).
-- Not where the rest acts on objects the choice names, which can't be judged
-- before it is made.
--
-- An EMPTY clause is not impossible, for the reason clauseIsInert gives.
clauseIsImpossible :: Feasibility.Feasibility -> Resolution.Resolution -> GameState.GameState -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
clauseIsImpossible = clauseIsImpossibleBarring (const False)

-- clauseIsImpossible for one seat a choice is put to, read with that seat alone
-- bound at `asSlot`: Binding.mayPlayers for a "may"'s accepter,
-- Binding.facingPlayers for an either-or's chooser. Where the seat has left the
-- game, whoever answers for it (CR 800.4g) can't choose what only it could do
-- (cr-608-2d-a-dead-defending-player-s-own-draw-is-offered-to-nobody).
--
-- Not a tap, which falls to the controller
-- (docs/decisions/whether-another-player-may-choose-a-departed-players-tap.md).
clauseIsImpossibleFor :: SlotName.SlotName -> PlayerId.PlayerId -> Feasibility.Feasibility -> Resolution.Resolution -> GameState.GameState -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
clauseIsImpossibleFor asSlot seat asked resolution gs =
  let accepting = resolution {Resolution.legal = Map.insert asSlot (Set.singleton (Recipient.ToPlayer seat)) (Resolution.legal resolution)}
      departed pid = Foldable.notElem pid (Game.stillPlaying gs)
      doers effect = case effect of
        Effect.Tap _ -> []
        _ -> Slots.effectPlayerRefs effect
      gone ref = case decidersOf accepting gs ref of
        [] -> False
        named -> Foldable.all departed named
      barred effect = departed seat && Foldable.any gone (doers effect)
   in clauseIsImpossibleBarring barred asked accepting gs

-- clauseIsImpossible, with the instructions `barred` admits impossible as well.
clauseIsImpossibleBarring :: (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool) -> Feasibility.Feasibility -> Resolution.Resolution -> GameState.GameState -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
clauseIsImpossibleBarring barred asked resolution gs clause =
  let effects = Foldable.toList (Clause.effects clause)
      definedBefore = List.scanl (\defined effect -> Set.union defined (Slots.boundSlots effect)) Set.empty effects
      readsOnly defined ref = case ref of
        ObjectRef.InSlot slot -> Set.member slot defined
        ObjectRef.FromAnywhere (FromAnywhere.MkFromAnywhere slot among _) -> Foldable.all (\x -> Set.member x defined) (slot : Foldable.toList among)
        ObjectRef.AllOf refs -> Foldable.all (readsOnly defined) refs
        _ -> False
      -- Effect.Designate names its object by a bare slot, which is no
      -- ObjectRef.
      actedOn effect = case effect of
        Effect.Designate (Designate.MkDesignate _ slot _) -> [ObjectRef.InSlot slot]
        _ -> Slots.effectObjectRefs effect
      dependent defined effect =
        let refs = actedOn effect
         in not (Foldable.null refs) && Foldable.all (Map.null . Slots.playerRefSlots) (Slots.effectPlayerRefs effect) && Foldable.all (readsOnly defined) refs
      weighed = zip definedBefore effects
      noneCanHappen = Foldable.all ((\effect -> barred effect || effectIsImpossible asked resolution gs effect) . snd) :: [(Set.Set SlotName.SlotName, Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))] -> Bool
      independent = filter (\(defined, effect) -> not (dependent defined effect)) weighed
      acting = filter (not . onlyChooses . snd) weighed
      -- An attach reads its slots bare too. Not AttachTarget's, whose arm
      -- answers False for an unfilled slot.
      actsOnSlots effect = case effect of
        Effect.Attach {} -> [Slots.slotsOf effect]
        Effect.AttachAsThoughCreature {} -> [Slots.slotsOf effect]
        Effect.AttachBound {} -> [Slots.slotsOf effect]
        Effect.AttachAll {} -> [Slots.slotsOf effect]
        _ -> fmap Slots.objectRefSlots (actedOn effect)
      actsOnChosen defined = Foldable.any (Foldable.any (\slot -> Set.member slot defined) . Map.keys) . actsOnSlots
   in Foldable.any (offersForbiddenAct resolution gs) effects
        || (not (Foldable.null independent) && noneCanHappen independent)
        || (not (Foldable.null acting) && not (Foldable.any (uncurry actsOnChosen) acting) && noneCanHappen acting)

-- CR 608.2d: does this instruction only choose a player or permanents for its
-- siblings to act on?
onlyChooses :: Effect.Effect card ability -> Bool
onlyChooses effect = case effect of
  Effect.ChoosePlayer {} -> True
  Effect.ChoosePermanents {} -> True
  _ -> False

-- Is this an instruction whose impossibility withholds its whole option,
-- whatever else the option holds? Asked of a dependent instruction too, the
-- answer turning on the players alone.
--
-- - A draw by players who can't draw (CR 121.3, 121.3a):
--   data/scenarios/cant-draw/cr-121-3-a-player-who-can-t-draw-is-not-offered-a-discard-and-draw.json.
-- - A search of libraries that can't be searched (Leonin Arbiter's ruling of
--   2011-01-01):
--   data/scenarios/corpse-connoisseur-under-leonin-arbiter-is-not-offered-its-search.json.
-- - A discard that can't be made (Tamiyo, Collector of Tales' ruling of
--   2019-05-03):
--   data/scenarios/cr-608-2d-tamiyo-collector-of-tales-is-not-offered-an-opponents-raphaels-technique.json.
-- - A loop offers what its body does, once per member:
--   data/scenarios/clarion-ultimatum-under-leonin-arbiter-is-not-offered-its-search.json.
-- - A life exchange that can't happen (CR 119.7-8):
--   data/scenarios/mister-negative-barred-exchange-draws-nothing.json.
offersForbiddenAct :: Resolution.Resolution -> GameState.GameState -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
offersForbiddenAct resolution gs effect =
  let forbidden = effectIsImpossible Feasibility.AsOption resolution gs effect
   in case effect of
        Effect.Draw {} -> forbidden
        Effect.Search {} -> forbidden
        Effect.Discard {} -> forbidden
        Effect.ExchangeLifeTotals {} -> forbidden
        Effect.ForEach loop -> Foldable.any (offersForbiddenAct resolution gs) (Children.loopBodies loop)
        _ -> False

-- clauseIsImpossible's per-opcode half.
--
-- Impossible means the instruction NAMES its subjects and not one of them can
-- undergo it. An instruction naming NOBODY is not impossible, unless what names
-- nobody is a slot already bound (`emptied`): an empty sweep is vacuously
-- carried out (CR 609.3), and a slot a sibling effect of the same clause will
-- define must not read as impossible while it is still unbound. Two exceptions:
-- a copy of an earlier clause's slot naming nothing, and an Attach, AttachBound
-- or AttachAll with no mover or no destination
-- (cr-608-2d-ajani-s-chosen-offers-no-attach-for-a-cat-hallowed-moonlight-exiled).
-- Nor is drawing from an empty library impossible (CR 121.3), nor a library
-- search that would find nothing (CR 701.23b, 701.23g).
--
-- Some arms ask more than "nothing at all happens": Effect.Mill (CR 701.17b),
-- Effect.Draw under a limit (CR 121.2b), and a counted discard, sacrifice, or
-- choice from a graveyard or outside the game, which is not an option for a
-- player holding fewer (The Mimeoplasm's 2011-09-22 ruling).
--
-- Exhaustive with no wildcard: a new opcode must answer here, by someone
-- reading it. Each arm mirrors the read its applyOneEffect arm performs, so the
-- offer and the execution cannot disagree. An arm answering False is one whose
-- instruction always does something, or one no printed "may" reaches.
effectIsImpossible :: Feasibility.Feasibility -> Resolution.Resolution -> GameState.GameState -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
effectIsImpossible asked resolution gs effect =
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      -- A slot some binding fills, not one a sibling effect has yet to define.
      bound slot = Map.member slot (Resolution.legal resolution) || Map.member slot (Slots.slotBindings (Resolution.resolving resolution) gs)
      -- CR 608.2b / 702.26b: a bound slot whose objects are all illegal targets
      -- or phased out
      -- (data/scenarios/gogo-mysterious-mime-phased-out-in-response-boosts-nothing.json).
      emptied ref = case ref of
        ObjectRef.InSlot slot -> bound slot && Foldable.null (Slots.objectRefObjects resolution gs ref)
        _ -> False
      -- The ref's slot is emptied; or it names something, and frozenAffected,
      -- narrowed by `keep`, leaves none of it, or the stated duration has not
      -- begun.
      --
      -- Unprinted: a duration a later instruction of the resolution would begin
      -- (CR 611.2b) needs that instruction foreseen here; asked as of now, the
      -- offer is withheld.
      noneCanBeHeld keep duration ref =
        let named = Slots.objectRefObjects resolution gs ref
            held = keep (frozenAffected gs named)
            neverStarts stated = Foldable.all Expiry.unbegun (Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) stated gs)
         in emptied ref || (not (Foldable.null named) && (Foldable.null held || Foldable.any neverStarts duration))
      noneCanChangeLife prohibits ref =
        let named = Slots.playerRefPlayers resolution gs ref
         in not (Foldable.null named) && Foldable.all (\pid -> prohibits pid gs) named
      nothingTurnsOver ref =
        let named = Slots.objectRefObjects resolution gs ref
         in not (Foldable.null named) && not (Foldable.any (turnsOver (Projection.projectAll gs) (Resolution.resolving resolution) gs) named)
      isIn state = (== Just state) . fmap Object.tapped . flip Game.lookupObject gs
      noneNamed can ref =
        let named = Slots.objectRefObjects resolution gs ref
         in not (Foldable.null named) && not (Foldable.any can named)
      -- CR 608.2d for the refs that ASK rather than read: an empty pool leaves
      -- nothing to choose. Each pool is its asking arm's own read
      -- (chooseCardsInHand, chosenCardsInGraveyard, chooseCardFromAmong,
      -- chosenPermanents). A ref naming no chooser, a choice the empty answer
      -- satisfies, and every ref that reads, answers False. An object `can`
      -- refuses is no option.
      choosesFromNothing = choosesFromNone (const True)
      choosesFromNone can ref = case ref of
        ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand player filter_ count _) ->
          let choosers = handChoosers resolution gs player
           in mustPick count && not (Foldable.null choosers) && Foldable.all (\pid -> not (Foldable.any can (Slots.handCardsOf context gs pid filter_))) choosers
        -- CR 118.3 / 118.12a: a random discard over an empty hand
        -- (data/scenarios/resolve's "Pillaging Horde is sacrificed over an
        -- empty hand"). A seek over an empty library falls through to False.
        ObjectRef.RandomCard (RandomCard.MkRandomCard HiddenZone.Hand player filter_ _) ->
          let holders = handChoosers resolution gs player
           in not (Foldable.null holders) && Foldable.all (\pid -> not (Foldable.any can (Slots.handCardsOf context gs pid filter_))) holders
        ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard chooser scope filter_ count _ _) ->
          let eachScopedEmpty = graveyardsEmpty can scope filter_
           in mustPick count && case chooser of
                -- Short of the count, not merely empty: The Mimeoplasm's
                -- ruling, and CR 118.3 (data/scenarios/nefarious-lich).
                Chooser.TheController -> fewerThan count (filter can (graveyardCards context (Resolution.legal resolution) (Resolution.source resolution) (Resolution.controller resolution) gs scope filter_))
                Chooser.EachInScope -> eachScopedEmpty
                Chooser.TheControllerInEach -> eachScopedEmpty
                Chooser.BoundInSlot _ -> False
        -- (davriel-soul-broker-does-not-offer-what-cannot-be-done)
        ObjectRef.RandomCardInGraveyard (RandomCardInGraveyard.MkRandomCardInGraveyard scope filter_ _) -> graveyardsEmpty can scope filter_
        ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong slot filter_ count _ _ _ _ _ _ _ _) ->
          mustPick count && maybe False (not . Foldable.any can . choosableFromAmong resolution gs filter_ . stillPresent gs) (boundMembers (Resolution.legal resolution) (Resolution.resolving resolution) slot gs)
        ObjectRef.ChosenPermanents choice -> mustPick (ChosenPermanents.count choice) && not (Foldable.any can (Slots.chosenCandidates resolution gs choice))
        -- A pick of one from what is only read, once every slot it reads is filled
        -- (cogwork-progenitor-seeks-nothing-with-no-artifact-to-exile).
        ObjectRef.OneAmong CardSelection.ByChoice inner -> Foldable.all bound (Map.keys (Slots.objectRefSlots inner)) && not (Foldable.any can (Slots.objectRefObjects resolution gs inner))
        -- Only when no member names anything: a read always might.
        ObjectRef.AllOf refs -> Foldable.all (choosesFromNone can) refs
        _ -> False
      -- No graveyard in scope holds a card the filter admits.
      graveyardsEmpty can scope filter_ =
        let scoped = Target.zoneScopePlayers (Plane.rangePerspective (Resolution.source resolution) (Resolution.controller resolution) gs) (Just (Resolution.controller resolution)) (Resolution.legal resolution) scope gs
         in not (Foldable.null scoped) && Foldable.all (\pid -> not (Foldable.any can (Slots.graveyardCardsOf context gs pid filter_))) scoped
      -- The subject named, and no host Objects.attachTarget could choose moves it.
      hostsMoveNothing (AttachTarget.MkAttachTarget slot filter_) = case Slots.legalOne slot (Resolution.legal resolution) >>= Recipient.objectOf of
        Just subject -> Foldable.null (Attach.movable subject (Attach.hostsFor context subject filter_ gs) gs)
        Nothing -> False
      -- No pairing moves anything, there being none where either side names
      -- nothing.
      movesNothing legality movers destinations = not (anyMoves legality movers destinations gs)
      namesOnlyTheGone ref =
        let named = Slots.objectRefObjects resolution gs ref
         in not (Foldable.null named) && not (Foldable.any (\x -> exchangeable x gs) named)
      positive quantity = maybe False (> 0) (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity)
      mustPick count = case count of
        HowMany.Exactly quantity -> positive quantity
        HowMany.UpTo _ -> False
      fewerThan count pool = case count of
        HowMany.Exactly quantity -> maybe False (> List.genericLength pool) (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity)
        HowMany.UpTo _ -> False
   in case effect of
        -- CR 120.1a: every clause names recipients, none of which can be dealt
        -- damage now. A player always takes damage, so one named keeps it
        -- possible.
        Effect.DealDamage payload ->
          let undamageable = Maybe.isNothing . Damage.damageRecipient gs
              onlyUndamageable part =
                let named = objectRefRecipients resolution gs (DamagePart.ref part)
                 in not (Foldable.null named) && Foldable.all undamageable named
           in not (Foldable.null (DealDamage.parts payload)) && Foldable.all onlyUndamageable (DealDamage.parts payload)
        -- CR 701.14b: a fight short of either side is none
        -- (data/scenarios/tpring-never-parted-draws-nothing-when-a-target-is-gone.json).
        Effect.Fight payload ->
          let (firsts, seconds) = fightSides (Resolution.resolving resolution) (Resolution.legal resolution) payload gs
           in Foldable.all bound [Fight.first payload, Fight.second payload] && (Foldable.null firsts || Foldable.null seconds)
        -- Not of what has gone, nor for a duration that cannot begin
        -- (CR 611.2b).
        Effect.ModifyTarget (ModifyTarget.MkModifyTarget duration _ ref _) -> noneCanBeHeld id (Just duration) ref
        Effect.ChangeText {} -> False
        Effect.AddMana {} -> False
        Effect.Firebend {} -> False
        Effect.ActivateManaAbilities {} -> False
        Effect.ActivateWithoutPaying {} -> False
        Effect.MoveMana {} -> False
        -- CR 101.2 / 608.2d: nobody can choose a search an effect forbids. Only
        -- where the library is the one place named: the search arm still looks
        -- through any other
        -- (data/scenarios/goldmane-griffin-under-leonin-arbiter-still-finds-in-the-graveyard.json).
        --
        -- Naming no library, it is a card's "put" from a hand or graveyard
        -- rather than a search (CR 701.23b), so one that must take a card is
        -- impossible where none matches or none that does can enter
        -- (cr-608-2d-nahiri-the-lithomancer-offers-no-equipment-from-an-empty-hand-and-graveyard,
        -- cr-608-2d-dread-tiller-under-worms-of-the-earth-offers-no-put). Not
        -- judged where the filter reads a slot a sibling instruction has yet to
        -- bind; no test drives that.
        Effect.Search payload ->
          let named = Slots.playerRefPlayers resolution gs
              pairs = do
                searcher <- named (Search.searcher payload)
                owner <- case Search.owner payload of
                  PlayerRef.Candidate -> [searcher]
                  ref -> named ref
                pure (searcher, owner)
              forbidden (searcher, owner) = PlayerEffect.prohibitsSearching searcher owner (Resolution.controller resolution) gs
              puttable searcher oid = Filter.matches context (Projection.viewOfObject oid gs) (Search.filter payload) && mayBePut resolution (Search.zones payload) (Search.destination payload) (Search.under payload) searcher oid gs
              nothingToPut (searcher, owner) = Foldable.all (\zone -> not (Foldable.any (puttable searcher) (Game.cardsIn zone owner gs))) (Search.zones payload)
              mustPut = not (Search.upTo payload) && Foldable.any positive (Search.quantity payload)
              judged = Foldable.all bound (Map.keys (Slots.filterSlotsOf (Search.filter payload)))
              -- docs/decisions/whether-a-player-may-choose-to-reveal-more-cards-than-they-have-outside-the-game.md
              nothingOutside (searcher, _) = Map.null (Event.outsideOffer (Search.filter payload) (Resolution.source resolution) searcher gs)
           in not (Foldable.null pairs)
                && if Search.outsideTheGame payload
                  then Set.null (Search.zones payload) && mustPut && judged && Foldable.all nothingOutside pairs
                  else
                    if Set.member Zone.Library (Search.zones payload)
                      then Search.zones payload == Set.singleton Zone.Library && Foldable.all forbidden pairs
                      else mustPut && judged && Foldable.all nothingToPut pairs
        Effect.ExileAllGraveyards {} -> False
        Effect.RestartGame {} -> False
        Effect.ControlPlayerNext {} -> False
        Effect.ControlPlayerThisResolution {} -> False
        -- CR 702.12b / 101.2: nothing named or to choose from can be destroyed
        -- (data/scenarios/cr-702-12b-floral-spuzzem-isn-t-offered-an-indestructible-artifact.json).
        -- A regeneration or umbra armor replaces the destruction (CR 701.8c),
        -- so it stays an option. An "all" destroys all it can, here none:
        -- docs/decisions/whether-destroying-all-of-only-indestructible-permanents-can-be-chosen.md.
        Effect.Destroy (Destroy.MkDestroy ref _ _ _ _) ->
          let can oid = not (Foldable.null (Event.doomedAmong (asCausedBy resolution gs) gs [oid]))
           in case ref of
                ObjectRef.EachMatching _ -> False
                ObjectRef.AttachedToBound _ -> False
                _ -> choosesFromNone can ref || noneNamed can ref
        -- CR 608.2d / 701.21a: nothing this resolution can have sacrificed,
        -- named or to choose from (ogre-head-helm-offers-no-sacrifice,
        -- birthing-ritual-offers-no-sacrifice).
        Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect ref sacrificer _ _) ->
          let can oid = sacrificeable sacrificer resolution oid gs
           in choosesFromNone can (sacrificing gs ref) || noneNamed can ref
        -- CR 701.3b: an attach to a fixed destination where no move would do
        -- anything: the Equipment destroyed or animated in response
        -- (CR 301.5c), or already on that host
        -- (docs/decisions/whether-an-attach-to-the-host-it-is-already-on-can-be-chosen.md).
        -- (data/scenarios/magitek-scythe's "offers no attach" scenarios,
        -- data/scenarios/aura's "Sigarda's Aid offers no attach") No test
        -- drives AttachAsThoughCreature.
        Effect.Attach slot ->
          movesNothing Attach.attachmentFor [Resolution.source resolution] (Slots.attachDestinations slot (Resolution.resolving resolution) (Resolution.legal resolution) gs)
        Effect.AttachAsThoughCreature slot -> movesNothing Attach.attachmentAsThoughCreature [Resolution.source resolution] (Maybe.maybeToList (Slots.legalOne slot (Resolution.legal resolution)))
        -- CR 701.3b with the destination chosen on resolution: the subject
        -- named and no candidate moves it, none at all being CR 609.3's nothing
        -- (auriok-survivors-destroyed-in-response-offers-no-attach). No test
        -- drives AttachTargetToEach.
        Effect.AttachTarget attach -> hostsMoveNothing attach
        Effect.AttachTargetToEach attach -> hostsMoveNothing attach
        Effect.AttachBound (AttachBound.MkAttachBound subject destination) ->
          movesNothing Attach.attachmentFor (Slots.objectRefObjects resolution gs (ObjectRef.InSlot subject)) (Slots.attachDestinations destination (Resolution.resolving resolution) (Resolution.legal resolution) gs)
        -- A chosen group is weighed one candidate at a time:
        -- Filter.CanHostSubject admits at least as much for a part as for the
        -- whole. No candidate is no option. (data/scenarios/aura's "Battlefield
        -- Improvisation offers no attach",
        -- resolute-strike-offers-no-attach-with-no-equipment)
        Effect.AttachAll (AttachAll.MkAttachAll ref filter_) ->
          let groups = case ref of
                ObjectRef.ChosenPermanents choice -> fmap pure (Slots.chosenCandidates resolution gs choice)
                _ -> [Slots.objectRefObjects resolution gs ref]
           in not (Foldable.any (\movers -> groupAttaches resolution filter_ movers gs) groups)
        -- CR 701.3d: none of what is named is attached to anything. No test
        -- drives this.
        Effect.Unattach ref ->
          let named = Slots.objectRefObjects resolution gs ref
           in not (Foldable.null named) && Foldable.all ((== Just Nothing) . fmap Object.attachedTo . flip Game.lookupObject gs) named
        -- CR 608.2d: nothing to host. No test drives this.
        Effect.Host ref -> Foldable.null (Slots.objectRefObjects resolution gs ref)
        -- CR 608.2d: nothing named or to choose from that the executing arm
        -- could move: each has changed zones (CR 400.7), can't be exiled
        -- (CR 101.2) or can't enter the battlefield
        -- (academy-rector-offers-no-exile,
        -- king-macar-the-gold-cursed-makes-no-gold,
        -- entry-restriction/cr-608-2d-deeproot-wayfinder-under-worms-offers-no-return).
        Effect.MoveToZone (MoveToZone.MkMoveToZone ref zone riders _ _ _ _ _) ->
          let able oid = case zone of
                Zone.Battlefield -> canEnter resolution riders oid gs
                Zone.Exile -> mayBeActedOn CausedAct.Exile resolution oid gs
                _ -> True
              can oid = Maybe.isJust (Game.lookupObject oid gs) && able oid
           in choosesFromNone can ref || noneNamed can ref
        -- CR 121.3 / 121.2b: a player who can't draw can't choose an offered
        -- draw, nor one of more cards than a limit leaves
        -- (data/scenarios/cant-draw's "is not offered" scenarios). An amount not yet
        -- known counts as one card, and one known to be zero is no draw to forbid:
        -- docs/decisions/whether-a-player-who-cant-draw-may-choose-to-draw-zero-cards.md.
        Effect.Draw (Draw.MkDraw ref quantity _ _ _ _ _) ->
          let drawers = Slots.playerRefPlayers resolution gs ref
              offered = maybe 1 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity)
           in offered > 0 && not (Foldable.null drawers) && Foldable.all (\drawer -> PlayerEffect.prohibitsMore LimitedAct.Draw offered drawer gs) drawers
        -- CR 701.17b: more cards than the library holds, not merely an empty
        -- one.
        Effect.Mill (Mill.MkMill ref quantity _ _) ->
          let millers = Slots.playerRefPlayers resolution gs ref
              beyondLibrary pid = case evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity of
                Just n | n > 0 -> n > List.genericLength (Game.cardsIn Zone.Library pid gs)
                _ -> False
           in not (Foldable.null millers) && Foldable.all beyondLibrary millers
        -- A hand sweep over an empty hand may still be revealed:
        -- docs/decisions/whether-a-player-may-reveal-an-empty-hand.md.
        Effect.Reveal (Reveal.MkReveal ref _ _) -> choosesFromNothing ref
        -- docs/decisions/whether-a-player-may-choose-to-reveal-more-cards-than-they-have-outside-the-game.md.
        Effect.FromOutsideTheGame payload -> Event.outsideFallsShort payload (Resolution.source resolution) (Resolution.controller resolution) gs
        Effect.ExileThisSpell {} -> False
        Effect.LookAt (LookAt.MkLookAt ref _ _) -> choosesFromNothing ref
        Effect.Arrange {} -> False
        Effect.Scry {} -> False
        Effect.Surveil {} -> False
        Effect.Fateseal {} -> False
        -- CR 701.30 states no precondition: an empty library clashes anyway.
        Effect.Clash {} -> False
        Effect.AsYouCascade {} -> False
        Effect.Explore {} -> False
        Effect.Connive {} -> False
        -- CR 101.2 / 608.2d: nothing this resolution can cause to be discarded,
        -- named or to choose from (Tamiyo, Collector of Tales' ruling of
        -- 2019-05-03). A sweep matching none stays possible:
        -- docs/decisions/whether-a-player-who-cant-be-made-to-discard-may-choose-to-discard-an-empty-hand.md.
        Effect.Discard (Discard.These (TheseDiscard.MkTheseDiscard ref _)) ->
          let can oid = mayBeActedOn CausedAct.Discard resolution oid gs
           in choosesFromNone can ref || noneNamed can ref
        -- CR 107.1c: zero is a legal answer, so no hand makes it impossible.
        Effect.Discard (Discard.AnyNumber {}) -> False
        Effect.Discard (Discard.Counted (CountedDiscard.MkCountedDiscard ref quantity _ _)) ->
          -- Short of the count is impossible, not merely an empty hand
          -- (Parun.ResolveSpec's "Thrilling Discovery's discard of two"). Only the cards
          -- this resolution can cause to be discarded count (CR 101.2;
          -- cr-608-2d-tamiyo-collector-of-tales-is-not-offered-an-opponents-curse-of-chaos).
          let victims = Slots.playerRefPlayers resolution gs ref
              shortHanded victim = case evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) victim quantity of
                Just n | n > 0 -> n > List.genericLength (causable CausedAct.Discard victim resolution gs (Game.cardsIn Zone.Hand victim gs))
                _ -> False
           in not (Foldable.null victims) && Foldable.all shortHanded victims
        -- CR 101.2 / 608.2d, and CR 119.7 for a gain. The prohibition is asked, not
        -- whether the amount ends at 0: a gain only replaced with nothing can still
        -- be chosen (Invigorate's ruling of 2020-08-07). The loss is
        -- docs/decisions/whether-a-player-may-choose-a-loss-of-life-that-cannot-happen.md.
        Effect.LoseLife payload -> noneCanChangeLife (PlayerEffect.prohibitsLosingLife (LifeLoss.cause payload)) (LifeLoss.player payload)
        Effect.GainLife payload -> noneCanChangeLife PlayerEffect.prohibitsGainingLife (PlayerQuantity.player payload)
        Effect.ExchangeLifeTotals payload -> Maybe.isNothing (lifeExchange (Resolution.controller resolution) (Resolution.legal resolution) gs (LifeExchange.sides payload))
        Effect.ExchangeValues {} -> False
        -- CR 701.12f: an exchange with an empty zone still happens.
        Effect.ExchangeZones {} -> False
        -- CR 701.12a: either side naming nothing it can exchange stops both; a
        -- hand holding no card the filter admits offers nothing (CR 702.65b).
        Effect.ExchangeCardZones (ExchangeCardZones.MkExchangeCardZones one other) -> Foldable.any (\ref -> choosesFromNothing ref || namesOnlyTheGone ref) [one, other]
        -- CR 119.5: reaching the total is a gain or a loss, either of which can
        -- be forbidden.
        Effect.SetLifeTotal (PlayerQuantity.MkPlayerQuantity ref quantity) ->
          let named = Slots.playerRefPlayers resolution gs ref
              barred pid = Maybe.fromMaybe False $ do
                total <- evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity
                life <- Player.life <$> Map.lookup pid (GameState.players gs)
                pure (barsLifeChange gs pid (total - life))
           in not (Foldable.null named) && Foldable.all barred named
        -- A target who has already left the game is an illegal target CR 608.2b
        -- drops before this is asked.
        Effect.LoseGame {} -> False
        Effect.WinGame {} -> False
        Effect.ResetCommanderTax {} -> False
        Effect.AddCompanions {} -> False
        Effect.GiveFromOutsideTheGame given -> Map.null (Event.givable (GiveFromOutsideTheGame.filter given) (Resolution.source resolution) (Resolution.controller resolution) gs) || Foldable.null (Players.offer (Resolution.controller resolution) gs PlayerRelation.Opponent)
        Effect.BecomeStartingPlayer {} -> False
        Effect.RemoveCommanderDamage {} -> False
        Effect.RemoveFromGame {} -> False
        Effect.DrawGame {} -> False
        Effect.WinnerWinsMatch {} -> False
        Effect.ReverseTurnOrder {} -> False
        Effect.RedistributeLifeTotals {} -> False
        Effect.IncreaseSpeed {} -> False
        Effect.SetCoolness {} -> False
        Effect.DecreaseSpeed {} -> False
        Effect.Create {} -> False
        Effect.Conjure {} -> False
        Effect.CreateCopy {} -> False
        -- The SUBJECT alone: a departed original is still copied, off
        -- CR 608.2h's last known information (Renegade Doppelganger's ruling of
        -- 2010-06-15), where a departed subject is no object to change
        -- (CR 400.7).
        -- (data/scenarios/gogo-mysterious-mime-killed-in-response-boosts-nothing.json)
        Effect.BecomeCopy payload -> noneCanBeHeld id (BecomeCopy.duration payload) (BecomeCopy.subject payload)
        -- CR 608.2d: a slot naming nothing to copy
        -- (data/scenarios/psychic-rebuttal-copies-nothing-when-the-spell-is-not-countered).
        -- A sweep stays vacuously carried out.
        Effect.CopyStackObject (CopyStackObject.MkCopyStackObject ref _ _ _ _ _ _) -> case ref of
          ObjectRef.InSlot _ -> Foldable.null (copyStackSubjects resolution gs ref)
          _ -> False
        Effect.ChooseNewTargets {} -> False
        Effect.SetX {} -> False
        Effect.ChangeTargets {} -> False
        Effect.Replace {} -> False
        Effect.SkipPhase {} -> False
        Effect.PreventNextDamage {} -> False
        Effect.LaterPayment {} -> False
        Effect.PreventAllDamage {} -> False
        Effect.NextDamageInstance {} -> False
        Effect.RedirectDamage {} -> False
        Effect.Counter {} -> False
        -- CR 101.2 / 122.6: every permanent named refuses every kind offered it
        -- (data/scenarios/counter-restriction's "Sphinx-Bone Wand's counter"),
        -- or is gone
        -- (data/scenarios/sphinx-bone-wand-destroyed-in-response-is-offered-no-counter-and-deals-no-damage.json).
        Effect.PutCounters put ->
          let nothingLands (PutCountersPart.MkPutCountersPart kind alternatives quantity ref) =
                let can = takesAnyOf gs (kind : alternatives)
                 in positive quantity && (noneNamed can ref || choosesFromNone can ref)
           in Foldable.all nothingLands (PutCounters.parts put)
        Effect.Divide {} -> False
        -- CR 122.1 / 608.2d: the permanents named bear none of the kind, none
        -- that can be removed (CR 101.2), or are gone
        -- (data/scenarios/verazol-killed-in-response-offers-no-counters-to-remove-and-copies-nothing.json).
        -- A ref naming nothing stays open.
        Effect.RemoveCounters (RemoveCounters.MkRemoveCounters kind quantity ref _) -> case Slots.objectRefObjects resolution gs ref of
          [] -> False
          targets -> case Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity of
            Just n | n > 0 -> Foldable.null (carrying gs kind targets)
            _ -> False
        -- CR 608.2d: "remove three" is not an option where fewer are there; the
        -- other counts always are. A player the slot names counts too
        -- (CR 122.1;
        -- etched-slith-removes-the-chosen-kind-of-counter-from-an-opponent).
        Effect.RemoveCountersAmong (RemoveCountersAmong.MkRemoveCountersAmong count fromRef which _ removers) -> case count of
          -- Unprinted: several players' removal as an option of its own.
          _ | Maybe.isJust removers -> False
          RemovalCount.Exactly quantity -> case Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity of
            Just n | n > 0 -> toInteger (Foldable.sum (fmap Foldable.sum (removableAmong gs which (Slots.objectRefObjects resolution gs fromRef))) + Foldable.sum (fmap Foldable.sum (removableFromPlayers gs (Resolution.legal resolution) which fromRef))) < n
            _ -> False
          RemovalCount.UpTo _ -> False
          RemovalCount.AnyNumber -> False
          RemovalCount.All -> False
        -- CR 122.5: no counter can cross any pair the move names. A slot naming
        -- nothing, as a phased-out self does (CR 702.26b), leaves no pair; a
        -- chooser's ref answers nothing here for another reason
        -- (objectRefObjects) and stays open.
        Effect.MoveCounters (MoveCounters.MkMoveCounters fromRef kinds _ becoming toRef) ->
          let named = Slots.objectRefObjects resolution gs
              pairs = do
                from <- named fromRef
                to <- named toRef
                pure (from, to)
              crosses (from, to) = movablePair gs from to && kindsCanCross gs from to becoming kinds
              emptySlot ref = case ref of
                ObjectRef.InSlot _ -> Foldable.null (named ref)
                _ -> False
           in Foldable.any emptySlot [fromRef, toRef] || (not (Foldable.null pairs) && not (Foldable.any crosses pairs))
        -- Effect.PutCounters' reading over the kinds that would cross
        -- (data/scenarios/counter-restriction's "Captain Marvel, named by
        -- Suncleanser").
        Effect.PutCountersFrom (PutCountersFrom.MkPutCountersFrom fromSlot kind ref _) ->
          let kinds = Map.keys (countersHad viewOf (Resolution.resolving resolution) (Resolution.legal resolution) gs fromSlot kind)
           in not (Foldable.null kinds) && noneNamed (takesAnyOf gs kinds) ref
        Effect.PutCounterOfEachKind {} -> False
        -- CR 101.2 / 122.1: no player named can get any kind they would be
        -- given (data/scenarios/counter-restriction's "Synth Eradicator's
        -- energy").
        Effect.GainPlayerCounters gain ->
          let given = do
                pid <- Slots.playerRefPlayers resolution gs (PlayerCounters.player gain)
                PlayerCountersPart.MkPlayerCountersPart kind quantity <- Foldable.toList (PlayerCounters.parts gain)
                Monad.guard (maybe True (> 0) (evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity))
                pure (pid, kind)
           in not (Foldable.null given) && Foldable.all (\(pid, kind) -> PlayerEffect.prohibitsCounters pid kind gs) given
        Effect.RemovePlayerCounters {} -> False
        Effect.PayAny {} -> False
        Effect.ChooseNumber {} -> False
        Effect.ChooseCounterKind {} -> False
        Effect.BindAmount {} -> False
        Effect.BindPlayers {} -> False
        -- CR 608.2d: what is bound is what the option's later instructions act
        -- on (turntimber-symbiosis-is-not-offered-without-a-creature-card), and
        -- `act` what they do to it
        -- (turntimber-symbiosis-is-not-offered-under-grafdiggers-cage).
        Effect.BindObjects (BindObjects.MkBindObjects ref _ act) -> choosesFromNone (\oid -> Foldable.all (\x -> mayBePickedFor x resolution oid gs) act) ref
        Effect.BindLeaders {} -> False
        -- CR 701.26a and CR 101.2's can't-become-tapped
        -- (ood-sphere-s-goaded-creature-is-not-offered-twiddle-s-impossible-tap).
        Effect.Tap (Tap.MkTap ref _ _) -> noneNamed (\oid -> isIn TapState.Untapped oid && Event.tapPermitted TapCause.OtherTap oid gs) ref
        -- CR 701.26b / 101.2
        -- (soldevi-golem-is-not-offered-the-untap-of-a-creature-frozen-in-ice).
        -- A stun counter replaces the untap (CR 122.1d), so it stays an option
        -- (soldevi-golem-untaps-off-a-creature-whose-stun-counter-replaces-the-untap).
        Effect.Untap (Untap.MkUntap ref _) -> noneNamed (\oid -> isIn TapState.Tapped oid && not (UntapRestriction.cantBecomeUntapped oid gs)) ref
        Effect.Detain {} -> False
        Effect.Goad {} -> False
        Effect.TriggerAbilityOf {} -> False
        Effect.ChooseSides {} -> False
        Effect.Pair {} -> False
        Effect.DoesNotUntapNext {} -> False
        Effect.ReturnDuringNextUntap {} -> False
        -- CR 701.27a/c-f and CR 701.28a/c-f: nothing named turns over
        -- (data/scenarios/transform/cr-608-2d-a-clone-of-aang-master-of-elements-is-not-offered-the-transform.json).
        Effect.Transform ref -> nothingTurnsOver ref
        Effect.Convert ref -> nothingTurnsOver ref
        Effect.Flip {} -> False
        Effect.Meld {} -> False
        Effect.PhaseOut {} -> False
        Effect.TurnFaceDown {} -> False
        -- CR 708: only a face-down permanent on the battlefield turns face up.
        -- No test drives this: CR 608.2b drops a face-up target of the one
        -- "may" in data/cards reaching this opcode, Hauntwoods Shrieker's.
        --
        -- CR 701.40g and 701.58g: a permanent that would be revealed and left
        -- face down can be CHOSEN to turn up but is a cost that cannot be paid
        -- (Etrata, Deadly Fugitive's ruling of 2024-02-02;
        -- etrata-deadly-fugitive-exiles-a-face-down-sorcery-it-cannot-turn-up-and-offers-it-free).
        -- A face-up permanent is unpayable too:
        -- docs/decisions/whether-etratas-ability-exiles-a-creature-already-turned-face-up.md.
        Effect.TurnFaceUp ref ->
          let named = Slots.objectRefObjects resolution gs ref
              staysDown target = case asked of
                Feasibility.AsOption -> False
                Feasibility.AsCost -> Event.revealsInsteadOfTurningUp target gs
              turnsUp target = Set.member target (GameState.battlefield gs) && maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject target gs) && not (staysDown target)
              -- CR 406.3: a card exiled face down turns up too.
              exiledDown target = Game.zoneOf target gs == Just Zone.Exile && maybe False Object.exiledFaceDown (Game.lookupObject target gs)
           in not (Foldable.null named) && not (Foldable.any (\target -> turnsUp target || exiledDown target) named)
        Effect.RemoveFromCombat {} -> False
        Effect.BlockAttacker {} -> False
        Effect.ReselectAttack {} -> False
        Effect.JoinAttack {} -> False
        Effect.BecomesBlocked {} -> False
        Effect.SwitchBlockers {} -> False
        Effect.ExchangeBlocks {} -> False
        Effect.AddPhases {} -> False
        Effect.AddStep {} -> False
        Effect.EndTurn {} -> False
        Effect.EndCombatPhase {} -> False
        -- CR 101.2: where the gainer has nothing to take, the "may" is not
        -- offered (data/scenarios/iroh-tea-master-makes-no-ally-when-the-*).
        -- Nor is anyone where no one player gains control, unless a sibling
        -- effect has yet to choose them; a player who has left is nobody
        -- (CR 800.4b,
        -- data/scenarios/tahngarth-first-mate/cr-800-4b-tahngarth-first-mate-is-not-offered-to-a-player-who-has-left.json).
        Effect.GainControl (GainControl.MkGainControl duration ref _ to) ->
          case Slots.playerRefPlayers resolution gs to of
            [recipient] -> noneCanBeHeld (controllable recipient gs) (Just duration) ref
            _ -> Foldable.all bound (Map.keys (Slots.playerRefSlots to)) || noneCanBeHeld id (Just duration) ref
        -- CR 701.12a: an exchange left with fewer than two sides, or with both
        -- under one controller, does nothing. A side's slot not yet bound is
        -- never impossible.
        Effect.ExchangeControl sides ->
          Foldable.all bound (Map.keys (Slots.controlSidesSlots sides)) && Maybe.isNothing (exchangeSides resolution sides gs)
        Effect.SetOwner {} -> False
        Effect.ExchangeOwnership {} -> False
        Effect.ArmDelayedTrigger {} -> False
        Effect.AffectPlayers {} -> False
        Effect.RequireBlock {} -> False
        Effect.Prohibit {} -> False
        Effect.RequireAttack {} -> False
        Effect.ForbidAttack {} -> False
        Effect.ForbidBeingBlocked {} -> False
        Effect.WaiveRule {} -> False
        Effect.CreateEmblem {} -> False
        Effect.BecomeMonarch {} -> False
        Effect.TakeTheInitiative {} -> False
        -- CR 101.2 / 701.60d: nothing named can gain the mark
        -- (data/scenarios/cr-608-2d-rubblebelt-braggart-under-airtight-alibi-isn-t-offered-its-suspicion.json).
        -- A creature to be chosen is ChoosePermanents.act's to judge.
        Effect.Designate (Designate.MkDesignate designation slot _) -> noneNamed (\oid -> mayGainDesignation designation oid gs) (ObjectRef.InSlot slot)
        Effect.SetClassLevel {} -> False
        -- CR 608.2d: nothing named has the mark to lose, being gone or without
        -- it
        -- (data/scenarios/cr-608-2d-deadly-complication-destroying-its-own-suspect-asks-nothing.json).
        Effect.Undesignate (Undesignate.MkUndesignate designation ref) -> case designation of
          LosableDesignation.Mark mark -> noneNamed (maybe False (Set.member mark . Object.designations) . flip Game.lookupObject gs) ref
          LosableDesignation.Goaded -> noneNamed (\oid -> not (Set.null (Goad.goadedBy oid gs))) ref
        Effect.LoseEmblem ref -> noneNamed (\oid -> Game.isEmblem oid gs) ref
        -- CR 709.5f/g: locking chooses an UNLOCKED half of the Room and
        -- unlocking a locked one
        -- (data/scenarios/room/cr-709-5g-keys-to-the-house-offers-no-lock-on-a-room-with-every-door-locked.json).
        Effect.SetHalfLocked (SetHalfLocked.MkSetHalfLocked _ locked ref) ->
          let named = Slots.objectRefObjects resolution gs ref
           in not (Foldable.null named) && Foldable.all (\target -> Foldable.null (if locked then Room.unlockedHalves target gs else Room.lockedHalves target gs)) named
        Effect.CounterAndMark {} -> False
        Effect.Specialize _ -> False
        Effect.Combine _ -> False
        Effect.BecomeProtector {} -> False
        Effect.Mentor {} -> False
        -- CR 702.110a: no creature it could sacrifice
        -- (sidisi-undead-vizier-can-t-exploit-only-tokens-the-master-keeps).
        Effect.Exploit -> Foldable.null (exploitable resolution gs)
        Effect.GiveGift -> False
        Effect.ItBecomes {} -> False
        Effect.ExileHaunting {} -> False
        Effect.PlaySubgame {} -> False
        Effect.ChoosePlayer {} -> False
        Effect.ChooseGroup {} -> False
        Effect.ChoosePlayerAtRandom {} -> False
        Effect.ChooseCastSpell {} -> False
        -- CR 609.7a's pool.
        Effect.ChooseDamageSource choice -> Foldable.null (damageSourceCandidates context gs (ChooseDamageSource.filter choice))
        -- "Choose a creature" over an empty board is impossible and "up to"
        -- never is.
        Effect.ChoosePermanents (ChoosePermanents.MkChoosePermanents choice _ _ _ _ act _) -> choosesFromNone (\oid -> Foldable.all (\x -> mayBePickedFor x resolution oid gs) act) (ObjectRef.ChosenPermanents (choiceFor act gs choice))
        Effect.RollDie {} -> False
        Effect.FlipCoin {} -> False
        Effect.Guess guess -> case Guess.subject guess of
          GuessSubject.Cards cards -> choosesFromNothing (CardGuess.cards cards)
          GuessSubject.SecretNumber _ -> False
          GuessSubject.Permanent among _ _ -> choosesFromNothing (ObjectRef.ChosenPermanents (guessedAmong among (Guess.guesser guess)))
        Effect.ExileHandThenDraw {} -> False
        Effect.Note {} -> False
        Effect.Proliferate {} -> False
        Effect.Rethrow -> False
        Effect.RerollStoredResults _ -> False
        Effect.ChooseCardName {} -> False
        Effect.ChooseQuality _ -> False
        Effect.Bolster {} -> False
        Effect.Adapt {} -> False
        Effect.Amass {} -> False
        -- CR 701.68b: nobody named can put the counters on a creature they
        -- control (data/scenarios/replacement's "Grub is not offered a
        -- blight").
        Effect.Blight blight_ ->
          let blighters = Slots.playerRefPlayers resolution gs (Blight.Type.player blight_)
           in not (Foldable.null blighters) && not (Foldable.any (\x -> Blight.canBlight x gs) blighters)
        Effect.Earthbend {} -> False
        Effect.Airbend {} -> False
        Effect.Assimilate ref -> choosesFromNothing ref
        Effect.ResolveSpell {} -> False
        Effect.TemptWithTheRing {} -> False
        -- CR 609.3: an empty Attraction deck opens nothing.
        Effect.OpenAttraction -> Foldable.null (Attraction.deckOf (Resolution.controller resolution) gs)
        -- CR 701.52a: the die is rolled with no Attraction to visit.
        Effect.RollToVisit -> False
        -- The Unstable FAQ: assembling from an empty Contraption deck does nothing.
        Effect.Assemble _ -> Foldable.null (Game.sideDeckOf SideDeck.Contraption (Resolution.controller resolution) gs)
        Effect.Reassemble {} -> False
        -- The 2018-01-19 rulings: the CRANK! counter moves, Contraption or none.
        Effect.Crank -> False
        -- CR 701.31a: only the planar controller planeswalks.
        Effect.Planeswalk _ -> not (Planechase.canPlaneswalk (Resolution.controller resolution) gs)
        Effect.ChaosEnsues {} -> False
        Effect.RollPlanarDie -> False
        -- CR 701.33a: only a face-up ongoing scheme may be abandoned.
        Effect.Abandon -> not (Archenemy.canAbandon (Resolution.source resolution) gs)
        Effect.ResetModes -> False
        -- CR 101.2 / 614.17c: All in Good Time's prohibition is observed as the
        -- effect runs (Parun.Engine.Archenemy.setInMotion), not here.
        Effect.SetInMotion _ -> False
        Effect.ClaimPrize -> False
        -- CR 701.61a.
        Effect.Forage -> not (Forage.canForage (\oid -> sacrificeable Sacrificer.EffectController resolution oid gs) (Resolution.controller resolution) gs)
        -- CR 701.36b: populating with no creature token is a legal no-op.
        Effect.Populate _ -> False
        Effect.TimeTravel -> False
        Effect.HoldTurnEffect -> False
        -- CR 701.70a states no precondition.
        Effect.Recruit -> False
        Effect.Discover {} -> False
        -- CR 701.48a: declining both "may"s is an outcome the rule states.
        Effect.Learn -> False
        -- CR 609.3: an empty library leaves the rest of the effect to do what
        -- it can.
        Effect.Cloak {} -> False
        Effect.ManifestDread {} -> False
        Effect.Venture {} -> False
        -- CR 608.2d / 701.21a: a player controlling fewer permanents the edict
        -- matches than it counts cannot sacrifice that many
        -- (Parun.ResolveSpec's "Giant Opportunity's sacrifice of two Foods").
        -- CR 101.2's "can't be sacrificed" narrows the pool.
        Effect.PlayerSacrifices (PlayerSacrifices.MkPlayerSacrifices players who filter_ also quantity _ _ _) ->
          let victims = playersWho viewOf context gs who (Slots.playerRefPlayers resolution gs players)
              poolOf victim f = Set.fromList (causable CausedAct.Sacrifice victim resolution gs (Replacement.sacrificeCandidates (Filter.perspective context) (Binding.recipientsBySlot (Resolution.legal resolution) (Slots.slotBindings (Resolution.resolving resolution) gs)) victim (Just (Resolution.source resolution)) f gs))
              tooFewToGive victim = case evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) victim quantity of
                Just n | n > 0 -> not (Claim.countable (fmap (\f -> (poolOf victim f, Integer.toNaturalSaturating n)) (filter_ : also)))
                _ -> False
           in not (Foldable.null victims) && Foldable.all tooFewToGive victims
        -- CR 701.38b / 609.3: an object vote's empty list is vacuously carried
        -- out.
        Effect.Vote {} -> False
        Effect.Bid {} -> False
        Effect.TakeExtraTurn {} -> False
        Effect.ShuffleIntoLibrary {} -> False
        -- CR 608.2d / 407.4: the instruction names anteing players and not one
        -- named object is theirs to ante. One naming no player is never
        -- impossible.
        Effect.Ante (Ante.MkAnte player ref _) ->
          let anteing = Slots.playerRefPlayers resolution gs player
              named = Slots.objectRefObjects resolution gs ref
              theirs oid = case Game.lookupObject oid gs of
                Just obj -> Foldable.elem (Object.owner obj) anteing
                Nothing -> False
           in not (Foldable.null anteing) && not (Foldable.any theirs named)
        -- CR 608.2d / 123.3: no placer has a sticker of an allowed kind it can
        -- put on a named object it owns, at its cost and cap. The two choosing
        -- refs are read as their candidate sets, since objectRefObjects answers
        -- nothing for them.
        Effect.PutSticker (PutSticker.MkPutSticker player ref kinds cap free _ _ from) ->
          let placers = Slots.playerRefPlayers resolution gs player
              named = case ref of
                ObjectRef.ChosenPermanents choice -> Slots.chosenCandidates resolution gs choice
                ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard chooser scope filter_ _ _ _) -> case chooser of
                  Chooser.BoundInSlot slot
                    | namesChooser resolution gs (PlayerRef.InSlot slot) -> graveyardCards context (Resolution.legal resolution) (Resolution.source resolution) (Resolution.controller resolution) gs scope filter_
                    | otherwise -> []
                  Chooser.TheController -> graveyardCards context (Resolution.legal resolution) (Resolution.source resolution) (Resolution.controller resolution) gs scope filter_
                  Chooser.EachInScope -> graveyardCards context (Resolution.legal resolution) (Resolution.source resolution) (Resolution.controller resolution) gs scope filter_
                  Chooser.TheControllerInEach -> graveyardCards context (Resolution.legal resolution) (Resolution.source resolution) (Resolution.controller resolution) gs scope filter_
                _ -> Slots.objectRefObjects resolution gs ref
              owns pid oid = fmap Object.owner (Game.lookupObject oid gs) == Just pid
              placeable pid = Foldable.any (\oid -> owns pid oid && not (Foldable.null (StickerSupply.offered pid oid kinds (ticketCapOf resolution gs cap) free (fmap (Slots.objectRefObjects resolution gs) from) gs))) named
           in not (Foldable.null placers) && not (Foldable.any placeable placers)
        Effect.Shuffle {} -> False
        Effect.OfferCast {} -> False
        Effect.OfferNamedCopy {} -> False
        Effect.OfferNotedCopy {} -> False
        Effect.GrantPlayFromExile {} -> False
        Effect.GrantCopyCast {} -> False
        Effect.GrantLookAtExiled {} -> False
        Effect.MakePlotted {} -> False
        Effect.ChangeCommander {} -> False
        Effect.MakeForetold {} -> False
        Effect.MakeWarped {} -> False
        Effect.ForEach {} -> False
        Effect.ForEachNumber {} -> False
        Effect.Repeat {} -> False
        Effect.RepeatIf {} -> False
        -- CR 701.69a: permanents bearing no marked damage have none to lose. No
        -- test drives this.
        Effect.Heal ref ->
          let named = Slots.objectRefObjects resolution gs ref
           in not (Foldable.null named) && Foldable.all ((== Just 0) . fmap Object.damage . flip Game.lookupObject gs) named

-- CR 400.7: the members of a group that are still in the game. One that has
-- left is a new object, so it is no card "from among them" to choose, though
-- CR 608.2h still answers a read of it
-- (telling-time-over-two-cards-offers-no-second-choice). No test drives
-- effectIsImpossible's use: no card in data/cards/ (2026-10-27) has a "may"
-- clause choosing an exact number from a group an earlier clause of its mode
-- acted on.
stillPresent :: GameState.GameState -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
stillPresent gs = filter (\oid -> Maybe.isJust (Game.lookupObject oid gs))

-- Whether an exchange of zones (CR 701.12d) can take this object: still in the
-- game (CR 400.7) and not phased out (CR 702.26b).
exchangeable :: ObjectId.ObjectId -> GameState.GameState -> Bool
exchangeable oid gs = Maybe.isJust (Game.lookupObject oid gs) && not (Phasing.isPhasedOut oid gs)

-- CR 122.5's first and fourth impossibilities for one pair.
movablePair :: GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> Bool
movablePair gs from to = from /= to && Set.member from (GameState.battlefield gs) && Set.member to (GameState.battlefield gs)

-- CR 101.2 / 122.6: can a counter of any of these kinds be put on this
-- permanent (Event.takes)? Not on one that is gone (CR 400.7).
takesAnyOf :: GameState.GameState -> [CounterKind.CounterKind Keyword.Type.Keyword] -> ObjectId.ObjectId -> Bool
takesAnyOf gs kinds oid = Maybe.isJust (Game.lookupObject oid gs) && Foldable.any (Event.takes gs oid) kinds

-- CR 122.8: the counters the `from` object HAD. The tally comes off the VIEW,
-- not off Object.counters: `effectViewOf` hands the resolving SOURCE its last
-- known information (CR 608.2h), and a departing BYSTANDER too
-- (Binding.departedPermanent; Parun.PutCounterSpec's Resourceful Defense case).
countersHad :: (ObjectId.ObjectId -> Maybe Filter.View) -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> SlotName.SlotName -> Maybe (CounterKind.CounterKind Keyword.Type.Keyword) -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural
countersHad viewOf resolving legal gs fromSlot kind =
  let -- CR 122.8's third sentence: an ability that "specifies what kind(s) of
      -- counters to place" narrows the tally to those kinds.
      narrow m = maybe m (Map.restrictKeys m . Set.singleton) kind
      had oid = maybe Map.empty Filter.counters (viewOf oid)
   in -- A kind recorded at zero is dropped: it is not a kind the object HAD.
      -- A slot binding a tally of its own (Binding.thoseKinds) names no object:
      -- the counters are the ones the trigger's event put (CR 122.6), not all
      -- the permanent has.
      narrow . Map.filter (> 0) $ case Binding.kindsOf fromSlot (Slots.resolvingBindings resolving gs) of
        Just moved -> moved
        Nothing -> foldMap had (Slots.legalOne fromSlot legal >>= Recipient.objectOf)

-- The kinds on the first object that can cross: present and removable, and not
-- refused by the second (CR 122.5's second and third impossibilities), as
-- itself or as every kind it could become.
movableCounters :: GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> Maybe (CounterKind.CounterKind Keyword.Type.Keyword) -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural
movableCounters gs from to becoming =
  Map.filterWithKey
    (\kind _ -> not (Foldable.null (landingKinds gs to becoming kind)))
    (CounterRestriction.removable gs from)

-- CR 122.5: the kinds a moved counter of this kind can land on the object as:
-- its own, or where the move changes it, each kind the object refers to, else
-- the one named. None it can't be given (CR 101.2).
landingKinds :: GameState.GameState -> ObjectId.ObjectId -> Maybe (CounterKind.CounterKind Keyword.Type.Keyword) -> CounterKind.CounterKind Keyword.Type.Keyword -> [CounterKind.CounterKind Keyword.Type.Keyword]
landingKinds gs to becoming kind =
  let kinds = case becoming of
        Nothing -> [kind]
        Just otherwise_ -> case Set.toList (CounterKinds.referredTo (Projection.project to gs)) of
          [] -> [otherwise_]
          referred -> referred
   in filter (\landing -> not (CounterRestriction.prohibited CounterAct.Put to landing gs)) kinds

-- Whether any kind the MovedKinds arm would move is among movableCounters.
kindsCanCross :: GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> Maybe (CounterKind.CounterKind Keyword.Type.Keyword) -> MovedKinds.MovedKinds -> Bool
kindsCanCross gs from to becoming kinds =
  let onFrom = movableCounters gs from to becoming
   in case kinds of
        MovedKinds.Named wanted _ -> Map.member wanted onFrom
        MovedKinds.EveryOfKind wanted -> Map.member wanted onFrom
        MovedKinds.AnyNumberOfKind wanted -> Map.member wanted onFrom
        MovedKinds.EachAbsentKind ->
          let onTo = Map.filter (> 0) (maybe Map.empty Object.counters (Game.lookupObject to gs))
           in not (Map.null (Map.withoutKeys onFrom (Map.keysSet onTo)))
        MovedKinds.Every -> not (Map.null onFrom)
        MovedKinds.Chosen _ -> not (Map.null onFrom)
        MovedKinds.AnyNumber -> not (Map.null onFrom)
        MovedKinds.AtLeastOne -> not (Map.null onFrom)
        MovedKinds.UpToOneChosen -> not (Map.null onFrom)

-- | Log one ballot, shown to every player in an open vote (CR 101.4b) and, in a
-- secret one, to the voter, the player who chose it, who may be another, and
-- the players making either's decisions (CR 724.4).
logBallot :: Bool -> PlayerId.PlayerId -> Ballot.Ballot -> Game.Type.Game ()
logBallot secret chooser ballot = do
  gs <- State.get
  let audience =
        if secret
          then Set.unions (fmap (\pid -> Decide.privyTo pid gs) [Ballot.voter ballot, chooser])
          else Set.fromList (Game.stillPlaying gs)
  State.modify' (Event.recordEvent (GameEvent.Voted (Voted.MkVoted ballot audience secret)))

-- CR 701.34a: proliferate, an instruction to `controller` by an ability of
-- `source`, answering the permanents that got a counter, once each.
--
-- CR 614.1a: it is first proposed as WouldPerform, so a row can make it several
-- proliferates, each its own choice, read off the board the previous one left.
proliferate :: ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game [ObjectId.ObjectId]
proliferate source controller = do
  outcome <- Event.applyReplacements (ProposedEvent.WouldPerform PlayerInstruction.Proliferate Nothing controller 1)
  given <- Traversable.for (outcome >>= Replacement.asPerformed PlayerInstruction.Proliferate) $ \(_, times) ->
    inTurn (List.genericReplicate times (proliferateOnce source controller))
  pure (ListUtils.nubOrd (foldMap Foldable.concat given))

-- CR 701.34a: one proliferate by `controller`, for an ability of `source`,
-- answering the permanents that got a counter.
proliferateOnce :: ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game [ObjectId.ObjectId]
proliferateOnce source controller = do
  gs <- State.get
  let reach = Plane.rangePerspective source controller gs
      everyone = Players.table reach gs
      grants = Projection.controlGrants gs
      -- zoneMembers slices the shared battlefield by OWNER.
      onBattlefield = Foldable.concatMap (\pid -> Game.zoneMembers Zone.Battlefield pid gs) (Game.stillPlaying gs)
      -- CR 801.10: a permanent in range, whoever owns it; every one for a
      -- planar source (CR 801.18).
      permanents = filter (\oid -> not (Foldable.null (objectKinds gs oid)) && Foldable.all (\you -> Projection.objectInRangeGiven grants you oid gs) reach) onBattlefield
      players = filter (not . Foldable.null . playerKinds gs) everyone
  given <-
    if Foldable.null permanents && Foldable.null players
      then pure []
      else do
        (pickedPermanents, pickedPlayers) <-
          Game.choose (Prompt.ChooseProliferate (Decide.deciderFor controller gs) controller permanents players)
        giveAnotherOfEachKind
          source
          controller
          gs
          (filter (\oid -> Set.member oid pickedPermanents) permanents)
          (filter (\pid -> Set.member pid pickedPlayers) players)
  -- Fires even when nothing was chosen (Tekuthal, Inquiry Dominus's ruling).
  State.modify' (Event.recordAct PlayerAction.Proliferate controller)
  pure given

-- CR 122.1: the kinds of counter on a permanent, and on a player, in `gs`.
objectKinds :: GameState.GameState -> ObjectId.ObjectId -> [CounterKind.CounterKind Keyword.Type.Keyword]
objectKinds gs oid = foldMap (Map.keys . Map.filter (> 0) . Object.counters) (Game.lookupObject oid gs)

playerKinds :: GameState.GameState -> PlayerId.PlayerId -> [PlayerCounterKind.PlayerCounterKind]
playerKinds gs pid = foldMap (Map.keys . Map.filter (> 0) . Player.counters) (Map.lookup pid (GameState.players gs))

-- Give each permanent and player one more counter of each kind it bears in
-- `before` (CR 608.2h: read before any lands), `controller`'s effect of
-- `source` doing it. Answers the permanents that got at least one.
giveAnotherOfEachKind :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId] -> [PlayerId.PlayerId] -> Game.Type.Game [ObjectId.ObjectId]
giveAnotherOfEachKind source controller before permanents players = do
  -- CR 701.34b: a kind a team shares gets one additional counter however many
  -- of its members were chosen, and `controller` chooses which member gets it,
  -- before any counter lands
  -- (cr-701-34b-the-proliferating-player-chooses-winding-constrictor-s-controller).
  let pick done (pid, kind)
        | Foldable.any (\(given, k) -> k == kind && Foldable.elem pid (Game.counterSharers kind given before)) done = pure done
        | otherwise = do
            let chosen = filter (\x -> Foldable.elem x (Game.counterSharers kind pid before)) players
            picked <- Players.chooseOne controller source Nothing chosen
            pure (done <> [(Maybe.fromMaybe pid picked, kind)])
  given <-
    Foldable.foldlM
      pick
      []
      ( do
          pid <- players
          kind <- playerKinds before pid
          pure (pid, kind)
      )
  -- CR 701.34a / 608.2f: ONE event, so a kind-free per-permanent or per-player
  -- trigger sees each recipient's kinds together
  -- (data/scenarios/the-great-goblin-pings-once-per-goblin-however-many-kinds-proliferate-adds.json,
  -- data/scenarios/all-will-be-one-joins-a-players-counter-kinds-and-splits-players-under-urzas-armor.json).
  Event.simultaneously $ do
    landed <- Event.putCountersTogether Nothing (CounterCause.ByEffect controller) (fmap (\oid -> (oid, Map.fromList (fmap (\kind -> (kind, 1)) (objectKinds before oid)))) permanents)
    Event.putPlayerCounters (fmap (\pid -> (pid, Map.singleton (CounterCause.ByEffect controller) (Map.fromList (fmap (\(_, kind) -> (kind, 1)) (filter ((== pid) . fst) given))))) (ListUtils.nubOrd (fmap fst given)))
    pure (fmap fst (filter ((> 0) . Foldable.sum . snd) (zip permanents landed)))

-- CR 603.7c: stamp the land an earthbend animated onto the resolving object,
-- for Parun.Engine.Earthbend's delayed ability to capture. A TARGET binding
-- only because Binding.objectSlots reads that field, not a target in
-- CR 115.10a's sense.
bindEarthbentLand :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
bindEarthbentLand resolving land gs =
  let put obj = obj {Object.bindings = Map.insert Binding.earthbentLand (Binding.toObject land) (Object.bindings obj)}
   in gs {GameState.objects = Map.adjust put resolving (GameState.objects gs)}

-- CR 702.165a's grant, expanded as the ability RESOLVES into one ordinary
-- modification per ability the source carries, so what is stored outlives the
-- creature with backup. Every other modification passes through. Several
-- timestamps where the rule states one effect: every part is an APPEND to a
-- layer-6 list, so no board tells them apart.
--
-- Read off the COPIABLE characteristics (CR 707.2, 702.165b), less every
-- ability an effect gave it (CR 702.165c), and as they were when the ability
-- was put on the stack (CR 702.165d; data/scenarios/keyword-trigger's
-- CR 702.165d scenarios), the live read being the fallback.
--
-- A keyword is granted once per written instance, less backup's own family and
-- every keyword printed ABOVE this line. A static ability travels as one
-- GainAbility, the rule abilities (CR 613.11) as one bundle. A REPLACEMENT
-- effect and a PLAYER ability travel likewise, unproven: no printing with
-- backup prints either, nor a special action, which has no arm (Scryfall
-- `keyword:backup`, 2026-09-24).
--
-- CR 603.7: a granted activated or triggered ability's arms carry the delayed
-- ability their name means to the source, so the receiver arms the source's
-- (mirror-style-master-s-backed-up-copies-are-exiled-at-end-of-combat).
--
-- CR 702.1c's grant expands into one GainKeyword per distinct keyword the
-- designator names among the projected keywords of the objects its Filter
-- matches, read now, so the grant outlasts them (Concerted Effort's ruling;
-- concerted-effort-shares-every-landwalk-and-protection-found).
--
-- CR 613.1f: a resolving lend from the battlefield expands into one GainAbility
-- per activated ability each lender has now, CR 305.6 intrinsic ones among
-- them, and one GainLentKeyword per keyword it lends, so the receiver is "with"
-- it (CR 702.1d) and keeps them after the lender leaves
-- (docs/decisions/a-resolving-lend-takes-the-lenders-abilities-as-it-resolves.md).
-- Each is named for the resolving ability (Binding.acquiredFrom), not the
-- lender: CR 607.5 links the pairs one resolution lends and no others, and a
-- once-each-turn ability lent twice is two abilities (Quicksilver Elemental's
-- 2004-10-04 rulings). Each brings its own cost instruction, named alike
-- (CR 602.1b), and its arms carry the delayed ability their name means to the
-- lender (CR 603.7). (quicksilver-elemental-*)
--
-- CR 608.2h: a lend of bound objects (LentCards.Bound) freezes the same way,
-- its lenders the objects the resolution's slots name that its Filter matches,
-- each read for the abilities it has where it is or had as it last existed, a
-- spell as the card it was before it was cast (Havengul Lich's ruling): an
-- Adventure cast lends the creature's abilities (CR 716.4) and a card Yixlid
-- Jailer stripped lends none (CR 613.1f). (havengul-lich-*)
--
-- Unprinted: a resolving lend of the lender's triggered abilities, which the
-- payload can say but nothing here lends; Parun.AbilitySlotLintSpec's "CR
-- 613.1f no card writes a resolving lend of triggered abilities" keeps it out
-- of card data.
expandGrant :: Resolution.Resolution -> GameState.GameState -> Modification.Modification (GrantedAbility.GrantedAbility Card.Type.Card) -> [Modification.Modification (GrantedAbility.GrantedAbility Card.Type.Card)]
expandGrant resolution gs modification = case modification of
  Modification.GainKeywordsAmong designator from among ->
    let holders = case from of
          KeywordHolders.InZone Zone.Battlefield -> Slots.battlefieldMatching resolution gs among
          KeywordHolders.Bound -> Slots.matchingFromAmong resolution gs among (boundObjects resolution gs)
          _ -> Slots.matchingFromAmong resolution gs among (Projection.keywordHolders from (Resolution.source resolution) gs)
        noted = filter (Keyword.designates designator) (Set.toAscList (Projection.notedKeywords from (Resolution.source resolution) gs))
     in fmap Modification.GainKeyword (keywordsNamed designator gs holders <> noted)
  Modification.GainThisAbility -> foldMap (pure . Modification.GainAbility) (thisAbilitySource (Resolution.resolving resolution) gs >>= Projection.thisAbility)
  Modification.GainAbilitiesOfSource (SourceAbilities.Below above) -> sharedByBackup (Resolution.source resolution) (Slots.slotBindings (Resolution.resolving resolution) gs) above gs
  -- CR 702.165d: what the bound ability grants was settled as it was put on the
  -- stack, so one that has left it since is read as it last was (CR 608.2h).
  -- (huge-truck-gains-what-a-countered-backup-ability-would-have-shared)
  Modification.GainAbilitiesOfSource (SourceAbilities.SharedBy slot) -> do
    oid <- Foldable.toList (Map.findWithDefault Set.empty slot (Binding.objectsBySlot (Resolution.legal resolution) (Slots.slotBindings (Resolution.resolving resolution) gs)))
    obj <- Foldable.toList (Foldable.asum [Game.lookupObject oid gs, Map.lookup oid (Snapshots.stackArchive (GameState.snapshots gs))])
    Source.OfTrigger triggered <- [Object.source obj]
    Effect.ModifyTarget grant <- Modal.allEffects (TriggeredAbility.modal (TriggeredAbilitySource.ability triggered))
    Modification.GainAbilitiesOfSource (SourceAbilities.Below above) <- [ModifyTarget.modification grant]
    -- CR 702.165a: only with another creature is anything shared.
    ObjectRef.InSlot aimed <- [ModifyTarget.ref grant]
    Monad.guard (Foldable.any (/= TriggeredAbilitySource.source triggered) (Map.findWithDefault Set.empty aimed (Binding.slotObjects (Object.bindings obj))))
    sharedByBackup (TriggeredAbilitySource.source triggered) (Object.bindings obj) above gs
  Modification.GainCardAbilities (CardAbilities.MkCardAbilities from among _ only loyalty extra)
    | Projection.freezesLend from ->
        let (lenders, lenderOf) = case from of
              LentCards.Bound -> (Slots.matchingFromAmong resolution gs among (boundObjects resolution gs), \oid -> Projection.lenderWithLastKnown (Game.castCardOf oid gs) gs)
              _ -> (Slots.battlefieldMatching resolution gs among, \oid -> Projection.project oid gs)
            named a = a {ActivatedAbility.name = Just (Binding.acquiredFrom (Resolution.resolving resolution) (ActivatedAbility.name a)), ActivatedAbility.restrictions = ActivatedAbility.restrictions a <> extra}
            withDelayed oid a = a {ActivatedAbility.modal = modalCarryingDelayed (ActivatedAbility.name a) (Projection.delayedSnapshotOf oid gs) (ActivatedAbility.modal a)}
            lent oid =
              let pc = lenderOf oid
                  abilities = filter (Projection.lendsKind only loyalty) (Projection.intrinsicManaAbilitiesOf pc <> PC.activatedAbilities pc)
                  keywords = Projection.lentKeywordsOf False extra (Resolution.resolving resolution) pc
               in fmap (Modification.GainAbility . GrantedAbility.Activated . named . withDelayed oid) abilities <> fmap Modification.GainLentKeyword keywords <> fmap (Modification.GainAbility . GrantedAbility.Player) (Projection.lentCostRows (Resolution.resolving resolution) (fmap named abilities) keywords pc)
         in foldMap lent lenders
  _ -> [modification]

-- CR 702.165a / 702.165d: what a backup ability of `source` grants: its
-- non-backup abilities as the ability was put on the stack, which `bindings`
-- keep, less the keywords `above` the backup line.
sharedByBackup :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Set.Set Keyword.Type.Keyword -> GameState.GameState -> [Modification.Modification (GrantedAbility.GrantedAbility Card.Type.Card)]
sharedByBackup source bindings above gs =
  let pc = Projection.withoutExceptedAbilities (Maybe.fromMaybe (Projection.copiableCharacteristics source gs) (Binding.placedSourceCopyOf bindings))
      printedAbove keyword = Set.member keyword above
      activatedCarrying a = a {ActivatedAbility.modal = modalCarryingDelayed (ActivatedAbility.name a) declared (ActivatedAbility.modal a)}
      declared = Projection.delayedSnapshotOf source gs
      triggeredCarrying t = t {TriggeredAbility.modal = modalCarryingDelayed (TriggeredAbility.name t) declared (TriggeredAbility.modal t)}
      granted keyword count
        | Keyword.familyOf keyword == Just KeywordFamily.Backup = []
        | printedAbove keyword = []
        | otherwise = List.genericReplicate count (Modification.GainKeyword keyword)
   in Foldable.concatMap (uncurry granted) (Map.toAscList (PC.keywords pc))
        <> fmap (Modification.GainAbility . GrantedAbility.Activated . activatedCarrying) (PC.activatedAbilities pc)
        <> fmap (Modification.GainAbility . GrantedAbility.Triggered . triggeredCarrying) (PC.triggeredAbilities pc)
        <> fmap (Modification.GainAbility . GrantedAbility.Static) (PC.staticAbilities pc)
        <> ( do
               Monad.guard (PC.ruleAbilities pc /= mempty)
               [Modification.GainAbility (GrantedAbility.Rules (PC.ruleAbilities pc))]
           )
        <> fmap (Modification.GainAbility . GrantedAbility.Replacement) (PC.replacementEffects pc)
        <> fmap (Modification.GainAbility . GrantedAbility.Player) (PC.playerAbilities pc)
        <> fmap (Modification.GainAbility . GrantedAbility.SelfCostReduction) (CastingCosts.costReductions (PC.castingCosts pc))

-- Every object the resolution's slots name.
boundObjects :: Resolution.Resolution -> GameState.GameState -> [ObjectId.ObjectId]
boundObjects resolution gs = Set.toAscList (Slots.effectTargetObjects (Binding.recipientsBySlot (Resolution.legal resolution) (Slots.slotBindings (Resolution.resolving resolution) gs)))

-- CR 702.1c: every keyword the designator names that one of these objects has,
-- each variant once.
keywordsNamed :: KeywordDesignator.KeywordDesignator Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId] -> [Keyword.Type.Keyword]
keywordsNamed designator gs =
  filter (Keyword.designates designator) . Set.toAscList . foldMap (\oid -> Map.keysSet (PC.keywords (Projection.projectWithLastKnown Map.empty oid gs)))

-- CR 603.7 / 613.1f: `modal` with each delayed ability it arms by name carried
-- as the ability named `reader` among `delayed` means it (Projection.carryingDelayed).
modalCarryingDelayed :: Maybe AbilityName.AbilityName -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
modalCarryingDelayed reader delayed = Identity.runIdentity . Children.modalChildren Children.modalLeaves {Children.modalEffect = Identity.Identity . Projection.carryingDelayed reader delayed}

-- CR 614.12: the other permanents that entered in the same event as `oid` (CR
-- 608.2f), which its entry's replacement effects do not see (Ixidron's ruling,
-- 2006-09-25). Read off the log at the drain, since a later member of the batch
-- has not entered when the rewrite queues the effects.
-- (data/scenarios/face-down/cr-614-12-a-creature-entering-beside-ixidron-enters-face-up.json,
-- Parun.TargetPerPlayerSpec's Sepulchral Primordial pair)
enteredBeside :: ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
enteredBeside oid gs = case Game.entryGroup oid gs of
  Nothing -> Set.empty
  Just group ->
    Set.delete oid . Set.fromList $
      do
        logged <- Foldable.toList (Turn.runningLog gs)
        Monad.guard (LoggedEvent.group logged == group)
        Just zc <- [Game.enteredBattlefieldChange (LoggedEvent.event logged)]
        pure (ZoneChange.object zc)

-- | CR 706.8a: note each of these results of a die of `sides` on `target` as a
-- stored result, for the abilities acquired as `acquisition` (CR 607.5). Only a
-- PERMANENT holds stored results.
storeOn :: Acquisition.Acquisition -> ObjectId.ObjectId -> Natural.Type.Natural -> [Natural.Type.Natural] -> GameState.GameState -> GameState.GameState
storeOn acquisition target sides results gs =
  let noted :: Map.Map StoredResult.StoredResult Natural.Type.Natural
      noted = Map.fromListWith (+) (fmap (\result -> (StoredResult.MkStoredResult {StoredResult.sides = sides, StoredResult.value = result}, 1)) results)
      store o =
        if Object.zone o == Zone.Battlefield
          then o {Object.storedResults = Map.insertWith (Map.unionWith (+)) acquisition noted (Object.storedResults o)}
          else o
   in gs {GameState.objects = Map.adjust store target (GameState.objects gs)}

-- | CR 706.1's roll, as the log records it once throwDice's results are
-- settled.
recordRoll :: PlayerId.PlayerId -> Natural.Type.Natural -> [ThrownDie.ThrownDie] -> [Natural.Type.Natural] -> Game.Type.Game ()
recordRoll controller sides throwers results = do
  State.modify' (Event.recordEvent (rolledDice controller results))
  -- CR 706.2's final number, one entry per die the instruction kept, after
  -- every modifier, and never for an ignored roll (CR 706.6). Recorded under
  -- the player who threw the die's final natural result (Pippa, Duchess of
  -- Dice's ruling), and once however often the die was rerolled (Resolute
  -- Veggiesaur's ruling;
  -- resolute-veggiesaur-counts-a-rerolled-die-once). Beside it the natural
  -- result of the die's first roll, under the player who threw it
  -- (docs/decisions/whether-a-natural-20-rerolled-away-was-rolled.md).
  Foldable.for_ (zip throwers results) $ \(ThrownDie.MkThrownDie thrower naturals _, result) -> do
    nth <- State.gets (Game.nextDie thrower)
    cause <- State.gets (Scratch.rollCause . GameState.scratch)
    let settled = DieResult.MkDieResult {DieResult.roller = thrower, DieResult.sides = sides, DieResult.result = result, DieResult.reading = RollReading.FinalResult, DieResult.nth = Just nth, DieResult.cause = cause}
    State.modify' (Event.recordEvent (GameEvent.DieResultSettled settled))
    Foldable.for_ naturals (State.modify' . Event.recordEvent . uncurry (naturalResult sides))
    -- CR 611.2a: before anything else happens (Drop Tower's ruling).
    State.modify' (Expiry.sweep (Expiry.Rolled settled))

-- | CR 706.1: the event of `by` rolling dice that came up `results`: a
-- CountedAct of the highest, and their total
-- (docs/decisions/what-the-result-of-a-roll-of-several-dice-is.md).
rolledDice :: PlayerId.PlayerId -> [Natural.Type.Natural] -> GameEvent.GameEvent
rolledDice by results =
  GameEvent.CountedAct
    CountedAct.MkCountedAct
      { CountedAct.action = PlayerAction.RollDice,
        CountedAct.player = by,
        CountedAct.value = Foldable.foldl' max 0 results,
        CountedAct.total = Just (Foldable.sum results),
        CountedAct.cards = Seq.empty
      }

-- | CR 706.2b: the natural result of a roll by `by` that a reroll replaced.
replacedResult :: Natural.Type.Natural -> PlayerId.PlayerId -> Natural.Type.Natural -> GameEvent.GameEvent
replacedResult sides by face = GameEvent.DieResultSettled DieResult.MkDieResult {DieResult.roller = by, DieResult.sides = sides, DieResult.result = face, DieResult.reading = RollReading.ReplacedResult, DieResult.nth = Nothing, DieResult.cause = Nothing}

-- | CR 706.2: the natural result of one roll by `by` of a die with `sides`
-- sides.
--
-- Unprinted: a natural result's trigger reading what the die was rolled for,
-- which would need the cause here.
naturalResult :: Natural.Type.Natural -> PlayerId.PlayerId -> Natural.Type.Natural -> GameEvent.GameEvent
naturalResult sides by face = GameEvent.DieResultSettled DieResult.MkDieResult {DieResult.roller = by, DieResult.sides = sides, DieResult.result = face, DieResult.reading = RollReading.NaturalResult, DieResult.nth = Nothing, DieResult.cause = Nothing}

-- | CR 614.12a: `act` run with every materialized-but-not-entered permanent out
-- of the battlefield index, put back on the way out, so a cost paid inside a
-- running entry loop can't tap or sacrifice one
-- (cr-614-12a-phyrexian-altar-paying-for-a-reflip-can-t-sacrifice-the-entering-molten-sentry).
-- Unlike Projection.boardAsEntering, they don't return to their origin: a cost
-- reads the board, not a count.
withEnteringHeldOff :: Game.Type.Game a -> Game.Type.Game a
withEnteringHeldOff act = do
  gs <- State.get
  let scratch = GameState.scratch gs
      held = Set.intersection (GameState.battlefield gs) (Set.union (Scratch.enteringBeside scratch) (Map.keysSet (Scratch.enteringSubjects scratch)))
  if Set.null held
    then act
    else do
      State.modify' (\g -> g {GameState.battlefield = Set.difference (GameState.battlefield g) held})
      result <- act
      State.modify' (\g -> g {GameState.battlefield = Set.union (GameState.battlefield g) held})
      pure result

-- | Opens the throw being made (Scratch.throwing), as it shows and over the die
-- or coin at this place, for ActivationRestriction.DuringThrow and
-- Effect.Rethrow while `act` runs, answering beside it which places are to be
-- thrown again and by whom. Closed by dropping it alone: a roll nested in `act`
-- can ask for a throw further out.
withThrowing :: Natural.Type.Natural -> ThrownBeside.ThrownBeside -> Game.Type.Game a -> Game.Type.Game (a, [(Natural.Type.Natural, PlayerId.PlayerId)])
withThrowing place showing act = do
  let set open = State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.throwing = open}})
  scratch <- State.gets GameState.scratch
  let die = do
        oid <- Scratch.thrownFor scratch >>= Recipient.objectOf
        Monad.guard (Set.member oid (Scratch.rerolling scratch))
        pure oid
  set (OpenThrow.MkOpenThrow {OpenThrow.die = die, OpenThrow.place = place, OpenThrow.showing = showing, OpenThrow.askedBy = []} : Scratch.throwing scratch)
  result <- act
  (here, outer) <- State.gets (List.splitAt 1 . Scratch.throwing . GameState.scratch)
  set outer
  pure (result, foldMap OpenThrow.askedBy here)

-- CR 123.6e's "that sticker", on bindSlot's holder. Written only when a sticker
-- was placed, so happenedBetween needs no copy-across.
bindStickerSlot :: ObjectId.ObjectId -> SlotName.SlotName -> StickerRef.StickerRef -> GameState.GameState -> GameState.GameState
bindStickerSlot holder slot ref = overHolderBindings holder (Map.insert slot (Binding.toSticker ref))

-- CR 123.3c: a placement's ticket-cost cap; an unevaluable one is zero.
ticketCapOf :: Resolution.Resolution -> GameState.GameState -> Maybe Quantity.Type.Quantity -> Maybe Natural.Type.Natural
ticketCapOf resolution gs =
  fmap (maybe 0 Integer.toNaturalSaturating . Quantity.evaluateFor (Slots.effectViewOf resolution gs) (Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)) gs (Resolution.resolving resolution) (Resolution.source resolution))

-- CR 607.5: link `entrant` to `source`, for the abilities that came with the
-- one resolving (CR 607.2c, 701.72c); only where the source can read it.
linkEntrant :: ObjectId.ObjectId -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
linkEntrant resolving source entrant gs =
  LinkReaders.recordEntry (EntryLink.MkEntryLink source (Game.readingAcquisition resolving source gs source) resolving) entrant gs

-- CR 603.7c: bind `target` into `slot` of `holder`'s binding environment.
-- `holder` is the object ON THE STACK, never its source: a delayed ability
-- armed later captures from it, and each later effect re-reads it (CR 608.2c).
bindSlot :: ObjectId.ObjectId -> SlotName.SlotName -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
bindSlot holder slot target = overHolderBindings holder (Map.insert slot (Binding.toObject target))

-- bindSlot's plural: bind EVERY object one instruction produced into `slot`
-- (CR 400.7j). Every reader must go through slotGroup: this fills the binding's
-- `objects` field, while `chosen` reads only `target`, where bindSlot's SINGLE
-- object lands.
bindObjectsSlot :: ObjectId.ObjectId -> SlotName.SlotName -> Seq.Seq ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
bindObjectsSlot holder slot targets = overHolderBindings holder (Map.insert slot (Binding.toObjects targets))

-- What a destruction or an edict "put into a graveyard this way", off the
-- funnel's pairs. Bound as a GROUP: slotGroup reads live GameState, where a
-- single binding would have to survive `chosen`.
--
-- Read off the board AFTER the funnel: a CR 614 replacement may send the
-- permanent to exile instead, and then nothing was put into a graveyard this
-- way.
--
-- A token is bound too, being in the graveyard until CR 111.7's state-based
-- action. A reader saying "card" is kept from it by CR 111.8
-- (data/scenarios/board-effect's CR 111.6 case) or by Filter.IsCard.
--
-- Nothing is bound when nothing arrives. "If a CREATURE card is put into a
-- graveyard this way" is the reader's filter, on the card as it is there
-- (CR 109.2a, 400.7;
-- data/scenarios/come-back-wrong-leaves-a-destroyed-mutavault-in-its-owners-graveyard.json).
--
-- EVERY arrival of each permanent, not just the first: a melded permanent
-- becomes two CARDS (CR 713.8c, 713.8e) where Destroy's `slot` counts it as one
-- OBJECT destroyed.
bindBuried :: ObjectId.ObjectId -> SlotName.SlotName -> [(ObjectId.ObjectId, Seq.Seq ObjectId.ObjectId)] -> Game.Type.Game ()
bindBuried resolving slot moved = do
  after <- State.get
  let arrivals = Foldable.concatMap (filter (\oid -> isInAGraveyard oid after) . Foldable.toList . snd) moved
  Monad.unless (Foldable.null arrivals) (State.modify' (bindObjectsSlot resolving slot (Seq.fromList arrivals)))

-- CR 701.21a: the permanents SACRIFICED between two states of one resolution,
-- under their battlefield ids, in log order; not what an instruction named,
-- since one may have been refused (CR 101.2). The funnel records them before
-- any CR 614 redirection, so a permanent exiled instead still counts.
sacrificedBetween :: GameState.GameState -> GameState.GameState -> [ObjectId.ObjectId]
sacrificedBetween before after =
  do
    logged <- Foldable.toList (Seq.drop (Seq.length (TurnRegisters.events (GameState.turn before))) (TurnRegisters.events (GameState.turn after)))
    GameEvent.PermanentSacrificed sacrificed <- [LoggedEvent.event logged]
    pure (PermanentWasSacrificed.permanent sacrificed)

-- Rewrite the holder's bindings wherever it now is: GameState.objects while it
-- is on the stack, and Snapshots.stackArchive once its own instruction has
-- moved it off (CR 201.5, 400.7), where a later clause still reads the slot.
-- Slots.resolvingBindings is the reading side.
--
-- A holder in neither is a permanent whose own replacement moved it (Liliana's
-- Other Contract, exiled in place of a loss): its slots go to
-- GameState.detachedBindings, as bindOrDetach's do, for Effect.runCarrying.
overHolderBindings :: ObjectId.ObjectId -> (Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName Binding.Type.Binding) -> GameState.GameState -> GameState.GameState
overHolderBindings holder f gs =
  let put obj = obj {Object.bindings = f (Object.bindings obj)}
      archive = Snapshots.stackArchive (GameState.snapshots gs)
      detach slots = case f (Maybe.fromMaybe Map.empty slots) of
        bound | Map.null bound -> Nothing
        bound -> Just bound
   in if Map.member holder (GameState.objects gs) || Map.member holder archive
        then
          gs
            { GameState.objects = Map.adjust put holder (GameState.objects gs),
              GameState.snapshots = (GameState.snapshots gs) {Snapshots.stackArchive = Map.adjust put holder archive}
            }
        else gs {GameState.detachedBindings = Map.alter detach holder (GameState.detachedBindings gs)}

-- CR 608.2c: `slot` names an object loop's members on `holder` as a group, a
-- note happenedBetween reads so that clearing or filling it is no act.
noteLoopGroup :: ObjectId.ObjectId -> SlotName.SlotName -> GameState.GameState -> GameState.GameState
noteLoopGroup holder slot gs =
  gs {GameState.bookkeeping = (GameState.bookkeeping gs) {Bookkeeping.loopGroups = Map.insertWith Set.union holder (Set.singleton slot) (Bookkeeping.loopGroups (GameState.bookkeeping gs))}}

-- "Put into a graveyard this way" (CR 701.8a), asked of one CR 400.7
-- incarnation on the board after the funnel ran.
isInAGraveyard :: ObjectId.ObjectId -> GameState.GameState -> Bool
isInAGraveyard oid gs = case Game.lookupObject oid gs of
  Nothing -> False
  Just obj -> Object.zone obj == Zone.Graveyard

-- The default runner for the resolutions the live loop does not drive: a
-- PlaySubgame effect reports a draw and binds nothing. Parun.Engine.Engine
-- passes the real runner (CR 730.1a). (Parun.GameSpec's "an as-enters subgame's
-- winner draws")
noSubgame :: Runner.Runner
noSubgame = Runner.MkRunner {Runner.subgame = pure Result.Drawn, Runner.resolveSpell = \_ -> pure ()}

-- CR 608.2d / 607.2d: the end of the choices `effects` made for their own
-- resolution alone, each put back on `source` as it stood on `before`, the
-- board the ability began resolving on. Such a choice is no "the chosen color"
-- another ability of the source refers to, nor one a later unit of its mana
-- carries; a linked one (ChooseQuality.linked) stands.
-- (data/scenarios/mana-source's Distorting Lens scenario)
--
-- A wildcard: an effect makes no such choice unless it says so here.
endOwnChoices :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> GameState.GameState -> GameState.GameState
endOwnChoices resolving source before effects =
  let acquisition = Game.readingAcquisition resolving source before source
      own effect = case effect of
        Effect.ChooseQuality choice
          | not (ChooseQuality.linked choice) -> Event.restoreQuality (ChooseQuality.quality choice) acquisition source before
        Effect.AddMana addition
          | ManaAddition.choosesColor addition -> Game.restoreChoice Chosen.Colors acquisition source before
        _ -> id
   in \gs -> Foldable.foldr own gs effects

-- Bind the PLAYERS a resolution named into `slot` on `holder`, the object on
-- the stack, never its source.
--
-- A holder that no longer EXISTS writes to GameState.detachedBindings, which
-- `liveBindings` reads back: Map.adjust is silent on a missing key. CR 730.5 is
-- one way there, a wish cast inside a subgame taking the resolving spell's own
-- card; Effect.ExileThisSpell is another (CR 400.7).
--
-- bindPlayersSlot is NOT given the same fallback: CR 118.12a's per-player gate
-- cannot lose its holder.
bindPlayerSlot :: ObjectId.ObjectId -> SlotName.SlotName -> Set.Set PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
bindPlayerSlot holder slot players = bindOrDetach holder slot (Binding.toPlayers players)

-- One binding into `slot` on `holder`, or into GameState.detachedBindings once
-- `holder` names nothing.
bindOrDetach :: ObjectId.ObjectId -> SlotName.SlotName -> Binding.Type.Binding -> GameState.GameState -> GameState.GameState
bindOrDetach holder slot binding gs =
  let put obj = obj {Object.bindings = Map.insert slot binding (Object.bindings obj)}
   in if Map.member holder (GameState.objects gs)
        then gs {GameState.objects = Map.adjust put holder (GameState.objects gs)}
        else gs {GameState.detachedBindings = Map.insertWith Map.union holder (Map.singleton slot binding) (GameState.detachedBindings gs)}

-- The counters a removal can take off each of these permanents, by kind.
removableAmong :: GameState.GameState -> WhichCounters.WhichCounters Keyword.Type.Keyword -> [ObjectId.ObjectId] -> Map.Map ObjectId.ObjectId (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural)
removableAmong gs which candidates = Map.filter (not . Map.null) (Map.fromList (fmap (\candidate -> (candidate, Cost.removableCounters which candidate gs)) candidates))

-- CR 122.1: removableAmong for the players a target slot names. Only a removal
-- of any kind reaches them, a CounterKind being an object's alone.
removableFromPlayers :: GameState.GameState -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> WhichCounters.WhichCounters Keyword.Type.Keyword -> ObjectRef.ObjectRef -> Map.Map PlayerId.PlayerId (Map.Map PlayerCounterKind.PlayerCounterKind Natural.Type.Natural)
removableFromPlayers gs legal which fromRef = case (which, fromRef) of
  (WhichCounters.OfAnyKind, ObjectRef.InSlot slot) ->
    Map.filter (not . Map.null) . Map.fromList $ do
      Recipient.ToPlayer pid <- Set.toList (Map.findWithDefault Set.empty slot legal)
      Just player <- [Map.lookup pid (GameState.players gs)]
      pure (pid, Map.filter (> 0) (Player.counters player))
  _ -> Map.empty

-- CR 608.2d: does this answer divide the total among offered permanents, each
-- one it names getting at least one and no fewer named than the fewest? Naming
-- none hands out nothing (CR 107.1c).
distributes :: Natural.Type.Natural -> Natural.Type.Natural -> NonEmpty.NonEmpty ObjectId.ObjectId -> Map.Map ObjectId.ObjectId Natural.Type.Natural -> Bool
distributes fewest total offered answer =
  (Map.null answer || Foldable.sum answer == total)
    && Natural.length answer >= fewest
    && Foldable.all (> 0) answer
    && Foldable.all (\x -> Foldable.elem x offered) (Map.keys answer)

-- How many counters of the kind each of these objects carries and can lose.
carrying :: GameState.GameState -> CounterKind.CounterKind Keyword.Type.Keyword -> [ObjectId.ObjectId] -> Map.Map ObjectId.ObjectId Natural.Type.Natural
carrying gs kind candidates = Map.filter (> 0) (Map.fromList (fmap (\candidate -> (candidate, Map.findWithDefault 0 kind (CounterRestriction.removable gs candidate))) candidates))

-- CR 608.2c: a loop's bindings joined across its runs, for an instruction after
-- it to name everything the body produced: bindSlot's ONE object lands in
-- `targets` and bindObjectsSlot's batch in `objects`, definitions rather than
-- targets (CR 115.10a). Union for the one and append for the other, which keeps
-- mint order. An `amount` and each member's `perMember` share are SUMMED
-- (plague-of-vermin). No body-defined name populates the remaining fields.
--
-- Where one run bound a batch and another ONE object, the one joins the batch,
-- which is all a reader of the slot is shown
-- (chaos-is-my-plaything-exiles-a-permanent-of-each-opponent-and-each-player-reveals-a-permanent).
joinAcross :: Binding.Type.Binding -> Binding.Type.Binding -> Binding.Type.Binding
joinAcross a b =
  let batched = Foldable.any (Maybe.isJust . Binding.Type.objects) [a, b]
      ones = foldMap Set.toList . Binding.Type.targets
      objectsOf x = if batched then Binding.Type.objects x <> Just (Seq.fromList (Maybe.mapMaybe Recipient.objectOf (ones x))) else Nothing
      targetsOf x = if batched then fmap (Set.filter (Maybe.isNothing . Recipient.objectOf)) (Binding.Type.targets x) else Binding.Type.targets x
   in (Binding.mergeBinding a b)
        { Binding.Type.targets = targetsOf a <> targetsOf b,
          Binding.Type.objects = objectsOf a <> objectsOf b,
          Binding.Type.amount = Foldable.asum [(+) <$> Binding.Type.amount a <*> Binding.Type.amount b, Binding.Type.amount a, Binding.Type.amount b],
          Binding.Type.perMember = Foldable.asum [Map.unionWith (+) <$> Binding.Type.perMember a <*> Binding.Type.perMember b, Binding.Type.perMember a, Binding.Type.perMember b]
        }

-- The joined slots of a loop as one run left them, those it bound differently
-- from what the resolving object held before the first run. Takes the pre-loop
-- state.
producedAcross :: ObjectId.ObjectId -> Set.Set SlotName.SlotName -> GameState.GameState -> GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding
producedAcross resolving across gs0 =
  let bindingsOf gs = maybe Map.empty Object.bindings (Game.lookupObject resolving gs)
      beforeLoop = Map.restrictKeys (bindingsOf gs0) across
   in \gs -> Map.differenceWith (\now before -> if now == before then Nothing else Just now) (Map.restrictKeys (bindingsOf gs) across) beforeLoop

-- The runs producedAcross read, newest first, joined onto the resolving
-- object's bindings.
joinRuns :: ObjectId.ObjectId -> [Map.Map SlotName.SlotName Binding.Type.Binding] -> GameState.GameState -> GameState.GameState
joinRuns resolving runs = overHolderBindings resolving (Map.union (Map.unionsWith joinAcross (reverse runs)))

-- A loop's per-run scope: the slots its body defines put back to what the
-- resolving object held before the first run, so a run that binds nothing does
-- not read what the previous run bound. Takes the pre-loop state; apply the
-- answer before each run.
rescopeRun :: ObjectId.ObjectId -> Set.Set SlotName.SlotName -> GameState.GameState -> GameState.GameState -> GameState.GameState
rescopeRun resolving bodyDefined gs0 =
  let bindingsOf gs = maybe Map.empty Object.bindings (Game.lookupObject resolving gs)
      beforeLoop = Map.restrictKeys (bindingsOf gs0) bodyDefined
   in \gs ->
        gs
          { GameState.objects =
              Map.adjust
                (\o -> o {Object.bindings = Map.union beforeLoop (Map.withoutKeys (Object.bindings o) bodyDefined)})
                resolving
                (GameState.objects gs)
          }

-- CR 608.2c: one player's run of a process each player goes through in turn: it
-- starts from what `bound` held before the first run, and what it binds joins
-- the earlier runs'. Takes the pre-process state.
scopedRun :: ObjectId.ObjectId -> Set.Set SlotName.SlotName -> GameState.GameState -> Game.Type.Game a -> Game.Type.Game a
scopedRun resolving bound gs0 run = do
  let produced = producedAcross resolving bound gs0
  earlier <- State.gets produced
  State.modify' (rescopeRun resolving bound gs0)
  result <- run
  State.modify' (\gs -> joinRuns resolving [produced gs, earlier] gs)
  pure result

-- Bind an amount into `slot` on `resolving`, readable as Quantity.InSlot.
--
-- The holder is the resolving object and never the effect's source, which would
-- lend the number to another of its abilities waiting on the stack (CR 603.12;
-- cr-608-2b-isareth-s-waiting-trigger-judges-its-target-by-the-x-paid-for-it)
-- or to a later resolution whose own instruction was declined (CR 608.2c;
-- cr-608-2c-goblin-bomb-declined-repeats-neither-a-won-flip-nor-a-lost-one),
-- and which is free to leave (CR 113.7a;
-- flameblast-dragon-keeps-its-x-when-sacrificed-to-pay-for-it). A permanent is
-- written only where it is itself the resolving object.
--
-- Where that object has ceased (CR 730.5) the amount goes to
-- GameState.detachedBindings (Parun.OutsideTheGameSpec's Synthetic Subgame
-- Tithe case).
bindAmountSlot :: ObjectId.ObjectId -> SlotName.SlotName -> Natural.Type.Natural -> GameState.GameState -> GameState.GameState
bindAmountSlot resolving slot n = bindOrDetach resolving slot (Binding.toAmount n)

-- CR 119.7 / 119.8: does an effect forbid the gain or loss this delta to a
-- player's life total is?
barsLifeChange :: GameState.GameState -> PlayerId.PlayerId -> Integer -> Bool
barsLifeChange gs pid delta = case compare delta 0 of
  GT -> PlayerEffect.prohibitsGainingLife pid gs
  LT -> PlayerEffect.prohibitsLosingLife LifeLossCause.ByEffect pid gs
  EQ -> False

-- CR 701.12c: the two sides of a life exchange, each with the delta that takes
-- it to the other's previous total. Nothing where the exchange won't happen: a
-- side is gone (CR 701.12a) or can't reach its new total (CR 119.7-8).
lifeExchange :: PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> ExchangeSides.ExchangeSides -> Maybe ((PlayerId.PlayerId, Integer), (PlayerId.PlayerId, Integer))
lifeExchange controller legal gs sides = do
  (this, that) <- case sides of
    ExchangeSides.WithController slot -> case Slots.legalOne slot legal of
      Just (Recipient.ToPlayer other) -> Just (controller, other)
      _ -> Nothing
    ExchangeSides.BetweenTargets slot -> case Slots.legalMany slot legal of
      [Recipient.ToPlayer one, Recipient.ToPlayer two] -> Just (one, two)
      _ -> Nothing
  let lifeOf pid = maybe 0 Player.life (Map.lookup pid (GameState.players gs))
      delta = lifeOf that - lifeOf this
  Monad.guard (not (barsLifeChange gs this delta || barsLifeChange gs that (negate delta)))
  pure ((this, delta), (that, negate delta))

-- CR 119.5 / 701.12c: move a player's life total by a delta, as a loss or a
-- gain through its CR 614.1 funnel, so the total may end up other than the one
-- the effect named.
--
-- `settle` is Event.drawSeries', for draws made in a gain's place. A caller
-- holds them until its whole event has happened (CR 121.7, Event.holdingDraws;
-- data/scenarios/zone-change/cr-121-7-lich-s-draws-*).
--
-- Answers the signed change the total actually made: read off the total, not
-- the funnel's answer, since a CR 614.6 arm writing the replacing event itself
-- leaves the funnel answering 0.
changeLifeByDelta :: Settle.Settle -> PlayerId.PlayerId -> Integer -> Game.Type.Game Integer
changeLifeByDelta settle pid delta =
  let lifeNow = maybe 0 Player.life . Map.lookup pid . GameState.players
   in do
        before <- State.gets lifeNow
        if delta < 0
          then do
            settled <- Event.resolveLifeLoss settle LifeLossCause.ByEffect pid (Integer.toNaturalSaturating (negate delta))
            Event.loseLifeTotal LifeLossCause.ByEffect pid settled
          else do
            settled <- Event.resolveLifeGain settle pid (Integer.toNaturalSaturating delta)
            Event.gainLifeTotal pid settled
        after <- State.gets lifeNow
        pure (after - before)

-- CR 400.11b: where a card a search found outside the game arrives, and whether
-- it is shown (CR 701.23e), for a destination that can take one. Nothing for
-- the rest, which then offers nothing out there: only Invasion of Arcavios and
-- Turtles Forever search outside the game, and Grizzled Huntmaster and Wizened
-- Arbiter choose there (MTGJSON, 2027-01-01); a search sending a card from out there onto the
-- battlefield would refute it.
--
-- Just Nothing arrives nowhere: CR 400.11 keeps the card out there until a
-- later clause brings it in, if one does (Event.holdFound).
outsideArrival :: SearchDestination.SearchDestination -> Maybe (Maybe OutsideDestination.OutsideDestination, Bool)
outsideArrival destination = case destination of
  SearchDestination.RevealThenHand -> Just (Just OutsideDestination.Hand, True)
  SearchDestination.Hand -> Just (Just OutsideDestination.Hand, False)
  SearchDestination.Reveal -> Just (Nothing, True)
  SearchDestination.Stay -> Just (Nothing, False)
  SearchDestination.Battlefield -> Nothing
  SearchDestination.BattlefieldTapped -> Nothing
  SearchDestination.Exile -> Nothing
  SearchDestination.BattlefieldAttachedOrHand -> Nothing
  SearchDestination.BattlefieldAttached -> Nothing
  SearchDestination.RevealThenTop -> Nothing
  SearchDestination.Top {} -> Nothing

-- CR 701.24b: whether the found cards stay in the library, left out of its
-- shuffle, to be put on top after it, and how many cards then go back above
-- them (CR 401.7).
putsOnTop :: SearchDestination.SearchDestination -> Maybe Natural.Type.Natural
putsOnTop destination = case destination of
  SearchDestination.RevealThenTop -> Just 0
  SearchDestination.Top beneath -> Just beneath
  SearchDestination.Battlefield -> Nothing
  SearchDestination.BattlefieldTapped -> Nothing
  SearchDestination.RevealThenHand -> Nothing
  SearchDestination.Exile -> Nothing
  SearchDestination.BattlefieldAttachedOrHand -> Nothing
  SearchDestination.BattlefieldAttached -> Nothing
  SearchDestination.Reveal -> Nothing
  SearchDestination.Stay -> Nothing
  SearchDestination.Hand -> Nothing

-- CR 701.24: whether the search's own sentence shuffles the library it read.
shufflesAfter :: SearchDestination.SearchDestination -> Bool
shufflesAfter destination = case destination of
  SearchDestination.Reveal -> False
  SearchDestination.Stay -> False
  SearchDestination.Battlefield -> True
  SearchDestination.BattlefieldTapped -> True
  SearchDestination.RevealThenHand -> True
  SearchDestination.Exile -> True
  SearchDestination.BattlefieldAttachedOrHand -> True
  SearchDestination.BattlefieldAttached -> True
  SearchDestination.RevealThenTop -> True
  SearchDestination.Top {} -> True
  SearchDestination.Hand -> True

-- Search.differentIn: the cards, in order, that keep the group apart.
differing :: Set.Set DifferentIn.DifferentIn -> GameState.GameState -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
differing axes gs = Event.differingKept (Target.objectDiffering axes gs)

-- Search.sharing: the cards, in order, that hold one value of the trait in
-- common with every card kept ahead of them (CR 205.3i).
sharingKept :: Maybe Trait.Trait -> GameState.GameState -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
sharingKept sharing gs oids = case (sharing, oids) of
  (Just trait, first : rest) ->
    let valuesOf = Cost.sharedValuesOf trait gs
        go held remaining = case remaining of
          [] -> []
          oid : more ->
            let common = Set.intersection held (valuesOf oid)
             in if Set.null common then go held more else oid : go common more
     in first : go (valuesOf first) rest
  _ -> oids

-- Search.descriptions (CR 701.23h): the cards, in order, that can each answer
-- for a distinct description together with every card kept ahead of them.
-- Greedy over the searcher's order is exact, since the cards matchable to
-- distinct descriptions form a transversal matroid: every maximal such set is a
-- largest one. Each check is exhaustive, which the printed descriptions keep
-- small.
matchDescriptions :: (a -> Filter.Type.Filter Keyword.Type.Keyword -> Bool) -> Seq.Seq (Filter.Type.Filter Keyword.Type.Keyword) -> [a] -> [a]
matchDescriptions fits descriptions =
  let indexed = zip [0 :: Int ..] (Foldable.toList descriptions)
      fitting oid = fmap fst (filter (\(_, d) -> fits oid d) indexed)
      go kept oids = case oids of
        [] -> reverse kept
        oid : rest
          | distinctlyAssigned (fmap fitting (oid : kept)) -> go (oid : kept) rest
          | otherwise -> go kept rest
   in if Seq.null descriptions
        then id
        else go []

-- Whether every member can take one of its own options that no other member
-- takes.
distinctlyAssigned :: (Ord v) => [[v]] -> Bool
distinctlyAssigned =
  let go used members = case members of
        [] -> True
        options : more -> Foldable.any (\v -> not (Set.member v used) && go (Set.insert v used) more) options
   in go Set.empty

-- One found card's move, reveal or both (CR 701.23), a member of the search's
-- batch whose board is `asOf`. `counters` are what a card put onto the
-- battlefield enters with (CR 122.6). `siblings` are what the search's earlier
-- finds put onto the battlefield (CR 614.12).
--
-- Answers what Search.slot binds: the incarnations a move minted (CR 400.7),
-- the found card itself where it did not move, and nothing where a move did not
-- happen.
putFound :: Settle.Settle -> ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId -> PlayerId.PlayerId -> PlayerId.PlayerId -> Maybe Recipient.Recipient -> SearchDestination.SearchDestination -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural -> ObjectId.ObjectId -> Game.Type.Game [ObjectId.ObjectId]
putFound settle resolving asOf siblings searcher under subject destination counters cardId =
  -- CR 110.2a: the searcher puts the find there, whoever it enters under.
  let putting = Event.puttingBy (if under == searcher then Nothing else Just searcher)
   in case destination of
        -- Yavimaya Dryad's find enters under its target player
        -- (yavimaya-dryad-puts-its-forest-under-the-target-opponent). The
        -- untapped arm's `under` is always the searcher (Parun.EffectLintSpec).
        SearchDestination.Battlefield -> putting (putOntoBattlefield settle asOf siblings under TapState.Untapped counters cardId)
        SearchDestination.BattlefieldTapped -> putting (putOntoBattlefield settle asOf siblings under TapState.Tapped counters cardId)
        -- The reveal comes FIRST: swapped, CR 400.7 has already ceased `cardId`
        -- and the reveal shows nothing.
        SearchDestination.RevealThenHand -> do
          Event.revealResolving resolving searcher cardId
          Foldable.toList <$> Event.changeZoneInBatchReturning settle asOf cardId Zone.Hand
        -- No reveal (CR 701.23e). CR 607.2a's link is filed by
        -- recordExiledWith, not here.
        SearchDestination.Exile -> Foldable.toList <$> Event.changeZoneInBatchReturning settle asOf cardId Zone.Exile
        SearchDestination.BattlefieldAttached -> attachFound settle asOf siblings searcher subject counters cardId
        -- The arm above, with "Otherwise, reveal the Aura card and put it into
        -- your hand" added.
        --
        -- The OUTER branch asks the SUBJECT's liveness, not attachmentFor's
        -- Nothing: an Aura a LIVE host cannot legally hold stays in the library
        -- (CR 303.4i), while an Aura whose host has gone, or is a player, goes
        -- to its owner's hand (CR 608.2h). No test drives the ORDER of the two
        -- questions.
        SearchDestination.BattlefieldAttachedOrHand -> do
          gs <- State.get
          if maybe False (\host -> Set.member host (GameState.battlefield gs)) (Recipient.objectOf =<< subject)
            then attachFound settle asOf siblings searcher subject counters cardId
            else do
              -- Reveal before the move, as in RevealThenHand.
              Event.revealResolving resolving searcher cardId
              Foldable.toList <$> Event.changeZoneInBatchReturning settle asOf cardId Zone.Hand
        -- CR 701.20b leaves the card in the library.
        SearchDestination.Reveal -> do
          Event.revealResolving resolving searcher cardId
          pure [cardId]
        -- No reveal (CR 701.23e).
        SearchDestination.Stay -> pure [cardId]
        -- The card stays in the library, left out of the Search arm's shuffle,
        -- until the move to the top after it.
        SearchDestination.RevealThenTop -> do
          Event.revealResolving resolving searcher cardId
          pure [cardId]
        -- The same, with no reveal (CR 701.23e;
        -- visibility/cr-701-23e-private-look-cruel-tutor-puts-its-find-on-top-unrevealed).
        SearchDestination.Top {} -> pure [cardId]
        -- No reveal (CR 701.23e).
        SearchDestination.Hand -> Foldable.toList <$> Event.changeZoneInBatchReturning settle asOf cardId Zone.Hand

-- CR 303.4's entry-attached move.
--
-- The seed is the RECIPIENT Attach.attachmentFor produced, never a hand-built
-- ToObject: Sba.stillLegalEnchant compares the (pool, tag) pair, so a
-- mismatched tag would have CR 704.5m bury the Aura. Supplying one at all keeps
-- CR 303.4f's host prompt out of this move.
--
-- CR 110.2a: it enters under the SEARCHER and is judged as the searcher's. No
-- test drives this: every card in data/cards with an attaching search
-- destination searches its controller's own zones.
--
-- An illegal or undefined host leaves an Aura in its current zone (CR 303.4i),
-- and anything else enters unattached (CR 301.5e / 303.4h;
-- data/scenarios/attach's CR 301.5e scenario).
attachFound :: Settle.Settle -> GameState.GameState -> Set.Set ObjectId.ObjectId -> PlayerId.PlayerId -> Maybe Recipient.Recipient -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural -> ObjectId.ObjectId -> Game.Type.Game [ObjectId.ObjectId]
attachFound settle asOf siblings searcher host counters cardId = do
  gs <- State.get
  -- CR 608.2f: judged before any of the finds moved, as the offer was
  -- (aura/cr-303-4f-bruna-puts-rancor-beside-tattoo-ward-onto-herself).
  case Monad.mfilter (Attach.hostStands siblings gs) host >>= \h -> Attach.entryAttachmentFor searcher cardId h (Event.batchBoard cardId (Just asOf) gs) of
    Nothing
      | Set.member (Subtype.Listed ListedSubtype.Aura) (Projection.subtypesOf cardId gs) -> pure []
      | otherwise -> putOntoBattlefield settle asOf siblings searcher TapState.Untapped counters cardId
    Just seed ->
      Foldable.toList
        <$> Event.changeZoneWithCause
          settle
          Nothing
          (Relocation.plain cardId Zone.Battlefield)
            { Relocation.asOf = Just asOf,
              Relocation.batch = siblings,
              Relocation.host = Just seed,
              Relocation.counters = Map.mapKeys EntryCounter.unconditional counters,
              Relocation.under = Just searcher
            }

-- Put a found card onto the battlefield under `controller` (CR 110.2a;
-- Parun.CastSpec's Eternal Dominion cases). It ENTERS tapped, so the tap state
-- rides the move and is no write after it (CR 603.2e).
putOntoBattlefield :: Settle.Settle -> GameState.GameState -> Set.Set ObjectId.ObjectId -> PlayerId.PlayerId -> TapState.TapState -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural -> ObjectId.ObjectId -> Game.Type.Game [ObjectId.ObjectId]
putOntoBattlefield settle asOf siblings controller tapped counters cardId =
  Foldable.toList
    <$> Event.changeZoneWithCause
      settle
      Nothing
      (Relocation.plain cardId Zone.Battlefield)
        { Relocation.asOf = Just asOf,
          Relocation.batch = siblings,
          Relocation.tapped = tapped,
          Relocation.counters = Map.mapKeys EntryCounter.unconditional counters,
          Relocation.under = Just controller
        }

-- `arranger` puts the cards `cards` names back into a pile, `holder`'s library
-- or their side deck of a kind, in an order they state: at the positions those
-- cards already occupy, or moved to a stated end. Nothing for a random order
-- nobody states.
--
-- The pile is REWRITTEN, not funnelled through Event.changeZone: nothing
-- crosses a zone boundary (CR 701.20d / 701.20e's new objects come after,
-- Event.reorderLibrary).
--
-- Asked at two or more cards (CR 401.4). They are taken in PILE order (top
-- first), which is what the prompts' indices mean;
-- Prompt.ArrangeLibraryArrivals reads from the stated end inward. A card that
-- has left the pile since is not among them.
arrangeInLibrary :: Maybe PlayerId.PlayerId -> [ObjectId.ObjectId] -> Maybe LibraryPosition.LibraryPosition -> (Maybe SideDeck.SideDeck, PlayerId.PlayerId) -> Game.Type.Game ()
arrangeInLibrary arranger cards end (deck, holder) = do
  gs <- State.get
  let whole = maybe (Game.zoneMembers Zone.Library holder gs) (\kind -> Game.sideDeckOf kind holder gs) deck
      moving = filter (\oid -> Foldable.elem oid cards) whole
      rest = filter (\oid -> Foldable.notElem oid moving) whole
      batch = if end == Just LibraryPosition.Bottom then reverse moving else moving
      prompt pid = case end of
        Nothing -> Prompt.ArrangeLibraryCards (Decide.deciderFor pid gs) pid batch
        Just position -> Prompt.ArrangeLibraryArrivals (Decide.deciderFor pid gs) pid position batch
      -- No arranger is text stating a random order.
      ask = case arranger of
        Just pid -> Game.permute batch <$> Game.choose (prompt pid)
        Nothing -> Game.honourShuffle batch <$> Game.ask (Prompt.Shuffle batch)
  arranged <- if Foldable.length moving > 1 then ask else pure batch
  let order = case end of
        Nothing -> refill whole moving arranged
        Just LibraryPosition.Top -> arranged <> rest
        Just LibraryPosition.Bottom -> rest <> reverse arranged
      write = case deck of
        Nothing -> Event.reorderLibrary holder moving order
        Just kind -> Game.overSideDecks kind (Map.insert holder (Seq.fromList order))
  Monad.when (Foldable.length moving > (if Maybe.isJust end then 0 else 1)) (State.modify' write)

-- The pile a card lies in, as arrangeInLibrary names one: its owner's library,
-- or the side deck holding it, whose holder may not be its owner (CR 901.15c).
pileOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Maybe SideDeck.SideDeck, PlayerId.PlayerId)
pileOf oid gs = case Game.lookupObject oid gs of
  Just obj
    | Object.zone obj == Zone.Library -> Just (Nothing, Object.owner obj)
  _ ->
    Maybe.listToMaybe
      ( do
          (kind, decks) <- Map.toList (GameState.sideDecks gs)
          (holder, pile) <- Map.toList decks
          Monad.guard (Foldable.elem oid pile)
          pure (Just kind, holder)
      )

-- Put `ordered` back at the positions `moving` occupies in `whole`.
-- Precondition: `ordered` is a permutation of `moving`.
refill :: [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
refill whole moving ordered =
  let step remaining oid = case (Foldable.elem oid moving, remaining) of
        (True, next : rest) -> (rest, next)
        _ -> (remaining, oid)
   in snd (Traversable.mapAccumL step ordered whole)

-- CR 701.25a: one player's surveil DECISION: the cards kept on top, the rest of
-- the library, and the cards bound for the graveyard. Nothing for an empty
-- library (CR 701.25d). A one-card library is still asked.
decideSurveil :: Integer -> PlayerId.PlayerId -> Game.Type.Game (PlayerId.PlayerId, Maybe ([ObjectId.ObjectId], [ObjectId.ObjectId], [ObjectId.ObjectId]))
decideSurveil n pid = do
  gs <- State.get
  let (looked, beneath) = Event.topCards n pid gs
  if Foldable.null looked
    then pure (pid, Nothing)
    else do
      Foldable.traverse_ (Event.look pid) looked
      answer <- Game.choose (Prompt.ChooseSurveil (Decide.deciderFor pid gs) pid looked)
      let (toGraveyard, onTop) = Event.splitLooked looked answer
      pure (pid, Just (onTop, beneath, toGraveyard))

-- One decided surveil's move. The first card named ends up deepest (CR 404.1);
-- that order is the player's already (CR 404.3), so the scope must not ask for
-- it again (Event.arrangedAlready). Answers the ids the graveyard moves ARRIVED
-- at (CR 400.7), in that order.
applySurveil :: Settle.Settle -> (PlayerId.PlayerId, Maybe ([ObjectId.ObjectId], [ObjectId.ObjectId], [ObjectId.ObjectId])) -> Game.Type.Game [ObjectId.ObjectId]
applySurveil settle (pid, decision) = fmap Foldable.fold . Traversable.for decision $ \(onTop, beneath, toGraveyard) -> do
  State.modify' (Event.reorderLibrary pid onTop (onTop <> beneath))
  -- ONE event (CR 608.2f) on ONE board, and one CR 401.4 scope for a redirect
  -- into a library.
  Event.simultaneously $ do
    before <- State.get
    arrived <- traverse (\c -> Event.removing Removal.Surveil c (Event.changeZoneInBatchReturning settle before c Zone.Graveyard)) toGraveyard
    State.modify' (Event.arrangedAlready (Foldable.fold arrived))
    pure (Foldable.toList (Foldable.fold arrived))

-- CR 701.29a: one player's fateseal. TWO choices, both the fatesealer's and in
-- this order: which opponent, then how to split; the library's owner is asked
-- neither. The look is the fatesealer's alone.
fatesealOne :: ObjectId.ObjectId -> Integer -> PlayerId.PlayerId -> Game.Type.Game ()
fatesealOne source n pid = do
  gs <- State.get
  victim <- Players.chooseOne pid source Nothing (Players.offer pid gs PlayerRelation.Opponent)
  Foldable.for_ victim $ \owner -> do
    -- Re-read, a prompt having yielded.
    chosen <- State.get
    let (looked, beneath) = Event.topCards n owner chosen
        decided = case looked of
          [] -> False
          [_] -> Foldable.any (\x -> Game.isCardObject x chosen) beneath
          _ -> True
    Foldable.traverse_ (Event.look pid) looked
    Monad.when decided $ do
      answer <- Game.choose (Prompt.ChooseFateseal (Decide.deciderFor pid chosen) pid owner looked)
      let (toBottom, onTop) = Event.splitLooked looked answer
      State.modify' (Event.reorderLibrary owner looked (onTop <> beneath <> toBottom))

-- CR 701.30b / 701.30c: the controller chooses an opponent, and the two of them
-- clash. `named` is the players a card names instead, and nobody is chosen;
-- several clash at once
-- (docs/decisions/whether-clash-with-each-opponent-is-one-clash.md), and a
-- named player who has left leaves the controller clashing alone
-- (docs/decisions/whether-you-clash-with-a-player-who-has-left.md). Answers 1
-- where the CONTROLLER won the clash and 0 otherwise, beside the players
-- clashed with and the winner with the card they revealed, where it now lies.
--
-- Every card is revealed before any player is asked, and the moves come after
-- every decision (CR 701.30c). An EMPTY library reveals nothing and cannot win
-- (CR 701.30d).
clash :: Resolution.Resolution -> Maybe [PlayerId.PlayerId] -> Game.Type.Game (Natural.Type.Natural, [PlayerId.PlayerId], Maybe (PlayerId.PlayerId, ObjectId.ObjectId))
clash resolution named = do
  gs <- State.get
  with <- case named of
    Just pids -> pure (Just pids)
    Nothing -> fmap (fmap List.singleton) (Players.chooseOne (Resolution.controller resolution) (Resolution.source resolution) Nothing (Players.offer (Resolution.controller resolution) gs PlayerRelation.Opponent))
  case with of
    -- Every other seat has left (CR 104.2a).
    Nothing -> pure (0, [], Nothing)
    Just opponents -> do
      -- Re-read, a prompt having yielded.
      before <- State.get
      let clashers = filter (\pid -> Foldable.elem pid (Resolution.controller resolution : opponents)) (Game.apnapOrder before)
          topOf pid = case Game.cardsIn Zone.Library pid before of
            top : _ -> Just (pid, top)
            [] -> Nothing
          revealed = Maybe.mapMaybe topOf clashers
      Foldable.traverse_ (uncurry (Event.revealResolving (Resolution.resolving resolution))) revealed
      -- CR 701.30d: compared as the cards were revealed, read once so no
      -- player's choice can move it.
      shown <- State.get
      let -- CR 202.3a's 0 for a card with no mana cost, which is also what
          -- Filter.manaValue answers for one; the fallback is unreachable, every
          -- id here coming out of a library.
          manaValueOf oid = Maybe.fromMaybe 0 (Filter.manaValue (Projection.viewOfObject oid shown))
          valued = fmap (Bifunctor.second manaValueOf) revealed
          wonBy who = case lookup who valued of
            Nothing -> False
            Just value -> Foldable.all ((value >) . snd) (filter ((/= who) . fst) valued)
      decisions <- case revealed of
        [] -> pure Seq.empty
        first : rest -> do
          let public = first :| rest
          -- CR 101.4b: each decider is shown the decisions made before theirs.
          let decide made (pid, top) = do
                asked <- State.get
                -- A revealed card that is the whole library is already at both
                -- ends, so nothing is asked.
                let alone = Foldable.length (Game.cardsIn Zone.Library pid asked) <= 1
                    earlier = fmap (\(who, _, at) -> (who, at)) made
                position <-
                  if alone
                    then pure LibraryPosition.Top
                    else Game.choose (Prompt.ChooseClash (Decide.deciderFor pid asked) pid (Resolution.source resolution) top public earlier)
                pure (made |> (pid, top, position))
          Foldable.foldlM decide Seq.empty revealed
      Foldable.for_ decisions $ \(pid, top, position) ->
        Monad.when (position == LibraryPosition.Bottom) $ do
          moving <- State.get
          let whole = Game.zoneMembers Zone.Library pid moving
          State.modify' (Event.reorderLibrary pid [top] (filter (/= top) whole <> [top]))
      -- Each of them clashed, an empty library included
      -- (docs/decisions/whether-a-player-with-an-empty-library-clashes.md).
      -- Recorded after the moves: a "whenever you clash" ability triggers after
      -- the clash ends.
      Foldable.for_ clashers $ \pid -> do
        let wonIt = wonBy pid
        State.modify' (Event.recordEvent (GameEvent.CountedAct (CountedAct.MkCountedAct PlayerAction.Clash pid (if wonIt then 1 else 0) Nothing Seq.empty)))
        Monad.when wonIt (State.modify' (Event.recordAct PlayerAction.WinClash pid))
      -- CR 701.20d: a winning card put on the bottom is a new object there.
      after <- State.get
      let landed (pid, top, position) = case position of
            LibraryPosition.Bottom -> Maybe.fromMaybe top (Maybe.listToMaybe (reverse (Game.zoneMembers Zone.Library pid after)))
            LibraryPosition.Top -> top
          winning = Foldable.find (\(pid, _, _) -> wonBy pid) decisions
      pure (if wonBy (Resolution.controller resolution) then 1 else 0, opponents, fmap (\seat@(pid, _, _) -> (pid, landed seat)) winning)

-- CR 701.44a: one permanent's explore. The controller comes from LAST KNOWN
-- INFORMATION (CR 701.44c), so a permanent already gone still explores; its
-- counter then lands on nothing while the reveal and the choice still happen
-- (CR 701.44b).
--
-- The revealed card is read through its CR 613 projection, so a type change
-- reaches it in the library.
exploreOne :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game ()
exploreOne settle resolving = exploreSpent settle resolving Set.empty

-- exploreOne, offered to none of the rows in `spent` (CR 614.5).
exploreSpent :: Settle.Settle -> ObjectId.ObjectId -> Set.Set CandidateId.CandidateId -> ObjectId.ObjectId -> Game.Type.Game ()
exploreSpent settle resolving spent oid = do
  let grow pid = Monad.void (Event.putCounters (CounterCause.ByEffect pid) oid CounterKind.PlusOnePlusOne 1)
  known <- State.get
  -- CR 614.1a: the explore is one replaceable instruction
  -- (twists-and-turns-scries-before-a-creature-you-control-explores).
  settled <- Traversable.for (Projection.controllerWithLastKnown oid known) $ \controller ->
    Event.applyReplacementsFully settle Nothing Set.empty Map.empty spent (ProposedEvent.WouldPerform PlayerInstruction.Explore (Just oid) controller 1)
  let performed = do
        outcome <- settled
        (pid, times) <- LoopOutcome.event outcome >>= Replacement.asPerformed PlayerInstruction.Explore
        pure (pid, times, LoopProgress.applied (LoopOutcome.progress outcome))
  case performed of
    -- An id nothing was ever filed under.
    Nothing -> pure ()
    -- Each is an explore of its own, which the rows not yet applied may
    -- replace:
    -- docs/decisions/whether-twists-and-turns-replaces-each-of-topography-trackers-explores.md.
    Just (_, times, applied)
      | times /= 1 -> Monad.void (inTurn (List.genericReplicate times (exploreSpent settle resolving applied oid)))
    Just (pid, _, _) -> do
      gs <- State.get
      revealed <- case Game.cardsIn Zone.Library pid gs of
        [] -> Nothing <$ grow pid
        top : _ -> do
          Event.revealResolving resolving pid top
          after <- State.get
          let isLand = Set.member CardType.Land (Filter.cardTypes (Projection.viewOfObject top after))
          if isLand
            then Event.changeZone settle top Zone.Hand
            else do
              grow pid
              asked <- State.get
              decision <- Game.choose (Prompt.ChooseExplore (Decide.deciderFor pid asked) pid oid top)
              Monad.when (decision == OptionalDecision.Exercises) $ do
                -- CR 603.8: the counter is on it before the card moves.
                State.modify' Trigger.fileBoards
                Event.changeZone settle top Zone.Graveyard
          -- The card as it was revealed (Nicanzil, Current Conductor's ruling
          -- of 2023-11-10).
          pure (Just (Revealed.MkRevealed pid top RevealCause.Ordinary (Projection.projectShown top after)))
      -- CR 701.44b: the permanent explores once the whole of CR 701.44a is
      -- done, so this comes after every branch above, and outside the library
      -- case, since it fires even when the actions were impossible. An empty
      -- library revealed neither a land card nor a nonland card.
      State.modify' (Event.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Explore oid revealed Nothing [pid] Nothing)))

-- Steps an instruction performs one after another (CR 701.34a, 701.44d,
-- 701.50c), the board filed between them for CR 603.4 and CR 603.8
-- (data/scenarios/between-instructions's CR 701 scenarios). The last one's is
-- filed as the instruction ends.
inTurn :: [Game.Type.Game a] -> Game.Type.Game [a]
inTurn steps = case steps of
  [] -> pure []
  first : rest -> (:) <$> first <*> traverse (State.modify' Trigger.fileBoards *>) rest

-- CR 701.50d: one permanent's connive N. The controller comes from last known
-- information (CR 701.50b), so a permanent already gone still connives, and the
-- counters land on nothing.
--
-- CR 701.50e: connive 0 is not a connive, so none of CR 701.50f's event
-- (Parun.CardTriggerSpec's Spymaster's Vault group).
--
-- "Nonland" is asked of each card the discard funnel MINTED, through its CR 613
-- projection: the hand incarnation is gone by then. A card discarded unrevealed
-- into a hidden zone is no nonland card (CR 701.9c;
-- docs/decisions/whether-a-hidden-discard-is-a-nonland-card.md;
-- hypnotic-grifter-gets-no-counter-*).
conniveOne :: Settle.Settle -> Natural.Type.Natural -> ObjectId.ObjectId -> Game.Type.Game ()
conniveOne settle proposed oid = Monad.when (proposed > 0) $ do
  gs <- State.get
  -- CR 614.1a: the connive is one replaceable instruction, settled before the
  -- draw inside it (CR 616.1g;
  -- leader-super-genius-draws-before-a-creature-you-control-connives).
  settled <- Traversable.for (Projection.controllerWithLastKnown oid gs) $ \controller ->
    Event.applyReplacementsIn settle Nothing Set.empty Set.empty (ProposedEvent.WouldPerform PlayerInstruction.Connive (Just oid) controller proposed)
  Foldable.for_ (Monad.join settled >>= Replacement.asPerformed PlayerInstruction.Connive) $ \(pid, n) -> Monad.when (n > 0) $ do
    -- CR 121.2a: the N-card draw is one replaceable instruction, `settle` run
    -- between its draws (CR 614.11a).
    Event.drawInstruction settle DrawKind.Other Set.empty pid n
    drawn <- State.get
    let held = Game.cardsIn Zone.Hand pid drawn
    -- N however many cards the draw actually delivered (CR 701.50d).
    chosen <-
      if n >= Natural.length held
        -- CR 609.3: discarding the whole hand is forced.
        then pure held
        else do
          -- CR 701.9b. The hand is LARGER than N here, so every omitted card is
          -- one the player could have discarded.
          answer <- Game.choose (Prompt.ChooseDiscard (Decide.deciderFor pid drawn) pid held n Seq.empty)
          let valid = ListUtils.nubOrd (filter (\c -> Foldable.elem c held) answer)
              filler = filter (\c -> Foldable.notElem c valid) held
          pure (List.genericTake n (valid <> filler))
    cause <- State.gets Event.resolvingDiscardCause
    moved <- Event.simultaneously (fmap (Foldable.concatMap Foldable.toList) (traverse (Event.discardReturning settle cause Nothing pid) chosen))
    after <- State.get
    let nonland c = Count.findableAfterMove after c && not (Set.member CardType.Land (Filter.cardTypes (Projection.viewOfObject c after)))
        grown = Natural.length (filter nonland moved)
    Monad.when (grown > 0) $ do
      -- CR 603.8: the cards are discarded before the counters go on.
      State.modify' Trigger.fileBoards
      Monad.void (Event.putCounters (CounterCause.ByEffect pid) oid CounterKind.PlusOnePlusOne grown)
    -- CR 701.50f: after every step above, and even where they were impossible.
    State.modify' (Event.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Connive oid Nothing Nothing [] Nothing)))

-- CR 702.26e: the objects a resolving effect that changes characteristics or
-- control freezes (CR 611.2c), less every phased-out permanent, even one it
-- names specifically (data/scenarios/phasing's CR 702.26e scenarios), and every
-- id that has left its zone (CR 400.7;
-- data/scenarios/kain-traitorous-dragoon-gone-before-its-trigger-resolves-gives-no-cards-treasures-or-life-loss.json).
-- A card intensifying itself is no exception:
-- docs/decisions/whether-a-card-that-has-moved-still-intensifies.md.
frozenAffected :: GameState.GameState -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
frozenAffected gs = filter (\oid -> Map.member oid (GameState.objects gs) && not (Phasing.isPhasedOut oid gs))

-- CR 613.1b / 611.2c: install a layer-2 control effect giving `recipient` the
-- objects `ref` names, for `duration`. `mSlot` takes the objects the stored
-- effect affects (CR 608.2c), `recipient`'s own among them (the Mob Rule ruling
-- of 2014-11-24). `board` is the one the action began on, which names the
-- objects and says what bars them (CR 608.2f).
-- (data/scenarios/mob-rule-untaps-and-hastes-every-big-creature-alices-own-included.json)
installControl :: Resolution.Resolution -> PlayerId.PlayerId -> Duration.Duration -> ObjectRef.ObjectRef -> Maybe SlotName.SlotName -> GameState.GameState -> GameState.GameState -> GameState.GameState
installControl resolution recipient duration ref mSlot board gs =
  case controllable recipient board (frozenAffected gs (Slots.objectRefObjects resolution board ref)) of
    [] -> gs
    targets
      -- CR 800.4b: a recipient read relative to `controller` is baked at
      -- trigger time (CR 113.8), and CR 800.4a's exile has already run and does
      -- not run again, so without this guard the permanent would sit controlled
      -- by a player not in the game.
      | Foldable.notElem recipient (Game.stillPlaying gs) -> gs
      -- CR 611.2b: armed against `legal`, not `chosen`, so a slot CR 608.2b has
      -- emptied never starts the duration.
      | otherwise -> case Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) duration gs of
          -- CR 611.2b: the duration never started.
          Nothing -> gs
          -- CR 302.6 re-Sicks what moved once the action is over
          -- (observeAction).
          Just expiry -> objectsBound (Resolution.resolving resolution) mSlot targets (Cost.storeControl (Resolution.source resolution) recipient expiry targets gs)

-- CR 608.2f / 613.7b: the control effects stored since `before`, by one action
-- taken for several members at once, are one effect at one timestamp, so that
-- layerTwo applies them together (CR 613.8a).
asOneControlEffect :: GameState.GameState -> GameState.GameState -> GameState.GameState
asOneControlEffect before gs =
  let least = Bookkeeping.nextTimestamp (GameState.bookkeeping before)
      stamp eff
        | ContinuousEffect.timestamp eff >= least, Projection.layer (ContinuousEffect.modification eff) == Layer.Control = eff {ContinuousEffect.timestamp = least}
        | otherwise = eff
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.continuousEffects = fmap stamp (StoredEffects.continuousEffects (GameState.stored gs))}}

-- What an action's events end, return or start a clock on, observed before the
-- next action reads the board (CR 608.2c). Nothing while an event is open: the
-- members of one action act simultaneously (CR 608.2f), so a board partway
-- through never exists, and whoever closes the event observes
-- (data/scenarios/the-fall-of-lord-konda-*). `resolving` is
-- Expiry.sweepConditional's.
--
-- Repeated until nothing more ends or returns, since each can end another. Done
-- as no effect of `resolving` (Event.causedBy): CR 610.3's and 610.4's second
-- effects are the first one's, and CR 800.4c's exile is a rule's.
observeAction :: Settle.Settle -> Maybe ObjectId.ObjectId -> Game.Type.Game ()
observeAction settle resolving = do
  open <- State.gets Event.eventOpen
  let observe = do
        -- CR 611.2b: BEFORE the samples below, so the control an ended duration
        -- handed back is observed.
        State.modify' HighMark.sampleStack
        swept <- Expiry.sweepConditional PlayerEffect.settling resolving
        State.modify' (WaitingPeriod.sample resolving)
        -- CR 702.145c/d/f/g: "any time", so a daybound permanent the next
        -- action removes has made it day; then CR 701.27i's effects
        -- (data/scenarios/daytime's Flash scenario).
        settling <- State.gets Projection.projectAll
        dayNight <- Daytime.settle settling
        Monad.when dayNight (Settle.queued settle)
        -- CR 702.131b / 702.195a: "any time you control", so the next action
        -- finds the mark this one earned (data/scenarios/player-designation's
        -- Ocelot Pride scenario).
        pcs <- if dayNight then State.gets Projection.projectAll else pure settling
        designated <- (||) <$> PlayerDesignation.settle pcs <*> HighMark.sampleWayBehind pcs
        -- CR 704.5k: BEFORE the returns below put anything down
        -- (cr-704-5k-of-two-world-enchantments-eureka-puts-down-in-turn-the-later-stays).
        Sba.sampleWorldSince =<< if designated then State.gets Projection.projectAll else pure pcs
        -- CR 800.4c.
        orphaned <- Departure.exileOrphanedByEndedControl
        -- CR 603.2 / 603.10d: the control change itself.
        Monad.void Event.sampleControl
        -- CR 302.6.
        Monad.void Summoning.checkControlContinuity
        -- CR 506.4: BEFORE the board is filed
        -- (glyph-of-life-gains-nothing-from-a-fighting-attacker-that-just-returned-to-its-owner).
        State.modify' Combat.removeChanged
        -- CR 702.95e: a pair broken now is unpaired for good.
        unpaired <- Soulbond.endWhenBroken
        -- CR 701.54a: so is a Ring-bearer another player gained control of.
        Monad.void Ring.endOnControlChange
        -- CR 610.3 / 610.4: AFTER the samples above of the board that event
        -- left.
        --
        -- Not while a permanent is entering: what its entry does is part of
        -- that event (CR 603.6d), so the return follows the entry, and what
        -- comes back can't replace it (CR 614.4;
        -- cr-610-3-an-orb-of-dreams-freed-by-overlaid-terrain-s-sacrifice-does-not-tap-the-terrain).
        entering <- State.gets (not . Map.null . Scratch.enteringSubjects . GameState.scratch)
        returned <- if entering then pure False else MoveDuration.returnDue settle
        phasedIn <- if entering then pure False else State.state Phasing.phaseInDue
        -- CR 104.2b: a win waited for, or one an effect no longer precludes.
        beaten <- Departure.settleWins
        Monad.when (swept || dayNight || designated || orphaned || unpaired || returned || phasedIn || beaten) observe
  Monad.unless open (Event.causedBy Nothing observe)

-- CR 101.2: `oids` less what `gainer` can't gain control of.
controllable :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
controllable gainer gs oids =
  let barred = ObjectRestriction.uncontrollable gainer oids gs
   in filter (\oid -> Set.notMember oid barred) oids

-- CR 701.14: the creatures each of a fight's slots offers it, with their
-- powers, one apiece unless the fight is `paired`. A side left empty means no
-- fight.
--
-- CR 701.14b is a guard on the PAIR: one missing creature, or an illegal target
-- (CR 608.2b), stops both. Both powers are read off the SAME pre-effect state
-- (CR 701.14a).
--
-- CR 608.2h: Hop.Host is read HERE, as the effect is applied, so "equipped
-- creature" is whatever the Equipment is attached to now, or was as it left
-- (CR 113.7a).
-- (data/scenarios/novel-nunchaku-moved-in-response-its-new-creature-fights.json)
fightSides :: ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Fight.Fight -> GameState.GameState -> ([(ObjectId.ObjectId, Integer)], [(ObjectId.ObjectId, Integer)])
fightSides resolving legal (Fight.MkFight firstSlot secondSlot firstHop _ paired) gs =
  let fighter hop named = do
        oid <- case hop of
          Hop.Itself -> Just named
          Hop.Host -> Game.hostWithLastKnown named gs
        Monad.guard (Set.member oid (GameState.battlefield gs))
        Monad.guard (Projection.isCreatureOf oid gs)
        power <- Projection.powerOf oid gs
        pure (oid, power)
      single hop slot = fighter hop =<< Recipient.objectOf =<< Slots.legalOne slot legal
      -- A paired fight's slot names a group, or the targets its slot holds;
      -- each member that can fight now (CR 701.14b) is offered for a pair.
      group hop slot =
        let named = maybe (Maybe.mapMaybe Recipient.objectOf (Slots.legalMany slot legal)) Foldable.toList (Slots.slotGroup slot resolving gs)
         in Maybe.mapMaybe (fighter hop) (ListUtils.nubOrd named)
      -- One slot named as both holds the pair itself, and a slot left holding
      -- one creature leaves it no pair (CR 701.14b;
      -- data/scenarios/rivals-duel-deals-no-damage-to-or-by-a-lone-survivor.json).
      both slot = case ListUtils.nubOrd (Maybe.mapMaybe Recipient.objectOf (Slots.legalMany slot legal)) of
        [one, two] -> (,) <$> fighter Hop.Itself one <*> fighter Hop.Itself two
        _ -> Nothing
      pair =
        if firstSlot == secondSlot
          then both firstSlot
          else (,) <$> single firstHop firstSlot <*> single Hop.Itself secondSlot
   in if paired
        then (group firstHop firstSlot, group Hop.Itself secondSlot)
        else unzip (Maybe.maybeToList pair)

-- CR 701.12a / 701.12b: the two sides a control exchange runs between, each its
-- objects and their one controller now, or Nothing where the exchange does
-- nothing.
exchangeSides :: Resolution.Resolution -> ControlSides.ControlSides -> GameState.GameState -> Maybe (([ObjectId.ObjectId], PlayerId.PlayerId), ([ObjectId.ObjectId], PlayerId.PlayerId))
exchangeSides resolution sides gs =
  let -- CR 702.26b / 701.12a: a permanent off the battlefield is no side, whichever arm
      -- named it. A slot that is no target gets no CR 608.2b re-check, and
      -- Projection.controllerOf still answers for a phased-out permanent
      -- (confusion-in-the-ranks-exchanges-nothing-when-the-entering-permanent-phases-out).
      --
      -- A spell is a side while it is on the stack and none once it has left
      -- (Perplexing Chimera's rulings of 2014-02-01; perplexing-chimera-*,
      -- sudden-substitution-*).
      side oid
        | Set.member oid (GameState.battlefield gs) || Game.zoneOf oid gs == Just Zone.Stack = fmap ((,) oid) (Projection.controllerOf oid gs)
        | otherwise = Nothing
      -- A target slot's CR 608.2b-legal recipients, or the group earlier
      -- instructions bound (CR 608.2c).
      named slot = Set.toList (Map.findWithDefault Set.empty slot (Binding.objectsBySlot (Resolution.legal resolution) (Slots.slotBindings (Resolution.resolving resolution) gs)))
      single (oid, pid) = ([oid], pid)
      -- A group side: nonempty, all under one controller.
      group oids = case traverse side oids of
        Just ((oid, pid) : rest) | Foldable.all ((== pid) . snd) rest -> Just (oid : fmap fst rest, pid)
        _ -> Nothing
      twoSides = case sides of
        ControlSides.WithinSlot slot -> case named slot of
          [one, two] -> (,) <$> fmap single (side one) <*> fmap single (side two)
          _ -> Nothing
        -- CR 113.7's source object through Filter.IsSource, not Object.source:
        -- a permanent that is a COPY of Avarice Totem is the side, not the
        -- card. A source no longer on the battlefield matches nothing
        -- (CR 701.12a). A slot naming the source itself is refused by the
        -- controller test below (CR 701.12b).
        ControlSides.WithSource slot ->
          case (Slots.battlefieldMatching resolution gs Filter.Type.IsSource, named slot) of
            ([self], [other]) -> (,) <$> fmap single (side self) <*> fmap single (side other)
            _ -> Nothing
        -- Groups of unequal size still exchange, and an empty one exchanges
        -- nothing
        -- (docs/decisions/whether-cultural-exchanges-unequal-groups-exchange.md).
        ControlSides.BetweenSlots (ControlSlots.MkControlSlots one two) ->
          (,) <$> group (named one) <*> group (named two)
        -- A side with no permanent is still one, as an empty zone is
        -- (docs/decisions/whether-an-exchange-of-all-permanents-needs-some-on-each-side.md).
        ControlSides.AllWithController slot -> case Slots.legalOne slot (Resolution.legal resolution) of
          Just (Recipient.ToPlayer other) ->
            let whole pid = (Projection.controls pid gs, pid)
             in Just (whole (Resolution.controller resolution), whole other)
          _ -> Nothing
      -- CR 101.2 / 701.12a: a side the other side's controller can't gain
      -- control of leaves the exchange incomplete.
      barred (oids, _) (_, to) = not (Set.null (ObjectRestriction.uncontrollable to oids gs))
   in case twoSides of
        -- CR 701.12b (data/scenarios/board-effect's Switcheroo scenarios).
        Just pair@(one@(_, first), two@(_, second))
          | first /= second && not (barred one two) && not (barred two one) -> Just pair
        _ -> Nothing

-- CR 608.2d: the seats a branch's own questions are offered to: all of them
-- where the clause names no sibling, else those that announced it.
announcedOnly :: Maybe (Set.Set PlayerId.PlayerId) -> [PlayerId.PlayerId] -> [PlayerId.PlayerId]
announcedOnly = maybe id (\winners -> filter (\x -> Set.member x winners))

-- Which players a CR 118.12 branch selects from the offer's answers, off the
-- classification a card states, never off what the payment DID. IfPaid and
-- IfNotPaid are per player; IfNonePaid is one answer for the table. An answer
-- is the position of the option the player paid (payGateOption), Nothing when
-- they did not pay.
branchSelects :: PayBranch.PayBranch -> Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural) -> Set.Set PlayerId.PlayerId
branchSelects branch asked = case branch of
  PayBranch.IfPaid option -> Map.keysSet (Map.filter (\paid -> Maybe.isJust paid && Foldable.all (\o -> paid == Just o) option) asked)
  PayBranch.IfNotPaid -> Map.keysSet (Map.filter Maybe.isNothing asked)
  PayBranch.IfNonePaid -> if Foldable.any Maybe.isJust asked then Set.empty else Map.keysSet asked

-- CR 101.4 / 118.12a: are these instructions, a gate's "unless", part of the
-- one event its payments are (Acererak the Archlich's ruling of 2021-07-23,
-- Killing Wave's of 2012-05-01, Rottenmouth Viper's of 2024-07-26)? Only one
-- instruction, on an offer not of mana alone, which is paid in turn
-- (docs/decisions/whether-a-loops-mana-payments-are-made-in-turn.md). A clause
-- naming an earlier one's offer finds that event over
-- (fandaniel-s-life-loss-follows-a-teammate-s-sacrifice).
--
-- A loop (`looped`) that discards does so after its payments (Read the Runes'
-- ruling of 2004-10-04; read-the-runes-discards-after-its-sacrifices). A
-- clause's discards join them (CR 101.4); no test drives that, since no printed
-- card tells discards by two players apart from one event.
joinsPayments :: Bool -> PayGate.PayGate -> [Effect.Effect card ability] -> Bool
joinsPayments looped gate effects =
  PayGate.branch gate == PayBranch.IfNotPaid
    && PayGate.grouping gate == PayerGrouping.Severally
    && PayGate.obligation gate == PayObligation.Optional
    && Foldable.any (not . Foldable.null . Cost.Type.components) (CostChoice.unwrap (PayGate.cost gate))
    && case effects of
      [Effect.LoseLife {}] -> True
      [Effect.Sacrifice {}] -> True
      [Effect.Destroy {}] -> True
      [Effect.Create {}] -> True
      [Effect.DealDamage {}] -> True
      [Effect.PlayerSacrifices {}] -> True
      [Effect.Discard {}] -> not looped
      _ -> False

-- CR 101.4 / 118.12a: do these instructions, a gate's "unless", hold a choice
-- their own player makes with their answer to the offer, before the next player
-- answers theirs (Fade Away's ruling of 2004-10-04)?
announces :: PayGate.PayGate -> [Effect.Effect card ability] -> Bool
announces gate effects =
  PayGate.branch gate == PayBranch.IfNotPaid
    && PayGate.grouping gate == PayerGrouping.Severally
    && PayGate.obligation gate == PayObligation.Optional
    && choosesAhead effects

-- CR 101.4: are these instructions one whose own player's choices can be made
-- before it is performed?
choosesAhead :: [Effect.Effect card ability] -> Bool
choosesAhead effects = case effects of
  [Effect.PlayerSacrifices {}] -> True
  [Effect.Discard {}] -> True
  [effect] -> Children.choosesOnly effect
  _ -> False

-- What `effects`, an offer's consequence, is to that offer; `alone` False where
-- it runs beside others and so after the payments. `looped` offers are a loop's.
consequenceOf :: Bool -> Bool -> (Effect.Effect card ability -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game ()) -> PayGate.PayGate -> [Effect.Effect card ability] -> (answered -> Game.Type.Game ()) -> Consequence.Consequence answered
consequenceOf looped alone choose gate effects act =
  Consequence.MkConsequence
    { Consequence.joins = alone && joinsPayments looped gate effects,
      Consequence.announce = if announces gate effects then fmap choose (Maybe.listToMaybe effects) else Nothing,
      Consequence.perform = act
    }

nothingAnnounced :: ChosenAhead.ChosenAhead
nothingAnnounced = ChosenAhead.MkChosenAhead [] Set.empty

-- CR 101.4: one player's choices for what follows from not paying, one run of
-- `choose` under each of `slots`, on the event's `board` and told what the
-- players before them took or chose. Undone, so nothing has happened when the
-- next player is asked.
announcing :: GameState.GameState -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId) -> (slots -> Game.Type.Game ()) -> [slots] -> Game.Type.Game [ChosenAhead.ChosenAhead]
announcing board told choose slots = do
  before <- State.get
  let picksOf = Maybe.fromMaybe Seq.empty . Scratch.loopPicks . GameState.scratch
      earlier = fmap (\(who, objects) -> LoopPick.MkLoopPick who objects False) told
  State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.loopPicks = Just earlier}})
  made <- Event.asPartOf board DestructionCause.ByEffect . Traversable.for slots $ \slot -> do
    known <- State.gets (Seq.length . picksOf)
    ((), given) <- Replay.recording (choose slot)
    picks <- State.gets (Seq.drop known . picksOf)
    pure (ChosenAhead.MkChosenAhead given (foldMap LoopPick.picked (Seq.filter (not . LoopPick.secret) picks)))
  State.put before
  pure made

-- CR 118.12: the position, in the gate's printed order, of the option a payer
-- paid. Two printed options costing the same are one answer, the first.
payGateOption :: NonEmpty.NonEmpty (Cost.Type.Cost Keyword.Type.Keyword) -> Cost.Type.Cost Keyword.Type.Keyword -> Natural.Type.Natural
payGateOption options cost = maybe 0 Int.toNaturalSaturating (List.elemIndex cost (NonEmpty.toList options))

-- CR 101.4b: an answer as a later payer is told it: Paid exactly when the
-- payment went through, so a payer who could not pay (CR 118.3), had left
-- (CR 800.4f) or repeated a payment that failed reads as having declined. Paid
-- names the option the last attempt paid with, and of the objects the payment
-- bound those in a public zone of `gs`, the board BEFORE the payment was made:
-- a card chosen from a hand or library stays unnamed (CR 101.4a), as does the
-- new object a payment put into a graveyard (CR 400.7).
payerAnswerOf :: GameState.GameState -> (Seq.Seq (a, Cost.Type.Cost Keyword.Type.Keyword, b), Maybe (Map.Map SlotName.SlotName Binding.Type.Binding)) -> PayerAnswer.PayerAnswer
payerAnswerOf gs (attempts, paid) = case (Seq.viewr attempts, paid) of
  (_ :> (_, cost, _), Just bound) -> PayerAnswer.Paid cost (publicObjectsOf gs bound)
  _ -> PayerAnswer.Declined Set.empty

-- CR 101.4b: a player who did not pay is told of with what they `chose` for the
-- consequence.
declinedWith :: Set.Set ObjectId.ObjectId -> PayerAnswer.PayerAnswer -> PayerAnswer.PayerAnswer
declinedWith chose answer = case answer of
  PayerAnswer.Declined _ -> PayerAnswer.Declined chose
  PayerAnswer.Paid {} -> answer

-- One of a loop's offers out of the one payment a payer made for them all,
-- agreed to at `cost`. The objects are every such offer's together, so only an
-- option that sacrifices names them, not one that discards beside it.
narrowedTo :: PayerAnswer.PayerAnswer -> Cost.Type.Cost Keyword.Type.Keyword -> PayerAnswer.PayerAnswer
narrowedTo answer cost = case answer of
  PayerAnswer.Declined _ -> answer
  PayerAnswer.Paid _ objects -> PayerAnswer.Paid cost (if Foldable.any ((== Just CausedAct.Sacrifice) . Cost.causedActOf) (Cost.Type.components cost) then objects else Set.empty)

-- The objects a payment bound that are in a public zone of `gs`.
publicObjectsOf :: GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding -> Set.Set ObjectId.ObjectId
publicObjectsOf gs bound =
  let bindings = Map.elems bound
      named = Foldable.concatMap (foldMap (Maybe.mapMaybe Recipient.objectOf . Set.toList) . Binding.Type.targets) bindings <> Foldable.concatMap (foldMap Foldable.toList . Binding.Type.objects) bindings
      public oid = maybe False (not . Game.isHiddenZone) (Game.zoneOf oid gs)
   in Set.fromList (filter public named)

-- CR 101.4b: of the earlier answers to an offer, each payer who paid and the
-- public objects they took, or who declined and what they chose instead.
takenBy :: Seq.Seq (PlayerId.PlayerId, PayerAnswer.PayerAnswer) -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId)
takenBy =
  let taken answer = case answer of
        PayerAnswer.Paid _ objects -> Just objects
        PayerAnswer.Declined objects -> if Set.null objects then Nothing else Just objects
   in foldMap (\(payer, answer) -> foldMap (Seq.singleton . (,) payer) (taken answer))

-- CR 734.1 / 118.12a: a paid payment stands, as `stands` reports it. A failed
-- one is reversed, which returns the payer to the choice, so `again` asks it
-- once more. The same option paid the same way failing a second time stands as
-- unpaid, or a stubborn answer would loop.
payAgain :: (Ord k) => Set.Set k -> k -> Maybe a -> (Maybe a -> b) -> (Set.Set k -> Game.Type.Game b) -> Game.Type.Game b
payAgain failed agreed paid stands again = case paid of
  Just _ -> pure (stands paid)
  Nothing
    | Set.member agreed failed -> pure (stands Nothing)
    | otherwise -> again (Set.insert agreed failed)

-- The costs one offer of this gate may be paid with, one per option in printed
-- order, with the slot map their components read: CR 107.3's X, CR 118.6's
-- description and the "for each" multiplier, applied to each.
--
-- The gate reads `legal`, the validated map (CR 608.2b), over the bindings live
-- as it is asked, which hold what an EARLIER CLAUSE defined (CR 608.2c). The
-- validated targets win where a slot is both.
gateCostOf :: Resolution.Resolution -> PayGate.PayGate -> GameState.GameState -> (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), NonEmpty.NonEmpty (Cost.Type.Cost Keyword.Type.Keyword))
gateCostOf resolution gate gs =
  let live = Slots.slotBindings (Resolution.resolving resolution) gs
      bound = resolution {Resolution.legal = Map.union (Resolution.legal resolution) (Binding.targetsOf live)}
      evaluated quantity =
        let viewOf = Slots.effectViewOf bound gs
            context = Slots.effectContext gs bound live
         in maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity)
      multiplier = maybe 1 evaluated (PayGate.perEach gate)
      -- CR 107.3c's defined X, CR 107.3f's chosen one, or CR 107.3a's announced
      -- one.
      chosenX = case PayGate.x gate of
        Nothing -> announcedXOn (Resolution.resolving resolution) gs
        Just (GateX.Defined quantity) -> evaluated quantity
        Just (GateX.Chosen slot _) -> evaluated (Quantity.Type.InSlot slot)
      costs = fmap (Cost.repeated multiplier . Cost.substituteX chosenX) (describedCosts bound gs gate)
      -- A component's criterion reads what every other filter of this
      -- resolution reads: CR 608.2b's legal targets, the reserved cost slots
      -- among them, and the groups
      -- (cr-205-2a-braids-arisen-nightmare-offers-each-opponent-only-permanents-sharing-a-card-type).
      slots = Binding.recipientsBySlot (Resolution.legal bound) live
   in (slots, costs)

-- CR 118.12: what this gate's payment is for, with its printed {X} kept for
-- "costs that contain {X}" once gateCostOf has substituted it. The keyword that
-- minted the resolving ability names CR 702.24a's cumulative upkeep cost.
--
-- Unprinted: a choice of costs only some of which contain {X}, which this
-- reads as all containing it. Parun.CardSpec's "CR 118.12 no card writes a
-- choice of costs only some of which contain {X}" keeps it out of card data.
gateSubject :: Resolution.Resolution -> PayGate.PayGate -> GameState.GameState -> PaymentSubject.PaymentSubject
gateSubject resolution gate gs = Foldable.foldr Cost.announcingFor (PaymentSubject.ForNeither (resolvingKeyword (Resolution.resolving resolution) gs) (ManaNarrowing.resolvingFrom (Resolution.source resolution))) (CostChoice.unwrap (PayGate.cost gate))

-- CR 118.3 / 800.4f: could this payer pay any of this gate's options against
-- the board as it stands?
gateAffordable :: Resolution.Resolution -> PlayerId.PlayerId -> PayGate.PayGate -> GameState.GameState -> Bool
gateAffordable resolution payer gate gs =
  let (slots, options) = gateCostOf resolution gate gs
      causing = asCausedBy resolution gs
   in Foldable.elem payer (Game.stillPlaying gs) && Foldable.any (\cost -> Cost.canPayReading slots (gateSubject resolution gate gs) payer (Resolution.source resolution) cost causing) (gateOptionsFor (Resolution.resolving resolution) (Resolution.source resolution) payer options gs)

-- CR 107.3f / 118.3: a gate's chosen X, named by its one payer as the offer is
-- made and bound under its slot for gateCostOf and the clause to read: from
-- zero to the greatest X at which they could pay one of the gate's options, and
-- no more than its cap. A payer reference naming no one seat names zero
-- (CR 101.3), and so does a cap that will not evaluate (CR 107.2).
--
-- There is no greatest X where any is payable (Cost.endlessX). Otherwise the
-- ascent ends because Parun.CardSpec's "CR 107.3f every triggered ability's
-- resolution-time {X} is chosen, or inherited" keeps an X out of a gate whose
-- cost prints none, so a larger X eventually outruns the board.
--
-- Unprinted: a chosen X another player pays, or on a CR 608.2f loop's offer,
-- which payGateAdmits never reaches; Parun.CardSpec's "CR 107.3f no card
-- writes a chosen X but on a clause's gate you pay" keeps both out.
chooseGateX :: Resolution.Resolution -> PayGate.PayGate -> Game.Type.Game ()
chooseGateX resolution gate = case PayGate.x gate of
  Just (GateX.Chosen slot upTo) -> do
    gs <- State.get
    named <- case oneSeat resolution gs (PayGate.payer gate) of
      Nothing -> pure 0
      Just payer -> do
        let at n = gate {PayGate.x = Just (GateX.Defined (Quantity.Type.Literal (toInteger n)))}
            payable n = gateAffordable resolution payer (at n) gs
            capped = case upTo of
              Nothing -> id
              Just quantity ->
                let viewOf = Slots.effectViewOf resolution gs
                    context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
                    cap = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity)
                 in takeWhile (<= cap)
            -- The gate with any number of its X's mana beside each cost of X.
            unending = fmap (\costs -> (at (0 :: Natural.Type.Natural)) {PayGate.cost = CostChoice.MkCostChoice costs}) (NonEmpty.nonEmpty (Maybe.mapMaybe Cost.endlessX (Foldable.toList (CostChoice.unwrap (PayGate.cost gate)))))
            most :: Maybe Natural.Type.Natural
            most
              | Maybe.isNothing upTo && Foldable.any (\each -> gateAffordable resolution payer each gs) unending = Nothing
              | otherwise = Just (List.genericLength (takeWhile payable (capped [1 ..])))
        if most == Just 0
          then pure 0
          else fmap (\n -> maybe n (min n) most) (Game.choose (Prompt.ChooseNumber (Decide.deciderFor payer gs) payer (Resolution.resolving resolution) 0 NumberFloor.Least most Set.empty))
    State.modify' (bindAmountSlot (Resolution.resolving resolution) slot named)
  _ -> pure ()

-- CR 118.3: the most units of `unit` `payer` can pay against the board as it
-- stands; Nothing where they can pay any number of them (ManaSymbol.Endless).
mostManaPayable :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> ManaCost.ManaCost -> GameState.GameState -> Maybe Natural.Type.Natural
mostManaPayable legal payer source unit gs =
  let payable cost = Cost.canPayReading legal (PaymentSubject.ForNeither Nothing (ManaNarrowing.resolvingFrom source)) payer source cost gs
      unending = manaUnitsCost (ManaCost.MkManaCost (fmap ManaSymbol.Endless (ManaCost.unwrap unit))) 1
   in if payable unending then Nothing else Just (List.genericLength (takeWhile (payable . manaUnitsCost unit) [1 ..]))

manaUnitsCost :: ManaCost.ManaCost -> Natural.Type.Natural -> Cost.Type.Cost Keyword.Type.Keyword
manaUnitsCost unit n = Cost.repeated n (Cost.Type.MkCost (Just unit) [])

-- A gate's options as `payer` is offered them: the printed ones, then what a
-- player effect lets them pay instead of the cost the keyword that triggered
-- the resolving ability states, which is still that keyword's cost paid
-- (PayGate.marks). A triggered ability alone: an activated keyword's cost is
-- its activation cost. Duplicates dropped, so two {0} options raise no
-- Prompt.ChooseCost.
gateOptionsFor :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> NonEmpty.NonEmpty (Cost.Type.Cost Keyword.Type.Keyword) -> GameState.GameState -> [Cost.Type.Cost Keyword.Type.Keyword]
gateOptionsFor resolving source payer options gs =
  let alternatives = case thisAbilitySource resolving gs of
        Just (Source.OfTrigger minted) -> foldMap (\stamp -> PlayerEffect.alternativeTriggerCosts payer source stamp gs) (TriggeredAbility.keyword (TriggeredAbilitySource.ability minted))
        _ -> []
   in ListUtils.nubOrd (NonEmpty.toList options <> alternatives)

-- CR 118.12a's question, before anything is paid: does this payer take the
-- offer, and with which option? `owed` is what the payer has already agreed to
-- pay alongside it, so affordability is of the TOTAL (CR 118.3, Killing Wave's
-- ruling).
--
-- Prompt.ChooseCost is asked only where two or more options are payable; an
-- answer outside them pays nothing. Then Prompt.ChooseToPay over the option
-- picked, so an optional cost can still be declined (data/scenarios/resolve's
-- Torment of Venom scenarios). Both prompts carry `earlier`, what the payers
-- before this one answered (CR 101.4b).
payGateAgreed :: Resolution.Resolution -> PayOffer.PayOffer -> Seq.Seq (PlayerId.PlayerId, PayerAnswer.PayerAnswer) -> PlayerId.PlayerId -> PayGate.PayGate -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe (Cost.Type.Cost Keyword.Type.Keyword) -> NonEmpty.NonEmpty (Cost.Type.Cost Keyword.Type.Keyword) -> Game.Type.Game (Maybe (Cost.Type.Cost Keyword.Type.Keyword))
payGateAgreed resolution offer earlier payer gate slots owed options = do
  gs <- State.get
  let source = Resolution.source resolution
      total cost = maybe cost (\x -> Cost.plus x cost) owed
      causing = asCausedBy resolution gs
      -- Picking an option pays nothing yet where the payer can still refuse.
      unsettled = case PayGate.obligation gate of
        PayObligation.Optional -> PaymentDecision.Declines
        PayObligation.Mandatory -> PaymentDecision.Pays
      payable = filter (\cost -> Cost.canPayReading slots (gateSubject resolution gate gs) payer (Resolution.source resolution) (total cost) causing) (gateOptionsFor (Resolution.resolving resolution) (Resolution.source resolution) payer options gs)
  if Foldable.notElem payer (Game.stillPlaying gs)
    then pure Nothing
    else do
      picked <- case payable of
        [] -> pure Nothing
        [only] -> pure (Just only)
        _ -> do
          answer <- Game.chooseRestarting (const (restartingOffer gate unsettled)) (Prompt.ChooseCost (Decide.deciderFor payer gs) payer (Resolution.resolving resolution) (fmap Cost.untagged payable) earlier CostStep.Elsewhere)
          pure (Foldable.find ((== answer) . Cost.untagged) payable)
      case picked of
        Nothing -> pure Nothing
        Just cost -> do
          decision <- case PayGate.obligation gate of
            PayObligation.Mandatory -> pure PaymentDecision.Pays
            PayObligation.Optional -> Game.chooseRestarting (restartingOffer gate) (Prompt.ChooseToPay (Decide.deciderFor payer gs) payer (Resolution.resolving resolution) offer (Cost.withDrawPrices payer source gs cost) earlier)
          pure (if decision == PaymentDecision.Pays then Just cost else Nothing)

-- CR 104.4b: what an answer to a gate's offer restarts. Paying is an optional
-- action, and so is declining "you may pay. If you do", but declining "[A]
-- unless [B]" lets a loop go on as though [A] were mandatory (CR 733.6).
-- docs/decisions/when-a-game-running-by-itself-is-a-mandatory-loop.md.
restartingOffer :: PayGate.PayGate -> PaymentDecision.PaymentDecision -> Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping
restartingOffer gate decision = case (decision, PayGate.branch gate) of
  (PaymentDecision.Declines, PayBranch.IfNotPaid) -> LoopTally.restartOrdered
  (PaymentDecision.Declines, PayBranch.IfNonePaid) -> LoopTally.restartOrdered
  _ -> LoopTally.restart

-- CR 805.2: the one component a Jointly gate splits among the team, each sharer
-- then paying from what they control: a fixed number sacrificed with no
-- "different" axes (CR 701.21a) or a tap reaching a total power, with no mana.
-- Nothing for every other cost.
--
-- Unprinted: a joint offer of any other cost, which Parun.CardSpec's "no card
-- writes a joint offer the team cannot split" keeps out of card data.
jointComponent :: Cost.Type.Cost keyword -> Maybe (CostComponent.CostComponent keyword)
jointComponent cost
  | Foldable.all (Foldable.null . ManaCost.unwrap) (Cost.Type.mana cost) = case Cost.Type.components cost of
      [component@(CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed _)) _ axes))]
        | Set.null axes -> Just component
      [component@(CostComponent.TapForTotalPower payload)]
        | TapForTotalPower.act payload == TotalPowerAct.Tap -> Just component
      _ -> Nothing
  | otherwise = Nothing

-- CR 608.2c / 608.2h: the slots CR 118.12's payments bound, folded onto the
-- RESOLVING object once every payer of one offer has paid, so a later
-- instruction reads "the sacrificed creature" (data/scenarios/resolve's Feed
-- the Pack scenario).
--
-- Several payers' slots are MERGED (Binding.mergePaid), never left-biased: two
-- sacrificed creatures bind two, which Binding.onlyOne declines to read as
-- "the" one. Across offers the slot is REPLACED (setPaid): a later "the
-- sacrificed creature" names the later offer's sacrifice.
--
-- Only onto a STACK object: CR 605.3b's mana ability has none, and
-- performManaPayGate's `source` standing in for one is a permanent, whose own
-- bindings this must not write.
--
-- No test drives the merge, loopOffers' fold or the stack-only guard: no card
-- in data/cards/ reads a slot after a several-payer or per-member offer, or
-- pays a slot-binding cost in a mana ability.
foldPaid :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> GameState.GameState -> GameState.GameState
foldPaid resolving bound gs
  | Map.null bound = gs
  | otherwise =
      let put obj
            | Object.zone obj == Zone.Stack = obj {Object.bindings = Binding.setPaid bound (Object.bindings obj)}
            | otherwise = obj
       in gs {GameState.objects = Map.adjust put resolving (GameState.objects gs)}

-- CR 118.6: the gate's cost with its mana part DESCRIBED rather than printed
-- (CR 118.7). Settled as the gate is offered, because the object the basis
-- names is one an earlier clause of this resolution bound (CR 608.2c). Must run
-- ahead of `substituteX`, so an {X} in the derived mana cost is substituted
-- too.
--
-- Through the PROJECTION, never the printed card: a mana cost is a copiable
-- value (CR 707.2).
--
-- Nothing where the slot names no object or several, and where the object has
-- no mana cost (CR 202.1b), CR 118.6's unpayable cost. Slots.modeSlots
-- therefore reports the read at SlotArity.One.
--
-- The stated COMPONENTS survive: a basis supplies the mana part alone.
describedCosts :: Resolution.Resolution -> GameState.GameState -> PayGate.PayGate -> NonEmpty.NonEmpty (Cost.Type.Cost Keyword.Type.Keyword)
describedCosts resolution gs gate = case PayGate.basis gate of
  Nothing -> CostChoice.unwrap (PayGate.cost gate)
  Just basis ->
    let -- gateCostOf's `bound`: CR 400.7j's binding an earlier clause wrote is
        -- in it, and Flash's "it" is one of those.
        described = case Slots.objectRefObjects resolution gs (ObjectRef.InSlot (CostBasis.slot basis)) of
          [oid] -> Filter.manaCost =<< Slots.effectViewOf resolution gs oid
          _ -> Nothing
     in fmap (\option -> option {Cost.Type.mana = fmap (CostAdjustments.Engine.reducedManaCost (CostBasis.reducedBy basis)) described}) (CostChoice.unwrap (PayGate.cost gate))

-- CR 118.4 / CR 107.3a: the value of X in a cost paid during resolution. NOT
-- the payer's choice: it is the value announced at CR 601.2b, read off the
-- spell or ability itself, `resolving` and never `source`.
--
-- Zero when nothing was announced, as for a gate MINTED by a keyword. For a
-- card it is a totality guard: Parun.CardSpec's lints hold card data to an X
-- that is declared, inherited (CR 107.3m) or the gate's own (PayGate.x).
--
-- CR 702.21b's ward {X} is NOT this value: determined as the ability resolves,
-- it rides PayGate.perEach.
announcedXOn :: ObjectId.ObjectId -> GameState.GameState -> Natural.Type.Natural
announcedXOn oid gs =
  Maybe.fromMaybe
    0
    (Game.lookupObject oid gs >>= Binding.amountOf Binding.variableX . Object.bindings)
