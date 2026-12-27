{-# LANGUAGE Safe #-}

-- The helpers applyOneEffect's arms share that never recurse into resolving an
-- effect, split out of Parun.Engine.Resolve.Effect so the arm modules compile
-- against them in parallel.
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
import qualified Parun.Types.CarryOver as CarryOver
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
import qualified Parun.Types.Removal as Removal
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.RepeatPicks as RepeatPicks
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.RestrictedAction as RestrictedAction
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.RiderObligation as RiderObligation
import qualified Parun.Types.RollReading as RollReading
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
import qualified Parun.Types.ThrowResult as ThrowResult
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
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Voted as Voted
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Types.ZoneScope as ZoneScope

-- CR 603.7c / 608.2c: bind the objects an instruction made, moved, drew or
-- chose under the slot the effect names, so a later effect of this resolution
-- or a delayed ability it arms can name them.
--
-- For Create and CreateCopy, EVERY token minted, whatever the card's printed
-- count: the rulings on Anointed Procession and Flamerush Rider both say a
-- rider the creating effect attached applies to each token CR 614.16
-- multiplied the count into, and Queen Allenal of Ruadach's say the same of a
-- token a replacement APPENDED. So the word the card used -- "it" or "those
-- tokens" -- changes nothing here and the printed quantity is not consulted.
--
-- The singular shape is kept for the single token, because that is the shape
-- every reader sees: Resolve.slotOne and legalOne read Binding.targets, which a
-- group never fills. A reader that must reduce a group to one object does it
-- itself -- Effect.Attach through Attach.arbitrate, CR 301.5c.
bindObjects :: ObjectId.ObjectId -> Maybe SlotName.SlotName -> [ObjectId.ObjectId] -> Game.Type.Game ()
bindObjects resolving mSlot named = State.modify' (objectsBound resolving mSlot named)

-- bindObjects as a state function, for an arm that is one.
objectsBound :: ObjectId.ObjectId -> Maybe SlotName.SlotName -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
objectsBound resolving mSlot named = case (mSlot, named) of
  (Nothing, _) -> id
  -- Nothing was named, so no slot names an empty set: for Create an
  -- unevaluable or non-positive count, a creator reference naming nobody (CR
  -- 101.3), a creator who has left the game (CR 800.4b), or CR 111.5's
  -- prohibited token, which createTokens refuses to mint at all.
  (Just _, []) -> id
  -- One object is the whole of what the instruction named.
  (Just slot, [only]) -> bindSlot resolving slot only
  -- Several take the group.
  (Just slot, several) -> bindObjectsSlot resolving slot (Seq.fromList several)

-- CR 508.4 / 509.4: run `create`, a token creation with these riders, and put
-- the tokens it makes into combat once they have entered: here, after its entry
-- loops, for those it entered, and as Event.enteringAtOnce ends for those it
-- deferred (intoCombatAfterEntry). After the entry loops rather than inside
-- them: CR 614.16's replacement settles the COUNT first.
creatingIntoCombat :: Maybe AttackChoice.AttackChoice -> Maybe BlockChoice.BlockChoice -> Game.Type.Game [ObjectId.ObjectId] -> Game.Type.Game [ObjectId.ObjectId]
creatingIntoCombat attacking blocking create = do
  (made, deferred) <- Event.deferringRiders attacking blocking create
  intoCombat attacking blocking (filter (\x -> Set.notMember x deferred) made)
  pure made

-- Event.enteringAtOnce's `afterEntry`: a deferred lot's riders over its tokens
-- that entered (creatingIntoCombat).
intoCombatAfterEntry :: DeferredLot.DeferredLot -> [ObjectId.ObjectId] -> Game.Type.Game ()
intoCombatAfterEntry lot = intoCombat (DeferredLot.attacking lot) (DeferredLot.blocking lot)

-- CR 508.4's defending player is chosen in Parun.Engine.Combat, and CR 508.3a's
-- attack triggers see nothing; CR 509.4's twin likewise, its CR 506.3e /
-- 509.4a no-op conditions living there too.
intoCombat :: Maybe AttackChoice.AttackChoice -> Maybe BlockChoice.BlockChoice -> [ObjectId.ObjectId] -> Game.Type.Game ()
intoCombat attacking blocking made = do
  Foldable.for_ attacking (\specified -> Foldable.traverse_ (Combat.putOntoBattlefieldAttacking specified) made)
  Foldable.for_ blocking (\blocked -> Foldable.traverse_ (Combat.putOntoBattlefieldBlocking blocked) made)

-- CR 608.2c / 608.2e: a search's shuffle is the card's next instruction, so
-- one a search made while an event was open (a ForEach pass, each member's
-- search one part of it) waits for it to close, and for what the pass's entries
-- made follow them (Resolve.Effect.runEntryEffects), then shuffles each library
-- once. The scenario
-- cr-614-6-natural-balance-shuffles-in-the-land-wheel-of-sun-and-moon-put-on-the-bottom
-- proves it. So does a redirected entry's shuffle (Event.shuffleForEntry). Run
-- where those effects are, after the instruction rather than
-- the pass: Mojave Desert's Snake precedes its shuffle, which no board
-- observes.
runPendingShuffles :: Game.Type.Game ()
runPendingShuffles = do
  open <- State.gets Event.eventOpen
  pending <- State.gets (Scratch.pendingShuffles . GameState.scratch)
  Monad.unless (open || Seq.null pending) $ do
    State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.pendingShuffles = Seq.empty}})
    Foldable.for_ (ListUtils.nubOrdOn snd (Foldable.toList pending)) (\(cause, pid) -> Event.causedBy cause (Event.shuffleLibrary pid))

-- `bound` without the objects in `gone`, the tokens an action minted that did
-- not enter (Event.enteringAtOnce). A binding left naming nothing is dropped,
-- objectsBound's posture: no slot names an empty set.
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

-- CR 111.3: the values the creating effect defines become the token's text, so a
-- computed power or toughness is settled here and stamped as a literal. Left as a
-- quantity it would be re-read on every projection, and TurnRegisters.events is
-- cleared at the turn handoff -- the token would have no P/T next turn and die to
-- a state-based action.
--
-- A box holding CR 208.2's STAR is left standing, so Projection.seedCharacteristicPT
-- still has a star to substitute the token's characteristic-defining ability into
-- at layer 7a. Everything else is settled even when it cannot be evaluated, on CR
-- 208.2a's terms (Quantity.determineWith: an undeterminable number is 0, including
-- inside a calculation) -- Miming Slime with no creatures makes a 0/0 Ooze, which
-- CR 704.5f puts away unless something is raising its toughness. Left standing it
-- would instead be a board-reading box on a permanent, which is not a thing CR
-- 208 allows a token to have.
--
-- A negative value is kept, not floored: defining a token's power and toughness
-- sets them to a specific value (CR 111.3, 208.4a), CR 107.1b's exception. The
-- scenario
-- the-skullspore-nexus-sets-a-negative-total-power-as-its-tokens-base-power-and-toughness
-- proves it.
--
-- The star half is proved by the scenario
-- consuming-blob-ooze-token-keeps-its-star-plus-one-box: Consuming Blob's Ooze
-- token prints a *+1 toughness, and settling that box makes it a 3/1.
--
-- `defined` is the Create's `characteristics` rider, frozen
-- (freezeRiders): the colour and creature types the effect gives the token,
-- written onto its colour indicator and type line as copiable values (CR
-- 111.3) rather than applied as a layer effect, so a copy of the token has
-- them. Riptide Replicator's "token of the chosen color and type", whose
-- choice freezeRiders has already read off the source (CR 607.2d). A default
-- name follows its subtypes (CR 111.4). Parun.EffectLintSpec fences every
-- other modification, and either in addition, off a Create. The scenario
-- riptide-replicator-token-of-the-chosen-color-and-type-is-copiable proves it.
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

-- CR 608.2h / 707.9b: a copy effect's exceptions with the numbers they state
-- measured, once, since the copy's copiable values hold what they came to.
-- bakeTokenCharacteristics' two readings: an undeterminable number is 0, and a
-- negative one stands (CR 107.1b, a specific value being set).
settleCopyExceptions :: (Quantity.Type.Quantity -> Maybe Integer) -> [CopyException.CopyException Quantity.Type.Quantity ability] -> [CopyException.CopyException Integer ability]
settleCopyExceptions eval = fmap (Identity.runIdentity . Children.copyExceptionChildren (Identity.Identity . Quantity.determineWith eval) Children.copyLeaves)

-- CR 111.3 / 111.4: one modification a Create's rider defines, written onto
-- the token's face; bakeTokenCharacteristics says why.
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

-- CR 608.2c: one clause's instructions, in written order, carrying the one thing
-- a later instruction can ask about an earlier one -- whether it HAPPENED. CR
-- 701.28f is what makes that question observable: an instruction to convert a
-- permanent that has already converted "is ignored", so a CR 603.12 reflexive
-- ability armed after it hangs off a trigger event that never occurred, and rule
-- 603.12 creates it only "based on whether the trigger event or events occurred".
--
-- WHAT ANSWERS IT is the act rather than the opcode: an instruction HAPPENED
-- when it recorded a game event or left the game state different
-- (`happenedBetween`), and an ignored one did neither. A board difference, the
-- posture applyEffectWith's CR 607.2a filing already takes, so the rules core
-- never asks which effect it was; the two ruled shapes below read a
-- classification of its choice and a shortfall it recorded. Ratchet, Field
-- Medic's two trigger instances are Parun.TransformSpec's "CR 701.28f / 603.12
-- an ignored convert arms no reflexive", the event-log half; Strax, Sontaran Nurse's random choice records
-- no event and only binds a slot, and Parun.ResolveSpec's "CR 603.12 a choice
-- that records no event still arms its when you do" is the state half.
--
-- The comparison runs only where the NEXT instruction arms a reflexive, so the
-- fold carries the previous instruction's before and after states rather than
-- a verdict, and a clause with no arm never compares.
--
-- Effect.ForEach's body (Parun.Engine.Resolve.Arms.Zones) runs its instructions through this fold's
-- step (`applyClauseStep`), carried per member rather than across members. Nihiloor's "for each
-- opponent, tap up to one untapped creature you control. When you do, ..." is
-- the printed shape, but cannot observe it: a reflexive armed off a tap that
-- tapped nothing has no creature to measure its target by, so it has no legal
-- target either way. Synthetic Communal Toll
-- (data/cards/synthetic-communal-toll.json) can; Parun.ResolveSpec's "CR 608.2f /
-- 603.12 a reflexive armed inside a ForEach reads only that member's own
-- instruction" is the case that proves it.
--
-- Only the instruction IMMEDIATELY before the arm is asked about. A reflexive
-- naming an earlier one ("do A. do B. when you do A this way") is written as its
-- own clause, gated on what A bound: CR 603.12 asks only whether A's event
-- occurred, and "this way" is the objects A acted on. Fiery Encore's "discard a
-- card, then draw a card" is the case; its scenario "CR 603.12 whole card: Fiery
-- Encore cast from an otherwise empty hand discards nothing, still draws, and
-- creates no reflexive" proves the draw is not what it reads. The one widening
-- is a CR 608.2d choice written as its own opcode ahead of the act on it
-- (Children.choiceAhead): "tap any number of untapped artifacts you control" is one
-- printed instruction, so the choice's classification rides with the tap.
--
-- Two rulings settle what happenedBetween's board difference cannot
-- (`instructionDone`). An "any number" choice is done whatever it picks,
-- since CR 107.1c makes zero a full answer: Yotia Declares War's
-- 2022-09-09 ruling, proved by the scenario "CR 603.12 Yotia Declares War
-- tapping zero artifacts still arms its reflexive". And a draw or a mill that
-- found too few cards (`Bookkeeping.fellShort`) is not done: The Royal Scions'
-- 2019-10-04 ruling, proved by "CR 603.12 The Royal Scions drawing two of four
-- arms no reflexive", and Wick's Patrol's for the mill, by "CR 603.12 Wick's
-- Patrol milling two of three arms no reflexive". Both are CR 603.12's alone:
-- CR 118.12's "If you do" asks whether a cost was started, whatever it came to
-- (Resolve.recordTaken).
applyClauseEffects ::
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  (Maybe GameState.GameState -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) ->
  [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] ->
  Game.Type.Game ()
applyClauseEffects resolving source applyOne =
  Monad.void . Foldable.foldlM (\previous effect -> fmap Just (applyClauseStep resolving source applyOne previous effect)) Nothing

-- A clause's instructions (applyClauseEffects), one CR 608.2f event where the
-- clause says they are (Clause.simultaneous): a loop pass's bracket, board and
-- aftermath (Parun.Engine.Resolve.Arms.Zones.forEach). The scenarios named for
-- Goblin Welder prove it, and
-- cr-608-2f-reins-of-power-leaves-purphoros-turned-on-by-the-creatures-it-takes
-- for control.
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

-- One step of applyClauseEffects' fold: `effect` run after `previous`, the
-- instruction before it. Apart from the fold for CR 608.2e's loop
-- (Parun.Engine.Resolve.Arms.Zones's forEach), which runs one action for
-- every member before the next and so carries a `previous` per member.
--
-- CR 608.2h / 611.2c / 611.2d: a change joined to the one before it ("gains
-- trample and gets +X/+0") is told the board the first of them began on, so
-- what it reads is read once for the whole instruction. The scenarios
-- fatal-frenzy-reads-its-x-before-the-trample-costs-a-petroglyphs-bonus and
-- overwhelming-stampede-reads-its-x-before-the-trample-costs-a-petroglyphs-bonus
-- prove it.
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
-- whether it happened (`carriedOut`), the states it ran between, whether its choice -- or one written ahead of it
-- (Children.choiceAhead) -- admitted choosing none, and whether it is itself such a
-- choice.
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
-- Neighbours in a clause or a loop's body that agree on both are one
-- instruction, one effect the DSL writes a part at a time, which is how
-- Parun.Oracle.Effect.instructions words them.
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
-- is a full answer? A classification of the choice it makes, read off its
-- count. "Up to N" is not: Nihiloor's 2021-07-23 ruling puts a reflexive on
-- the stack "for each creature you tapped", and the scenario "CR 603.12 /
-- 608.2f Nihiloor tapping nothing for one opponent arms no reflexive for them"
-- holds it. The ObjectRef half goes through effectObjectRefs, the one
-- enumeration of where a ref sits; the opcodes carrying a count of their own
-- are named. Only ChoosePermanents (Yotia Declares War) and ChosenCardInHand
-- ("CR 603.12 Invasion of Tarkir revealing no Dragons still deals 2 damage")
-- are observed; the other arms are a REGRESSION FENCE, since no card in
-- data/cards/ puts them ahead of a mandatory "when you do".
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

-- CR 608.2f: does this instruction's action reach the destroy, the sacrifice,
-- the MoveToZone or the control (installControl) funnel, each of which reads the
-- board the action began on?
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
-- each permanent's last known information (CR 608.2h), the replacements and entry
-- prohibitions in force and the hosts an Aura may take are the ones from before
-- any member's went, or from the start of the event the loop is itself part of
-- (joinsPayments). The Giant Albatross and Oath of Lim-Dûl scenarios ending
-- neither-was-alone and neither-attacker-was-alone prove it, and for a move
-- aura/cr-303-4f-retether-returns-rancor-beside-tattoo-ward and
-- entry-restriction/cr-614-17a-show-and-tell-puts-a-land-in-beside-worms-of-the-earth,
-- and for control
-- cr-608-2f-guardian-beast-given-away-first-still-keeps-its-controllers-artifact.
--
-- A loss or gain of life, a loss of the game, a placement of counters or an
-- attachment is pooled instead
-- (poolFor), and made for every member as the pass ends.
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
-- damage it deals dealt by `deal` as one batch once it ends, the pass's event
-- bracket closed: each source's lifelink is a life gain event of its own (CR
-- 702.15e), outside the batch's (Parun.Engine.Damage.applyDamage).
-- The scenario rakdos-charm-with-two-lifelinkers-is-two-life-gain-events proves it.
dealingTogether :: ([DamageEvent.DamageEvent] -> Game.Type.Game ()) -> Effect.Effect card ability -> Game.Type.Game a -> Game.Type.Game a
dealingTogether deal effect act = case poolFor effect of
  Just pool@(LoopPool.Damage {}) -> pooling pool act (settlePool Settle.none deal)
  _ -> act

-- CR 608.2f: the empty pool a loop's pass over this instruction fills, one part
-- per member, where the instruction is one that happens for every member at
-- once; Nothing for any other. Each part is measured as it joins, before
-- anything pooled has happened (CR 608.2h).
--
-- One that records what it did for its own member must know that now, so it is
-- not pooled: Agitator Ant's counted placements, whose number no counter
-- changes. Unprinted: damage or a life loss that does so, or a limit on
-- counters, in a loop processed together; Parun.CardSpec's "CR 608.2f no loop
-- tallies what its members do together" keeps them out of card data.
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
-- change recording nothing for its own member: asOneControlEffect) and asks
-- nothing as each part joins? An instruction whose reference might ask keeps
-- the order's prompt.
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

-- Run `act` with `pool` open, then `settling` over what it put there, with the
-- pool closed again.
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

-- CR 608.2f: make what a pass pooled happen, for every member at once.
--
-- Damage is one event per source and recipient
-- (docs/decisions/whether-one-instruction-naming-a-recipient-twice-deals-one-damage-event.md),
-- and counters one placement per permanent, each putter's share its own
-- (docs/decisions/a-dragon-chosen-for-two-colours-gets-its-counters-in-one-placement.md).
-- The players who lose the game leave it together, so losing all of them is CR
-- 104.4a's draw.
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

-- CR 104.3e / 104.4a: these players lose the game at once, leaving in APNAP
-- order (CR 608.2f).
loseGameTogether :: Set.Set PlayerId.PlayerId -> Game.Type.Game ()
loseGameTogether losers = do
  gs <- State.get
  let alive = Set.fromList (Game.stillPlaying gs)
  Departure.leaveGameTogether True Departure.Type.Lost (filter (\pid -> Set.member pid losers && Set.member pid alive) (Game.apnapOrder gs))

-- CR 608.2f: the board the action now processed is judged on, for a sacrifice's
-- choices to agree with the funnel's (Event.sacrificeIn), for a move's
-- picks, hosts and entries (Arms.Zones.moveToZone), for damage's amount and
-- source (Arms.Damage.dealDamage), and for what a control change takes
-- (Arms.Counters.gainControl): the enclosing event's
-- where one is open (onOneBoard), else the live one. What the resolution has
-- bound since is read live, off the resolving object (bindAmountSlot). A permanent the action already took is still
-- on it, so a caller offering a choice drops those (stillPresent). The scenarios
-- oath-of-lim-dul-s-second-sacrifice-is-not-the-creature-the-first-let-go and
-- fade-away-asks-the-player-who-controlled-the-creature-as-it-began prove it,
-- and goblin-assassin-sacrificed-to-its-own-ability-still-counts-bob-s-flip the
-- departed source. An ability's own bindings are a regression fence: no loop
-- in data/cards/ sacrifices what an ability's earlier instruction bound.
actionBoard :: ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game GameState.GameState
actionBoard resolving source = State.gets $ \live ->
  case Snapshots.enclosingEvent (GameState.snapshots live) of
    Nothing -> live
    Just enclosing -> boardAsOf resolving source (EnclosingEvent.board enclosing) live

-- `board`, an earlier one of this resolution, under what the resolution has
-- bound since (`live`): what an action (actionBoard) or a joined change
-- (applyClauseStep) reads.
boardAsOf :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState -> GameState.GameState
boardAsOf resolving source board live =
  let under now was = was {Object.bindings = Object.bindings now}
      -- The object as the board has it, under its live bindings; one the
      -- board lacks, as it is live.
      carried oid = maybe id (\now -> Map.insertWith (\_ was -> under now was) oid now) (Game.lookupObject oid live)
   in board
        { GameState.objects = carried source (carried resolving (GameState.objects board)),
          GameState.detachedBindings = GameState.detachedBindings live,
          GameState.scratch = GameState.scratch live,
          GameState.snapshots = (GameState.snapshots board) {Snapshots.stackArchive = Snapshots.stackArchive (GameState.snapshots live)}
        }

-- CR 608.2e: a loop body cut into its actions, each the choices written ahead
-- of it and the instruction that acts on them. A body ending on a choice has
-- a last action that only chooses.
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
-- Resolve.recordTaken's "If you do". Yes when it recorded a game event, or when
-- the board changed. The board is every field but GameState.bookkeeping (what
-- an instruction may write whether or not it happened: supplies, caches,
-- loop tallies, repeatPicks, undone, fellShort) and GameState.snapshots (the
-- event log's CR 603.10 samples, the control sample and last known
-- information, written as the board changes). Both are skipped whole, so a
-- field added to either is not a difference; a field added anywhere else is.
--
-- CR 603.12 asks whether the trigger event occurred, CR 118.12 whether a cost
-- was chosen or started (Resolve.recordTaken). This is the implementation's test
-- for both, not a reading.
--
-- What is left are board fields an instruction writes whether or not it did
-- anything, each skipped here by name, with the case proving it. CR 121.4's
-- drewFromEmpty, an attempted draw: a regression fence, since no card in
-- data/cards/ hangs an "if you do" off a mandatory draw alone, and a "when you
-- do" after one asks how many it drew (fellShort). CR 607.2a's exiledWith
-- and CR 406.4's exilePiles, which applyEffectWith prunes after EVERY
-- instruction while a card can leave exile off that road, so the prune of a
-- stale key is no act: the scenarios "CR 118.12 Victimize after a token ceased
-- in exile returns nothing" (CR 704.5d; exiledWith) and "CR 118.12 Victimize
-- after a face-down card left exile returns nothing" (a land played from
-- exile; exilePiles). CR 702.30a's Object.controlClock, stamped by the control
-- sample applyEffectWith retakes after every instruction: Parun.ResolveSpec's
-- "CR 118.12 Victimize with no creature to sacrifice returns nothing". Every
-- bound AMOUNT, since a tally binds zero for an instruction that did nothing,
-- and a slot holding nothing else is dropped, so a FIRST zero bind is no
-- difference either: the scenario "CR 603.12 Synthetic Hollow Tithe taking no
-- life arms no reflexive", and for a tally CR 730.5's resumed resolution files
-- in detachedBindings, Parun.OutsideTheGameSpec's "CR 603.12 / 730.5 gameplay: a
-- zero tally a wish-taken spell files detached arms no reflexive". A vote tally
-- is compared, as the vote arm binds one only once a ballot is cast.
--
-- Compared, as no instruction changes them without an act: damagePreventedBy
-- (Damage.tallyPrevention runs only beside a DamagePrevented event),
-- Scratch.ambientAmounts (runPreventionRider, runDamageRewriteEffect and
-- Cost.tapForManaWith restore it before returning) and
-- CR 701.24a's Object.exposed (a settle exposes the top cards a seat sees, and
-- the one before the instruction exposed every card seen then).
--
-- Discounted: every slot Bookkeeping.loopGroups lists for its holder, a name
-- an object loop clears as it begins and fills with its members as it ends
-- (Arms.Zones.forEach), whether or not its body did anything; only that loop
-- writes the name. Parun.ResolveSpec's "CR 603.12 a loop's group of its
-- members is no act" is the case: no card puts a "when you do" or a mandatory
-- "if you do" after an object loop.
--
-- Proved: GameState.bookkeeping's skip by "CR 701.28f / 603.12 an ignored
-- convert arms no reflexive" (nextTimestamp), Parun.ResolveSpec's Victimize
-- case (nextEventGroup, fellShort) and the scenario "CR 608.2c Djinn of Wishes
-- exiles the revealed card when its controller doesn't play it" (sinceQuestion);
-- GameState.snapshots' by the ResolveSpec case (controlSample) and
-- Parun.AuraSpec's "CR 603.12 Thorin's Equipment go to its target, which then
-- deals damage equal to its power" (boardAtControlSample). The state half: the
-- scenario "CR 603.12 a choice that records no event still arms its when you
-- do".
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
                  TurnRegisters.wouldDraw = Set.empty
                },
            GameState.bookkeeping = GameState.bookkeeping before,
            GameState.snapshots = GameState.snapshots before,
            -- Written only at the turn handoff, which no instruction spans;
            -- `before`'s on both sides, so the comparison does not walk the game.
            GameState.history = (GameState.history gs) {History.pastTurns = History.pastTurns (GameState.history before)},
            GameState.drewFromEmpty = GameState.drewFromEmpty before,
            GameState.exiledWith = GameState.exiledWith before,
            GameState.exilePiles = GameState.exilePiles before,
            GameState.objects = objectTallyless (GameState.objects gs),
            GameState.detachedBindings = Map.filter (not . Map.null) (fmap tallyless (GameState.detachedBindings gs))
          }
   in Seq.length (TurnRegisters.events (GameState.turn after)) > Seq.length (TurnRegisters.events (GameState.turn before))
        || comparable before /= comparable after

-- Whether these instructions happened between the two states, as "if you do" and
-- "when you do" ask it: `happenedBetween`, but where every one only offers a
-- cast or a play (Children.offersPlay), whether a spell became cast (CR 601.2i)
-- or a land was played. A cast taken back is no cast, though the mana abilities
-- CR 734.1 lets its player keep are a difference. The scenarios
-- cr-601-2-helmut-zemo-gets-no-counter-for-a-cast-taken-back and
-- cr-601-2-chandra-torch-of-defiance-deals-two-when-the-cast-is-taken-back
-- prove it. And where every one shuffles objects in (Children.shufflesIn),
-- whether one moved, wherever a replacement sent it (CR 118.11): CR 701.24c's
-- shuffle of the library alone is not the cost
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

-- CR 603.12: does this instruction create a REFLEXIVE triggered ability? The arm
-- is resolved exactly as the arm itself resolves it (Projection.armedDelayedAbility,
-- then rule 702's minted roster), and the answer is the created ability's own
-- CLASSIFICATION -- its trigger condition -- never which card armed it.
armsReflexive :: ObjectId.ObjectId -> ObjectId.ObjectId -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> GameState.GameState -> Bool
armsReflexive resolving source effect gs = case effect of
  Effect.ArmDelayedTrigger arm ->
    maybe
      False
      ((== TriggerCondition.Reflexive) . TriggeredAbility.condition)
      (Foldable.asum [Projection.armedDelayedAbility resolving source arm gs, Keyword.mintedDelayedAbility (ArmDelayedTrigger.name arm)])
  _ -> False

-- The players a PlayerRef names, in CR 101.4's APNAP order -- playerRefPlayers
-- answers in PlayerId order and says so, leaving the ordering rule to its
-- caller. Its callers all ask for the same reason -- the seats a resolution cost
-- is offered to (CR 118.12a), the seats a printed "may" is offered to (CR
-- 603.5), the seats a CR 608.2d either-or is announced by, the seats CR 111.2
-- has creating tokens, the seats CR 201.4 has naming a card. Mana Leak's
-- reference names one and Rishadan
-- Cutpurse's names every opponent; the order is observable only where the
-- reference names more than one seat, which no printing in the pool does at the
-- naming caller (Petra Sphinx's is a target slot).
apnapPlayersOf :: PlayerRef.PlayerRef -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
apnapPlayersOf ref legal resolving source controller gs =
  let named = Slots.playerRefPlayers legal resolving source controller gs ref
   in filter (\pid -> Foldable.elem pid named) (Game.apnapOrder gs)

-- The players a PlayerRef names as DECIDERS -- a payer (CR 118.12), a "may"
-- asker (CR 603.5), an either-or chooser (CR 608.2d), a chooser (askedChooser)
-- -- read WITHOUT Players.resolution's CR 801.10 cut, which is for players the
-- effect affects. A departed decider stays named, so CR 800.4f and 800.4g can
-- answer for them. In PlayerId order.
decidersOf :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> PlayerRef.PlayerRef -> [PlayerId.PlayerId]
decidersOf legal resolving source controller gs ref =
  Maybe.fromMaybe [] (Players.named (Slots.resolutionReads legal resolving source controller gs) {Players.reaches = const True} gs ref)

-- decidersOf in CR 101.4's APNAP order, apnapPlayersOf's ordering, a seat named
-- twice (PlayerRef.Together) listed once. CR 801.5c: a named decider outside
-- the range is still the one asked.
-- The scenario
-- range-of-influence/cr-801-10-a-payer-outside-the-controller-s-range-is-still-offered-the-payment
-- (Cut the Tethers) proves it: the owner outside the range pays.
apnapDecidersOf :: PlayerRef.PlayerRef -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
apnapDecidersOf ref legal resolving source controller gs =
  let named = decidersOf legal resolving source controller gs ref
   in filter (\pid -> Foldable.elem pid named) (Game.apnapOrder gs)

-- The ONE seat a PlayerRef names, for a designation CR 726.3 and CR 727.3 give
-- to exactly one player at a time; a reference naming nobody or several moves
-- nothing (CR 101.3).
oneSeat :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> PlayerRef.PlayerRef -> Maybe PlayerId.PlayerId
oneSeat legal resolving source controller gs ref = case Slots.playerRefPlayers legal resolving source controller gs ref of
  [pid] -> Just pid
  _ -> Nothing

-- CR 110.2a: whose control each object a move puts onto the battlefield enters
-- under (Nothing for its owner, whom the funnel names), and who puts it there
-- (Nothing for that same player, Holder.Putter). The instructed player is the
-- resolving controller unless the rider names another (Endless Whispers' "that
-- player", Thieves' Auction's loop member) or each owner (Living Death); a
-- stated control leaves the resolving controller the putter (Verdant Mastery,
-- undying), and a division its own (Rootweaver Druid). A reference naming no
-- one player names nobody, so nothing moves (CR 101.3).
entryHandover :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> EntryController.EntryController -> Maybe (ObjectId.ObjectId -> (Maybe PlayerId.PlayerId, Maybe PlayerId.PlayerId))
entryHandover legal resolving source controller gs under =
  let seat = oneSeat legal resolving source controller gs
      handedTo putter who = (Just who, if who == putter then Nothing else Just putter)
   in case under of
        EntryController.Instructed who -> fmap (\pid -> const (Just pid, Nothing)) (seat who)
        EntryController.EachOwner -> Just (const (Nothing, Nothing))
        EntryController.Stated Nothing -> Just (const (Nothing, Just controller))
        EntryController.Stated (Just who) -> fmap (\pid -> const (Just pid, Just controller)) (seat who)
        EntryController.Divided (EntryDivision.MkEntryDivision putterRef slot underRef) -> do
          putter <- seat putterRef
          other <- seat underRef
          let handed = Map.findWithDefault Set.empty slot (Filter.slotObjects (Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)))
          Just (\oid -> handedTo putter (if Set.member oid handed then other else putter))

-- CR 608.2c / 800.4g: the ONE seat a choice opcode's own chooser reference
-- names, and who answers instead when that seat has LEFT the game.
--
-- A RELATION ("an opponent chooses") is a seat the controller names, as
-- Parun.Engine.Target.chooserOf names "an opponent's choice": out of
-- Players.chooserOffer, so CR 801.5c hands the choice to the nearest seat in the
-- relation to the controller's left where none is in range.
--
-- Any other reference naming nobody, or naming several where no printing writes
-- one, answers Nothing: that share of the instruction is ignored (CR 101.3).
--
-- The REASSIGNMENT is rule 800.4g's, and it is a choice rather than a fallback
-- to the controller: the object's controller picks the substitute, narrowed to
-- another opponent where the departed chooser was one of theirs
-- (Players.standIns). The departure
-- scenario "CR 801.5c a departed opponent's choice goes to the nearest opponent
-- out of range" proves the range half.
--
-- The chooser reference is read through decidersOf, so a departed chooser is
-- still named here and replaced.
--
-- CR 800.4f is the same situation for a COST and the opposite answer -- the cost
-- is not paid, and nobody is asked in the departed player's place -- which is
-- why it lives in payGatePaidBy and not here.
--
-- Parun.DepartureSpec's "CR 800.4g a departed player's choice is made by another
-- opponent" is what proves the reassignment.
--
-- The PLURAL askers -- Parun.Types.Optionality's (CR 603.5, Resolve.exercises)
-- and Parun.Types.OrElse's (CR 608.2d, Resolve.chosenBranch and
-- villainousPass) -- name their seats through apnapDecidersOf and hand each
-- departed one's answer over through the same Players.answering. Only the answer
-- moves: the seat bound as accepting or facing is still the one named.

-- CR 101.4b: the picks made so far in the enclosing loop that this seat knows
-- of, each beside its chooser: Scratch.loopPicks less another player's secret
-- ones (Call to the Void), which only Decide.privyTo's seats have seen.
earlierPicks :: PlayerId.PlayerId -> GameState.GameState -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId)
earlierPicks who gs =
  let known pick = not (LoopPick.secret pick) || Set.member who (Decide.privyTo (LoopPick.chooser pick) gs)
   in fmap (\pick -> (LoopPick.chooser pick, LoopPick.picked pick)) (Seq.filter known (Maybe.fromMaybe Seq.empty (Scratch.loopPicks (GameState.scratch gs))))

-- CR 101.4b: a pick joins the enclosing loop's record; outside one, nothing.
recordLoopPick :: LoopPick.LoopPick -> GameState.GameState -> GameState.GameState
recordLoopPick pick gs = gs {GameState.scratch = (GameState.scratch gs) {Scratch.loopPicks = fmap (|> pick) (Scratch.loopPicks (GameState.scratch gs))}}

-- CR 608.2d's choice in a shared zone, hoisted so that every opcode making one
-- asks it the same way: the candidates are the ability's own reading of the
-- Filter whoever chooses (CR 109.5), chosenCandidates' sweep read live off the
-- board before the instruction acts (CR 608.2c), and the chooser is reached
-- through askedChooser, CR 800.4g included. The chooser is named only where the
-- count leaves a real choice, so CR 800.4g's reassignment is never asked for a
-- choice with one answer.
--
-- The count is pickCounted's, read here -- Teferi, Hero of Dominaria's "up to
-- two lands".
--
-- Each prompt carries earlierPicks (CR 101.4b). Beside the picks, the
-- seat that was asked, pickCounted's; nobody for a pick made at random.
--
-- CR 608.2d: a seat is offered only what `offered` says the instruction can act
-- on. A random pick is not narrowed (Tyrant of Discord's and Metzali, Tower of
-- Triumph's rulings).
chosenPermanents :: Members -> AnyNumberOf.AnyNumberOf -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> ChosenPermanents.ChosenPermanents -> Game.Type.Game (Maybe PlayerId.PlayerId, [ObjectId.ObjectId])
chosenPermanents offered purpose legal resolving controller source choice = do
  gs <- boardOf offered
  live <- State.get
  let candidates = stillPresent live (Slots.chosenCandidates legal resolving controller source gs choice)
      chooser = ChosenPermanents.chooser choice
      count = ChosenPermanents.count choice
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      viewOf = Slots.effectViewOf resolving source legal gs
      amount = maybe 0 Integer.toNaturalSaturating . Quantity.evaluateFor viewOf context gs resolving source
      weighs = Quantity.evaluateFor viewOf context gs resolving
      differentIn = ChosenPermanents.differentIn choice
      -- CR 608.2d: each pick within the total and sharing no differentIn
      -- value with those before it, chooseCardFromAmong's bounds.
      apart taken oid = Foldable.length (differing differentIn gs (oid : taken)) == Foldable.length taken + 1
      bounds =
        Foldable.toList (fmap (withinTotal weighs amount) (ChosenPermanents.total choice)) <> (Monad.guard (not (Set.null differentIn)) *> [apart])
      admits = if Foldable.null bounds then Nothing else Just (\taken oid -> Foldable.all (\bound -> bound taken oid) bounds)
  case ChosenPermanents.selection choice of
    -- Randomness asks no seat: chooseCardFromAmong's AtRandom, the count's
    -- picks distinct and a ceiling drawn in full.
    --
    -- Unprinted: a random pick beside a chooser other than the resolving
    -- controller, or beside an "up to" count, would need a reading of who
    -- draws and how many; Parun.EffectLintSpec's "no random permanent pick
    -- names a chooser or an up-to count" keeps it out of card data.
    CardSelection.AtRandom -> (,) Nothing <$> Game.drawDistinct Prompt.RandomObject (maybe (List.genericLength candidates) amount (HowMany.quantity count)) candidates
    -- CR 406.4: a face-down exiled candidate is offered by pile (Target.onePiled);
    -- the scenario "CR 406.4 Blight Herder names bob's face-down pile twice"
    -- proves it.
    CardSelection.ByChoice ->
      pickByChooser
        resolving
        source
        controller
        legal
        chooser
        (\who -> let earlier = earlierPicks who gs in Target.onePiled source earlier (\decider asked pool -> Prompt.ChoosePermanent decider asked source pool earlier Nothing) who)
        (\decider who pool ceiling_ -> Prompt.ChooseAnyNumber decider who source purpose pool ceiling_ (earlierPicks who gs))
        amount
        count
        admits
        (case offered of Possible _ can -> filter (\oid -> can oid gs) candidates; Present -> candidates; LastKnown -> candidates)

-- CR 608.2d: may a candidate join the picks so far under a TotalCap? Each is
-- weighed against its own projection, a negative weight counting as it is (CR
-- 107.1b, and Destined Confrontation's ruling that a power less than 0
-- subtracts) and an unevaluable one as zero (CR 107.2). Proved by the scenarios
-- "Destined Confrontation offers a second creature only within the power
-- left" and "CR 107.1b Destined Confrontation counts a negative power as it
-- is".
withinTotal :: (ObjectId.ObjectId -> Quantity.Type.Quantity -> Maybe Integer) -> (Quantity.Type.Quantity -> Natural.Type.Natural) -> TotalCap.TotalCap -> [ObjectId.ObjectId] -> ObjectId.ObjectId -> Bool
withinTotal weighs amount (TotalCap.MkTotalCap weight most) taken oid =
  Foldable.sum (fmap (\pick -> Maybe.fromMaybe 0 (weighs pick weight)) (oid : taken)) <= toInteger (amount most)

-- Game.pickCounted with the seat a chooser ref names, for chosenPermanents and
-- chooseCardFromAmong. CR 801.5a under a limited range: the seat is settled
-- FIRST and offered only what is `choosable` by it. Under an unlimited range the
-- seat is asked only where a real choice remains. The scenario
-- range-of-influence/cr-801-5a-a-chooser-handed-the-choice-names-only-permanents-in-their-own-range
-- proves the cut on permanents, blight-herder's beside it the one on cards, and
-- planechase/cr-801-18-a-phenomenon-s-chooser-names-a-creature-outside-their-range
-- the exemption.
--
-- CR 733.3 inside a RepeatIf (Bookkeeping.repeatPicks): the seat is settled first
-- here too, and offered nothing it is refused; what an asked seat picks is
-- recorded for the arm (Zones.repeatIf).
pickByChooser ::
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  PlayerId.PlayerId ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  PlayerRef.PlayerRef ->
  (PlayerId.PlayerId -> [ObjectId.ObjectId] -> Game.Type.Game (Maybe ObjectId.ObjectId)) ->
  (Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Maybe Natural.Type.Natural -> Prompt.Prompt (Set.Set ObjectId.ObjectId)) ->
  (Quantity.Type.Quantity -> Natural.Type.Natural) ->
  HowMany.HowMany ->
  Maybe ([ObjectId.ObjectId] -> ObjectId.ObjectId -> Bool) ->
  [ObjectId.ObjectId] ->
  Game.Type.Game (Maybe PlayerId.PlayerId, [ObjectId.ObjectId])
pickByChooser resolving source controller legal chooser one_ several amount count admits candidates = do
  gs <- State.get
  let named = namesChooser legal resolving source controller gs chooser
      asked = askedChooser resolving source controller legal chooser
      unlimited = Map.null (RangeOfInfluence.unwrap (GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs))))
      refusals = maybe Map.empty RepeatPicks.refused (Bookkeeping.repeatPicks (GameState.bookkeeping gs))
  (seat, picked) <-
    if unlimited && Map.null refusals
      then Game.pickCounted named asked one_ several amount count admits candidates
      else do
        seat <- if named then asked else pure Nothing
        now <- State.get
        let reachable = choosable source controller now
            offered who oid = reachable who oid && not (Set.member oid (Map.findWithDefault Set.empty who refusals))
        case seat of
          Nothing -> pure (Nothing, [])
          Just who -> Game.pickCounted True (pure (Just who)) one_ several amount count admits (filter (offered who) candidates)
  -- CR 733.3: a pick a seat was asked for joins its RepeatIf run's record.
  Foldable.for_ seat $ \who ->
    Monad.unless (Foldable.null picked) $
      State.modify' (\g -> g {GameState.bookkeeping = (GameState.bookkeeping g) {Bookkeeping.repeatPicks = fmap (\picks -> picks {RepeatPicks.picked = Map.insertWith Set.union who (Set.fromList picked) (RepeatPicks.picked picks)}) (Bookkeeping.repeatPicks (GameState.bookkeeping g))}})
  pure (seat, picked)

-- | CR 801.5a: may `who` be offered this object by an instruction of `controller`'s
-- `source`? A permanent within the chooser's range (CR 801.2d). A card nobody
-- controls where its owner is in the CONTROLLER's range instead (CR 801.10,
-- 108.4a), whatever the chooser's: CR 801.5c's own Fact or Fiction example hands
-- a chooser cards outside theirs
-- (range-of-influence/cr-801-5c-an-opponent-out-of-range-of-fact-or-fiction-s-*). Anything for a planar source (CR 801.18), and
-- an object that is gone, which has no zone or controller left to ask of (CR
-- 608.2h).
choosable :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> Bool
choosable source controller gs =
  let grants = Projection.controlGrants gs
      ranger who oid = if Set.member oid (GameState.battlefield gs) then who else controller
   in \who oid ->
        not (Map.member oid (GameState.objects gs))
          || Foldable.all (\you -> Projection.objectInRangeGiven grants you oid gs) (Plane.rangePerspective source (ranger who oid) gs)

-- Whether a chooser ref names a seat to ask, askedChooser's test without its ask.
namesChooser :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> PlayerRef.PlayerRef -> Bool
namesChooser legal resolving source controller gs ref = case ref of
  PlayerRef.Relative relation -> not (Foldable.null (Players.chooserOffer controller gs relation))
  _ -> Foldable.length (decidersOf legal resolving source controller gs ref) == 1

askedChooser :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerRef.PlayerRef -> Game.Type.Game (Maybe PlayerId.PlayerId)
askedChooser resolving source controller legal ref = do
  gs <- State.get
  case (ref, decidersOf legal resolving source controller gs ref) of
    (PlayerRef.Relative relation, _) -> Players.chooseOne controller source Nothing (Players.chooserOffer controller gs relation)
    (_, [named]) -> Players.answering controller source named
    _ -> pure Nothing

-- CR 701.3a for several movers going to their destinations together. A loop's
-- wait for its pass to end (poolFor), so every member's pick is made before
-- anything moves. A mover named for several destinations goes to the one its
-- controller picks (CR 301.5c / 303.4d). The scenario
-- reckless-crew-attaches-an-equipment-picked-twice-to-one-dwarf-and-sacrifices-neither
-- proves both.
--
-- CR 608.2f: every move is judged on the board before the first, as
-- aura/cr-303-4j-bruna-gathers-an-aura-beside-tattoo-ward proves.
--
-- CR 613.7m: they take CR 701.3c's stamps in APNAP order, each seat choosing its
-- own, asked before the fold that mints them, as turnPermanentsOver asks -- and
-- only of the movers the move will restamp (CR 701.3b).
-- data/scenarios/restamp's "orders Auras attached together" pair (Glamer
-- Spinners) proves the order.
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

-- The board an ask reads its candidates off: the live one but for a sacrifice's
-- (actionBoard).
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

-- CR 608.2d: could a move with these riders put the object onto the battlefield?
-- Not where an entry prohibition bars it (the funnel's EntryRestriction.prohibited
-- gate, and its entry loop's first ask, prohibitedArrival), nor where the card
-- itself does (the move's Event.cardStaysPut), nor where it is a token off the
-- battlefield (CR 111.8), nor where it is an Aura with nothing to enchant among
-- the hosts CR 303.4f gives it, or those the riders name (CR 303.4g, 303.4i;
-- hostsNamed). Shared by the MoveToZone arm and effectIsImpossible, so the offer
-- and the pick cannot disagree. The scenarios
-- cr-303-4i-evershrike-offers-no-aura-that-cant-enchant-it and
-- cr-303-4i-dragon-breath-isn-t-offered-for-a-creature-with-protection-from-red
-- prove the riders' half.
canEnter ::
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  PlayerId.PlayerId ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  EntryRiders.EntryRiders count ability ->
  ObjectId.ObjectId ->
  GameState.GameState ->
  Bool
canEnter resolving source controller legal entry target g =
  let barred = maybe False (\from -> EntryRestriction.prohibited target from g) (Game.zoneOf target g)
      shown = if EntryRiders.transformed entry then Attach.showingFace (fmap Face.name (Game.cardOf target g >>= Card.backFace)) target g else g
      asItself = Maybe.isNothing (EntryRiders.faceDown entry) && Seq.null (EntryRiders.characteristics entry)
      staysPut = Foldable.any (Event.cardStaysPut entry) (Game.cardOf target g) || Foldable.any Game.tokenHasLeftTheBattlefield (Game.lookupObject target g)
      owner = fmap Object.owner (Game.lookupObject target g)
      chooser = entryHandover legal resolving source controller g (EntryRiders.under entry) >>= \seats -> fst (seats target) Applicative.<|> owner
      hostless = case chooser of
        Just who -> asItself && Set.member Subtype.Aura (Projection.subtypesOf target shown) && Foldable.null (hostsNamed resolving source controller legal entry g shown (Attach.entryHostsFor who target shown))
        Nothing -> False
      refused = asItself && EntryRestriction.prohibitedArrival chooser target shown
   in not barred && not staysPut && not refused && not hostless

-- CR 608.2d: may an Effect.Search naming no library, which is a card's "put"
-- rather than a search (CR 701.23b), offer the card? Not where it would put it
-- onto the battlefield and it can't enter (canEnter), under the player the card
-- names or else the searcher (CR 110.2a). A search of a library finds the card
-- all the same (CR 701.23a), and so does a put attached to a fixed host:
-- Danitha, Benalia's Hope's ruling (2022-09-09) lets a card that can't be
-- attached to her be chosen. Shared by the Search arm and effectIsImpossible, so
-- the offer and the pick cannot disagree. The scenario
-- cr-608-2d-swift-warkite-under-grafdiggers-cage-offers-only-the-hand-s-creature
-- proves it.
mayBePut ::
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  PlayerId.PlayerId ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  Set.Set Zone.Zone ->
  SearchDestination.SearchDestination ->
  Maybe EntryController.EntryController ->
  PlayerId.PlayerId ->
  ObjectId.ObjectId ->
  GameState.GameState ->
  Bool
mayBePut resolving source controller legal zones destination under searcher oid gs =
  let riders = EntryRiders.defaultValue {EntryRiders.under = Maybe.fromMaybe (EntryController.Instructed (PlayerRef.Specific searcher)) under}
      puts = Foldable.elem destination [SearchDestination.Battlefield, SearchDestination.BattlefieldTapped]
   in Set.member Zone.Library zones || not puts || canEnter resolving source controller legal riders oid gs

-- CR 608.2d: the view with Filter.View.canEnterBattlefield answered, canEnter
-- asked with the default riders under each player still in the game.
asEntrant ::
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  GameState.GameState ->
  ObjectId.ObjectId ->
  Filter.View ->
  Filter.View
asEntrant resolving source legal gs oid view =
  view {Filter.canEnterBattlefield = Foldable.any (\pid -> canEnter resolving source pid legal EntryRiders.defaultValue oid gs) (Game.stillPlaying gs)}

-- Slots.matchingFromAmong for a ChosenCardFromAmong's own filter, which may ask
-- Filter.CanEnterBattlefield: Thieves' Auction's pick, which its 2004 ruling
-- keeps from a card that can't be returned to the battlefield. Proved by the
-- scenario
-- thieves-auction-ends-with-a-land-worms-of-the-earth-bars-left-in-exile.
choosableFromAmong ::
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  ObjectId.ObjectId ->
  PlayerId.PlayerId ->
  ObjectId.ObjectId ->
  GameState.GameState ->
  Filter.Type.Filter Keyword.Type.Keyword ->
  [ObjectId.ObjectId] ->
  [ObjectId.ObjectId]
choosableFromAmong legal resolving controller source gs =
  Slots.matchingFromAmongWith (asEntrant resolving source legal gs) legal resolving controller source gs

-- CR 303.4f, 303.4i: those of `hosts` the riders let the entering permanent be
-- attached to: every one where they name none, else those the effect's filter
-- describes (which describes objects, never players) or the slot names. Shared
-- by the MoveToZone arm's choice of host and canEnter. The slot is read off
-- `live`, the filter on `board`, which shows the permanent as it will enter.
hostsNamed ::
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  PlayerId.PlayerId ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  EntryRiders.EntryRiders count ability ->
  GameState.GameState ->
  GameState.GameState ->
  [Recipient.Recipient] ->
  [Recipient.Recipient]
hostsNamed resolving source controller legal entry live board hosts =
  let among named = filter (\host -> Foldable.elem host named) hosts
   in case EntryRiders.attachedTo entry of
        Nothing -> hosts
        Just (EntryHost.Chosen _ _ filter_) -> among (fmap Recipient.ToObject (Slots.matchingFromAmong legal resolving controller source board filter_ (Maybe.mapMaybe Recipient.objectOf hosts)))
        Just (EntryHost.Specified slot) ->
          let objects = filter (not . Count.lostToHiddenZone live) (Maybe.fromMaybe [] (boundMembers legal resolving slot live))
           in among (fmap Recipient.ToObject objects <> playersIn slot legal)

-- | CR 303.4i / 608.2b: the players a slot names, those still legal, as hosts.
playersIn :: SlotName.SlotName -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> [Recipient.Recipient]
playersIn slot legal = filter (Maybe.isJust . Recipient.playerOf) (Slots.legalMany slot legal)

-- The objects an ObjectRef names, for every opcode whose ref may be a CR 608.2d
-- question: the asking arms are answered here in the Game monad, and every other
-- arm is objectRefObjects' pure sweep, read off the board as it stands (CR
-- 608.2c). The ONE asker, so no two opcodes can ask a ref differently; which
-- (opcode, arm) pairs a card may write is Parun.EffectLintSpec's inertChoosers.
--
-- Every ask reads its candidates off the board before the instruction acts and
-- filters the answer rather than trusting it.
--
-- `offered` is the calling opcode's, read by every arm that asks a player to
-- choose and by OneAmong's draw;
-- `forKind`, the counter kind the pick is for, by the chosen OneAmong arm alone
-- (Prompt.ChoosePermanent's, Exotic Pets).
askingObjects ::
  Members ->
  Maybe (CounterKind.CounterKind Keyword.Type.Keyword) ->
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  PlayerId.PlayerId ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  ObjectRef.ObjectRef ->
  Game.Type.Game [ObjectId.ObjectId]
askingObjects offered forKind resolving source controller legal chosen ref =
  let swept :: Game.Type.Game [ObjectId.ObjectId]
      swept = fmap (\gs -> Slots.objectRefObjects legal resolving controller source gs ref) (boardOf offered)
      -- CR 400.7j: a slot's discarded card a hidden zone holds is not found. The
      -- malcolm-alluring-scoundrel-offers-no-cast-* scenario proves it.
      findable = (\gs -> filter (not . Count.lostToHiddenZone gs)) <$> State.get <*> swept
   in case ref of
        -- Fall of the Thran's "two land cards from their graveyard": the count per
        -- chooser, DISTINCT cards (CR 608.2c's rules of English), asked in APNAP order
        -- (CR 101.4).
        ObjectRef.ChosenCardInGraveyard fromGraveyard -> chosenCardsInGraveyard offered legal resolving controller source fromGraveyard
        -- The arm above over CR 400.2's hidden zone, CR 402.3 deciding who may be
        -- asked.
        ObjectRef.ChosenCardInHand inHand -> chooseCardsInHand offered resolving source controller legal inHand
        -- The printed "from among them".
        ObjectRef.ChosenCardFromAmong from -> chooseCardFromAmong offered resolving source controller legal chosen from
        -- Randomness, asked of the interpreter.
        ObjectRef.RandomCard random -> randomCards resolving source controller legal random
        ObjectRef.RandomCardInGraveyard random -> randomCardsInGraveyard resolving source controller legal random
        -- Capricious Efreet's "one of them": the pool read or asked first, then one
        -- drawn from it. The pool's InSlot reads `legal`, so a target CR 608.2b made
        -- illegal is not among them. Zack Fair's "an Equipment that was attached to
        -- Zack Fair" is the controller's pick instead (CR 608.2d), unasked at one,
        -- and a pool holding a face-down exiled card is offered by pile (Target.onePiled):
        -- the scenario "CR 406.4 Mind Raker names bob's face-down pile" proves it.
        -- That pick is offered only what is `choosable`:
        -- range-of-influence/cr-801-5a-ruin-processor-is-not-offered-an-exiled-card-owned-outside-the-range.
        --
        -- `offered` narrows the pool for a draw too: one instruction both picks and
        -- acts (Haphazard Bombardment's 2018-04-27 and Chaos Defiler's 2022-10-07
        -- rulings). A card choosing at random in an instruction of its own
        -- (Metzali, Tower of Triumph) writes ChoosePermanents, whose draw
        -- chosenPermanents leaves whole.
        ObjectRef.OneAmong selection inner -> do
          named <- askingObjects offered Nothing resolving source controller legal chosen inner
          pool <- fmap (\gs -> possibleAmong offered gs named) (boardOf offered)
          Maybe.maybeToList <$> case selection of
            CardSelection.AtRandom -> Game.drawAmong Prompt.RandomObject pool
            CardSelection.ByChoice -> do
              reachable <- State.gets (\gs -> choosable source controller gs controller)
              Target.onePiled source Seq.empty (\decider who candidates -> Prompt.ChoosePermanent decider who source candidates Seq.empty forKind) controller (filter reachable pool)
        -- Tovolar's "any number of Human Werewolves you control", read off a board CR
        -- 702.145c has already turned him over on.
        ObjectRef.ChosenPermanents choice -> snd <$> chosenPermanents offered AnyNumberOf.Permanents legal resolving controller source choice
        -- Each ref asked or read in the order written, before anything moves; an
        -- object two refs name is named once.
        ObjectRef.AllOf refs -> fmap (ListUtils.nubOrd . Foldable.concat) (traverse (askingObjects offered forKind resolving source controller legal chosen) (NonEmpty.toList refs))
        -- Every other arm is a read. Exhaustive with no `_`, so a new arm has to say
        -- which it is: one answered [] by objectRefObjects but falling through here
        -- would name nothing.
        ObjectRef.InSlot _ -> findable
        ObjectRef.EachMatching filter_ -> case offered of
          LastKnown -> fmap (<>) swept <*> State.gets (\gs -> Slots.departedMatching legal resolving controller source gs filter_)
          Present -> swept
          Possible _ _ -> swept
        ObjectRef.EachCardInGraveyard _ -> swept
        ObjectRef.EachCardInYourHand -> swept
        ObjectRef.EachCardInHiddenZone _ -> swept
        ObjectRef.EachCard _ -> swept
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
        ObjectRef.DamageSourcesThisTurn _ -> swept
        ObjectRef.FromAnywhere _ -> swept
        ObjectRef.AtGrant _ -> swept
        ObjectRef.Specific _ -> swept

-- CR 608.2f: the members Effect.ForEach runs its body over, swept once. A card
-- the controller chooses from among a bound group is asked here (Chandra,
-- Pyromaster's "Choose an instant or sorcery card exiled this way", proved by
-- the scenario chandra-pyromaster-casts-three-copies-of-an-exiled-spell), and so is one
-- chosen from a hand (Sylvan Library's scenarios); every other ref is objectRefRecipients' read, and Parun.EffectLintSpec's inertChoosers
-- keeps a card from writing any other chooser here.
loopMembers :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game [Recipient.Recipient]
loopMembers resolving source controller legal chosen ref = case ref of
  ObjectRef.ChosenCardFromAmong _ -> fmap Recipient.ToObject <$> askingObjects Present Nothing resolving source controller legal chosen ref
  ObjectRef.ChosenCardInHand _ -> fmap Recipient.ToObject <$> askingObjects Present Nothing resolving source controller legal chosen ref
  _ -> State.gets (\gs -> objectRefRecipients legal resolving controller source gs ref)

-- CR 701.9a's move for every Effect.Discard arm, once the cards are named:
-- each seat's cards through the shared discard funnel, so the discard is
-- recorded for a trigger to read. The funnel's own answers come back for the
-- binding below; a move that did not complete answers Nothing and is dropped.
-- One event group across the seats, CR 101.4's "simultaneously", whose close
-- asks CR 401.4's arrangement of what a redirect put into a library and CR
-- 404.3's of what reached a graveyard. The cause
-- is Event.resolvingDiscardCause's: a CR 118.12 cost is no effect. `selection`
-- is whether the instruction drew the cards at random (CR 701.9b).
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
  -- The cards "discarded this way", for a later effect of the same resolution
  -- to look back at -- Psychic Miasma's "if a land card is discarded this way".
  -- The CR 400.7 incarnations the funnel MINTED, never the hand ids it was
  -- handed: the hand incarnation no longer exists, so a reader of the
  -- destination zone could match none of them. Destroy's `buried` slot binds
  -- on exactly that argument.
  --
  -- The UNION across seats, since the slot is already a GROUP binding and a
  -- multi-seat discard is one event batch (CR 608.2f); at one seat that is the
  -- singleton it always was, so Psychic Miasma is unchanged.
  --
  -- No board filter of `buried`'s kind: CR 701.9c takes a card put somewhere
  -- other than its owner's graveyard to have been discarded all the same, so
  -- what the funnel moved is what was discarded wherever it landed. CR 400.7j
  -- then decides whether a later part of the effect can FIND it -- a public
  -- destination yes, a hidden one only if the card was revealed on the way
  -- (CR 701.9c) -- which is a question about the reader.
  --
  -- Bound onto `resolving` and as a GROUP, `buried`'s shape and for its reason:
  -- slotBindings reads live GameState unconditionally, which is what puts the
  -- slot in front of Filter.IsBound when the NEXT clause's gate is evaluated. A
  -- single binding would land in the target half of the context instead, where
  -- gateHolds does not look. Nothing is bound when nothing moved, so the gate
  -- finds an unbound slot and the "if" is false -- which is what the rider asks
  -- for.
  Foldable.for_ mDiscarded $ \bound ->
    Monad.unless (Foldable.null moved) (State.modify' (bindObjectsSlot resolving bound (Seq.fromList moved)))

-- CR 701.27a and CR 701.28a: turn each named permanent over. ONE function for
-- both opcodes, which is CR 701.28a said as code -- "this follows rules
-- 701.27a-g, 712.7, and 712.15", so a convert cannot pick up a gate a
-- transform lacks, nor miss one it has.
turnPermanentsOver ::
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  ObjectId.ObjectId ->
  PlayerId.PlayerId ->
  ObjectId.ObjectId ->
  ObjectRef.ObjectRef ->
  Game.Type.Game ()
turnPermanentsOver legal chosen resolving controller source ref = do
  -- WHICH permanents turn over, gathered BEFORE the turn (CR 608.2f).
  victims <- askingObjects Present Nothing resolving source controller legal chosen ref
  -- CR 613.7m: which of the swept victims will ACTUALLY take a stamp, ordered by
  -- their controllers. Asked BEFORE the write and off the pre-turn board, the
  -- gather's own reason (CR 608.2f), and `turnsOver` below is the whole
  -- membership question, so a permanent this instruction cannot turn over is no
  -- part of anybody's choice.
  gs0 <- State.get
  ordered <- Restamp.orderTurning (filter (turnsOver (Projection.projectAll gs0) resolving gs0) victims)
  gs <- State.get
  -- CR 701.27a: turn each victim over -- one assignment to Object.face, which
  -- is all a turn IS here, every characteristic read already resolving
  -- through Game.faceOf. The victims were enumerated ONCE above (CR 608.2f),
  -- ahead of this write so no member of the batch is judged against a board a
  -- sibling has already turned over on. WHICH face is
  -- Parun.Engine.Card.turnedOver's answer, off the card's layout, which
  -- withholds a turn from a permanent that is not double-faced (CR 701.27d)
  -- or whose other face is an instant or sorcery (CR 701.27e).
  --
  -- CR 701.27b: turning over is its own game action, so it records its own
  -- event -- Event.transformed, over the victims that ACTUALLY turned
  -- rather than the ones this instruction named, since the ways a turn
  -- is withheld leave nothing for CR 603.2 to fire on.
  --
  -- AFTER the fold, and the order is load-bearing: Parun.Engine.Card gives a
  -- transforming permanent only the SHOWN face's abilities, so a trigger
  -- printed on the face just turned to is among recordEvent's candidates only
  -- because the write has already happened. the data/scenarios/transform/
  -- cr-702-145c-701-27f-nightfall-* and cr-701-27g-a-turn-that-was-ignored-* scenarios
  -- are what prove it.
  --
  -- ONE fresh timestamp for the whole instruction (CR 701.27g), minted even
  -- when nothing turns over, and ONE whole-board projection, CR 702.145b's
  -- restriction being read off the layer fold. CR 613.7g's per-permanent stamp
  -- is a second thing, minted inside Game.turnFaceOver.
  --
  -- LEFT fold, where this was a right one before the stamp: the fold hands out
  -- CR 613.7g's timestamps, so it must run `ordered` forwards for the earlier
  -- stamp to go to the permanent CR 613.7m put first.
  let (now, g1) = Game.freshTimestamp gs
      g2 = Foldable.foldl' (flip (Game.turnFaceOver now)) g1 ordered
  State.put g2
  Event.transformed (Game.facesTurned (GameState.objects g1) (GameState.objects g2) ordered)

-- CR 701.27a over ONE object, asked rather than performed: whether this
-- instruction turns it over. The act itself is Game.turnFaceOver, shared with
-- Parun.Engine.Daytime's CR 702.145c/f sweep, and Game.turnsTo is the act's own
-- half of this question. What this adds is the gates that belong to an
-- INSTRUCTION rather than to the act: CR 701.27g's already-turned check, and
-- Parun.Engine.Event.Status.restrictsTransform -- CR 702.145b/e's "can't transform
-- except due to its daybound/nightbound ability", which the sweep is exempt
-- from, and CR 101.2's printed prohibition, which the sweep asks too.
--
-- Asked of the PRE-TURN board (CR 608.2f's simultaneous processing), so no member
-- of the batch is judged against a board a sibling has already turned over on,
-- and `pcs` is that board's projection.
turnsOver :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> Bool
turnsOver pcs resolving frozen oid =
  not (alreadyTurnedFor resolving oid frozen)
    && not (Event.restrictsTransform pcs frozen oid)
    && Maybe.isJust (Game.turnsTo oid frozen)

-- CR 701.27g. True when this resolution must be ignored: the resolving object is
-- an ability whose SOURCE is the very permanent being turned over (CR 113.7a),
-- and that permanent's last turn is later than the moment the rule measures that
-- ability from.
--
-- WHICH moment is the rule's two sentences, and they differ observably. An
-- ordinary ability is measured from when it was put onto the stack, which is its
-- own CR 613.7d timestamp. A DELAYED triggered ability is measured from when it
-- was CREATED, which is earlier and can sit on the far side of a turn-over its
-- placement stamp is on the near side of -- the scenario pair
-- transform/cr-701-27g-a-delayed-transform-is-measured-from-when-the-ability-was-created
-- is the board that tells the two apart. Every stamp comes from
-- Bookkeeping.nextTimestamp, so one `>` decides it and equality cannot arise.
alreadyTurnedFor :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
alreadyTurnedFor resolving victim gs =
  -- Both of the rule's narrowings at once, and a CLASSIFICATION of the
  -- resolving object throughout, never which card it is: Nothing unless the
  -- object is an ability OF the victim, and otherwise the moment to measure
  -- from. CR 726.2's sourceless inherent trigger has no permanent to be an
  -- ability of, so it falls out with the spells.
  let startedAt ability = case Object.source ability of
        Source.OfAbility activated
          | ActivatedAbilitySource.source activated == victim -> Just (Object.timestamp ability)
          | otherwise -> Nothing
        Source.OfTrigger triggered
          | TriggeredAbilitySource.source triggered == victim ->
              -- CR 603.7a's creation moment when there is one, and the placement
              -- stamp otherwise: an ability the source itself has carries none.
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

-- The cards in the named graveyards matching the filter, for
-- ChosenCardInGraveyard's TheController chooser -- ObjectRef.EachCardInGraveyard
-- is this same fold, spelled out at its own arm. A card in a
-- graveyard has no controller, so Filter.HeldBy Holder.Controller is vacuously False. APNAP
-- (CR 101.4) then ascending ObjectId, not the graveyard's own pile order (CR
-- 404.2), which no rule makes a batch's processing order.
graveyardCards :: Filter.Context -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> ZoneScope.ZoneScope -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
graveyardCards context bindings source controller gs scope filter_ =
  -- CR 608.2d: an OfEachOtherCandidate operand compares across every graveyard
  -- named (Filter.amongCandidates): Desecrator Hag's scenario under
  -- data/scenarios proves it.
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
-- what `offered` says the instruction can act on, proved by the scenario
-- entry-restriction/cr-608-2d-rise-of-the-witch-king-under-the-cage-offers-no-creature-card.
chosenCardsInGraveyard :: Members -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> ChosenCardInGraveyard.ChosenCardInGraveyard -> Game.Type.Game [ObjectId.ObjectId]
chosenCardsInGraveyard offered legal resolving controller source (ChosenCardInGraveyard.MkChosenCardInGraveyard chooser scope filter_ count total differentIn) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      amount = maybe 0 Integer.toNaturalSaturating . Quantity.evaluateFor viewOf context gs resolving source
      -- An up-to count's total weighs each chooser's own picks (withinTotal),
      -- as Game.pickCounted applies it. Proved by the scenarios "Lively Dirge
      -- returns two creature cards within total mana value 4" and "Lively
      -- Dirge offers no second creature card past total mana value 4".
      -- Beside it, chosenPermanents' differentIn bound, proved by the Eerie
      -- Ultimatum scenarios.
      apart taken oid = Foldable.length (differing differentIn gs (oid : taken)) == Foldable.length taken + 1
      bounds =
        Foldable.toList (fmap (withinTotal (Quantity.evaluateFor viewOf context gs resolving) amount) total) <> (Monad.guard (not (Set.null differentIn)) *> [apart])
      admits = if Foldable.null bounds then Nothing else Just (\taken oid -> Foldable.all (\bound -> bound taken oid) bounds)
      -- `made` is every card this pass has taken so far, beside
      -- who took it: CR 101.4b lets a later chooser know them.
      pickExactly made asked n candidates
        | n <= (0 :: Natural.Type.Natural) = pure made
        | otherwise = do
            picked <- Game.chooseAmong (\decider who pool -> Prompt.ChooseCardInGraveyard decider who source pool made) asked candidates
            case picked of
              Nothing -> pure made
              Just taken -> pickExactly (made |> (asked, taken)) asked (n - 1) (List.delete taken candidates)
      -- "Up to" is one ask over every candidate, through Game.pickCounted,
      -- naming the earlier picks grouped by chooser (CR 101.4b).
      pick made asked candidates = case count of
        HowMany.Exactly q -> pickExactly made asked (amount q) candidates
        HowMany.UpTo _ ->
          (\(_, taken) -> made <> Seq.fromList (fmap ((,) asked) taken))
            <$> Game.pickCounted
              True
              (pure (Just asked))
              (Game.chooseAmong (\decider who pool -> Prompt.ChooseCardInGraveyard decider who source pool made))
              (\decider who pool ceiling_ -> Prompt.ChooseAnyNumber decider who source AnyNumberOf.CardsInGraveyards pool ceiling_ (byChooser made))
              amount
              count
              admits
              candidates
      offerable = possibleAmong offered gs
      ask asked = fmap (fmap snd . Foldable.toList) . pick Seq.empty asked
  case chooser of
    Chooser.TheController -> ask controller (offerable (graveyardCards context legal source controller gs scope filter_))
    Chooser.EachInScope ->
      fmap (fmap snd . Foldable.toList) . Foldable.foldlM (\made pid -> pick made pid (offerable (Slots.graveyardCardsOf context gs pid filter_))) Seq.empty $
        Target.zoneScopePlayers (Plane.rangePerspective source controller gs) (Just controller) legal scope gs
    -- EachInScope's fold with the controller asked at every graveyard.
    Chooser.TheControllerInEach ->
      fmap (fmap snd . Foldable.toList) . Foldable.foldlM (\made pid -> pick made controller (offerable (Slots.graveyardCardsOf context gs pid filter_))) Seq.empty $
        Target.zoneScopePlayers (Plane.rangePerspective source controller gs) (Just controller) legal scope gs
    -- TheController's read with ONE chooser out of a slot, CR 800.4g's
    -- substitute for a departed one (askedChooser): an unfilled, illegal,
    -- non-player or many-valued slot names nobody, and nobody asked is nothing
    -- moved (CR 101.3). An empty pool asks for no substitute. The departure
    -- scenario
    -- cr-800-4g-a-dead-defending-player-s-choice-for-o-kagachi-is-made-by-another-opponent
    -- proves it.
    Chooser.BoundInSlot slot ->
      case offerable (graveyardCards context legal source controller gs scope filter_) of
        [] -> pure []
        pool -> askedChooser resolving source controller legal (PlayerRef.InSlot slot) >>= maybe (pure []) (\pid -> ask pid pool)

-- The seats an ObjectRef.ChosenCardInHand asks -- and an
-- ObjectRef.RandomCard reads -- in APNAP order. One list, not a chooser
-- plus a scope: CR 402.3 lets a player look only at their own hand. Through
-- playerRefPlayers, so an unfilled, illegal or non-player slot names nobody and
-- CR 101.3 ignores that share (CR 608.2b).
handChoosers :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> PlayerRef.PlayerRef -> [PlayerId.PlayerId]
handChoosers legal resolving source controller gs player =
  apnapPlayersOf player legal resolving source controller gs

-- CR 608.2d and CR 401.4: turn the effect's LibraryPlacement into the END each
-- moving object arrives at, and hand back the batch in the order the moves must
-- then be PERFORMED in. Both questions are asked before anything moves (CR
-- 608.2f): CR 608.2d once per object, asked of the OWNER in the sweep's APNAP
-- order (CR 101.4) unless the effect names who picks the end
-- (LibraryPlacement.EndChosenBy, asked through `chooserOf`); CR 401.4 once per
-- (owner, end) group of two or more, whose decider is the owner rather than CR
-- 608.2f's resolving controller -- except where the effect states a RANDOM
-- order, which takes that arrangement back from the owner and randomises the
-- group instead (CR 701.24a's standard), or names who orders it (LibraryPlacement.ArrangedBy, asked through `chooserOf`).
--
-- The arrangement answer names the cards from the chosen end INWARD, and
-- Game.insertIntoZone puts every arrival AT that end, so the batch is performed
-- in REVERSE of the arranged order -- one rule for both ends. A move the CR
-- 616.1 loop cancels (CR 614.6) simply does not arrive, and the rest keep their
-- owner's relative order.
--
-- Each arrival comes back with the number of cards to leave ABOVE it, nonzero
-- only at the top: LibraryPlacement.Beneath's depth, read through `depthOf`
-- once for the whole batch (CR 608.2h). moveOne arrives it on top and sinks it
-- that far, so a depth group arranged from the top inward lands in that order.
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
          -- Already gone (CR 603.7c). moveOne is a no-op, so nobody to ask.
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
              -- Prompt.Shuffle is the randomness channel the mulligan and CR
              -- 701.24a's own shuffle already go through, so the engine still
              -- rolls nothing; Game.honourShuffle refuses an answer that is not a
              -- permutation of the batch, which is what keeps a random order from
              -- inventing or destroying cards.
              LibraryPlacement.RandomOrder _ -> do
                answer <- Game.ask (Prompt.Shuffle batch)
                pure (Game.honourShuffle batch answer)
              _ -> do
                -- CR 608.2c / 608.2d: text naming who orders the batch hands
                -- CR 401.4's question to that player; a chooser naming nobody
                -- leaves it the owner's.
                named <- case placement of
                  LibraryPlacement.ArrangedBy arrival -> chooserOf (ArrangedArrival.chooser arrival)
                  _ -> pure Nothing
                let arranger = Maybe.fromMaybe owner named
                gs <- State.get
                answer <- Game.choose (Prompt.ArrangeLibraryArrivals (Decide.deciderFor arranger gs) arranger position batch)
                pure (Game.permute batch answer)
            pure (fmap (\oid -> (oid, spot)) (reverse ordered))
          -- One card is one order, which is CR 401.4's own "two or more".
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
        -- No other destination has ends, so nothing to settle and the funnel ignores
        -- the position it is handed.
        _ -> pure (fmap (\oid -> (oid, (LibraryPosition.defaultValue, 0))) targets)

-- CR 608.2h: the players a player Filter admits, in the order given, read as
-- the effect executes through Count.playerMatches; Nothing admits every one.
-- The `who` of Parun.Types.PlayersWho, Parun.Types.PlayerSacrifices and
-- Parun.Types.ChoosePlayer.
playersWho :: Count.ViewOf -> Filter.Context -> GameState.GameState -> Maybe (Filter.Type.Filter Keyword.Type.Keyword) -> [PlayerId.PlayerId] -> [PlayerId.PlayerId]
playersWho viewOf context gs who = filter (\pid -> Foldable.all (\f -> Count.playerMatches viewOf context gs f pid) who)

-- The same sweep as objectRefObjects, one step earlier: what an ObjectRef names
-- as RECIPIENTS. It exists because CR 115.4's "any target" includes a player and
-- CR 120.1 lets damage go to one, so DealDamage's InSlot arm must name something
-- no ObjectId can.
objectRefRecipients :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ObjectRef.ObjectRef -> [Recipient.Recipient]
objectRefRecipients legal resolving controller source gs ref =
  let reached = Players.reaches (Slots.resolutionReads legal resolving source controller gs)
   in case ref of
        ObjectRef.InSlot slot -> case Slots.slotGroup slot resolving gs of
          -- A group is objects; a player is something only a TARGET slot can hold.
          Just group -> fmap Recipient.ToObject (Foldable.toList group)
          -- CR 102.1 / 801.10: a player who has left, or is out of range, is dealt
          -- nothing, as ObjectRef.Players cuts them. The departure scenario
          -- cr-120-1-fate-unraveler-deals-nothing-to-a-player-who-has-left proves it.
          Nothing -> filter (Foldable.all reached . Recipient.playerOf) (Slots.legalMany slot legal)
        ObjectRef.EachMatching _ -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        ObjectRef.EachCardInGraveyard {} -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        ObjectRef.EachCardInYourHand -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        ObjectRef.EachCardInHiddenZone _ -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        ObjectRef.EachCard _ -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        ObjectRef.EachCardInExiledPile _ -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        ObjectRef.EachCardEncodedOnSource {} -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        ObjectRef.TopOfLibrary {} -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        ObjectRef.TopOfLibraryUntil {} -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        ObjectRef.TopOfGraveyard _ -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        ObjectRef.EachSpell _ -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        ObjectRef.EachAbility _ -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        ObjectRef.EachOnStack _ -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        -- CR 120.3a: a player is a damage recipient, at whatever width the
        -- reference has -- "each player" (CR 102.1), "each opponent" (CR 102.2,
        -- 109.5), the seat Stuffy Doll chose (CR 614.12a), Deflecting Palm's
        -- HolderOfBound -- in APNAP order (CR 608.2f), so CR 801.10's range and CR 102.1's departed seat are cut
        -- where every other reference cuts them. Parun.RangeOfInfluenceSpec's and
        -- Parun.DepartureSpec's Fanatic of Mogis prove both, and
        -- the scenario
        -- range-of-influence/cr-801-10-a-chosen-player-outside-the-controller-s-range-is-dealt-no-damage the chosen seat. The player Filter
        -- narrows them as the sweep beside it is read, as the effect executes (CR
        -- 608.2h): Disorder's "each player who controls a white creature", proved by
        -- the scenario
        -- cr-608-2c-disorder-deals-damage-to-each-player-who-controls-a-white-creature.
        -- The Condition narrows them at the same moment, PlayerRef.Candidate read as
        -- each: Outpace Oblivion's "each player who doesn't have max speed" (CR
        -- 702.179e), proved by the scenario
        -- outpace-oblivion-deals-two-to-each-player-without-max-speed.
        ObjectRef.Players (PlayersWho.MkPlayersWho playerRef who whose) ->
          let context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
              viewOf = Slots.effectViewOf resolving source legal gs
              holdsFor pid = Foldable.all (Condition.holds viewOf context gs source . Condition.forCandidate pid) whose
           in fmap Recipient.ToPlayer (filter holdsFor (playersWho viewOf context gs who (apnapPlayersOf playerRef legal resolving source controller gs)))
        -- No recipients: the answer needs the chooser asked, which askingObjects does.
        ObjectRef.ChosenCardInGraveyard {} -> []
        ObjectRef.ChosenCardInHand {} -> []
        ObjectRef.ChosenCardFromAmong {} -> []
        -- A read rather than a question, so the sweep above answers it -- and objects
        -- only, a group never holding a player.
        ObjectRef.EachCardFromAmong {} -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        -- No recipients, for the same reason.
        ObjectRef.RandomCard _ -> []
        ObjectRef.RandomCardInGraveyard _ -> []
        ObjectRef.OneAmong _ _ -> []
        ObjectRef.ChosenPermanents _ -> []
        -- A read, so the sweep answers it.
        ObjectRef.AttachedToBound _ -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        ObjectRef.HostOfBound _ -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        -- CR 120.3a: the attacked player is a damage recipient, and the attacked
        -- planeswalker is named by its own CR 115.4 tag, as Damage.combatRecipient names it.
        ObjectRef.AttackedBy slot -> filter (Foldable.all reached . Recipient.playerOf) (Slots.attackedBy legal resolving controller source gs slot)
        -- CR 120.1 / 608.2h: the latest of this turn's damage to the resolving
        -- controller whose source the Filter admits as it dealt the damage
        -- (Filter.dealtByView), and who controlled that source then: a spell's last
        -- known information once it has left the stack. Cut to the controller's
        -- table (CR 801.10) like every player a resolution names.
        ObjectRef.LastDamagerController by ->
          let context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
              admitted dealt = Filter.matches context (Filter.dealtByView dealt) by
              latest = Maybe.listToMaybe (reverse (filter admitted (Count.damageThisTurn ((== Just controller) . Game.damagedPlayer) gs)))
           in fmap Recipient.ToPlayer (filter reached (Maybe.maybeToList (latest >>= DamageEvent.dealtByController)))
        -- A read, so the sweep answers it.
        ObjectRef.DamageSourcesThisTurn _ -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        -- A read, so the sweep answers it.
        ObjectRef.FromAnywhere _ -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        ObjectRef.AtGrant _ -> []
        -- A read, so the sweep answers it.
        ObjectRef.Specific _ -> fmap Recipient.ToObject (Slots.objectRefObjects legal resolving controller source gs ref)
        -- Each ref's recipients in the order written, one named twice named once.
        ObjectRef.AllOf refs -> ListUtils.nubOrd (Foldable.concatMap (objectRefRecipients legal resolving controller source gs) refs)

-- The order for a per-object batch -- CR 608.2f's, and CR 701.44d's, which say
-- the same thing about the PRIMARY key: APNAP first, reading a player recipient
-- as that seat and an object as its controller's. Imposed here rather
-- than in objectRefRecipients, whose InSlot arm answers in Recipient (set)
-- order; this loop is the first reader that takes recipients one at a time.
--
-- The second key is a CHOICE, and which player makes it is the caller's, via
-- `chooserFor`: it is handed the group's own seat and answers who is asked, or
-- Nothing for nobody. CR 608.2f's secondary sentence gives it to the RESOLVING
-- CONTROLLER (`const (Just controller)`); CR 701.44d gives it to the player who
-- controls the permanents themselves (`id`), which is the only difference
-- between the two rules' orderings and the reason this takes a function.
--
-- Each seat's group is handed to its chooser as a Prompt.OrderForEach. Asked
-- once per group, in APNAP order of the groups; a group of one is not asked.
-- Game.permute keeps the engine's order for a non-permutation answer.
--
-- The GROUPING is what CR 701.44d's repeat clause describes as well: the first
-- APNAP seat holding any of the permanents keeps being first while it holds one,
-- so a whole seat's instructions run before the next seat's rather than
-- interleaving.
--
-- A recipient the board no longer holds has no controller and sorts last, which
-- is reachable rather than defensive (CR 400.7); two such share that bucket.
--
-- The seats' order is CR 101.4's APNAP order unless `start` names the seat a
-- card says to start with (Thieves' Auction's "starting with you"), and then it
-- is Game.walkFrom from that seat: turn order, or toward the side the card names.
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

-- The order `chooser` puts these in, each shown as the recipient it stands for
-- (Prompt.OrderForEach). Fewer than two have one order, so nobody is asked.
askOrder :: ObjectId.ObjectId -> PlayerId.PlayerId -> (a -> Recipient.Recipient) -> [a] -> Game.Type.Game [a]
askOrder resolving chooser shown members = case members of
  _ : _ : _ -> do
    gs <- State.get
    fmap (Game.permute members) (Game.choose (Prompt.OrderForEach (Decide.deciderFor chooser gs) chooser resolving (fmap shown members)))
  _ -> pure members

-- WHOSE a recipient is: a player recipient is that seat, an object's is its
-- controller (CR 110.2) -- and CR 608.2h's last known information for an object
-- the board no longer holds, which is reachable rather than defensive (CR
-- 400.7): Effect.ForEach walks the permanents a destruction already removed.
-- Read as playerRefPlayers reads it (Projection.controllerAsMoved) for the
-- effect's `source`, so the order and the printed "its controller" agree about a
-- stolen creature's exiled card.
-- CR 701.44c asks for the same read by name, and reading it here is what keeps
-- this and exploreOne agreeing about whose a departed permanent is.
-- Nothing only where neither answer exists; each caller says what it does with
-- that.
recipientSeat :: ObjectId.ObjectId -> GameState.GameState -> Recipient.Recipient -> Maybe PlayerId.PlayerId
recipientSeat source gs recipient = case recipient of
  Recipient.ToPlayer pid -> Just pid
  _ -> Recipient.objectOf recipient >>= \oid -> Projection.controllerAsMoved source oid gs

-- CR 701.21a: which player one Effect.Sacrifice instructs, as a pairing rather
-- than a performance -- the whole sweep goes to Event.sacrificeAll as one CR
-- 608.2f batch, so this names each member's sacrificing player and performs
-- nothing. The rule's second sentence -- "a player can't sacrifice ... something
-- that's a permanent they don't control" -- is what makes the arms observably
-- different rather than two spellings of one thing.
--
-- EffectController names this effect's controller and lets the funnel REFUSE,
-- which is the printed "sacrifice it": Ray of Command stealing a Thatcher Revolt
-- token before its delayed "sacrifice those tokens" turns on leaves the token on
-- the battlefield, and Parun.ResolveSpec's "CR 701.21a a stolen token is not
-- sacrificed by the player who was told to sacrifice it" is the proof.
--
-- PermanentController reads the controller off the permanent instead (CR 613.1b's
-- layer 2), which is the printed "[that permanent]'s controller sacrifices it" --
-- CR 701.54c's three-temptation tier, whose blocker its own controller
-- sacrifices. Rule 701.21a can never refuse this arm, by construction. Read off
-- the board the BATCH was swept from, which is the same board the funnel judges
-- its two refusals against (CR 608.2f). Nothing to pair for an object that is
-- gone or has no controller (CR 400.7), which is also how the funnel answers.
--
-- PermanentOwner names the permanent's owner (CR 108.3), Animate Spell's
-- "enchanted card's owner sacrifices it", and lets the funnel refuse as
-- EffectController does where the owner does not control it.
sacrificerFor :: Sacrificer.Sacrificer -> PlayerId.PlayerId -> GameState.GameState -> ObjectId.ObjectId -> Maybe (PlayerId.PlayerId, ObjectId.ObjectId)
sacrificerFor sacrificer controller gs oid = case sacrificer of
  Sacrificer.EffectController -> Just (controller, oid)
  Sacrificer.PermanentController -> fmap (\pid -> (pid, oid)) (Projection.controllerOf oid gs)
  Sacrificer.PermanentOwner -> fmap (\obj -> (Object.owner obj, oid)) (Game.lookupObject oid gs)

-- slotGroup's singular: the ONE object bound at a slot, read live off the
-- resolving object rather than out of `chosen`, which is a PROJECTION -- CR
-- 601.2c's targets under CR 700.2d's names, gated on CR 608.2b legality. A
-- binding an earlier effect DEFINED is not a target, and is read here under the
-- name the card prints: CR 700.2d keeps two instances of one repeated mode apart
-- by emptying that name around each (Resolve.withDefinedSlots) rather than by a
-- rename this reader would have to follow. See bindObjectsSlot's note, and CR
-- 603.7c for why the binding exists.
--
-- Nothing when the slot is unbound, holds a group, names several targets, or
-- names a player: both callers want one object or none.
slotOne :: SlotName.SlotName -> ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
slotOne slot resolving gs = do
  obj <- Game.lookupObject resolving gs
  Map.lookup slot (Binding.objectSlots (Object.bindings obj))

-- slotOne's PLAYER twin (CR 115.1), read the same way and with the same
-- collapse: a slot that is unbound, holds a group, or holds an object names
-- nobody. CR 702.116a's loop slot is the one reader.
slotOnePlayer :: SlotName.SlotName -> ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
slotOnePlayer slot resolving gs = do
  obj <- Game.lookupObject resolving gs
  Map.lookup slot (Binding.playerSlots (Object.bindings obj))

-- The ONE player a slot names, from CR 608.2b's surviving recipients first and
-- from the resolving object's own bindings otherwise. Two sources for
-- fromAmongMembers' reason one recipient kind over: CR 608.2f's loop binds this
-- iteration's member into the handed-down maps and never onto the object, and a
-- slot an earlier effect defined is only on the object. Nothing where the slot
-- names none or several.
onePlayerNamed :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
onePlayerNamed legal slot resolving gs = case Maybe.mapMaybe Recipient.playerOf (Slots.legalMany slot legal) of
  [pid] -> Just pid
  _ -> slotOnePlayer slot resolving gs

-- CR 508.4: what an entry rider says the arriving creature attacks. Nothing: it
-- does not enter attacking. AttackChoice.Any: its controller chooses, which
-- Combat.putOntoBattlefieldAttacking asks. AttackChoice.Specified: the effect
-- specified it (CR 702.49c), read through CR 608.2h for a slot whose object has
-- left (ninjutsu's returned creature, CR 400.7). A slot naming no creature that
-- was attacking specifies nothing to attack, so nothing enters attacking.
--
-- AttackChoice.Under is CR 702.116a's narrowing: the slot names a PLAYER rather than an
-- object, and a slot naming none narrows to nobody, so nothing enters attacking
-- -- the myriad iteration whose opponent has left the game (CR 800.4a).
--
-- EntryAttack.ThatPlayer is AttackChoice.Specified over a slot naming a player: the
-- effect said which player, so nobody chooses and that player's planeswalkers
-- are no candidates. The scenario
-- shark-shredders-creature-attacks-the-damaged-player-not-their-planeswalker
-- proves it.
entryAttack :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> EntryRiders.EntryRiders count ability -> GameState.GameState -> Maybe AttackChoice.AttackChoice
entryAttack legal resolving entry gs = case EntryRiders.attacking entry of
  Nothing -> Nothing
  Just EntryAttack.Chosen -> Just AttackChoice.Any
  Just (EntryAttack.SameAs slot) -> do
    named <- slotOne slot resolving gs
    fmap AttackChoice.Specified (Game.attackTargetWithLastKnown named gs)
  Just (EntryAttack.UnderPlayer slot) -> fmap AttackChoice.Under (onePlayerNamed legal slot resolving gs)
  Just (EntryAttack.ThatPlayer slot) -> fmap (AttackChoice.Specified . AttackTarget.OfPlayer) (onePlayerNamed legal slot resolving gs)

-- CR 707.12: "the copy is created in the same zone the object is in and then
-- cast". The copy this mints is what `offerCast` above offers in the original's
-- place, so the original stays where it lies -- Mizzix's Mastery's exiled card
-- is still in exile once the copy has been cast, which is what
-- Parun.CopySpec's Mizzix's Mastery case proves.
--
-- Source.OfCardCopy and not OfCard, which is CR 704.5e's whole distinction: this
-- copy ceases to exist anywhere but the stack and the battlefield, where the card
-- it copies does not. CR 723.3c's prepare copy is the other minter of that source
-- and the road the cast itself already travels.
--
-- The SAME PRINTING as the original rather than an interned one of its own
-- (Parun.Engine.Prepare.mint's road), because nothing is narrowed here: CR 707.12
-- copies the object whole, so the copy's card is the copied card. Its copiable
-- values ride along the same way -- an original carrying a CR 707.2 snapshot
-- hands that snapshot on (a copy of a copy has the copied values, not the
-- printed ones), and an original carrying none leaves the copy reading its
-- printing, which is what Parun.Engine.Projection.View.copiableCharacteristics
-- answers for both. That first limb is a REGRESSION FENCE rather than a proved
-- line: the one stamped original a producer in data/cards/ reaches is paradigm's
-- archived spell below, whose stamp is its own printed values.
--
-- Object.newIncarnation for everything else, CR 400.7's forgetting: the copy is
-- a new object, so no counter, designation or announced cost of the original's
-- rides onto it, and a field added to Object is reset here by construction.
--
-- Its OWNER is the caster, which CR 112.2a states outright -- "the owner of that
-- copy is the player who is instructed to create it and given permission to cast
-- it". The hand, library or graveyard it is put into is the one the original lies
-- in, whoever's that is, so it is cast from there (Object.castFromPileOf):
-- Reversal of Fortune's ruling of 2004-12-01, "the spell is cast from your
-- opponent's hand, not yours". The scenario
-- vega-the-watcher-draws-for-a-copy-reversal-of-fortune-casts-from-an-opponent-s-hand
-- proves it.
--
-- No zone-change event, Parun.Engine.Prepare.mint's reason: the copy is CREATED
-- in that zone rather than moved there, so nothing was exiled or discarded and
-- no zone-change trigger has an event to watch.
--
-- A SPELL that has left the stack is copied from Snapshots.stackArchive (CR
-- 608.2h), and its copy is created in exile: an object in no zone has no "same
-- zone", and rule 702.192a's "create a copy of this object in exile" is the one
-- producer whose reference outlives its spell (Keyword.paradigmCopy).
--
-- Any other object that has left is copied from its last known information (CR
-- 608.2h), in the zone it left: God-Eternal Kefnet's ruling (2019-05-03), "if
-- the card leaves your hand before Kefnet's triggered ability resolves, you'll
-- copy it using its last known information", the copy "created in and cast from
-- your hand". The scenario "CR 608.2h Kefnet copies a revealed card cast in
-- response" proves it.
--
-- Nothing for an object with no card behind it (Game.printingIdOfSource): an
-- offer over a copy that cannot be made is not made, which is offerCastOnce's
-- own posture for a reference that named nothing.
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

-- CR 615.5: a shield's additional effect, baked with the installing
-- resolution's legal targets, CR 109.5's "you", CR 113.7's source and what
-- it resolves as, and whether it is optional, the environment the rider runs
-- in long after that resolution is gone. Nothing for a shield with no rider.
--
-- From `legal`: a target CR 608.2b dropped is not affected by the rider either,
-- and legality is not checked again when the damage is prevented. The scenarios
-- acolytes-reward-deals-nothing-to-a-second-target-illegal-as-it-resolved and
-- acolytes-reward-still-deals-to-a-second-target-that-gained-hexproof-afterwards
-- prove both.
preventionRider :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe StackObjectKind.StackObjectKind -> RiderObligation.RiderObligation -> Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Maybe PreventionRider.PreventionRider
preventionRider legal controller source kind obligation riderEffects =
  if Seq.null riderEffects
    then Nothing
    else
      Just
        PreventionRider.MkPreventionRider
          { PreventionRider.effects = riderEffects,
            PreventionRider.targets = legal,
            PreventionRider.controller = controller,
            PreventionRider.source = source,
            PreventionRider.kind = kind,
            PreventionRider.obligation = obligation,
            PreventionRider.eachSource = False
          }

-- CR 615.3: install one floating damage row, for a duration. Shared by
-- Effect.PreventNextDamage, Effect.PreventAllDamage,
-- Effect.NextDamageInstance and Effect.RedirectDamage, which differ only
-- in the DamageRewrite, whether it is optional and the use count -- CR 615.7's countdown, CR 615.1's
-- unbounded shield, that same shield with CR 614.3's single use beside it (CR
-- 615.8), its floor (Forcefield) or its replacement (Eye for an Eye), or CR
-- 614.9's redirection.
--
-- One shield PER RECIPIENT the caller's ObjectRef NAMES, which is why the callers
-- fold this over that set: those recipients were fixed by the resolution (CR
-- 615.11 for an untargeted "each", CR 601.2c for a targeted one), so a shield
-- each is what the rules describe.
--
-- A recipient side the card DESCRIBES instead is the other shape and is not
-- folded: `describedRecipient` below is written onto ONE row, which CR 615.7's
-- "such effects count only the amount of damage; the number of events or sources
-- dealing it doesn't matter" makes a single shared pool over every recipient it
-- admits. Divine Deflection is the countdown's producer, and Parun.Engine.Replacement's
-- rewriteRemaining is where one row spends per point rather than per recipient.
-- CR 615.1's UNBOUNDED shield (Pack Leader) has no amount for that rule to be
-- about, so one row there is simply the row a description needs: with nothing to
-- count down, a row per admitted recipient would prevent exactly the same damage.
--
-- The `rider` is CR 615.5's additional effect, Nothing for a row that has none;
-- a redirection is not a prevention, so RedirectDamage never passes one.
--
-- The folded argument is the row's TWO baked halves, since CR 615.1's shield can
-- be pinned on either side of the damage event: the recipient it covers, and the
-- source it watches. Nothing on a side means EVERY recipient or every source,
-- which is DamagePattern's own reading of the field. Dovin, Hand of Control's
-- "-1: prevent all damage that would be dealt to and dealt BY target permanent"
-- is one row of each; Circle of Protection: Red's one row names both.
--
-- The source half carries both halves of CR 615.9 -- the printed properties and
-- the id -- so a row cannot be given an id without the recheck that goes with
-- it. That recheck is CR 609.7b's, and a TARGETED source has no properties to
-- recheck (CR 601.2c declared the object itself), so it passes the trivial
-- predicate rather than being exempted from the pairing.
--
-- `printed` is the OTHER way a row can name its source: CR 609.7b's properties,
-- written on the card and asking nobody to choose (Scarecrow's "by creatures
-- with flying"). It reaches the same DamagePattern field as the pair's filter
-- above, so a caller writing both gets their conjunction; `And []` on either
-- side drops out rather than nesting. Desperate Gambit writes both. All four
-- opcodes carry the field: Kjeldoran Royal Guard's "by unblocked creatures" is a
-- redirection's, Circle of Solace's chosen type CR 615.8's single instance's and
-- Torrent of Lava's "by Torrent of Lava" CR 615.7's countdown's.
--
-- `resolving` is the object resolving, which picks the acquisition the duration
-- reads its source's choices under (Expiry.arm, Game.readingAcquisition).
installDamageRow :: ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set ObjectId.ObjectId) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Duration.Duration -> Maybe DamageKind.DamageKind -> DamageRewrite.DamageRewrite (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool -> Uses.Uses -> Maybe PreventionRider.PreventionRider -> Filter.Type.Filter Keyword.Type.Keyword -> (Maybe (Filter.Type.Filter Keyword.Type.Keyword), Maybe PlayerRelation.PlayerRelation) -> GameState.GameState -> (Maybe Recipient.Recipient, Maybe (Filter.Type.Filter Keyword.Type.Keyword, ObjectId.ObjectId)) -> GameState.GameState
installDamageRow resolving targets slots controller source duration kind rewrite optional uses rider printed describedRecipient g (recipient, sourceChoice) = case Expiry.arm (Just resolving) targets controller source duration g of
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
                    -- A caller that names no source gets the trivial
                    -- predicate, which is CR 615.7's own "the number of
                    -- events or sources dealing it doesn't matter"; one
                    -- that named a CHOSEN source (CR 609.7a) gets that
                    -- source's printed properties, for CR 615.9's recheck
                    -- at the damage event. A caller naming CR 609.7b's
                    -- PRINTED properties instead contributes them here
                    -- too, and the trivial predicate drops out of the
                    -- conjunction rather than nesting inside it.
                    --
                    -- The mana that paid for this resolution is baked, CR
                    -- 615.9's recheck outliving the object that records it
                    -- (Filter.bakeSpentColors).
                    DamagePattern.whatSource = Filter.bakeSpentColors (Slots.spentColorsOf resolving g) $ case filter (/= Filter.Type.And []) (printed : Maybe.maybeToList (fmap fst sourceChoice)) of
                      [only] -> only
                      named -> Filter.Type.And named,
                    -- CR 611.2c's DESCRIBED recipient side, disjoined on the
                    -- pattern: a shield covering "you and/or permanents you
                    -- control" is read live at each damage event, since a
                    -- prevention effect changes no characteristic and no
                    -- controller and so reaches objects it did not reach
                    -- when it began. Both halves are Nothing for a row
                    -- whose recipient the resolution BAKED below instead.
                    DamagePattern.whatRecipient = fst describedRecipient,
                    DamagePattern.whoRecipient = fmap ControllerRelation.Related (snd describedRecipient),
                    DamagePattern.whichRecipient = recipient,
                    -- CR 609.7a's chosen source or CR 601.2c's targeted
                    -- one, baked for the recipient's reason -- both were
                    -- fixed when this effect was created and card data can
                    -- name neither.
                    DamagePattern.whichSource = fmap snd sourceChoice,
                    -- A shield's recipient is already baked, one field up, so
                    -- the slot that would name one has nothing left to say.
                    DamagePattern.boundRecipient = Nothing,
                    DamagePattern.whatAmount = Nothing
                  }
                rewrite
                -- CR 615.5's rider on this carrier is the snapshotted one
                -- on the row below; the authored field here stays empty.
                Seq.empty
                -- CR 614.9's optional redirection (Blood of the Martyr); every
                -- prevention opcode passes False.
                optional
                -- PreventionRider.eachSource, for the same reason as the rider.
                False
            )
        active =
          ActiveReplacement.MkActiveReplacement
            { ActiveReplacement.effect = re,
              ActiveReplacement.source = source,
              -- CR 109.5, baked as Replace's is.
              ActiveReplacement.controller = controller,
              ActiveReplacement.timestamp = ts,
              ActiveReplacement.expiry = expiry,
              -- CR 615.7's shield is spent in DAMAGE, not in applications, so
              -- the use count is not what ends it (see Parun.Types.Uses) and both
              -- countdown callers pass Unlimited. CR 615.8's shield is the one
              -- that passes Once: "once an instance of damage from that source
              -- has been prevented, any subsequent instances ... are dealt
              -- normally" counts APPLICATIONS, which is what this field is.
              ActiveReplacement.uses = uses,
              -- CR 614.15: a self-replacement is one that replaces the damage its
              -- OWN resolution deals, which none of these rows does -- not even
              -- one whose CR 609.7a choice happened to land on this very source.
              ActiveReplacement.origin = ReplacementOrigin.Other,
              ActiveReplacement.spellExile = Nothing,
              -- No clause: the prevention opcodes carry no printed "if" (see
              -- Parun.Types.ActiveReplacement).
              ActiveReplacement.condition = Nothing,
              ActiveReplacement.rider = rider,
              -- The installing resolution's slot bindings, captured here for the
              -- reason Effect.Replace's row captures them (CR 603.7c): this
              -- resolution is about to end, and DamagePattern.whatSource and
              -- DamagePattern.whatRecipient are re-asked at every damage event
              -- (Parun.Engine.Replacement.candidateContext), so a Filter.IsBound in
              -- either would have nothing live to read. The two carriers of a
              -- DamageR row therefore answer a bound slot the same way.
              --
              -- NARROWED to the slots THIS ROW names, not the whole resolution's
              -- map, because the map is also read as CR 609.7a's third class:
              -- referredToSources offers "any object referred to by ... a
              -- replacement or prevention effect that's waiting to apply", and a
              -- slot an unrelated earlier effect of the same resolution bound is
              -- not something this row refers to. The redirection carries no
              -- rider and no clause, but not an empty row: its CR 609.7a
              -- chosen-source predicate is the card's own Filter and folds into
              -- DamagePattern.whatSource, which Synthetic Turn the Blade writes,
              -- and Harm's Way's recipient description rides it as Divine
              -- Deflection's does.
              ActiveReplacement.slots = fmap (Set.map Recipient.ToObject) (Map.restrictKeys slots namedSlots),
              -- CR 608.2h: the colour Avacyn, Guardian Angel chose as THIS
              -- resolution ran, under the acquisition it froze (CR 607.5).
              ActiveReplacement.choices = SourceContext.choicesOf (Game.readingAcquisition resolving source g source) source g
            }
        -- Every slot name the row above can name: replacementRowReads' answer for
        -- the ReplacementEffect just built, which is the whole of what
        -- Replacement.candidateContext re-asks it against, plus CR 615.5's rider,
        -- whose objects the effect still refers to even though
        -- Resolve.runPreventionRider reads them off Parun.Types.PreventionRider
        -- rather than off the row. `condition` is Nothing on every one of these
        -- carriers, so it contributes no third half.
        namedSlots = Map.keysSet (Slots.replacementRowSlots re) <> foldMap (Map.keysSet . PreventionRider.targets) rider
     in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.replacements = active : StoredEffects.replacements (GameState.stored g1)}}

-- CR 601.2c / 608.2b: an InSlot names the players this resolution's slot holds,
-- baked into Among as the row is installed; every other relation is CR 109.5's
-- and is read as the event happens. A slot naming nobody bakes to nobody.
bakeRelation :: Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId) -> ControllerRelation.ControllerRelation -> ControllerRelation.ControllerRelation
bakeRelation players rel = case rel of
  ControllerRelation.InSlot slot -> ControllerRelation.Among (Map.findWithDefault Set.empty slot players)
  ControllerRelation.Related _ -> rel
  ControllerRelation.NamedBySource _ -> rel
  ControllerRelation.Among _ -> rel
  ControllerRelation.Neighbor _ _ -> rel

-- CR 608.2h: every Filter.HeldByBound a floating row's filters carry, baked to
-- the one player its slot named (Filter.bakeBound), since the slot dies with
-- this resolution and Replacement.candidateContext frames only the objects the
-- row captured. Lightning, Army of One's "a permanent that player controls".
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
-- (Parun.Engine.Filter.bakeBound) since the slots die with this resolution: its
-- players, its objects, and the players related to its objects' controllers
-- through the resolution's own CR 608.2h reader (effectContext), the numbers
-- its slots hold (Filter.boundOperand, Rumbling Ruin's "that number"), and the
-- colour and subtype its source has chosen (Filter.bakeChosen: Skrelv,
-- Defector Mite; Walking Desecration). Read live afterwards, so a permanent
-- arriving later is in the class.
storedClass :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> Filter.Type.Filter Keyword.Type.Keyword
storedClass legal resolving controller source gs =
  let bindings = Slots.slotBindings resolving gs
      context = Slots.effectContext gs resolving controller source legal bindings
      related pids relation = Set.fromList (filter (\q -> Foldable.any (\p -> PlayerRelation.holds (Game.teams gs) relation p q) pids) (Game.stillPlaying gs))
   in Filter.bakeChosen context
        . Filter.bakeBound
          (Map.union (Binding.playersIn legal) (Binding.playerSlots bindings))
          (Binding.objectsBySlot legal bindings)
          (fmap related (Filter.slotControllers context))
          (Filter.boundOperand context)

-- CR 611.2c / 109.5: a rules-modifying continuous effect's class, storedClass's
-- bake with its HeldBy relations read from the resolving controller too. The
-- stored effect's "you" is that controller, where the projection would read
-- its source's, a card that may have left the battlefield since (the scenario
-- the-kingpin-of-crime-s-effect-outlasts-the-kingpin).
liveClass :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> Filter.Type.Filter Keyword.Type.Keyword
liveClass legal resolving controller source gs =
  Filter.bakeRelations (\relation -> filter (PlayerRelation.holds (Game.teams gs) relation controller) (Game.stillPlaying gs))
    . storedClass legal resolving controller source gs

-- CR 601.2c / 615.12: the same bake one carrier over. A stored CR 615.12 or CR
-- 614.17 prohibition narrows the damage event by a DamagePattern too, and a card
-- that aims its sentence at the recipient its own resolution chose
-- (Whippoorwill's "that creature") writes the SLOT in
-- DamagePattern.boundRecipient; this reads the slot and writes the recipient it
-- named into DamagePattern.whichRecipient, which is what every reader of the
-- pattern already asks about (Parun.Engine.Replacement.matchesDamagePattern).
--
-- ONE PATTERN PER RECIPIENT rather than a set, PreventNextDamage's split for its
-- reason, and an EMPTY answer where the slot named nobody -- CR 608.2b's illegal
-- or unfilled target, which stores no continuous effect at all. A pattern naming
-- no slot is returned unchanged, which is every producer but this one.
--
-- Through Damage.watchedRecipient, as a shield's recipient is.
bakeDamagePatternRecipient :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> DamagePattern.DamagePattern -> [DamagePattern.DamagePattern]
bakeDamagePatternRecipient legal resolving controller source gs pattern_ = case DamagePattern.boundRecipient pattern_ of
  Nothing -> [pattern_]
  Just slot ->
    fmap
      (\recipient -> pattern_ {DamagePattern.whichRecipient = Just recipient, DamagePattern.boundRecipient = Nothing})
      (Maybe.mapMaybe (Damage.watchedRecipient gs) (objectRefRecipients legal resolving controller source gs (ObjectRef.InSlot slot)))

-- CR 609.7a: choose the SOURCE a prevention or redirection effect names, and
-- answer the pair installDamageRow bakes -- the printed properties beside the id
-- the choice landed on. Nothing for a row naming no source, and Nothing again where the
-- rule's pool held nothing the card's properties admit, which the caller tells
-- apart by whether it passed a Filter at all.
--
-- CHOOSE, not target: rule 609.7a says "a source of your choice", so nothing was
-- declared on the stack (CR 601.2c) and there is no CR 608.2b legality to
-- re-check at the damage event -- CR 615.9 rechecks the source's PROPERTIES
-- instead, which is DamagePattern.whatSource's job and not this one's.
--
-- Asked through Game.chooseAmong.
chooseDamageSource :: PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Context -> GameState.GameState -> Maybe (Filter.Type.Filter Keyword.Type.Keyword) -> Game.Type.Game (Maybe (Filter.Type.Filter Keyword.Type.Keyword, ObjectId.ObjectId))
chooseDamageSource controller resolving context gs filter_ = case filter_ of
  Nothing -> pure Nothing
  Just f -> fmap ((,) f) <$> Game.chooseAmong (\decider who -> Prompt.ChooseDamageSource decider who resolving) controller (damageSourceCandidates context gs f)

-- CR 609.7a's candidate set, its four classes in the rule's own order: "a
-- permanent; a spell on the stack (including a permanent spell); any object
-- referred to by an object on the stack, by a replacement or prevention effect
-- that's waiting to apply, or by a delayed triggered ability that's waiting to
-- trigger (even if that object is no longer in the zone it used to be in); or a
-- face-up object in the command zone", narrowed to the properties the card
-- printed.
--
-- SPELLS on the stack, not the whole zone: the rule says "a spell", and an
-- activated or triggered ability sharing that zone falls under none of the four
-- classes -- it is not a permanent, not a spell, not in the command zone, and
-- nothing refers to it. Game.isSpell asks the object's zone and its KIND, never which
-- card it is -- the same reader ObjectRef.EachSpell above narrows with under CR
-- 109.2b, where the CR 405.1 arm beside it takes the whole zone instead.
--
-- Read off the PROJECTION, so a permanent that is a red source only by a
-- continuous effect is a candidate -- with CR 608.2h's fallback onto last known
-- information, since the third class admits an object "no longer in the zone it
-- used to be in" and a departed id projects blank. Exactly the pair
-- Parun.Engine.Replacement.matchesDamageSource rechecks with under CR 609.7b, so
-- the choice and the recheck cannot read one source two ways.
--
-- The fallback is what Parun.ReplacementSpec's "a departed source is narrowed by
-- its last known information" proves: Synthetic Turn the Blade narrows to Humans
-- and the Ghitu Fire-Eater its controller names has already paid itself as a
-- cost, so under the bare viewOfObject it satisfies no subtype filter, is never
-- offered, and the redirection watches a source nobody chose.
--
-- DEDUPED, the classes overlapping wherever a spell's living target is also a
-- permanent, and ASCENDING out of the same Set, so both the single-candidate
-- shortcut and a transcript are deterministic -- Parun.Engine.Blight's posture.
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
-- object on the stack, every row of StoredEffects.replacements waiting to apply, and
-- every entry of StoredEffects.delayedTriggers waiting to trigger. What each REFERS
-- TO is the object it names as its source plus the objects its bindings or slots
-- hold -- Ghitu Fire-Eater's ability naming the creature its own cost
-- sacrificed, a shield naming "that creature", a delayed trigger naming "it".
--
-- The SOURCE counts as a referent for all three: CR 113.7a says an ability that
-- causes a source to do something checks that source's information when it
-- resolves, and a waiting row's own condition and pattern are evaluated in a
-- Filter.Context built on its source (Parun.Engine.Replacement.collect), so each
-- of the three can genuinely name it.
--
-- NO ZONE TEST anywhere in here, which is the clause's point: an id that names
-- nothing is exactly the case the parenthesis admits, and damageSourceCandidates
-- reads it through CR 608.2h's last known information rather than through the
-- blank view a live-only projection gives.
--
-- A waiting ROW refers to three things, and the fold below is over all three
-- rather than over a whole resolution's bindings: its source, the SLOTS its own
-- pattern and rewrite name -- which is all its captured map now holds, since
-- installDamageRow and the Effect.Replace resolution arm restrict what they
-- capture to replacementRowSlots, and data/scenarios/prevention's Synthetic
-- Parting Ward and Galvanic Blast scenarios read that narrowing -- and the ids
-- a resolution BAKED into it, which no Filter and no slot map holds
-- (referentsOfReplacement).
--
-- Every carrier is proven in the OFFERING direction, each by one
-- data/scenarios/prevention scenario: the STACK's by "a source only a waiting
-- ability still refers to is offered" (Ghitu Fire-Eater under Auriok Replica),
-- the ROW's baked ids by the Healing Grace one beside it, the row's captured
-- SLOTS by Synthetic Communal Bulwark's under Healing Grace, and the DELAYED
-- TRIGGER's bindings by Come Back Wrong's under Auriok Replica. A spend
-- trigger's source is a fence: Pyromancer's Goggles deals no damage, and leaving
-- while its mana floats is the only way it is not already a candidate.
--
-- The two binding-reading carriers -- the stack's and the delayed trigger's -- also
-- share one EXCLUSION, stated once at referentsOfBindings below rather than at each
-- of them: an activated ability's own id is not something it refers to.
referredToSources :: GameState.GameState -> [ObjectId.ObjectId]
referredToSources gs =
  foldMap (\oid -> foldMap referentsOfObject (Game.lookupObject oid gs)) (Game.allStacks gs)
    <> foldMap (\row -> ActiveReplacement.source row : (referentsOfReplacement (ActiveReplacement.effect row) <> foldMap (Maybe.mapMaybe Recipient.objectOf . Set.toList) (ActiveReplacement.slots row))) (StoredEffects.replacements (GameState.stored gs))
    <> foldMap (\entry -> DelayedTrigger.source entry : referentsOfBindings (DelayedTrigger.bindings entry)) (StoredEffects.delayedTriggers (GameState.stored gs))
    -- CR 106.6a's spend triggers wait on the unspent units that carry them.
    <> foldMap (Maybe.mapMaybe (fmap SpendTrigger.source . ManaUnit.spendTrigger) . Mana.Type.unwrap) (GameState.manaPool gs)

-- The objects a waiting row names BY ID: what card data cannot write, so what no
-- Filter and no captured slot holds, and what CR 609.7a's "any object referred to
-- by ... a replacement or prevention effect that's waiting to apply" reaches only
-- through here. Only the damage arm has any -- CR 609.7a's chosen source or CR
-- 601.2c's targeted one, CR 611.2c's named recipient, and CR 614.9's baked
-- destination -- and each is written as a resolution installs the row
-- (installDamageRow), a card's own redirection naming its destination by
-- description instead (DamageRewrite.RedirectMatching, Pariah). Each is exactly
-- the rule's parenthetical case, an object that may no longer be in the zone it
-- used to be in.
--
-- PLAYER recipients drop out, referentsOfBindings' reason: the rule's four classes
-- are all objects.
--
-- No wildcard: an arm of Parun.Types.ReplacementEffect that later bakes an id must
-- answer here, or its object silently leaves the pool. Every arm answering []
-- names things by Filter and by slot alone, which replacementRowSlots reports.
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
  ReplacementEffect.GameLossR _ -> []
  ReplacementEffect.CounteringR _ -> []
  ReplacementEffect.PlaneswalkR _ -> []
  ReplacementEffect.PhaseR _ -> []

-- The recipients a damage REWRITE bakes, which is CR 614.9's redirect destination
-- and nothing else. damageRewriteReads' discipline (Parun.Engine.Resolve.Slots):
-- no wildcard, so a later rewrite naming a recipient must answer here.
damageRewriteRecipients :: DamageRewrite.DamageRewrite effect -> [Recipient.Recipient]
damageRewriteRecipients rewrite = case rewrite of
  DamageRewrite.RedirectMatching _ -> []
  -- A ControllerOf destination, the damage source's or the damaged
  -- permanent's controller, is read at the event: no baked recipient.
  DamageRewrite.Redirect destination -> Foldable.toList destination
  DamageRewrite.RedirectNext _ destination -> Foldable.toList destination
  DamageRewrite.PreventAll -> []
  DamageRewrite.PreventRemovingShieldCounter -> []
  DamageRewrite.PreventRemovingCounters _ -> []
  DamageRewrite.PreventNext _ -> []
  DamageRewrite.PreventAllBut _ -> []
  DamageRewrite.PreventUpTo _ _ -> []
  DamageRewrite.PreventHalf _ -> []
  DamageRewrite.Scale _ -> []
  -- The nested effects name objects through SLOTS rather than baked ids, and
  -- Parun.Engine.Resolve.Slots' replacementRowSlots is what reports those.
  DamageRewrite.RunEffects _ _ -> []
  -- The row's own permanent is its source, which is no baked id of the rewrite's.
  DamageRewrite.TurnFaceUp -> []
  DamageRewrite.AlsoToSourceController -> []
  DamageRewrite.HealSourceFirst -> []

-- What one object on the stack refers to: its CR 113.7 source object, and every
-- object its bindings name.
referentsOfObject :: Object.Object -> [ObjectId.ObjectId]
referentsOfObject obj = sourceObjectOf (Object.source obj) <> referentsOfBindings (Object.bindings obj)

-- The object a Source names, and TOTAL over every arm rather than two and a
-- wildcard: a future arm that names an object owes this list a line, and `_`
-- would swallow it. Only the two on-stack ability arms name one -- CR 113.7's
-- "the object whose ability was activated" and "the object whose ability
-- triggered". The card-shaped arms ARE the object rather than naming another --
-- a melded permanent included, CR 701.42a making it one object however many
-- cards represent it -- and CR 726.2's inherent trigger has no object source at
-- all, which is the whole of what distinguishes it from OfTrigger.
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

-- Every object a binding environment names (Parun.Engine.Binding.slotObjects):
-- every target a slot holds (CR 601.2c) and every member of a group a clause
-- defines without targeting it (CR 115.10a) -- a spell that targets two
-- creatures refers to both of them, and CR 609.7a asks for every object
-- referred to. Player recipients drop out, the rule's classes all being objects.
--
-- FOUR SLOTS ARE DROPPED, by NAME rather than by comparing ids. Binding.thisAbility
-- holds the ability's OWN id (CR 602.2a, 603.3), which parun stamps so a card can
-- read the ability's own record -- the mana that paid for an activation, and how
-- many times it has resolved this turn -- not because any printed text names the ability as
-- another object. Counting it would undo CR 609.7a's second class, which admits "a
-- spell on the stack" and deliberately stops short of an ability.
--
-- HERE rather than at the carriers, because two of CR 609.7a's three read bindings
-- and both were wrong: `referentsOfObject` for an ability still on the stack, and
-- Effect.ArmDelayedTrigger's captured environment for one that has already ceased,
-- which keeps whatever names no object here (Resolve.Arms.Objects.armDelayedTrigger).
-- The third carrier reads
-- ActiveReplacement.slots, already narrowed to the row's own slot names, so it
-- never sees this one unless a card writes it -- and then the card really does name
-- it. Parun.ReplacementSpec proves both binding carriers, one case each.
--
-- Binding.announcedTargets is the SECOND: it repeats the targets the target
-- slots already name.
--
-- Binding.collectedEvidence is the THIRD: it records whether evidence was
-- collected, which is all CR 701.59c's
-- linked text asks, and no text names the exiled cards through it. The scenario
-- cr-609-7a-the-evidence-the-inspector-collected-is-not-a-source-it-refers-to
-- proves it.
--
-- Binding.sacrificedBeside is the FOURTH: what another effect's added cost
-- sacrificed, which that effect's text names and this object's does not; a
-- foraged Food (docs/decisions/whether-forage-refers-to-the-food-it-sacrificed.md);
-- and what "sacrifice this" took, which `sourceObjectOf` already names. The
-- cr-609-7a-*-is-not-a-source-* scenarios in data/scenarios/cost prove the
-- first two. The other paid-cost slots stay, whether or not the effect reads
-- them again: the cost's own words refer to the object it
-- paid with ("Sacrifice a creature", "Discard a creature card"), and the
-- ability on the stack carries that text. Fling and Necromancer's Stockpile
-- read theirs again; Cho-Arrim Alchemist's discarded card is a source it
-- refers to all the same.
referentsOfBindings :: Map.Map SlotName.SlotName Binding.Type.Binding -> [ObjectId.ObjectId]
referentsOfBindings bindings =
  let named = Map.withoutKeys bindings (Set.fromList [Binding.thisAbility, Binding.collectedEvidence, Binding.announcedTargets, Binding.sacrificedBeside])
   in foldMap Set.toList (Binding.slotObjects named)

-- CR 608.2h for an entry rider's counts: the card writes a Quantity per counter
-- kind (CR 122.6, CR 107.3 -- Printlifter Ooze's "X +1/+1 counters on it, where
-- X is the number of other creatures you control"), and the funnel takes settled
-- numbers. This is the ONE bridge between the two, so the answer is determined
-- once, when the effect is applied, and nothing downstream can re-read the board.
--
-- Against the CALLER'S OWN context, which is the resolution's. Evaluating here
-- rather than at the funnel is what keeps that available: Event.createTokens and
-- Event.changeZoneEntering have no context and no view to hand, so one built
-- there would be a Filter.contextFor with an empty slot map and no source --
-- Filter.IsBound false, Filter.IsSource false and a Quantity.AgainstSlot
-- unanswered, none of which raises anything.
--
-- CR 107.2 for an unevaluable count and CR 107.1b for a negative one, both zero;
-- a zero-count kind is DROPPED rather than passed on, so CR 614.16's replacements
-- are never offered an event that places no counter.
freezeRiders ::
  (ObjectId.ObjectId -> Maybe Filter.View) ->
  Filter.Context ->
  GameState.GameState ->
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  EntryRiders.EntryRiders Quantity.Type.Quantity ability ->
  EntryRiders.EntryRiders Natural.Type.Natural ability
freezeRiders viewOf context gs resolving source riders =
  riders
    { -- CR 122.6 / 122.2: EntryRiders.countersOf's tally, read off the slot's
      -- object as it last existed and folded in kind by kind, a kind recorded
      -- at zero dropped as freezeCounters drops a zero count.
      EntryRiders.counters =
        Map.unionWith
          (+)
          (freezeCounters viewOf context gs resolving source (EntryRiders.counters riders))
          (maybe Map.empty (Map.mapKeys EntryCounter.unconditional . Map.filter (> 0) . Filter.counters) (EntryRiders.countersOf riders >>= \slot -> Filter.soleInSlot Filter.slotObjects slot context >>= viewOf)),
      EntryRiders.countersOf = Nothing,
      -- CR 608.2h / 611.2d, ModifyTarget's freeze: a quantity that cannot
      -- be evaluated now leaves its effect unstored.
      EntryRiders.characteristics = Seq.fromList (Maybe.mapMaybe (Projection.freezeQuantities viewOf gs resolving source context) (Foldable.toList (EntryRiders.characteristics riders)))
    }

-- freezeRiders' counts alone, for a carrier of entry counters that is not an
-- EntryRiders: Search.counters.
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
-- the grant applies -- Takklemaggot's "that player", whose creature's
-- controller the dies trigger's slot names, and Hellish Rebuke's "the player
-- who cast Hellish Rebuke" -- and an ObjectRef's to the objects `named` reads
-- it as naming then, Massimo, the Magician's "the exiled card" (CR 607.2a). A
-- PlayerRef naming no one seat is left standing and names nobody. Every other
-- modification passes whole.
--
-- Unprinted: an AtGrant anywhere but a granted triggered ability's trigger,
-- its "may" and either-or askers and its effects' player and object
-- references, or one around a choice or a random pick (CR 608.2d), left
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

-- The amount ONE RECIPIENT of a per-player instruction reads, which need not be
-- the amount the rest of the table reads (Stronghold Discipline). Every opcode
-- naming a set of players and an amount evaluates through here, once per
-- recipient. For Effect.DealDamage the set may hold objects too, and
-- recipientSeat is what says whose an object's amount is.
--
-- Two spellings, because a card asks two different questions: Filter.Context's
-- `recipient`, which Filter.HeldByRecipient reads
-- (see #161); and
-- Quantity.forCandidate, which substitutes PlayerRef.Candidate. Both are no-ops
-- for a quantity naming neither, so this is no departure from CR 608.2f's single
-- determination -- every amount is read off the same pre-effect GameState.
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
-- this resolution bound, or the single object bound in its place -- the two
-- shapes every binder dispatches between on how many objects it named. Nothing
-- where the slot holds neither, which the MoveToZone InSlot gather reads as
-- "then look at the targets".
--
-- Read AHEAD of the caller's legal-target map: a group binding is a definition,
-- never a target (CR 115.10a), so it owes CR 608.2b nothing. `slotOne` and not
-- objectRefObjects, since slotOne is what lets a slot an EARLIER EFFECT OF THIS
-- SAME RESOLUTION bound name its object here; a slot the `chosen` map mentions
-- was targeted, so it is left to the target path behind CR 608.2b's
-- re-validation.
slotBoundObjects :: ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game (Maybe [ObjectId.ObjectId])
slotBoundObjects resolving chosen slot = do
  group <- State.gets (Slots.slotGroup slot resolving)
  case group of
    -- Mint order, which CR 608.2f leaves standing.
    Just objects -> pure (Just (Foldable.toList objects))
    Nothing -> do
      bound <- if Map.member slot chosen then pure Nothing else State.gets (slotOne slot resolving)
      pure (fmap (: []) bound)

-- The members a "from among them" slot offers: the GROUP an earlier effect of
-- this resolution bound, the SINGLE object bound in its place, or -- where the
-- slot was targeted rather than defined -- every recipient CR 608.2b left legal.
-- slotBoundObjects with the last of those three added, which is the InSlot
-- gather's own read; the three callers share it so the matched half, the chosen
-- card and "the rest" cannot see different groups.
--
-- The third case is not decoration: a reveal or a look that named exactly ONE
-- card binds the singular shape, which slotBoundObjects reports only while the
-- slot is absent from `chosen` -- and the per-effect re-read of Object.bindings
-- (CR 608.2c) puts it there. Without the fallback, Commune with the Gods over a
-- one-card library would offer nothing and bury the card.
--
-- Less a discarded card in a hidden zone, which nothing can find (CR 400.7j).
fromAmongMembers :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game [ObjectId.ObjectId]
fromAmongMembers legal resolving chosen slot = do
  bound <- slotBoundObjects resolving chosen slot
  gs <- State.get
  pure . filter (not . Count.lostToHiddenZone gs) $ case bound of
    Just objects -> objects
    Nothing -> Maybe.mapMaybe Recipient.objectOf (Slots.legalMany slot legal)

-- fromAmongMembers' three reads, pure and with a fourth answer: a slot nothing
-- has bound yet is Nothing, the naming-nobody case a sibling will define.
boundMembers :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> SlotName.SlotName -> GameState.GameState -> Maybe [ObjectId.ObjectId]
boundMembers legal resolving slot gs = case Slots.slotGroup slot resolving gs of
  Just objects -> Just (Foldable.toList objects)
  Nothing
    | Map.member slot legal -> Just (Maybe.mapMaybe Recipient.objectOf (Slots.legalMany slot legal))
    | otherwise -> fmap (: []) (slotOne slot resolving gs)

-- | CR 108.1: up to @count@ distinct cards of the Oracle reference the pick
-- admits, chosen at random (Game.drawDistinct) and interned. The interpreter
-- answers which cards the filter admits, off the pre-effect board, and each
-- answer is filtered back: a reference admitting nothing yields nothing (CR
-- 609.3).
drawReferenceCards :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Natural.Type.Natural -> FromReference.FromReference -> Game.Type.Game [PrintingId.PrintingId]
drawReferenceCards resolving source controller legal count from = do
  gs <- State.get
  let predicate = FromReference.filter from
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      amount = FromReference.amount from >>= evaluateForRecipient (Slots.effectViewOf resolving source legal gs) context gs resolving source controller
  names <- Game.ask (Prompt.ReferenceCards predicate amount)
  drawn <- Game.drawDistinct Prompt.RandomCard count (ListUtils.nubOrd names)
  Maybe.catMaybes <$> traverse (Event.admittedReferenceCard predicate amount) drawn

-- CR 201.4a: a card name chosen from a list the engine holds (CR 707.13's
-- names, ChooseCardName's `among`). None chooses nothing (CR 609.3), one is
-- chosen unasked, and two or more ride in the prompt as an Or of HasName. The
-- answer is filtered, not trusted: one off the list chooses nothing.
chooseNameAmong :: PlayerId.PlayerId -> ObjectId.ObjectId -> Seq.Seq (PlayerId.PlayerId, CardName.CardName) -> [CardName.CardName] -> Game.Type.Game (Maybe CardName.CardName)
chooseNameAmong chooser source made names = case names of
  [] -> pure Nothing
  [only] -> pure (Just only)
  _ -> do
    gs <- State.get
    answer <- Game.choose (Prompt.ChooseCardName (Decide.deciderFor chooser gs) chooser source (Filter.Type.Or (fmap Filter.Type.HasName names)) made)
    pure (Foldable.find (== answer) names)

-- CR 724.1a: the new control is the last one CREATED, so it goes ON TOP of any
-- control already running on that player rather than replacing it. That rule's
-- "overwrite" is the continuous-effect sense -- both effects exist and the later
-- one works -- so a Word of Command cast at a player Mindslaver already controls
-- layers over the CR 724.1 row, and Parun.Engine.Stack's lapse hands that row
-- back; see #3351 and
-- docs/decisions/whether-a-later-player-controlling-effect-ends-an-earlier-one.md.
--
-- The stack is kept in creation order, so appending is what "last created"
-- means and Parun.Engine.Decide.effective reads the end of it.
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

-- Opposition Agent's "they exile each card they find": the cards a search put
-- into exile in place of its own destination are linked to the object whose
-- row exiled them (CR 607.1c), not to the searching ability, whose
-- recordExiledWith keeps a link already filed. Bound to no slot: the ruling
-- has an instruction naming the found cards fail to see them in exile.
--
-- The same sentence's "you may play those cards for as long as they remain
-- exiled, and you may spend mana as though it were mana of any color to cast
-- them": a permission on each card (CR 601.3) for the Agent's controller as
-- the card is exiled, with CR 609.4b's rider. On the card rather than read off
-- the Agent, since it outlasts the Agent and ends only as the card leaves
-- exile (CR 400.7).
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
     in gs {GameState.exiledWith = Foldable.foldr file (GameState.exiledWith gs) exiled, GameState.objects = granted}

-- CR 724.1 / 805.8: the players an effect making `controller` control `target`
-- reaches -- `target`, and under the shared team turns option each of their
-- teammates but `controller`, who cannot be made to control themselves through
-- their team. `target` itself stays even when it is `controller`, which is CR
-- 724.1a's way of taking one's own decisions back.
controlledTeam :: PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
controlledTeam controller target gs =
  filter (\pid -> pid == target || (pid /= controller && Turn.sharesTurn gs target pid)) (GameState.seating gs)

-- CR 402.3 with a CR 608.2d choice: each hand the reference names is offered to
-- its OWN owner (a hand's cards are that player's alone), who picks the ref's
-- count of DISTINCT cards matching the filter, through Game.pickCounted (CR
-- 101.3, CR 609.3). The candidates are read as the instruction is reached (CR
-- 608.2c), the asks run in APNAP order (CR 608.2e, CR 101.4) through
-- handChoosers. Every card comes back in ONE list, so the instruction moves them
-- as one event (CR 608.2f) -- proved by the scenarios "CR 608.2f Aquatic
-- Subtlety bottoms its two cards in one event" and "CR 101.4 The Great Aurora
-- puts each player's chosen lands onto the battlefield together". A onePer
-- bounds the picks as chooseCardFromAmong's does (onePerAdmits): proved by the
-- scenario "Only I Know What Awaits offers no second card of a card type
-- already answered for". CR 608.2d: a pick is offered only what `offered` says
-- the instruction can act on, proved by the scenario
-- entry-restriction/cr-608-2d-elvish-piper-under-worms-offers-no-land-creature-card.
--
-- askingObjects' ChosenCardInHand arm.
chooseCardsInHand ::
  Members ->
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  PlayerId.PlayerId ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  ChosenCardInHand.ChosenCardInHand ->
  Game.Type.Game [ObjectId.ObjectId]
chooseCardsInHand offered resolving source controller legal (ChosenCardInHand.MkChosenCardInHand player filter_ count onePer) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      amount = maybe 0 Integer.toNaturalSaturating . Quantity.evaluateFor viewOf context gs resolving source
      pick pid =
        snd
          <$> Game.pickCounted
            True
            (pure (Just pid))
            (Game.chooseAmong (\decider who -> Prompt.ChooseCardInHand decider who source))
            (\decider who pool ceiling_ -> Prompt.ChooseAnyNumber decider who source AnyNumberOf.CardsInHand pool ceiling_ Seq.empty)
            amount
            count
            (fmap (onePerAdmits legal resolving source controller gs) onePer)
            (possibleAmong offered gs (Slots.handCardsOf context gs pid filter_))
  fmap Foldable.concat . traverse pick $ handChoosers legal resolving source controller gs player

-- CR 608.2d: may a candidate join the picks so far under a OnePer? Each pick
-- answers for one value of its own that no other pick answers for: the colors
-- (CR 105.1) of the permanents a ColorAmong's Filter matches, read here off the
-- projection, or every card type (CR 205.2a), or those among a CardType tally's
-- members. A card of two of them answers for either (CR 105.2b, 205.2a).
-- Shared by chooseCardFromAmong, chooseCardsInHand and a CR 608.2g offer
-- (CastRepetition.OnePer).
onePerAdmits :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> OnePer.OnePer -> [ObjectId.ObjectId] -> ObjectId.ObjectId -> Bool
onePerAdmits legal resolving source controller gs per =
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      weighs = Quantity.evaluateFor viewOf context gs resolving
      colorsOf = foldMap Filter.colors . viewOf
   in case per of
        OnePer.ColorAmong among ->
          let palette = foldMap colorsOf (Slots.battlefieldMatching legal resolving controller source gs among)
           in \taken oid -> distinctlyAssigned (fmap (Set.toList . Set.intersection palette . colorsOf) (oid : taken))
        -- The player whose the card is (CR 108.3), and so whose library or
        -- graveyard gave it (CR 400.3): Jetsam, The Ur-Sphinx.
        OnePer.Owner ->
          let ownersOf oid = foldMap (pure . Object.owner) (Game.lookupObject oid gs)
           in \taken oid -> distinctlyAssigned (fmap ownersOf (oid : taken))
        OnePer.CardType among ->
          let present (KeywordTally.MkKeywordTally within inner) cardType = maybe False (> 0) (weighs source (Quantity.Type.Count (Count.Type.MkCount within (Filter.Type.And [inner, Filter.Type.HasCardType cardType]) Aggregation.Members)))
              answerable = maybe id (\tally -> Set.intersection (Set.fromList (List.filter (present tally) [minBound .. maxBound]))) among
           in \taken oid -> distinctlyAssigned (fmap (Set.toList . answerable . foldMap Filter.cardTypes . viewOf) (oid : taken))

-- The printed "from among them", a CR 608.2d choice: the candidates are the
-- members of a GROUP an earlier clause of this resolution bound rather than a
-- zone's contents, which is the whole difference from the zone-keyed choices --
-- and the reason a batch CR 701.20a's reveal or CR 701.20e's look left in the
-- LIBRARY is reachable at all (CR 701.20b), a library's filtered sweep naming
-- every match in the whole zone rather than that handful.
--
-- ONE function rather than one per opcode, because it is ONE choice: Carth the
-- Lion's "you may reveal a planeswalker card from among them and put it into
-- your hand" reveals and moves the SAME card, so the reveal asks this and binds
-- what it showed, and the move reads that binding. Two opcodes each asking their
-- own would be two independent choices, which the printed "and" forbids.
--
-- The candidates are read from the state the instruction is reached in (CR
-- 608.2c) through slotBoundObjects, so every reader of the group sees the same
-- members. Narrowed by the ref's own Filter, matched in THIS EFFECT's context (CR
-- 109.5's "you" is the resolving controller), against the CR 613 projection -- so
-- a card a continuous effect made a creature is a creature card here.
--
-- WHO is asked is the ref's own chooser, ONE seat: CR 608.2c's resolving
-- controller by default, or the seat a PlayerRef names -- Animal Magnetism's "an
-- opponent chooses a creature card from among them", a seat the controller
-- names. Read through askedChooser, so a slot is read as every other is (CR
-- 608.2b), a reference naming nobody asks nobody and so names no card (CR
-- 101.3), CR 801.5c hands the choice to the nearest opponent where none is in
-- range, and CR 800.4g hands it on where the seat it names has left the game.
--
-- HOW MANY is the ref's count, read HERE (CR 608.2h) off the announcement CR
-- 601.2b left on the resolving object -- TopOfLibrary's reading, and its clamp: a
-- count that will not evaluate, or evaluates negative, is zero cards (CR
-- 107.2, 107.1b). pickCounted asks it, and holds the picks within the ref's
-- total where it states one, and to a card for each value where it states a
-- onePer (onePerAdmits): Hurkyl, Master Wizard's card types, or Portent of
-- Calamity's artifact creature beside a creature. And to picks sharing no value on a differentIn axis, read off the
-- projection as a search's are (differing): Rip, Spawn Hunter's "with
-- different powers".
--
-- AtRandom asks nobody: randomCards' question to the interpreter, over the
-- matching members, naming that many distinct cards (all of them for an
-- uncapped count) -- Getaway Barrel's "a random creature card from among them".
-- Proved by the scenario "Getaway Barrel puts a random creature card from among
-- the revealed cards onto the battlefield".
chooseCardFromAmong ::
  Members ->
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  PlayerId.PlayerId ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  ChosenCardFromAmong.ChosenCardFromAmong ->
  Game.Type.Game [ObjectId.ObjectId]
chooseCardFromAmong offered resolving source controller legal chosen (ChosenCardFromAmong.MkChosenCardFromAmong slot filter_ count total onePer differentIn chooser pileChooser faceUpPile selection rest) = do
  members <- fromAmongMembers legal resolving chosen slot
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      amount = maybe 0 Integer.toNaturalSaturating . Quantity.evaluateFor viewOf context gs resolving source
      -- A departed member is matched off CR 608.2h's record, matchingFromAmong's
      -- read. Proved by the scenario "CR 608.2h Twilight Diviner copies a
      -- returned creature destroyed in response", and beside a live candidate
      -- by "CR 608.2h Twilight Diviner copies the chosen one of two returned
      -- creatures, destroyed in response".
      candidates = case offered of
        Present -> stillPresent gs members
        LastKnown -> members
        Possible _ _ -> stillPresent gs members
      matching = choosableFromAmong legal resolving controller source gs filter_ candidates
      weighs = Quantity.evaluateFor viewOf context gs resolving
      oneEach = onePerAdmits legal resolving source controller gs
      apart taken oid = Foldable.length (differing differentIn gs (oid : taken)) == Foldable.length taken + 1
      bounds =
        Foldable.toList (fmap (withinTotal weighs amount) total) <> Foldable.toList (fmap oneEach onePer) <> (Monad.guard (not (Set.null differentIn)) *> [apart])
      admits = if Foldable.null bounds then Nothing else Just (\taken oid -> Foldable.all (\bound -> bound taken oid) bounds)
      pick purpose = case selection of
        CardSelection.AtRandom -> \pool -> (,) Nothing <$> Game.drawDistinct Prompt.RandomObject (maybe (List.genericLength pool) amount (HowMany.quantity count)) pool
        CardSelection.ByChoice -> byChoice purpose
      byChoice purpose =
        pickByChooser
          resolving
          source
          controller
          legal
          chooser
          (Game.chooseAmong (\decider who -> Prompt.ChooseCardFromAmong decider who source))
          (\decider who pool ceiling_ -> Prompt.ChooseAnyNumber decider who source purpose pool ceiling_ Seq.empty)
          amount
          count
          admits
      -- The matching members the pick leaves out where the ref names the
      -- rest: Deliver Unto Evil's scenarios prove it.
      named picked = if rest then filter (\x -> Foldable.notElem x picked) matching else picked
      -- CR 608.2d: a card the move cannot put onto the battlefield is no
      -- choice, and stays among the rest (Genesis Ultimatum's rulings). Proved
      -- by the scenarios "Aurora Awakener puts a chosen creature card
      -- Grafdigger's Cage keeps off the battlefield on the bottom with the rest"
      -- and "Genesis Ultimatum does not offer an Aura with nothing to enchant",
      -- and for an exact count by "Fetch Quest puts the land card Grafdigger's
      -- Cage leaves among the milled cards". A choice made before the put
      -- (Thieves' Auction's) is a BindObjects pick, not filtered here.
      offerable = case selection of
        CardSelection.ByChoice -> possibleAmong offered gs
        CardSelection.AtRandom -> id
      -- CR 731.3c / 713.8c: Binding.became holds what departed permanents
      -- became, so a pick there is of a permanent: the first of its cards stands
      -- for all of them in the offer, and the pick names each. Any other slot
      -- holds cards, each its own (CR 713.8e). Proved by the scenarios
      -- rinoa-angel-wing-returns-every-card-of-a-merged-attacker and
      -- rinoa-angel-wing-picks-a-melded-attacker-over-another-and-returns-both-cards.
      parents = Game.departures WhichTurn.ThisGame gs
      permanentOf oid = Map.findWithDefault oid oid parents
      (leads, whole)
        | slot == Binding.became = (ListUtils.nubOrdOn permanentOf, foldMap (\oid -> filter ((== permanentOf oid) . permanentOf) matching))
        | otherwise = (id, id)
  fmap named $ case pileChooser of
    Nothing -> fmap (whole . snd) (pick AnyNumberOf.CardsFromAmong (leads (offerable matching)))
    -- CR 700.3: the chooser separates and the pile chooser takes a pile --
    -- Fact or Fiction. Proved by the scenario "CR 700.3 Sphinx of Uthuun".
    Just pileRef -> do
      (asked, split) <- case matching of
        [_] | not faceUpPile -> pure (Nothing, matching)
        _ -> pick AnyNumberOf.IntoPile matching
      State.modify' (recordPiles legal resolving source controller chooser asked matching)
      -- The face-up pile is shown as a reveal is, the other staying with those
      -- who looked: every proof is a CR 700.3 Curator of Destinies scenario.
      Monad.when faceUpPile (Foldable.traverse_ (Event.revealResolving resolving controller) split)
      takePile resolving source controller legal pileRef matching split

-- CR 700.3: the seat the ref names, or the one asked, grouped the objects into
-- piles. No object is no pile
-- (docs/decisions/whether-separating-nothing-groups-cards-into-a-pile.md).
recordPiles :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> PlayerRef.PlayerRef -> Maybe PlayerId.PlayerId -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
recordPiles legal resolving source controller ref asked objects gs =
  if Foldable.null objects then gs else recordInstructedBy legal resolving source controller InstructedAct.GroupIntoPile ref asked gs

-- CR 608.2i: the seat asked did this, or the one the ref names where nobody had
-- to be; a ref naming nobody has nobody do it (CR 101.3).
recordInstructedBy :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> InstructedAct.InstructedAct -> PlayerRef.PlayerRef -> Maybe PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
recordInstructedBy legal resolving source controller act ref asked gs =
  let named = case decidersOf legal resolving source controller gs ref of
        [seat] -> Just seat
        _ -> Nothing
      made = Maybe.isJust asked || namesChooser legal resolving source controller gs ref
   in if made then Event.recordInstructed act (Foldable.asum [asked, named]) resolving gs else gs

-- CR 700.3: the separating player's pick is one pile and the rest of the
-- matching objects the other (CR 700.3a), either possibly empty (CR 700.3d),
-- and the seat the ref names takes one, which is what this answers. A single
-- object splits only one way unless the piles differ in facing, so callers do
-- not otherwise ask its separation; piles alike (none matched) are not offered
-- either. A ref naming nobody takes nothing (CR
-- 101.3).
--
-- CR 101.4b: the prompt carries earlierPicks, and a nonempty take joins
-- it beside its taker. Proved by Parun.BoardEffectSpec's "CR 101.4b the later
-- defending player is told the earlier one's pile" (Stand or Fall).
takePile :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerRef.PlayerRef -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> Game.Type.Game [ObjectId.ObjectId]
takePile resolving source controller legal pileRef matching split = do
  let first = Set.fromList split
      rest = Set.difference (Set.fromList matching) first
      piles = if rest == first then [first] else [first, rest]
  seat <- askedChooser resolving source controller legal pileRef
  gs <- State.get
  taken <- case seat of
    Nothing -> pure Nothing
    Just who -> Game.chooseAmong (\decider asked offered -> Prompt.ChoosePile decider asked source offered (earlierPicks who gs)) who piles
  Foldable.for_ ((,) <$> seat <*> taken) $ \(who, pile) ->
    Monad.unless (Set.null pile) (State.modify' (recordLoopPick (LoopPick.MkLoopPick who pile False)))
  pure (foldMap Set.toList taken)

-- CR 701.20a / 701.9b: the cards randomness names out of each hand the ref
-- reaches (Fall, Hymn to Tourach, Elkin Lair), or out of each library (Alchemy's
-- seek) -- askingObjects' RandomCard arm.
--
-- The question goes to the INTERPRETER: the engine does not roll and no player
-- picks. Filtered rather than trusted, so an answer naming a card never offered
-- falls back to the head of the offer. Game.ask and not Game.choose, since
-- randomness is not CR 104.4b's optional action.
--
-- Elided at one candidate and skipped at none (CR 101.3, CR 609.3). Candidates
-- are the zone as CR 608.2c reaches it (Slots.hiddenCardsOf's order) narrowed by
-- the ref's own Filter, and the seats come from handChoosers so the asks run in
-- CR 608.2e's APNAP order.
--
-- What seek's Arena text leaves out over a library is the point: nobody looks at
-- it, nothing is revealed and nothing is shuffled, so this asks the interpreter
-- and nothing else.
--
-- The count names DISTINCT cards -- "two cards at random" is two cards and not
-- two picks that may coincide -- so each card named is dropped from the
-- candidates before the next ask. CR 609.3 caps the run at the zone's matching
-- size.
randomCards ::
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  PlayerId.PlayerId ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  RandomCard.RandomCard ->
  Game.Type.Game [ObjectId.ObjectId]
randomCards resolving source controller legal (RandomCard.MkRandomCard zone player filter_ count) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      wanted = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs resolving source count)
  fmap Foldable.concat . traverse (\pid -> Game.drawDistinct Prompt.RandomObject wanted (Slots.hiddenCardsOf zone context gs pid filter_)) $
    handChoosers legal resolving source controller gs player

-- CR 404.1 / 608.2c: the cards randomness names out of each graveyard the ref
-- reaches -- askingObjects' RandomCardInGraveyard arm.
--
-- randomCards' posture over a PUBLIC zone (CR 400.2), and the differences
-- all follow from that: the graveyards come from a ZoneScope rather than from
-- handChoosers, since CR 402.3's bar on looking at another player's hand has no
-- counterpart over a graveyard.
--
-- Unchanged from that function: the question goes to the INTERPRETER rather than
-- to a player or to a roll the engine makes, the answer is FILTERED against the
-- offer rather than trusted, Game.ask and not Game.choose (randomness is not CR
-- 104.4b's optional action), elided at one candidate and skipped at none (CR
-- 101.3, CR 609.3), and the count names DISTINCT cards, so each card named is
-- dropped from the candidates before the next ask.
randomCardsInGraveyard ::
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  PlayerId.PlayerId ->
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  RandomCardInGraveyard.RandomCardInGraveyard ->
  Game.Type.Game [ObjectId.ObjectId]
randomCardsInGraveyard resolving source controller legal (RandomCardInGraveyard.MkRandomCardInGraveyard scope filter_ count) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      wanted = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs resolving source count)
  fmap Foldable.concat . traverse (\pid -> Game.drawDistinct Prompt.RandomObject wanted (Slots.graveyardCardsOf context gs pid filter_)) $
    Target.zoneScopePlayers (Plane.rangePerspective source controller gs) (Just controller) legal scope gs

-- CR 702.167c: the cards exiled to pay the cost of the craft ability resolving
-- as `resolving` (Binding.craftMaterials), linked to the permanent it put onto
-- the battlefield as `entered`, under Binding.craftLink so the craft readers
-- (ExiledPile.CraftMaterials)
-- tell them from what that permanent's other abilities exile. Only those still
-- in exile, which is the rule's "cards in exile". Parun.ActivateSpec's
-- Mastercraft Raptor case is the proof.
linkCraftMaterials :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
linkCraftMaterials resolving entered gs =
  let paid = foldMap Set.toList (Map.lookup Binding.craftMaterials (Binding.targetsOf (Slots.slotBindings resolving gs)))
      materials = filter (\x -> Set.member x (GameState.exile gs)) (Maybe.mapMaybe Recipient.objectOf paid)
      link = ExileLink.MkExileLink {ExileLink.source = entered, ExileLink.ability = Just Binding.craftLink, ExileLink.acquisition = Acquisition.Own, ExileLink.chosen = False, ExileLink.controller = Projection.controllerWithLastKnown resolving gs, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty}
   in gs {GameState.exiledWith = Foldable.foldr (\x -> Map.insert x link) (GameState.exiledWith gs) materials}

-- CR 607.1: the counters this instruction's effect put on or removed from each
-- object, filed against `source` off the counter events it logged after the
-- first `logged` -- one window per instruction, recordExiledWith's, and a
-- difference over the log rather than a case over the opcode. A counter event
-- moving none files nothing, so neither does an instruction that did nothing
-- (CR 609.3), and happenedBetween needs no copy-across. A counter another
-- source's effect moved inside the window, a mana ability paying mid-resolution
-- (CR 605.3a), is filed against `source` too.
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
      links = Foldable.foldr (\(oid, moved) -> Map.insertWith Set.union oid (Set.singleton (link moved))) (GameState.counteredWith gs) filed
   in seq links gs {GameState.counteredWith = links}

-- CR 609.1's cause for an instruction of the spell or ability resolving as
-- `resolving`, which Event.causedBy stamps on the moves and discards it makes.
--
-- CR 702.72c's half is the keyword, Event.keywordOf's, so "championed" reads
-- an exile as a champion ability's.
--
-- CR 615.5 / 609.1: off the stack, an instruction of the effect being
-- performed (Scratch.causing) from the same source and controller keeps its
-- kind, so a prevention's additional effect, run as its installing spell's
-- (Resolve.Effect.runRider), stays that spell's instruction. The
-- scenario firesong-and-sunspeaker-triggers-on-the-life-reverse-damage-gains-from-a-prevented-bolt
-- proves it.
causeOf :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Cause.Cause
causeOf resolving source controller gs =
  let riding = case Scratch.causing (GameState.scratch gs) of
        Just outer
          | resolving == source,
            Cause.source outer == source,
            Cause.controller outer == controller ->
              Cause.kind outer
        _ -> Nothing
   in Cause.MkCause
        { Cause.controller = controller,
          Cause.source = source,
          Cause.keyword = Event.keywordOf resolving gs,
          Cause.kind = Foldable.asum [onStackKind resolving gs, riding]
        }

-- `gs` as the resolution's instructions see it, causeOf's cause causing, for a
-- question asked ahead of one: Parun.Engine.Cost.withoutForbiddenPayments then
-- takes out of a CR 118.12 cost what this resolution can't cause (CR 101.2;
-- Tamiyo, Collector of Tales' ruling of 2019-05-03, "you can't choose to
-- sacrifice or discard"), so such an option is never offered.
asCausedBy :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
asCausedBy resolving source controller gs = gs {GameState.scratch = (GameState.scratch gs) {Scratch.causing = Just (causeOf resolving source controller gs)}}

-- CR 101.2 / 608.2d: those of `candidates` no effect says this resolution can't
-- cause `performer` to perform `act` on (Tamiyo, Collector of Tales).
causable :: CausedAct.CausedAct -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
causable act performer resolving source controller gs candidates = case PlayerEffect.forbiddenCausing act performer (causeOf resolving source controller gs) gs of
  Nothing -> candidates
  Just forbidden -> filter (not . forbidden) candidates

-- CR 101.2 / 608.2d: may this resolution have `act` performed on `oid`? By the
-- player the act's rule names: a permanent's controller sacrifices it (CR
-- 701.21a), a card's owner discards it (CR 701.9a), and an effect's controller
-- exiles (Event.exileProhibited). A destruction (CR 702.12b) and a designation
-- ask only the permanent.
mayBeActedOn :: CausedAct.CausedAct -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayBeActedOn act resolving source controller oid gs =
  let by performer = not (Foldable.null (causable act performer resolving source controller gs [oid]))
   in case act of
        CausedAct.Discard -> Foldable.all (by . Object.owner) (Game.lookupObject oid gs)
        CausedAct.Sacrifice -> not (ObjectRestriction.cantBeSacrificed oid gs) && Foldable.all by (Projection.controllerOf oid gs)
        CausedAct.Exile -> by controller
        CausedAct.Destroy -> Event.destructible oid gs
        CausedAct.Designate designation -> mayGainDesignation designation oid gs

-- CR 608.2d: can what a later instruction does with a chosen object be done
-- to `oid`? An attach is judged by Event.attach's Attach.moveFor (CR 701.3b),
-- over the executing arms' own destinations. A counter nothing can take is put on
-- nothing: docs/decisions/whether-promise-of-loyalty-spares-a-creature-that-cant-take-its-counter.md.
-- A put onto the battlefield is judged as one with no entry riders.
mayBePickedFor :: PickedAct.PickedAct -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayBePickedFor act legal resolving source controller oid gs = case act of
  PickedAct.Caused caused -> mayBeActedOn caused resolving source controller oid gs
  PickedAct.AttachTo slot -> anyMoves Attach.attachmentFor [oid] (Slots.attachDestinations slot resolving legal gs) gs
  PickedAct.AttachSource -> anyMoves Attach.attachmentFor [source] [Recipient.ToObject oid] gs
  PickedAct.PutCounter kind -> takesAnyOf gs [kind] oid
  PickedAct.PutOntoBattlefield -> canEnter resolving source controller legal EntryRiders.defaultValue oid gs

-- CR 608.2d: the candidates a pick for the act may offer, every one where none is
-- stated.
offeredFor :: Maybe PickedAct.PickedAct -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Members
offeredFor picked legal resolving source controller = case picked of
  Nothing -> Present
  Just act -> Possible State.get (mayBePickedFor act legal resolving source controller)

-- CR 701.3b: would attaching some mover to some destination do anything?
anyMoves :: (ObjectId.ObjectId -> Recipient.Recipient -> GameState.GameState -> Maybe Recipient.Recipient) -> [ObjectId.ObjectId] -> [Recipient.Recipient] -> GameState.GameState -> Bool
anyMoves legality movers destinations gs =
  Foldable.any (\mover -> Foldable.any (\destination -> Maybe.isJust (Attach.moveFor legality mover destination gs)) destinations) movers

-- What an Effect.AttachAll of `movers` offers as their one destination: only
-- one within the controller's range (CR 801.5a), every one for a planar source
-- (CR 801.18).
groupDestinations :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId] -> GameState.GameState -> [ObjectId.ObjectId]
groupDestinations legal resolving source controller filter_ movers gs =
  let grants = Projection.controlGrants gs
      inReach oid = Foldable.all (\you -> Projection.objectInRangeGiven grants you oid gs) (Plane.rangePerspective source controller gs)
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
   in filter inReach (Attach.groupHostsFor context movers filter_ gs)

-- CR 701.3b: would an Effect.AttachAll of `movers` move any of them, to some
-- destination it offers?
groupAttaches :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId] -> GameState.GameState -> Bool
groupAttaches legal resolving source controller filter_ movers gs =
  anyMoves Attach.attachmentFor movers (fmap Recipient.ToObject (groupDestinations legal resolving source controller filter_ movers gs)) gs

-- Can the permanent gain the designation? Not one that already has it, as an
-- instruction to give it again does nothing (CR 701.60d, 723.3a), one that can't
-- have it (Prepare.mayGain), or one an effect keeps from it (CR 101.2: Airtight
-- Alibi's "can't become suspected", proved by
-- airtight-alibi-keeps-the-enchanted-creature-from-becoming-suspected). Shared
-- by Objects.designate and the CR 608.2d offers and choices of what to mark.
mayGainDesignation :: Designation.Designation -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayGainDesignation designation oid gs =
  maybe False (not . Set.member designation . Object.designations) (Game.lookupObject oid gs)
    && Prepare.mayGain designation oid gs
    && not (ObjectRestriction.prohibited (RestrictedAction.BecomeDesignated designation) oid gs)

-- CR 608.2d / 701.21a: may this resolution have the player its instruction
-- addresses (sacrificerFor) sacrifice `oid`? Only a permanent that player
-- controls, so one that has left the battlefield is none.
sacrificeable :: Sacrificer.Sacrificer -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
sacrificeable sacrificer resolving source controller oid gs = case sacrificerFor sacrificer controller gs oid of
  Just (pid, _) -> Projection.controllerOf oid gs == Just pid && mayBeActedOn CausedAct.Sacrifice resolving source controller oid gs
  Nothing -> False

-- CR 702.110a / 608.2d: the creatures this exploit may sacrifice, read by the
-- offer (effectIsImpossible) and the executing arm (Objects.exploit) alike.
exploitable :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
exploitable legal resolving source controller gs =
  filter
    (\oid -> sacrificeable Sacrificer.EffectController resolving source controller oid gs)
    (Slots.battlefieldMatching legal resolving controller source gs (Filter.Type.And [Filter.Type.HasCardType CardType.Creature, Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]))

-- CR 112.1 / 113.3: what `resolving` resolves as, a spell or an ability on
-- the stack; Nothing off it, as a mana ability resolves (CR 605.3b) and no
-- spell does.
onStackKind :: ObjectId.ObjectId -> GameState.GameState -> Maybe StackObjectKind.StackObjectKind
onStackKind resolving gs = if Game.zoneOf resolving gs == Just Zone.Stack then Game.stackObjectKind resolving gs else Nothing

-- CR 607.2a's link, filed as the instruction that made it finishes: every card
-- that ARRIVED in exile while the effect ran is filed against that effect's
-- source and the ability's name.
--
-- A DIFFERENCE over GameState.exile rather than a case over the opcode: CR
-- 607.2a asks whether an ability's instruction exiled the card, never which
-- instruction, so the rules core stays off effect identity. New IDS and not new
-- cards, so an arrival cannot be confused with a card already in exile (CR
-- 400.7). The INNERMOST filing wins, which is what insertWith keeps, since
-- applyEffectWith recurses. Then RESTRICTED to what is still in exile, so the
-- map cannot grow over a game, but for the rows of a source that counts every
-- card it has exiled (LinkReaders.countsOwnExiles).
--
-- What insertWith ALSO keeps is CR 614.14's link, which Parun.Engine.Event's
-- EntryRewrite.ExileFromGraveyard arm files as the entry replacement applies --
-- inside this window, since the permanent enters as a spell resolves, and the
-- card belongs to the entering permanent rather than to that spell (Living
-- Lore). It keeps CR 607.2b's link the same way, which Parun.Engine.Event.Core files
-- at the move itself: a card this window saw arrive because somebody else's
-- replacement effect redirected it there was not put in exile by an instruction
-- in the resolving ability, so 607.2a does not claim it and this diff must not
-- overwrite the funnel's entry with `source`. Load-bearing, not incidental --
-- Parun.ZoneTriggerSpec's "CR 607.2b the card Rest in Peace's replacement exiles
-- is linked to IT" is what proves it.
--
-- Filed for a SPELL's effects too, where CR 607.2a scopes the link to an
-- activated or triggered ability -- unreadable as a link, since CR 608.2n puts
-- the spell into its graveyard as part of its own resolution, but its
-- controller is read: a spell ability is an ability (CR 113.3a), so Evelyn,
-- the Covetous's "exiled by an ability you controlled" admits the card
-- (PermissionPool.ExiledByYou).
--
-- A filing is the moment DurationEvent.SourceExiledCard ends at. Only a NEW key
-- counts: an outer window re-seeing an inner one's arrival would end the
-- permission the inner window's next instruction just granted, and a link the
-- funnel filed names a card this instruction did not exile. A move replaced out
-- of exile files nothing, so it ends nothing. The new-key half is a fence: every
-- printed wording exiles and grants in two instructions of one clause, so
-- `Set.null arrived` stays green.
recordExiledWith :: ExileLink.ExileLink -> Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
recordExiledWith link before gs =
  let arrived = Set.difference (GameState.exile gs) before
      file oid = Map.insertWith (\_ inner -> inner) oid link
      kept oid row = Set.member oid (GameState.exile gs) || LinkReaders.countsOwnExiles gs (ExileLink.source row)
      -- Forced, recordCounteredWith's reason.
      links = Map.filterWithKey kept (Foldable.foldr file (GameState.exiledWith gs) arrived)
      filed = seq links gs {GameState.exiledWith = links}
   in if Set.null (Set.difference arrived (Map.keysSet (GameState.exiledWith gs)))
        then filed
        else Expiry.sweep (Expiry.ExiledWith (ExileLink.source link) (ExileLink.controller link)) filed

-- CR 406.4's separate piles, filed off the same window: "face-down cards in exile
-- should be kept in separate piles based on when they were exiled and how they
-- were exiled", so every card that arrived in exile FACE DOWN while one effect
-- ran shares one stamp, and the next effect's arrivals get another.
--
-- That window is the rule's two criteria at once, and is why the stamp is taken
-- here rather than in Parun.Engine.Event's zone-change funnel: the funnel moves
-- one card, so a stamp minted there would put every card in a pile of its own --
-- and a pile of one is a card the chooser has effectively named, which is the
-- direction rule 406.4 exists to forbid. One EXECUTION of one instruction is
-- "when", and its being that instruction is "how".
--
-- A difference over GameState.exile and not a case over the opcode,
-- recordExiledWith's road above and for its reason: the rules core stays off
-- effect identity.
--
-- Only cards NOT already stamped, which is what makes a nested application's
-- filing stand -- applyEffectWith recurses, so the innermost window is the one
-- that ran the instruction, and the outer one must not re-pile what it saw
-- arrive. That gate is also what keeps the timestamp supply still: no stamp is
-- drawn by an effect that exiled nothing face down.
--
-- The nesting half of it is a regression fence rather than proven behaviour: no
-- card in `data/cards/` exiles face down from inside another effect, so dropping
-- the gate leaves the suite green. The supply half is proved by every board that
-- exiles nothing face down.
--
-- Then RESTRICTED to what is still in exile, recordExiledWith's sweep: CR 400.7
-- gives a card that left a new id, so the old key can never be named again.
recordExilePile :: Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
recordExilePile before gs =
  let kept = Map.restrictKeys (GameState.exilePiles gs) (GameState.exile gs)
      unstamped =
        filter
          (\oid -> not (Map.member oid kept) && maybe False Object.exiledFaceDown (Game.lookupObject oid gs))
          (Set.toList (Set.difference (GameState.exile gs) before))
   in case unstamped of
        [] -> gs {GameState.exilePiles = kept}
        _ ->
          let (stamp, gs1) = Game.freshTimestamp gs
           in gs1 {GameState.exilePiles = Foldable.foldr (\oid -> Map.insert oid stamp) kept unstamped}

-- CR 725.1c / 725.2c: state-based action passes to a fixpoint (CR 704.3),
-- placing no trigger. A state trigger armed on the board before a pass has
-- triggered (CR 603.8), and 725.1f / 725.2f put it on the stack at the next
-- settle, off the board the pass held (Trigger.holdBoard).
-- data/scenarios/turn's Synthetic Final Raising and Synthetic Raising Truce
-- scenarios prove it.
checkWithoutPriority :: (Game.Type.Game Result.Result -> PendingReplacementEffect.PendingReplacementEffect -> Game.Type.Game ()) -> (Game.Type.Game Result.Result -> Game.Type.Game ()) -> Game.Type.Game Result.Result -> Game.Type.Game ()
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
-- more cards are exiled triggers once (CR 603.2c): data/scenarios/
-- moves-together's Time Stop and Mandate of Peace boards prove it. An ability is
-- not represented by a card, so it ceases to exist instead (Game.cease, CR
-- 608.2n's own mechanism) rather than being filed into exile as a phantom that
-- rule 725.1b's second sentence expects the next check to remove and that
-- Parun.Engine.Sba's cease pass would not.
exileStack :: Game.Type.Game ()
exileStack = do
  gs <- State.get
  let leavesByZoneChange oid = maybe False (exiledFromStack . Object.source) (Game.lookupObject oid gs)
      (exiled, ceasing) = List.partition leavesByZoneChange (TurnRegisters.stack (GameState.turn gs))
  Monad.void (Event.changeZonesTogether Settle.none (fmap (\oid -> (oid, Zone.Exile)) exiled))
  Foldable.for_ ceasing (State.modify' . Game.cease)

-- CR 725.1b: whether an object of this source leaves the stack by a zone change
-- when an effect ends the turn, rather than ceasing to exist where it is.
--
-- A COPY OF A SPELL is exiled with the cards, and rule 725.1b's second sentence
-- is why it may be: CR 704.5e removes it at the next check, which is the same
-- pass CR 704.5d makes for a token. Ceasing it here instead would be the same end
-- state reached without the zone change the rule asks for. CR 707.10a's other
-- copy -- CR 723.3c's cast copy of a card -- takes the same arm for the same two
-- sentences.
--
-- TOTAL over every Source arm rather than a wildcard, because rule 725.1b's
-- first sentence is about EVERY object on the stack: a new kind of stack object
-- owes this list a line.
exiledFromStack :: Source.Source -> Bool
exiledFromStack source = case source of
  Source.OfCard _ -> True
  Source.OfToken _ -> True
  Source.OfSpellCopy _ -> True
  Source.OfCardCopy _ -> True
  Source.OfAbility _ -> False
  Source.OfTrigger _ -> False
  Source.OfInherentTrigger _ -> False
  -- CR 701.42a puts a melded permanent onto the battlefield, CR 731.2 leaves a
  -- merged one there, and CR 114.1 keeps an emblem in the command zone, so none
  -- of the three is ever on the stack for rule 725.1b to reach.
  Source.OfMeld _ -> False
  Source.OfMerge _ -> False
  Source.OfEmblem _ -> False

-- CR 707.10: what a copy of this object's Source would be, and which of CR
-- 707.10's nouns the copy is, or Nothing when the object is neither a spell nor
-- an ability. A CLASSIFICATION -- read off the same Source that Game.isSpell and
-- Game.isAbility read -- never which card it is.
--
-- A copy of a SPELL gets a Source of its own (CR 112.1a's spell with no card),
-- while a copy of an ABILITY keeps the original's Source unchanged: CR 707.10b's
-- "a copy of an ability has the same source as the original ability", which that
-- payload already carries (the source object and the ability itself). So the
-- rule's second sentence -- an ability referring to its source by name refers to
-- that same object -- and its third -- the copy counts as the same ability for
-- effects counting resolutions -- both hold by construction rather than by
-- anything written here: the OfAbility arm below answers with the very
-- ActivatedAbilitySource it was handed, which is the key
-- Parun.Engine.Resolve.recordAbilityResolution files a resolution under.
-- Parun.CopySpec's Longtusk Cub case proves the second and its Ashling the
-- Pilgrim case the third.
--
-- A copy of a copy answers with the copy's own printing: CR 707.2's copiable
-- values are the ones the copied object reports, and its snapshot already carries
-- them.
copyOnStackOf :: Source.Source -> Maybe (Source.Source, StackObjectKind.StackObjectKind)
copyOnStackOf source = case source of
  Source.OfCard pid -> Just (Source.OfSpellCopy pid, StackObjectKind.Spell)
  Source.OfSpellCopy pid -> Just (Source.OfSpellCopy pid, StackObjectKind.Spell)
  -- CR 723.3c's copy is a spell once cast, so copying it is CR 707.10's ordinary
  -- case and the result is a copy of a SPELL -- the arm above's answer, off this
  -- copy's own printing (CR 707.2's copiable values). That is also CR 723.3d's
  -- "if a prepare spell is copied, the copy is also a prepare spell", in the only
  -- reading parun can observe; Parun.PreparationSpec's "CR 723.3d Twincast copies
  -- the cast Jump and the copy is a Jump of its own" is what proves it.
  Source.OfCardCopy pid -> Just (Source.OfSpellCopy pid, StackObjectKind.Spell)
  Source.OfAbility a -> Just (Source.OfAbility a, StackObjectKind.ActivatedAbility)
  Source.OfTrigger t -> Just (Source.OfTrigger t, StackObjectKind.TriggeredAbility)
  -- CR 726.2's sourceless triggered ability is a triggered ability all the same,
  -- and Parun.Engine.Target.abilityRecipients offers it, so it copies like one.
  Source.OfInherentTrigger t -> Just (Source.OfInherentTrigger t, StackObjectKind.TriggeredAbility)
  -- CR 707.10 copies what is ON THE STACK, and none of these three ever is: a
  -- melded permanent and a token are put onto the battlefield (CR 701.42a, CR
  -- 111.1) and an emblem into the command zone (CR 114.1). CR 202.3c's copy of a
  -- melded permanent is a permanent copy and does not come through here.
  Source.OfMeld _ -> Nothing
  Source.OfMerge _ -> Nothing
  Source.OfToken _ -> Nothing
  Source.OfEmblem _ -> Nothing

-- CR 707.10e: ONE copy, every one of whose targets is the player or object the
-- effect names. Answers the empty list where "the copy isn't created", so the
-- copy does not exist rather than existing and being countered for an illegal
-- target (CR 608.2b).
--
-- A PLAYER named here is Zevlor, Elturel Exile's, proved by the scenario
-- cr-707-10e-zevlor-copies-bolt-at-a-chosen-permanent-and-an-unasked-opponent;
-- Ivy, Gleeful Spellthief names an object.
--
-- A ref naming none also answers the empty list: it has said nothing. Ivy, Gleeful
-- Spellthief's ref is the effect's own source, so a departed source reaches it. A
-- ref naming several, which a replacement effect makes of "that token" (Frontline
-- Heroism with Anointed Procession), has `copier` choose one of those that are
-- legal targets, through Game.chooseAmong, which elides one; a choice among
-- several players is unreachable, no replacement multiplying a player. Rule
-- 707.10d's order is never asked: there is only ever one copy here. The
-- scenario "CR 707.10e Frontline Heroism's copy targets the doubled token its
-- controller chooses" proves the choice. Each map comes paired with whether a
-- player chose it (BecameTarget.chosen): that choice, or a ref naming a loop
-- member a player picked (Scratch.choosingLoops), Beamsplitter Mage's "the
-- chosen creature". Ivy's "targets Ivy" names its target.
--
-- TWO SEATS: the ref is the effect's text, read from `controller`, and rule
-- 707.10e's "legal target" is the copy's, judged from `copier`, its controller.
-- A REGRESSION FENCE: Ivy's copier is the effect's controller.
--
-- The COPY'S target, judged off `unminted`, the board with the copy not yet
-- created: a characteristic the original has from a non-copiable effect (CR
-- 707.2) is not the copy's, so Beamsplitter Mage's ruling "if the copy can't
-- target the chosen creature, the copy isn't created" holds. The scenario
-- "CR 707.10e Beamsplitter Mage makes no copy that can't target its choice"
-- proves it.
copyStatedTargets :: PlayerId.PlayerId -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> (GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)) -> ObjectRef.ObjectRef -> Game.Type.Game [(Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Bool)]
copyStatedTargets controller copier resolving source legal unminted newRef = do
  gs <- State.get
  let (copy, board) = unminted gs
      picks = Slots.copyRetargets copier copy board (objectRefRecipients legal resolving controller source gs newRef)
  chosen <- Game.chooseAmong (\decider who -> Prompt.ChooseCardFromAmong decider who resolving) copier (Maybe.mapMaybe (Recipient.objectOf . fst) picks)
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
-- plus CR 608.2h's last known information for the ABILITY'S OWN SOURCE where the
-- ref names it and it has left the stack. CR 702.40a's storm over a Grapeshot
-- countered while its trigger waited is the board, and CR 113.7a is why the
-- trigger still copies anything -- it "exists on the stack independently of its
-- source".
--
-- The SOURCE alone is added here: every other object this opcode can name is a
-- TARGET, which CR 608.2b re-checks and blanks, a slot the triggering event
-- bound (Ivy, Gleeful Spellthief's "that spell") or an earlier countering bound
-- (Psychic Rebuttal's "the spell countered this way"), which objectRefObjects
-- already answers once the spell has left, or a sweep, which names what is on the stack
-- NOW. So the two stack sweeps keep answering live for every other opcode.
--
-- The ref's own Filter decides, read off the last known view, so a ref naming
-- anything but the source (Swift Silence's `Not IsSource`) still names nothing.
-- EachSpell needs no CR 112.1 narrowing of its own, nor EachAbility an arm: the
-- one id asked of Snapshots.stackArchive is the effect's own source, which is
-- never an ability (CR 113.7), though Parun.Engine.Game.cease files abilities
-- there too.
copyStackSubjects :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ObjectRef.ObjectRef -> [ObjectId.ObjectId]
copyStackSubjects legal resolving controller source gs ref =
  let live = Slots.objectRefObjects legal resolving controller source gs ref
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      named filter_ =
        if Map.member source (Snapshots.stackArchive (GameState.snapshots gs)) && Maybe.maybe False (\view -> Filter.matches context view filter_) (Projection.viewWithLastKnownAnywhere gs source)
          then [source]
          else []
      stated = case ref of
        ObjectRef.EachOnStack filter_ -> named filter_
        ObjectRef.EachSpell filter_ -> named filter_
        _ -> []
   in if Foldable.elem source live then live else stated <> live

-- CR 707.10d: the copies' targets, one map per candidate, in the order their
-- controller chose. Answers the empty list where nothing is copied at all.
--
-- The candidates are the card's own description, an ObjectRef.AllOf where it
-- names players and objects together (Radiate's "each other permanent or
-- player"), narrowed by the rule's "could target" -- Parun.Engine.Resolve.Slots.copyRetargets,
-- whose test rule 707.10e shares.
--
-- Less what the original targets, which is the printed "OTHER": every hit for
-- Scryfall o:"could target" (2026-10-01) that copies per candidate reads "for
-- each other ...", and each gates on an original with a single target, so
-- "other" is that target. A printing without the "other" would refute this.
-- Precursor Golem's "each other Golem" is where that target is not the source.
-- A cast trigger means the target its spell was cast with
-- (Binding.castSpellTargets), wherever the spell was redirected since
-- (docs/decisions/which-objects-a-cast-triggers-those-creatures-names.md);
-- Radiate and Radiant Performer, which watch no cast, the target it has now.
--
-- The ORDER is the whole of what CR 707.10d leaves to a player, and
-- Prompt.OrderForEach is the question; the rule states no primary key, so the
-- one prompt covers the whole list rather than forEachOrder's APNAP groups.
-- Elided for fewer than two, which is one order.
--
-- THREE SEATS. `controller` reads the effect's own text ("each other creature
-- YOU control" is Zada's controller). `copier` controls the copies (CR 707.10),
-- so orders them: Precursor Golem's ruling, "That player chooses the order". And
-- "could target" is the ORIGINAL's, judged from ITS controller (CR 109.5):
-- Ink-Treader Nephilim's ruling has a copy aimed where only the caster's "an
-- opponent" reached, and countered for it on resolution (CR 608.2b).
-- Parun.CopySpec's Precursor Golem and Radiate groups prove all three.
copyForEachTargets :: PlayerId.PlayerId -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectRef.ObjectRef -> Game.Type.Game [Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)]
copyForEachTargets controller copier resolving source legal original candidateRef = do
  live <- State.get
  let gs = Slots.lastKnownOriginal original live
      caster = fmap (\obj -> Maybe.fromMaybe (Projection.defaultControllerOf obj) (Projection.controllerOf original gs)) (Game.lookupObject original gs)
      bound = Slots.slotBindings resolving live
      targeted = Maybe.fromMaybe (Foldable.fold (Slots.targetsOnStack original gs)) (Map.lookup Binding.castSpellTargets (Binding.recipientsBySlot (Binding.targetsOf bound) bound))
      other candidate = not (Foldable.any (Recipient.sameReferent candidate) targeted)
      candidates = filter other (objectRefRecipients legal resolving controller source live candidateRef)
      picks = foldMap (\seat -> Slots.copyRetargets seat original gs candidates) caster
  fmap (fmap snd) (askOrder resolving copier fst picks)

-- CR 707.10c: "the player may leave any number of the targets unchanged, even if
-- those targets would be illegal. If the player chooses to change some or all of
-- the targets, the new targets must be legal." CR 115.7d says the same of an
-- original spell or ability, which Effect.ChooseNewTargets re-aims.
--
-- TWO SEATS: `chooser` is asked and draws any CR 406.4 pile, and `controller`
-- -- the object's own -- is CR 109.5's "you" that legality is judged from, since
-- the targets stay the object's. They differ only under Effect.ChooseNewTargets,
-- whose resolving controller chooses for an object someone else may control.
-- Parun.TargetSpec's Redirect group proves both seats.
--
-- ONE prompt, not a "may" followed by a choice: leaving every target where it is
-- is an answer to the same question, so a second prompt would ask nothing the
-- first cannot say. Prompt.ChooseTargets is the shape -- per slot, how many
-- targets and which recipients -- and this is the second place it is raised;
-- Parun.Engine.Target.chooseTargets raises it for CR 601.2c's announcement.
--
-- The OFFERED set per slot is the recipients legal on the board NOW, unioned
-- with what the copy already targets, which is the rule's two halves: a changed
-- target must be legal, an unchanged one need not be. The count is what the
-- original announced, CR 707.10 having copied the decision and CR 707.10c
-- offering no chance to change it -- or, for a spell that announced nothing
-- (`unannounced`), the count its text fixes.
--
-- Legal is judged from `controller`, the object's own; a changed target must
-- also lie in the range of `chooser`, asked for an effect of `source` (CR
-- 801.5a, Target.inChooserRange) -- Redirect's caster choosing for another
-- player's spell.
--
-- Not raised when no slot can be answered any other way -- the offered set is
-- exactly what is already chosen -- because then the options are
-- indistinguishable.
--
-- Reject-not-repair, as every other announcement is: an answer that names a slot
-- it was not offered, the wrong number of targets, or a recipient outside the
-- offered set leaves the copied targets standing rather than being patched into
-- something the player did not choose.
--
-- CR 601.2c's joint check reaches this answer as it reaches a cast's: the offer
-- above is the UNION over what a sibling slot could take, so two slots that
-- exclude each other pass `wellFormed` and Target.jointlyCoherent is what judges
-- them together. Asked on the DRAWN answer rather than the raw one, so what the
-- re-derivation reads is the card CR 406.4 picked out of a pile -- the order
-- Parun.Engine.Cast.castProposed takes, chooseTargets drawing before it asks.
--
-- CR 734.1 is what a rejection falls to, and it is a REVERSAL rather than a
-- remedy of its own: the choice is undone, and the copy is left holding the
-- targets CR 707.10 already gave it. Not rule 707.10c's "may leave any number of
-- the targets unchanged", which is the player's option and not the rules'
-- handling of an illegal one -- the two coincide here only because undoing this
-- particular choice restores exactly that state. CR 734.2's redo has no analogue
-- inside a resolution: nobody holds priority, and a pure prompt-to-answer
-- decider re-asked would loop on a stubborn answer.
chooseNewTargetsFor :: Bool -> ObjectId.ObjectId -> PlayerId.PlayerId -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
chooseNewTargetsFor unannounced source chooser controller copyId = do
  gs <- State.get
  Foldable.for_ (Game.lookupObject copyId gs) $ \copy -> do
    let slots = Slots.stackTargetSlots copy copyId gs
        -- TARGET slots only, which targetsOnStack is: the reserved slots are
        -- not targets and are not CR 707.10c's to change.
        current = Slots.targetsOnStack copyId gs
        -- `unannounced`: the object became a copy of a card and so announced
        -- nothing (Transcantation's ruling, "it stops having any targets"). Each
        -- slot whose text fixes its count is offered that many (Target.fixedCount),
        -- and leaving it empty is leaving it unchanged. Never for a copy CR 707.10
        -- made, whose empty slot is a count its original announced.
        blank = if unannounced then Map.withoutKeys (Map.mapMaybe Target.fixedCount slots) (Map.keysSet current) else Map.empty
        -- CR 608.2b's own derivation, made against the CURRENT board: this is
        -- a fresh choice of targets rather than a re-check of the old one, so
        -- it reads what the board can supply now.
        --
        -- Seeded with the copy's own bindings, which is where CR 707.10 put the
        -- original's decisions: a slot's CR 202.3 computed bound reading the
        -- announced X (Stir the Grave) is answered off the SAME number the
        -- original was, because CR 707.10c changes targets and nothing else.
        --
        -- A REGRESSION FENCE rather than a proven line, and the honest reason is
        -- that the announced X reaches the bound a second way: Quantity.InSlot
        -- asks the object the evaluation names before it asks the context, and
        -- for a copy that object IS the announcement's holder. So the behaviour
        -- data/scenarios/copy's two cr-707-10c Stir the Grave scenarios prove
        -- stands with this seed empty too, and what the seed adds is every
        -- OTHER slot atom -- Filter's Shares Name Bound and IsBound, a
        -- ZoneScope.InSlot pool -- reading a binding of the copy's that is not
        -- one of the re-chosen slots. Nothing drives that half: those are the
        -- only cases that copy a spell whose slot reads the announcement at
        -- all, and their slot reads the X.
        --
        -- The slots being re-chosen are dropped from it. They are not decisions
        -- the copy keeps -- this call is choosing them -- so a sibling read must
        -- not be answered off the target it is about to replace, and CR 601.2c's
        -- own road seeds no target either (Parun.Engine.Cast.castProposed). The
        -- second pass below is what relates one re-chosen slot to another.
        seed = Map.withoutKeys (Object.bindings copy) (Map.keysSet slots)
        -- CR 113.7: what the slots are judged against is the ability's SOURCE
        -- -- the object CR 113.7a's source reads (power, owner, CR 607.2d's
        -- chosen colour) are asked of -- and a copied ability keeps its
        -- original's source (Game.abilitySourceOf). A spell copy is its own
        -- source. Parun.TargetSpec's "a Lithoform Engine copy of the Paladin's
        -- ability" is the proof.
        aimer = Maybe.fromMaybe copyId (Game.abilitySourceOf copyId gs)
        --
        -- A target the object already has keeps the tag it was chosen under, so
        -- one whose types have changed is offered once (CR 115.3) and is the
        -- same recipient throughout this choice. CR 608.2b re-tags it. The
        -- scenario
        -- cr-707-10c-a-copy-offers-a-target-whose-types-changed-once-and-may-keep-it
        -- proves the one offer.
        asChosen slot = Set.map (\r -> Maybe.fromMaybe r (Foldable.find (Recipient.sameReferent r) (Map.findWithDefault Set.empty slot current)))
        fresh = Map.mapWithKey asChosen . Target.withoutItself copyId $ Target.legalSets (Slots.resolvingKind copyId gs) (Slots.resolvingAbilityName copyId gs) (Slots.resolvingRequirements copyId gs) (Just controller) False seed aimer slots gs
        -- CR 406.4: what this player may not name specifically is offered as
        -- the pile it sits in, exactly as at CR 601.2c. The targets already
        -- CHOSEN are offered unchanged whatever they are, rule 707.10c letting
        -- one stand even when it is now illegal.
        piled slot n = Target.piledOffer (Just n) (Just chooser) gs (Target.inChooserRange source chooser gs (Map.findWithDefault Set.empty slot fresh))
        offer slot (n, recipients) = (n, Set.union recipients (piled slot n))
        asked = Map.mapWithKey offer (Map.union (fmap (\recipients -> (Natural.length recipients, recipients)) current) (fmap (\n -> (n, Set.empty)) blank))
        held = Map.union current (Set.empty <$ blank)
        -- Every slot answerable only one way means the options are
        -- indistinguishable, and CR 707.10c's offer is elided.
        settled slot = Set.isSubsetOf (piled slot (maybe 0 fst (Map.lookup slot asked)))
        -- CR 115.7e: a current target legal now may take another's place, so
        -- with CR 115.7f its part can move even when the set does not change
        -- (Goblin Flectomancer's ruling of 2006-02-01). reaimDivisions asks.
        movable = Map.intersectionWith Set.intersection current fresh
        unasked = Foldable.and (Map.elems (Map.mapWithKey settled held))
    Monad.unless (unasked && not (Foldable.any (divisionMoves (Object.bindings copy) movable) (Map.keys current))) $ do
      answer <- if unasked then pure held else Game.choose (Prompt.ChooseTargets (Decide.deciderFor chooser gs) chooser copyId asked)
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
        -- CR 707.10c: "if the player chooses to change some or all of the
        -- targets, the new targets must be legal". Asked of the DRAWN answer
        -- and not of the raw one, because rule 406.4 draws from the whole pile
        -- -- the card it names can be one this slot refuses, and a pile is
        -- never a target that was left unchanged. An unchanged target is
        -- admitted whatever it is, which is the rule's own first sentence.
        --
        -- Parun.ExileSpec's "CR 707.10c a copy whose re-choice draws a card it
        -- refuses keeps its old target, so both spells resolve" proves this
        -- line: without it the copy records the illegal card and CR 608.2b
        -- counters it, where the rule leaves it resolving on its old target.
        --
        -- CR 115.7d's joint half: the new targets "must not cause any unchanged
        -- targets to become illegal". So the joint check refuses only what was
        -- NOT already refused under the object's current targets -- an unchanged
        -- target already illegal stands, one legal before must stay legal.
        -- Parun.TargetSpec's Bioshift cases prove both halves.
        let stands slot picked = Set.isSubsetOf picked (Set.union (Map.findWithDefault Set.empty slot current) (Map.findWithDefault Set.empty slot fresh))
            already = Target.jointlyIllegal (Slots.resolvingKind copyId gs) (Slots.resolvingAbilityName copyId gs) (Slots.resolvingRequirements copyId gs) (Just controller) seed aimer slots current gs
            caused slot refused = not (Set.isSubsetOf refused (Map.findWithDefault Set.empty slot already))
            coherent = not (Foldable.or (Map.mapWithKey caused (Target.jointlyIllegal (Slots.resolvingKind copyId gs) (Slots.resolvingAbilityName copyId gs) (Slots.resolvingRequirements copyId gs) (Just controller) seed aimer slots drawn gs)))
        Monad.when (Foldable.and (Map.elems (Map.mapWithKey stands drawn)) && coherent) $ do
          rebound <- reaimDivisions chooser copyId movable (Object.bindings copy) (Map.filter (not . Set.null) drawn)
          Foldable.for_ rebound $ \bindings -> do
            let write o = o {Object.bindings = Map.union bindings (Object.bindings o)}
            State.modify' (\g -> g {GameState.objects = Map.adjust write copyId (GameState.objects g)})

-- Effect.ChooseNewTargets' and Effect.ChangeTargets' shared walk: over each
-- named spell or ability still on the stack, the re-aim is asked of the
-- player the arm passes -- the resolving controller (Redirect's and
-- Deflection's "you"), or Psychic Battle's revealer -- and judged from the
-- object's own controller, which is the re-aim's second argument. `picked`
-- is retargetOne's. Answers what each re-aim did.
retargetEach :: (PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game a) -> Bool -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectRef.ObjectRef -> Game.Type.Game [a]
retargetEach reaim picked legal resolving controller source ref = do
  gs <- State.get
  Maybe.catMaybes <$> traverse (retargetOne reaim picked source) (Slots.objectRefObjects legal resolving controller source gs ref)

-- One spell or ability still on the stack re-aimed by `source`'s effect, the
-- re-aim given the object's controller: retargetEach's step, and
-- Transcantation's "its controller may choose new targets for it". `picked`
-- is whether a player picks the new targets (BecameTarget.chosen), not a draw
-- at random or the effect naming them.
retargetOne :: (PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game a) -> Bool -> ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game (Maybe a)
retargetOne reaim picked source oid = do
  g <- State.get
  fmap Monad.join . Traversable.for (Foldable.find ((== Zone.Stack) . Object.zone) (Game.lookupObject oid g)) $ \obj ->
    Traversable.for (copyOnStackOf (Object.source obj)) $ \(_, kind) -> do
      let aimer = Maybe.fromMaybe (Projection.defaultControllerOf obj) (Projection.controllerOf oid g)
          before = Slots.targetsOnStack oid g
      answer <- reaim aimer oid
      -- A recipient CR 115.7 newly chose becomes a target of the object (CR
      -- 601.2c's event), so CR 702.21a's ward fires on it. Only what CHANGED,
      -- per slot: unlike the copy arm, the object already held the targets it
      -- kept, which CR 115.7d leaves "unchanged" rather than chooses
      -- (docs/decisions/which-targets-trigger-psychic-battle.md). By object, a
      -- kept target's types perhaps having changed (the scenario
      -- cr-115-7e-a-target-kept-among-new-ones-is-not-targeted-anew-though-its-types-changed).
      -- Parun.TargetSpec's Redirect group proves the rest. Stamped with `source`, the
      -- change's own (BecameTarget.changedBy). Chosen only where `picked`:
      -- data/scenarios/psychic-battle's Grip of Chaos and Spellskite cases
      -- prove it.
      after <- State.get
      let changed = Map.differenceWith (\new old -> let fresh = Recipient.withoutReferents new old in if Set.null fresh then Nothing else Just fresh) (Slots.targetsOnStack oid after) before
      Monad.unless (Map.null changed) (Event.becameTarget after oid kind aimer (Just source) picked changed)
      pure answer

-- CR 115.7a: "each target can be changed only to another legal target", a
-- target that can't be "is unchanged, even if the original target is itself
-- illegal by then", and "if all the targets aren't changed to other legal
-- targets, none of them are changed". Effect.ChangeTargets' re-aim, with
-- chooseNewTargetsFor's two seats and range cut: `chooser` is asked,
-- `controller` -- the object's own -- is who legality is judged from.
--
-- Per slot, the count is what the slot holds. A one-target slot's OFFER is the
-- recipients legal now less its target ("another"). A slot of more offers every
-- legal recipient, its own targets included: CR 115.7e judges only the final
-- set, and any such set has an assignment moving every target (Goblin
-- Flectomancer's ruling of 2006-02-01: "Each target is treated individually").
-- data/scenarios/target's "CR 115.7e Goblin Flectomancer moves Frost
-- Breath's first target onto its second" proves it. A slot offering fewer than its count
-- leaves every target unchanged, unasked -- a REGRESSION FENCE, since the
-- rejection below would refuse every answer anyway. Not raised when every
-- slot's offer is exactly its count, the options being indistinguishable.
--
-- Reject-not-repair, chooseNewTargetsFor's posture and for its reason: an
-- answer outside the offer, a CR 406.4 draw landing on a refused or current
-- target, or a final set CR 601.2c's joint check refuses (CR 115.7e judges only
-- the final set) leaves every target unchanged. Parun.ExileSpec's "CR 115.7a a
-- change of target that draws a card the spell refuses leaves the old target,
-- so the spell resolves" proves the refused draw.
--
-- `named` narrows every new target, under any count, to the recipients it
-- admits (Ricochet's "to the player with the lowest result", Chef's Kiss's
-- "can't be you or a permanent you control"). The scenario "CR 115.7a Ricochet
-- moves both of Ashling's Command's target words off the one player" proves the
-- narrowed CR 115.7a change.
--
-- AtRandom under Every draws each slot's targets among every recipient legal
-- in it now, the current ones included, one Prompt.RandomTarget per target,
-- and asks no one (Grip of Chaos's rulings of 2004-10-04: the original may be
-- drawn again, and a lone legal target is kept). A slot offering fewer than
-- its count keeps its targets while the others are redrawn (Chef's Kiss's
-- rulings of 2021-06-18: each instance of "target" is reselected, and one with
-- no new legal target "will remain unchanged"). A draw that makes the final set
-- jointly illegal leaves every target unchanged, a REGRESSION FENCE: no
-- test drives it. Answers whether any target was so drawn. data/scenarios/grip-of-chaos and
-- data/scenarios/chefs-kiss prove the draw. Unprinted:
-- AtRandom under One or EveryAlike; Parun.EffectLintSpec's "no card changes one
-- target, or every target alike, at random" keeps both out of card data.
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
        -- The recipients one target of `slot` can move to, none it holds among them.
        swapsIn slot olds = Set.filter named (Target.inChooserRange source chooser gs (another olds (Map.findWithDefault Set.empty slot fresh)))
        causes picked = Foldable.or (Map.mapWithKey (\slot r -> not (Set.isSubsetOf r (Map.findWithDefault Set.empty slot already))) (refused picked gs))
        rebind divide picked = do
          rebound <- divide (Object.bindings obj) picked
          Foldable.for_ rebound $ \bindings -> do
            let write o = o {Object.bindings = Map.union bindings (Object.bindings o)}
            State.modify' (\g -> g {GameState.objects = Map.adjust write oid (GameState.objects g)})
    case count of
      -- CR 115.7b: each OPTION is the current targets with one of them
      -- swapped for a recipient `named` admits, legal now in that slot and
      -- not already among its targets. Which target is the chooser's (Mizzium
      -- Meddler's ruling, 2015-06-22). None means nothing changes: CR 115.7a's
      -- "only to another legal target", which Meddler gone from the battlefield
      -- is not.
      --
      -- CR 115.7e judges the final set, and the joint check refuses only what
      -- the current set did not already refuse, chooseNewTargetsFor's reading
      -- of CR 115.7d's "must not cause any unchanged targets to become
      -- illegal" -- the ruling's "would make other targets illegal".
      --
      -- One option is taken unasked, the "may" being the clause's (CR 603.5).
      -- Several raise Prompt.ChooseTargets offering each slot its targets plus
      -- its swaps. The change is mandatory once reached (Spellskite has no
      -- "may"), so an answer that is not an option, "unchanged" included,
      -- takes the first, Game.chooseAmong's posture. The Spellskite scenario
      -- answering its targets unchanged proves it.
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
            answer <- Game.choose (Prompt.ChooseTargets (Decide.deciderFor chooser gs) chooser oid asked)
            rebind (reaimDivisions chooser oid Map.empty) (if Foldable.elem answer options then answer else first)
      -- docs/decisions/whether-changing-the-target-keeps-one-target.md: each
      -- OPTION moves every slot to one recipient legal in all of them, matched
      -- by referent since two slots can tag it differently, with CR 115.7e's
      -- final set legal. So one slot is asked for them all. No option means
      -- nothing changes, a lone one is taken unasked, and an answer that is no
      -- option takes the first, as under One: the change is mandatory
      -- (Torchling's ruling of 2007-02-01). The count comparison is a
      -- REGRESSION FENCE: a spell targeting only one thing holds one target
      -- per slot. data/scenarios/target's Torchling and Silver Wyvern cases
      -- prove the rest.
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
            answer <- Game.choose (Prompt.ChooseTargets (Decide.deciderFor chooser gs) chooser oid (Map.singleton asked (1, Map.keysSet options)))
            let chosen = do
                  new <- Set.lookupMin =<< Map.lookup asked answer
                  Map.lookup new options
            rebind (changeDivisions chooser oid) (Maybe.fromMaybe first chosen)
      ChangeCount.Every | selection == CardSelection.AtRandom -> do
        let offer slot old = (Natural.length old, Set.toAscList (Target.inChooserRange source chooser gs (Set.filter named (Map.findWithDefault Set.empty slot fresh))))
            asked = Map.filter (\(n, offered) -> Natural.length offered >= n) (Map.mapWithKey offer current)
        drawn <- traverse (\(n, offered) -> fmap Set.fromList (Game.drawDistinct Prompt.RandomTarget n offered)) asked
        -- A slot redrawn onto its own targets is left out: changeDivisions
        -- refuses one, and with it every other slot. A REGRESSION FENCE.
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
              else Game.choose (Prompt.ChooseTargets (Decide.deciderFor chooser gs) chooser oid asked)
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

-- CR 115.7f: each re-aimed slot's new binding, "the original division can't be
-- changed": a target left standing keeps its part, and the parts of the
-- replaced targets go to the new ones -- each the same where they are equal, and
-- otherwise as the chooser hands them out (Prompt.ChooseDivision's Parts). A
-- `movable` target still in the final set stands in no place of its own (CR
-- 115.7e), so its part joins the ones handed out and it is handed one. An
-- answer that does not hand out exactly those parts reverses the whole re-aim,
-- chooseNewTargetsFor's reject-not-repair. An undivided slot binds its targets
-- alone.
--
-- CR 115.7a / 115.7d: targets change one by one, by the player the effect allows,
-- so which new target replaces which old one, and so takes its part, is that
-- player's (Goblin Flectomancer's ruling of 2006-02-01: "Each target is treated
-- individually"; Lutri's of 2020-04-17: "the division can't be changed, although
-- the targets receiving that damage still can"). CR 115.3 gives each new target
-- one part.
-- data/scenarios/divide's Redirect swapping Forked Lightning's parts proves it.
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
-- 2006-02-01: "Each target is treated individually ... changed to a different
-- legal target"). A target still in the final set therefore takes another's
-- part, never its own.
--
-- Which part each new target CAN take is read off directly: the part of any
-- old target other than itself, unless the two left over would then be one
-- target fixed in place. Where every new target can take just one, the division
-- is forced and taken unasked; otherwise Prompt.ChooseDivision hands out the
-- parts, and an answer no such bijection carries leaves every target unchanged,
-- reaimDivisions' reject-not-repair. Within one part's size the bijection is
-- free, so an answer is carried unless some size is held by one old target and
-- handed to that same target alone. An undivided slot binds its targets alone.
-- data/scenarios/divide's "goblin-flectomancer-hands-forked-lightning-s-first-
-- part-to-its-second-target" proves the forced division.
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
-- "choices made when casting or activating it (mode, targets, the value of X,
-- whether it was kicked ...)", replacing its own -- and has none when the
-- original is not on the stack, as Transcantation's ruling reads it ("it stops
-- having any targets"), which Parun.CopySpec's Transcantation cases prove.
-- CopyStackObject's arm carries the same decisions by copying the
-- whole object (CR 707.10); here the object stays, so the decisions are named:
-- every binding but the reserved ones that are the subject's own (its
-- controller, itself, its copy stamp), and the cast records rule 707.2 lists.
-- With no original on the stack it is Object.unannounced, which CR 608.2b's
-- Resolve.targetsAllIllegal reads.
-- Parun.CopySpec's "CR 707.2 a spell that becomes a copy of a Bolt" proves it.
acquireChoices :: Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Acquisition.Acquisition -> Maybe Object.Object -> Object.Object -> Object.Object
acquireChoices copiedSpell acquisition mOriginal subject =
  let own = Set.fromList [Binding.you, Binding.triggerSource, Binding.copySource, Binding.ownCopySource, Binding.turnedCopySource, Binding.upMergeSource, Binding.shownMergeSource, Binding.beneathShape]
      -- CR 700.2: a spell that is not modal has no mode to choose, so the copy
      -- of one from off the stack still resolves its text: the one selection
      -- the copied text forces (Modal.forcedSelection), where there is one.
      forced = Modal.forcedSelection (Set.fromList (fmap ModeIndex.MkModeIndex (take (Seq.length (Modal.Type.modes copiedSpell)) [0 ..]))) (Modal.Type.selection copiedSpell)
      decisions = maybe (maybe Map.empty (Binding.fromChoices Map.empty Nothing) forced) (\o -> Map.withoutKeys (Object.bindings o) own) mOriginal
   in subject
        { Object.bindings = Map.union (Map.restrictKeys (Object.bindings subject) own) decisions,
          Object.announcedX = mOriginal >>= Object.announcedX,
          Object.paidCosts = maybe Map.empty Object.paidCosts mOriginal,
          Object.chosen =
            (Object.chosen subject)
              { -- The opponents its gift costs were promised to, the paid costs' own
                -- record (CR 702.174a): the original's, noted for the abilities the
                -- subject now has (`acquisition`, CR 607.5), since rule 707.2 hands
                -- them on with the text that reads them.
                ObjectChoices.players = maybe Map.empty (\o -> Map.filter (not . Map.null) (Map.singleton acquisition (Map.findWithDefault Map.empty (Object.acquisition o) (ObjectChoices.players (Object.chosen o))))) mOriginal,
                -- The type a Behold cost chose (Behold.chosenType), likewise. The
                -- scenario "CR 707.2 a spell that becomes a copy of Celestial Reunion
                -- acquires the chosen type" is the proof.
                ObjectChoices.subtype = maybe Map.empty (\o -> maybe Map.empty (Map.singleton acquisition) (Map.lookup (Object.acquisition o) (ObjectChoices.subtype (Object.chosen o)))) mOriginal,
                -- The number a cost chose (CostComponent.ChooseQuality), likewise.
                -- The scenario "CR 707.2 a spell that becomes a copy of Liquid Fire
                -- acquires the chosen number" is the proof.
                ObjectChoices.number = maybe Map.empty (\o -> maybe Map.empty (Map.singleton acquisition) (Map.lookup (Object.acquisition o) (ObjectChoices.number (Object.chosen o)))) mOriginal
              },
          Object.boughtBack = Foldable.any Object.boughtBack mOriginal,
          -- The cards spliced onto the original (CR 601.2b), whose targets came
          -- over with the bindings. With no original on the stack the subject's
          -- own splice stands, a text change made to it (CR 702.47c). The
          -- scenario "CR 707.2 a spell that becomes a copy of a spliced spell
          -- acquires the spliced text" is the proof.
          Object.spliced = maybe (Object.spliced subject) Object.spliced mOriginal,
          Object.unannounced = Maybe.isNothing mOriginal,
          Object.castUsing = mOriginal >>= Object.castUsing,
          Object.castInstance = mOriginal >>= Object.castInstance
        }

-- CR 702.34a / 702.127a / 702.133a / 702.180a: the exile-as-it-leaves-the-stack
-- ability is the SPELL's own static ability, conditioned on its cast record, so
-- a spell that became a copy (CR 707.2) answers with the copied keywords and the
-- acquired record rather than the ones Parun.Engine.Cast armed at cast. Aftermath
-- asks where the spell was cast from, which is the subject's own history rather
-- than a copiable choice. Parun.CopySpec's "CR 707.2 a flashed-back spell that
-- becomes a copy of a Bolt" proves the disarm.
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

-- CR 400.7: the rule-702 keyword that minted this resolving ability, activated
-- or triggered, for Object.enteredUsing; resolvingMarks' read.
resolvingKeyword :: ObjectId.ObjectId -> GameState.GameState -> Maybe Keyword.Type.Keyword
resolvingKeyword resolving gs = case thisAbilitySource resolving gs of
  Just (Source.OfAbility minted) -> ActivatedAbility.keyword (ActivatedAbilitySource.ability minted)
  Just (Source.OfTrigger minted) -> TriggeredAbility.keyword (TriggeredAbilitySource.ability minted)
  _ -> Nothing

-- The carrier CR 707.9a's "this ability" points at: the RESOLVING object's own
-- Parun.Types.Source, since rule 602.2a and rule 603.3 both put the ability's text
-- on the stack object, so the words point at a value already in hand rather than
-- at a source that may have left (CR 113.7a).
--
-- The Source itself, unclassified: which of CR 113.3's arms carries an ability,
-- and which list it joins, is Projection.View.applyCopyException's to say, and it
-- says it by casing on the arm rather than on the ability.
thisAbilitySource :: ObjectId.ObjectId -> GameState.GameState -> Maybe Source.Source
thisAbilitySource resolving gs = fmap Object.source (Game.lookupObject resolving gs)

-- CR 113.2c / 707.9a: `armed`, a delayed ability `resolving` creates, with "this
-- ability" in its copy exceptions settled as the ability that creates it: the
-- printed paragraph is one ability, and the delayed one (CR 603.12's "when you
-- do") is no ability of the object. The settled ability's arms carry their text,
-- since the copy's own declarations no longer hold the names. A spell is no
-- ability to name, so its delayed ability is left as it is. The scenarios
-- aurora-shifter-copies-again-with-the-ability-it-kept and, for the carried
-- text, a-clone-of-aurora-shifter-s-copy-pays-and-copies-too prove it.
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

-- The name a conjure's candidate answers to, which is what Prompt.RandomCard
-- and Prompt.ChooseConjuredCard offer and what their answer is matched back
-- against. The FRONT face's (CR 712.6a): no printed spellbook holds a card with
-- a second face, and a conjure that named one outright would still be picked out
-- of a one-candidate list, which raises no prompt.
conjuredName :: Card.Type.Card -> CardName.CardName
conjuredName card = Face.name (NonEmpty.head (Card.Type.faces card))

-- CR 608.2d: can this clause's instructions not be carried out AT ALL on this
-- board? What the rule turns on is that "the player can't choose an option
-- that's illegal or impossible", so an option the engine offers has to be one
-- the rules leave to choose -- Resolve.exercises' printed "may" and
-- Resolve.chosenBranch's either-or are the two offers, and both consult this.
--
-- A CLASSIFICATION the consumers see as a Bool, never an identity: the case
-- lives beside applyOneEffect, this module being the one legitimate home of
-- `case effect of`, and Parun.Engine.Resolve reads only the answer.
--
-- ALL its effects and not any, clauseIsInert's shape: an option some of whose
-- instructions can happen is carried out as much as possible (CR 609.3) and is
-- still an option, so a clause is impossible only when every instruction in it
-- is -- effectIsImpossible says what that means for one instruction.
--
-- The exception is offersForbiddenAct's: an option holding a draw, a search, a
-- discard or a life exchange an effect forbids can't be chosen, whatever else it
-- holds. A draw that only FOLLOWS the choice ("then each player who does draws",
-- Turtles in Time) is no part of the option, and is written as a later clause.
--
-- An instruction acting only on what an EARLIER instruction of the same clause
-- binds is left out of that test, its fate being its definer's: Carth the
-- Lion's "you may reveal a planeswalker card from among them and put it into
-- your hand" moves nothing when the reveal found nothing. Parun.MassEffectSpec's
-- "CR 608.2d Carth the Lion's reveal is not offered without a planeswalker among
-- them" proves it. A PlayerRef naming no slot ("you") is no such read and
-- leaves the instruction dependent; one naming a slot is a read of its own, so
-- the instruction is weighed. Parun.MassEffectSpec's "CR 608.2d a GainControl to
-- you of a slot the reveal defines is dependent on it" proves the first half.
--
-- Nor does a choice of whom or what the rest acts on keep the clause possible
-- when nothing else in it is (onlyChooses): "you may have an opponent gain
-- control of it" offers the gift, not the choosing.
-- data/scenarios/vislor-turlough-killed-in-response-asks-for-no-opponent.json
-- proves it. Not where the rest acts on objects the choice names (Multiple
-- Choice's "a creature they control"), which can't be judged before it is made.
--
-- An EMPTY clause is not impossible, for the reason clauseIsInert gives.
clauseIsImpossible :: Feasibility.Feasibility -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
clauseIsImpossible = clauseIsImpossibleBarring (const False)

-- clauseIsImpossible for one seat a choice is put to, read with that seat alone
-- bound at `asSlot`: Binding.mayPlayers for a "may"'s accepter,
-- Binding.facingPlayers for an either-or's chooser. Where the seat has left the game, whoever answers for it (CR
-- 800.4g) can't choose what only it could do -- its own draw, search or token --
-- so an instruction for the departed to carry out is impossible too: the
-- departure scenario
-- cr-608-2d-a-dead-defending-player-s-own-draw-is-offered-to-nobody.
--
-- Not a tap, which falls to the controller
-- (docs/decisions/whether-another-player-may-choose-a-departed-players-tap.md).
clauseIsImpossibleFor :: SlotName.SlotName -> PlayerId.PlayerId -> Feasibility.Feasibility -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
clauseIsImpossibleFor asSlot seat asked resolving source controller legal gs =
  let accepting = Map.insert asSlot (Set.singleton (Recipient.ToPlayer seat)) legal
      departed pid = Foldable.notElem pid (Game.stillPlaying gs)
      doers effect = case effect of
        Effect.Tap _ -> []
        _ -> Slots.effectPlayerRefs effect
      gone ref = case decidersOf accepting resolving source controller gs ref of
        [] -> False
        named -> Foldable.all departed named
      barred effect = departed seat && Foldable.any gone (doers effect)
   in clauseIsImpossibleBarring barred asked resolving source controller accepting gs

-- clauseIsImpossible, with the instructions `barred` admits impossible as well.
clauseIsImpossibleBarring :: (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool) -> Feasibility.Feasibility -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
clauseIsImpossibleBarring barred asked resolving source controller legal gs clause =
  let effects = Foldable.toList (Clause.effects clause)
      definedBefore = List.scanl (\defined effect -> Set.union defined (Slots.boundSlots effect)) Set.empty effects
      readsOnly defined ref = case ref of
        ObjectRef.InSlot slot -> Set.member slot defined
        ObjectRef.FromAnywhere (FromAnywhere.MkFromAnywhere slot among _) -> Foldable.all (\x -> Set.member x defined) (slot : Foldable.toList among)
        ObjectRef.AllOf refs -> Foldable.all (readsOnly defined) refs
        _ -> False
      -- What the instruction acts on: Effect.Designate names it by a bare slot,
      -- which is no ObjectRef.
      actedOn effect = case effect of
        Effect.Designate (Designate.MkDesignate _ slot _) -> [ObjectRef.InSlot slot]
        _ -> Slots.effectObjectRefs effect
      dependent defined effect =
        let refs = actedOn effect
         in not (Foldable.null refs) && Foldable.all (Map.null . Slots.playerRefSlots) (Slots.effectPlayerRefs effect) && Foldable.all (readsOnly defined) refs
      weighed = zip definedBefore effects
      noneCanHappen = Foldable.all ((\effect -> barred effect || effectIsImpossible asked resolving source controller legal gs effect) . snd) :: [(Set.Set SlotName.SlotName, Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))] -> Bool
      independent = filter (\(defined, effect) -> not (dependent defined effect)) weighed
      acting = filter (not . onlyChooses . snd) weighed
      -- An attach reads its slots bare too: Kudzu's "a land of their choice".
      -- Not AttachTarget's, whose arm answers False for an unfilled slot.
      actsOnSlots effect = case effect of
        Effect.Attach {} -> [Slots.slotsOf effect]
        Effect.AttachAsThoughCreature {} -> [Slots.slotsOf effect]
        Effect.AttachBound {} -> [Slots.slotsOf effect]
        Effect.AttachAll {} -> [Slots.slotsOf effect]
        _ -> fmap Slots.objectRefSlots (actedOn effect)
      actsOnChosen defined = Foldable.any (Foldable.any (\slot -> Set.member slot defined) . Map.keys) . actsOnSlots
   in Foldable.any (offersForbiddenAct resolving source controller legal gs) effects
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
-- whatever else the option holds, where CR 609.3 would have the rest carried
-- out? Asked of a dependent instruction too, the answer turning on the players
-- alone.
--
-- A draw by players who can't draw: CR 121.3 and 121.3a say the choice to draw
-- can't be taken.
-- data/scenarios/cant-draw/cr-121-3-a-player-who-can-t-draw-is-not-offered-a-discard-and-draw.json
-- proves it.
--
-- A search of libraries that can't be searched: "you can't choose to search, so
-- you won't shuffle" (Leonin Arbiter's ruling of 2011-01-01), the shuffle being
-- possible. data/scenarios/corpse-connoisseur-under-leonin-arbiter-is-not-offered-its-search.json
-- proves it.
--
-- A discard that can't be made: "you can't take that option" (Tamiyo, Collector
-- of Tales' ruling of 2019-05-03), the draw beside it being possible.
-- data/scenarios/cr-608-2d-tamiyo-collector-of-tales-is-not-offered-an-opponents-raphaels-technique.json
-- proves it.
--
-- A loop offers what its body does, once per member: "for each of those
-- permanents, you may search" (Clarion Ultimatum).
-- data/scenarios/clarion-ultimatum-under-leonin-arbiter-is-not-offered-its-search.json
-- proves it.
--
-- A life exchange that can't happen (CR 119.7-8): what follows it is
-- conditional on it.
-- data/scenarios/mister-negative-barred-exchange-draws-nothing.json proves it.
offersForbiddenAct :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
offersForbiddenAct resolving source controller legal gs effect =
  let forbidden = effectIsImpossible Feasibility.AsOption resolving source controller legal gs effect
   in case effect of
        Effect.Draw {} -> forbidden
        Effect.Search {} -> forbidden
        Effect.Discard {} -> forbidden
        Effect.ExchangeLifeTotals {} -> forbidden
        Effect.ForEach loop -> Foldable.any (offersForbiddenAct resolving source controller legal gs) (Children.loopBodies loop)
        _ -> False

-- clauseIsImpossible's per-opcode half: the CR 608.2d question one instruction
-- at a time.
--
-- Impossible means the instruction NAMES its subjects and not one of them can
-- undergo it, so nothing at all happens. An instruction naming NOBODY is not
-- impossible, unless what names nobody is a slot already bound (`emptied`) --
-- an empty sweep is vacuously carried out (CR 609.3), and that is
-- also what keeps a slot a sibling effect of the same clause will define (Carth
-- the Lion's Reveal then MoveToZone) from reading as impossible while it is
-- still unbound. Two exceptions. A copy of an earlier clause's slot naming
-- nothing (Effect.CopyStackObject's arm): "copy the spell" names one object, and
-- with none there is nothing to choose. And an Attach, AttachBound or AttachAll
-- with no mover or no destination, a sibling yet to fill its slot being possible
-- itself or a choice clauseIsImpossible sees it acts on: the scenario
-- cr-608-2d-ajani-s-chosen-offers-no-attach-for-a-cat-hallowed-moonlight-exiled
-- proves it. Drawing from an empty library is not impossible either (CR 121.3),
-- nor is a library search that would find nothing (CR 701.23b, 701.23g). Six arms ask
-- more than "nothing at all happens": Effect.Mill, because rule 701.17b states
-- the whole comparison itself, Effect.Draw under a limit, because rule 121.2b does, and a counted
-- discard, sacrifice, or choice from a graveyard or outside the game, where an instruction to give up N
-- things is not an option for a player holding fewer (The Mimeoplasm's
-- 2011-09-22 ruling, "You can't choose to exile just one creature card").
--
-- Exhaustive with no wildcard, ownSlotsAreExhaustive's shape and for its reason:
-- a new opcode must answer here. Each arm below mirrors the read its
-- applyOneEffect arm performs, so the offer and the execution cannot disagree.
-- An arm answering False is one whose instruction always does something, or
-- one no printed "may" reaches.
-- Exhaustive, not over Parun.Engine.Children: a classification, every arm judged by someone reading it.
effectIsImpossible :: Feasibility.Feasibility -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
effectIsImpossible asked resolving source controller legal gs effect =
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      -- A slot some binding fills, as against one a sibling effect of this
      -- clause has yet to define.
      bound slot = Map.member slot legal || Map.member slot (Slots.slotBindings resolving gs)
      -- CR 608.2b / 702.26b: a bound slot whose objects are all illegal targets
      -- or phased out. data/scenarios/gogo-mysterious-mime-phased-out-in-response-boosts-nothing.json
      -- proves it.
      emptied ref = case ref of
        ObjectRef.InSlot slot -> bound slot && Foldable.null (Slots.objectRefObjects legal resolving controller source gs ref)
        _ -> False
      -- The arms' own reads: the ref's slot is emptied; or it names something,
      -- and frozenAffected, narrowed by `keep`, leaves none of it, or the
      -- duration Expiry.arm stores, if one is stated, has not begun.
      --
      -- Unprinted: a duration a later instruction of the resolution would begin
      -- (CR 611.2b) needs that instruction foreseen here; asked as of now, the
      -- offer is withheld.
      noneCanBeHeld keep duration ref =
        let named = Slots.objectRefObjects legal resolving controller source gs ref
            held = keep (frozenAffected gs named)
            neverStarts stated = Foldable.all Expiry.unbegun (Expiry.arm (Just resolving) legal controller source stated gs)
         in emptied ref || (not (Foldable.null named) && (Foldable.null held || Foldable.any neverStarts duration))
      noneCanChangeLife prohibits ref =
        let named = Slots.playerRefPlayers legal resolving source controller gs ref
         in not (Foldable.null named) && Foldable.all (\pid -> prohibits pid gs) named
      nothingTurnsOver ref =
        let named = Slots.objectRefObjects legal resolving controller source gs ref
         in not (Foldable.null named) && not (Foldable.any (turnsOver (Projection.projectAll gs) resolving gs) named)
      -- Effect.Tap's and Effect.Untap's arms: the sweep names at least one
      -- permanent and none of them is one the instruction `can` act on.
      isIn state = (== Just state) . fmap Object.tapped . flip Game.lookupObject gs
      noneNamed can ref =
        let named = Slots.objectRefObjects legal resolving controller source gs ref
         in not (Foldable.null named) && not (Foldable.any can named)
      -- CR 608.2d for the refs that ASK rather than read: a chosen card or
      -- permanent is an instruction to choose one, and an empty pool leaves
      -- nothing to choose. Each pool is its asking arm's own read
      -- (chooseCardsInHand, chosenCardsInGraveyard,
      -- chooseCardFromAmong, chosenPermanents), and a random card in hand is the
      -- same pick with randomness choosing; a ref naming no chooser, a choice
      -- the empty answer satisfies, and every ref that reads, answers False.
      -- An object `can` refuses is no option.
      choosesFromNothing = choosesFromNone (const True)
      choosesFromNone can ref = case ref of
        ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand player filter_ count _) ->
          let choosers = handChoosers legal resolving source controller gs player
           in mustPick count && not (Foldable.null choosers) && Foldable.all (\pid -> not (Foldable.any can (Slots.handCardsOf context gs pid filter_))) choosers
        -- randomCards' pool over a hand: Pillaging Horde's "unless you discard a
        -- card at random" over an empty hand (CR 118.3, 118.12a), which the
        -- scenario "CR 118.3 Pillaging Horde is sacrificed over an empty hand"
        -- proves. A seek over an empty library falls through to False, its answer
        -- before the hand and library refs were one.
        ObjectRef.RandomCard (RandomCard.MkRandomCard HiddenZone.Hand player filter_ _) ->
          let holders = handChoosers legal resolving source controller gs player
           in not (Foldable.null holders) && Foldable.all (\pid -> not (Foldable.any can (Slots.handCardsOf context gs pid filter_))) holders
        ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard chooser scope filter_ count _ _) ->
          let scoped = Target.zoneScopePlayers (Plane.rangePerspective source controller gs) (Just controller) legal scope gs
              eachScopedEmpty = not (Foldable.null scoped) && Foldable.all (\pid -> not (Foldable.any can (Slots.graveyardCardsOf context gs pid filter_))) scoped
           in mustPick count && case chooser of
                -- Short of the count, not merely empty: The Mimeoplasm's ruling,
                -- and CR 118.3 for Nefarious Lich's "exile that many cards from
                -- your graveyard instead. If you can't", which the scenarios
                -- under data/scenarios/nefarious-lich prove.
                Chooser.TheController -> fewerThan count (filter can (graveyardCards context legal source controller gs scope filter_))
                Chooser.EachInScope -> eachScopedEmpty
                Chooser.TheControllerInEach -> eachScopedEmpty
                Chooser.BoundInSlot _ -> False
        ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong slot filter_ count _ _ _ _ _ _ _ _) ->
          mustPick count && maybe False (not . Foldable.any can . choosableFromAmong legal resolving controller source gs filter_ . stillPresent gs) (boundMembers legal resolving slot gs)
        ObjectRef.ChosenPermanents choice -> mustPick (ChosenPermanents.count choice) && not (Foldable.any can (Slots.chosenCandidates legal resolving controller source gs choice))
        -- Only when no member names anything: a read always might.
        ObjectRef.AllOf refs -> Foldable.all (choosesFromNone can) refs
        _ -> False
      -- The subject named, and no host Objects.attachTarget could choose moves it.
      hostsMoveNothing (AttachTarget.MkAttachTarget slot filter_) = case Slots.legalOne slot legal >>= Recipient.objectOf of
        Just subject -> Foldable.null (Attach.movable subject (Attach.hostsFor context subject filter_ gs) gs)
        Nothing -> False
      -- No pairing moves anything, there being none where either side names
      -- nothing: a target gone illegal, a token an earlier clause didn't make.
      movesNothing legality movers destinations = not (anyMoves legality movers destinations gs)
      -- A read that names objects, none of them exchangeable.
      namesOnlyTheGone ref =
        let named = Slots.objectRefObjects legal resolving controller source gs ref
         in not (Foldable.null named) && not (Foldable.any (\x -> exchangeable x gs) named)
      positive quantity = maybe False (> 0) (Quantity.evaluateFor viewOf context gs resolving source quantity)
      -- An exact count of at least one; "up to" is satisfied by the empty answer.
      mustPick count = case count of
        HowMany.Exactly quantity -> positive quantity
        HowMany.UpTo _ -> False
      -- An exact count the pool cannot fill.
      fewerThan count pool = case count of
        HowMany.Exactly quantity -> maybe False (> List.genericLength pool) (Quantity.evaluateFor viewOf context gs resolving source quantity)
        HowMany.UpTo _ -> False
   in case effect of
        -- Every clause names recipients, none of which can be dealt damage now:
        -- Channel Harm's optional rider, its target gone or no longer a
        -- creature since the shield was made (CR 120.1a). A player always takes
        -- damage, so one named keeps it possible.
        Effect.DealDamage payload ->
          let undamageable = Maybe.isNothing . Damage.damageRecipient gs
              onlyUndamageable part =
                let named = objectRefRecipients legal resolving controller source gs (DamagePart.ref part)
                 in not (Foldable.null named) && Foldable.all undamageable named
           in not (Foldable.null (DealDamage.parts payload)) && Foldable.all onlyUndamageable (DealDamage.parts payload)
        -- CR 701.14b: a fight short of either side is none, fightSides being the
        -- arm's own read. T'Pring, Never Parted's "you may have the chosen
        -- creatures fight each other", proved by
        -- data/scenarios/tpring-never-parted-draws-nothing-when-a-target-is-gone.json.
        Effect.Fight payload ->
          let (firsts, seconds) = fightSides resolving legal payload gs
           in Foldable.all bound [Fight.first payload, Fight.second payload] && (Foldable.null firsts || Foldable.null seconds)
        -- Cloak of Confusion's "you may have it assign no combat damage" and Orcish
        -- Squatters' "you may gain control" (GainControl's arm): neither can be had
        -- of what has gone, nor for a duration that cannot begin (CR 611.2b).
        Effect.ModifyTarget (ModifyTarget.MkModifyTarget duration _ ref _) -> noneCanBeHeld id (Just duration) ref
        Effect.ChangeText {} -> False
        Effect.AddMana {} -> False
        Effect.Firebend {} -> False
        Effect.ActivateManaAbilities {} -> False
        Effect.MoveMana {} -> False
        -- CR 101.2 / 608.2d: nobody can choose a search an effect forbids. Only
        -- where the library is the one place named: the search arm still looks
        -- through any other, as data/scenarios/
        -- goldmane-griffin-under-leonin-arbiter-still-finds-in-the-graveyard.json
        -- proves.
        --
        -- Naming no library, it is a card's "put" from a hand or graveyard
        -- rather than a search (CR 701.23b), so one that must take a card is
        -- impossible where none matches or none that does can enter (mayBePut). The
        -- scenarios
        -- cr-608-2d-nahiri-the-lithomancer-offers-no-equipment-from-an-empty-hand-and-graveyard
        -- and cr-608-2d-dread-tiller-under-worms-of-the-earth-offers-no-put
        -- prove them. Not judged where the filter reads a slot a sibling
        -- instruction has yet to bind, a regression fence: Nissa of Shadowed
        -- Boughs binds her number of lands a clause ahead.
        Effect.Search payload ->
          let named = Slots.playerRefPlayers legal resolving source controller gs
              pairs = do
                searcher <- named (Search.searcher payload)
                owner <- case Search.owner payload of
                  PlayerRef.Candidate -> [searcher]
                  ref -> named ref
                pure (searcher, owner)
              forbidden (searcher, owner) = PlayerEffect.prohibitsSearching searcher owner controller gs
              puttable searcher oid = Filter.matches context (Projection.viewOfObject oid gs) (Search.filter payload) && mayBePut resolving source controller legal (Search.zones payload) (Search.destination payload) (Search.under payload) searcher oid gs
              nothingToPut (searcher, owner) = Foldable.all (\zone -> not (Foldable.any (puttable searcher) (Game.cardsIn zone owner gs))) (Search.zones payload)
              mustPut = not (Search.upTo payload) && Foldable.any positive (Search.quantity payload)
              judged = Foldable.all bound (Map.keys (Slots.filterSlotsOf (Search.filter payload)))
           in not (Search.outsideTheGame payload)
                && not (Foldable.null pairs)
                && if Set.member Zone.Library (Search.zones payload)
                  then Search.zones payload == Set.singleton Zone.Library && Foldable.all forbidden pairs
                  else mustPut && judged && Foldable.all nothingToPut pairs
        Effect.ExileAllGraveyards {} -> False
        Effect.RestartGame {} -> False
        Effect.ControlPlayerNext {} -> False
        Effect.ControlPlayerThisResolution {} -> False
        -- CR 702.12b: nothing named or to choose from can be destroyed. A
        -- regeneration or umbra armor replaces the destruction (CR 701.8c), so
        -- it stays an option.
        -- data/scenarios/cr-702-12b-floral-spuzzem-isn-t-offered-an-indestructible-artifact.json
        -- proves it. An "all" destroys all it can, here none:
        -- docs/decisions/whether-destroying-all-of-only-indestructible-permanents-can-be-chosen.md.
        Effect.Destroy (Destroy.MkDestroy ref _ _ _ _) ->
          let can oid = not (Foldable.null (Event.doomedAmong gs gs [oid]))
           in case ref of
                ObjectRef.EachMatching _ -> False
                ObjectRef.AttachedToBound _ -> False
                _ -> choosesFromNone can ref || noneNamed can ref
        -- CR 608.2d / 701.21a: nothing this resolution can have sacrificed, named
        -- or to choose from (The Master, Multiplied; Assault Suit), so no "if you
        -- do" pays off. The ogre-head-helm-offers-no-sacrifice and
        -- birthing-ritual-offers-no-sacrifice scenarios prove both.
        Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect ref sacrificer _ _) ->
          let can oid = sacrificeable sacrificer resolving source controller oid gs
           in choosesFromNone can ref || noneNamed can ref
        -- CR 701.3b: an attach to a fixed destination where no move would do
        -- anything -- the Equipment destroyed or animated in response (CR
        -- 301.5c), or already on that host
        -- (docs/decisions/whether-an-attach-to-the-host-it-is-already-on-can-be-chosen.md).
        -- The movers and destinations are the executing arms' own reads, judged
        -- by Event.attach's Attach.moveFor. data/scenarios/magitek-scythe's
        -- "offers no attach" scenarios prove Attach, and data/scenarios/aura's
        -- "sigarda-s-aid-offers-no-attach" AttachBound; AttachAsThoughCreature
        -- is a regression fence, no printed "may" in data/cards reaching it.
        Effect.Attach slot ->
          movesNothing Attach.attachmentFor [source] (Slots.attachDestinations slot resolving legal gs)
        Effect.AttachAsThoughCreature slot -> movesNothing Attach.attachmentAsThoughCreature [source] (Maybe.maybeToList (Slots.legalOne slot legal))
        -- CR 701.3b with the destination chosen on resolution: the subject named and
        -- no candidate the executing arm offers (Attach.movable) moves it, none at
        -- all being CR 609.3's nothing. The scenario
        -- auriok-survivors-destroyed-in-response-offers-no-attach proves
        -- AttachTarget; AttachTargetToEach is a regression fence, no printed "may"
        -- in data/cards reaching it.
        Effect.AttachTarget attach -> hostsMoveNothing attach
        Effect.AttachTargetToEach attach -> hostsMoveNothing attach
        Effect.AttachBound (AttachBound.MkAttachBound subject destination) ->
          movesNothing Attach.attachmentFor (Slots.objectRefObjects legal resolving controller source gs (ObjectRef.InSlot subject)) (Slots.attachDestinations destination resolving legal gs)
        -- The group's twin, over Objects.attachAll's movers and destinations. A
        -- chosen group is weighed one candidate at a time: Filter.CanHostSubject
        -- admits at least as much for a part as for the whole, so a lone candidate
        -- reaches every destination any choice could. data/scenarios/aura's "CR
        -- 608.2d Battlefield Improvisation offers no attach with every Equipment
        -- already on the target" proves it, and
        -- resolute-strike-offers-no-attach-with-no-equipment that no candidate is
        -- no option.
        Effect.AttachAll (AttachAll.MkAttachAll ref filter_) ->
          let groups = case ref of
                ObjectRef.ChosenPermanents choice -> fmap pure (Slots.chosenCandidates legal resolving controller source gs choice)
                _ -> [Slots.objectRefObjects legal resolving controller source gs ref]
           in not (Foldable.any (\movers -> groupAttaches legal resolving source controller filter_ movers gs) groups)
        -- CR 701.3d: the sweep names at least one permanent and none of them is
        -- attached to anything, so there is nothing to move away (Akiri, Fearless
        -- Voyager's "you may unattach"). A regression fence: no printed "may" in
        -- data/cards reaches it.
        Effect.Unattach ref ->
          let named = Slots.objectRefObjects legal resolving controller source gs ref
           in not (Foldable.null named) && Foldable.all ((== Just Nothing) . fmap Object.attachedTo . flip Game.lookupObject gs) named
        -- CR 608.2d: nothing named or to choose from that the executing arm could
        -- move -- each has changed zones (CR 400.7), can't be exiled (CR
        -- 101.2) or can't enter the battlefield (canEnter). The
        -- academy-rector-offers-no-exile, king-macar-the-gold-cursed-makes-no-gold
        -- and entry-restriction/cr-608-2d-deeproot-wayfinder-under-worms-offers-no-return
        -- scenarios prove the three.
        Effect.MoveToZone (MoveToZone.MkMoveToZone ref zone riders _ _ _ _ _) ->
          let able oid = case zone of
                Zone.Battlefield -> canEnter resolving source controller legal riders oid gs
                Zone.Exile -> mayBeActedOn CausedAct.Exile resolving source controller oid gs
                _ -> True
              can oid = Maybe.isJust (Game.lookupObject oid gs) && able oid
           in choosesFromNone can ref || noneNamed can ref
        -- CR 121.3's second sentence and CR 121.2b: a player an effect says can't
        -- draw can't choose an offered draw, nor one of more cards than a limit
        -- leaves. The drawers are the executing arm's own read.
        -- data/scenarios/cant-draw's "is not offered" scenarios prove both. An
        -- amount not yet known counts as one card, and one known to be zero is no
        -- draw to forbid:
        -- docs/decisions/whether-a-player-who-cant-draw-may-choose-to-draw-zero-cards.md.
        Effect.Draw (Draw.MkDraw ref quantity _ _ _ _) ->
          let drawers = Slots.playerRefPlayers legal resolving source controller gs ref
              offered = maybe 1 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs resolving source quantity)
           in offered > 0 && not (Foldable.null drawers) && Foldable.all (\drawer -> PlayerEffect.prohibitsMore LimitedAct.Draw offered drawer gs) drawers
        -- CR 701.17b: "a player can't mill a number of cards greater than the number
        -- of cards in their library. If given the choice to do so, they can't choose
        -- to take that action." The rule states the whole comparison and not merely
        -- the empty library, so this is the one opcode whose impossibility is not the
        -- shared "nothing at all happens" test. Not CR 121.3's carve-out either --
        -- that one is for drawing alone. The millers and the per-miller amount are the
        -- executing arm's own reads.
        Effect.Mill (Mill.MkMill ref quantity _ _) ->
          let millers = Slots.playerRefPlayers legal resolving source controller gs ref
              beyondLibrary pid = case evaluateForRecipient viewOf context gs resolving source pid quantity of
                Just n | n > 0 -> n > List.genericLength (Game.cardsIn Zone.Library pid gs)
                _ -> False
           in not (Foldable.null millers) && Foldable.all beyondLibrary millers
        -- A hand sweep over an empty hand may still be revealed:
        -- docs/decisions/whether-a-player-may-reveal-an-empty-hand.md.
        Effect.Reveal (Reveal.MkReveal ref _ _) -> choosesFromNothing ref
        -- CR 608.2d: fewer cards out there than the count, The Mimeoplasm's reading:
        -- docs/decisions/whether-a-player-may-choose-to-reveal-more-cards-than-they-have-outside-the-game.md.
        Effect.FromOutsideTheGame payload -> Event.outsideFallsShort payload source controller gs
        Effect.ExileThisSpell {} -> False
        Effect.LookAt (LookAt.MkLookAt ref _ _) -> choosesFromNothing ref
        Effect.Arrange {} -> False
        Effect.Scry {} -> False
        Effect.Surveil {} -> False
        Effect.Fateseal {} -> False
        -- CR 701.30 states no precondition: a player with an empty library clashes
        -- anyway, revealing nothing, so nothing here refuses the instruction.
        Effect.Clash {} -> False
        Effect.AsYouCascade {} -> False
        Effect.Explore {} -> False
        Effect.Connive {} -> False
        -- CR 101.2 / 608.2d: nothing this resolution can cause to be discarded,
        -- named or to choose from (Tamiyo, Collector of Tales' ruling of
        -- 2019-05-03, "you can't take that option"). A sweep matching none is the
        -- naming-nobody case:
        -- docs/decisions/whether-a-player-who-cant-be-made-to-discard-may-choose-to-discard-an-empty-hand.md.
        Effect.Discard (Discard.These (TheseDiscard.MkTheseDiscard ref _)) ->
          let can oid = mayBeActedOn CausedAct.Discard resolving source controller oid gs
           in choosesFromNone can ref || noneNamed can ref
        -- CR 107.1c: zero is a legal answer, so no hand makes it impossible.
        Effect.Discard (Discard.AnyNumber {}) -> False
        Effect.Discard (Discard.Counted (CountedDiscard.MkCountedDiscard ref quantity _ _)) ->
          -- CR 701.9a: the victims are the players the reference names, read through
          -- playerRefPlayers as the executing arm reads them, and the amount is read
          -- per victim because a card may count something about them.
          -- Short of the count is impossible, not merely an empty hand: Thrilling
          -- Discovery's "you may discard two cards" over a one-card hand is
          -- Parun.ResolveSpec's "CR 608.2d Thrilling Discovery's discard of two is not
          -- offered over a one-card hand". Only the cards this resolution can cause
          -- to be discarded count (CR 101.2), the executing arm's read: the scenario
          -- cr-608-2d-tamiyo-collector-of-tales-is-not-offered-an-opponents-curse-of-chaos.
          let victims = Slots.playerRefPlayers legal resolving source controller gs ref
              shortHanded victim = case evaluateForRecipient viewOf context gs resolving source victim quantity of
                Just n | n > 0 -> n > List.genericLength (causable CausedAct.Discard victim resolving source controller gs (Game.cardsIn Zone.Hand victim gs))
                _ -> False
           in not (Foldable.null victims) && Foldable.all shortHanded victims
        -- CR 101.2 / 608.2d, and CR 119.7 for a gain. The prohibition is asked, not
        -- whether the amount ends at 0: a gain only replaced with nothing can still
        -- be chosen (Invigorate's ruling of 2020-08-07). The loss is
        -- docs/decisions/whether-a-player-may-choose-a-loss-of-life-that-cannot-happen.md.
        Effect.LoseLife payload -> noneCanChangeLife (PlayerEffect.prohibitsLosingLife (LifeLoss.cause payload)) (LifeLoss.player payload)
        Effect.GainLife payload -> noneCanChangeLife PlayerEffect.prohibitsGainingLife (PlayerQuantity.player payload)
        Effect.ExchangeLifeTotals payload -> Maybe.isNothing (lifeExchange controller legal gs (LifeExchange.sides payload))
        Effect.ExchangeValues {} -> False
        -- CR 701.12f: an exchange with an empty zone still happens.
        Effect.ExchangeZones {} -> False
        -- CR 701.12a: either side naming nothing it can exchange stops both -- a
        -- source that has left the battlefield or phased out is not exchangeable,
        -- and a hand holding no card the filter admits offers nothing to exchange it
        -- with (CR 702.65b).
        Effect.ExchangeCardZones (ExchangeCardZones.MkExchangeCardZones one other) -> Foldable.any (\ref -> choosesFromNothing ref || namesOnlyTheGone ref) [one, other]
        -- CR 119.5: reaching the total is a gain or a loss, either of which can be
        -- forbidden.
        Effect.SetLifeTotal (PlayerQuantity.MkPlayerQuantity ref quantity) ->
          let named = Slots.playerRefPlayers legal resolving source controller gs ref
              barred pid = Maybe.fromMaybe False $ do
                total <- evaluateForRecipient viewOf context gs resolving source pid quantity
                life <- Player.life <$> Map.lookup pid (GameState.players gs)
                pure (barsLifeChange gs pid (total - life))
           in not (Foldable.null named) && Foldable.all barred named
        -- CR 608.2d: never impossible. Every player the reference can name is one
        -- Game.stillPlaying answered, and a target who has already left the game is an
        -- illegal target CR 608.2b drops before this is asked.
        Effect.LoseGame {} -> False
        Effect.WinGame {} -> False
        Effect.DrawGame {} -> False
        Effect.ReverseTurnOrder {} -> False
        Effect.RedistributeLifeTotals {} -> False
        Effect.IncreaseSpeed {} -> False
        Effect.DecreaseSpeed {} -> False
        Effect.Create {} -> False
        Effect.Conjure {} -> False
        Effect.CreateCopy {} -> False
        -- The SUBJECT alone: a departed original is still copied, off CR 608.2h's
        -- last known information (Renegade Doppelganger's ruling of 2010-06-15),
        -- where a departed subject is no object to change (CR 400.7).
        -- data/scenarios/gogo-mysterious-mime-killed-in-response-boosts-nothing.json
        -- proves it.
        Effect.BecomeCopy payload -> noneCanBeHeld id (BecomeCopy.duration payload) (BecomeCopy.subject payload)
        -- CR 608.2d: a slot naming nothing to copy, copyStackSubjects being the
        -- arm's own read -- Psychic Rebuttal's "the spell countered this way" when
        -- the spell could not be countered. A sweep stays vacuously carried out.
        -- data/scenarios/psychic-rebuttal-copies-nothing-when-the-spell-is-not-countered
        -- proves it.
        Effect.CopyStackObject (CopyStackObject.MkCopyStackObject ref _ _ _ _ _ _) -> case ref of
          ObjectRef.InSlot _ -> Foldable.null (copyStackSubjects legal resolving controller source gs ref)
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
        -- CR 101.2 / 122.6: every permanent named refuses every kind offered it,
        -- or is gone. data/scenarios/counter-restriction's "CR 608.2d Sphinx-Bone
        -- Wand's counter is not offered under Solemnity" proves the first, and
        -- data/scenarios/sphinx-bone-wand-destroyed-in-response-is-offered-no-counter-and-deals-no-damage.json
        -- the second.
        Effect.PutCounters put ->
          let nothingLands (PutCountersPart.MkPutCountersPart kind alternatives quantity ref) =
                let can = takesAnyOf gs (kind : alternatives)
                 in positive quantity && (noneNamed can ref || choosesFromNone can ref)
           in Foldable.all nothingLands (PutCounters.parts put)
        Effect.Divide {} -> False
        -- CR 122.1 / 608.2d: permanents bearing none of the kind, or none that can
        -- be removed (CR 101.2), or gone, have none of them to lose. A ref naming nothing stays open, the arm's no-op.
        -- data/scenarios/verazol-killed-in-response-offers-no-counters-to-remove-and-copies-nothing.json
        -- proves the second.
        Effect.RemoveCounters (RemoveCounters.MkRemoveCounters kind quantity ref _) -> case Slots.objectRefObjects legal resolving controller source gs ref of
          [] -> False
          targets -> case Quantity.evaluateFor viewOf context gs resolving source quantity of
            Just n | n > 0 -> Foldable.null (carrying gs kind targets)
            _ -> False
        -- CR 608.2d: "remove three" is not an option where fewer are there. "Up to"
        -- and "any number" always are, none being an answer, and "all" takes what
        -- is there. A player the slot names counts too (CR 122.1), which the
        -- scenario etched-slith-removes-the-chosen-kind-of-counter-from-an-opponent
        -- proves.
        Effect.RemoveCountersAmong (RemoveCountersAmong.MkRemoveCountersAmong count fromRef which _) -> case count of
          RemovalCount.Exactly quantity -> case Quantity.evaluateFor viewOf context gs resolving source quantity of
            Just n | n > 0 -> toInteger (Foldable.sum (fmap Foldable.sum (removableAmong gs which (Slots.objectRefObjects legal resolving controller source gs fromRef))) + Foldable.sum (fmap Foldable.sum (removableFromPlayers gs legal which fromRef))) < n
            _ -> False
          RemovalCount.UpTo _ -> False
          RemovalCount.AnyNumber -> False
          RemovalCount.All -> False
        -- CR 122.5: every pair the move names fails one of the rule's
        -- impossibilities, so no counter can cross. The pair guard and the movable
        -- kinds are the executing arm's own (movablePair, movableCounters), and
        -- kindsCanCross mirrors its per-MovedKinds reads. A slot naming nothing, as a
        -- phased-out self does (CR 702.26b), leaves no pair; a chooser's ref answers
        -- nothing here for another reason (objectRefObjects) and stays open.
        Effect.MoveCounters (MoveCounters.MkMoveCounters fromRef kinds _ toRef) ->
          let named = Slots.objectRefObjects legal resolving controller source gs
              pairs = do
                from <- named fromRef
                to <- named toRef
                pure (from, to)
              crosses (from, to) = movablePair gs from to && kindsCanCross gs from to kinds
              emptySlot ref = case ref of
                ObjectRef.InSlot _ -> Foldable.null (named ref)
                _ -> False
           in Foldable.any emptySlot [fromRef, toRef] || (not (Foldable.null pairs) && not (Foldable.any crosses pairs))
        -- Effect.PutCounters' reading over the kinds that would cross. The
        -- scenario "CR 608.2d Captain Marvel, named by Suncleanser, is not offered
        -- counters" proves it.
        Effect.PutCountersFrom (PutCountersFrom.MkPutCountersFrom fromSlot kind ref _) ->
          let kinds = Map.keys (countersHad viewOf resolving legal gs fromSlot kind)
           in not (Foldable.null kinds) && noneNamed (takesAnyOf gs kinds) ref
        Effect.PutCounterOfEachKind {} -> False
        -- CR 101.2 / 122.1: no player named can get any kind they would be given.
        -- data/scenarios/counter-restriction's "CR 608.2d Synth Eradicator's energy
        -- is not offered under Solemnity" proves it.
        Effect.GainPlayerCounters gain ->
          let given = do
                pid <- Slots.playerRefPlayers legal resolving source controller gs (PlayerCounters.player gain)
                PlayerCountersPart.MkPlayerCountersPart kind quantity <- Foldable.toList (PlayerCounters.parts gain)
                Monad.guard (maybe True (> 0) (evaluateForRecipient viewOf context gs resolving source pid quantity))
                pure (pid, kind)
           in not (Foldable.null given) && Foldable.all (\(pid, kind) -> PlayerEffect.prohibitsCounters pid kind gs) given
        Effect.RemovePlayerCounters {} -> False
        Effect.PayAny {} -> False
        Effect.ChooseNumber {} -> False
        Effect.BindAmount {} -> False
        Effect.BindPlayers {} -> False
        -- CR 608.2d: Effect.MoveToZone's reading, what is bound being what the
        -- option's later instructions act on. The scenario
        -- turntimber-symbiosis-is-not-offered-without-a-creature-card proves it,
        -- and turntimber-symbiosis-is-not-offered-under-grafdiggers-cage the act.
        Effect.BindObjects (BindObjects.MkBindObjects ref _ act) -> choosesFromNone (\oid -> Foldable.all (\x -> mayBePickedFor x legal resolving source controller oid gs) act) ref
        Effect.BindLeaders {} -> False
        -- CR 701.26a: "only untapped permanents can be tapped", and CR 101.2's
        -- can't-become-tapped (Event.tapPermitted), both of which Parun.Engine.Event.Core.tap
        -- enforces, so a sweep none of whose permanents may be tapped taps nothing. The
        -- scenario ood-sphere-s-goaded-creature-is-not-offered-twiddle-s-impossible-tap
        -- proves the second.
        Effect.Tap (Tap.MkTap ref _ _) -> noneNamed (\oid -> isIn TapState.Untapped oid && Event.tapPermitted TapCause.OtherTap oid gs) ref
        -- CR 701.26b and 101.2, tap's mirror and Parun.Engine.Event.Propose.proposeUntap's
        -- own guard. A stun counter replaces the untap (CR 122.1d), so it stays an
        -- option. The scenarios
        -- soldevi-golem-is-not-offered-the-untap-of-a-creature-frozen-in-ice and
        -- soldevi-golem-untaps-off-a-creature-whose-stun-counter-replaces-the-untap
        -- prove both.
        Effect.Untap ref -> noneNamed (\oid -> isIn TapState.Tapped oid && not (UntapRestriction.cantBecomeUntapped oid gs)) ref
        Effect.Detain {} -> False
        Effect.Goad {} -> False
        Effect.Pair {} -> False
        Effect.DoesNotUntapNext {} -> False
        Effect.ReturnDuringNextUntap {} -> False
        -- CR 701.27a/c-f and CR 701.28a/c-f: turnPermanentsOver's own membership
        -- test, so "you may transform" is not offered where nothing named turns over
        -- -- a Clone of a double-faced permanent (CR 701.27d) above all. data/scenarios/transform/
        -- cr-608-2d-a-clone-of-aang-master-of-elements-is-not-offered-the-transform.json proves it.
        Effect.Transform ref -> nothingTurnsOver ref
        Effect.Convert ref -> nothingTurnsOver ref
        Effect.Flip {} -> False
        Effect.Meld {} -> False
        Effect.PhaseOut {} -> False
        Effect.TurnFaceDown {} -> False
        -- CR 708, Event.turnFaceUpByEffect's own guard: only a face-down
        -- permanent on the battlefield turns face up. A regression fence: the one
        -- "may" in data/cards reaching this opcode, Hauntwoods Shrieker's, targets a
        -- face-down permanent, so CR 608.2b drops a face-up one first.
        -- A slot naming nobody is never impossible, the haddock's invariant.
        --
        -- CR 701.40g and 701.58g: a permanent that would be revealed and left
        -- face down can be CHOSEN to turn up (Bustle's "may", which reveals it)
        -- but is a cost that cannot be paid, Etrata, Deadly Fugitive's ruling
        -- of 2024-02-02. The scenario
        -- etrata-deadly-fugitive-exiles-a-face-down-sorcery-it-cannot-turn-up-and-offers-it-free
        -- proves it. A face-up permanent is unpayable too:
        -- docs/decisions/whether-etratas-ability-exiles-a-creature-already-turned-face-up.md.
        Effect.TurnFaceUp ref ->
          let named = Slots.objectRefObjects legal resolving controller source gs ref
              staysDown target = case asked of
                Feasibility.AsOption -> False
                Feasibility.AsCost -> Event.revealsInsteadOfTurningUp target gs
              turnsUp target = Set.member target (GameState.battlefield gs) && maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject target gs) && not (staysDown target)
              -- CR 406.3: a card exiled face down turns up too (Pyxis of Pandemonium).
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
        -- installControl's narrowing too: Guardian Beast leaves Kukemssa Pirates'
        -- gainer nothing to take (CR 101.2), so the "may" is not offered. Nor is
        -- it with no one player to gain control, the arm's own test, unless a
        -- sibling effect has yet to choose them (Vislor Turlough). Iroh, Tea
        -- Master's ruling of 2025-10-02, on either target, proved by the
        -- data/scenarios/iroh-tea-master-makes-no-ally-when-the- scenarios; and a
        -- player who has left (CR 800.4b), proved by
        -- data/scenarios/tahngarth-first-mate/cr-800-4b-tahngarth-first-mate-is-not-offered-to-a-player-who-has-left.json.
        Effect.GainControl (GainControl.MkGainControl duration ref _ to) ->
          case Slots.playerRefPlayers legal resolving source controller gs to of
            [recipient] -> noneCanBeHeld (controllable recipient gs) (Just duration) ref
            _ -> Foldable.all bound (Map.keys (Slots.playerRefSlots to)) || noneCanBeHeld id (Just duration) ref
        -- CR 701.12a: an exchange left with fewer than two sides, or with both
        -- under one controller, does nothing. A side's slot no instruction has
        -- bound yet is the haddock's empty sweep, never impossible.
        Effect.ExchangeControl sides ->
          Foldable.all bound (Map.keys (Slots.controlSidesSlots sides)) && Maybe.isNothing (exchangeSides legal resolving controller source sides gs)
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
        -- CR 101.2 / 701.60d: nothing named can gain the mark, the executing
        -- arm's own test. data/scenarios/
        -- cr-608-2d-rubblebelt-braggart-under-airtight-alibi-isn-t-offered-its-suspicion.json
        -- proves it; a creature to be chosen is ChoosePermanents.act's to judge.
        Effect.Designate (Designate.MkDesignate designation slot _) -> noneNamed (\oid -> mayGainDesignation designation oid gs) (ObjectRef.InSlot slot)
        Effect.SetClassLevel {} -> False
        -- CR 608.2d: nothing named has the mark to lose, being gone or without it.
        -- data/scenarios/cr-608-2d-deadly-complication-destroying-its-own-suspect-asks-nothing.json
        -- proves the first.
        Effect.Undesignate (Undesignate.MkUndesignate designation ref) -> case designation of
          LosableDesignation.Mark mark -> noneNamed (maybe False (Set.member mark . Object.designations) . flip Game.lookupObject gs) ref
          LosableDesignation.Goaded -> noneNamed (\oid -> not (Set.null (Goad.goadedBy oid gs))) ref
        -- CR 709.5f/g: locking chooses an UNLOCKED half of the Room and unlocking a
        -- locked one, so a Room holding no half of the wanted kind has nothing to
        -- choose among. Both readers are the executing arm's.
        -- data/scenarios/room/cr-709-5g-keys-to-the-house-offers-no-lock-on-a-room-with-every-door-locked.json
        -- proves it.
        Effect.SetHalfLocked (SetHalfLocked.MkSetHalfLocked _ locked ref) ->
          let named = Slots.objectRefObjects legal resolving controller source gs ref
           in not (Foldable.null named) && Foldable.all (\target -> Foldable.null (if locked then Room.unlockedHalves target gs else Room.lockedHalves target gs)) named
        Effect.CounterAndMark {} -> False
        Effect.BecomeProtector {} -> False
        Effect.Mentor {} -> False
        -- CR 702.110a: no creature it could sacrifice. The scenario
        -- sidisi-undead-vizier-can-t-exploit-only-tokens-the-master-keeps proves it.
        Effect.Exploit -> Foldable.null (exploitable legal resolving source controller gs)
        Effect.GiveGift -> False
        Effect.ItBecomes {} -> False
        Effect.ExileHaunting {} -> False
        Effect.PlaySubgame {} -> False
        Effect.ChoosePlayer {} -> False
        Effect.ChooseGroup {} -> False
        Effect.ChoosePlayerAtRandom {} -> False
        Effect.ChooseCastSpell {} -> False
        -- CR 609.7a's pool, the arm's own ask.
        Effect.ChooseDamageSource choice -> Foldable.null (damageSourceCandidates context gs (ChooseDamageSource.filter choice))
        -- The ask askingObjects makes of the same choice, so "choose a creature"
        -- over an empty board is impossible and "up to" never is.
        Effect.ChoosePermanents (ChoosePermanents.MkChoosePermanents choice _ _ _ _ act _) -> choosesFromNone (\oid -> Foldable.all (\x -> mayBePickedFor x legal resolving source controller oid gs) act) (ObjectRef.ChosenPermanents choice)
        Effect.RollDie {} -> False
        Effect.FlipCoin {} -> False
        Effect.Guess guess -> case Guess.subject guess of
          GuessSubject.Cards cards -> choosesFromNothing (CardGuess.cards cards)
          GuessSubject.SecretNumber _ -> False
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
        -- CR 701.68b: a player given the choice to blight who cannot put the
        -- counters on a creature they control can't choose to, Blight.canBlight's
        -- test and Boggart Mischief's gate's. The scenario "CR 701.68b Grub is not
        -- offered a blight Solemnity forbids" proves it.
        Effect.Blight blight_ ->
          let blighters = Slots.playerRefPlayers legal resolving source controller gs (Blight.Type.player blight_)
           in not (Foldable.null blighters) && not (Foldable.any (\x -> Blight.canBlight x gs) blighters)
        Effect.Earthbend {} -> False
        Effect.Airbend {} -> False
        -- CR 608.2d: Effect.MoveToZone's reading, the reference asking as that one's does.
        Effect.Assimilate ref -> choosesFromNothing ref
        Effect.TemptWithTheRing {} -> False
        -- CR 609.3: an empty Attraction deck opens nothing.
        Effect.OpenAttraction -> Foldable.null (Attraction.deckOf controller gs)
        -- CR 701.52a: the die is rolled with no Attraction to visit.
        Effect.RollToVisit -> False
        -- The Unstable FAQ: assembling from an empty Contraption deck does nothing.
        Effect.Assemble _ -> Foldable.null (Game.sideDeckOf SideDeck.Contraption controller gs)
        Effect.Reassemble {} -> False
        -- The 2018-01-19 rulings: the CRANK! counter moves, Contraption or none.
        Effect.Crank -> False
        -- CR 701.31a: only the planar controller of a Planechase game planeswalks.
        Effect.Planeswalk _ -> not (Planechase.canPlaneswalk controller gs)
        Effect.ChaosEnsues {} -> False
        Effect.RollPlanarDie -> False
        -- CR 701.33a: only a face-up ongoing scheme may be abandoned.
        Effect.Abandon -> not (Archenemy.canAbandon source gs)
        -- CR 101.2 / 614.17c: All in Good Time's prohibition is not this question's.
        -- Parun.Engine.Archenemy.setInMotion observes it as the effect runs, where
        -- this answers whether the clause is OFFERED (CR 608.2d), and the "may" My
        -- Laughter Echoes offers is its abandoning rather than this.
        Effect.SetInMotion _ -> False
        Effect.ClaimPrize -> False
        -- CR 701.61a: neither half of forage can be carried out by a player holding
        -- fewer than three cards in their graveyard who controls no Food, which is
        -- Parun.Engine.Forage.canForage. The executing arm reads the same two pools.
        Effect.Forage -> not (Forage.canForage (\oid -> sacrificeable Sacrificer.EffectController resolving source controller oid gs) controller gs)
        -- CR 701.36b states the empty board's outcome outright -- "if you control no
        -- creature tokens when instructed to populate, you won't create a token" -- so
        -- populating is a legal no-op rather than something CR 608.2d refuses.
        Effect.Populate _ -> False
        Effect.TimeTravel -> False
        -- CR 701.70a states no precondition: a player with an empty library or an
        -- empty hand recruits anyway, performing what it can, so nothing here refuses
        -- the instruction.
        Effect.Recruit -> False
        Effect.Discover {} -> False
        -- CR 701.48a is two "you may"s, and declining both is an outcome the rule
        -- states rather than an impossibility, so nothing here refuses the offer.
        Effect.Learn -> False
        -- The printing names the top card of a library, and a player whose library is
        -- empty simply has none: CR 609.3 leaves the rest of the effect to do as much
        -- as it can rather than CR 608.2d refusing the instruction.
        Effect.Cloak {} -> False
        Effect.ManifestDread {} -> False
        Effect.Venture {} -> False
        -- CR 608.2d / 701.21a: a player controlling fewer permanents the edict matches
        -- than it counts cannot sacrifice that many. Through
        -- Replacement.sacrificeCandidates, so CR 101.2's "can't be sacrificed" narrows
        -- the pool here exactly as it does in the executing arm, and the amount is read
        -- per victim there too. Parun.ResolveSpec's "CR 608.2d Giant Opportunity's
        -- sacrifice of two Foods is not offered with one Food" proves the count.
        Effect.PlayerSacrifices (PlayerSacrifices.MkPlayerSacrifices players who filter_ also quantity _ _ _) ->
          let victims = playersWho viewOf context gs who (Slots.playerRefPlayers legal resolving source controller gs players)
              poolOf victim f = Set.fromList (causable CausedAct.Sacrifice victim resolving source controller gs (Replacement.sacrificeCandidates (Filter.perspective context) (Binding.recipientsBySlot legal (Slots.slotBindings resolving gs)) victim (Just source) f gs))
              tooFewToGive victim = case evaluateForRecipient viewOf context gs resolving source victim quantity of
                Just n | n > 0 -> not (Claim.countable (fmap (\f -> (poolOf victim f, Integer.toNaturalSaturating n)) (filter_ : also)))
                _ -> False
           in not (Foldable.null victims) && Foldable.all tooFewToGive victims
        -- CR 701.38b lists the choices, and an object vote's empty list is the
        -- naming-nobody case: nobody votes and nothing is bound, which CR 609.3
        -- carries out vacuously. A word vote's list is printed, so it cannot be empty.
        Effect.Vote {} -> False
        Effect.Bid {} -> False
        Effect.TakeExtraTurn {} -> False
        Effect.ShuffleIntoLibrary {} -> False
        -- CR 608.2d / 407.4: the instruction names anteing players and not one named
        -- object is theirs to ante -- Amulet of Quoz's target with an empty library.
        -- An instruction naming no player is never impossible (an unbound
        -- `thoseWhoMay` before the "may" is asked).
        Effect.Ante (Ante.MkAnte player ref _) ->
          let anteing = Slots.playerRefPlayers legal resolving source controller gs player
              named = Slots.objectRefObjects legal resolving controller source gs ref
              theirs oid = case Game.lookupObject oid gs of
                Just obj -> Foldable.elem (Object.owner obj) anteing
                Nothing -> False
           in not (Foldable.null anteing) && not (Foldable.any theirs named)
        -- CR 608.2d / 123.3: no placer has a sticker of an allowed kind it can put
        -- on a named object it owns, at its cost and cap. The ChosenPermanents and
        -- ChosenCardInGraveyard reads are the candidate sets chosenPermanents and
        -- chosenCardsInGraveyard offer, the pure sweep answering nothing for them.
        Effect.PutSticker (PutSticker.MkPutSticker player ref kinds cap free _ _) ->
          let placers = Slots.playerRefPlayers legal resolving source controller gs player
              named = case ref of
                ObjectRef.ChosenPermanents choice -> Slots.chosenCandidates legal resolving controller source gs choice
                ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard chooser scope filter_ _ _ _) -> case chooser of
                  Chooser.BoundInSlot slot
                    | namesChooser legal resolving source controller gs (PlayerRef.InSlot slot) -> graveyardCards context legal source controller gs scope filter_
                    | otherwise -> []
                  Chooser.TheController -> graveyardCards context legal source controller gs scope filter_
                  Chooser.EachInScope -> graveyardCards context legal source controller gs scope filter_
                  Chooser.TheControllerInEach -> graveyardCards context legal source controller gs scope filter_
                _ -> Slots.objectRefObjects legal resolving controller source gs ref
              owns pid oid = fmap Object.owner (Game.lookupObject oid gs) == Just pid
              placeable pid = Foldable.any (\oid -> owns pid oid && not (Foldable.null (StickerSupply.offered pid oid kinds (ticketCapOf resolving source controller legal gs cap) free gs))) named
           in not (Foldable.null placers) && not (Foldable.any placeable placers)
        Effect.Shuffle {} -> False
        Effect.OfferCast {} -> False
        Effect.OfferNamedCopy {} -> False
        Effect.OfferNotedCopy {} -> False
        Effect.GrantPlayFromExile {} -> False
        Effect.GrantCopyCast {} -> False
        Effect.GrantLookAtExiled {} -> False
        Effect.MakePlotted {} -> False
        Effect.MakeForetold {} -> False
        Effect.MakeWarped {} -> False
        Effect.ForEach {} -> False
        Effect.ForEachNumber {} -> False
        Effect.Repeat {} -> False
        Effect.RepeatIf {} -> False
        -- CR 701.69a removes marked damage, so permanents bearing none have nothing
        -- to lose. A regression fence: no printed "may" in data/cards reaches it.
        Effect.Heal ref ->
          let named = Slots.objectRefObjects legal resolving controller source gs ref
           in not (Foldable.null named) && Foldable.all ((== Just 0) . fmap Object.damage . flip Game.lookupObject gs) named

-- CR 400.7: the members of a group that are still in the game. One that has
-- left is a new object, so it is no card "from among them" to choose, though CR
-- 608.2h still answers a read of it (effectViewOf). Shared by the choice and
-- effectIsImpossible's check of it, so a "may" (CR 608.2d) and the choice cannot
-- disagree. Telling Time's second pick, made after the first moved a card to
-- hand, is the case: the scenario "telling-time-over-two-cards-offers-no-second-
-- choice" proves the choice. The check's use is a REGRESSION FENCE: no card in
-- data/cards/ (2026-10-27) has a "may" clause choosing an exact number from a
-- group an earlier clause of its mode acted on.
stillPresent :: GameState.GameState -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
stillPresent gs = filter (\oid -> Maybe.isJust (Game.lookupObject oid gs))

-- Whether an exchange of zones (CR 701.12d) can take this object: it is still
-- in the game (CR 400.7) and not phased out, which CR 702.26b treats as though
-- it doesn't exist. Shared by the ExchangeCardZones arm and effectIsImpossible,
-- so the offer and the exchange cannot disagree.
exchangeable :: ObjectId.ObjectId -> GameState.GameState -> Bool
exchangeable oid gs = Maybe.isJust (Game.lookupObject oid gs) && not (Phasing.isPhasedOut oid gs)

-- CR 122.5's first and fourth impossibilities for one pair: the two objects
-- differ and both are on the battlefield. Shared by the MoveCounters arm and
-- effectIsImpossible, so the offer and the move cannot disagree.
movablePair :: GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> Bool
movablePair gs from to = from /= to && Set.member from (GameState.battlefield gs) && Set.member to (GameState.battlefield gs)

-- CR 101.2 / 122.6: can a counter of any of these kinds be put on this
-- permanent (Event.takes)? Not on one that is gone (CR 400.7).
takesAnyOf :: GameState.GameState -> [CounterKind.CounterKind Keyword.Type.Keyword] -> ObjectId.ObjectId -> Bool
takesAnyOf gs kinds oid = Maybe.isJust (Game.lookupObject oid gs) && Foldable.any (Event.takes gs oid) kinds

-- CR 122.8: the counters the `from` object HAD, which Effect.PutCountersFrom
-- puts on what it names. Shared by its arm and effectIsImpossible, so the offer
-- and the placement cannot disagree.
--
-- The tally comes off the VIEW rather than off Object.counters, which is what
-- makes CR 608.2h answer it: `effectViewOf` hands the resolving SOURCE its
-- last known information, and Iron Apprentice's "when this creature dies" is
-- read off the source itself. A `from` slot naming a departing BYSTANDER is
-- Binding.departedPermanent, which effectViewOf looks back for too --
-- Resourceful Defense's "whenever a permanent you control leaves the
-- battlefield", proved in Parun.PutCounterSpec.
countersHad :: (ObjectId.ObjectId -> Maybe Filter.View) -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> SlotName.SlotName -> Maybe (CounterKind.CounterKind Keyword.Type.Keyword) -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural
countersHad viewOf resolving legal gs fromSlot kind =
  let -- CR 122.8's third sentence: an ability that "specifies what kind(s) of
      -- counters to place" places "the same number of each of those kinds of
      -- counter the first object had", so a named kind narrows the tally to
      -- itself -- Selfless Police Captain's "put its +1/+1 counters", where
      -- Iron Apprentice's "put those counters" names none and takes all.
      narrow m = maybe m (Map.restrictKeys m . Set.singleton) kind
      had oid = maybe Map.empty Filter.counters (viewOf oid)
   in -- A kind recorded at zero is dropped: it is not a kind the object HAD.
      --
      -- A slot binding a tally of its own (Binding.thoseKinds) names no object:
      -- the counters are the ones the trigger's event put (CR 122.6), not all
      -- the permanent has -- Captain Marvel, Apex Avenger's "the same number
      -- and kind of counters".
      narrow . Map.filter (> 0) $ case Binding.kindsOf fromSlot (Slots.resolvingBindings resolving gs) of
        Just moved -> moved
        Nothing -> foldMap had (Slots.legalOne fromSlot legal >>= Recipient.objectOf)

-- The kinds on the first object that can cross: present and removable, and not
-- refused by the second (CR 122.5's second and third impossibilities). The
-- MoveCounters arm's `onFrom`.
movableCounters :: GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural
movableCounters gs from to =
  Map.filterWithKey
    (\kind _ -> not (CounterRestriction.prohibited CounterAct.Put to kind gs))
    (CounterRestriction.removable gs from)

-- Whether any kind the MovedKinds arm would move is among movableCounters: the
-- named kind for the arms naming one, an absent kind for EachAbsentKind, and any
-- kind at all otherwise.
kindsCanCross :: GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> MovedKinds.MovedKinds -> Bool
kindsCanCross gs from to kinds =
  let onFrom = movableCounters gs from to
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

-- | Log one ballot, shown to every player still in the game in an open vote
-- (CR 101.4b) and, in a secret one, to the voter, the player who chose it, who
-- is another where an effect hands the vote on (Illusion of Choice), and the
-- players making either's decisions (CR 724.4).
logBallot :: Bool -> PlayerId.PlayerId -> Ballot.Ballot -> Game.Type.Game ()
logBallot secret chooser ballot = do
  gs <- State.get
  let audience =
        if secret
          then Set.unions (fmap (\pid -> Decide.privyTo pid gs) [Ballot.voter ballot, chooser])
          else Set.fromList (Game.stillPlaying gs)
  State.modify' (Event.recordEvent (GameEvent.Voted (Voted.MkVoted ballot audience secret)))

-- CR 701.34a: one proliferate by `controller`, for an ability of `source`. The
-- Effect.Proliferate arm's body, once per proliferate its CR 614.1a
-- replacements left standing, answering the permanents that got a counter.
proliferateOnce :: ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game [ObjectId.ObjectId]
proliferateOnce source controller = do
  gs <- State.get
  let reach = Plane.rangePerspective source controller gs
      everyone = Players.table reach gs
      grants = Projection.controlGrants gs
      -- zoneMembers slices the shared battlefield by OWNER, so the union over
      -- every seat is every permanent in play (CR 701.34a).
      onBattlefield = Foldable.concatMap (\pid -> Game.zoneMembers Zone.Battlefield pid gs) (Game.stillPlaying gs)
      -- CR 801.10: a permanent in range, whoever owns it -- every one for CR
      -- 801.18's planar source.
      permanents = filter (\oid -> not (Foldable.null (objectKinds gs oid)) && Foldable.all (\you -> Projection.objectInRangeGiven grants you oid gs) reach) onBattlefield
      players = filter (not . Foldable.null . playerKinds gs) everyone
  given <-
    if Foldable.null permanents && Foldable.null players
      then pure []
      else do
        (pickedPermanents, pickedPlayers) <-
          Game.choose (Prompt.ChooseProliferate (Decide.deciderFor controller gs) controller permanents players)
        -- FILTERED, NOT TRUSTED: an answer naming something not offered is dropped.
        giveAnotherOfEachKind
          source
          controller
          gs
          (filter (\oid -> Set.member oid pickedPermanents) permanents)
          (filter (\pid -> Set.member pid pickedPlayers) players)
  -- "Whenever you proliferate" fires even when nothing was chosen (Tekuthal,
  -- Inquiry Dominus's ruling), so the event is recorded outside the guard.
  State.modify' (Event.recordAct PlayerAction.Proliferate controller)
  pure given

-- CR 122.1: the kinds of counter on a permanent, and on a player, in `gs`.
objectKinds :: GameState.GameState -> ObjectId.ObjectId -> [CounterKind.CounterKind Keyword.Type.Keyword]
objectKinds gs oid = foldMap (Map.keys . Map.filter (> 0) . Object.counters) (Game.lookupObject oid gs)

playerKinds :: GameState.GameState -> PlayerId.PlayerId -> [PlayerCounterKind.PlayerCounterKind]
playerKinds gs pid = foldMap (Map.keys . Map.filter (> 0) . Player.counters) (Map.lookup pid (GameState.players gs))

-- Give each permanent and player one more counter of each kind it bears in
-- `before` (CR 608.2h: read before any lands), `controller`'s effect of
-- `source` doing it: the Effect.Proliferate arm's placement, chosen (CR
-- 701.34a) or targeted. Answers the permanents the funnel settled at least one
-- counter on, PutCounters.slot's reading.
giveAnotherOfEachKind :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId] -> [PlayerId.PlayerId] -> Game.Type.Game [ObjectId.ObjectId]
giveAnotherOfEachKind source controller before permanents players = do
  -- CR 701.34b: a kind a team shares (Game.counterSharers, Two-Headed Giant's
  -- poison) gets one additional counter however many of its members were
  -- chosen, and `controller` chooses which member gets it, before any counter
  -- lands. The scenario
  -- cr-701-34b-the-proliferating-player-chooses-winding-constrictor-s-controller
  -- proves it.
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
  -- CR 701.34a, 608.2f: ONE event, so a kind-free per-permanent or per-player
  -- trigger sees each recipient's kinds together. Object counters go through
  -- CR 122.6's funnel, so CR 614's counter replacements apply to a
  -- proliferated counter as to a placed one, and player counters through
  -- their own. data/scenarios/the-great-goblin-pings-once-per-goblin-however-many-kinds-proliferate-adds.json
  -- and data/scenarios/all-will-be-one-joins-a-players-counter-kinds-and-splits-players-under-urzas-armor.json
  -- prove it.
  Event.simultaneously $ do
    landed <- Event.putCountersTogether Nothing (CounterCause.ByEffect controller) (fmap (\oid -> (oid, Map.fromList (fmap (\kind -> (kind, 1)) (objectKinds before oid)))) permanents)
    Event.putPlayerCounters (fmap (\pid -> (pid, Map.singleton (CounterCause.ByEffect controller) (Map.fromList (fmap (\(_, kind) -> (kind, 1)) (filter ((== pid) . fst) given))))) (ListUtils.nubOrd (fmap fst given)))
    pure (fmap fst (filter ((> 0) . Foldable.sum . snd) (zip permanents landed)))

-- CR 603.7c: stamp the land an earthbend animated onto the resolving object, so
-- the environment the arming opcode captures next carries it. Parun.Engine.Earthbend's
-- delayed ability names Binding.earthbentLand and nothing else can supply it: the
-- ability is engine text and cannot know what a card called its own target slot.
--
-- Written as a TARGET binding because Binding.objectSlots -- what the condition
-- reads -- is the targets field. Not a target in CR 115.10a's sense: the choice
-- was made by the spell or ability that earthbent, and CR 608.2b re-checked it
-- before this arm ran.
bindEarthbentLand :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
bindEarthbentLand resolving land gs =
  let put obj = obj {Object.bindings = Map.insert Binding.earthbentLand (Binding.toObject land) (Object.bindings obj)}
   in gs {GameState.objects = Map.adjust put resolving (GameState.objects gs)}

-- CR 702.165a's grant, expanded as the ability RESOLVES: one ordinary
-- modification per ability the source carries, so what is stored outlives the
-- creature with backup exactly as "until end of turn" says it must. Every other
-- modification passes through as the one it already is.
--
-- A LIST, so a source with nothing to grant stores no effect at all rather than
-- one with no content, and so the arm never has to reach the projection: each
-- grant becomes a GainKeyword or a GainAbility that CR 613.7 timestamps and CR
-- 613.1f applies like any other. Several timestamps where the rule states one
-- effect, which no board can tell apart -- every part of this grant is an
-- APPEND to a layer-6 list, and appends do not compete for order.
--
-- Read off the COPIABLE characteristics (CR 707.2), never the printed face: CR
-- 702.165b grants what a permanent that entered as a copy of a card with backup
-- copied, and CR 702.165c keeps out every ability an effect gave it -- a CR
-- 707.9a exception's too, though it is a copiable value, so those are subtracted
-- (Projection.withoutExceptedAbilities).
--
-- And read as they were when the ability was put on the stack, which is CR
-- 702.165d: Parun.Engine.Engine.placeBorne stamped them on the resolving object
-- (Binding.placedSourceCopyOf), so a source destroyed or turned into a copy of
-- something else in response still grants what it had. The live read is the
-- fallback for an object that carries no stamp. Parun.KeywordTriggerSpec's
-- Backup group's two CR 702.165d cases prove it.
--
-- The KEYWORDS are granted one modification per written instance, CR 613.1f's
-- reading that Parun.Engine.Projection.applyModification's GainKeyword arm
-- already takes: a card printing a keyword twice grants it twice. Backup's own
-- family is dropped, rule 702.165a's "non-backup", and so is every keyword the
-- card prints ABOVE this backup line, its "printed below this one" (Saiba
-- Cryptomancer's flash).
--
-- A STATIC ability travels the same way, as a GainAbility that the projection
-- gathers from its new host (Parun.Engine.Projection.View's
-- grantedStaticAbilitiesOf); Streetwise Negotiator's is the one in the pool.
-- The copiable list holds no ability rule 702 mints from a keyword
-- (Keyword.mintedStaticAbilitiesOf), so none is granted twice.
--
-- The RULE abilities (CR 613.11) travel as one GainAbility carrying the whole
-- bundle, gathered from the new host beside its own
-- (Parun.Engine.Projection.grantedRuleAbilities); Chomping Kavu's is the one in
-- the pool. A REPLACEMENT effect and a PLAYER ability each travel as their own
-- GainAbility, gathered into the new host's projected lists; unproven, since no
-- printing with backup prints either, nor a special action, which has no arm
-- (Scryfall `keyword:backup`, 2026-09-24).
--
-- CR 603.7: a granted activated or triggered ability's arms carry the delayed
-- ability their name means to the source (modalCarryingDelayed), so the
-- receiver arms the source's. The scenario
-- mirror-style-master-s-backed-up-copies-are-exiled-at-end-of-combat proves
-- it for a triggered one; no printing with backup has an activated one that
-- arms a delayed ability.
--
-- CR 702.1c's grant expands the same way, into one GainKeyword per distinct
-- keyword the designator names among the projected keywords of the objects in
-- its zone its Filter matches, read now: Concerted Effort's ruling keeps the
-- grant after the creature that had the keyword leaves. A keyword several of
-- them have is granted once, since CR 702.1c grants each variant, not each
-- instance. The scenario
-- concerted-effort-shares-every-landwalk-and-protection-found proves it; no
-- card in the pool resolves one over a zone other than the battlefield.
--
-- CR 613.1f: a resolving lend from the battlefield expands likewise, into one
-- GainAbility per activated ability each lender has now, CR 305.6 intrinsic
-- ones among them, and one GainLentKeyword per keyword it lends, so the
-- receiver is "with" it (CR 702.1d; Quicksilver Elemental's rulings) and keeps
-- them after the lender leaves
-- (docs/decisions/a-resolving-lend-takes-the-lenders-abilities-as-it-resolves.md).
-- Each is named for the resolving ability (Binding.acquiredFrom), not the
-- lender: CR 607.5 links the pairs one resolution lends and no others, and a
-- once-each-turn ability lent twice is two abilities (the 2004-10-04 rulings).
-- The quicksilver-elemental-* scenarios prove it. CR 602.1b: each brings its
-- own cost instruction, named alike (Projection.lentCostRows).
--
-- CR 608.2h: a lend of bound objects (LentCards.Bound) freezes the same way,
-- its lenders the objects the resolution's slots name that its Filter
-- matches, each read for the abilities it has where it is or had as it last
-- existed, a spell as the card it was before it was cast (Game.castCardOf):
-- Havengul Lich's ruling gives it "the card as it existed in the graveyard
-- while that card is still a spell on the stack", so an Adventure cast lends
-- the creature's abilities (CR 716.4) and a card Yixlid Jailer stripped lends
-- none (CR 613.1f). The havengul-lich-* scenarios prove it, a spell countered
-- first included.
--
-- CR 603.7 / 613.1f: each lent ability's arms carry the delayed ability their
-- name means to the lender (Projection.carryingDelayed), so the receiver arms
-- the lender's. The scenario
-- quicksilver-elemental-arms-the-delayed-trigger-of-a-gained-ability proves
-- it.
--
-- Unprinted: a resolving lend of the lender's triggered abilities, which the
-- payload can say but nothing here lends; Parun.AbilitySlotLintSpec's "CR
-- 613.1f no card writes a resolving lend of triggered abilities" keeps it out
-- of card data.
expandGrant :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Modification.Modification (GrantedAbility.GrantedAbility Card.Type.Card) -> [Modification.Modification (GrantedAbility.GrantedAbility Card.Type.Card)]
expandGrant legal resolving controller source gs modification = case modification of
  Modification.GainKeywordsAmong designator from among ->
    let holders = case from of
          KeywordHolders.InZone Zone.Battlefield -> Slots.battlefieldMatching legal resolving controller source gs among
          _ -> Slots.matchingFromAmong legal resolving controller source gs among (Projection.keywordHolders from source gs)
     in fmap Modification.GainKeyword (keywordsNamed designator gs holders)
  Modification.GainAbilitiesOfSource above ->
    let pc = Projection.withoutExceptedAbilities (Maybe.fromMaybe (Projection.copiableCharacteristics source gs) (Binding.placedSourceCopyOf (Slots.slotBindings resolving gs)))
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
  Modification.GainCardAbilities (CardAbilities.MkCardAbilities from among _ only loyalty extra)
    | Projection.freezesLend from ->
        let (lenders, lenderOf) = case from of
              LentCards.Bound -> (Slots.matchingFromAmong legal resolving controller source gs among (Set.toAscList (Slots.effectTargetObjects (Binding.recipientsBySlot legal (Slots.slotBindings resolving gs)))), \oid -> Projection.lenderWithLastKnown (Game.castCardOf oid gs) gs)
              _ -> (Slots.battlefieldMatching legal resolving controller source gs among, \oid -> Projection.project oid gs)
            named a = a {ActivatedAbility.name = Just (Binding.acquiredFrom resolving (ActivatedAbility.name a)), ActivatedAbility.restrictions = ActivatedAbility.restrictions a <> extra}
            withDelayed oid a = a {ActivatedAbility.modal = modalCarryingDelayed (ActivatedAbility.name a) (Projection.delayedSnapshotOf oid gs) (ActivatedAbility.modal a)}
            lent oid =
              let pc = lenderOf oid
                  abilities = filter (Projection.lendsKind only loyalty) (Projection.intrinsicManaAbilitiesOf pc <> PC.activatedAbilities pc)
                  keywords = Projection.lentKeywordsOf False extra resolving pc
               in fmap (Modification.GainAbility . GrantedAbility.Activated . named . withDelayed oid) abilities <> fmap Modification.GainLentKeyword keywords <> fmap (Modification.GainAbility . GrantedAbility.Player) (Projection.lentCostRows resolving (fmap named abilities) keywords pc)
         in foldMap lent lenders
  _ -> [modification]

-- CR 702.1c: every keyword the designator names that one of these objects has,
-- each variant once, for a grant (Modification.GainKeywordsAmong) or a counter
-- (CounterKindsFrom.KeywordsOn).
keywordsNamed :: KeywordDesignator.KeywordDesignator Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId] -> [Keyword.Type.Keyword]
keywordsNamed designator gs =
  filter (Keyword.designates designator) . Set.toAscList . foldMap (\oid -> Map.keysSet (PC.keywords (Projection.projectWithLastKnown Map.empty oid gs)))

-- CR 603.7 / 613.1f: `modal` with each delayed ability it arms by name carried
-- as the ability named `reader` among `delayed` means it (Projection.carryingDelayed).
modalCarryingDelayed :: Maybe AbilityName.AbilityName -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
modalCarryingDelayed reader delayed = Identity.runIdentity . Children.modalChildren Children.modalLeaves {Children.modalEffect = Identity.Identity . Projection.carryingDelayed reader delayed}

-- CR 614.12: the other permanents that entered in the same event as `oid` (CR
-- 608.2f's group, which an Event.simultaneously bracket shares) -- not yet on the
-- battlefield as its entry's replacement effects apply. Ixidron's ruling: "If
-- Ixidron and another creature are entering at the same time, the other creature
-- enters face up." Read off the log at the drain, since a later member of the
-- batch has not entered when the rewrite queues the effects. the scenario
-- data/scenarios/face-down/cr-614-12-a-creature-entering-beside-ixidron-enters-face-up.json (one MoveToZone)
-- and Parun.TargetPerPlayerSpec's Sepulchral Primordial pair (a ForEach) prove it.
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

-- | CR 706.8a: note each of these results of a die of `sides` on `target` as
-- a stored result, for the abilities acquired as `acquisition` (CR 607.5).
-- Only a PERMANENT holds stored results, so an object no longer on the
-- battlefield is left alone.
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
-- settled: `rolledDice` of every kept result.
recordRoll :: PlayerId.PlayerId -> Natural.Type.Natural -> [(PlayerId.PlayerId, [(PlayerId.PlayerId, Natural.Type.Natural)])] -> [Natural.Type.Natural] -> Game.Type.Game ()
recordRoll controller sides throwers results = do
  State.modify' (Event.recordEvent (rolledDice controller results))
  -- CR 706.2's final number, one entry per die the instruction kept, for
  -- "whenever you roll a 6" -- after every modifier, and never for an ignored
  -- roll (CR 706.6). Recorded under the player who threw the die's final
  -- natural result: Pippa, Duchess of Dice's ruling gives a reroll of another
  -- player's die to the rerolling player's "whenever you roll" triggers. A
  -- reroll's own result is recorded with the reroll
  -- (docs/decisions/which-result-a-rerolls-trigger-reads.md). Beside it the
  -- natural result of the die's first roll, under the player who threw it, for
  -- "whenever you roll a natural 20"; a reroll's is recorded with the reroll
  -- (docs/decisions/whether-a-natural-20-rerolled-away-was-rolled.md).
  Foldable.for_ (zip throwers results) $ \((thrower, naturals), result) -> do
    State.modify' (Event.recordEvent (settledResult RollReading.FinalResult sides thrower result))
    Foldable.for_ naturals (State.modify' . Event.recordEvent . uncurry (settledResult RollReading.NaturalResult sides))

-- | CR 706.1: the event of `by` rolling dice that came up `results`: a
-- CountedAct of the highest, which is all Farideh, Devil's Chosen's "if any of
-- those results was 10 or higher" reads, and their total, Vexing Puzzlebox's
-- "the result"
-- (docs/decisions/what-the-result-of-a-roll-of-several-dice-is.md).
rolledDice :: PlayerId.PlayerId -> [Natural.Type.Natural] -> GameEvent.GameEvent
rolledDice by results =
  GameEvent.CountedAct
    CountedAct.MkCountedAct
      { CountedAct.action = PlayerAction.RollDice,
        CountedAct.player = by,
        CountedAct.value = Foldable.foldl' max 0 results,
        CountedAct.total = Just (Foldable.sum results)
      }

-- | CR 706.2: the number one roll by `by` of a die with `sides` sides
-- came up, under `reading`: the event "a natural 20" and "whenever you roll a
-- 6" read.
settledResult :: RollReading.RollReading -> Natural.Type.Natural -> PlayerId.PlayerId -> Natural.Type.Natural -> GameEvent.GameEvent
settledResult reading sides by face = GameEvent.DieResultSettled DieResult.MkDieResult {DieResult.roller = by, DieResult.sides = sides, DieResult.result = face, DieResult.reading = reading}

-- | CR 614.12a: `act` run with every materialized-but-not-entered permanent
-- (Scratch.enteringSubjects, Scratch.enteringBeside) out of the battlefield
-- index, put back on the way out, so a cost paid inside a running entry loop
-- can't tap or sacrifice one. Projection.boardAsEntering's subtraction without
-- its return to origin: a cost reads the board, not a count. The scenario
-- cr-614-12a-phyrexian-altar-paying-for-a-reflip-can-t-sacrifice-the-entering-molten-sentry
-- proves it.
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

-- | The stamp on GameState that ActivationRestriction.DuringThrow reads and
-- Effect.Rethrow asks against, open for `act` and restored on the way out so a
-- roll nested inside the window's own resolution cannot leave it open.
withThrowing :: ThrowResult.ThrowResult -> Game.Type.Game a -> Game.Type.Game a
withThrowing landed act = do
  previous <- State.get
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.throwing = Just landed, Scratch.rethrowRequested = False}})
  result <- act
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.throwing = Scratch.throwing (GameState.scratch previous), Scratch.rethrowRequested = Scratch.rethrowRequested (GameState.scratch previous)}})
  pure result

-- CR 123.6e's "that sticker": bind the placed sticker under @slot@, on
-- bindSlot's holder. Written only when a sticker was placed, so
-- happenedBetween needs no copy-across.
bindStickerSlot :: ObjectId.ObjectId -> SlotName.SlotName -> StickerRef.StickerRef -> GameState.GameState -> GameState.GameState
bindStickerSlot holder slot ref = overHolderBindings holder (Map.insert slot (Binding.toSticker ref))

-- CR 123.3c: a placement's ticket-cost cap, evaluated now; an unevaluable
-- cap is zero, so nothing above it is offered.
ticketCapOf :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Maybe Quantity.Type.Quantity -> Maybe Natural.Type.Natural
ticketCapOf resolving source controller legal gs =
  fmap (maybe 0 Integer.toNaturalSaturating . Quantity.evaluateFor (Slots.effectViewOf resolving source legal gs) (Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)) gs resolving source)

-- CR 607.5: link `entrant` to `source`, for the abilities that came with the
-- one resolving (Filter.EnteredWithSource): CR 607.2c's "put onto the
-- battlefield with" and CR 701.72c's "assimilated with"; through
-- LinkReaders.recordEntry, so only where the source can read it.
linkEntrant :: ObjectId.ObjectId -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
linkEntrant resolving source entrant gs =
  LinkReaders.recordEntry (EntryLink.MkEntryLink source (Game.readingAcquisition resolving source gs source) resolving) entrant gs

-- CR 603.7c: bind `target` into `slot` of `holder`'s binding environment, so a
-- delayed ability armed later in the SAME resolution can name the object.
-- `holder` is `resolving` -- the object ON THE STACK -- the same object
-- ArmDelayedTrigger captures from.
--
-- The slot IS visible to a later effect of the same fold: resolveSpellWith and
-- resolveModes each re-read Object.bindings before EACH effect (CR 608.2c), while
-- ArmDelayedTrigger and slotOne read live GameState rather than `chosen`.
bindSlot :: ObjectId.ObjectId -> SlotName.SlotName -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
bindSlot holder slot target = overHolderBindings holder (Map.insert slot (Binding.toObject target))

-- bindSlot's plural: bind EVERY object one instruction produced into `slot`, for
-- a card that refers back to all of them at once ("those tokens", "those cards",
-- CR 400.7j). Same holder and same further reason (CR 603.7c).
--
-- Readable mid-fold without either path's per-effect re-read, because every
-- reader goes through slotGroup, which reads the live board (resolvingBindings).
-- It has to: this rides the binding's `objects` field, while `chosen` reads only
-- `target`, where bindSlot's SINGLE object lands.
bindObjectsSlot :: ObjectId.ObjectId -> SlotName.SlotName -> Seq.Seq ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
bindObjectsSlot holder slot targets = overHolderBindings holder (Map.insert slot (Binding.toObjects targets))

-- What a destruction or an edict "put into a graveyard this way", bound for a
-- later effect to name, off the funnel's pairs (Event.destroyReturning,
-- Event.sacrificeAllReturning); Destroy's and PlayerSacrifices' `buried`. Bound
-- onto `resolving` and as a GROUP, which is where and how MoveToZone binds its
-- own arrivals (CR 400.7j) and the only shape every reader of a slot an
-- instruction defines can see: slotGroup reads live GameState unconditionally,
-- where a single binding would have to survive `chosen`.
--
-- Read off the board AFTER the funnel rather than off the funnel's answer,
-- because the answer names the incarnation and not where it ended up: a CR 614
-- replacement may send the permanent to exile instead (Rest in Peace), and then
-- nothing was put into a graveyard this way. A cancelled move (CR 616.1) has no
-- incarnation at all and is already Nothing.
--
-- A token is bound too: CR 701.8a and CR 701.21a move it to a graveyard, where
-- only CR 111.7's state-based action ends it. A reader saying "card" is kept
-- from it by CR 111.8, which refuses the token the move Come Back Wrong asks
-- (data/scenarios/board-effect's CR 111.6 case), or by Filter.IsCard
-- (Eumidian Wastewaker's count).
--
-- Nothing is bound when nothing arrives, MoveToZone's rule: no slot names an
-- empty set, so the later clause finds an unbound slot and does nothing. What
-- arrived is not tested here: "if a CREATURE card is put into a graveyard this
-- way" is the reader's filter, on the card as it is there (CR 109.2a, 400.7;
-- data/scenarios/come-back-wrong-leaves-a-destroyed-mutavault-in-its-owners-graveyard.json).
--
-- EVERY arrival of each permanent, not just the first: CR 713.8c gives an
-- effect that finds what a melded permanent becomes both cards, and CR 713.8e
-- counts a melded permanent as two CARDS put into a graveyard where Destroy's
-- `slot` counts it as one OBJECT destroyed.
bindBuried :: ObjectId.ObjectId -> SlotName.SlotName -> [(ObjectId.ObjectId, Seq.Seq ObjectId.ObjectId)] -> Game.Type.Game ()
bindBuried resolving slot moved = do
  after <- State.get
  let arrivals = Foldable.concatMap (filter (\oid -> isInAGraveyard oid after) . Foldable.toList . snd) moved
  Monad.unless (Foldable.null arrivals) (State.modify' (bindObjectsSlot resolving slot (Seq.fromList arrivals)))

-- CR 701.21a: the permanents the sacrifice funnel SACRIFICED between two states
-- of one resolution, under their battlefield ids, in log order -- never what an
-- instruction named, since a permanent it refused (CR 701.21a's control clause,
-- CR 101.2's "can't") was not sacrificed. Read off the
-- GameEvent.PermanentSacrificed entries, which the funnel records before any CR
-- 614 redirection, so a permanent Rest in Peace exiles instead still counts.
sacrificedBetween :: GameState.GameState -> GameState.GameState -> [ObjectId.ObjectId]
sacrificedBetween before after =
  do
    logged <- Foldable.toList (Seq.drop (Seq.length (TurnRegisters.events (GameState.turn before))) (TurnRegisters.events (GameState.turn after)))
    GameEvent.PermanentSacrificed sacrificed <- [LoggedEvent.event logged]
    pure (PermanentWasSacrificed.permanent sacrificed)

-- The one writer both binders above go through: rewrite the holder's bindings
-- wherever the holder now is. GameState.objects while it is on the stack, and
-- Snapshots.stackArchive once its own instruction has moved it off -- CR 201.5's
-- self-exile (Chronomantic Escape), where the move DEFINES a slot the clause
-- after it reads and CR 400.7 has already deleted the id it would sit on.
-- Parun.Engine.Resolve.Slots.resolvingBindings is the reading side of the same
-- fact, and Map.adjust makes the half that does not hold the object a no-op.
overHolderBindings :: ObjectId.ObjectId -> (Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName Binding.Type.Binding) -> GameState.GameState -> GameState.GameState
overHolderBindings holder f gs =
  let put obj = obj {Object.bindings = f (Object.bindings obj)}
   in gs
        { GameState.objects = Map.adjust put holder (GameState.objects gs),
          GameState.snapshots = (GameState.snapshots gs) {Snapshots.stackArchive = Map.adjust put holder (Snapshots.stackArchive (GameState.snapshots gs))}
        }

-- CR 608.2c: `slot` names an object loop's members on `holder` as a group, a
-- note happenedBetween reads so that clearing or filling it is no act.
noteLoopGroup :: ObjectId.ObjectId -> SlotName.SlotName -> GameState.GameState -> GameState.GameState
noteLoopGroup holder slot gs =
  gs {GameState.bookkeeping = (GameState.bookkeeping gs) {Bookkeeping.loopGroups = Map.insertWith Set.union holder (Set.singleton slot) (Bookkeeping.loopGroups (GameState.bookkeeping gs))}}

-- "Put into a graveyard this way" (CR 701.8a), asked of one CR 400.7 incarnation:
-- is it in a graveyard? A question about where the object ended up rather than
-- about the destruction, which is why it is asked of the board after the funnel
-- ran (see Effect.Destroy's arm).
--
-- WHOSE graveyard is not asked: CR 400.3 files the arrival under the owner and
-- no printed reader of this slot distinguishes them. Object.zone is the read
-- because it tracks the zone sets and answers in one lookup.
isInAGraveyard :: ObjectId.ObjectId -> GameState.GameState -> Bool
isInAGraveyard oid gs = case Game.lookupObject oid gs of
  Nothing -> False
  Just obj -> Object.zone obj == Zone.Graveyard

-- The default runner for the resolutions the live loop does not drive: a
-- PlaySubgame effect reports a draw and binds nothing. Parun.Engine.Engine passes
-- the real runner to BOTH halves of CR 730.1a's "spell or ability"
-- (resolveSpellWith, resolveModesWith), and to the instructions that never reach
-- the stack: CR 614.1c's as-enters effects, CR 615.5's prevention riders, CR
-- 614.1a's damage-replacement effects, CR 103.5b/103.6's hand actions and CR
-- 605.4a's triggered mana abilities (performManaAbility). Parun.GameSpec's "CR
-- 614.1c / 730.1b gameplay: an as-enters subgame's winner draws a card" proves
-- the as-enters road.
noSubgame :: Game.Type.Game Result.Result
noSubgame = pure Result.Drawn

-- CR 608.2d / 607.2d: the end of the choices `effects` made for their own
-- resolution alone -- a "color of your choice" (Distorting Lens) and the "that
-- color" of mana added (ManaAddition.choosesColor) -- each put back on `source`
-- as it stood on `before`, the board the ability began resolving on. Such a
-- choice is no "the chosen color" another ability of the source refers to, nor
-- one a later unit of its mana carries (Production.sourceChoicesOf); a linked one
-- (ChooseQuality.linked) stands. Parun.Engine.Cost.tapForManaWith ends a mana
-- ability's the same way. Proved by data/scenarios/mana-source's Distorting
-- Lens, Scuttlemutt and Synthetic Prism Myr scenarios; Shapeshifter's proves
-- the linked choice stands.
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

-- Bind the PLAYERS a resolution named into `slot` on `holder` -- one, or CR
-- 104.2c's winning team -- bindSlot's mirror with player recipients (ToPlayer)
-- rather than objects.
--
-- Every caller passes `resolving` -- the object on the stack, whose bindings both
-- resolution loops re-read before each effect: CR 730.1b's subgame winner and CR
-- 608.2d's chosen opponent are each read by the effect after the one that bound
-- it, through that re-read (`legalNow`).
--
-- A holder that no longer EXISTS writes to GameState.detachedBindings instead,
-- which `liveBindings` reads back. Map.adjust is silent on a missing key, so
-- without that branch the binding is simply dropped.
--
-- CR 730.5 is the branch's reason: a wish cast inside a subgame can take the
-- resolving spell's own card, and "the spell or ability that created the subgame
-- finishes resolving, even if it was created by a spell card that's no longer on
-- the stack" is what keeps the resolution going anyway. It is not the only way an
-- id can cease mid-resolution -- Effect.ExileThisSpell mints a fresh incarnation
-- (CR 400.7) and leaves the old id naming nothing too -- and the read side treats
-- both the same.
--
-- bindPlayersSlot is NOT given the same fallback: its one caller is CR
-- 118.12a's per-player gate, which cannot lose its holder. bindAmountSlot is,
-- for a spell is what a subgame can take.
bindPlayerSlot :: ObjectId.ObjectId -> SlotName.SlotName -> Set.Set PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
bindPlayerSlot holder slot players = bindOrDetach holder slot (Binding.toPlayers players)

-- One binding into `slot` on `holder`, or into GameState.detachedBindings once
-- `holder` names nothing: bindPlayerSlot's and bindAmountSlot's one writer.
bindOrDetach :: ObjectId.ObjectId -> SlotName.SlotName -> Binding.Type.Binding -> GameState.GameState -> GameState.GameState
bindOrDetach holder slot binding gs =
  let put obj = obj {Object.bindings = Map.insert slot binding (Object.bindings obj)}
   in if Map.member holder (GameState.objects gs)
        then gs {GameState.objects = Map.adjust put holder (GameState.objects gs)}
        else gs {GameState.detachedBindings = Map.insertWith Map.union holder (Map.singleton slot binding) (GameState.detachedBindings gs)}

-- The counters of the kinds a removal can take off each of these permanents, by
-- kind, the ones carrying none dropped.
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

-- The objects among these that carry the kind and can lose it, with how many
-- each carries: Parun.Engine.Cost.spreadRemovalCandidates' shape.
carrying :: GameState.GameState -> CounterKind.CounterKind Keyword.Type.Keyword -> [ObjectId.ObjectId] -> Map.Map ObjectId.ObjectId Natural.Type.Natural
carrying gs kind candidates = Map.filter (> 0) (Map.fromList (fmap (\candidate -> (candidate, Map.findWithDefault 0 kind (CounterRestriction.removable gs candidate))) candidates))

-- CR 608.2c: a loop's bindings joined across its runs, for an instruction
-- after it to name everything the body produced, over the fields a
-- body-defined name can hold: bindSlot's ONE object lands in `targets` and
-- bindObjectsSlot's batch in `objects`, both of them definitions rather than
-- targets (CR 115.10a), so nothing here is subject to CR 608.2b. Set union for
-- the one and append for the other, which keeps the mint order `objects` is
-- documented to carry. An `amount` is SUMMED, and so is each member's
-- `perMember` share: what the runs bound "this way" is all of it, Plague of
-- Vermin's "for each 1 life they paid this way" across every round, which
-- the plague-of-vermin scenario proves. mergeBinding's `<|>` is what the
-- remaining fields take, and no body-defined name populates them.
--
-- Where one run bound a batch and another ONE object, the one joins the batch,
-- which is all a reader of the slot is shown (Slots.objectRefObjects): the
-- scenario chaos-is-my-plaything-exiles-a-permanent-of-each-opponent-and-each-player-reveals-a-permanent
-- proves it.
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
-- from what the resolving object held before the first run; a run binding
-- none of them answers empty. Takes the pre-loop state.
producedAcross :: ObjectId.ObjectId -> Set.Set SlotName.SlotName -> GameState.GameState -> GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding
producedAcross resolving across gs0 =
  let bindingsOf gs = maybe Map.empty Object.bindings (Game.lookupObject resolving gs)
      beforeLoop = Map.restrictKeys (bindingsOf gs0) across
   in \gs -> Map.differenceWith (\now before -> if now == before then Nothing else Just now) (Map.restrictKeys (bindingsOf gs) across) beforeLoop

-- The runs producedAcross read, newest first, joined (joinAcross) onto the
-- resolving object's bindings as the loop ends.
joinRuns :: ObjectId.ObjectId -> [Map.Map SlotName.SlotName Binding.Type.Binding] -> GameState.GameState -> GameState.GameState
joinRuns resolving runs = overHolderBindings resolving (Map.union (Map.unionsWith joinAcross (reverse runs)))

-- A loop's per-run scope: the slots its body defines put back to
-- what the resolving object held before the first run, so a run that binds
-- nothing does not read what the previous run bound. Takes the pre-loop state
-- and answers the reset to apply before each run.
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

-- CR 608.2c: one player's run of a process each player goes through in turn. It
-- starts from what the slots in `bound` held before the first run (rescopeRun),
-- and what it binds joins what the runs before it bound (joinRuns), for an
-- instruction after the process to name. Takes the pre-process state.
scopedRun :: ObjectId.ObjectId -> Set.Set SlotName.SlotName -> GameState.GameState -> Game.Type.Game a -> Game.Type.Game a
scopedRun resolving bound gs0 run = do
  let produced = producedAcross resolving bound gs0
  earlier <- State.gets produced
  State.modify' (rescopeRun resolving bound gs0)
  result <- run
  State.modify' (\gs -> joinRuns resolving [produced gs, earlier] gs)
  pure result

-- CR 701.8b: bind how many permanents a destruction actually destroyed into
-- `slot` on `resolving`, readable as Quantity.InSlot. Binds a NUMBER, which
-- rides the binding field CR 601.2b's chosen X rides.
--
-- The holder is the resolving object and never the effect's source: the number
-- belongs to this one resolution. A source still on the battlefield would keep
-- it, and lend it to another of its abilities waiting on the stack (CR 603.12)
-- or to a later resolution whose own instruction was declined (CR 608.2c). The
-- scenarios
-- cr-608-2b-isareth-s-waiting-trigger-judges-its-target-by-the-x-paid-for-it and
-- cr-608-2c-goblin-bomb-declined-repeats-neither-a-won-flip-nor-a-lost-one
-- prove each. The source is also free to leave (CR 113.7a), which
-- flameblast-dragon-keeps-its-x-when-sacrificed-to-pay-for-it proves.
--
-- A permanent is written only where it is itself the resolving object, having
-- no stack object to stand for it (Effect.runCarrying).
--
-- Where that object has ceased -- CR 730.5's resumed resolution, a wish inside
-- the subgame having taken the spell's own card -- the amount goes to
-- GameState.detachedBindings, which Quantity.InSlot reads back.
-- Parun.OutsideTheGameSpec's Synthetic Subgame Tithe case proves it.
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
-- it to the other's previous total, both read off the one `gs`. Nothing where
-- the exchange won't happen: a side is gone (CR 701.12a) or can't reach its new
-- total (CR 119.7-8). Shared by the ExchangeLifeTotals arm and
-- effectIsImpossible, so the offer and the exchange cannot disagree.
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

-- CR 119.5 / 701.12c: move a player's life total by a delta. A DOWNWARD delta is
-- a life loss and goes through Event.resolveLifeLoss first, CR 614.1's funnel for
-- the class, so a replacement watching life loss reaches it and the SETTLED loss
-- is what moves the total -- which is why a player may end up somewhere other
-- than the total the effect named. An upward delta is a life GAIN and goes
-- through Event.resolveLifeGain, the same funnel one direction over -- CR 119.5
-- spelling a higher total as the player gaining "the necessary amount of life",
-- and CR 701.12c saying out loud that "replacement effects may modify these gains
-- and losses".
--
-- The one road for every arm that arrives at a TOTAL rather than at an amount:
-- Effect.SetLifeTotal, Effect.ExchangeLifeTotals and
-- Effect.RedistributeLifeTotals.
--
-- `settle` is Event.drawSeries', for the draws Lich makes in a gain's place. A
-- caller holds them until its whole event has happened (CR 121.7,
-- Event.holdingDraws), which data/scenarios/zone-change/cr-121-7-lich-s-draws-*
-- prove for each.
--
-- Answers the signed change the player's total actually made, for
-- Effect.ExchangeLifeTotals' tally: read off the total rather than the funnel's
-- answer, since a CR 614.6 arm writing the replacing event itself (Tainted
-- Remedy's loss in a gain's place) leaves the funnel answering 0.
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

-- CR 701.23: do to a found card what the search said -- a move, a CR 701.20a
-- reveal, or both, every move through the CR 400.7 funnel.
--
-- Answers what Search.slot binds: the incarnations a move minted (CR 400.7), the
-- found card itself where the instruction only revealed it, and nothing where a
-- move did not happen.
-- CR 400.11b: where a card a search found outside the game arrives, and whether
-- it is shown (CR 701.23e), for a destination that can take one: Invasion of
-- Arcavios's "reveal it, and put it into your hand". Nothing for the rest, which
-- then offers nothing out there -- MTGJSON dump of 2026-08-23, text "search"
-- with "outside the game": Invasion of Arcavios and Turtles Forever alone; a
-- search sending a card from outside the game onto the battlefield would
-- refute it.
--
-- Turtles Forever's "then reveal those cards", whose later clauses put each
-- into a hand or the library, arrives nowhere (Just Nothing): CR 400.11 keeps
-- the card out there until one of those clauses brings it in
-- (Event.holdFound).
outsideArrival :: SearchDestination.SearchDestination -> Maybe (Maybe OutsideDestination.OutsideDestination, Bool)
outsideArrival destination = case destination of
  SearchDestination.RevealThenHand -> Just (Just OutsideDestination.Hand, True)
  SearchDestination.Hand -> Just (Just OutsideDestination.Hand, False)
  SearchDestination.Reveal -> Just (Nothing, True)
  SearchDestination.Battlefield -> Nothing
  SearchDestination.BattlefieldTapped -> Nothing
  SearchDestination.Exile -> Nothing
  SearchDestination.BattlefieldAttachedOrHand -> Nothing
  SearchDestination.BattlefieldAttached -> Nothing
  SearchDestination.Stay -> Nothing
  SearchDestination.RevealThenTop -> Nothing
  SearchDestination.Top {} -> Nothing

-- CR 701.24b: whether the found cards stay in the library, left out of its
-- shuffle, to be put on top after it -- and how many cards then go back above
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

-- CR 701.24: whether the search's own sentence shuffles the library it read --
-- every arm but the two that leave the found cards for a later clause.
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

-- Search.differentIn and ChosenCardFromAmong.differentIn: the cards, in order,
-- that keep the group apart -- Event.differingKept over the projection.
differing :: Set.Set DifferentIn.DifferentIn -> GameState.GameState -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
differing axes gs = Event.differingKept (Target.objectDiffering axes gs)

-- Search.sharing: the cards, in order, that hold one value of the trait in
-- common with every card kept ahead of them (CR 205.3i), the first always kept.
-- No trait is no constraint.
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
-- for a distinct description together with every card kept ahead of them. No
-- descriptions is no constraint. Greedy over the searcher's order is exact,
-- since the cards matchable to distinct descriptions form a transversal
-- matroid: every maximal such set is a largest one. Each check is exhaustive,
-- which the printed descriptions keep small. Over any cards, so a search's find
-- outside the game is held to it beside its zones' (CR 701.23j).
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
-- takes: matchDescriptions' descriptions, and chooseCardFromAmong's colors.
distinctlyAssigned :: (Ord v) => [[v]] -> Bool
distinctlyAssigned =
  let go used members = case members of
        [] -> True
        options : more -> Foldable.any (\v -> not (Set.member v used) && go (Set.insert v used) more) options
   in go Set.empty

-- One found card's move, a member of the search's batch whose board is `asOf`
-- (Event.changeZoneInBatch). `counters` is Search.counters, frozen: what a card
-- put onto the battlefield enters with (CR 122.6). `under` is Search.under's
-- player, the searcher where the card names none (CR 110.2a). `siblings` are
-- what the search's earlier finds put onto the battlefield (CR 614.12).
putFound :: Settle.Settle -> ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId -> PlayerId.PlayerId -> PlayerId.PlayerId -> Maybe Recipient.Recipient -> SearchDestination.SearchDestination -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural -> ObjectId.ObjectId -> Game.Type.Game [ObjectId.ObjectId]
putFound settle resolving asOf siblings searcher under subject destination counters cardId =
  -- CR 110.2a: the searcher puts the find there, whoever it enters under
  -- (Holder.Putter).
  let putting = Event.puttingBy (if under == searcher then Nothing else Just searcher)
   in case destination of
        -- Nature's Lore's "put that card onto the battlefield", and Evolving Wilds'
        -- "put it onto the battlefield tapped": CR 110.5b's default, or the card's
        -- own rider, is the one difference between the two arms. Yavimaya Dryad's
        -- find enters under its target player (Search.under); the scenario
        -- yavimaya-dryad-puts-its-forest-under-the-target-opponent is the proof. The
        -- untapped arm's `under` is a fence: Parun.EffectLintSpec keeps it the
        -- searcher.
        SearchDestination.Battlefield -> putting (putOntoBattlefield settle asOf siblings under TapState.Untapped counters cardId)
        SearchDestination.BattlefieldTapped -> putting (putOntoBattlefield settle asOf siblings under TapState.Tapped counters cardId)
        -- The reveal comes FIRST, in the card's own order, and CR 701.20b makes that an
        -- order rather than decoration: revealing does not move the card. The two lines
        -- do not commute -- swapped, CR 400.7 has already ceased `cardId` and the
        -- reveal shows nothing.
        SearchDestination.RevealThenHand -> do
          Event.revealResolving resolving searcher cardId
          Foldable.toList <$> Event.changeZoneInBatchReturning settle asOf cardId Zone.Hand
        -- Hoarding Dragon's "exile it": the move alone, with NO Event.reveal ahead of
        -- it (CR 701.23e). Which card this instruction exiled is CR 607.2a's link,
        -- filed by recordExiledWith off the effect that ran rather than here.
        SearchDestination.Exile -> Foldable.toList <$> Event.changeZoneInBatchReturning settle asOf cardId Zone.Exile
        -- Auratouched Mage's "put that Aura card onto the battlefield attached to it",
        -- and Sovereigns of Lost Alara's "put it onto the battlefield attached to that
        -- creature", and Curse of Misfortunes' "attached to that player". WHICH
        -- object or player "it" is, is Search.subject, resolved by the arm that ran
        -- the search -- the same value its filter asked CR 701.3a about, so the offer
        -- and the move cannot name different hosts. A subject naming nothing is
        -- attachFound's undefined host.
        SearchDestination.BattlefieldAttached -> attachFound settle asOf siblings searcher subject counters cardId
        -- The arm above with the card's second sentence added: "If this creature is
        -- still on the battlefield ... Otherwise, reveal the Aura card and put it into
        -- your hand."
        --
        -- The OUTER branch is that printed "If ... Otherwise", asked of the SUBJECT's
        -- liveness rather than of attachmentFor's Nothing. The two are different
        -- questions and the rules give them opposite answers: an Aura a LIVE host
        -- cannot legally hold stays in the library (CR 303.4i), while an Aura whose
        -- host has gone is revealed and put into its owner's hand (CR 608.2h; CR 113.7a
        -- is what keeps the ability resolving at all with its source gone). Branching
        -- on Nothing alone would send the first of those to the hand.
        --
        -- The ORDER of those two questions is a REGRESSION FENCE rather than a proven
        -- behaviour: rule 303.4i's Nothing is unreachable for the one card that reaches
        -- this arm, whose filter names Filter.CanAttachToSubject, so both readings
        -- produce the same board and swapping them reddens nothing. A card whose search
        -- filter did NOT ask rule 701.3a would be its observer.
        --
        -- A player host is never on the battlefield, so it takes the hand branch.
        SearchDestination.BattlefieldAttachedOrHand -> do
          gs <- State.get
          if maybe False (\host -> Set.member host (GameState.battlefield gs)) (Recipient.objectOf =<< subject)
            then attachFound settle asOf siblings searcher subject counters cardId
            else do
              -- CR 701.20b makes the order matter, for RevealThenHand's reason above:
              -- swapped, CR 400.7 has already ceased `cardId` and the reveal shows
              -- nothing. The reveal is the CARD's own instruction (CR 701.23e), which
              -- is why it is written here rather than in the searching rule.
              Event.revealResolving resolving searcher cardId
              Foldable.toList <$> Event.changeZoneInBatchReturning settle asOf cardId Zone.Hand
        -- Grim Reminder's "reveal it": CR 701.20b leaves the card in the library, so the
        -- object found is the object a later clause names.
        SearchDestination.Reveal -> do
          Event.revealResolving resolving searcher cardId
          pure [cardId]
        -- Doomsday's: the same, with no reveal (CR 701.23e).
        SearchDestination.Stay -> pure [cardId]
        -- Mystical Tutor's "reveal it": the card stays in the library through the
        -- Search arm's shuffle, which leaves it out, until the move to the top after it.
        SearchDestination.RevealThenTop -> do
          Event.revealResolving resolving searcher cardId
          pure [cardId]
        -- Cruel Tutor's: the same, with no reveal (CR 701.23e). The scenario
        -- visibility/cr-701-23e-private-look-cruel-tutor-puts-its-find-on-top-unrevealed
        -- is the proof.
        SearchDestination.Top {} -> pure [cardId]
        -- Rhystic Tutor's "put that card into your hand": the move alone, with no
        -- reveal, CR 701.23e.
        SearchDestination.Hand -> Foldable.toList <$> Event.changeZoneInBatchReturning settle asOf cardId Zone.Hand

-- CR 303.4's entry-attached move, shared by putFound's two attaching arms so the
-- sentence they have in common is written once.
--
-- The seed is the RECIPIENT Attach.attachmentFor produced rather than a
-- hand-built ToObject, for the reason Event.changeZoneAttaching's CR 303.4f arm
-- gives: Sba.stillLegalEnchant compares the (pool, tag) pair, so a mismatched tag
-- would have CR 704.5m bury the Aura on the next pass.
--
-- Supplying a seed at all is what keeps CR 303.4f's host prompt out of this move:
-- the effect DOES specify what the Aura will enchant, so its controller chooses
-- nothing.
--
-- CR 110.2a: it enters under the SEARCHER, the player whose effect is putting it
-- there, as putOntoBattlefield's entries do, and is judged as the searcher's
-- (Attach.entryAttachmentFor), as the search's own offer judges it. A
-- regression fence: every card in data/cards with an attaching search
-- destination (Auratouched Mage, for one) searches its controller's own zones,
-- so owner and searcher coincide.
--
-- An illegal or undefined host is CR 303.4i's "the Aura remains in its current
-- zone" for an Aura, and CR 301.5e / 303.4h's unattached entry for anything
-- else: Danitha, Benalia's Hope's Equipment with Danitha gone, which the attach
-- scenario named for CR 301.5e proves.
attachFound :: Settle.Settle -> GameState.GameState -> Set.Set ObjectId.ObjectId -> PlayerId.PlayerId -> Maybe Recipient.Recipient -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural -> ObjectId.ObjectId -> Game.Type.Game [ObjectId.ObjectId]
attachFound settle asOf siblings searcher host counters cardId = do
  gs <- State.get
  -- CR 608.2f: judged before any of the finds moved, as the offer was. The
  -- scenario aura/cr-303-4f-bruna-puts-rancor-beside-tattoo-ward-onto-herself
  -- proves it.
  case Monad.mfilter (Attach.hostStands siblings gs) host >>= \h -> Attach.entryAttachmentFor searcher cardId h (Event.batchBoard cardId (Just asOf) gs) of
    Nothing
      | Set.member Subtype.Aura (Projection.subtypesOf cardId gs) -> pure []
      | otherwise -> putOntoBattlefield settle asOf siblings searcher TapState.Untapped counters cardId
    Just seed ->
      Foldable.toList
        <$> Event.changeZoneAttaching settle (Just asOf) siblings cardId Zone.Battlefield LibraryPosition.defaultValue (Just seed) TapState.Untapped (Map.mapKeys EntryCounter.unconditional counters) (Just searcher) Nothing Facing.FaceUp False False CarryOver.NotCarried False Seq.empty

-- Put a found card onto the battlefield under `controller`, untapped or tapped
-- as the card says.
--
-- CR 110.2a: putFound's controller is the SEARCHER unless Search.under names
-- another, attachFound's reading -- Eternal Dominion's "search target
-- opponent's library ... put that card onto the battlefield under your
-- control". Parun.CastSpec's Eternal Dominion cases prove it.
--
-- The tap state rides the move rather than a write after it, for CR 603.2e's
-- reason: this is the permanent ENTERING tapped, and an ability that triggers
-- when a permanent "becomes tapped" doesn't trigger if it enters in that state.
putOntoBattlefield :: Settle.Settle -> GameState.GameState -> Set.Set ObjectId.ObjectId -> PlayerId.PlayerId -> TapState.TapState -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural -> ObjectId.ObjectId -> Game.Type.Game [ObjectId.ObjectId]
putOntoBattlefield settle asOf siblings controller tapped counters cardId =
  Foldable.toList
    <$> Event.changeZoneAttaching settle (Just asOf) siblings cardId Zone.Battlefield LibraryPosition.defaultValue Nothing tapped (Map.mapKeys EntryCounter.unconditional counters) (Just controller) Nothing Facing.FaceUp False False CarryOver.NotCarried False Seq.empty

-- `arranger` puts the cards `cards` names back into a pile -- `holder`'s
-- library, or their side deck of a kind -- in an order they state: at the
-- positions those cards already occupy, or moved to a stated end. CR 401.4's
-- owner for a search's find, the instruction's player (CR 608.2c) for
-- Effect.Arrange; Nothing for a random order nobody states.
--
-- The pile is REWRITTEN rather than funnelled through Event.changeZone, for
-- Event.decideScry's reason one rule over: nothing crosses a zone boundary, so
-- CR 400.7 mints no new incarnation and the ids the prompt named are the ids
-- that move; CR 701.20d / 701.20e's new objects come after
-- (Event.reorderLibrary).
--
-- ASKED AT TWO OR MORE, which is rule 401.4's own count: one card has one
-- order, and the engine does not raise a question with a single answer. Two
-- cards are two distinct objects however alike their printings, so
-- indistinguishable here means "fewer than two cards to arrange" and nothing
-- else -- a player who knows the order of the top two cards of their library
-- can tell the two answers apart at their next draw.
--
-- The cards are taken in PILE order (top first) rather than in the order the
-- reference swept them, which is what makes the answer's indices mean what
-- Prompt.ArrangeLibraryCards says they mean; Prompt.ArrangeLibraryArrivals
-- reads from the stated end inward. A card the reference named that has left
-- the pile since (CR 603.7c) is simply not among them.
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
      -- No arranger is text stating a random order: Prompt.Shuffle, the
      -- channel LibraryPlacement.RandomOrder's move takes.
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
-- or the side deck holding it (CR 901.15c: under the single planar deck option,
-- the communal one's holder).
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

-- Put `ordered` back at the positions `moving` occupies in `whole`, leaving
-- every other card where it was. Game.permute answers a permutation of `moving`
-- whatever it is given, so `ordered` never runs short.
refill :: [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
refill whole moving ordered =
  let step remaining oid = case (Foldable.elem oid moving, remaining) of
        (True, next : rest) -> (rest, next)
        _ -> (remaining, oid)
   in snd (Traversable.mapAccumL step ordered whole)

-- CR 701.25a: one player's surveil DECISION -- Event.decideScry's shape over a
-- different destination, answered with the library order that stays and the
-- cards bound for the graveyard. Nothing for an empty library, which is still a
-- surveil (CR 701.25d) with nothing to ask.
--
-- Like Event.decideScry, a one-card library is still asked: the graveyard and
-- the top of the library are two different places.
decideSurveil :: Integer -> PlayerId.PlayerId -> Game.Type.Game (PlayerId.PlayerId, Maybe ([ObjectId.ObjectId], [ObjectId.ObjectId], [ObjectId.ObjectId]))
decideSurveil n pid = do
  gs <- State.get
  let (looked, beneath) = Event.topCards n pid gs
  if Foldable.null looked
    then pure (pid, Nothing)
    else do
      -- CR 701.25a: the cards are looked at before the split is chosen.
      Foldable.traverse_ (Event.look pid) looked
      answer <- Game.choose (Prompt.ChooseSurveil (Decide.deciderFor pid gs) pid looked)
      let (toGraveyard, onTop) = Event.splitLooked looked answer
      pure (pid, Just (onTop, beneath, toGraveyard))

-- One decided surveil's move. Half of it IS a zone change: the graveyard cards
-- go through Event.changeZoneInBatch in the order the answer named them, so the
-- first named ends up deepest (CR 404.1), an order that is the player's rather
-- than the engine's (CR 404.3) -- so the scope does not ask for it again
-- (Event.arrangedAlready).
--
-- Answers the ids the graveyard moves ARRIVED at (CR 400.7), in the order the
-- surveiller chose them.
applySurveil :: Settle.Settle -> (PlayerId.PlayerId, Maybe ([ObjectId.ObjectId], [ObjectId.ObjectId], [ObjectId.ObjectId])) -> Game.Type.Game [ObjectId.ObjectId]
applySurveil settle (pid, decision) = fmap Foldable.fold . Traversable.for decision $ \(onTop, beneath, toGraveyard) -> do
  -- Order-independent: Game.removeFromZones takes each mover out of the library
  -- by identity rather than by position.
  State.modify' (Event.reorderLibrary pid onTop (onTop <> beneath))
  -- ONE event (CR 608.2f) on ONE board, and one CR 401.4 scope for a redirect
  -- into a library.
  Event.simultaneously $ do
    before <- State.get
    arrived <- traverse (\c -> Event.removing Removal.Surveil c (Event.changeZoneInBatchReturning settle before c Zone.Graveyard)) toGraveyard
    State.modify' (Event.arrangedAlready (Foldable.fold arrived))
    pure (Foldable.toList (Foldable.fold arrived))

-- CR 701.29a: one player's fateseal -- Event.decideScry's question over an
-- opponent's library.
--
-- TWO choices, both the fatesealer's and in this order: which opponent, then how
-- to split. The first is elided at one candidate (CR 102.2) and filtered rather
-- than trusted (Players.chooseOne); the library's owner is asked neither. The
-- look is the fatesealer's alone (Event.look), logged as Event.decideScry's is.
fatesealOne :: ObjectId.ObjectId -> Integer -> PlayerId.PlayerId -> Game.Type.Game ()
fatesealOne source n pid = do
  gs <- State.get
  victim <- Players.chooseOne pid source Nothing (Players.offer pid gs PlayerRelation.Opponent)
  Foldable.for_ victim $ \owner -> do
    -- Re-read rather than reusing the state the opponent choice was made
    -- against: a prompt is the one place this function yields.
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

-- CR 701.30b: "Clash with an opponent" -- the controller chooses an opponent,
-- and the two of them clash (CR 701.30c). `named` is the player a card names
-- instead (Marvo, Deep Operative's "defending player"), and nobody is chosen; a
-- named player who has left leaves the controller clashing alone
-- (docs/decisions/whether-you-clash-with-a-player-who-has-left.md). Answers 1
-- where the CONTROLLER won the clash and 0 otherwise, which is what the opcode
-- binds at its slot, beside the player clashed with, none where there was none;
-- each clashing player's outcome is recorded for a "whenever you clash" trigger.
--
-- Every decision here is a player's, in this order: which opponent (the
-- controller's, elided at one candidate by CR 102.2 and filtered rather than
-- trusted -- fatesealOne's posture), then where each clashing player puts the
-- card they revealed (their own, CR 701.30a).
--
-- The reveal is PUBLIC (CR 701.30c) and so rides Event.reveal, unlike scry's
-- private look at the same position. It is also SIMULTANEOUS, which is why every
-- card is revealed before any player is asked and why the prompt carries all of
-- them: neither player decides from a board the other has already changed, and
-- both see both cards.
--
-- The moves come after every decision, rule 701.30c's last clause ("then those
-- cards move at the same time"). Two clashing players have two libraries, so the
-- rewrites cannot interfere; the order is still the rule's rather than an
-- accident of the loop.
--
-- An EMPTY library reveals nothing and so cannot win (CR 701.30d asks for a card
-- that player revealed). CR 609.3 leaves the rest of the instruction to do what
-- it can.
clash :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Maybe [PlayerId.PlayerId] -> Game.Type.Game (Natural.Type.Natural, [PlayerId.PlayerId])
clash resolving source controller named = do
  gs <- State.get
  with <- case named of
    Just pids -> pure (Just pids)
    Nothing -> fmap (fmap List.singleton) (Players.chooseOne controller source Nothing (Players.offer controller gs PlayerRelation.Opponent))
  case with of
    -- Every other seat has left (CR 104.2a): nobody to clash with, so rule
    -- 701.30b's instruction does nothing and nobody won.
    Nothing -> pure (0, [])
    Just opponents -> do
      -- Re-read rather than reusing the state the opponent choice was made
      -- against: a prompt is the one place this function yields.
      before <- State.get
      let clashers = filter (\pid -> Foldable.elem pid (controller : opponents)) (Game.apnapOrder before)
          topOf pid = case Game.cardsIn Zone.Library pid before of
            top : _ -> Just (pid, top)
            [] -> Nothing
          revealed = Maybe.mapMaybe topOf clashers
      Foldable.traverse_ (uncurry (Event.revealResolving resolving)) revealed
      -- CR 701.30d: the comparison is against the cards as they were revealed,
      -- read once here rather than per decision, so no player's choice can move
      -- it. A library card has a mana value (CR 202.3), and an id nothing is
      -- filed under has none and so wins nothing.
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
                -- The engine never makes the player's choice, but does not ask a
                -- question with one answer either: a revealed card that is the
                -- whole library is already at both ends.
                let alone = Foldable.length (Game.cardsIn Zone.Library pid asked) <= 1
                    earlier = fmap (\(who, _, at) -> (who, at)) made
                position <-
                  if alone
                    then pure LibraryPosition.Top
                    else Game.choose (Prompt.ChooseClash (Decide.deciderFor pid asked) pid source top public earlier)
                pure (made |> (pid, top, position))
          Foldable.foldlM decide Seq.empty revealed
      -- Only a card put on the bottom is reordered: CR 701.30a's player "may
      -- then put that card on the bottom", and keeping it on top puts nothing.
      Foldable.for_ decisions $ \(pid, top, position) ->
        Monad.when (position == LibraryPosition.Bottom) $ do
          moving <- State.get
          let whole = Game.zoneMembers Zone.Library pid moving
          State.modify' (Event.reorderLibrary pid [top] (filter (/= top) whole <> [top]))
      -- Each of them clashed, an empty library included
      -- (docs/decisions/whether-a-player-with-an-empty-library-clashes.md).
      -- Recorded after the moves: a "whenever you clash" ability "triggers
      -- after the clash ends" (Entangling Trap's reminder text).
      Foldable.for_ clashers $ \pid -> do
        let wonIt = wonBy pid
        State.modify' (Event.recordEvent (GameEvent.CountedAct (CountedAct.MkCountedAct PlayerAction.Clash pid (if wonIt then 1 else 0) Nothing)))
        Monad.when wonIt (State.modify' (Event.recordAct PlayerAction.WinClash pid))
      pure (if wonBy controller then 1 else 0, opponents)

-- CR 701.44a: one permanent's explore.
--
-- The controller comes from LAST KNOWN INFORMATION (CR 701.44c), so a permanent
-- killed while the instruction was on the stack still explores; its counter then
-- lands on nothing while the reveal and the choice still happen, which is rule
-- 701.44b's "even if some or all of those actions were impossible".
--
-- The reveal is PUBLIC (CR 701.20a) and so rides Event.reveal, unlike scry's
-- private look at the same position.
--
-- "If a land card is revealed" is asked of the revealed card's own CR 613
-- projection: rule 613.1 starts from the actual object and names no zone, so a
-- library card is folded exactly as a permanent is, and a layer-4 type change
-- (CR 613.1d) reaches it there. An id nothing is filed under projects no card
-- types, so it is no land card -- the answer the printed face gave.
exploreOne :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game ()
exploreOne settle resolving = exploreSpent settle resolving Set.empty

-- exploreOne, offered to none of the rows in `spent` (CR 614.5).
exploreSpent :: Settle.Settle -> ObjectId.ObjectId -> Set.Set CandidateId.CandidateId -> ObjectId.ObjectId -> Game.Type.Game ()
exploreSpent settle resolving spent oid = do
  -- CR 122.6 through the one counter funnel, so a CR 614.1 counter replacement
  -- (Hardened Scales) gets its opportunity against this placement too.
  let grow pid = Monad.void (Event.putCounters (CounterCause.ByEffect pid) oid CounterKind.PlusOnePlusOne 1)
  known <- State.get
  -- CR 614.1a: the explore is one replaceable instruction, the connive's
  -- posture (conniveOne); Twists and Turns scries first, then leaves it
  -- standing. The scenario
  -- twists-and-turns-scries-before-a-creature-you-control-explores proves it.
  settled <- Traversable.for (Projection.controllerWithLastKnown oid known) $ \controller ->
    Event.applyReplacementsFully settle Nothing Set.empty Map.empty spent (ProposedEvent.WouldPerform PlayerInstruction.Explore (Just oid) controller 1)
  let performed = do
        (outcome, _, _, _, _, _, _, applied) <- settled
        (pid, times) <- outcome >>= Replacement.asPerformed PlayerInstruction.Explore
        pure (pid, times, applied)
  case performed of
    -- An id nothing was ever filed under: nobody explores and nothing happens.
    Nothing -> pure ()
    -- Topography Tracker's "it explores, then it explores again": each is an
    -- explore of its own, which the rows not yet applied may replace;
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
          -- of 2023-11-10), the snapshot Event.revealResolving showed.
          pure (Just (Revealed.MkRevealed pid top RevealCause.Ordinary (Projection.projectShown top after)))
      -- CR 701.44b: the permanent explores once the whole of rule 701.44a is
      -- done, so this comes after every branch above. Inside the Just, since an
      -- id nobody ever controlled explores nothing; but not inside the library
      -- case, that rule firing even when the actions were impossible. An empty
      -- library revealed no card, so the explore was of neither a land card nor
      -- a nonland card.
      State.modify' (Event.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Explore oid revealed Nothing [] Nothing)))

-- Steps an instruction performs one after another (CR 701.34a, 701.44d,
-- 701.50c), the board filed between them for CR 603.4 and CR 603.8 --
-- between-instructions' cr-701-* scenarios prove it. The last one's is filed as
-- the instruction ends (Resolve.Effect.applyEffectWith).
inTurn :: [Game.Type.Game a] -> Game.Type.Game [a]
inTurn steps = case steps of
  [] -> pure []
  first : rest -> (:) <$> first <*> traverse (State.modify' Trigger.fileBoards *>) rest

-- CR 701.50d: one permanent's connive N. Rule 701.50a's bare connive is this
-- with N of one, so there is no second road.
--
-- The controller comes from last known information (CR 701.50b), so a permanent
-- gone before the instruction resolves still connives: its controller draws and
-- discards, and the counters land on nothing -- the id is gone (CR 400.7), so
-- putCounters places none.
--
-- CR 701.50e: connive 0 is not a connive. No draw, no discard, no counter, and
-- none of CR 701.50f's event below. Parun.CardTriggerSpec's Spymaster's Vault
-- group proves it.
--
-- "Nonland" is asked of each card the discard funnel MINTED, through its CR 613
-- projection, exploreOne's reading: the hand incarnation is gone by then, and a
-- double-faced card in a graveyard has only its front face's characteristics
-- (CR 712.6a). A card discarded unrevealed into a hidden zone is no nonland
-- card, its type being undefined (CR 701.9c;
-- docs/decisions/whether-a-hidden-discard-is-a-nonland-card.md); the
-- hypnotic-grifter-gets-no-counter-* scenario proves it.
conniveOne :: Settle.Settle -> Natural.Type.Natural -> ObjectId.ObjectId -> Game.Type.Game ()
conniveOne settle proposed oid = Monad.when (proposed > 0) $ do
  gs <- State.get
  -- CR 614.1a: the connive is one replaceable instruction, settled before the
  -- draw inside it (CR 616.1g); Leader, Super-Genius draws first, then leaves
  -- it standing. The scenario
  -- leader-super-genius-draws-before-a-creature-you-control-connives proves it.
  settled <- Traversable.for (Projection.controllerWithLastKnown oid gs) $ \controller ->
    Event.applyReplacementsIn settle Nothing Set.empty Set.empty (ProposedEvent.WouldPerform PlayerInstruction.Connive (Just oid) controller proposed)
  Foldable.for_ (Monad.join settled >>= Replacement.asPerformed PlayerInstruction.Connive) $ \(pid, n) -> Monad.when (n > 0) $ do
    -- CR 121.2a: the N-card draw is one replaceable instruction, settled before
    -- any of CR 121.2's individual draws, `settle` run between them (CR
    -- 614.11a).
    Event.drawInstruction settle DrawKind.Other Set.empty pid n
    drawn <- State.get
    let held = Game.cardsIn Zone.Hand pid drawn
    -- The discard is N however many cards the draw actually delivered (CR
    -- 701.50d), and CR 609.3 clamps it to the hand.
    chosen <-
      if n >= Natural.length held
        -- CR 609.3: discarding the whole hand is "as much as possible," so it is
        -- forced -- no choice, so no prompt.
        then pure held
        else do
          -- CR 701.9b: the discarding player chooses which cards. Filtered,
          -- completed and deduplicated, Effect.Discard's posture; this branch is
          -- reached only when the hand is LARGER than N, so every omitted card is
          -- one the player could have discarded.
          answer <- Game.choose (Prompt.ChooseDiscard (Decide.deciderFor pid drawn) pid held n Seq.empty)
          let valid = ListUtils.nubOrd (filter (\c -> Foldable.elem c held) answer)
              filler = filter (\c -> Foldable.notElem c valid) held
          pure (List.genericTake n (valid <> filler))
    -- One event group: CR 701.50d discards the N cards as one action.
    cause <- State.gets Event.resolvingDiscardCause
    moved <- Event.simultaneously (fmap (Foldable.concatMap Foldable.toList) (traverse (Event.discardReturning settle cause Nothing pid) chosen))
    after <- State.get
    let nonland c = Count.findableAfterMove after c && not (Set.member CardType.Land (Filter.cardTypes (Projection.viewOfObject c after)))
        grown = Natural.length (filter nonland moved)
    -- CR 701.50d: one counter per nonland card discarded, CR 122.6 through the
    -- one counter funnel, as exploreOne's grow.
    Monad.when (grown > 0) $ do
      -- CR 603.8: the cards are discarded before the counters go on.
      State.modify' Trigger.fileBoards
      Monad.void (Event.putCounters (CounterCause.ByEffect pid) oid CounterKind.PlusOnePlusOne grown)
    -- CR 701.50f: the permanent connives once the whole of rule 701.50d is done,
    -- so this comes after every step above and fires even where they were
    -- impossible -- exploreOne's CR 701.44b line. Inside the Just, since an id
    -- nobody ever controlled connives nothing; CR 701.50e's zero never reaches
    -- here, the guard above having returned.
    State.modify' (Event.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Connive oid Nothing Nothing [] Nothing)))

-- CR 702.26e: the objects a resolving effect that changes characteristics or
-- control freezes (CR 611.2c), less every phased-out permanent -- even one it
-- names specifically, as a `self` group slot does -- and, CR 400.7, every id
-- that has left its zone and so names no object. ModifyTarget's arm and
-- installControl are the callers. Parun.PhasingSpec's two "CR 702.26e a
-- phased-out permanent is left out of a resolving ..." cases are the proof, one
-- per caller; data/scenarios/kain-traitorous-dragoon-gone-before-its-trigger-resolves-gives-no-cards-treasures-or-life-loss.json
-- proves the departed id. A card intensifying itself is no exception:
-- docs/decisions/whether-a-card-that-has-moved-still-intensifies.md.
frozenAffected :: GameState.GameState -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
frozenAffected gs = filter (\oid -> Map.member oid (GameState.objects gs) && not (Phasing.isPhasedOut oid gs))

-- CR 613.1b / 611.2c: install a layer-2 control effect giving `recipient` the
-- objects `ref` names, for `duration` -- GainControl's arm. `mSlot` takes the
-- objects the stored effect affects (CR 608.2c), `recipient`'s own among them
-- (the Mob Rule ruling of 2014-11-24). `board` is the one the action began on
-- (actionBoard), which names the objects and says what bars them (CR 608.2f).
-- data/scenarios/mob-rule-untaps-and-hastes-every-big-creature-alices-own-included.json
-- is the proof.
installControl :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Duration.Duration -> ObjectRef.ObjectRef -> Maybe SlotName.SlotName -> GameState.GameState -> GameState.GameState -> GameState.GameState
installControl legal resolving controller source recipient duration ref mSlot board gs =
  -- Enumerated ONCE by the shared sweep; a player recipient, an illegal slot
  -- (CR 608.2b) and a set that matched nothing all change nothing.
  case controllable recipient board (frozenAffected gs (Slots.objectRefObjects legal resolving controller source board ref)) of
    [] -> gs
    targets
      -- CR 800.4b: an object doesn't change to the control of a player who has
      -- left the game. A recipient read relative to `controller` is baked at
      -- trigger time (CR 113.8), and CR 800.4a's exile clause is not a state-based
      -- action, so it has already run and does not run again; without this guard
      -- the permanent would sit on the battlefield controlled by a player not in
      -- the game.
      | Foldable.notElem recipient (Game.stillPlaying gs) -> gs
      -- CR 611.2b's condition is baked against `legal` rather than `chosen`, so a
      -- slot CR 608.2b has emptied never starts the duration.
      | otherwise -> case Expiry.arm (Just resolving) legal controller source duration gs of
          -- CR 611.2b: the duration never started, so nothing is stored and
          -- control never changed.
          Nothing -> gs
          -- CR 613.1b / 608.2h: the new controller is baked in now. CR 302.6
          -- re-Sicks what moved once the action is over (observeAction).
          Just expiry -> objectsBound resolving mSlot targets (Cost.storeControl source recipient expiry targets gs)

-- CR 608.2f / 613.7b: the control effects stored since `before`, by one action
-- taken for several members at once, are one effect at one timestamp. Projection's
-- layerTwo applies them together, so Control Magic waits for all of them
-- (CR 613.8a).
asOneControlEffect :: GameState.GameState -> GameState.GameState -> GameState.GameState
asOneControlEffect before gs =
  let least = Bookkeeping.nextTimestamp (GameState.bookkeeping before)
      stamp eff
        | ContinuousEffect.timestamp eff >= least, Projection.layer (ContinuousEffect.modification eff) == Layer.Control = eff {ContinuousEffect.timestamp = least}
        | otherwise = eff
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.continuousEffects = fmap stamp (StoredEffects.continuousEffects (GameState.stored gs))}}

-- What an action's events end, return or start a clock on, observed before the
-- next action reads the board (CR 608.2c), and what a cost paid on resolution
-- does (Resolve.Effect.payOffers, loopOffers), or each part of one paid outside a
-- resolution (Cost.payPart). Nothing while an event is open
-- (Event.eventOpen): the members of one action act simultaneously (CR 608.2f),
-- so a board partway through never exists, and whoever closes the event
-- observes. data/scenarios's four the-fall-of-lord-konda-* Control Magic
-- scenarios prove it for control, one per sample. `resolving` is
-- Expiry.sweepConditional's.
--
-- Repeated until nothing more ends or returns, since each can end another: what
-- comes back is observed as an event of its own. Done as no effect of
-- `resolving` (Event.causedBy): CR 610.3's and 610.4's second effects are the
-- first one's, and CR 800.4c's exile is a rule's.
observeAction :: Settle.Settle -> Maybe ObjectId.ObjectId -> Game.Type.Game ()
observeAction settle resolving = do
  open <- State.gets Event.eventOpen
  let observe = do
        -- CR 611.2b: a "for as long as" duration this action ended, ended
        -- before the next one reads the board, and before the samples below, so the
        -- control it handed back is observed; one this resolution stored that has
        -- yet to begin, begun or held off the board likewise.
        swept <- Expiry.sweepConditional resolving
        State.modify' (WaitingPeriod.sample resolving)
        -- CR 702.145c/d/f/g: "any time", so a daybound permanent the next action
        -- removes has made it day; then CR 701.27i's "as this transforms"
        -- effects. data/scenarios/daytime's Flash scenario proves it.
        settling <- State.gets Projection.projectAll
        dayNight <- Daytime.settle settling
        Monad.when dayNight (Settle.queued settle)
        -- CR 702.131b / 702.195a: "any time you control", so the next action finds
        -- the mark this one earned. data/scenarios/player-designation's Ocelot
        -- Pride scenario proves it.
        pcs <- if dayNight then State.gets Projection.projectAll else pure settling
        designated <- PlayerDesignation.settle pcs
        -- CR 704.5k: what became world by this action, ahead of what the returns
        -- below put down. The scenario
        -- cr-704-5k-of-two-world-enchantments-eureka-puts-down-in-turn-the-later-stays
        -- proves it.
        Sba.sampleWorldSince =<< if designated then State.gets Projection.projectAll else pure pcs
        -- CR 800.4c: "as soon as the control-changing effect ends".
        orphaned <- Departure.exileOrphanedByEndedControl
        -- CR 603.2 / 603.10d: the control change itself.
        Monad.void Event.sampleControl
        -- CR 302.6: a permanent its controller has not held continuously.
        Monad.void Summoning.checkControlContinuity
        -- CR 506.4: a combatant moved to another controller, or no longer a
        -- creature, leaves combat before the board is filed (Trigger.fileBoards).
        -- data/scenarios's
        -- glyph-of-life-gains-nothing-from-a-fighting-attacker-that-just-returned-to-its-owner
        -- proves it.
        State.modify' Combat.removeChanged
        -- CR 702.95e: a pair broken now is unpaired for good.
        unpaired <- Soulbond.endWhenBroken
        -- CR 701.54a: so is a Ring-bearer another player gained control of.
        Monad.void Ring.endOnControlChange
        -- CR 610.3 / 610.4: "immediately after the specified event", so after the
        -- samples above of the board that event left.
        --
        -- Not while a permanent is entering: what its entry does is part of
        -- that event (CR 603.6d), so the return follows the entry, and what
        -- comes back can't replace it (CR 614.4). The scenarios
        -- cr-610-3-an-orb-of-dreams-freed-by-overlaid-terrain-s-sacrifice-does-not-tap-the-terrain
        -- and
        -- cr-610-4-an-imposing-sovereign-freed-by-overlaid-terrain-s-sacrifice-does-not-tap-the-terrain
        -- prove it.
        entering <- State.gets (not . Map.null . Scratch.enteringSubjects . GameState.scratch)
        returned <- if entering then pure False else MoveDuration.returnDue settle
        phasedIn <- if entering then pure False else State.state Phasing.phaseInDue
        Monad.when (swept || dayNight || designated || orphaned || unpaired || returned || phasedIn) observe
  Monad.unless open (Event.causedBy Nothing observe)

-- CR 101.2: `oids` less what `gainer` can't gain control of (Guardian Beast) --
-- installControl's narrowing and effectIsImpossible's, so the "may" offered and
-- the control gained cannot disagree.
controllable :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
controllable gainer gs oids =
  let barred = ObjectRestriction.uncontrollable gainer oids gs
   in filter (\oid -> Set.notMember oid barred) oids

-- CR 701.14: the creatures each of a fight's slots offers it, with their
-- powers, one apiece unless the fight is `paired` -- Damage.fight's read and
-- effectIsImpossible's, so the "may" offered and the fight cannot disagree. A
-- side left empty means no fight.
--
-- CR 701.14b is a guard on the PAIR: "if one or both creatures
-- instructed to fight are no longer on the battlefield or are no longer
-- creatures, NEITHER of them fights or deals damage". Its second sentence --
-- an illegal target -- is legalOne's Nothing, CR 608.2b having already
-- narrowed the slot.
--
-- Both powers read off the SAME pre-effect state, which is CR 701.14a's
-- "each of those creatures deals damage equal to its power": a fight whose
-- first blow shrank the second creature would read the wrong number.
--
-- CR 608.2h: Hop.Host is read HERE, as the effect is applied, so "equipped
-- creature" is whatever the Equipment is attached to now, or was as it left
-- (CR 113.7a). Proved by
-- data/scenarios/novel-nunchaku-moved-in-response-its-new-creature-fights.json.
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
      -- A paired fight's slot names a group (Create's tokens, a loop's
      -- members), or the targets its slot holds; each member that can fight
      -- now (CR 701.14b) is offered for a pair.
      group hop slot =
        let named = maybe (Maybe.mapMaybe Recipient.objectOf (Slots.legalMany slot legal)) Foldable.toList (Slots.slotGroup slot resolving gs)
         in Maybe.mapMaybe (fighter hop) (ListUtils.nubOrd named)
      -- One slot named as both holds the pair itself (Rivals' Duel), and a
      -- slot left holding one creature leaves it no pair (CR 701.14b), which
      -- data/scenarios/rivals-duel-deals-no-damage-to-or-by-a-lone-survivor.json
      -- proves.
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

-- CR 701.12a / 701.12b: the two sides a control exchange runs between, each
-- its objects and their one controller now, or Nothing where the exchange does
-- nothing -- Effect.ExchangeControl's arm and its effectIsImpossible answer, so
-- the "may" offered and the exchange made cannot disagree.
exchangeSides :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> ControlSides.ControlSides -> GameState.GameState -> Maybe (([ObjectId.ObjectId], PlayerId.PlayerId), ([ObjectId.ObjectId], PlayerId.PlayerId))
exchangeSides legal resolving controller source sides gs =
  let -- CR 702.26b / 701.12a: a permanent off the battlefield is no side, whichever arm
      -- named it. A slot that is no target gets no CR 608.2b re-check, and
      -- Projection.controllerOf still answers for a phased-out permanent. Proved by
      -- the confusion-in-the-ranks-exchanges-nothing-when-the-entering-permanent-phases-out
      -- scenario.
      --
      -- A spell is a side while it is on the stack and none once it has left
      -- (Perplexing Chimera's rulings of 2014-02-01). The perplexing-chimera-*
      -- and sudden-substitution-* scenarios prove it.
      side oid
        | Set.member oid (GameState.battlefield gs) || Game.zoneOf oid gs == Just Zone.Stack = fmap ((,) oid) (Projection.controllerOf oid gs)
        | otherwise = Nothing
      -- A target slot's CR 608.2b-legal recipients, or the group earlier
      -- instructions of this resolution bound (CR 608.2c).
      named slot = Set.toList (Map.findWithDefault Set.empty slot (Binding.objectsBySlot legal (Slots.slotBindings resolving gs)))
      single (oid, pid) = ([oid], pid)
      -- A group side: nonempty, every member a permanent or spell, all under one
      -- controller.
      group oids = case traverse side oids of
        Just ((oid, pid) : rest) | Foldable.all ((== pid) . snd) rest -> Just (oid : fmap fst rest, pid)
        _ -> Nothing
      twoSides = case sides of
        ControlSides.WithinSlot slot -> case named slot of
          [one, two] -> (,) <$> fmap single (side one) <*> fmap single (side two)
          _ -> Nothing
        -- CR 113.7's source object, found through the funnel Filter.IsSource
        -- reads it by rather than off Object.source: a permanent that is a COPY
        -- of Avarice Totem is the side, not the card. A source no longer on the
        -- battlefield matches nothing and so is no side at all, which is CR
        -- 701.12a again.
        --
        -- A slot naming the source itself needs no guard here: both sides are
        -- then the one permanent, so the controller test below is what CR
        -- 701.12b's "controlled by the same player" says it is.
        ControlSides.WithSource slot ->
          case (Slots.battlefieldMatching legal resolving controller source gs Filter.Type.IsSource, named slot) of
            ([self], [other]) -> (,) <$> fmap single (side self) <*> fmap single (side other)
            _ -> Nothing
        -- Each slot's whole group: Spawnbroker's one target each, Karona, False
        -- God Avatar's two random picks bound by ChoosePermanents, Cultural
        -- Exchange's "the same number of creatures". Groups of unequal size
        -- still exchange, and an empty one exchanges nothing
        -- (docs/decisions/whether-cultural-exchanges-unequal-groups-exchange.md).
        ControlSides.BetweenSlots (ControlSlots.MkControlSlots one two) ->
          (,) <$> group (named one) <*> group (named two)
      -- CR 101.2 / 701.12a: a side the other side's controller can't gain
      -- control of (Guardian Beast) leaves the exchange incomplete.
      barred (oids, _) (_, to) = not (Set.null (ObjectRestriction.uncontrollable to oids gs))
   in case twoSides of
        -- CR 701.12b: controlled by the same player, the exchange effect does
        -- nothing. data/scenarios/board-effect's Switcheroo scenarios are the
        -- proof.
        Just pair@(one@(_, first), two@(_, second))
          | first /= second && not (barred one two) && not (barred two one) -> Just pair
        _ -> Nothing

-- CR 608.2d: the seats a branch's own questions are offered to. A clause naming
-- no sibling keeps every seat its reference named; one that names a sibling
-- keeps only the seats that announced it, in the APNAP order the caller already
-- imposed.
announcedOnly :: Maybe (Set.Set PlayerId.PlayerId) -> [PlayerId.PlayerId] -> [PlayerId.PlayerId]
announcedOnly = maybe id (\winners -> filter (\x -> Set.member x winners))

-- Which players a CR 118.12 branch selects from the offer's answers, off the
-- classification a card states -- never off what the payment DID. IfPaid and
-- IfNotPaid are per player; IfNonePaid is one answer for the table, selecting
-- every offered player when none paid and nobody when any did. An answer is the
-- position of the option the player paid (payGateOption), Nothing when they did
-- not pay.
branchSelects :: PayBranch.PayBranch -> Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural) -> Set.Set PlayerId.PlayerId
branchSelects branch asked = case branch of
  PayBranch.IfPaid option -> Map.keysSet (Map.filter (\paid -> Maybe.isJust paid && Foldable.all (\o -> paid == Just o) option) asked)
  PayBranch.IfNotPaid -> Map.keysSet (Map.filter Maybe.isNothing asked)
  PayBranch.IfNonePaid -> if Foldable.any Maybe.isJust asked then Set.empty else Map.keysSet asked

-- CR 101.4 / 118.12a: are these instructions, a gate's "unless", part of the one
-- event its payments are? "All of the actions occur simultaneously" (Rottenmouth
-- Viper's ruling of 2024-07-26), "creatures are sacrificed and tokens are
-- created simultaneously" (Acererak the Archlich's of 2021-07-23), and "each
-- player pays life and sacrifices creatures at the same time" (Killing Wave's
-- of 2012-05-01). Only one instruction, on an offer not of mana alone, which is
-- paid in turn (docs/decisions/whether-a-loops-mana-payments-are-made-in-turn.md).
-- What its players choose they chose with their answers (announces).
-- A clause naming an earlier one's offer (PayGate.offeredAt) finds that event
-- over: Fandaniel's life loss is a sentence after the sacrifices ("Finally",
-- ruling of 2025-06-06), proved by the scenario
-- fandaniel-s-life-loss-follows-a-teammate-s-sacrifice.
--
-- A loop (`looped`) that discards does so after its payments: "then sacrifice
-- any permanents you want to sacrifice, then discard" (Read the Runes' ruling
-- of 2004-10-04), proved by the scenario
-- read-the-runes-discards-after-its-sacrifices. A clause's discards join them (CR
-- 101.4, Bandit's Talent), a regression fence: no printed card tells discards by
-- two players apart from one event.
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
-- answers theirs? Fade Away's ruling of 2004-10-04: "The active player announces
-- their choices first followed by the other players, but all the sacrifices are
-- done at the same time".
announces :: PayGate.PayGate -> [Effect.Effect card ability] -> Bool
announces gate effects =
  PayGate.branch gate == PayBranch.IfNotPaid
    && PayGate.grouping gate == PayerGrouping.Severally
    && PayGate.obligation gate == PayObligation.Optional
    && choosesAhead effects

-- CR 101.4: are these instructions one whose own player's choices can be made
-- before it is performed? A gate's "unless" (`announces`) and the branch of an
-- either-or (Resolve.chosenBranch) both ask it.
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

-- What a player with nothing to choose for the consequence chose.
nothingAnnounced :: ChosenAhead.ChosenAhead
nothingAnnounced = ChosenAhead.MkChosenAhead [] Set.empty

-- CR 101.4: one player's choices for what follows from not paying, one run of
-- `choose` under each of `slots`, on the event's `board` and told what the
-- players before them took or chose (`told`). Undone, so nothing has happened
-- when the next player is asked.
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

-- CR 118.12: the position, in the gate's printed order (`options`, gateCostOf's),
-- of the option a payer paid. Two printed options costing the same are one
-- answer, the first.
payGateOption :: NonEmpty.NonEmpty (Cost.Type.Cost Keyword.Type.Keyword) -> Cost.Type.Cost Keyword.Type.Keyword -> Natural.Type.Natural
payGateOption options cost = maybe 0 Int.toNaturalSaturating (List.elemIndex cost (NonEmpty.toList options))

-- CR 101.4b: an answer as a later payer is told it, off payGatePaidBy's record
-- -- Paid exactly when the payment went through, so a payer who could not pay
-- (CR 118.3), had left (CR 800.4f) or repeated a payment that failed
-- (payAgain) reads as having declined. Paid names the option the last attempt
-- paid with, and of the objects the payment bound (foldPaid's slots) those in
-- a public zone of `gs`, the board before the payment was made: a card chosen
-- from a hand or library stays unnamed (CR 101.4a), as does the new object a
-- payment put into a graveyard (CR 400.7), absent from `gs`.
payerAnswerOf :: GameState.GameState -> (Seq.Seq (a, Cost.Type.Cost Keyword.Type.Keyword, b), Maybe (Map.Map SlotName.SlotName Binding.Type.Binding)) -> PayerAnswer.PayerAnswer
payerAnswerOf gs (attempts, paid) = case (Seq.viewr attempts, paid) of
  (_ :> (_, cost, _), Just bound) -> PayerAnswer.Paid cost (publicObjectsOf gs bound)
  _ -> PayerAnswer.Declined Set.empty

-- CR 101.4b: that answer, a player who did not pay told of with what they
-- `chose` for the consequence.
declinedWith :: Set.Set ObjectId.ObjectId -> PayerAnswer.PayerAnswer -> PayerAnswer.PayerAnswer
declinedWith chose answer = case answer of
  PayerAnswer.Declined _ -> PayerAnswer.Declined chose
  PayerAnswer.Paid {} -> answer

-- One of a loop's offers out of the one payment a payer made for them all: the
-- answer to an offer agreed to at `cost`. The objects are every such offer's
-- together, so only an option that sacrifices names them, not one that
-- discards beside it (Rottenmouth Viper).
narrowedTo :: PayerAnswer.PayerAnswer -> Cost.Type.Cost Keyword.Type.Keyword -> PayerAnswer.PayerAnswer
narrowedTo answer cost = case answer of
  PayerAnswer.Declined _ -> answer
  PayerAnswer.Paid _ objects -> PayerAnswer.Paid cost (if Foldable.any ((== Just CausedAct.Sacrifice) . Cost.causedActOf) (Cost.Type.components cost) then objects else Set.empty)

-- The objects a payment bound (foldPaid's slots) that are in a public zone of
-- `gs`, payerAnswerOf's reading.
publicObjectsOf :: GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding -> Set.Set ObjectId.ObjectId
publicObjectsOf gs bound =
  let bindings = Map.elems bound
      named = Foldable.concatMap (foldMap (Maybe.mapMaybe Recipient.objectOf . Set.toList) . Binding.Type.targets) bindings <> Foldable.concatMap (foldMap Foldable.toList . Binding.Type.objects) bindings
      public oid = maybe False (not . Game.isHiddenZone) (Game.zoneOf oid gs)
   in Set.fromList (filter public named)

-- CR 101.4b: of the earlier answers to an offer, each payer who paid and the
-- public objects they took, or who declined and what they chose instead, as a
-- payment's own prompts tell a later payer (PaymentMoment.DuringResolution).
takenBy :: Seq.Seq (PlayerId.PlayerId, PayerAnswer.PayerAnswer) -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId)
takenBy =
  let taken answer = case answer of
        PayerAnswer.Paid _ objects -> Just objects
        PayerAnswer.Declined objects -> if Set.null objects then Nothing else Just objects
   in foldMap (\(payer, answer) -> foldMap (Seq.singleton . (,) payer) (taken answer))

-- CR 734.1 / 118.12a: what follows a payment `agreed` to and answered as it
-- was (payGateCost's record). A paid one stands, as `stands` reports it. A failed
-- one is reversed, which returns the payer to the choice, so `again` asks it once
-- more. The same option paid the same way failing a second time stands, read as
-- unpaid, as Combat.attemptBlockDeclaration keeps a repeated illegal declaration.
payAgain :: (Ord k) => Set.Set k -> k -> Maybe a -> (Maybe a -> b) -> (Set.Set k -> Game.Type.Game b) -> Game.Type.Game b
payAgain failed agreed paid stands again = case paid of
  Just _ -> pure (stands paid)
  Nothing
    | Set.member agreed failed -> pure (stands Nothing)
    | otherwise -> again (Set.insert agreed failed)

-- The costs one offer of this gate may be paid with, one per option in printed
-- order (PayGate.cost), with the slot map their components read: payGatePaidBy's
-- CR 107.3 X, CR 118.6 description and "for each" multiplier, applied to each.
--
-- The gate reads `legal`, the caller's validated map (CR 608.2b), over the
-- bindings live as it is asked, which hold what an EARLIER CLAUSE defined (CR
-- 608.2c) -- Flash's "it", and the permanent Braids, Arisen Nightmare's own
-- gate took, whose card types its opponents' gate compares against (CR 205.2a,
-- CR 608.2h). The validated targets win where a slot is both.
gateCostOf :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PayGate.PayGate -> GameState.GameState -> (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), NonEmpty.NonEmpty (Cost.Type.Cost Keyword.Type.Keyword))
gateCostOf resolving source controller legal gate gs =
  let live = Slots.slotBindings resolving gs
      bound = Map.union legal (Binding.targetsOf live)
      evaluated quantity =
        let viewOf = Slots.effectViewOf resolving source bound gs
            context = Slots.effectContext gs resolving controller source bound live
         in maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs resolving source quantity)
      multiplier = maybe 1 evaluated (PayGate.perEach gate)
      -- CR 107.3c's defined X, or CR 107.3f's chosen one (chooseGateX bound
      -- it), or else CR 107.3a's announced one.
      chosenX = case PayGate.x gate of
        Nothing -> announcedXOn resolving gs
        Just (GateX.Defined quantity) -> evaluated quantity
        Just (GateX.Chosen slot _) -> evaluated (Quantity.Type.InSlot slot)
      costs = fmap (Cost.repeated multiplier . Cost.substituteX chosenX) (describedCosts resolving controller source bound gs gate)
      -- effectContext's slot map, so a component's criterion reads what every
      -- other filter of this resolution reads -- CR 608.2b's legal targets, the
      -- reserved cost slots among them (Binding.discardedCard), and the groups.
      -- the cr-400-7j Calim's Breath scenarios prove it, and the scenario
      -- cr-205-2a-braids-arisen-nightmare-offers-each-opponent-only-permanents-sharing-a-card-type
      -- the earlier clause's payment.
      slots = Binding.recipientsBySlot bound live
   in (slots, costs)

-- CR 118.12: what this gate's payment is for, with its printed {X} kept for
-- Rosheen Meanderer's "costs that contain {X}" once gateCostOf has substituted
-- it (Cost.announcingFor): Power Sink's "unless its controller pays {X}". The
-- keyword that minted the resolving ability (resolvingKeyword) names CR
-- 702.24a's cumulative upkeep cost, which Adarkar Unicorn's mana pays.
--
-- Unprinted: a choice of costs only some of which contain {X}, which this
-- reads as all containing it. Parun.CardSpec's "CR 118.12 no card writes a
-- choice of costs only some of which contain {X}" keeps it out of card data.
gateSubject :: ObjectId.ObjectId -> PayGate.PayGate -> GameState.GameState -> PaymentSubject.PaymentSubject
gateSubject resolving gate gs = Foldable.foldr Cost.announcingFor (PaymentSubject.ForNeither (resolvingKeyword resolving gs) ManaNarrowing.none) (CostChoice.unwrap (PayGate.cost gate))

-- CR 118.3 / 800.4f for one seat, before any offer: could this payer pay any
-- of this gate's options against the board as it stands? Parun.Engine.Resolve.chosenBranch
-- asks it per announcing seat, CR 608.2d's "can't choose an option that's ...
-- impossible" being a question about the player choosing.
gateAffordable :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> PayGate.PayGate -> GameState.GameState -> Bool
gateAffordable resolving source controller legal payer gate gs =
  let (slots, options) = gateCostOf resolving source controller legal gate gs
      causing = asCausedBy resolving source controller gs
   in Foldable.elem payer (Game.stillPlaying gs) && Foldable.any (\cost -> Cost.canPayReading slots (gateSubject resolving gate gs) payer source cost causing) (gateOptionsFor resolving source payer options gs)

-- CR 107.3f / 118.3: a gate's chosen X (GateX.Chosen), named by its one payer
-- as the offer is made and bound under its slot for gateCostOf and the clause
-- to read: from zero to the greatest X at which they could pay one of the
-- gate's options, and no more than its cap, so the X named is one they can pay.
-- Where that leaves only zero nothing is asked. A payer reference naming no
-- one seat names zero (CR 101.3), and so does a cap that will not evaluate
-- (CR 107.2).
--
-- There is no greatest X where any is payable (Cost.endlessX). Otherwise the
-- ascent ends because Parun.CardSpec's "CR 107.3f every triggered
-- ability's resolution-time {X} is chosen, or inherited" keeps an X out of a
-- gate whose cost prints none, so a larger X eventually outruns the board.
--
-- Unprinted: a chosen X another player pays, or on a CR 608.2f loop's offer,
-- which payGateAdmits never reaches; Parun.CardSpec's "CR 107.3f no card
-- writes a chosen X but on a clause's gate you pay" keeps both out.
chooseGateX :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PayGate.PayGate -> Game.Type.Game ()
chooseGateX resolving source controller legal gate = case PayGate.x gate of
  Just (GateX.Chosen slot upTo) -> do
    gs <- State.get
    named <- case oneSeat legal resolving source controller gs (PayGate.payer gate) of
      Nothing -> pure 0
      Just payer -> do
        let at n = gate {PayGate.x = Just (GateX.Defined (Quantity.Type.Literal (toInteger n)))}
            payable n = gateAffordable resolving source controller legal payer (at n) gs
            capped = case upTo of
              Nothing -> id
              Just quantity ->
                let viewOf = Slots.effectViewOf resolving source legal gs
                    context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
                    cap = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs resolving source quantity)
                 in takeWhile (<= cap)
            -- The gate with any number of its X's mana beside each cost of X.
            unending = fmap (\costs -> (at (0 :: Natural.Type.Natural)) {PayGate.cost = CostChoice.MkCostChoice costs}) (NonEmpty.nonEmpty (Maybe.mapMaybe Cost.endlessX (Foldable.toList (CostChoice.unwrap (PayGate.cost gate)))))
            most :: Maybe Natural.Type.Natural
            most
              | Maybe.isNothing upTo && Foldable.any (\each -> gateAffordable resolving source controller legal payer each gs) unending = Nothing
              | otherwise = Just (List.genericLength (takeWhile payable (capped [1 ..])))
        if most == Just 0
          then pure 0
          else fmap (\n -> maybe n (min n) most) (Game.choose (Prompt.ChooseNumber (Decide.deciderFor payer gs) payer resolving 0 NumberFloor.Least most Set.empty))
    State.modify' (bindAmountSlot resolving slot named)
  _ -> pure ()

-- CR 118.3 for "pay any amount of mana" and "pay {1}{W} any number of times"
-- (Effect.PayAny): the most units of `unit` `payer` can pay against the board
-- as it stands, the greatest N whose manaUnitsCost Cost.canPayReading admits,
-- so the amount offered is one they can pay; Nothing where it admits any number
-- of them (ManaSymbol.Endless).
mostManaPayable :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> ManaCost.ManaCost -> GameState.GameState -> Maybe Natural.Type.Natural
mostManaPayable legal payer source unit gs =
  let payable cost = Cost.canPayReading legal (PaymentSubject.ForNeither Nothing ManaNarrowing.none) payer source cost gs
      unending = manaUnitsCost (ManaCost.MkManaCost (fmap ManaSymbol.Endless (ManaCost.unwrap unit))) 1
   in if payable unending then Nothing else Just (List.genericLength (takeWhile (payable . manaUnitsCost unit) [1 ..]))

-- N units of PaidResource.Mana: the unit's mana cost N times (Cost.repeated),
-- and nothing else.
manaUnitsCost :: ManaCost.ManaCost -> Natural.Type.Natural -> Cost.Type.Cost Keyword.Type.Keyword
manaUnitsCost unit n = Cost.repeated n (Cost.Type.MkCost (Just unit) [])

-- A gate's options as `payer` is offered them: the printed ones, then what a
-- player effect lets them pay instead of the cost the keyword that triggered
-- the resolving ability states -- Thick-Skinned Goblin's {0} for the echo cost
-- (PlayerEffect.alternativeTriggerCosts). Its ruling lets the payer pay either
-- or neither, and a payment of the {0} is still the echo cost paid
-- (PayGate.marks, Shah of Naar Isle). A triggered ability alone: an activated
-- keyword's cost is its activation cost (PlayerEffect.alternativeActivationCosts).
-- Duplicates dropped, so Shah of Naar Isle's echo {0} and the Goblin's {0} are
-- one option and no Prompt.ChooseCost is asked between them.
gateOptionsFor :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> NonEmpty.NonEmpty (Cost.Type.Cost Keyword.Type.Keyword) -> GameState.GameState -> [Cost.Type.Cost Keyword.Type.Keyword]
gateOptionsFor resolving source payer options gs =
  let alternatives = case thisAbilitySource resolving gs of
        Just (Source.OfTrigger minted) -> foldMap (\stamp -> PlayerEffect.alternativeTriggerCosts payer source stamp gs) (TriggeredAbility.keyword (TriggeredAbilitySource.ability minted))
        _ -> []
   in ListUtils.nubOrd (NonEmpty.toList options <> alternatives)

-- CR 118.12a's question, before anything is paid: does this payer take the
-- offer, and with which option? The option agreed to, Nothing for none. CR
-- 800.4f and CR 118.3 first, as payGatePaidBy says. `owed` is what the payer has
-- already agreed to pay alongside it, so affordability is of the TOTAL (CR
-- 118.3, and Killing Wave's ruling "you can't pay more life than you have") --
-- Nothing for a clause's single offer.
--
-- Of several options (Torment of Venom's "sacrifice ... or discard a card"),
-- only the payable ones are offered (CR 118.3), and the payer picks among them
-- with Prompt.ChooseCost, asked only where two or more are payable; an answer
-- outside them pays nothing. Then Prompt.ChooseToPay over the option picked, so
-- an optional cost can still be declined. Proved by Parun.ResolveSpec's "CR
-- 118.12 a choice of costs" group. Both prompts carry `earlier`, what the
-- payers before this one answered (CR 101.4b).
payGateAgreed :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> PayOffer.PayOffer -> Seq.Seq (PlayerId.PlayerId, PayerAnswer.PayerAnswer) -> PlayerId.PlayerId -> PayGate.PayGate -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe (Cost.Type.Cost Keyword.Type.Keyword) -> NonEmpty.NonEmpty (Cost.Type.Cost Keyword.Type.Keyword) -> Game.Type.Game (Maybe (Cost.Type.Cost Keyword.Type.Keyword))
payGateAgreed resolving source controller offer earlier payer gate slots owed options = do
  gs <- State.get
  let total cost = maybe cost (\x -> Cost.plus x cost) owed
      causing = asCausedBy resolving source controller gs
      -- Picking an option pays nothing yet where the payer can still refuse.
      unsettled = case PayGate.obligation gate of
        PayObligation.Optional -> PaymentDecision.Declines
        PayObligation.Mandatory -> PaymentDecision.Pays
      payable = filter (\cost -> Cost.canPayReading slots (gateSubject resolving gate gs) payer source (total cost) causing) (gateOptionsFor resolving source payer options gs)
  if Foldable.notElem payer (Game.stillPlaying gs)
    then pure Nothing
    else do
      picked <- case payable of
        [] -> pure Nothing
        [only] -> pure (Just only)
        _ -> do
          answer <- Game.chooseRestarting (const (restartingOffer gate unsettled)) (Prompt.ChooseCost (Decide.deciderFor payer gs) payer resolving (fmap Cost.untagged payable) earlier CostStep.Elsewhere)
          pure (Foldable.find ((== answer) . Cost.untagged) payable)
      case picked of
        Nothing -> pure Nothing
        Just cost -> do
          decision <- case PayGate.obligation gate of
            PayObligation.Mandatory -> pure PaymentDecision.Pays
            PayObligation.Optional -> Game.chooseRestarting (restartingOffer gate) (Prompt.ChooseToPay (Decide.deciderFor payer gs) payer resolving offer cost earlier)
          pure (if decision == PaymentDecision.Pays then Just cost else Nothing)

-- CR 104.4b: what an answer to a gate's offer restarts. Paying is an optional
-- action, and so is declining "you may pay. If you do", but declining "[A] unless
-- [B]" lets a loop go on as though [A] were mandatory (CR 733.6). The branch of
-- the clause making the offer tells them apart (CR 118.12a).
-- docs/decisions/when-a-game-running-by-itself-is-a-mandatory-loop.md.
restartingOffer :: PayGate.PayGate -> PaymentDecision.PaymentDecision -> Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping
restartingOffer gate decision = case (decision, PayGate.branch gate) of
  (PaymentDecision.Declines, PayBranch.IfNotPaid) -> LoopTally.restartOrdered
  (PaymentDecision.Declines, PayBranch.IfNonePaid) -> LoopTally.restartOrdered
  _ -> LoopTally.restart

-- CR 805.2: the one component a Jointly gate (Parun.Types.PayerGrouping)
-- splits among the team, each sharer then paying from what they control: a
-- fixed number sacrificed with no "different" axes (CR 701.21a, My Forces Are
-- Innumerable) or a tap reaching a total power (Bow to My Command), with no
-- mana. Nothing for every other cost.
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
-- instruction of the same resolution reads "the sacrificed creature" (Feed the
-- Pack). Parun.Engine.Cast's and Parun.Engine.Activate's fold, one carrier over.
--
-- Several payers' slots are MERGED (Binding.mergePaid), never left-biased: two
-- players who each sacrificed a creature to one offer bound two, which
-- Binding.onlyOne declines to read as "the" one rather than answering with
-- whichever paid last. Across offers the slot is REPLACED (setPaid): a later
-- "the sacrificed creature" names the later offer's sacrifice, not an earlier
-- payment of the same resolution.
--
-- Only onto a STACK object: CR 605.3b's mana ability has none, and
-- performManaPayGate's `source` standing in for one is a permanent, whose own
-- bindings this must not write.
--
-- Proved by the Feed the Pack and Rhovanion Rampager scenarios under
-- data/scenarios/resolve/. The merge, loopOffers' fold and the stack-only guard
-- are REGRESSION FENCES: no card in data/cards/ reads a slot after a
-- several-payer or per-member offer, or pays a slot-binding cost in a mana
-- ability.
foldPaid :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> GameState.GameState -> GameState.GameState
foldPaid resolving bound gs
  | Map.null bound = gs
  | otherwise =
      let put obj
            | Object.zone obj == Zone.Stack = obj {Object.bindings = Binding.setPaid bound (Object.bindings obj)}
            | otherwise = obj
       in gs {GameState.objects = Map.adjust put resolving (GameState.objects gs)}

-- CR 118.6: the gate's cost with its mana part DESCRIBED rather than printed --
-- Flash's "unless you pay its mana cost reduced by {2}", where the mana part is
-- the mana cost of the creature its first clause put onto the battlefield, less
-- the {2} (CR 118.7). The gate's own cost unchanged when it describes nothing,
-- which is every other gate in the pool.
--
-- Settled HERE, as the gate is offered, because there is no earlier moment: CR
-- 118.12 puts the payment at resolution, and the object the basis names is one
-- an earlier clause of this same resolution bound (CR 608.2c). Ahead of
-- `substituteX` in the caller, so an {X} in the derived mana cost is
-- substituted by the same announcement a stated one's is -- CR 107.3h fixes
-- that value at 0 for every object but a spell on the stack, and a basis names
-- a PERMANENT on every printing of this family.
--
-- Through the PROJECTION (`effectViewOf`), never the printed card: CR 707.2
-- makes a mana cost a copiable value, so a permanent that is a copy of another
-- card owes the copied cost, and a permanent whose mana cost a CR 613 effect
-- changed owes the changed one.
--
-- Nothing where the slot names no object or several, and Nothing where the
-- object has no mana cost (CR 202.1b) -- CR 118.6's own second sentence, "an
-- ability can also have an unpayable cost if its cost is based on the mana cost
-- of an object with no mana cost", which Cost.canPay then refuses. A slot
-- naming several names no one cost, which is why Parun.Engine.Resolve.Slots.modeSlots
-- reports the read at SlotArity.One.
--
-- The stated COMPONENTS survive: what a basis supplies is the mana part alone,
-- and a card stating both pays both. None in the pool does.
describedCosts :: ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> PayGate.PayGate -> NonEmpty.NonEmpty (Cost.Type.Cost Keyword.Type.Keyword)
describedCosts resolving controller source bound gs gate = case PayGate.basis gate of
  Nothing -> CostChoice.unwrap (PayGate.cost gate)
  Just basis ->
    let -- gateCostOf's `bound`: CR 400.7j's binding an earlier clause wrote is
        -- in it, and Flash's "it" is one of those.
        described = case Slots.objectRefObjects bound resolving controller source gs (ObjectRef.InSlot (CostBasis.slot basis)) of
          [oid] -> Filter.manaCost =<< Slots.effectViewOf resolving source bound gs oid
          _ -> Nothing
     in fmap (\option -> option {Cost.Type.mana = fmap (CostAdjustments.Engine.reducedManaCost (CostBasis.reducedBy basis)) described}) (CostChoice.unwrap (PayGate.cost gate))

-- CR 118.4 / CR 107.3a: the value of X in a cost paid during resolution. NOT a
-- choice the payer makes -- CR 107.3a fixes it at the value the object's own
-- controller announced at CR 601.2b, and CR 107.3i gives every instance of X on
-- that object that one value -- so Clash of Wills' "unless its controller pays
-- {X}" charges the X its caster paid for, and nobody is prompted here.
--
-- Read off the object CR 601.2b announced ON: the SPELL (Cast.castSpell stamps
-- the new incarnation) or the ABILITY (Activate.activateAbility stamps the
-- ability object), which is `resolving` in both cases and never `source` --
-- Quantity.evaluateFor's InSlot arm says the same about the same binding.
--
-- Zero when nothing was announced. A card-authored gate printing {X} either
-- reads an {X} its spell or activation declares, or an X inherited under CR
-- 107.3m, or names its own (PayGate.x, CR 107.3f) and never reaches here --
-- Parun.CardSpec's "reads X declares X" lints and its "CR 107.3f" trigger
-- sweep hold card data to that, so this is a totality guard for a card. A gate MINTED by a
-- keyword resolves on a triggered ability that announced nothing, and reads 0
-- here.
--
-- CR 702.21b's ward {X} is the value this reader is NOT: determined as the
-- ability resolves rather than announced, it rides PayGate.perEach instead
-- (Parun.Types.Ward.perEach, Parun.Engine.Keyword.ward).
announcedXOn :: ObjectId.ObjectId -> GameState.GameState -> Natural.Type.Natural
announcedXOn oid gs =
  Maybe.fromMaybe
    0
    (Game.lookupObject oid gs >>= Binding.amountOf Binding.variableX . Object.bindings)
