{-# LANGUAGE Safe #-}

-- The wordings only one card has, each a fixed phrase and what it means, read and
-- worded like any other. docs/agents/card-data-tools.md says what earns an entry,
-- and Parun.OracleReadingSpec holds each to it.
module Parun.Oracle.Syntax.PhraseBook where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Int as Int
import qualified Parun.Oracle.Face as Oracle.Face
import qualified Parun.Oracle.Predefined as Predefined
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Past as Past
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AbilityAddsMana as AbilityAddsMana
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.ActOnPermanents as ActOnPermanents
import qualified Parun.Types.ActedCards as ActedCards
import qualified Parun.Types.ActedOn as ActedOn
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.ActivationsThisTurn as ActivationsThisTurn
import qualified Parun.Types.Actor as Actor
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.Again as Again
import qualified Parun.Types.AgainstExiledPile as AgainstExiledPile
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AlternativeKeywordCost as AlternativeKeywordCost
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AnchorPool as AnchorPool
import qualified Parun.Types.AnotherCounter as AnotherCounter
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.AtMost as AtMost
import qualified Parun.Types.AttachBound as AttachBound
import qualified Parun.Types.AttackCount as AttackCount
import qualified Parun.Types.AttackMeasure as AttackMeasure
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.AttackingPlayers as AttackingPlayers
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.BindLeaders as BindLeaders
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BindPlayers as BindPlayers
import qualified Parun.Types.Boon as Boon
import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardArrivedIn as CardArrivedIn
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFrom as CastFrom
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChoiceReading as ChoiceReading
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChooseCardName as ChooseCardName
import qualified Parun.Types.ChooseNewTargets as ChooseNewTargets
import qualified Parun.Types.ChooseNumber as ChooseNumber
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.Chooser as Chooser
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.CoEntering as CoEntering
import qualified Parun.Types.CoinReading as CoinReading
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorScope as ColorScope
import qualified Parun.Types.ColorWording as ColorWording
import qualified Parun.Types.ColorlessOption as ColorlessOption
import qualified Parun.Types.CommanderColors as CommanderColors
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.ConjureEntry as ConjureEntry
import qualified Parun.Types.ConjurePart as ConjurePart
import qualified Parun.Types.ControlMargin as ControlMargin
import qualified Parun.Types.ControlSides as ControlSides
import qualified Parun.Types.ControlSlots as ControlSlots
import qualified Parun.Types.ControlWindow as ControlWindow
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyChoice as CopyChoice
import qualified Parun.Types.CopyClause as CopyClause
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.CopyRecipient as CopyRecipient
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAddition as CostAddition
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDirection as CostDirection
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CostPortion as CostPortion
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.CostScale as CostScale
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.CostedSpecialAction as CostedSpecialAction
import qualified Parun.Types.Count as Count
import qualified Parun.Types.CountedAgainst as CountedAgainst
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterGrouping as CounterGrouping
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterKindsFrom as CounterKindsFrom
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.CountersInstead as CountersInstead
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.DamageSources as DamageSources
import qualified Parun.Types.DamageTally as DamageTally
import qualified Parun.Types.DamagedParty as DamagedParty
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DealtDamageTo as DealtDamageTo
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.Devotion as Devotion
import qualified Parun.Types.DevotionColors as DevotionColors
import qualified Parun.Types.DieRollR as DieRollR
import qualified Parun.Types.DieRollRewrite as DieRollRewrite
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.DistinctOf as DistinctOf
import qualified Parun.Types.Divide as Divide
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.EarlierChoices as EarlierChoices
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntersWith as EntersWith
import qualified Parun.Types.EntryAct as EntryAct
import qualified Parun.Types.EntryBlock as EntryBlock
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryExtent as EntryExtent
import qualified Parun.Types.EntryHost as EntryHost
import qualified Parun.Types.EntryPrice as EntryPrice
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.ExcessDestination as ExcessDestination
import qualified Parun.Types.ExchangeValues as ExchangeValues
import qualified Parun.Types.ExchangedValue as ExchangedValue
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Fight as Fight
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FilterPerspective as FilterPerspective
import qualified Parun.Types.FlipCoin as FlipCoin
import qualified Parun.Types.FlipCount as FlipCount
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.ForbidAttack as ForbidAttack
import qualified Parun.Types.ForbiddenAct as ForbiddenAct
import qualified Parun.Types.FreeCast as FreeCast
import qualified Parun.Types.FromAnywhere as FromAnywhere
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.GraveyardPartner as GraveyardPartner
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.Happening as Happening
import qualified Parun.Types.HeldShare as HeldShare
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HoldsBound as HoldsBound
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HostOfBound as HostOfBound
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.IgnoredRoll as IgnoredRoll
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.InstructionR as InstructionR
import qualified Parun.Types.InstructionRewrite as InstructionRewrite
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordHolders as KeywordHolders
import qualified Parun.Types.KindStep as KindStep
import qualified Parun.Types.KindsPut as KindsPut
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LetterPlace as LetterPlace
import qualified Parun.Types.LibraryDeparture as LibraryDeparture
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LifeStart as LifeStart
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.Lookback as Lookback
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaInstead as ManaInstead
import qualified Parun.Types.ManaProducer as ManaProducer
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaR as ManaR
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaScale as ManaScale
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeListing as ModeListing
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.NameChooser as NameChooser
import qualified Parun.Types.NamedCopySource as NamedCopySource
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.NewX as NewX
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.OfferNamedCopy as OfferNamedCopy
import qualified Parun.Types.OnePer as OnePer
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.OrTapped as OrTapped
import qualified Parun.Types.OtherCandidates as OtherCandidates
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PairedAction as PairedAction
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseOut as PhaseOut
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PickedAct as PickedAct
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounterTally as PlayerCounterTally
import qualified Parun.Types.PlayerCounters as PlayerCounters
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.PlayerIsDealtDamage as PlayerIsDealtDamage
import qualified Parun.Types.PlayerMeasure as PlayerMeasure
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.PutCounterOfEachKind as PutCounterOfEachKind
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersFrom as PutCountersFrom
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.PutSticker as PutSticker
import qualified Parun.Types.QualitiesHeld as QualitiesHeld
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Quotient as Quotient
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.RandomCardInGraveyard as RandomCardInGraveyard
import qualified Parun.Types.Reach as Reach
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.RemoveFromCombat as RemoveFromCombat
import qualified Parun.Types.Repeat as Repeat
import qualified Parun.Types.RepeatIf as RepeatIf
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.RevealAnyNumber as RevealAnyNumber
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RolledNumber as RolledNumber
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.Scaling as Scaling
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SearchPortion as SearchPortion
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SelfInclusion as SelfInclusion
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.SetX as SetX
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Types.SkipPhase as SkipPhase
import qualified Parun.Types.SkipWindow as SkipWindow
import qualified Parun.Types.SlotChooser as SlotChooser
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SlotStep as SlotStep
import qualified Parun.Types.SourceDealtDamage as SourceDealtDamage
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.SpendManaAsThough as SpendManaAsThough
import qualified Parun.Types.SpendScope as SpendScope
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StartingLifeTotal as StartingLifeTotal
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeChoice as SubtypeChoice
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.Superlative as Superlative
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.Times as Times
import qualified Parun.Types.TimesHappened as TimesHappened
import qualified Parun.Types.TopOfGraveyard as TopOfGraveyard
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TopOfLibraryUntil as TopOfLibraryUntil
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Transform as Transform
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.TurnedFaceUpTrigger as TurnedFaceUpTrigger
import qualified Parun.Types.TurnsSince as TurnsSince
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Unblocking as Unblocking
import qualified Parun.Types.Untap as Untap
import qualified Parun.Types.UpToCasts as UpToCasts
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.WhileLimit as WhileLimit
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

-- | What a phrase stands for, by the place in the grammar it is offered at.
data Meaning
  = -- | A number: "where X is ...".
    Amount Quantity.Quantity
  | -- | A condition, after its "if" or "as long as".
    Asked Condition.Condition
  | -- | What is said of an object after its noun, one conjunct of its filter: one
    -- that is no disjunction is worded only once Noun.isQualifier knows it.
    Described (Filter.Filter Keyword.Keyword)
  | -- | Keywords, after "has", each had while its own condition holds.
    Gained [(Condition.Condition, Keyword.Keyword)]
  | -- | An event, after its "when" or "whenever".
    Happens TriggerCondition.TriggerCondition
  | -- | A rule for players (CR 604.1).
    Governed PlayerStaticAbility.PlayerStaticAbility
  | -- | A change to power and toughness, after "gets" or "get".
    Resized ModifyPowerToughness.ModifyPowerToughness
  | -- | An instruction.
    Instructed [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
  | -- | What a player is said to do, in the third person after the words for them.
    Does PlayerRef.PlayerRef [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
  | -- | Several clauses, where each is not simply done.
    Told [Clause.Clause Card.Card (GrantedAbility.GrantedAbility Card.Card)]
  | -- | A whole mode with no period, the name of the card it is.
    Titled (Mode.Mode Card.Card (GrantedAbility.GrantedAbility Card.Card))
  | -- | The set a card of the reference is picked from, by its code
    -- (Parun.Types.FromReference).
    FromSet Text.Text
  | -- | What it lets you do with it from your opening hand (CR 103.6), the whole
    -- passage but its period.
    Opens (HandAction.HandAction Card.Card)
  | -- | A replacement effect of a static ability (CR 614.1), the whole sentence
    -- but its period.
    Replaces (PrintedReplacement.PrintedReplacement Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)))
  | -- | A static ability of the card (CR 604.1), the whole sentence but its period.
    Stands (StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Card))
  deriving (Eq, Ord, Show)

data Entry = MkEntry
  { -- | Cased as it reads in the middle of a sentence, the source being "~".
    phrase :: Text.Text,
    meaning :: Meaning,
    -- | The slots it reads, which the words before it filled.
    heeds :: [SlotName.SlotName],
    -- | The target slots its words announce, by the names the scope supplies.
    aims :: [(SlotName.SlotName, TargetSlot.TargetSlot)]
  }
  deriving (Eq, Ord, Show)

entries :: [Entry]
entries =
  [ entry "it can't become night" . Governed $ forbidding PlayerRelation.AnyPlayer (PlayerEffect.Cant (ForbiddenAct.BecomeDaytime Daytime.Night)),
    entry "your opponents can't cast spells with mana value greater than the number of turns they have begun" . Governed . forbidding PlayerRelation.Opponent $
      PlayerEffect.CantCastMatching (Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.GreaterThan Operand.EnclosingAmount)) (Just (Quantity.TurnsBegun TurnKind.AnyTurn TurnsSince.GameBegan you)),
    entry "treat ~'s mana value as 10 while it's in your graveyard" $
      Stands StaticAbility.MkStaticAbility {StaticAbility.affected = Affected.MatchingAnywhere Filter.IsSource, StaticAbility.condition = Nothing, StaticAbility.functionsFrom = Set.singleton Zone.Graveyard, StaticAbility.lingers = Nothing, StaticAbility.name = Nothing, StaticAbility.characteristicDefining = False, StaticAbility.modifications = Modification.SetManaValue 10 :| []},
    entry "you collect ~ as evidence" . Happens . TriggerCondition.PlayerActs $
      PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed {PlayerActed.action = PlayerAction.CollectEvidence, PlayerActed.player = PlayerRelation.You, PlayerActed.causedBy = ()}) TriggerFrequency.EveryTime ActedCards.Itself,
    entry "it's in your graveyard" . Asked . least 1 $
      Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Graveyard you), Count.filter = Filter.IsBound Target.becameSlot, Count.aggregation = Aggregation.Members},
    entry "cast from among cards you drew this turn" (Described (drawnBy PlayerRelation.You)),
    entry "cast from among cards your opponents drew this turn" (Described (drawnBy PlayerRelation.Opponent)),
    after [exiled] "for as long as each of them remain exiled, its owner may play it" $
      let each = slot "exiledCard"
       in Instructed [loop (ObjectRef.InSlot exiled) each False [Effect.GrantPlayFromExile (granting (ObjectRef.InSlot each)) {GrantPlayFromExile.player = PlayerRef.HolderOfBound Holder.Owner Hop.Itself each}]],
    after [slot "sought"] "put one of them onto the battlefield and put one of them into your graveyard" $
      let found = slot "sought"
          one f = ObjectRef.ChosenCardFromAmong (amongst found HowMany.one f)
       in Instructed
            [ holding chosen (one (Filter.And [])),
              placing (ObjectRef.InSlot chosen) Zone.Battlefield Nothing EntryRiders.defaultValue,
              moving Zone.Graveyard (one (Filter.Not (Filter.IsBound chosen))) Nothing LibraryPlacement.defaultValue
            ],
    -- What the spell itself destroyed is still found (CR 400.7j).
    aiming [(slot "target", TargetSlot.required Pool.Permanents (Just (Filter.Not (Filter.HasCardType CardType.Land))))] "destroy target nonland permanent. if a Dragon creature was beheld, it perpetually gets +2/+2" $
      let beheld = slot "thatBeheldObject"
          interred = slot "buried"
          it = ObjectRef.AllOf (ObjectRef.InSlot beheld :| [ObjectRef.FromAnywhere FromAnywhere.MkFromAnywhere {FromAnywhere.slot = beheld, FromAnywhere.among = Just interred, FromAnywhere.reach = Reach.PublicZone}])
       in Told
            [ clause [Effect.Destroy Destroy.MkDestroy {Destroy.ref = ObjectRef.InSlot (slot "target"), Destroy.regenerability = Regenerability.Regenerable, Destroy.slot = Nothing, Destroy.buried = Just interred, Destroy.permanents = Nothing}],
              (clause [Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Perpetual, ModifyTarget.modification = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Literal 2) (Quantity.Literal 2)), ModifyTarget.ref = it, ModifyTarget.each = Nothing}]) {Clause.condition = Just (least 1 (Quantity.WasBound beheld))}
            ],
    entry "they choose another player. that player conjures a duplicate of that card into their hand. it perpetually gains prismatic" $
      let discarder = Trigger.thatPlayer
          other = slot "otherPlayer"
          duplicate = slot "duplicate"
       in Instructed
            [ Effect.ChoosePlayer ChoosePlayer.MkChoosePlayer {ChoosePlayer.scope = PlayerScope.Related PlayerRelation.AnyPlayer, ChoosePlayer.who = Nothing, ChoosePlayer.slot = other, ChoosePlayer.excluding = Just discarder, ChoosePlayer.attaching = Nothing, ChoosePlayer.linked = False, ChoosePlayer.secret = False, ChoosePlayer.chooser = PlayerRef.InSlot discarder, ChoosePlayer.perspective = PlayerRef.InSlot discarder},
              duplicating (ObjectRef.InSlot Target.becameSlot) (Quantity.Literal 1) duplicate (PlayerRef.InSlot other),
              Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Perpetual, ModifyTarget.modification = prismatic, ModifyTarget.ref = ObjectRef.InSlot duplicate, ModifyTarget.each = Nothing}
            ],
    -- The card exiled first is one of them.
    after [exiled, slot "fromHand"] "choose a creature card you own from outside the game. conjure a duplicate of that card into your hand for each card exiled from your hand this way" $
      Instructed
        [ Effect.Search
            Search.MkSearch
              { Search.searcher = you,
                Search.owner = you,
                Search.zones = Set.empty,
                Search.outsideTheGame = True,
                Search.quantity = Just (Quantity.Literal 1),
                Search.filter = Filter.HasCardType CardType.Creature,
                Search.descriptions = Seq.empty,
                Search.upTo = False,
                Search.destination = SearchDestination.Stay,
                Search.counters = Map.empty,
                Search.under = Nothing,
                Search.subject = Nothing,
                Search.slot = Just chosen,
                Search.handSlot = Nothing,
                Search.librarySlot = Nothing,
                Search.differentIn = Set.empty,
                Search.exactly = False,
                Search.andOr = False,
                Search.portion = Nothing,
                Search.selection = CardSelection.ByChoice,
                Search.total = Nothing,
                Search.sharing = Nothing
              },
          duplicating (ObjectRef.InSlot chosen) weeded (slot "duplicate") you
        ],
    after [exiled, slot "fromHand"] "seek an instant or sorcery card for each card exiled from your hand this way" $
      Instructed [moving Zone.Hand (seeking you (Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery]) weeded) Nothing LibraryPlacement.defaultValue],
    entry "the mana value of that card plus one" . Amount . Quantity.Arithmetic . Arithmetic.Plus $
      Plus.MkPlus (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot (slot "target") (Quantity.Measure Measure.ManaValue))) (Quantity.Literal 1),
    entry "it becomes a random color that it isn't in addition to its other colors" $
      Instructed
        [ Effect.ChooseQuality ChooseQuality.MkChooseQuality {ChooseQuality.quality = ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 1) ColorlessOption.ColorsOnly Nothing CardSelection.AtRandom, ChooseQuality.linked = False, ChooseQuality.secret = False, ChooseQuality.chooser = QualityChooser.Player you, ChooseQuality.among = Just (QualitiesHeld.MkQualitiesHeld Target.selfSlot HeldShare.None)},
          Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Indefinite, ModifyTarget.modification = Modification.ChosenColor ChangeMode.InAddition, ModifyTarget.ref = ObjectRef.InSlot Target.selfSlot, ModifyTarget.each = Nothing}
        ],
    entry "it becomes a black Bird in addition to its other colors and types, has flying, and has base power and toughness 1/1" $
      let become m = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Indefinite, ModifyTarget.modification = m, ModifyTarget.ref = ObjectRef.InSlot Trigger.castSpell, ModifyTarget.each = Nothing}
       in Instructed
            ( fmap
                become
                [ Modification.Colors ColorScope.AsCharacteristic ChangeMode.InAddition (Set.singleton Color.Black),
                  Modification.CreatureSubtype ChangeMode.InAddition (Subtype.Listed ListedSubtype.Bird),
                  Modification.GainKeyword Keyword.Flying,
                  Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness (Just (Quantity.Literal 1)) (Just (Quantity.Literal 1)))
                ]
            ),
    entry "a creature entered and a creature died this turn" . Asked $
      let entered = EventShape.CardArrivedIn CardArrivedIn.MkCardArrivedIn {CardArrivedIn.to = Zone.Battlefield, CardArrivedIn.excluding = Set.empty, CardArrivedIn.turn = WhichTurn.ThisTurn}
       in Condition.All (fmap (\shape -> least 1 (recorded shape [Filter.HasCardType CardType.Creature])) [entered, EventShape.MovedBetween (MovedBetween.MkMovedBetween Zone.Battlefield Zone.Graveyard)]),
    after [slot "sought"] "that card is in your hand" (Asked (least 1 (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Hand you)) (Filter.IsBound (slot "sought")) Aggregation.Members)))),
    entry "that each share a color with one or more permanents you control" (Described (Filter.Shares Trait.Color (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate yours))),
    -- As many abilities as there are colors then (CR 608.2h).
    after [slot "sought"] "for each color among permanents you control, those cards perpetually gain \"~ costs {1} less to cast.\"" $
      let cheaper = CostReduction.MkCostReduction {CostReduction.amount = ManaCost.MkManaCost [ManaSymbol.Generic 1], CostReduction.components = [], CostReduction.perEach = Quantity.Literal 1, CostReduction.condition = Nothing, CostReduction.whichTargets = Nothing, CostReduction.noneTargeted = False, CostReduction.direction = CostDirection.Less}
          given = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Perpetual, ModifyTarget.modification = Modification.GainAbility (GrantedAbility.SelfCostReduction cheaper), ModifyTarget.ref = ObjectRef.InSlot (slot "sought"), ModifyTarget.each = Nothing}
          colors = Quantity.Count (standing yours) {Count.aggregation = Aggregation.Distinct DistinctOf.Colors}
       in Instructed [Effect.ForEachNumber ForEachNumber.MkForEachNumber {ForEachNumber.upTo = colors, ForEachNumber.slot = slot "color", ForEachNumber.body = Seq.singleton given, ForEachNumber.payGate = Nothing, ForEachNumber.individually = False}],
    after [exiled] "a card was exiled this way" (Asked (least 1 (Quantity.BoundCount exiled))),
    entry "the chosen permanent is put into a graveyard from the battlefield" . Happens $ TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Chosen),
    -- CR 400.7d: asked of the spell, the permanent not being foretold.
    entry "the number of turns you've begun since it was foretold" (Amount (Quantity.AsCast (Quantity.TurnsBegun TurnKind.AnyTurn TurnsSince.BecameForetold you))),
    after [discarded] "seek two cards that don't share a card type with the discarded card" $
      Instructed [moving Zone.Hand (seeking you (Filter.Not (Filter.Shares (Trait.CardType Nothing) (Anchor.Bound Nothing discarded))) (Quantity.Literal 2)) Nothing LibraryPlacement.defaultValue],
    -- docs/decisions/whether-gilded-ambusher-counts-every-opponents-cards.md
    entry "each opponent exiles a nonland, nontoken permanent they control and a random nonland card from their library, then ~ deals damage to them equal to the total mana value of the cards exiled this way" $
      let opponent = slot "opponent"
          who = PlayerRef.InSlot opponent
          nonland = Filter.Not (Filter.HasCardType CardType.Land)
          theirs = ObjectRef.ChosenPermanents (anyOne (Filter.And [nonland, Filter.Not Filter.IsToken, Filter.HeldByBound Holder.Controller opponent])) {ChosenPermanents.chooser = who}
          total = Quantity.Count (amongst_ exiled (Aggregation.Total (Quantity.Measure Measure.ManaValue)))
       in Instructed
            [ loop
                (eachOf (PlayerRef.Relative PlayerRelation.Opponent))
                opponent
                False
                [placing (ObjectRef.AllOf (theirs :| [seeking who nonland (Quantity.Literal 1)])) Zone.Exile (Just exiled) EntryRiders.defaultValue, dealing (eachOf who) total]
            ],
    -- Those there are then (CR 611.2c), by whichever procedure (CR 708.7).
    entry "each face-down creature you control gains \"~ costs {2} less to turn face up\" and \"when ~ is turned face up, if it's a creature, put a +1/+1 counter on it.\"" $
      let cheaper =
            forbidding PlayerRelation.You $
              PlayerEffect.ModifyCost
                CostModifier.MkCostModifier
                  { CostModifier.subject = CostSubject.SpecialActions (CostedSpecialAction.TurnFaceUp Nothing),
                    CostModifier.matching = Filter.IsSource,
                    CostModifier.whichTargets = Nothing,
                    CostModifier.leastTargets = 1,
                    CostModifier.perTarget = Nothing,
                    CostModifier.perEach = Nothing,
                    CostModifier.countedAgainst = CountedAgainst.ChangeSource,
                    CostModifier.onlyNth = Nothing,
                    CostModifier.change = CostChange.Reduce AppliedReduction.MkAppliedReduction {AppliedReduction.amount = ManaCost.MkManaCost [ManaSymbol.Generic 2], AppliedReduction.atLeast = 0, AppliedReduction.reducesOnly = Nothing, AppliedReduction.orElse = []}
                  }
          grown = Effect.PutCounters PutCounters.MkPutCounters {PutCounters.kind = CounterKind.PlusOnePlusOne, PutCounters.alternatives = [], PutCounters.quantity = Quantity.Literal 1, PutCounters.ref = ObjectRef.InSlot Target.selfSlot, PutCounters.totalAtMost = Nothing, PutCounters.slot = Nothing, PutCounters.putter = Nothing, PutCounters.also = []}
          countered =
            TriggeredAbility.MkTriggeredAbility
              { TriggeredAbility.condition = TriggerCondition.TurnedFaceUp TurnedFaceUpTrigger.defaultValue,
                TriggeredAbility.modal = Modal.MkModal {Modal.modes = Seq.singleton Mode.MkMode {Mode.clauses = Seq.singleton (clause [grown]), Mode.targetSlots = Map.empty}, Modal.selection = ModeSelection.ChooseExactly 1, Modal.memory = ModeMemory.NoMemory, Modal.listing = ModeListing.Bulleted, Modal.shared = Seq.empty},
                TriggeredAbility.intervening = Just (least 1 (Quantity.Count (amongst_ Target.selfSlot Aggregation.Members) {Count.filter = Filter.HasCardType CardType.Creature})),
                TriggeredAbility.checked = InterveningCheck.OnTriggerAndResolution,
                TriggeredAbility.name = Nothing,
                TriggeredAbility.limit = TriggerLimit.Unlimited,
                TriggeredAbility.functionsFrom = Set.empty,
                TriggeredAbility.keyword = Nothing,
                TriggeredAbility.fixed = []
              }
          given a = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Indefinite, ModifyTarget.modification = Modification.GainAbility a, ModifyTarget.ref = ObjectRef.EachMatching (Filter.And [Filter.IsFaceDown, Filter.HasCardType CardType.Creature, yours]), ModifyTarget.each = Nothing}
       in Instructed (fmap given [GrantedAbility.Player cheaper, GrantedAbility.Triggered countered]),
    after [exiled] "2 plus the exiled creature's mana value" . Amount . Quantity.Arithmetic . Arithmetic.Plus $
      Plus.MkPlus (Quantity.Literal 2) (Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.BeforeMove exiled, Count.filter = Filter.And [], Count.aggregation = Aggregation.Greatest (Quantity.Measure Measure.ManaValue)}),
    entry "you may pay {0} rather than pay the unearth cost of the first unearth ability you activate each turn" . Governed . forbidding PlayerRelation.You . PlayerEffect.AlternativeKeywordCost $
      AlternativeKeywordCost.MkAlternativeKeywordCost {AlternativeKeywordCost.criterion = Filter.And [], AlternativeKeywordCost.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost []), Cost.components = []}, AlternativeKeywordCost.grantedBy = KeywordDesignator.OfFamily KeywordFamily.Unearth, AlternativeKeywordCost.onlyFirst = Just (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))},
    entry "you have a boon" (Asked (least 1 (Quantity.Boons you))),
    after [slot "sought"] "choose one of those cards and shuffle the rest into your library" $
      Instructed
        [ Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.ChosenCardFromAmong (amongst (slot "sought") HowMany.one (Filter.And [])), BindObjects.slot = chosen, BindObjects.act = Nothing},
          Effect.ShuffleIntoLibrary ShuffleIntoLibrary.MkShuffleIntoLibrary {ShuffleIntoLibrary.library = Just you, ShuffleIntoLibrary.ref = those (slot "sought") (Filter.Not (Filter.IsBound chosen)), ShuffleIntoLibrary.slot = Nothing}
        ],
    entry "seek an instant or sorcery card with mana value 3 or less. until end of turn, you may cast that card without paying its mana cost" $
      let free = FreeCast.MkFreeCast {FreeCast.spells = Filter.IsBound (slot "sought"), FreeCast.price = PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost []), FreeCast.instead = [], FreeCast.amount = Nothing, FreeCast.from = Just Zone.Hand, FreeCast.onlyNth = Nothing, FreeCast.limit = PermissionLimit.Unlimited, FreeCast.asThoughFlash = False}
          cheap = Filter.And [Filter.Or (fmap Filter.HasCardType [CardType.Instant, CardType.Sorcery]), Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.Literal 3))]
       in Instructed [placing (seeking you cheap (Quantity.Literal 1)) Zone.Hand (Just (slot "sought")) EntryRiders.defaultValue, Effect.AffectPlayers AffectPlayers.MkAffectPlayers {AffectPlayers.duration = Duration.UntilEndOfTurn, AffectPlayers.players = AffectedPlayers.Named you, AffectPlayers.effect = PlayerEffect.PayRatherThanManaCost free}],
    let kept f = TargetSlot.upTo 1 Pool.CardsInExile (Just (Filter.And [f, Filter.IsExiledWithSource ExiledPile.OwnAbilities]))
     in aiming [(slot "target", kept (Filter.HasCardType CardType.Creature)), (slot "target2", kept (Filter.Or (fmap Filter.HasCardType [CardType.Instant, CardType.Sorcery])))] "choose up to one target creature card and up to one target instant or sorcery card from among cards exiled with ~. conjure a duplicate of each of those cards into your hand" $
          Instructed [duplicating (ObjectRef.AllOf (ObjectRef.InSlot (slot "target") :| [ObjectRef.InSlot (slot "target2")])) (Quantity.Literal 1) (slot "conjured") you],
    after [slot "sought"] "conjure two duplicates of it into your graveyard" $
      Instructed [case duplicating (ObjectRef.InSlot (slot "sought")) (Quantity.Literal 2) (slot "conjured") you of Effect.Conjure c -> Effect.Conjure c {Conjure.destination = ConjureDestination.Graveyard}; e -> e],
    after [slot "conjured"] "that card is on the battlefield" . Asked . least 1 . Quantity.Count $ standing (Filter.IsBound (slot "conjured")),
    entry "you have fewer cards in hand than the number of basic land types among lands you control" . Asked . Condition.Compares $
      Compares.MkCompares
        (Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Hand you), Count.filter = Filter.And [], Count.aggregation = Aggregation.Members})
        Comparison.LessThan
        (Quantity.Count (standing (Filter.And [Filter.HasCardType CardType.Land, yours])) {Count.aggregation = Aggregation.Distinct DistinctOf.BasicLandTypes}),
    entry "~ is in your graveyard and its toughness is 2 or greater" . Asked . least 1 $
      Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Graveyard you), Count.filter = Filter.And [Filter.IsSource, Filter.Measures (Measures.MkMeasures Measure.Toughness Comparison.AtLeast (Operand.Literal 2))], Count.aggregation = Aggregation.Members},
    entry "~ perpetually gets -1/-1, then return it to the battlefield" $
      Instructed [sizing (-1) (ObjectRef.InSlot Target.selfSlot), moving Zone.Battlefield (ObjectRef.InSlot Target.selfSlot) (Just Zone.Graveyard) LibraryPlacement.defaultValue],
    entry "you cast your second noncreature spell in a turn" . Happens . TriggerCondition.SpellCast $
      (SpellCast.matching (Filter.And [yours, Filter.Not (Filter.HasCardType CardType.Creature)])) {SpellCast.ordinal = Just 2},
    aiming [(slot "target", TargetSlot.required Pool.CardsInExile (Just (Filter.And [Filter.HasCardType CardType.Creature, Filter.IsExiledWithSource ExiledPile.OwnAbilities])))] "target creature card exiled with ~ perpetually loses all abilities and has base power and toughness 1/1" $
      Instructed
        [ perpetually (Modification.LoseAllAbilities Nothing) (ObjectRef.InSlot (slot "target")),
          perpetually (Modification.SetBasePowerToughness SetBasePowerToughness.MkSetBasePowerToughness {SetBasePowerToughness.power = Just (Quantity.Literal 1), SetBasePowerToughness.toughness = Just (Quantity.Literal 1)}) (ObjectRef.InSlot (slot "target"))
        ],
    entry "other creatures you control of the chosen type and creature cards of that type in your hand perpetually get +1/+1" $
      let kin = [Filter.HasCardType CardType.Creature, Filter.HasChosenSubtype (ChoiceReading.At ChoiceOrdinal.First)]
          held = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You), EachCardInHiddenZone.filter = Just (Filter.And kin)}
       in Instructed [sizing 1 (ObjectRef.AllOf (ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, yours, Filter.HasChosenSubtype (ChoiceReading.At ChoiceOrdinal.First), Filter.Not Filter.IsSource]) :| [held]))],
    after [slot "sought"] "~ and that Dragon card each perpetually get +1/+1" $
      Instructed [sizing 1 (ObjectRef.AllOf (ObjectRef.InSlot Target.selfSlot :| [ObjectRef.InSlot (slot "sought")]))],
    entry "choose a creature with the least toughness among creatures your opponents control. it perpetually gets -1/-1" $
      let least_ = Filter.Measures (Measures.MkMeasures Measure.Toughness Comparison.AtMost (Operand.OfEachOtherCandidate (OtherCandidates.MkOtherCandidates Measure.Toughness CandidateScope.EveryCandidate)))
          theirs = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)
       in Instructed [sizing (-1) (ObjectRef.ChosenPermanents (anyOne (Filter.And [Filter.HasCardType CardType.Creature, theirs, least_])))],
    entry "for each creature your opponents control, conjure a card named Stab Wound onto the battlefield attached to that creature" $
      let theirs = Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)]
          worn = fielded (Just (slot "creature"))
       in Instructed [loop (ObjectRef.EachMatching theirs) (slot "creature") False [conjuring (anyNamed ["Stab Wound"]) Nothing worn Nothing]],
    entry "conjure a card named Death of a Thousand Stings, Lethal Sting, or Stinging Shot at random into your hand and reveal it" $
      Instructed
        [ conjuring (anyNamed ["Death of a Thousand Stings", "Lethal Sting", "Stinging Shot"]) Nothing ConjureDestination.Hand (Just (slot "conjured")),
          Effect.Reveal Reveal.MkReveal {Reveal.ref = ObjectRef.InSlot (slot "conjured"), Reveal.slot = Nothing, Reveal.revealer = Nothing}
        ],
    -- One action (CR 608.2f).
    entry "conjure the Power Nine into your library" $
      let further name = ConjurePart.MkConjurePart {ConjurePart.quantity = Conjure.defaultQuantity, ConjurePart.cards = ConjureCards.Reference FromReference.MkFromReference {FromReference.filter = anyNamed [name], FromReference.amount = Nothing, FromReference.set = Nothing, FromReference.pool = Nothing}}
          others = fmap further ["Black Lotus", "Mox Emerald", "Mox Jet", "Mox Pearl", "Mox Ruby", "Mox Sapphire", "Timetwister", "Time Walk"]
       in Instructed $ case conjuring (anyNamed ["Ancestral Recall"]) Nothing (ConjureDestination.Library Nothing) Nothing of
            Effect.Conjure c -> [Effect.Conjure c {Conjure.also = others}]
            e -> [e],
    entry "choose one of those creatures. conjure a duplicate of the chosen creature into your hand" $
      Instructed
        [ Effect.ChoosePermanents (choice you HowMany.one Zone.Battlefield (Filter.IsBound (slot "thoseDamagers")) chosen),
          duplicating (ObjectRef.InSlot chosen) (Quantity.Literal 1) (slot "duplicate") you
        ],
    entry "seek a card with greater mana value and exile it. until the end of your next turn, you may play the exiled card" $
      let sought = slot "sought"
          greater = Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.GreaterThan (Operand.OfBound (BoundMeasure.MkBoundMeasure Target.discardedSlot Measure.ManaValue)))
       in Instructed
            [ placing (seeking you greater (Quantity.Literal 1)) Zone.Hand (Just sought) EntryRiders.defaultValue,
              placing (ObjectRef.InSlot sought) Zone.Exile (Just exiled) EntryRiders.defaultValue,
              playing Duration.UntilEndOfYourNextTurn you (ObjectRef.InSlot exiled) ManaSpending.AsProduced
            ],
    entry "exile all Mountain cards from your library. when you do, ~ deals that much damage to target creature or planeswalker an opponent controls" $
      let mountains = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Library, EachCardInHiddenZone.scope = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You), EachCardInHiddenZone.filter = Just (Filter.HasSubtype (Subtype.Listed ListedSubtype.Mountain))}
       in Instructed
            [ placing mountains Zone.Exile (Just exiled) EntryRiders.defaultValue,
              Reflexive.arm (toward [(slot "target", opposed)] [dealing (ObjectRef.InSlot (slot "target")) (Quantity.BoundCount exiled)])
            ],
    entry "note that excess damage, then you get a one-time boon with \"when you cast an instant or sorcery spell, this boon deals damage equal to the noted number to target creature or planeswalker an opponent controls.\"" $
      let spells = SpellCast.matching (Filter.And [yours, Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery]])
       in Instructed [blessing (TriggerCondition.SpellCast spells) (toward [(slot "victim", opposed)] [dealing (ObjectRef.InSlot (slot "victim")) (Quantity.InSlot (slot "excess"))])],
    after [slot "looked"] "if a card among them has flying, ~ perpetually gains flying. the same is true for first strike, double strike, deathtouch, haste, hexproof, indestructible, lifelink, menace, protection, reach, trample, and vigilance" $
      let sharing k = Modification.GainKeywordsAmong k (KeywordHolders.InZone Zone.Library) (Filter.IsBound (slot "looked"))
       in Instructed . fmap (\k -> perpetually (sharing k) (ObjectRef.InSlot Target.selfSlot)) $
            fmap KeywordDesignator.OfKeyword [Keyword.Flying, Keyword.FirstStrike, Keyword.DoubleStrike, Keyword.Deathtouch, Keyword.Haste]
              <> [KeywordDesignator.OfFamily KeywordFamily.Hexproof]
              <> fmap KeywordDesignator.OfKeyword [Keyword.Indestructible, Keyword.Lifelink, Keyword.Menace]
              <> [KeywordDesignator.OfFamily KeywordFamily.Protection]
              <> fmap KeywordDesignator.OfKeyword [Keyword.Reach, Keyword.Trample, Keyword.Vigilance],
    entry "switch the power and toughness of each creature on the battlefield" $
      Instructed [Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Indefinite, ModifyTarget.modification = Modification.SwitchPowerToughness, ModifyTarget.ref = ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.IsInZone Zone.Battlefield]), ModifyTarget.each = Nothing}],
    entry "~ leaves your graveyard" (Happens (TriggerCondition.LeavesZone (LeavesZoneTrigger.self Zone.Graveyard))),
    aiming [(slot "target", TargetSlot.required (Pool.CardsInGraveyardAnd GraveyardPartner.BattlefieldCreatures (ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You))) (Just (Filter.And [Filter.HasCardType CardType.Creature, Filter.Or [yours, Filter.IsInZone Zone.Graveyard]])))] "target creature you control or creature card in your graveyard perpetually gains \"when a creature you control with greater mana value than ~ dies, return ~ from your graveyard to the battlefield tapped.\"" $
      let greater = Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.GreaterThan (Operand.OfSource Measure.ManaValue))
          dies = TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching (Filter.And [Filter.HasCardType CardType.Creature, yours, greater])))
          rises = case moving Zone.Battlefield (ObjectRef.InSlot Target.selfSlot) (Just Zone.Graveyard) LibraryPlacement.defaultValue of
            Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.riders = EntryRiders.defaultValue {EntryRiders.tapped = TapState.Tapped}}
            e -> e
       in Instructed [perpetually (Modification.GainAbility (GrantedAbility.Triggered (Reflexive.triggered (Reflexive.taking [rises])) {TriggeredAbility.condition = dies})) (ObjectRef.InSlot (slot "target"))],
    entry "each opponent sacrifices a creature of their choice. each opponent who can't discards a card" $
      let opponents = PlayerRef.Relative PlayerRelation.Opponent
          sacrificed = slot "sacrificed"
       in Instructed
            [ Effect.PlayerSacrifices PlayerSacrifices.MkPlayerSacrifices {PlayerSacrifices.players = opponents, PlayerSacrifices.who = Nothing, PlayerSacrifices.filter = Filter.HasCardType CardType.Creature, PlayerSacrifices.also = [], PlayerSacrifices.quantity = Quantity.Literal 1, PlayerSacrifices.permanents = Just sacrificed, PlayerSacrifices.buried = Nothing, PlayerSacrifices.selection = CardSelection.ByChoice},
              Effect.Discard (Discard.Counted CountedDiscard.MkCountedDiscard {CountedDiscard.player = opponents, CountedDiscard.quantity = less (Quantity.Literal 1) (Quantity.Count (amongst_ sacrificed Aggregation.Members) {Count.filter = Filter.HeldByRecipient Holder.Controller}), CountedDiscard.discarded = Nothing, CountedDiscard.revealed = False})
            ],
    entry "for each of that spell's colors, each opponent loses 1 life and you gain 1 life" $
      let hues = Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Trigger.castSpell (Quantity.Measure Measure.ColorCount))
       in Instructed
            [ Effect.LoseLife LifeLoss.MkLifeLoss {LifeLoss.player = PlayerRef.Relative PlayerRelation.Opponent, LifeLoss.quantity = hues, LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing},
              Effect.GainLife (PlayerQuantity.MkPlayerQuantity you hues)
            ],
    entry "you may put any number of Aura cards from your graveyard and/or hand onto the battlefield attached to it" $
      Told
        [ (clause [Effect.Search searching {Search.zones = Set.fromList [Zone.Hand, Zone.Graveyard], Search.quantity = Nothing, Search.filter = Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura), Filter.CanAttachToSubject], Search.upTo = True, Search.destination = SearchDestination.BattlefieldAttached, Search.andOr = True}])
            { Clause.optionality = Optionality.Optional you MayPass.AllSeatsFirst
            }
        ],
    entry "add X {U} and X {R}, where X is ~'s intensity" . Instructed $
      fmap
        (\c -> case adding (ManaType.Colored c) of Effect.AddMana a -> Effect.AddMana a {ManaAddition.count = Quantity.Intensity}; e -> e)
        [Color.Blue, Color.Red],
    entry "each card in its controller's graveyard, hand, and library with the same name as that spell perpetually gain \"~ costs {2} more to cast.\"" $
      let target = slot "target"
          whose = ZoneScope.ControllerOfBound target Nothing
          namesake = Filter.Shares Trait.Name (Anchor.Bound Nothing target)
          hidden zone = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = zone, EachCardInHiddenZone.scope = whose, EachCardInHiddenZone.filter = Just namesake}
          dearer = CostReduction.MkCostReduction {CostReduction.amount = ManaCost.MkManaCost [ManaSymbol.Generic 2], CostReduction.components = [], CostReduction.perEach = Quantity.Literal 1, CostReduction.condition = Nothing, CostReduction.whichTargets = Nothing, CostReduction.noneTargeted = False, CostReduction.direction = CostDirection.More}
       in Instructed [perpetually (Modification.GainAbility (GrantedAbility.SelfCostReduction dearer)) (ObjectRef.AllOf (ObjectRef.EachCardInGraveyard EachCardInGraveyard.MkEachCardInGraveyard {EachCardInGraveyard.graveyards = whose, EachCardInGraveyard.filter = namesake} :| [hidden HiddenZone.Hand, hidden HiddenZone.Library]))],
    entry "put all cards exiled with ~ onto the battlefield. they gain haste. sacrifice them at the beginning of the next end step" $
      let them = slot "them"
          ending = TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Ending EndingStep.EndStep) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))
       in Instructed
            [ placing (exiledWith Nothing) Zone.Battlefield (Just them) EntryRiders.defaultValue,
              Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Indefinite, ModifyTarget.modification = Modification.GainKeyword Keyword.Haste, ModifyTarget.ref = ObjectRef.InSlot them, ModifyTarget.each = Nothing},
              Reflexive.delay ((Onset.Immediately, Nothing), ending) Nothing (Reflexive.taking [Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect (ObjectRef.InSlot them) Sacrificer.EffectController Nothing Nothing)])
            ],
    -- The mana value is the card's in the graveyard (Sister Hospitaller's ruling, CR
    -- 608.2h).
    after [slot "returned"] "it gains haste. if its mana value is 4 or greater, sacrifice it at the beginning of your next end step" $
      let it = ObjectRef.InSlot (slot "returned")
          ending = TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Ending EndingStep.EndStep) Nothing (TurnScope.PlayersTurn you))
          dear = least 4 (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot (slot "target") (Quantity.Measure Measure.ManaValue)))
       in Told
            [ clause [Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Indefinite, ModifyTarget.modification = Modification.GainKeyword Keyword.Haste, ModifyTarget.ref = it, ModifyTarget.each = Nothing}],
              (clause [Reflexive.delay ((Onset.Immediately, Nothing), ending) Nothing (Reflexive.taking [Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect it Sacrificer.EffectController Nothing Nothing)])]) {Clause.condition = Just dear}
            ],
    entry "with one or more oil counters on it" (Described (bearing (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "oil"))))),
    entry "conjure X duplicates of it into exile, where X is the number of oil counters on it. those duplicates perpetually get +X/+X. then shuffle those duplicates into your library" $
      let gone = Trigger.departedPermanent
          duplicates = slot "duplicates"
          oiled = Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot gone (Quantity.ObjectCounters (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "oil")))))
          exiling e = case e of
            Effect.Conjure c -> Effect.Conjure c {Conjure.destination = ConjureDestination.Exile False}
            _ -> e
       in Instructed
            [ exiling (duplicating (ObjectRef.InSlot gone) oiled duplicates you),
              perpetually (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness oiled oiled)) (ObjectRef.InSlot duplicates),
              Effect.ShuffleIntoLibrary ShuffleIntoLibrary.MkShuffleIntoLibrary {ShuffleIntoLibrary.library = Nothing, ShuffleIntoLibrary.ref = ObjectRef.InSlot duplicates, ShuffleIntoLibrary.slot = Nothing}
            ],
    entry "count the number of cards in your hand. you may cast a spell with mana value equal to that number from your hand without paying its mana cost" $
      let counted = slot "counted"
          held = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You), EachCardInHiddenZone.filter = Nothing}
          equal = Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.Exactly (Operand.AmountInSlot counted))
       in Instructed
            [ Effect.BindAmount (BindAmount.MkBindAmount (Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Hand you), Count.filter = Filter.And [], Count.aggregation = Aggregation.Members}) counted),
              Effect.OfferCast (freely held) {OfferCast.offer = casting {CastOffer.withoutPayingManaCost = True, CastOffer.restriction = Just equal}}
            ],
    after [slot "looked"] "choose one of them and put all cards with the same name as the chosen card from among them into your hand. you lose 1 life for each card put into your hand this way" $
      let seen = slot "looked"
          taken = slot "taken"
          one = ChosenCardFromAmong.MkChosenCardFromAmong {ChosenCardFromAmong.slot = seen, ChosenCardFromAmong.filter = Filter.And [], ChosenCardFromAmong.count = HowMany.one, ChosenCardFromAmong.total = Nothing, ChosenCardFromAmong.onePer = Nothing, ChosenCardFromAmong.differentIn = Set.empty, ChosenCardFromAmong.chooser = you, ChosenCardFromAmong.pileChooser = Nothing, ChosenCardFromAmong.faceUpPile = False, ChosenCardFromAmong.selection = CardSelection.ByChoice, ChosenCardFromAmong.rest = False}
          alike = ObjectRef.EachCardFromAmong EachCardFromAmong.MkEachCardFromAmong {EachCardFromAmong.slot = seen, EachCardFromAmong.filter = Filter.Shares Trait.Name (Anchor.Bound Nothing chosen), EachCardFromAmong.first = False}
       in Instructed
            [ Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.ChosenCardFromAmong one, BindObjects.slot = chosen, BindObjects.act = Nothing},
              placing alike Zone.Hand (Just taken) EntryRiders.defaultValue,
              Effect.LoseLife LifeLoss.MkLifeLoss {LifeLoss.player = you, LifeLoss.quantity = Quantity.Count (amongst_ taken Aggregation.Members) {Count.scope = Scope.Type.OverBound BoundReading.BeforeMove taken}, LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing}
            ],
    -- CR 701.12a: both or neither.
    aiming [(slot "target", TargetSlot.required Pool.Creatures Nothing), (slot "target2", TargetSlot.required Pool.Creatures (Just (Filter.Not (Filter.IsBound (slot "target")))))] "perpetually exchange target creature's base power with another target creature's base power" $
      Instructed
        [ Effect.ExchangeValues ExchangeValues.MkExchangeValues {ExchangeValues.one = ExchangedValue.BasePower (ObjectRef.InSlot (slot "target")), ExchangeValues.other = ExchangedValue.BasePower (ObjectRef.InSlot (slot "target2")), ExchangeValues.duration = Duration.Perpetual}
        ],
    after [permanent] "activated abilities of that permanent can't be activated this turn" (Instructed [dormant]),
    after [exiled] "if the spell is countered this way, exile it with three time counters on it instead of putting it into its owner's graveyard. if it doesn't have suspend, it gains suspend" $
      let unsuspended = ObjectRef.EachCardFromAmong EachCardFromAmong.MkEachCardFromAmong {EachCardFromAmong.slot = exiled, EachCardFromAmong.filter = Filter.Not (Filter.HasKeywordFamily KeywordFamily.Suspend), EachCardFromAmong.first = False}
       in Instructed
            [ Effect.PutCounters PutCounters.MkPutCounters {PutCounters.kind = CounterKind.Time, PutCounters.alternatives = [], PutCounters.quantity = Quantity.Literal 3, PutCounters.ref = ObjectRef.InSlot exiled, PutCounters.totalAtMost = Nothing, PutCounters.slot = Nothing, PutCounters.putter = Nothing, PutCounters.also = []},
              Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Indefinite, ModifyTarget.modification = Modification.GainKeyword (Keyword.Suspend Nothing), ModifyTarget.ref = unsuspended, ModifyTarget.each = Nothing}
            ],
    entry "three or more creatures are damaged" . Asked . least 3 $
      Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = Filter.And [Filter.HasCardType CardType.Creature, Filter.Measures (Measures.MkMeasures Measure.MarkedDamage Comparison.AtLeast (Operand.Literal 1))], Count.aggregation = Aggregation.Members},
    entry "that creature is still on the battlefield" . Asked . least 1 $
      Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = Filter.IsBound Target.becameSlot, Count.aggregation = Aggregation.Members},
    entry "that opponent loses 1 life" $
      Instructed [Effect.LoseLife LifeLoss.MkLifeLoss {LifeLoss.player = PlayerRef.HolderOfBound Holder.Controller Hop.Itself Target.becameSlot, LifeLoss.quantity = Quantity.Literal 1, LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing}],
    entry "the exiled card's owner seeks a nonland card with lesser mana value than the exiled card" $
      let exiledCard = slot "exiledCard"
          owner = PlayerRef.OwnersOfExiledBy ExiledPile.OwnAbilities Target.selfSlot
          value = Quantity.AgainstExiledPile AgainstExiledPile.MkAgainstExiledPile {AgainstExiledPile.pile = ExiledPile.OwnAbilities, AgainstExiledPile.filter = Filter.And [], AgainstExiledPile.quantity = Quantity.Measure Measure.ManaValue}
          lesser = Filter.And [Filter.Not (Filter.HasCardType CardType.Land), Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.LessThan (Operand.AmountInSlot exiledCard))]
       in Instructed
            [ Effect.BindAmount (BindAmount.MkBindAmount value exiledCard),
              moving Zone.Hand (ObjectRef.RandomCard RandomCard.MkRandomCard {RandomCard.zone = HiddenZone.Library, RandomCard.player = owner, RandomCard.filter = lesser, RandomCard.count = Quantity.Literal 1}) Nothing LibraryPlacement.defaultValue
            ],
    entry "each player discards their hand, then conjures a duplicate of each of seven random cards from the library of the player to their right into their hand. the duplicates perpetually gain prismatic" $
      let conjurer = slot "conjurer"
          drawn = slot "random"
          duplicates = slot "duplicates"
          neighbor = PlayerRef.Neighbor (Neighbor.MkNeighbor (Just SeatSide.Rightward) PlayerRelation.AnyPlayer) (Just conjurer)
          sampled = ObjectRef.RandomCard RandomCard.MkRandomCard {RandomCard.zone = HiddenZone.Library, RandomCard.player = neighbor, RandomCard.filter = Filter.And [], RandomCard.count = Quantity.Literal 7}
          hands = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer), EachCardInHiddenZone.filter = Nothing}
       in Instructed
            [ Effect.Discard (Discard.These TheseDiscard.MkTheseDiscard {TheseDiscard.cards = hands, TheseDiscard.discarded = Nothing}),
              loop
                (eachOf (PlayerRef.Relative PlayerRelation.AnyPlayer))
                conjurer
                False
                [ holding drawn sampled,
                  Effect.Conjure Conjure.MkConjure {Conjure.quantity = Conjure.defaultQuantity, Conjure.cards = ConjureCards.Duplicate (ObjectRef.InSlot drawn), Conjure.selection = Conjure.defaultSelection, Conjure.drafted = False, Conjure.destination = ConjureDestination.Hand, Conjure.slot = Just duplicates, Conjure.conjurer = PlayerRef.InSlot conjurer, Conjure.owner = Nothing, Conjure.also = []},
                  Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Perpetual, ModifyTarget.modification = prismatic, ModifyTarget.ref = ObjectRef.InSlot duplicates, ModifyTarget.each = Nothing}
                ]
            ],
    after [slot "random"] "you may play that card for as long as it's in your graveyard" $
      Instructed [Effect.GrantPlayFromExile (granting (ObjectRef.InSlot (slot "random"))) {GrantPlayFromExile.zone = GrantZone.Graveyard}],
    entry "each other player also shuffles their hand and graveyard into their library, then draws seven cards" $
      let others = PlayerRef.Relative PlayerRelation.AnotherPlayer
          whose = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.AnotherPlayer)
          hands = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = whose, EachCardInHiddenZone.filter = Nothing}
          graveyards = ObjectRef.EachCardInGraveyard EachCardInGraveyard.MkEachCardInGraveyard {EachCardInGraveyard.graveyards = whose, EachCardInGraveyard.filter = Filter.And []}
       in Instructed
            [ Effect.ShuffleIntoLibrary ShuffleIntoLibrary.MkShuffleIntoLibrary {ShuffleIntoLibrary.library = Just others, ShuffleIntoLibrary.ref = ObjectRef.AllOf (hands :| [graveyards]), ShuffleIntoLibrary.slot = Nothing},
              drawing others (Quantity.Literal 7)
            ],
    after [slot "looked"] "you may put a creature card with mana value 3 or less from among them onto the battlefield, then conjure a duplicate of that card onto the battlefield. the duplicate perpetually has base power and toughness 1/1. put the rest on the bottom of your library in a random order" $
      let found = slot "put"
          duplicate = slot "conjured"
          small = Filter.And [Filter.HasCardType CardType.Creature, Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.Literal 3))]
          one = Quantity.Literal 1
       in Told
            [ ( clause
                  [ placing (ObjectRef.ChosenCardFromAmong (amongst (slot "looked") HowMany.one small)) Zone.Battlefield (Just found) EntryRiders.defaultValue,
                    Effect.Conjure Conjure.MkConjure {Conjure.quantity = one, Conjure.cards = ConjureCards.Duplicate (ObjectRef.InSlot found), Conjure.selection = Conjure.defaultSelection, Conjure.drafted = False, Conjure.destination = ConjureDestination.Battlefield ConjureEntry.defaultValue, Conjure.slot = Just duplicate, Conjure.conjurer = you, Conjure.owner = Nothing, Conjure.also = []},
                    Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Perpetual, ModifyTarget.modification = Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness (Just one) (Just one)), ModifyTarget.ref = ObjectRef.InSlot duplicate, ModifyTarget.each = Nothing}
                  ]
              )
                { Clause.optionality = Optionality.Optional you MayPass.AllSeatsFirst
                },
              clause [moving Zone.Library (ObjectRef.InSlot (slot "looked")) Nothing (LibraryPlacement.RandomOrder LibraryPosition.Bottom)]
            ],
    entry "from among cards put into your hand this turn" . Described . Filter.BeforeMove $
      Filter.And [Filter.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.from = Set.empty, EnteredZone.to = Zone.Hand, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False}, owned],
    entry "a permanent you controlled explored this turn" (Asked (least 1 (recorded (EventShape.PermanentActed PermanentAction.Explore) [yours]))),
    entry "exile another artifact you control or an artifact card in your graveyard" $
      Instructed
        [ moving
            Zone.Exile
            ( ObjectRef.OneAmong CardSelection.ByChoice . ObjectRef.AllOf $
                ObjectRef.EachMatching (Filter.And [Filter.Not Filter.IsSource, Filter.HasCardType CardType.Artifact, yours])
                  :| [ObjectRef.EachCardInGraveyard (EachCardInGraveyard.MkEachCardInGraveyard {EachCardInGraveyard.graveyards = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You), EachCardInGraveyard.filter = Filter.HasCardType CardType.Artifact})]
            )
            Nothing
            LibraryPlacement.defaultValue
        ],
    aiming [(slot "target", TargetSlot.required Pool.Players (Just (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent))))] "target opponent reveals each nonland card in their hand with mana value 4 or less. choose a card revealed this way or a card in their graveyard. exile that card" $
      let theirs = ZoneScope.InSlot (slot "target")
          shown = EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = theirs, EachCardInHiddenZone.filter = Just (Filter.And [Filter.Not (Filter.HasCardType CardType.Land), Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.Literal 4))])}
       in Instructed
            [ Effect.Reveal (Reveal.MkReveal (ObjectRef.EachCardInHiddenZone shown) (Just (slot "revealed")) Nothing),
              moving
                Zone.Exile
                ( ObjectRef.OneAmong CardSelection.ByChoice . ObjectRef.AllOf $
                    those (slot "revealed") (Filter.And [])
                      :| [ObjectRef.EachCardInGraveyard (EachCardInGraveyard.MkEachCardInGraveyard {EachCardInGraveyard.graveyards = theirs, EachCardInGraveyard.filter = Filter.And []})]
                )
                Nothing
                LibraryPlacement.defaultValue
            ],
    entry "exile from that player's library a random card with mana value equal to the damage dealt. you may cast that card this turn" $
      let dealt = Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.Exactly (Operand.AmountInSlot Target.thatMuchSlot))
          random = RandomCard.MkRandomCard {RandomCard.zone = HiddenZone.Library, RandomCard.player = PlayerRef.InSlot (slot "thatPlayer"), RandomCard.filter = dealt, RandomCard.count = Quantity.Literal 1}
       in Instructed
            [ placing (ObjectRef.RandomCard random) Zone.Exile (Just exiled) EntryRiders.defaultValue,
              case playing Duration.UntilEndOfTurn you (ObjectRef.InSlot exiled) ManaSpending.AsProduced of
                Effect.GrantPlayFromExile g -> Effect.GrantPlayFromExile g {GrantPlayFromExile.verb = PermissionVerb.Cast}
                e -> e
            ],
    after [slot "excess"] "if excess damage was dealt this way, conjure a card with mana value equal to that excess damage from ~'s spellbook onto the battlefield. if that excess damage is 4 or greater, instead conjure a card named Admiral Beckett Brass onto the battlefield" $
      let excess = Quantity.InSlot (slot "excess")
          titled = Filter.HasName . CardName.MkCardName . Text.pack
          reckoned = Condition.Compares . (\(comparison, k) -> Compares.MkCompares excess comparison (Quantity.Literal k))
          spellbook = Filter.Or (fmap titled ["Admiral Beckett Brass", "Corsair Captain", "Spyglass Siren", "Staunch Crewmate"])
       in Told
            [ (clause [conjuring (Filter.And [spellbook, Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.Exactly Operand.EnclosingAmount)]) (Just excess) (fielded Nothing) Nothing]) {Clause.condition = Just (Condition.All [reckoned (Comparison.AtLeast, 1), reckoned (Comparison.AtMost, 3)])},
              (clause [conjuring (titled "Admiral Beckett Brass") Nothing (fielded Nothing) Nothing]) {Clause.condition = Just (reckoned (Comparison.AtLeast, 4))}
            ],
    -- The card conjured may make the "if" so, which is asked once, first.
    entry "conjure a card named Arguel's Blood Fast onto the battlefield and you may transform it. if you control an enchantment named Arguel's Blood Fast and a land named Temple of Aclazotz, instead create two 4/3 white and black Vampire Demon creature tokens with flying" $
      let titled = Filter.HasName . CardName.MkCardName . Text.pack
          controlled kind name = Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.And [Filter.HasCardType kind, titled name, yours]) Aggregation.Members)
          (fast, temple) = (slot "asked", slot "asked2")
          none held = Condition.Compares (Compares.MkCompares (Quantity.InSlot held) Comparison.Exactly (Quantity.Literal 0))
          lacking = Just (Condition.Any [none fast, none temple])
          line = TypeLine.MkTypeLine {TypeLine.supertypes = Set.empty, TypeLine.types = Set.singleton CardType.Creature, TypeLine.subtypes = [Subtype.Listed ListedSubtype.Vampire, Subtype.Listed ListedSubtype.Demon]}
          face = (Predefined.face CardType.Creature (Subtype.Listed ListedSubtype.Vampire) [Keyword.Flying] []) {Face.name = CardName.MkCardName (Text.pack "Vampire Demon Token"), Face.typeLine = line, Face.colorIndicator = Set.fromList [Color.White, Color.Black], Face.power = Just (Power.MkPower (Quantity.Literal 4)), Face.toughness = Just (Toughness.MkToughness (Quantity.Literal 3))}
          demon = Predefined.card Layout.Normal (face :| [])
       in Told
            [ clause [Effect.BindAmount (BindAmount.MkBindAmount (controlled CardType.Enchantment "Arguel's Blood Fast") fast), Effect.BindAmount (BindAmount.MkBindAmount (controlled CardType.Land "Temple of Aclazotz") temple)],
              (clause [conjuring (titled "Arguel's Blood Fast") Nothing (fielded Nothing) (Just (slot "conjured"))]) {Clause.condition = lacking},
              (clause [Effect.Transform (Transform.plain (ObjectRef.InSlot (slot "conjured")))]) {Clause.condition = lacking, Clause.optionality = Optionality.Optional you MayPass.AllSeatsFirst},
              (clause [Effect.Create (created demon) {Create.quantity = Quantity.Literal 2}]) {Clause.condition = Just (Condition.All [least 1 (Quantity.InSlot fast), least 1 (Quantity.InSlot temple)])}
            ],
    after [slot "conjured"] "perpetually double the power and toughness of ~ and that card, then shuffle them into their owner's library" $
      let own measure held = Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot held (Quantity.Measure measure))
          doubled held = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Perpetual, ModifyTarget.modification = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (own Measure.Power held) (own Measure.Toughness held)), ModifyTarget.ref = ObjectRef.InSlot held, ModifyTarget.each = Nothing}
          both = [Target.becameSlot, slot "conjured"]
       in Instructed (fmap doubled both <> [Effect.ShuffleIntoLibrary ShuffleIntoLibrary.MkShuffleIntoLibrary {ShuffleIntoLibrary.library = Nothing, ShuffleIntoLibrary.ref = ObjectRef.AllOf (fmap ObjectRef.InSlot (Target.becameSlot :| [slot "conjured"])), ShuffleIntoLibrary.slot = Nothing}]),
    entry "conjure a card named Plains into your hand. if an opponent has three or more poison counters, you may seek a nonland card instead" $
      let poison = Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally PlayerRef.Candidate (Just PlayerCounterKind.Poison))
          corrupted = least 3 (Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.Opponent), Count.filter = Filter.And [], Count.aggregation = Aggregation.Greatest poison})
          sought = ObjectRef.RandomCard RandomCard.MkRandomCard {RandomCard.zone = HiddenZone.Library, RandomCard.player = you, RandomCard.filter = Filter.Not (Filter.HasCardType CardType.Land), RandomCard.count = Quantity.Literal 1}
          plains = ConjureCards.Reference FromReference.MkFromReference {FromReference.filter = Filter.HasName (CardName.MkCardName (Text.pack "Plains")), FromReference.amount = Nothing, FromReference.set = Nothing, FromReference.pool = Nothing}
       in Told
            [ (clause [moving Zone.Hand sought Nothing LibraryPlacement.defaultValue]) {Clause.condition = Just corrupted, Clause.optionality = Optionality.Optional you MayPass.AllSeatsFirst},
              (clause [Effect.Conjure Conjure.MkConjure {Conjure.quantity = Conjure.defaultQuantity, Conjure.cards = plains, Conjure.selection = Conjure.defaultSelection, Conjure.drafted = False, Conjure.destination = ConjureDestination.Hand, Conjure.slot = Nothing, Conjure.conjurer = you, Conjure.owner = Nothing, Conjure.also = []}]) {Clause.ifTaken = Just (IfTaken.NoneTaken (ClauseIndex.MkClauseIndex 0 :| []))}
            ],
    after [permanent] "that permanent's activated abilities can't be activated this turn" (Instructed [dormant]),
    entry "as ~ enters, you may reveal any number of other artifact cards from your hand. ~ enters with a +1/+1 counter on it for each card revealed this way" . replacing . entering Filter.IsSource $
      EntryRewrite.RevealAnyNumber RevealAnyNumber.MkRevealAnyNumber {RevealAnyNumber.filter = Filter.HasCardType CardType.Artifact, RevealAnyNumber.each = 1, RevealAnyNumber.coEntering = CoEntering.Revealable},
    entry "as ~ enters, choose a creature you control it could be attached to. if you do, it enters attached to that creature" . replacing . entering Filter.IsSource $
      EntryRewrite.EntersAttachedTo (Filter.And [Filter.HasCardType CardType.Creature, yours, Filter.CanHostSubject]),
    entry "as ~ enters, choose a basic land type. then you may pay 2 life. if you don't, it enters tapped" . replacing . entering Filter.IsSource $
      EntryRewrite.InOrder False (EntryRewrite.ChooseQuality PlayerRelation.You (ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.BasicLandType)) :| [EntryRewrite.OrTapped OrTapped.MkOrTapped {OrTapped.price = EntryPrice.PayLife 2, OrTapped.unless = Nothing, OrTapped.counters = Nothing}]),
    -- The controller picks the opponent, as they do for "an opponent's hand".
    entry "as ~ enters, note the most prevalent creature type in an opponent's library" . replacing . entering Filter.IsSource . EntryRewrite.RunEffects EntryRun.AsEnters $
      let opponent = slot "opponent"
          library = EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Library, EachCardInHiddenZone.scope = ZoneScope.InSlot opponent, EachCardInHiddenZone.filter = Nothing}
       in Seq.fromList
            [ Effect.ChoosePlayer ChoosePlayer.MkChoosePlayer {ChoosePlayer.scope = PlayerScope.Related PlayerRelation.Opponent, ChoosePlayer.who = Nothing, ChoosePlayer.slot = opponent, ChoosePlayer.excluding = Nothing, ChoosePlayer.attaching = Nothing, ChoosePlayer.linked = False, ChoosePlayer.secret = False, ChoosePlayer.chooser = you, ChoosePlayer.perspective = you},
              Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.EachCardInHiddenZone library, BindObjects.slot = slot "cards", BindObjects.act = Nothing},
              Effect.ChooseQuality ChooseQuality.MkChooseQuality {ChooseQuality.quality = ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.CreatureType), ChooseQuality.linked = True, ChooseQuality.secret = False, ChooseQuality.chooser = QualityChooser.Player you, ChooseQuality.among = Just (QualitiesHeld.MkQualitiesHeld (slot "cards") HeldShare.MostCommon)}
            ],
    -- One opponent's after another's, so that each library has its own (CR 607.2e).
    entry "as ~ enters, for each opponent, note the most prevalent creature type in their library" . replacing . entering Filter.IsSource . EntryRewrite.RunEffects EntryRun.AsEnters . Seq.singleton $
      let player = slot "player"
          library = EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Library, EachCardInHiddenZone.scope = ZoneScope.InSlot player, EachCardInHiddenZone.filter = Nothing}
       in loop
            (eachOf (PlayerRef.Relative PlayerRelation.Opponent))
            player
            True
            [ Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.EachCardInHiddenZone library, BindObjects.slot = slot "cards", BindObjects.act = Nothing},
              Effect.ChooseQuality ChooseQuality.MkChooseQuality {ChooseQuality.quality = ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.CreatureType) {SubtypeChoice.ordinal = ChoiceOrdinal.Latest}, ChooseQuality.linked = True, ChooseQuality.secret = False, ChooseQuality.chooser = QualityChooser.Player you, ChooseQuality.among = Just (QualitiesHeld.MkQualitiesHeld (slot "cards") HeldShare.MostCommon)}
            ],
    entry "of the noted type" (Described (Filter.HasChosenSubtype (ChoiceReading.At ChoiceOrdinal.First))),
    entry "its power is greater than 0" (Asked (least 1 (Quantity.Measure Measure.Power))),
    entry "note its power" (Instructed [Effect.BindAmount (BindAmount.MkBindAmount (Quantity.Measure Measure.Power) (slot "noted"))]),
    after [destroyed] "conjure a duplicate of each nontoken artifact destroyed this way into your hand" $
      Instructed [duplicating (those destroyed (Filter.Not Filter.IsToken)) (Quantity.Literal 1) (slot "duplicate") you],
    entry "as ~ enters, remove all counters from all permanents. ~ enters with a +1/+1 counter on it for each counter removed this way" . replacing . entering Filter.IsSource $
      EntryRewrite.ActOnPermanents ActOnPermanents.MkActOnPermanents {ActOnPermanents.filter = Filter.And [], ActOnPermanents.kind = Just CounterKind.PlusOnePlusOne, ActOnPermanents.each = Quantity.Literal 1, ActOnPermanents.act = EntryAct.RemoveCounters, ActOnPermanents.extent = EntryExtent.EveryMatching, ActOnPermanents.size = Nothing},
    entry "you may have ~ enter tapped. if you do, you get two rad counters" . replacing . entering Filter.IsSource $
      EntryRewrite.InOrder True (EntryRewrite.EntersTapState TapState.Tapped :| [EntryRewrite.RunEffects EntryRun.AsEnters (Seq.singleton (Effect.GainPlayerCounters PlayerCounters.MkPlayerCounters {PlayerCounters.player = you, PlayerCounters.kind = PlayerCounterKind.Rad, PlayerCounters.quantity = Quantity.Literal 2, PlayerCounters.also = []}))]),
    entry "you may have ~ enter as a copy of any artifact or creature on the battlefield, except it isn't legendary. if you do, it enters with additional counters on it equal to the same number and kinds of counters the copied permanent has on it" . replacing . entering Filter.IsSource . EntryRewrite.AsCopy $
      copying (Filter.Or (fmap Filter.HasCardType [CardType.Artifact, CardType.Creature])) [(excepting [CopyException.RemoveSupertypes (Set.singleton (Supertype.Listed ListedSupertype.Legendary))]) {CopyClause.copiedCounters = True}],
    -- CR 707.9f: as the copy would be.
    entry "you may have ~ enter as a copy of a permanent you control, except it's legendary and snow in addition to its other types and, if it's a creature, it enters with two additional +1/+1 counters on it and has changeling" . replacing . entering Filter.IsSource . EntryRewrite.AsCopy $
      let there = Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = Filter.And [Filter.IsSource, Filter.HasCardType CardType.Creature], Count.aggregation = Aggregation.Members}
       in copying yours [excepting [CopyException.AddSupertypes (Set.fromList [Supertype.Listed ListedSupertype.Legendary, Supertype.Listed ListedSupertype.Snow])], (excepting [CopyException.GainKeywords (Set.singleton Keyword.Changeling)]) {CopyClause.condition = Just (least 1 there), CopyClause.counters = Just (WithCounters.MkWithCounters (Map.singleton CounterKind.PlusOnePlusOne (Quantity.Literal 2)))}],
    entry "you may have ~ enter as a copy of any creature on the battlefield with mana value less than or equal to the amount of mana spent to cast ~, except it's a Bird in addition to its other types and it has flying" . replacing . entering Filter.IsSource . EntryRewrite.AsCopy $
      (copying (Filter.And [Filter.HasCardType CardType.Creature, Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost Operand.EnclosingAmount)]) [excepting [CopyException.AddSubtypes (Set.singleton (Subtype.Listed ListedSubtype.Bird)), CopyException.GainKeywords (Set.singleton Keyword.Flying)]]) {AsCopy.amount = Just (Quantity.ManaSpent ManaSpent.Total)},
    -- The other of the two is whoever is chosen but the source's controller.
    entry "if a source controlled by one of the chosen players would deal damage to the other chosen player or a permanent that player controls, that source deals double that damage to that player or permanent instead" . replacing $
      let either_ = ControllerRelation.NamedBySource SourcePlayer.Chosen
          theirs = Filter.HeldBy Holder.Controller either_
       in ReplacementEffect.DamageR
            DamageR.MkDamageR
              { DamageR.matching = DamagePattern.MkDamagePattern {DamagePattern.whichKind = Nothing, DamagePattern.whatSource = Filter.And [theirs, Filter.Not (Filter.HeldByRecipient Holder.Controller)], DamagePattern.whatRecipient = Just theirs, DamagePattern.whoRecipient = Just either_, DamagePattern.whichRecipient = Nothing, DamagePattern.whichSource = Nothing, DamagePattern.boundRecipient = Nothing, DamagePattern.whatAmount = Nothing},
                DamageR.rewrite = DamageRewrite.Scale (Scaling.Multiply 2),
                DamageR.riders = Seq.empty,
                DamageR.optional = False,
                DamageR.eachSource = False
              },
    entry "damage is dealt to one of the chosen players" (Happens (TriggerCondition.PlayerIsDealtDamage PlayerIsDealtDamage.MkPlayerIsDealtDamage {PlayerIsDealtDamage.dealt = DealtDamage.MkDealtDamage {DealtDamage.recipient = PlayerScope.NamedBySource SourcePlayer.Chosen, DealtDamage.kind = Nothing, DealtDamage.by = Nothing}, PlayerIsDealtDamage.orTheirPlaneswalkers = False, PlayerIsDealtDamage.batching = Batching.EachOccurrence, PlayerIsDealtDamage.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)})),
    entry "the other chosen player also loses that much life" (Instructed [Effect.LoseLife LifeLoss.MkLifeLoss {LifeLoss.player = PlayerRef.ChosenPlayerOfBound (slot "self") (PlayerChoice.OtherChosenPlayers (slot "thatPlayer")), LifeLoss.quantity = Quantity.InSlot (slot "thatMuch"), LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing}]),
    entry "if a creature would enter the battlefield under an opponent's control this turn, it enters under your control instead" $
      Instructed [arriving Duration.UntilEndOfTurn Uses.Unlimited (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)]) (EntryRewrite.UnderControlOf PlayerRelation.You)],
    entry "the next time one or more enchantment creatures you control enter this turn, each enters with two additional +1/+1 counters on it" $
      Instructed [arriving Duration.UntilEndOfTurn Uses.Once (Filter.And [Filter.HasCardType CardType.Enchantment, Filter.HasCardType CardType.Creature, yours]) (with [(CounterKind.PlusOnePlusOne, Quantity.Literal 2)])],
    entry "the next time one or more creatures or planeswalkers enter this turn, they enter as copies of the chosen creature" $
      Instructed [arriving Duration.UntilEndOfTurn Uses.Once (Filter.Or (fmap Filter.HasCardType [CardType.Creature, CardType.Planeswalker])) (EntryRewrite.AsCopy (copying (Filter.IsBound (slot "target")) []) {AsCopy.among = CopyDomain.InSlot (slot "target"), AsCopy.optional = False})],
    entry "that creature enters tapped and with a stun counter on it" $
      Instructed [arriving Duration.Indefinite Uses.Once (Filter.IsBound (slot "thatSpell")) (EntryRewrite.InOrder False (EntryRewrite.EntersTapState TapState.Tapped :| [with [(CounterKind.Stun, Quantity.Literal 1)]]))],
    -- Counted before the spell resolves (CR 608.2h).
    after [slot "sacrificed"] "~ enters with two +1/+1 counters on it for each creature sacrificed this way" (Instructed (stocked (Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal 2) (Quantity.Count (amongst_ (slot "sacrificed") Aggregation.Members))))))),
    after [slot "shown"] "~ enters with X +1/+1 counters on it, where X is the total mana value of all cards revealed this way" (Instructed (stocked (Quantity.Count (amongst_ (slot "shown") (Aggregation.Total (Quantity.Measure Measure.ManaValue)))))),
    entry "if ~ was kicked, it enters with flying and with X +1/+1 counters on it, where X is the discarded card's mana value" $
      let paid = Quantity.TimesPaid (KeywordDesignator.Printed (Just KeywordFamily.Kicker))
       in Replaces PrintedReplacement.MkPrintedReplacement {PrintedReplacement.condition = Just (least 1 paid), PrintedReplacement.effect = entering Filter.IsSource (EntryRewrite.EntersWith EntersWith.MkEntersWith {EntersWith.counters = Just (WithCounters.MkWithCounters (Map.singleton CounterKind.PlusOnePlusOne (Quantity.Count (amongst_ (slot "thatDiscardedCard") (Aggregation.Total (Quantity.Measure Measure.ManaValue)))))), EntersWith.keywords = Set.singleton Keyword.Flying, EntersWith.abilities = Seq.empty, EntersWith.creatureTypes = Set.empty}), PrintedReplacement.functionsFrom = Set.empty, PrintedReplacement.name = Nothing},
    -- The spell itself is one (CR 601.2i).
    entry "~ enters with a +1/+1 counter on it for each other spell cast this turn" . replacing . entering Filter.IsSource $
      with [(CounterKind.PlusOnePlusOne, Quantity.Count Count.MkCount {Count.scope = Scope.Type.InHistory (EventShape.SpellCast CastWindow.ThisTurn), Count.filter = Filter.Not Filter.BecameSource, Count.aggregation = Aggregation.Members})],
    entry "~ enters with a +1/+1 counter on it plus an additional +1/+1 counter on it for each other creature you control" . replacing . entering Filter.IsSource $
      with [(CounterKind.PlusOnePlusOne, Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal 1) (comrades []))))],
    entry "~ enters with a +1/+1 counter on it for each other red creature you control and a +1/+1 counter on it for each other green creature you control" . replacing . entering Filter.IsSource $
      with [(CounterKind.PlusOnePlusOne, Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (comrades [Filter.HasColor Color.Red]) (comrades [Filter.HasColor Color.Green]))))],
    entry "that player may put a land card from their hand onto the battlefield" $
      let owner = PlayerRef.HolderOfBound Holder.Owner Hop.Itself (slot "self")
       in Instructed [placing (ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = owner, ChosenCardInHand.filter = Filter.HasCardType CardType.Land, ChosenCardInHand.count = HowMany.UpTo (Just (Quantity.Literal 1)), ChosenCardInHand.onePer = Nothing}) Zone.Battlefield Nothing EntryRiders.defaultValue {EntryRiders.under = EntryController.Instructed owner}],
    after [slot "conjured"] "you may put one of them from your hand onto the battlefield" $
      Instructed [placing (ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = you, ChosenCardInHand.filter = Filter.IsBound (slot "conjured"), ChosenCardInHand.count = HowMany.UpTo (Just (Quantity.Literal 1)), ChosenCardInHand.onePer = Nothing}) Zone.Battlefield Nothing EntryRiders.defaultValue],
    entry "for each {W}{W} spent to cast ~, put a +1/+1 counter on each of them" $
      let pairs = Quantity.Arithmetic (Arithmetic.Quotient Quotient.MkQuotient {Quotient.rounding = Rounding.Down, Quotient.quantity = Quantity.ManaSpent (ManaSpent.OfType (ManaType.Colored Color.White) CostPortion.TotalCost ColorWording.Unwritten), Quotient.divisor = Quantity.Literal 2})
       in Instructed [tallying CounterKind.PlusOnePlusOne pairs (ObjectRef.InSlot (slot "target"))],
    entry "the total life lost by your opponents this turn" . Amount $
      Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.Opponent), Count.filter = Filter.And [], Count.aggregation = Aggregation.Total (Quantity.LifeChanged (LifeTally.MkLifeTally PlayerRef.Candidate LifeDirection.Lost WhichTurn.ThisTurn))},
    after [permanent] "destroy that artifact if it's on the battlefield" $
      Instructed [Effect.Destroy Destroy.MkDestroy {Destroy.ref = ObjectRef.InSlot permanent, Destroy.regenerability = Regenerability.Regenerable, Destroy.slot = Nothing, Destroy.buried = Nothing, Destroy.permanents = Nothing}],
    after [permanent] "if an ability of an artifact, creature, or planeswalker is countered this way, that permanent loses all abilities for as long as ~ remains on the battlefield" $
      let kinds = Filter.Or (fmap Filter.HasCardType [CardType.Artifact, CardType.Creature, CardType.Planeswalker])
          there = Condition.Compares (Compares.MkCompares (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) Filter.IsSource Aggregation.Members)) Comparison.Exactly (Quantity.Literal 1))
       in Instructed [Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.ForAsLongAs there WhileLimit.Unlimited, ModifyTarget.modification = Modification.LoseAllAbilities Nothing, ModifyTarget.ref = ObjectRef.EachMatching (Filter.And [Filter.IsBound permanent, kinds]), ModifyTarget.each = Nothing}],
    after [] "return it to the battlefield and it perpetually gets +1/+1" $
      Instructed
        [ placing (ObjectRef.InSlot Target.selfSlot) Zone.Battlefield (Just (slot "returned")) EntryRiders.defaultValue,
          Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Perpetual, ModifyTarget.modification = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Literal 1) (Quantity.Literal 1)), ModifyTarget.ref = ObjectRef.InSlot (slot "returned"), ModifyTarget.each = Nothing}
        ],
    after [destroyed] "a permanent you controlled or a token was destroyed this way" . Asked . Condition.Compares $
      Compares.MkCompares
        (Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound destroyed, Count.filter = Filter.Or [yours, Filter.IsToken], Count.aggregation = Aggregation.Members})
        Comparison.AtLeast
        (Quantity.Literal 1),
    after [exiled] "an opponent chooses a nonland card exiled this way. you may cast up to two spells from among the other cards exiled this way without paying their mana costs" $
      let nonland = Filter.Not (Filter.HasCardType CardType.Land)
          picks = ChosenPermanents.MkChosenPermanents {ChosenPermanents.filter = Filter.And [Filter.IsBound exiled, nonland], ChosenPermanents.chooser = PlayerRef.Relative PlayerRelation.Opponent, ChosenPermanents.count = HowMany.one, ChosenPermanents.total = Nothing, ChosenPermanents.zone = Zone.Exile, ChosenPermanents.ownZones = Set.empty, ChosenPermanents.selection = CardSelection.ByChoice, ChosenPermanents.differentIn = Set.empty}
       in Instructed
            [ Effect.ChoosePermanents ChoosePermanents.MkChoosePermanents {ChoosePermanents.permanents = picks, ChoosePermanents.slot = chosen, ChoosePermanents.pileChooser = Nothing, ChoosePermanents.rest = Nothing, ChoosePermanents.linked = False, ChoosePermanents.act = Nothing, ChoosePermanents.secret = False},
              Effect.OfferCast (freely (ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong exiled (Filter.Not (Filter.IsBound chosen)) False))) {OfferCast.repetition = CastRepetition.UpTo UpToCasts.MkUpToCasts {UpToCasts.casts = Quantity.Literal 2, UpToCasts.total = Nothing}}
            ],
    after [destroyed] "for each permanent destroyed this way, its controller reveals cards from the top of their library until an artifact or creature card is revealed and exiles that card. those players put the exiled cards onto the battlefield, then shuffle" $
      let victim = slot "victim"
          revealed = slot "revealed"
          sought = Filter.Or [Filter.HasCardType CardType.Artifact, Filter.HasCardType CardType.Creature]
          whose = PlayerRef.HolderOfBound Holder.Controller Hop.Itself victim
          exiledCards = slot "exiledCards"
          walked = ObjectRef.TopOfLibraryUntil TopOfLibraryUntil.MkTopOfLibraryUntil {TopOfLibraryUntil.player = whose, TopOfLibraryUntil.filter = sought, TopOfLibraryUntil.weight = Quantity.Literal 1, TopOfLibraryUntil.count = Quantity.Literal 1, TopOfLibraryUntil.cap = Nothing, TopOfLibraryUntil.deck = Nothing, TopOfLibraryUntil.end = LibraryPosition.Top}
       in Instructed
            [ loop
                (ObjectRef.InSlot destroyed)
                victim
                True
                [ Effect.Reveal Reveal.MkReveal {Reveal.ref = walked, Reveal.slot = Just revealed, Reveal.revealer = Nothing},
                  placing (ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong revealed sought False)) Zone.Exile (Just exiledCards) EntryRiders.defaultValue
                ],
              placing (ObjectRef.InSlot exiledCards) Zone.Battlefield Nothing EntryRiders.defaultValue {EntryRiders.under = EntryController.EachOwner},
              Effect.Shuffle (PlayerRef.HoldersOfBound Holder.Controller Hop.Itself (destroyed :| []))
            ],
    after [destroyed] "for each player who controlled a permanent destroyed this way, search your library for a basic land card or a Desert card. put those cards onto the battlefield tapped, then shuffle" $
      let held = Filter.HoldsBoundAtLeast HoldsBound.MkHoldsBound {HoldsBound.holder = Holder.Controller, HoldsBound.reading = BoundReading.AsBound, HoldsBound.atLeast = 1, HoldsBound.slot = destroyed, HoldsBound.filter = Filter.And []}
       in Instructed
            [ Effect.Search
                Search.MkSearch
                  { Search.searcher = you,
                    Search.owner = you,
                    Search.zones = Set.singleton Zone.Library,
                    Search.outsideTheGame = False,
                    Search.quantity = Just (Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.AnyPlayer), Count.filter = held, Count.aggregation = Aggregation.Members}),
                    Search.filter = Filter.Or [Filter.And [Filter.HasCardType CardType.Land, Filter.HasSupertype (Supertype.Listed ListedSupertype.Basic)], Filter.HasSubtype (Subtype.Listed ListedSubtype.Desert)],
                    Search.descriptions = Seq.empty,
                    Search.upTo = False,
                    Search.destination = SearchDestination.BattlefieldTapped,
                    Search.counters = Map.empty,
                    Search.under = Nothing,
                    Search.subject = Nothing,
                    Search.slot = Nothing,
                    Search.handSlot = Nothing,
                    Search.librarySlot = Nothing,
                    Search.differentIn = Set.empty,
                    Search.exactly = False,
                    Search.andOr = False,
                    Search.portion = Nothing,
                    Search.selection = CardSelection.ByChoice,
                    Search.total = Nothing,
                    Search.sharing = Nothing
                  }
            ],
    after [discarded] "each player who discarded a card with the greatest mana value among cards discarded this way loses life equal to that mana value" $
      let leaders = slot "leaders"
          greatest = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound discarded, Count.filter = Filter.And [], Count.aggregation = Aggregation.Greatest (Quantity.Measure Measure.ManaValue)}
       in Instructed
            [ Effect.BindLeaders BindLeaders.MkBindLeaders {BindLeaders.among = discarded, BindLeaders.measure = Measure.ManaValue, BindLeaders.slot = leaders},
              Effect.LoseLife LifeLoss.MkLifeLoss {LifeLoss.player = PlayerRef.EachInSlot leaders, LifeLoss.quantity = greatest, LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing}
            ],
    -- CR 303.4g: an Aura that could enchant nothing stays in exile.
    after [exiled] "starting with you, each player chooses one of the exiled cards and puts it onto the battlefield tapped under their control. repeat this process until all cards exiled this way have been chosen" $
      let picker = slot "picker"
          taken = slot "taken"
          away = Filter.IsInZone Zone.Exile
          one = ChosenCardFromAmong.MkChosenCardFromAmong {ChosenCardFromAmong.slot = exiled, ChosenCardFromAmong.filter = Filter.And [away, Filter.Or [Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura), Filter.CanEnterBattlefield]], ChosenCardFromAmong.count = HowMany.one, ChosenCardFromAmong.total = Nothing, ChosenCardFromAmong.onePer = Nothing, ChosenCardFromAmong.differentIn = Set.empty, ChosenCardFromAmong.chooser = PlayerRef.InSlot picker, ChosenCardFromAmong.pileChooser = Nothing, ChosenCardFromAmong.faceUpPile = False, ChosenCardFromAmong.selection = CardSelection.ByChoice, ChosenCardFromAmong.rest = False}
          turn =
            [ Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.ChosenCardFromAmong one, BindObjects.slot = taken, BindObjects.act = Nothing},
              placing (ObjectRef.InSlot taken) Zone.Battlefield Nothing EntryRiders.defaultValue {EntryRiders.tapped = TapState.Tapped, EntryRiders.under = EntryController.Instructed (PlayerRef.InSlot picker)}
            ]
          left = Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Exile (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = Filter.And [Filter.IsBound exiled, away, Filter.CanEnterBattlefield], Count.aggregation = Aggregation.Members}
          everyone = ObjectRef.Players PlayersWho.MkPlayersWho {PlayersWho.players = PlayerRef.Relative PlayerRelation.AnyPlayer, PlayersWho.who = Nothing, PlayersWho.whose = Nothing}
       in Instructed [Effect.RepeatIf RepeatIf.MkRepeatIf {RepeatIf.process = Seq.singleton (fromYou (loop everyone picker True turn)), RepeatIf.condition = least 1 left, RepeatIf.ifHolds = Seq.empty, RepeatIf.across = Set.empty}],
    -- CR 608.2c: once that spell was countered, which an "if" before it asks.
    entry "its controller may put a creature card from their hand onto the battlefield" $
      Instructed
        [ placing
            (ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = targetsController, ChosenCardInHand.filter = Filter.HasCardType CardType.Creature, ChosenCardInHand.count = HowMany.UpTo (Just (Quantity.Literal 1)), ChosenCardInHand.onePer = Nothing})
            Zone.Battlefield
            Nothing
            EntryRiders.defaultValue {EntryRiders.under = EntryController.EachOwner}
        ],
    entry "its controller can't cast spells this turn" $
      Instructed [Effect.AffectPlayers AffectPlayers.MkAffectPlayers {AffectPlayers.duration = Duration.UntilEndOfTurn, AffectPlayers.players = AffectedPlayers.Named targetsController, AffectPlayers.effect = PlayerEffect.CantCastSpells}],
    entry "its mana value is X" (Asked (ofTarget (Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.Exactly (Operand.AmountInSlot Target.xSlot))))),
    entry "that card's toughness is 1 or greater" (Asked (least 1 (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Target.becameSlot (Quantity.Measure Measure.Toughness))))),
    aiming [(slot "target", TargetSlot.required Pool.Players (Just (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent))))] "your library has more cards in it than target opponent's library" . Asked $
      let stock who = Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Library who)) (Filter.And []) Aggregation.Members)
       in Condition.Compares (Compares.MkCompares (stock you) Comparison.GreaterThan (stock (PlayerRef.InSlot (slot "target")))),
    entry "it has the same name as that card" (Asked (ofTarget (Filter.Shares Trait.Name (Anchor.Bound Nothing (slot "thatGraveyardedCard"))))),
    entry "it would destroy a land you control" (Asked (ofTarget (Filter.WouldDestroy (Filter.And [Filter.HasCardType CardType.Land, yours])))),
    entry "that spell targets a commander you control" (Asked (ofTarget (Filter.TargetsMatching (Filter.And [Filter.IsInZone Zone.Battlefield, Filter.IsCommander, yours])))),
    entry "you control more creatures than that spell's controller" . Asked . least 1 $
      Quantity.Count
        Count.MkCount
          { Count.scope = Scope.Type.OverPlayers targetsController,
            Count.filter = Filter.Not (Filter.Controls (ControlMargin.MoreThanYou 0) (Filter.HasCardType CardType.Creature)),
            Count.aggregation = Aggregation.Members
          },
    entry "one or more permanents were sacrificed to activate it" (Asked (least 1 (Quantity.WasBound (slot "thatSacrificedPermanent")))),
    -- CR 115.7d.
    entry "you may choose new targets for any number of other spells and/or abilities" $
      Instructed [Effect.ChooseNewTargets (ChooseNewTargets.MkChooseNewTargets (ObjectRef.EachOnStack (Filter.And [])) you)],
    entry "seven minus the number of those card types" $
      Amount (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal 7) (Quantity.Arithmetic (Arithmetic.Negate (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Graveyard you)) (Filter.And []) (Aggregation.Distinct DistinctOf.CardTypes)))))))),
    entry "when each opponent casts their first spell of the game, counter that spell unless that player pays {1}" $
      let opponent = slot "opponent"
          cast = TriggerCondition.SpellCast (SpellCast.matching (Filter.HeldByBound Holder.Controller opponent))
          price = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1]), Cost.components = []}
       in Instructed
            [ loop
                (ObjectRef.Players PlayersWho.MkPlayersWho {PlayersWho.players = PlayerRef.Relative PlayerRelation.Opponent, PlayersWho.who = Nothing, PlayersWho.whose = Nothing})
                opponent
                False
                [Reflexive.delay ((Onset.Immediately, Nothing), cast) Nothing (taxing (ObjectRef.InSlot Trigger.castSpell) (PlayerRef.InSlot Trigger.thatPlayer) price)]
            ],
    entry "If ~ is in your opening hand and you're not the starting player, you may begin the game with ~ on the battlefield with a luck counter on it. If you do, exile a card from your hand" $
      let lucky = EntryRiders.defaultValue {EntryRiders.counters = Map.singleton (EntryCounter.unconditional (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "luck")))) (Quantity.Literal 1)}
          card = ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = you, ChosenCardInHand.filter = Filter.And [], ChosenCardInHand.count = HowMany.one, ChosenCardInHand.onePer = Nothing}
       in Opens
            HandAction.MkHandAction
              { HandAction.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.IsStartingPlayer you) Comparison.Exactly (Quantity.Literal 0))),
                HandAction.effects = [placing (ObjectRef.InSlot Target.selfSlot) Zone.Battlefield Nothing lucky, placing card Zone.Exile Nothing EntryRiders.defaultValue]
              },
    entry "a Faerie is championed with ~" . Happens . TriggerCondition.CausedBy $
      CausedBy.MkCausedBy
        { CausedBy.controller = PlayerRelation.AnyPlayer,
          CausedBy.toController = False,
          CausedBy.sourceKeyword = Just KeywordFamily.Champion,
          CausedBy.sourceKind = Nothing,
          CausedBy.sourceFilter = Nothing,
          CausedBy.condition =
            TriggerCondition.Leaves
              LeavesTrigger.defaultValue
                { LeavesTrigger.permanent = LeavingPermanent.Matching (Filter.HasSubtype (Subtype.Listed ListedSubtype.Faerie)),
                  LeavesTrigger.destinations = Set.singleton (OwnedZone.MkOwnedZone Zone.Exile PlayerRelation.AnyPlayer)
                }
        },
    entry "an Employee enters under your control" . Happens . TriggerCondition.Enters . EntersTrigger.matching $
      Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Employee), yours],
    entry "an Assassin crewed it this turn" . Asked . least 1 $
      recorded EventShape.TappedToPay [Filter.HasSubtype (Subtype.Listed ListedSubtype.Assassin), Filter.TappedToPaySourceThisTurn (Just KeywordFamily.Crew) Nothing],
    entry "create a Treasure token for each opponent who had two or more lands enter the battlefield under their control this turn" $
      Instructed
        [ foreach
            False
            ( let arrived = EventShape.CardArrivedIn CardArrivedIn.MkCardArrivedIn {CardArrivedIn.to = Zone.Battlefield, CardArrivedIn.excluding = Set.empty, CardArrivedIn.turn = WhichTurn.ThisTurn}
                  landed = recorded arrived [Filter.HasCardType CardType.Land, Filter.HeldByRecipient Holder.Controller]
               in least 2 (Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverPlayers PlayerRef.Candidate, Count.filter = Filter.And [], Count.aggregation = Aggregation.Greatest landed})
            )
            (fmap (Effect.Create . created) (Foldable.toList (lookup (Text.pack "Treasure") Predefined.tokens)))
        ],
    -- CR 508.5.
    entry "defending player controls three or more creatures that share a creature type" . Asked . least 3 $
      Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = Filter.And [Filter.HasCardType CardType.Creature, Filter.ControlledByRole PlayerRole.Defending], Count.aggregation = Aggregation.MostSharing Trait.CreatureType},
    entry "each player other than its controller creates a token that's a copy of it" $
      let others = PlayersWho.MkPlayersWho {PlayersWho.players = PlayerRef.Relative PlayerRelation.AnyPlayer, PlayersWho.who = Just (Filter.Not (Filter.IsControllerOfBound (slot "target"))), PlayersWho.whose = Nothing}
       in Instructed [loop (ObjectRef.Players others) (slot "player") False [Effect.CreateCopy (copied (CopyOriginal.OfObject (ObjectRef.InSlot (slot "target"))) (PlayerRef.InSlot (slot "player")))]],
    entry "draw a card for each Locus and/or Sphere in your graveyard" $
      Instructed
        [ drawing you . Quantity.Count $
            (standing (Filter.Or (fmap Filter.HasSubtype [Subtype.Listed ListedSubtype.Locus, Subtype.Listed ListedSubtype.Sphere]))) {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Graveyard you)}
        ],
    entry "draw a card for each opponent who drew two or more cards this turn" $
      Instructed
        [ foreach
            True
            (least 2 (Quantity.Tallied (TurnTally.CardsDrawn WhichTurn.ThisTurn) PlayerRef.Candidate))
            [Effect.Draw Draw.MkDraw {Draw.player = you, Draw.quantity = Quantity.Literal 1, Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing, Draw.fromBottom = False}]
        ],
    entry "each opponent who lost life this turn sacrifices a creature with the greatest power among creatures they control" $
      Instructed
        [ Effect.PlayerSacrifices
            PlayerSacrifices.MkPlayerSacrifices
              { PlayerSacrifices.players = PlayerRef.Relative PlayerRelation.Opponent,
                PlayerSacrifices.who = Just Filter.LostLifeThisTurn,
                PlayerSacrifices.filter = Filter.And [Filter.HasCardType CardType.Creature, Filter.Measures (Measures.MkMeasures Measure.Power Comparison.AtLeast (Operand.OfEachOtherCandidate (OtherCandidates.MkOtherCandidates Measure.Power CandidateScope.SameController)))],
                PlayerSacrifices.also = [],
                PlayerSacrifices.quantity = Quantity.Literal 1,
                PlayerSacrifices.permanents = Nothing,
                PlayerSacrifices.buried = Nothing,
                PlayerSacrifices.selection = CardSelection.ByChoice
              }
        ],
    entry "destroy each permanent you don't control that has the same name as a permanent that dealt damage to you last turn" $
      let dealers = slot "dealers"
          toYou = SourceDealtDamage.MkSourceDealtDamage {SourceDealtDamage.kind = Nothing, SourceDealtDamage.recipients = Set.singleton (DamageRecipient.Player you)}
          alike = Filter.Shares Trait.Name (Anchor.AnyObject GroupQuantifier.AnyMember (AnchorPool.BoundAt dealers) SelfInclusion.IncludesCandidate (Filter.And []))
       in Instructed
            [ Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.DamageSources DamageSources.MkDamageSources {DamageSources.dealt = toYou, DamageSources.by = Filter.IsInZone Zone.Battlefield, DamageSources.turn = WhichTurn.LastTurn}, BindObjects.slot = dealers, BindObjects.act = Nothing},
              Effect.Destroy Destroy.MkDestroy {Destroy.ref = ObjectRef.EachMatching (Filter.And [Filter.Not yours, alike]), Destroy.regenerability = Regenerability.Regenerable, Destroy.slot = Nothing, Destroy.buried = Nothing, Destroy.permanents = Nothing}
            ],
    entry "each player who has cast a nonartifact spell this turn can't cast additional nonartifact spells" $
      let nonartifact = Filter.Not (Filter.HasCardType CardType.Artifact)
       in Governed
            PlayerStaticAbility.MkPlayerStaticAbility
              { PlayerStaticAbility.scope = PlayerScope.Related PlayerRelation.AnyPlayer,
                PlayerStaticAbility.condition = Just (least 1 (recorded (EventShape.SpellCast CastWindow.ThisTurn) [Filter.HeldByRecipient Holder.Controller, nonartifact])),
                PlayerStaticAbility.functionsFrom = Set.empty,
                PlayerStaticAbility.name = Nothing,
                PlayerStaticAbility.effect = PlayerEffect.CantCastMatching nonartifact Nothing
              },
    entry "it came under your control this turn" (Asked (least 1 (Quantity.ControlGained ControlWindow.ThisTurn you))),
    -- No CR rule defines card advantage (Parun.Engine.CardAdvantage).
    entry "a spell you control causes you to gain card advantage" . Happens . TriggerCondition.CausedBy $
      CausedBy.MkCausedBy
        { CausedBy.controller = PlayerRelation.You,
          CausedBy.toController = False,
          CausedBy.sourceKeyword = Nothing,
          CausedBy.sourceKind = Just StackObjectKind.Spell,
          CausedBy.sourceFilter = Nothing,
          CausedBy.condition = TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed {PlayerActed.action = PlayerAction.GainCardAdvantage, PlayerActed.player = PlayerRelation.You, PlayerActed.causedBy = ()}) TriggerFrequency.EveryTime ActedCards.Any)
        },
    entry "a land's ability causes you to add one or more mana of the chosen color" (Happens (TriggerCondition.AbilityAddsMana AbilityAddsMana.MkAbilityAddsMana {AbilityAddsMana.player = PlayerRelation.You, AbilityAddsMana.source = Filter.HasCardType CardType.Land, AbilityAddsMana.mana = ManaSpecification.ChosenColor})),
    entry "choose a card name that hasn't been chosen from among Disenchant, Braingeyser, Terror, Shivan Dragon, Regrowth, and Black Lotus. create a copy of the card with the chosen name. you may cast the copy" $
      Instructed
        [ Effect.OfferNamedCopy
            OfferNamedCopy.MkOfferNamedCopy
              { OfferNamedCopy.names = NamedCopySource.Unchosen (fmap (CardName.MkCardName . Text.pack) ("Disenchant" :| ["Braingeyser", "Terror", "Shivan Dragon", "Regrowth", "Black Lotus"])),
                OfferNamedCopy.count = 1,
                OfferNamedCopy.offer = casting,
                OfferNamedCopy.payGate = Nothing,
                OfferNamedCopy.choice = CopyChoice.CastOne,
                OfferNamedCopy.optionality = CastObligation.Optional
              }
        ],
    -- CR 608.2d.
    entry "an opponent chooses up to two nonland permanents they control and returns them to their owner's hand" $
      let holder = slot "opponent"
          picks = ChosenPermanents.MkChosenPermanents {ChosenPermanents.filter = Filter.And [Filter.Not (Filter.HasCardType CardType.Land), Filter.HeldByBound Holder.Controller holder], ChosenPermanents.chooser = PlayerRef.InSlot holder, ChosenPermanents.count = HowMany.UpTo (Just (Quantity.Literal 2)), ChosenPermanents.total = Nothing, ChosenPermanents.zone = Zone.Battlefield, ChosenPermanents.ownZones = Set.empty, ChosenPermanents.selection = CardSelection.ByChoice, ChosenPermanents.differentIn = Set.empty}
       in Instructed
            [ Effect.ChoosePlayer ChoosePlayer.MkChoosePlayer {ChoosePlayer.scope = PlayerScope.Related PlayerRelation.Opponent, ChoosePlayer.who = Nothing, ChoosePlayer.slot = holder, ChoosePlayer.excluding = Nothing, ChoosePlayer.attaching = Nothing, ChoosePlayer.linked = False, ChoosePlayer.secret = False, ChoosePlayer.chooser = you, ChoosePlayer.perspective = you},
              Effect.ChoosePermanents ChoosePermanents.MkChoosePermanents {ChoosePermanents.permanents = picks, ChoosePermanents.slot = chosen, ChoosePermanents.pileChooser = Nothing, ChoosePermanents.rest = Nothing, ChoosePermanents.linked = False, ChoosePermanents.act = Nothing, ChoosePermanents.secret = False},
              moving Zone.Hand (ObjectRef.InSlot chosen) Nothing LibraryPlacement.defaultValue
            ],
    entry "a creature of your choice an opponent controls perpetually gets -1/-0" $
      let picks = ChosenPermanents.MkChosenPermanents {ChosenPermanents.filter = Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)], ChosenPermanents.chooser = you, ChosenPermanents.count = HowMany.one, ChosenPermanents.total = Nothing, ChosenPermanents.zone = Zone.Battlefield, ChosenPermanents.ownZones = Set.empty, ChosenPermanents.selection = CardSelection.ByChoice, ChosenPermanents.differentIn = Set.empty}
       in Instructed
            [ Effect.ChoosePermanents ChoosePermanents.MkChoosePermanents {ChoosePermanents.permanents = picks, ChoosePermanents.slot = chosen, ChoosePermanents.pileChooser = Nothing, ChoosePermanents.rest = Nothing, ChoosePermanents.linked = False, ChoosePermanents.act = Nothing, ChoosePermanents.secret = False},
              Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Perpetual, ModifyTarget.modification = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Literal (-1)) (Quantity.Literal 0)), ModifyTarget.ref = ObjectRef.InSlot chosen, ModifyTarget.each = Nothing}
            ],
    entry "as you cast spells from your hand this turn, they gain cascade" $
      Instructed
        [ Effect.AffectPlayers
            AffectPlayers.MkAffectPlayers
              { AffectPlayers.duration = Duration.UntilEndOfTurn,
                AffectPlayers.players = AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You),
                AffectPlayers.effect = PlayerEffect.SpellsYouCast (Filter.And [Filter.WasCastFrom (Just Zone.Hand), Filter.HeldBy Holder.CastFromPile (ControllerRelation.Related PlayerRelation.You)]) [Keyword.Cascade]
              }
        ],
    entry "counter all abilities your opponents control" $
      Instructed [Effect.Counter Counter.MkCounter {Counter.ref = ObjectRef.EachAbility (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)), Counter.slot = Nothing, Counter.sources = Nothing, Counter.instead = Nothing}],
    -- CR 702.122c.
    entry "crewed by ~ this turn" (Described (Filter.ActedOnThisTurn (ActedOn.MkActedOn PairedAction.Crew Actor.Source))),
    entry "distribute X +1/+1 counters among it and any number of commanders" $
      let grown = SlotName.MkSlotName (Text.pack "grown")
       in Instructed
            [ Effect.Divide
                Divide.MkDivide
                  { Divide.quantity = Quantity.InSlot Target.xSlot,
                    Divide.among = ObjectRef.EachMatching (Filter.Or [Filter.IsSource, Filter.IsCommander]),
                    Divide.chooser = you,
                    Divide.slot = grown,
                    Divide.fewest = Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) Filter.IsSource Aggregation.Members)
                  },
              Effect.PutCounters PutCounters.MkPutCounters {PutCounters.kind = CounterKind.PlusOnePlusOne, PutCounters.alternatives = [], PutCounters.quantity = Quantity.Share grown, PutCounters.ref = ObjectRef.InSlot grown, PutCounters.totalAtMost = Nothing, PutCounters.slot = Nothing, PutCounters.putter = Nothing, PutCounters.also = []}
            ],
    -- CR 903.4: from each color while that identity lacks it.
    entry "protection from each color that's not in your commander's color identity" $
      Gained (fmap (\color -> (Condition.Compares (Compares.MkCompares (Quantity.CommanderColors (CommanderColors.MkCommanderColors you (Set.singleton color))) Comparison.Exactly (Quantity.Literal 0)), Keyword.Protection (Protection.MkProtection (Filter.Unwritten (Filter.HasColor color)) Nothing))) Color.five),
    -- Of each, where there are two (CR 903.3).
    entry "then, it deals damage to defending player equal to the number of cards in their hand and you gain 1 life for each card in your hand" $
      let held who = Quantity.Count (standing (Filter.And [])) {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Hand who)}
       in Instructed
            [ dealing (ObjectRef.InSlot Trigger.thatPlayer) (held (PlayerRef.InSlot Trigger.thatPlayer)),
              Effect.GainLife (PlayerQuantity.MkPlayerQuantity you (held you))
            ],
    entry "it deals damage equal to your commander's mana value to each noncommander creature your opponents control" $
      let commander = SlotName.MkSlotName (Text.pack "commander")
       in Instructed
            [ Effect.ForEach
                ForEach.MkForEach
                  { ForEach.ref = ObjectRef.EachCard commanders,
                    ForEach.members = LoopMembers.One,
                    ForEach.slot = commander,
                    ForEach.body = Seq.singleton (Effect.DealDamage DealDamage.MkDealDamage {DealDamage.parts = Seq.singleton (DamagePart.MkDamagePart (ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent), Filter.Not Filter.IsCommander])) (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot commander (Quantity.Measure Measure.ManaValue)))), DealDamage.dealer = Nothing, DealDamage.dealers = Nothing, DealDamage.excess = Nothing, DealDamage.tally = Nothing, DealDamage.damaged = Nothing, DealDamage.excessTally = Nothing, DealDamage.unpreventable = False, DealDamage.psychic = False}),
                    ForEach.individually = False,
                    ForEach.payGate = Nothing,
                    ForEach.outcomes = Map.empty,
                    ForEach.order = LoopOrder.Apnap
                  }
            ],
    entry "put all commanders you own from the command zone and from your graveyard into your hand" (Instructed [Effect.MoveToZone MoveToZone.MkMoveToZone {MoveToZone.ref = ObjectRef.EachCard (Filter.And [Filter.IsCommander, owned, Filter.Or (fmap Filter.IsInZone [Zone.Command, Zone.Graveyard])]), MoveToZone.zone = Zone.Hand, MoveToZone.riders = EntryRiders.defaultValue, MoveToZone.slot = Nothing, MoveToZone.origin = Nothing, MoveToZone.placement = LibraryPlacement.defaultValue, MoveToZone.duration = Nothing, MoveToZone.piling = Piling.Unpiled}]),
    entry "the mana value of a commander you own on the battlefield or in the command zone" (Amount (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot chosenCommander (Quantity.Measure Measure.ManaValue)))),
    -- CR 608.2i.
    entry "dealt damage this turn by a Spider you controlled" (Described (Past.damaged Nothing (Just (Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Spider), Filter.IsInZone Zone.Battlefield, yours])) False)),
    entry "for each opponent, choose a creature with the greatest power among creatures that player controls. destroy those creatures" $
      Instructed
        [ Effect.ForEach
            ForEach.MkForEach
              { ForEach.ref = ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.Opponent) Nothing Nothing),
                ForEach.members = LoopMembers.Every,
                ForEach.slot = slot "player",
                ForEach.body =
                  Seq.singleton $
                    Effect.ChoosePermanents
                      ChoosePermanents.MkChoosePermanents
                        { ChoosePermanents.permanents =
                            anyOne $
                              Filter.And
                                [ Filter.HasCardType CardType.Creature,
                                  Filter.HeldByBound Holder.Controller (slot "player"),
                                  Filter.Measures (Measures.MkMeasures Measure.Power Comparison.AtLeast (Operand.OfEachOtherCandidate (OtherCandidates.MkOtherCandidates Measure.Power CandidateScope.SameController)))
                                ],
                          ChoosePermanents.slot = slot "chosen",
                          ChoosePermanents.pileChooser = Nothing,
                          ChoosePermanents.rest = Nothing,
                          ChoosePermanents.linked = False,
                          ChoosePermanents.act = Nothing,
                          ChoosePermanents.secret = False
                        },
                ForEach.individually = False,
                ForEach.payGate = Nothing,
                ForEach.outcomes = Map.empty,
                ForEach.order = LoopOrder.Apnap
              },
          Effect.Destroy Destroy.MkDestroy {Destroy.ref = ObjectRef.InSlot (slot "chosen"), Destroy.regenerability = Regenerability.Regenerable, Destroy.slot = Nothing, Destroy.buried = Nothing, Destroy.permanents = Nothing}
        ],
    entry "from the Lorwyn Eclipsed expansion" (FromSet (Text.pack "ECL")),
    entry "it and other creatures you control that share a creature type with it each get +2/+0 and gain undying until end of turn" $
      let kin = Filter.Or [Filter.IsSource, Filter.And [Filter.HasCardType CardType.Creature, yours, Filter.Shares Trait.CreatureType (Anchor.Bound Nothing Target.selfSlot)]]
          modify m = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = m, ModifyTarget.ref = ObjectRef.EachMatching kin, ModifyTarget.each = Nothing}
       in Instructed [modify (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Literal 2) (Quantity.Literal 0))), modify (Modification.GainKeyword Keyword.Undying)],
    entry "it was the second spell you cast this turn" . Asked . Condition.Compares $
      Compares.MkCompares
        (Quantity.WasCastFrom CastFrom.MkCastFrom {CastFrom.caster = you, CastFrom.from = Nothing, CastFrom.ordinal = Just 2})
        Comparison.AtLeast
        (Quantity.Literal 1),
    entry "one of their opponents was dealt damage this turn" . Asked . least 1 $
      Quantity.PlayersDealtDamage
        DamageTally.MkDamageTally
          { DamageTally.dealt = DealtDamage.MkDealtDamage {DealtDamage.recipient = PlayerRef.RelativeToBound PlayerRelation.Opponent Trigger.thatPlayer, DealtDamage.kind = Nothing, DealtDamage.by = Nothing},
            DamageTally.turn = WhichTurn.ThisTurn
          },
    entry "you cycle ~ or cycle another card while ~ is on the battlefield" . Happens $
      let cycled subject = TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger subject DiscardWay.Cycled Batching.EachOccurrence TriggerFrequency.EveryTime)
       in TriggerCondition.AnyOf (fmap cycled [DiscardSubject.Self, DiscardSubject.Discarder (PlayerActsOn.MkPlayerActsOn PlayerRelation.You (Filter.Not Filter.IsSource))]),
    -- CR 608.2i.
    entry "whenever a creature dealt damage by that creature dies this turn, its controller loses 2 life" $
      let dies = TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching (Filter.HasCardType CardType.Creature)))
          harmed = Filter.DealtDamageTo DealtDamageTo.MkDealtDamageTo {DealtDamageTo.party = DamagedParty.InSlot Trigger.departedPermanent, DealtDamageTo.kind = Nothing, DealtDamageTo.window = Lookback.ThisTurn, DealtDamageTo.dealer = Actor.Candidate}
          loss = LifeLoss.MkLifeLoss {LifeLoss.player = PlayerRef.HolderOfBound Holder.Controller Hop.Itself Trigger.departedPermanent, LifeLoss.quantity = Quantity.Literal 2, LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing}
       in Instructed [Reflexive.delay ((Onset.Immediately, Just Duration.UntilEndOfTurn), dies) (Just (ofTarget harmed)) (Reflexive.taking [Effect.LoseLife loss])],
    entry "have the value of X become 5" $
      Instructed (fmap (\held -> Effect.SetX SetX.MkSetX {SetX.ref = ObjectRef.InSlot held, SetX.value = NewX.Becomes (Quantity.Literal 5)}) [Trigger.castSpell, Trigger.thatAbility]),
    -- CR 608.2h.
    entry "destroy enchanted land and ~ deals 2 damage to that land's controller" $
      let host = slot "host"
          whose = PlayersWho.MkPlayersWho {PlayersWho.players = PlayerRef.HolderOfBound Holder.Controller Hop.Itself host, PlayersWho.who = Nothing, PlayersWho.whose = Nothing}
       in Instructed
            [ Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.HostOfBound (HostOfBound.MkHostOfBound Target.selfSlot Nothing False), BindObjects.slot = host, BindObjects.act = Nothing},
              Effect.Destroy Destroy.MkDestroy {Destroy.ref = ObjectRef.InSlot host, Destroy.regenerability = Regenerability.Regenerable, Destroy.slot = Nothing, Destroy.buried = Nothing, Destroy.permanents = Nothing},
              Effect.DealDamage DealDamage.MkDealDamage {DealDamage.parts = Seq.singleton (DamagePart.MkDamagePart (ObjectRef.Players whose) (Quantity.Literal 2)), DealDamage.dealer = Nothing, DealDamage.dealers = Nothing, DealDamage.excess = Nothing, DealDamage.tally = Nothing, DealDamage.damaged = Nothing, DealDamage.excessTally = Nothing, DealDamage.unpreventable = False, DealDamage.psychic = False}
            ],
    entry "a land you control enters from anywhere other than your hand" . Happens . TriggerCondition.Enters . EntersTrigger.matching $
      Filter.And
        [ Filter.HasCardType CardType.Land,
          yours,
          Filter.Not (Filter.And [Filter.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.from = Set.singleton Zone.Hand, EnteredZone.to = Zone.Battlefield, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False}, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)])
        ],
    entry "each opponent attacking that player untaps all nonland permanents they control" $
      let player = slot "player"
          attackers = PlayerRef.Attacking (AttackingPlayers.MkAttackingPlayers PlayerRelation.Opponent Trigger.thatPlayer)
          theirs = Filter.And [Filter.Not (Filter.HasCardType CardType.Land), Filter.HeldByBound Holder.Controller player]
       in Instructed [loop (ObjectRef.Players PlayersWho.MkPlayersWho {PlayersWho.players = attackers, PlayersWho.who = Nothing, PlayersWho.whose = Nothing}) player False [Effect.Untap (Untap.plain (ObjectRef.EachMatching theirs)) {Untap.untapper = Just (PlayerRef.InSlot player)}]],
    entry "enchanted permanent is a creature with the greatest power among creatures on the battlefield" . Asked $
      let creature = Filter.HasCardType CardType.Creature
          counting f aggregation = Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) f aggregation)
          host = Filter.And [creature, Filter.IsHostOfSource]
          power = Quantity.Measure Measure.Power
       in Condition.All [least 1 (counting host Aggregation.Members), Condition.Compares (Compares.MkCompares (counting host (Aggregation.Total power)) Comparison.AtLeast (counting creature (Aggregation.Greatest power)))],
    -- CR 605.1a, CR 606.2.
    entry "if you would empower Jace, you may instead put that many loyalty counters on a Jace you control" . replacing $
      ReplacementEffect.InstructionR
        InstructionR.MkInstructionR
          { InstructionR.instruction = PlayerInstruction.EmpowerJace,
            InstructionR.whose = ControllerRelation.Related PlayerRelation.You,
            InstructionR.spellFilter = Nothing,
            InstructionR.rewrite = InstructionRewrite.PutCountersInstead CountersInstead.MkCountersInstead {CountersInstead.kind = CounterKind.Loyalty, CountersInstead.filter = Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Jace), yours]}
          },
    entry "loyalty abilities of ~ cost an additional [+1] to activate" . Governed . forbidding PlayerRelation.AnyPlayer $
      PlayerEffect.ModifyCost
        CostModifier.MkCostModifier
          { CostModifier.subject = CostSubject.Activations ActivationCriteria.MkActivationCriteria {ActivationCriteria.grantedBy = Nothing, ActivationCriteria.whichKind = Nothing, ActivationCriteria.whichLoyalty = Just LoyaltyKind.LoyaltyAbility, ActivationCriteria.whichAbility = Nothing, ActivationCriteria.whichCost = ProhibitedCost.EveryCost, ActivationCriteria.thisAbility = False},
            CostModifier.matching = Filter.IsSource,
            CostModifier.whichTargets = Nothing,
            CostModifier.leastTargets = 1,
            CostModifier.perTarget = Nothing,
            CostModifier.perEach = Nothing,
            CostModifier.countedAgainst = CountedAgainst.ChangeSource,
            CostModifier.onlyNth = Nothing,
            CostModifier.change = CostChange.Add CostAddition.MkCostAddition {CostAddition.components = [CostComponent.AddLoyaltyToThis 1], CostAddition.scale = CostScale.Once, CostAddition.optional = Nothing, CostAddition.entersWith = Nothing, CostAddition.arms = Nothing}
          },
    -- The card that was sacrificed or discarded, wherever that put it (CR 400.7).
    entry "exile it. it perpetually gains prismatic. you may cast it until the end of your next turn" $
      Instructed
        [ placing (ObjectRef.InSlot Target.becameSlot) Zone.Exile (Just exiled) EntryRiders.defaultValue,
          perpetually prismatic (ObjectRef.InSlot exiled),
          Effect.GrantPlayFromExile (granting (ObjectRef.InSlot exiled)) {GrantPlayFromExile.duration = Duration.UntilEndOfYourNextTurn, GrantPlayFromExile.verb = PermissionVerb.Cast}
        ],
    -- X is the same number both times (CR 608.2h).
    entry "conjure X cards named ~ into your library, where X is your devotion to green, then shuffle. then if there are more cards in your library than your starting deck, creatures you control get +X/+X and gain haste until end of turn" $
      let number = slot "devotion"
          x = Quantity.InSlot number
          creatures = ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, yours])
          briefly m = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = m, ModifyTarget.ref = creatures, ModifyTarget.each = Nothing}
          library = Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Library you), Count.filter = Filter.And [], Count.aggregation = Aggregation.Members}
          several e = case e of
            Effect.Conjure c -> Effect.Conjure c {Conjure.quantity = x}
            _ -> e
       in Told
            [ clause
                [ Effect.BindAmount (BindAmount.MkBindAmount (Quantity.Devotion (Devotion.MkDevotion you (DevotionColors.Listed (Set.singleton Color.Green)))) number),
                  several (conjuring (anyNamed ["Nylea's Oracle"]) Nothing (ConjureDestination.Library Nothing) Nothing),
                  Effect.Shuffle you
                ],
              (clause [briefly (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness x x)), briefly (Modification.GainKeyword Keyword.Haste)]) {Clause.condition = Just (Condition.Compares (Compares.MkCompares library Comparison.GreaterThan (Quantity.StartingDeckSize you)))}
            ],
    -- "Those tokens", Cadets.
    entry "for every 3 life you gained this game, create an additional one of those tokens" $
      let gained = Quantity.LifeChanged LifeTally.MkLifeTally {LifeTally.player = you, LifeTally.direction = LifeDirection.Gained, LifeTally.turn = WhichTurn.ThisGame}
          cadet = (Predefined.face CardType.Creature (Subtype.Listed ListedSubtype.Wizard) [] []) {Face.name = CardName.MkCardName (Text.pack "Cadet"), Face.typeLine = TypeLine.MkTypeLine {TypeLine.supertypes = Set.empty, TypeLine.types = Set.singleton CardType.Creature, TypeLine.subtypes = [Subtype.Listed ListedSubtype.Wizard, Subtype.Listed ListedSubtype.Soldier]}, Face.power = Just (Power.MkPower (Quantity.Literal 2)), Face.toughness = Just (Toughness.MkToughness (Quantity.Literal 2))}
          thirds = Quantity.Arithmetic (Arithmetic.Quotient (Quotient.MkQuotient Rounding.Down gained (Quantity.Literal 3)))
       in Instructed [Effect.Create (created (Predefined.card Layout.Normal (cadet :| []))) {Create.quantity = thirds}],
    entry "enchanted player can't activate abilities that aren't mana abilities or loyalty abilities" $
      Governed
        PlayerStaticAbility.MkPlayerStaticAbility
          { PlayerStaticAbility.scope = PlayerScope.NamedBySource SourcePlayer.Enchanted,
            PlayerStaticAbility.condition = Nothing,
            PlayerStaticAbility.functionsFrom = Set.empty,
            PlayerStaticAbility.name = Nothing,
            PlayerStaticAbility.effect = PlayerEffect.CantActivateAbilities (Filter.And []) ActivationCriteria.MkActivationCriteria {ActivationCriteria.grantedBy = Nothing, ActivationCriteria.whichKind = Just AbilityKind.NonManaAbility, ActivationCriteria.whichLoyalty = Just LoyaltyKind.NonLoyaltyAbility, ActivationCriteria.whichAbility = Nothing, ActivationCriteria.whichCost = ProhibitedCost.EveryCost, ActivationCriteria.thisAbility = False}
          },
    entry "prevent all combat damage that would be dealt this turn except combat damage that would be dealt by enchanted creatures and enchantment creatures" $
      let creature = Filter.HasCardType CardType.Creature
          spared = Filter.Or [Filter.And [Filter.HasAttached (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)), creature], Filter.And [Filter.HasCardType CardType.Enchantment, creature]]
       in Instructed
            [ Effect.Replace
                Replace.MkReplace
                  { Replace.duration = Duration.UntilEndOfTurn,
                    Replace.uses = Uses.Unlimited,
                    Replace.origin = ReplacementOrigin.Other,
                    Replace.condition = Nothing,
                    Replace.effect =
                      ReplacementEffect.DamageR
                        DamageR.MkDamageR
                          { DamageR.matching = DamagePattern.MkDamagePattern (Just DamageKind.Combat) (Filter.Not spared) Nothing Nothing Nothing Nothing Nothing Nothing,
                            DamageR.rewrite = DamageRewrite.PreventAll,
                            DamageR.riders = Seq.empty,
                            DamageR.optional = False,
                            DamageR.eachSource = False
                          }
                  }
            ],
    -- docs/decisions/whether-an-aura-whose-host-left-first-still-reads-that-hosts-controller.md
    entry "~ deals 2 damage to enchanted artifact's controller" $
      let host = slot "host"
          whose = PlayersWho.MkPlayersWho {PlayersWho.players = PlayerRef.HolderOfBound Holder.Controller Hop.Itself host, PlayersWho.who = Nothing, PlayersWho.whose = Nothing}
       in Instructed
            [ Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.HostOfBound (HostOfBound.MkHostOfBound Target.selfSlot Nothing False), BindObjects.slot = host, BindObjects.act = Nothing},
              Effect.DealDamage DealDamage.MkDealDamage {DealDamage.parts = Seq.singleton (DamagePart.MkDamagePart (ObjectRef.Players whose) (Quantity.Literal 2)), DealDamage.dealer = Nothing, DealDamage.dealers = Nothing, DealDamage.excess = Nothing, DealDamage.tally = Nothing, DealDamage.damaged = Nothing, DealDamage.excessTally = Nothing, DealDamage.unpreventable = False, DealDamage.psychic = False}
            ],
    -- CR 608.2i.
    entry "the number of cards put into their graveyard from anywhere this turn" . Amount $
      recorded
        (EventShape.CardArrivedIn CardArrivedIn.MkCardArrivedIn {CardArrivedIn.to = Zone.Graveyard, CardArrivedIn.excluding = Set.empty, CardArrivedIn.turn = WhichTurn.ThisTurn})
        [Filter.IsCard, Filter.HeldBy Holder.Owner (ControllerRelation.NamedBySource SourcePlayer.Enchanted)],
    entry "+1/+1 for each creature you control and +1/+1 for each Aura you control" $
      let counting f = Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.And [f, yours]) Aggregation.Members)
          both_ = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (counting (Filter.HasCardType CardType.Creature)) (counting (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)))))
       in Resized (ModifyPowerToughness.MkModifyPowerToughness both_ both_),
    entry "untap the creature" (Instructed [Effect.Untap (Untap.plain (ObjectRef.InSlot Target.hostSlot))]),
    entry "it's the first time that creature has become tapped this turn" . Asked . Condition.Compares $
      Compares.MkCompares
        (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Trigger.tappedPermanent (Quantity.TimesHappened (TimesHappened.MkTimesHappened Happening.BecameTapped WhichTurn.ThisTurn))))
        Comparison.Exactly
        (Quantity.Literal 1),
    entry "of the other type" . Described $
      Filter.Or (fmap (\kind -> Filter.And [Filter.HasCardType kind, Filter.Not (Filter.Shares (Trait.CardType (Just (Set.singleton kind))) (Anchor.Bound Nothing (slot "thatSpell")))]) [CardType.Instant, CardType.Sorcery]),
    entry "one or more other cards are put into exile from anywhere" . Happens $
      TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Exile) {PutIntoZoneTrigger.card = ActingPermanent.Matching (Filter.And [Filter.IsCard, Filter.Not Filter.IsSource]), PutIntoZoneTrigger.batching = Batching.OneOrMore},
    entry "put a 0/1 colorless Egg artifact creature token onto the battlefield" $
      let egg = Predefined.face CardType.Artifact (Subtype.Listed ListedSubtype.Egg) [] []
          line = (Face.typeLine egg) {TypeLine.types = Set.fromList [CardType.Artifact, CardType.Creature]}
          sized = egg {Face.typeLine = line, Face.power = Just (Power.MkPower (Quantity.Literal 0)), Face.toughness = Just (Toughness.MkToughness (Quantity.Literal 1))}
       in Instructed [Effect.Create (created (Predefined.card Layout.Normal (sized :| [])))],
    -- Three modes of Tarkir Charm, each the card it names.
    entry "bathe in Dragonfire" $
      Titled Mode.MkMode {Mode.clauses = Seq.singleton (clause [dealing (ObjectRef.InSlot (slot "target")) (Quantity.Literal 4)]), Mode.targetSlots = Map.singleton (slot "target") (TargetSlot.required Pool.Creatures Nothing)},
    entry "hordeling Outburst" $
      let goblin = Predefined.face CardType.Creature (Subtype.Listed ListedSubtype.Goblin) [] []
          sized = goblin {Face.colorIndicator = Set.singleton Color.Red, Face.power = Just (Power.MkPower (Quantity.Literal 1)), Face.toughness = Just (Toughness.MkToughness (Quantity.Literal 1))}
       in Titled Mode.MkMode {Mode.clauses = Seq.singleton (clause [Effect.Create (created (Predefined.card Layout.Normal (sized :| []))) {Create.quantity = Quantity.Literal 3}]), Mode.targetSlots = Map.empty},
    entry "sarkhan's Triumph" $
      Titled Mode.MkMode {Mode.clauses = Seq.singleton (clause [Effect.Search searching {Search.filter = Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Dragon), Filter.HasCardType CardType.Creature], Search.destination = SearchDestination.RevealThenHand}]), Mode.targetSlots = Map.empty},
    entry "put any of those cards you didn't play into your graveyard" $
      Instructed [moving Zone.Graveyard (ObjectRef.InSlot (slot "exiled")) (Just Zone.Exile) LibraryPlacement.defaultValue],
    entry "put the exiled instant and sorcery cards that weren't cast this way into your hand and the rest on the bottom of your library in a random order" $
      Instructed
        [ moving Zone.Hand (ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong (slot "exiled") (Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery]) False)) Nothing LibraryPlacement.defaultValue,
          moving Zone.Library (ObjectRef.InSlot (slot "exiled")) Nothing (LibraryPlacement.RandomOrder LibraryPosition.Bottom)
        ],
    entry "put four time counters on each of those cards that has suspend" $
      Instructed [Effect.PutCounters PutCounters.MkPutCounters {PutCounters.kind = CounterKind.Time, PutCounters.alternatives = [], PutCounters.quantity = Quantity.Literal 4, PutCounters.ref = ObjectRef.EachCardFromAmong EachCardFromAmong.MkEachCardFromAmong {EachCardFromAmong.slot = SlotName.MkSlotName (Text.pack "exiled"), EachCardFromAmong.filter = Filter.HasKeywordFamily KeywordFamily.Suspend, EachCardFromAmong.first = False}, PutCounters.totalAtMost = Nothing, PutCounters.slot = Nothing, PutCounters.putter = Nothing, PutCounters.also = []}],
    -- CR 118.9.
    entry "rather than pay the mana cost for a spell, its controller may discard a card that shares a color with that spell" $
      Governed
        PlayerStaticAbility.MkPlayerStaticAbility
          { PlayerStaticAbility.scope = PlayerScope.Related PlayerRelation.AnyPlayer,
            PlayerStaticAbility.condition = Nothing,
            PlayerStaticAbility.functionsFrom = Set.empty,
            PlayerStaticAbility.name = Nothing,
            PlayerStaticAbility.effect =
              PlayerEffect.PayRatherThanManaCost
                FreeCast.MkFreeCast
                  { FreeCast.spells = Filter.And [],
                    FreeCast.price = PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost []),
                    FreeCast.instead = [CostComponent.DiscardCards DiscardCards.MkDiscardCards {DiscardCards.count = ObjectCount.Exactly (CostAmount.Fixed 1), DiscardCards.whichCards = Filter.Shares Trait.Color Anchor.Source, DiscardCards.selection = CardSelection.ByChoice, DiscardCards.sharing = Nothing, DiscardCards.differentIn = Set.empty}],
                    FreeCast.amount = Nothing,
                    FreeCast.from = Nothing,
                    FreeCast.onlyNth = Nothing,
                    FreeCast.limit = PermissionLimit.Unlimited,
                    FreeCast.asThoughFlash = False
                  }
          },
    entry "that blocked or was blocked this turn" . Described $
      Filter.Or
        [ Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.Blocked (Just (Filter.And []))),
          Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.BlockedBy Nothing)
        ],
    after [slot "sought"] "exile that card face down" $
      Instructed [placing (ObjectRef.InSlot (slot "sought")) Zone.Exile Nothing EntryRiders.defaultValue {EntryRiders.exiledFaceDown = True}],
    entry "put all cards you own exiled with it into your hand. at the beginning of the end step of your next turn, discard those cards" $
      let yourEnd = TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Ending EndingStep.EndStep) Nothing (TurnScope.PlayersTurn you))
          discards = Effect.Discard (Discard.These TheseDiscard.MkTheseDiscard {TheseDiscard.cards = ObjectRef.InSlot (slot "handed"), TheseDiscard.discarded = Nothing})
       in Instructed
            [ placing (exiledWith (Just owned)) Zone.Hand (Just (slot "handed")) EntryRiders.defaultValue,
              Reflexive.delay ((Onset.FromNextTurnOf (Just you), Nothing), yourEnd) Nothing (Reflexive.taking [discards])
            ],
    entry "they didn't reveal a card this way" (Asked (Condition.Compares (Compares.MkCompares (Quantity.BoundCount (slot "revealed")) Comparison.Exactly (Quantity.Literal 0)))),
    after [exiled] "that card is still exiled" (Asked (least 1 (Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Exile (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = Filter.IsBound exiled, Count.aggregation = Aggregation.Members}))),
    entry "that shares a card type with one of the discarded cards" . Described $
      Filter.Shares (Trait.CardType Nothing) (Anchor.AnyObject GroupQuantifier.AnyMember (AnchorPool.BoundAt Target.becameSlot) SelfInclusion.IncludesCandidate (Filter.And [])),
    entry "that didn't attack or enter this turn" . Described . Filter.Not $
      Filter.Or
        [ Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.Attacked Nothing Nothing Nothing),
          Filter.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.from = Set.empty, EnteredZone.to = Zone.Battlefield, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False}
        ],
    entry "the number of creatures that were exiled under your opponents' control this turn" . Amount $
      recorded
        (EventShape.MovedBetween MovedBetween.MkMovedBetween {MovedBetween.from = Zone.Battlefield, MovedBetween.to = Zone.Exile})
        [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)],
    entry "the number of your opponents who were dealt combat damage by ~ or a Dragon this turn" . Amount $
      Quantity.Count
        Count.MkCount
          { Count.scope = Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.Opponent),
            Count.filter = Filter.DealtDamageThisTurn (Just DamageKind.Combat) (Just (Filter.Or [Filter.IsSource, Filter.HasSubtype (Subtype.Listed ListedSubtype.Dragon)])) False 1 Lookback.ThisTurn,
            Count.aggregation = Aggregation.Members
          },
    entry "you cast a spell, if it's the second creature spell you cast this turn" . Happens . TriggerCondition.SpellCast $
      (SpellCast.matching (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])) {SpellCast.ordinal = Just 2},
    -- CR 105.2, CR 202.3.
    entry "that shares a color or mana value with the exiled card" . Described . Filter.Or $
      fmap (\trait -> Filter.Shares trait (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.ExiledCards SelfInclusion.IncludesCandidate (Filter.IsExiledWithSource ExiledPile.OwnAbilities))) [Trait.Color, Trait.ManaValue],
    after [slot "thatTappedPermanent"] "that shares a creature type with each creature tapped this way" . Described $
      Filter.Shares Trait.CreatureType (Anchor.AnyObject GroupQuantifier.EachMember (AnchorPool.BoundAt (slot "thatTappedPermanent")) SelfInclusion.IncludesCandidate (Filter.And [])),
    entry "that doesn't share a creature type with a creature you control or a creature card in your graveyard" . Described . Filter.Not . Filter.Or $
      fmap
        (\(pool, whose) -> Filter.Shares Trait.CreatureType (Anchor.AnyObject GroupQuantifier.AnyMember pool SelfInclusion.IncludesCandidate (Filter.And [Filter.HasCardType CardType.Creature, whose])))
        [(AnchorPool.Permanents, yours), (AnchorPool.GraveyardCards, owned)],
    -- CR 106.3.
    entry "that mana from a Treasure was spent to cast" (Described (Filter.TagWasSpent (ProductionTag.Subtype (Subtype.Listed ListedSubtype.Treasure)))),
    -- CR 500.9.
    entry "that player gets an additional upkeep step after this step" (Instructed [Effect.AddStep (Phase.Beginning BeginningStep.Upkeep)]),
    -- CR 903.3.
    entry "the greatest mana value of a commander they own on the battlefield or in the command zone" . Amount . Quantity.Count $
      Count.MkCount Scope.Type.Anywhere (Filter.And [Filter.IsCommander, Filter.HeldByRecipient Holder.Owner, Filter.Or [Filter.IsInZone Zone.Battlefield, Filter.IsInZone Zone.Command]]) (Aggregation.Greatest (Quantity.Measure Measure.ManaValue)),
    entry "that's an artifact or that has mana value 3 or less" (Described (Filter.Or [Filter.HasCardType CardType.Artifact, Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.Literal 3))])),
    entry "the number of turns you have begun" (Amount (Quantity.TurnsBegun TurnKind.AnyTurn TurnsSince.GameBegan you)),
    entry "the number of turns you've taken this game" (Amount (Quantity.TurnsBegun TurnKind.AnyTurn TurnsSince.GameBegan you)),
    entry "you have one or more emblems" . Asked . least 1 $
      Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Command (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = Filter.And [Filter.IsEmblem, yours], Count.aggregation = Aggregation.Members},
    entry "the power of the creature they exiled" . Amount . Quantity.Count $
      Count.MkCount (Scope.Type.OverBound BoundReading.AsBound (slot "chosen")) (Filter.HeldByRecipient Holder.Controller) (Aggregation.Total (Quantity.Measure Measure.Power)),
    entry "they each get +1/+1 until end of turn for each card in your hand" $
      let held = Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Hand you), Count.filter = Filter.And [], Count.aggregation = Aggregation.Members}
          wizards = ObjectRef.EachMatching (Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Wizard), yours])
       in Instructed [Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness held held), ModifyTarget.ref = wizards, ModifyTarget.each = Nothing}],
    entry "they may play those cards until the end of their next turn" $
      Instructed
        [let they = PlayerRef.HolderOfBound Holder.Controller Hop.Itself Target.becameSlot in playing (Duration.UntilEndOfNextTurnOf they) they (ObjectRef.InSlot (slot "exiled")) ManaSpending.AsProduced],
    entry "they attacked you and/or a planeswalker you control" . Asked . Condition.Compares $
      let attacked kind = Filter.DeclaredThisTurn AttackWindow.ThisCombat (DeclaredRole.Attacked (Just kind) (Just PlayerRelation.You) Nothing)
       in Compares.MkCompares
            (Quantity.Count (Count.MkCount (Scope.Type.OverPlayers (PlayerRef.InSlot Trigger.attackingPlayer)) (Filter.Or (fmap attacked [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker])) Aggregation.Members))
            Comparison.AtLeast
            (Quantity.Literal 1),
    -- CR 310.9e, with "each opponent" before it.
    entry "they exile the top card of their library face down" $
      Instructed [placing (top (PlayerRef.InSlot (slot "target")) (Quantity.Literal 1)) Zone.Exile Nothing EntryRiders.defaultValue {EntryRiders.exiledFaceDown = True}],
    entry "they protect" (Described (Filter.HeldBy Holder.Protector (ControllerRelation.Related PlayerRelation.Opponent))),
    entry "until end of turn, that creature's controller may play that card and they may spend mana as though it were mana of any color to cast that spell" $
      Instructed
        [playing Duration.UntilEndOfTurn (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (slot "thatDamager")) (ObjectRef.InSlot (slot "exiled")) (ManaSpending.AnyColor ManaFilter.Any)],
    -- CR 500.5.
    entry "until end of turn, you don't lose unspent red mana as steps and phases end" $
      Instructed
        [ Effect.AffectPlayers
            AffectPlayers.MkAffectPlayers
              { AffectPlayers.duration = Duration.UntilEndOfTurn,
                AffectPlayers.players = AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You),
                AffectPlayers.effect = PlayerEffect.DontLoseUnspentMana (ManaFilter.OfType (ManaType.Colored Color.Red)) Nothing
              }
        ],
    -- CR 202.3.
    entry "with equal or lesser mana value than that spell" (Described (Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.OfBound (BoundMeasure.MkBoundMeasure Trigger.castSpell Measure.ManaValue))))),
    -- CR 208.1, CR 202.3.
    entry "with power, toughness, or mana value 4" (Described (Filter.Or (fmap (\m -> Filter.Measures (Measures.MkMeasures m Comparison.Exactly (Operand.Literal 4))) [Measure.Power, Measure.Toughness, Measure.ManaValue]))),
    -- CR 606.2.
    entry "you've activated a loyalty ability this turn" . Asked . least 1 . Quantity.ActivationsThisTurn $
      ActivationsThisTurn.MkActivationsThisTurn
        { ActivationsThisTurn.activator = you,
          ActivationsThisTurn.source = Filter.And [],
          ActivationsThisTurn.criteria = ActivationCriteria.MkActivationCriteria {ActivationCriteria.grantedBy = Nothing, ActivationCriteria.whichKind = Nothing, ActivationCriteria.whichLoyalty = Just LoyaltyKind.LoyaltyAbility, ActivationCriteria.whichAbility = Nothing, ActivationCriteria.whichCost = ProhibitedCost.EveryCost, ActivationCriteria.thisAbility = False}
        },
    entry "you discard one or more cards at random, select one or more targets at random, choose one or more modes at random, flip one or more coins, or roll one or more dice" . Happens $
      TriggerCondition.AnyOf (fmap acts [PlayerAction.DiscardAtRandom, PlayerAction.SelectTargetAtRandom, PlayerAction.ChooseModeAtRandom, PlayerAction.FlipCoin, PlayerAction.RollDice]),
    entry "you and those players each draw a card, then discard a card at random" $
      let everyone = PlayerRef.Together (you :| [PlayerRef.EachInSlot (SlotName.MkSlotName (Text.pack "thoseAttackedPlayers"))])
       in Instructed
            [ Effect.Draw Draw.MkDraw {Draw.player = everyone, Draw.quantity = Quantity.Literal 1, Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing, Draw.fromBottom = False},
              Effect.Discard (Discard.These TheseDiscard.MkTheseDiscard {TheseDiscard.cards = ObjectRef.RandomCard RandomCard.MkRandomCard {RandomCard.zone = HiddenZone.Hand, RandomCard.player = everyone, RandomCard.filter = Filter.And [], RandomCard.count = Quantity.Literal 1}, TheseDiscard.discarded = Nothing})
            ],
    -- CR 701.54a.
    entry "you don't control a Ring-bearer" . Asked . Condition.Compares $
      Compares.MkCompares
        (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.And [Filter.IsRingBearer, yours]) Aggregation.Members))
        Comparison.Exactly
        (Quantity.Literal 0),
    entry "you may play a land from the top of your library or cast a spell with mana value less than or equal to the damage dealt from the top of your library without paying its mana cost" $
      Instructed
        [ Effect.OfferCast
            (offering (slot "looked"))
              { OfferCast.verb = PermissionVerb.Play,
                OfferCast.offer = casting {CastOffer.withoutPayingManaCost = True, CastOffer.restriction = Just (Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.AmountInSlot (slot "thatMuch"))))}
              }
        ],
    entry "you may play those cards until the end of your next turn. mana of any type can be spent to cast spells this way" $
      Instructed
        [playing Duration.UntilEndOfYourNextTurn you (ObjectRef.InSlot Target.becameSlot) ManaSpending.AnyType],
    -- CR 706.1a.
    entry "you roll a die's highest natural result" . Happens $
      TriggerCondition.PlayerRollsResult RollTrigger.MkRollTrigger {RollTrigger.roller = PlayerRelation.You, RollTrigger.comparison = Comparison.Exactly, RollTrigger.result = RolledNumber.Highest, RollTrigger.roll = RollKind.AnyRoll, RollTrigger.sides = Nothing, RollTrigger.reading = RollReading.NaturalResult, RollTrigger.nth = Nothing},
    entry "whose name starts with the chosen letter" (Described (Filter.NameHasChosenLetter LetterPlace.AtStart)),
    entry "that has the chosen letter in the first word of its name" (Described (Filter.NameHasChosenLetter LetterPlace.InFirstWord)),
    entry "open two Attractions" (Instructed [Effect.OpenAttraction, Effect.OpenAttraction]),
    -- One at a time, which CR 123.3 can't tell from both at once.
    entry "distribute up to two art stickers among one or two nonland permanents you own" $
      let put = (clause [Effect.PutSticker PutSticker.MkPutSticker {PutSticker.player = you, PutSticker.ref = ObjectRef.ChosenPermanents (anyOne (Filter.And [Filter.Not (Filter.HasCardType CardType.Land), owned])), PutSticker.kinds = Set.singleton StickerKind.Art, PutSticker.ticketCap = Nothing, PutSticker.free = False, PutSticker.bound = Nothing, PutSticker.optional = False, PutSticker.from = Nothing}]) {Clause.optionality = Optionality.Optional you MayPass.AllSeatsFirst}
       in Told [put, put {Clause.ifTaken = Just (IfTaken.AnyTaken (ClauseIndex.MkClauseIndex 0 :| []))}],
    -- One played by then is no longer among them.
    after [exiled] "at the beginning of the next end step, if any of those cards remain exiled, put them on the bottom of your library in any order" $
      let endStep = TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Ending EndingStep.EndStep) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))
          remaining = least 1 (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Exile (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.IsBound exiled) Aggregation.Members))
       in Instructed [Reflexive.delay ((Onset.Immediately, Nothing), endStep) (Just remaining) (Reflexive.taking [moving Zone.Library (those exiled (Filter.IsInZone Zone.Exile)) Nothing LibraryPlacement.defaultValue])],
    entry "it has the greatest power or is tied for greatest power among creatures on the battlefield" . Asked $
      let creature = Filter.HasCardType CardType.Creature
          power = Quantity.Measure Measure.Power
          itself = standing (Filter.And [creature, Filter.IsBound Trigger.attackingCreature])
       in Condition.All [least 1 (Quantity.Count itself), Condition.Compares (Compares.MkCompares (Quantity.Count itself {Count.aggregation = Aggregation.Total power}) Comparison.AtLeast (Quantity.Count (standing creature) {Count.aggregation = Aggregation.Greatest power}))],
    entry "two or more creatures you control attack in a band" . Happens . TriggerCondition.Attacks . AttackTrigger.Banded $
      AttackCount.MkAttackCount {AttackCount.measure = AttackMeasure.Creatures, AttackCount.floor = 2, AttackCount.filter = Filter.And [Filter.HasCardType CardType.Creature, yours]},
    entry "each creature in that band gets +1/+1 until end of turn for each creature in that band" $
      let banded = Filter.And [Filter.IsAttacking Nothing, Filter.HasCardType CardType.Creature, Filter.IsBound Trigger.attackingCreatures]
          size = Quantity.Count (standing banded)
       in Instructed [Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness size size), ModifyTarget.ref = ObjectRef.EachMatching banded, ModifyTarget.each = Nothing}],
    entry "choose creatures you control one at a time until each creature you control has been chosen. each of those creatures gets +1/+1 until end of turn for each creature chosen before it" $
      let (line, next) = (slot "line", slot "next")
          creature = Filter.HasCardType CardType.Creature
          before = Quantity.BoundCount line
       in Instructed
            [ Effect.Repeat
                Repeat.MkRepeat
                  { Repeat.again = Again.MoreTimes (less (underYou creature) (Quantity.Literal 1)),
                    Repeat.body =
                      Seq.fromList
                        [ picking you HowMany.one Zone.Battlefield (Filter.And [creature, yours, Filter.Not (Filter.IsBound line)]) next,
                          Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness before before), ModifyTarget.ref = ObjectRef.InSlot next, ModifyTarget.each = Nothing}
                        ],
                    Repeat.ifDone = Seq.empty,
                    Repeat.gate = Nothing,
                    Repeat.otherChooser = Nothing,
                    Repeat.ifAgain = Seq.singleton (holding line (ObjectRef.AllOf (ObjectRef.InSlot line :| [ObjectRef.InSlot next]))),
                    Repeat.payGate = Nothing,
                    Repeat.across = Set.empty
                  }
            ],
    entry "choose an opponent. they choose a creature they control, then you choose a creature you control. you may exile the chosen creatures. if you do, return them to the battlefield under their owners' control at the beginning of the next end step. otherwise, the chosen creatures fight each other" $
      let (opponent, theirs, mine, gone) = (slot "opponent", slot "theirs", slot "yours", slot "exiled")
          creature = Filter.HasCardType CardType.Creature
          endStep = TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Ending EndingStep.EndStep) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))
          back = placing (ObjectRef.InSlot gone) Zone.Battlefield Nothing EntryRiders.defaultValue {EntryRiders.under = EntryController.EachOwner}
       in Told
            [ clause
                [ Effect.ChoosePlayer (ChoosePlayer.MkChoosePlayer {ChoosePlayer.scope = PlayerScope.Related PlayerRelation.Opponent, ChoosePlayer.who = Nothing, ChoosePlayer.slot = opponent, ChoosePlayer.excluding = Nothing, ChoosePlayer.attaching = Nothing, ChoosePlayer.linked = False, ChoosePlayer.secret = False, ChoosePlayer.chooser = you, ChoosePlayer.perspective = you}),
                  picking (PlayerRef.InSlot opponent) HowMany.one Zone.Battlefield (Filter.And [creature, Filter.HeldByBound Holder.Controller opponent]) theirs,
                  picking you HowMany.one Zone.Battlefield (Filter.And [creature, yours]) mine
                ],
              (clause [placing (ObjectRef.AllOf (ObjectRef.InSlot theirs :| [ObjectRef.InSlot mine])) Zone.Exile (Just gone) EntryRiders.defaultValue, Reflexive.delay ((Onset.Immediately, Nothing), endStep) Nothing (Reflexive.taking [back])]) {Clause.optionality = Optionality.Optional you MayPass.AllSeatsFirst},
              (clause [Effect.Fight Fight.MkFight {Fight.first = theirs, Fight.second = mine, Fight.hop = Hop.Itself, Fight.excessTally = Nothing, Fight.paired = True}]) {Clause.ifTaken = Just (IfTaken.NoneTaken (ClauseIndex.MkClauseIndex 1 :| []))}
            ],
    entry "the number of words in the name with the most words among permanents you control" . Amount . Quantity.Count $
      Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = yours, Count.aggregation = Aggregation.Greatest (Quantity.Measure Measure.NameWords)},
    entry "the result is equal to or less than the number of Robots you control" . Asked . Condition.Compares $
      Compares.MkCompares (Quantity.InSlot (slot "result")) Comparison.AtMost (underYou (Filter.HasSubtype (Subtype.Listed ListedSubtype.Robot))),
    entry "that creature's controller loses 1 life for each unique vowel in the creature's name" $
      let has letter = Quantity.AtMost (AtMost.MkAtMost (Quantity.LettersInName (Just (Text.singleton letter))) (Quantity.Literal 1 :| []))
          plus a b = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus a b))
          vowels = Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot (slot "target") (Foldable.foldr1 plus (fmap has ('A' :| "EIOUY"))))
       in Instructed [Effect.LoseLife LifeLoss.MkLifeLoss {LifeLoss.player = PlayerRef.HolderOfBound Holder.Controller Hop.Itself (slot "target"), LifeLoss.quantity = vowels, LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing}],
    entry "+1/+1 for each supertype, card type, and subtype it has" $
      let kinds distinct = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound (slot "target"), Count.filter = Filter.And [], Count.aggregation = Aggregation.Distinct distinct}
          plus a b = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus a b))
          each = Foldable.foldr1 plus (fmap kinds (DistinctOf.Supertypes :| [DistinctOf.CardTypes, DistinctOf.CreatureTypes, DistinctOf.NoncreatureSubtypes]))
       in Resized (ModifyPowerToughness.MkModifyPowerToughness each each),
    aiming [(slot "target", TargetSlot.required Pool.Players Nothing)] "the next time target player would roll one or more dice this turn, instead they roll that many dice plus one and you choose one of those rolls to ignore" $
      Instructed [Effect.Replace Replace.MkReplace {Replace.duration = Duration.UntilEndOfTurn, Replace.uses = Uses.Once, Replace.origin = ReplacementOrigin.Other, Replace.condition = Nothing, Replace.effect = ReplacementEffect.DieRollR DieRollR.MkDieRollR {DieRollR.whose = ControllerRelation.InSlot (slot "target"), DieRollR.rewrite = DieRollRewrite.ExtraIgnoring IgnoredRoll.OneByController}}],
    entry "you control an Employee, a Performer, or a Robot" (Asked (least 1 (underYou (Filter.Or (fmap Filter.HasSubtype staff))))),
    entry "you control all three" (Asked (Condition.All (fmap (least 1 . underYou . Filter.HasSubtype) staff))),
    entry "you may get {TK} or create a Treasure token" $
      let ticket = Effect.GainPlayerCounters PlayerCounters.MkPlayerCounters {PlayerCounters.player = you, PlayerCounters.kind = PlayerCounterKind.Ticket, PlayerCounters.quantity = Quantity.Literal 1, PlayerCounters.also = []}
          either_ n es = (clause es) {Clause.optionality = Optionality.Optional you MayPass.AllSeatsFirst, Clause.orElse = Just (exclusive CardSelection.ByChoice 2 n)}
       in Told [either_ 0 [ticket], either_ 1 (fmap (Effect.Create . created) (Foldable.toList (lookup (Text.pack "Treasure") Predefined.tokens)))],
    after [slot "shown"] "an opponent chooses a creature card from among them. put that card onto the battlefield and the rest into your graveyard" $
      Instructed
        [ holding (slot "chosen") (ObjectRef.ChosenCardFromAmong ((amongst (slot "shown") HowMany.one (Filter.HasCardType CardType.Creature)) {ChosenCardFromAmong.chooser = PlayerRef.Relative PlayerRelation.Opponent})),
          moving Zone.Battlefield (ObjectRef.InSlot (slot "chosen")) Nothing LibraryPlacement.defaultValue,
          moving Zone.Graveyard (those (slot "shown") (Filter.Not (Filter.IsBound (slot "chosen")))) Nothing LibraryPlacement.defaultValue
        ],
    entry "an opponent chooses a permanent you control other than ~ and exiles it" $
      Instructed
        [ moving Zone.Exile (ObjectRef.ChosenPermanents (ChosenPermanents.MkChosenPermanents {ChosenPermanents.filter = Filter.And [yours, Filter.Not Filter.IsSource], ChosenPermanents.chooser = PlayerRef.Relative PlayerRelation.Opponent, ChosenPermanents.count = HowMany.one, ChosenPermanents.total = Nothing, ChosenPermanents.zone = Zone.Battlefield, ChosenPermanents.ownZones = Set.empty, ChosenPermanents.selection = CardSelection.ByChoice, ChosenPermanents.differentIn = Set.empty})) Nothing LibraryPlacement.defaultValue
        ],
    entry "an opponent chooses one of the exiled cards. you put that card on the bottom of your library and return the other to the battlefield tapped" $
      Instructed
        [ moving Zone.Library (ObjectRef.ChosenCardFromAmong ((amongst (slot "thatExiledCard") HowMany.one (Filter.And [])) {ChosenCardFromAmong.chooser = PlayerRef.Relative PlayerRelation.Opponent})) Nothing LibraryPlacement.defaultValue,
          placing (ObjectRef.InSlot (slot "thatExiledCard")) Zone.Battlefield Nothing (EntryRiders.defaultValue {EntryRiders.tapped = TapState.Tapped})
        ],
    after [slot "exiled"] "an opponent separates those cards into two piles. put all cards from the pile of your choice onto the battlefield under your control and the rest into their owners' graveyards" $
      Instructed
        [ holding (slot "pile") (ObjectRef.ChosenCardFromAmong ((amongst (slot "exiled") (HowMany.UpTo Nothing) (Filter.And [])) {ChosenCardFromAmong.chooser = PlayerRef.Relative PlayerRelation.Opponent, ChosenCardFromAmong.pileChooser = Just you})),
          placing (ObjectRef.InSlot (slot "pile")) Zone.Battlefield Nothing (EntryRiders.defaultValue {EntryRiders.under = EntryController.Instructed (PlayerRef.InSlot (slot "you"))}),
          moving Zone.Graveyard (those (slot "exiled") (Filter.Not (Filter.IsBound (slot "pile")))) Nothing LibraryPlacement.defaultValue
        ],
    after [slot "exiled"] "an opponent separates those cards into two piles. you may play lands and cast spells from one of those piles. if you cast a spell this way, you cast it without paying its mana cost" $
      Instructed
        [ Effect.ChoosePermanents ((choice (PlayerRef.Relative PlayerRelation.Opponent) (HowMany.UpTo Nothing) Zone.Exile (Filter.IsBound (slot "exiled")) (slot "pile")) {ChoosePermanents.pileChooser = Just you}),
          Effect.OfferCast (OfferCast.MkOfferCast {OfferCast.ref = Just (ObjectRef.InSlot (slot "pile")), OfferCast.outsideTheGame = Nothing, OfferCast.caster = you, OfferCast.optionality = CastObligation.Optional, OfferCast.verb = PermissionVerb.Play, OfferCast.offer = CastOffer.MkCastOffer {CastOffer.transformed = False, CastOffer.withoutPayingManaCost = True, CastOffer.payingInstead = Nothing, CastOffer.payingManaValue = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing, CastOffer.x = Nothing, CastOffer.additionalModes = 0, CastOffer.withoutExtraTurns = False}, OfferCast.repetition = CastRepetition.AnyNumber, OfferCast.copied = False, OfferCast.controlWhileResolving = False, OfferCast.handingChoices = False, OfferCast.targeting = Nothing, OfferCast.slot = Nothing})
        ],
    entry "choose a creature card in an opponent's graveyard, then that player chooses a creature card in your graveyard. you may return those cards to the battlefield under their owners' control" $
      Told
        [ clause [holding (slot "theirs") (buried Chooser.TheController (ZoneScope.Scoped (PlayerScope.Related PlayerRelation.Opponent)) HowMany.one (Filter.HasCardType CardType.Creature))],
          (clause [Effect.BindPlayers (BindPlayers.MkBindPlayers (PlayerRef.HolderOfBound Holder.Owner Hop.Itself (slot "theirs")) (slot "picker"))]) {Clause.condition = Just (least 1 (Quantity.Count (Count.MkCount (Scope.Type.OverBound BoundReading.AsBound (slot "theirs")) (Filter.And []) Aggregation.Members)))},
          (clause [Effect.ChoosePlayer (ChoosePlayer.MkChoosePlayer {ChoosePlayer.scope = PlayerScope.Related PlayerRelation.Opponent, ChoosePlayer.who = Nothing, ChoosePlayer.slot = slot "picker", ChoosePlayer.excluding = Nothing, ChoosePlayer.attaching = Nothing, ChoosePlayer.linked = False, ChoosePlayer.secret = False, ChoosePlayer.chooser = you, ChoosePlayer.perspective = you})]) {Clause.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.Count (Count.MkCount (Scope.Type.OverBound BoundReading.AsBound (slot "theirs")) (Filter.And []) Aggregation.Members)) Comparison.AtMost (Quantity.Literal 0)))},
          clause [holding (slot "yours") (buried (Chooser.BoundInSlot (slot "picker")) (ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You)) HowMany.one (Filter.HasCardType CardType.Creature))],
          (clause [placing (ObjectRef.AllOf (ObjectRef.InSlot (slot "theirs") :| [ObjectRef.InSlot (slot "yours")])) Zone.Battlefield Nothing (EntryRiders.defaultValue {EntryRiders.under = EntryController.EachOwner})]) {Clause.optionality = Optionality.Optional you MayPass.AllSeatsFirst}
        ],
    aiming [(slot "target", TargetSlot.required Pool.Players (Just (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent))))] "choose up to three nonland permanents you don't control. target opponent chooses one of those permanents. you gain control of the rest" $
      Instructed
        [ picking you (HowMany.UpTo (Just (Quantity.Literal 3))) Zone.Battlefield (Filter.And [Filter.Not (Filter.HasCardType CardType.Land), Filter.Not yours]) (slot "chosen"),
          picking (PlayerRef.InSlot (slot "target")) HowMany.one Zone.Battlefield (Filter.IsBound (slot "chosen")) (slot "spared"),
          Effect.GainControl (GainControl.MkGainControl {GainControl.duration = Duration.Indefinite, GainControl.ref = ObjectRef.EachMatching (Filter.And [Filter.IsBound (slot "chosen"), Filter.Not (Filter.IsBound (slot "spared"))]), GainControl.slot = Nothing, GainControl.to = you})
        ],
    entry "chooses a card in their hand and discards the rest" $
      Does
        (PlayerRef.InSlot (slot "target"))
        [ Effect.Discard (Discard.Counted (CountedDiscard.MkCountedDiscard {CountedDiscard.player = PlayerRef.InSlot (slot "target"), CountedDiscard.quantity = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Hand (PlayerRef.InSlot (slot "target")))) (Filter.And []) Aggregation.Members)) (Quantity.Literal (-1)))), CountedDiscard.discarded = Nothing, CountedDiscard.revealed = False}))
        ],
    entry "chooses a card name, then reveals the top card of their library. if that card has the chosen name, that player puts it into their hand. if it doesn't, the player puts it into their graveyard" $
      Does
        (PlayerRef.InSlot (slot "target"))
        [ Effect.ChooseCardName (ChooseCardName.MkChooseCardName {ChooseCardName.player = PlayerRef.InSlot (slot "target"), ChooseCardName.restriction = Filter.And [], ChooseCardName.among = Nothing, ChooseCardName.selection = CardSelection.ByChoice, ChooseCardName.earlier = EarlierChoices.Forgotten, ChooseCardName.likeness = Nothing, ChooseCardName.bound = Nothing}),
          Effect.Reveal (Reveal.MkReveal (top (PlayerRef.InSlot (slot "target")) (Quantity.Literal 1)) (Just (slot "revealed")) Nothing),
          moving Zone.Hand (those (slot "revealed") (Filter.HasChosenName NameChooser.AnyChooser)) Nothing LibraryPlacement.defaultValue,
          moving Zone.Graveyard (ObjectRef.InSlot (slot "revealed")) Nothing LibraryPlacement.defaultValue
        ],
    entry "chooses a card name. then each player reveals the top card of their library. if the card a player revealed has the name they chose, that player puts it into their hand. if it doesn't, that player puts it on the bottom of their library" $
      Does
        (PlayerRef.Relative PlayerRelation.AnyPlayer)
        [ Effect.ChooseCardName (ChooseCardName.MkChooseCardName {ChooseCardName.player = PlayerRef.Relative PlayerRelation.AnyPlayer, ChooseCardName.restriction = Filter.And [], ChooseCardName.among = Nothing, ChooseCardName.selection = CardSelection.ByChoice, ChooseCardName.earlier = EarlierChoices.Forgotten, ChooseCardName.likeness = Nothing, ChooseCardName.bound = Nothing}),
          Effect.Reveal (Reveal.MkReveal (top (PlayerRef.Relative PlayerRelation.AnyPlayer) (Quantity.Literal 1)) (Just (slot "revealed")) Nothing),
          moving Zone.Hand (those (slot "revealed") (Filter.HasChosenName NameChooser.CandidateOwner)) Nothing LibraryPlacement.defaultValue,
          moving Zone.Library (ObjectRef.InSlot (slot "revealed")) Nothing LibraryPlacement.defaultValue
        ],
    entry "chooses a color. until end of turn, lands tapped for mana produce mana of the chosen color instead of any other color" $
      Does
        (PlayerRef.InSlot (slot "thatPlayer"))
        [ Effect.ChooseQuality (ChooseQuality.MkChooseQuality {ChooseQuality.quality = ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 1) ColorlessOption.ColorsOnly Nothing CardSelection.ByChoice, ChooseQuality.linked = False, ChooseQuality.secret = False, ChooseQuality.chooser = QualityChooser.Player (PlayerRef.InSlot (slot "thatPlayer")), ChooseQuality.among = Nothing}),
          Effect.Replace (Replace.MkReplace {Replace.duration = Duration.UntilEndOfTurn, Replace.uses = Uses.Unlimited, Replace.origin = ReplacementOrigin.Other, Replace.condition = Nothing, Replace.effect = ReplacementEffect.ManaR (ManaR.MkManaR {ManaR.matching = Filter.HasCardType CardType.Land, ManaR.produces = Just ManaInstead.ChosenColor, ManaR.amount = ManaScale.Keeps, ManaR.atLeast = Nothing, ManaR.producer = ManaProducer.TappedForMana, ManaR.player = PlayerRelation.AnyPlayer, ManaR.which = ManaFilter.NotOfType ManaType.Colorless, ManaR.everyone = False})})
        ],
    entry "chooses a creature type and returns any number of cards of that type from their graveyard to their hand" $
      Does
        (PlayerRef.Relative PlayerRelation.AnyPlayer)
        [ Effect.ChooseQuality (ChooseQuality.MkChooseQuality {ChooseQuality.quality = ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.CreatureType), ChooseQuality.linked = False, ChooseQuality.secret = False, ChooseQuality.chooser = QualityChooser.EachPlayer (PlayerRef.Relative PlayerRelation.AnyPlayer) ChoiceDistinct.MayRepeat, ChooseQuality.among = Nothing}),
          moving Zone.Hand (buried Chooser.EachInScope (ZoneScope.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer)) (HowMany.UpTo Nothing) (Filter.HasChosenSubtype ChoiceReading.CandidateOwner)) Nothing LibraryPlacement.defaultValue
        ],
    entry "chooses a nonlegendary creature card in your graveyard. you return that card to the battlefield with an additional +1/+1 counter on it. the creature is a Vampire in addition to its other types" $
      Does
        (PlayerRef.InSlot (slot "thatPlayer"))
        [ placing (buried (Chooser.BoundInSlot (slot "thatPlayer")) (ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You)) HowMany.one (Filter.And [Filter.HasCardType CardType.Creature, Filter.Not (Filter.HasSupertype (Supertype.Listed ListedSupertype.Legendary))])) Zone.Battlefield Nothing (EntryRiders.defaultValue {EntryRiders.counters = Map.singleton (EntryCounter.MkEntryCounter CounterKind.PlusOnePlusOne Nothing) (Quantity.Literal 1), EntryRiders.characteristics = Seq.singleton (Modification.CreatureSubtype ChangeMode.InAddition (Subtype.Listed ListedSubtype.Vampire))})
        ],
    entry "chooses a permanent for each card in their graveyard, then untaps those permanents" $
      Does
        (PlayerRef.InSlot (slot "thatPlayer"))
        [ Effect.Untap (Untap.plain (ObjectRef.ChosenPermanents (ChosenPermanents.MkChosenPermanents {ChosenPermanents.filter = Filter.And [], ChosenPermanents.chooser = PlayerRef.InSlot (slot "thatPlayer"), ChosenPermanents.count = HowMany.Exactly (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Graveyard (PlayerRef.InSlot (slot "thatPlayer")))) (Filter.And []) Aggregation.Members)), ChosenPermanents.total = Nothing, ChosenPermanents.zone = Zone.Battlefield, ChosenPermanents.ownZones = Set.empty, ChosenPermanents.selection = CardSelection.ByChoice, ChosenPermanents.differentIn = Set.empty}))) {Untap.untapper = Just (PlayerRef.InSlot (slot "thatPlayer"))}
        ],
    entry "chooses one of the top two cards of your graveyard. exile that card and put the other one into your hand" $
      Does
        (PlayerRef.InSlot (slot "target"))
        [ holding (slot "top") (ObjectRef.TopOfGraveyard (TopOfGraveyard.MkTopOfGraveyard {TopOfGraveyard.player = you, TopOfGraveyard.count = Quantity.Literal 2, TopOfGraveyard.filter = Filter.And [], TopOfGraveyard.end = LibraryPosition.Top})),
          holding (slot "chosen") (ObjectRef.ChosenCardFromAmong ((amongst (slot "top") HowMany.one (Filter.And [])) {ChosenCardFromAmong.chooser = PlayerRef.InSlot (slot "target")})),
          moving Zone.Exile (ObjectRef.InSlot (slot "chosen")) Nothing LibraryPlacement.defaultValue,
          moving Zone.Hand (those (slot "top") (Filter.Not (Filter.IsBound (slot "chosen")))) Nothing LibraryPlacement.defaultValue
        ],
    entry "chooses three cards from their hand and puts them on top of their library in any order" $
      Does
        (PlayerRef.InSlot (slot "target"))
        [ moving Zone.Library (ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = PlayerRef.InSlot (slot "target"), ChosenCardInHand.filter = Filter.And [], ChosenCardInHand.count = HowMany.Exactly (Quantity.Literal 3), ChosenCardInHand.onePer = Nothing})) Nothing (LibraryPlacement.Stated LibraryPosition.Top)
        ],
    entry "chooses two cards in their graveyard and exiles the rest" $
      Does
        (PlayerRef.Relative PlayerRelation.Opponent)
        [ loop (eachOf (PlayerRef.Relative PlayerRelation.Opponent)) (slot "player") False [moving Zone.Exile (buried (Chooser.BoundInSlot (slot "player")) (ZoneScope.InSlot (slot "player")) (HowMany.Exactly (Quantity.Arithmetic (Arithmetic.NonNegative (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Graveyard (PlayerRef.InSlot (slot "player")))) (Filter.And []) Aggregation.Members)) (Quantity.Literal (-2)))))))) (Filter.And [])) Nothing LibraryPlacement.defaultValue]
        ],
    entry "chooses up to seven cards in their hand, then shuffles the rest into their library" $
      Does
        (PlayerRef.Relative PlayerRelation.AnyPlayer)
        [ loop (eachOf (PlayerRef.Relative PlayerRelation.AnyPlayer)) (slot "player") False [Effect.ChoosePermanents (ChoosePermanents.MkChoosePermanents {ChoosePermanents.permanents = ChosenPermanents.MkChosenPermanents {ChosenPermanents.filter = Filter.IsInZone Zone.Hand, ChosenPermanents.chooser = PlayerRef.InSlot (slot "player"), ChosenPermanents.count = HowMany.UpTo (Just (Quantity.Literal 7)), ChosenPermanents.total = Nothing, ChosenPermanents.zone = Zone.Battlefield, ChosenPermanents.ownZones = Set.singleton Zone.Hand, ChosenPermanents.selection = CardSelection.ByChoice, ChosenPermanents.differentIn = Set.empty}, ChoosePermanents.slot = slot "kept", ChoosePermanents.pileChooser = Nothing, ChoosePermanents.rest = Nothing, ChoosePermanents.linked = False, ChoosePermanents.act = Nothing, ChoosePermanents.secret = False})],
          Effect.ShuffleIntoLibrary (ShuffleIntoLibrary.MkShuffleIntoLibrary (Just (PlayerRef.Relative PlayerRelation.AnyPlayer)) (ObjectRef.EachCardInHiddenZone (EachCardInHiddenZone.MkEachCardInHiddenZone HiddenZone.Hand (ZoneScope.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer)) (Just (Filter.Not (Filter.IsBound (slot "kept")))))) Nothing)
        ],
    entry "chooses X cards from their hand. look at those cards. you may cast a spell from among them without paying its mana cost" $
      Does
        (PlayerRef.InSlot (slot "target"))
        [ looking (slot "looked") (ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = PlayerRef.InSlot (slot "target"), ChosenCardInHand.filter = Filter.And [], ChosenCardInHand.count = HowMany.Exactly (Quantity.InSlot (slot "X")), ChosenCardInHand.onePer = Nothing})),
          Effect.OfferCast (OfferCast.MkOfferCast {OfferCast.ref = Just (those (slot "looked") (Filter.And [])), OfferCast.outsideTheGame = Nothing, OfferCast.caster = you, OfferCast.optionality = CastObligation.Optional, OfferCast.verb = PermissionVerb.Cast, OfferCast.offer = CastOffer.MkCastOffer {CastOffer.transformed = False, CastOffer.withoutPayingManaCost = True, CastOffer.payingInstead = Nothing, CastOffer.payingManaValue = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing, CastOffer.x = Nothing, CastOffer.additionalModes = 0, CastOffer.withoutExtraTurns = False}, OfferCast.repetition = CastRepetition.Once, OfferCast.copied = False, OfferCast.controlWhileResolving = False, OfferCast.handingChoices = False, OfferCast.targeting = Nothing, OfferCast.slot = Nothing})
        ],
    entry "each opponent secretly chooses silence or snitch, then the choices are revealed. if each opponent chose silence, ~ deals 4 damage to each of them. if each opponent chose snitch, ~ deals 8 damage to each of them. otherwise, ~ deals 12 damage to each opponent who chose silence" $
      Told
        [ clause [Effect.ChooseQuality (ChooseQuality.MkChooseQuality {ChooseQuality.quality = ChosenQuality.Word (Text.pack "silence" :| [Text.pack "snitch"]), ChooseQuality.linked = False, ChooseQuality.secret = True, ChooseQuality.chooser = QualityChooser.EachPlayer (PlayerRef.Relative PlayerRelation.Opponent) ChoiceDistinct.MayRepeat, ChooseQuality.among = Nothing})],
          (clause [dealing (eachOf (PlayerRef.Relative PlayerRelation.Opponent)) (Quantity.Literal 4)]) {Clause.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.Count (Count.MkCount (Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.Opponent)) (Filter.And []) (Aggregation.Greatest (Quantity.ChosenNumber ChoiceOrdinal.Latest (Just PlayerRef.Candidate))))) Comparison.Exactly (Quantity.Literal 1)))},
          (clause [dealing (eachOf (PlayerRef.Relative PlayerRelation.Opponent)) (Quantity.Literal 8)]) {Clause.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.Count (Count.MkCount (Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.Opponent)) (Filter.And []) (Aggregation.Greatest (Quantity.Arithmetic (Arithmetic.Negate (Quantity.ChosenNumber ChoiceOrdinal.Latest (Just PlayerRef.Candidate))))))) Comparison.Exactly (Quantity.Arithmetic (Arithmetic.Negate (Quantity.Literal 2)))))},
          (clause [dealing (ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.Opponent) Nothing (Just (Condition.Compares (Compares.MkCompares (Quantity.ChosenNumber ChoiceOrdinal.Latest (Just PlayerRef.Candidate)) Comparison.Exactly (Quantity.Literal 1)))))) (Quantity.Literal 12)]) {Clause.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.Count (Count.MkCount (Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.Opponent)) (Filter.And []) (Aggregation.Greatest (Quantity.ChosenNumber ChoiceOrdinal.Latest (Just PlayerRef.Candidate))))) Comparison.Exactly (Quantity.Literal 2)))}
        ],
    entry "each player chooses a creature controlled by the player to their left. each player creates a token that's a copy of the creature they chose, except it has menace" $
      Instructed
        [ loop (eachOf (PlayerRef.Relative PlayerRelation.AnyPlayer)) (slot "player") False [picking (PlayerRef.InSlot (slot "player")) HowMany.one Zone.Battlefield (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Neighbor (Neighbor.MkNeighbor (Just SeatSide.Leftward) PlayerRelation.AnyPlayer) (Just (slot "player")))]) (slot "chosen"), Effect.CreateCopy (CreateCopy.MkCreateCopy {CreateCopy.quantity = Quantity.Literal 1, CreateCopy.original = CopyOriginal.OfObject (ObjectRef.InSlot (slot "chosen")), CreateCopy.riders = EntryRiders.defaultValue, CreateCopy.slot = Just (slot "token"), CreateCopy.exceptions = [CopyException.GainKeywords (Set.singleton Keyword.Menace)], CreateCopy.creator = PlayerRef.InSlot (slot "player"), CreateCopy.linked = False, CreateCopy.linkExiled = Nothing, CreateCopy.zone = Zone.Battlefield})]
        ],
    entry "each player secretly chooses a number. then those numbers are revealed. each player with the highest number loses that much life. if you are one of those players, put two +1/+1 counters on ~" $
      Told
        [ clause [Effect.ChooseQuality (ChooseQuality.MkChooseQuality {ChooseQuality.quality = ChosenQuality.Number ChoiceOrdinal.First 0 Nothing CardSelection.ByChoice ChoiceDistinct.MayRepeat, ChooseQuality.linked = False, ChooseQuality.secret = True, ChooseQuality.chooser = QualityChooser.EachPlayer (PlayerRef.Relative PlayerRelation.AnyPlayer) ChoiceDistinct.MayRepeat, ChooseQuality.among = Nothing})],
          clause [Effect.LoseLife (LifeLoss.MkLifeLoss {LifeLoss.player = PlayerRef.Superlative (Superlative.MkSuperlative PlayerMeasure.ChosenNumber Comparison.AtLeast PlayerRelation.AnyPlayer), LifeLoss.quantity = Quantity.ChosenNumber ChoiceOrdinal.Latest (Just PlayerRef.Candidate), LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing})],
          (clause [Effect.PutCounters (PutCounters.MkPutCounters {PutCounters.kind = CounterKind.PlusOnePlusOne, PutCounters.alternatives = [], PutCounters.quantity = Quantity.Literal 2, PutCounters.ref = ObjectRef.InSlot (slot "self"), PutCounters.totalAtMost = Nothing, PutCounters.slot = Nothing, PutCounters.putter = Nothing, PutCounters.also = []})]) {Clause.condition = Just (least 1 (Quantity.Count (Count.MkCount (Scope.Type.OverPlayers (PlayerRef.Superlative (Superlative.MkSuperlative PlayerMeasure.ChosenNumber Comparison.AtLeast PlayerRelation.AnyPlayer))) (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.You)) Aggregation.Members)))}
        ],
    entry "for each defending player, separate all creatures that player controls into two piles and that player chooses one. only creatures in the chosen piles can block this turn" $
      Instructed
        [ loop (eachOf (PlayerRef.InRole PlayerRole.Defending)) (slot "defender") False [Effect.ChoosePermanents ((choice you (HowMany.UpTo Nothing) Zone.Battlefield (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldByBound Holder.Controller (slot "defender")]) (slot "chosenPiles")) {ChoosePermanents.pileChooser = Just (PlayerRef.InSlot (slot "defender"))})],
          Effect.Prohibit (Prohibit.MkProhibit Prohibition.Block Duration.UntilEndOfTurn (RestrictedCreatures.Matching (Filter.And [Filter.HasCardType CardType.Creature, Filter.Not (Filter.IsBound (slot "chosenPiles"))])))
        ],
    entry "for each player who chose fame, gain control of a creature that player controls until end of turn. untap those creatures and they gain haste until end of turn" $
      Instructed
        [ loop (ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.Opponent) Nothing (Just (Condition.Compares (Compares.MkCompares (Quantity.ChosenNumber ChoiceOrdinal.Latest (Just PlayerRef.Candidate)) Comparison.Exactly (Quantity.Literal 1)))))) (slot "famous") False [picking you HowMany.one Zone.Battlefield (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldByBound Holder.Controller (slot "famous")]) (slot "taken")],
          Effect.GainControl (GainControl.MkGainControl {GainControl.duration = Duration.UntilEndOfTurn, GainControl.ref = ObjectRef.InSlot (slot "taken"), GainControl.slot = Nothing, GainControl.to = you}),
          Effect.Untap (Untap.plain (ObjectRef.InSlot (slot "taken"))),
          Effect.ModifyTarget (ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = Modification.GainKeyword Keyword.Haste, ModifyTarget.ref = ObjectRef.InSlot (slot "taken"), ModifyTarget.each = Nothing})
        ],
    aiming [(slot "target", TargetSlot.required Pool.Players (Just (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent))))] "if your library has ten or more cards in it, target opponent looks at the top ten cards of your library and separates them into two face-down piles. exile one of those piles. search the other pile for a card, put it into your hand, then shuffle the rest of that pile into your library" $
      Told
        [ (clause [Effect.LookAt (LookAt.MkLookAt (top you (Quantity.Literal 10)) (slot "looked") (PlayerRef.InSlot (slot "target"))), holding (slot "exiledPile") (ObjectRef.ChosenCardFromAmong ((amongst (slot "looked") (HowMany.UpTo Nothing) (Filter.And [])) {ChosenCardFromAmong.chooser = PlayerRef.InSlot (slot "target"), ChosenCardFromAmong.pileChooser = Just you})), moving Zone.Exile (ObjectRef.InSlot (slot "exiledPile")) Nothing LibraryPlacement.defaultValue, Effect.Search searching {Search.destination = SearchDestination.Hand, Search.portion = Just (SearchPortion.Among (slot "looked"))}]) {Clause.condition = Just (least 10 (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Library you)) (Filter.And []) Aggregation.Members)))}
        ],
    aiming [(slot "target", (TargetSlot.required Pool.Creatures (Just (Filter.ControllerRelatesToBound PlayerRelation.Opponent Hop.Itself (slot "thatDepartedPermanent")))) {TargetSlot.chooser = Just (SlotChooser.MkSlotChooser (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (slot "thatDepartedPermanent")) Nothing)})] "its controller chooses target creature one of their opponents controls. return ~ from its owner's graveyard to the battlefield attached to that creature" $
      Instructed
        [ Effect.MoveToZone (MoveToZone.MkMoveToZone {MoveToZone.ref = ObjectRef.InSlot (slot "became"), MoveToZone.zone = Zone.Battlefield, MoveToZone.riders = EntryRiders.defaultValue {EntryRiders.attachedTo = Just (EntryHost.Specified False (slot "target"))}, MoveToZone.slot = Nothing, MoveToZone.origin = Just Zone.Graveyard, MoveToZone.placement = LibraryPlacement.Stated LibraryPosition.Bottom, MoveToZone.duration = Nothing, MoveToZone.piling = Piling.Unpiled})
        ],
    aiming [(slot "target", (TargetSlot.required Pool.Permanents (Just (Filter.And [Filter.Not (Filter.ControllerRelatesToBound PlayerRelation.You Hop.Itself (slot "became")), Filter.Shares (Trait.CardType Nothing) (Anchor.Bound Nothing (slot "became"))]))) {TargetSlot.chooser = Just (SlotChooser.MkSlotChooser (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (slot "became")) Nothing)})] "its controller chooses target permanent another player controls that shares a card type with it. exchange control of those permanents" $
      Instructed
        [ Effect.ExchangeControl (ControlSides.BetweenSlots (ControlSlots.MkControlSlots (slot "became") (slot "target")))
        ],
    after [slot "chosen"] "put a -1/-1 counter on the other" $
      Told
        [ (clause [Effect.PutCounters (PutCounters.MkPutCounters {PutCounters.kind = CounterKind.MinusOneMinusOne, PutCounters.alternatives = [], PutCounters.quantity = Quantity.Literal 1, PutCounters.ref = ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.Or [Filter.IsBound (slot "target"), Filter.IsBound (slot "target2")], Filter.IsInZone Zone.Battlefield]), PutCounters.totalAtMost = Nothing, PutCounters.slot = Nothing, PutCounters.putter = Nothing, PutCounters.also = []})]) {Clause.condition = Just (least 1 (Quantity.BoundCount (slot "chosen")))}
        ],
    after [slot "chosen"] "return the other to its owner's hand" $
      Told
        [ (clause [moving Zone.Hand (ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.Or [Filter.IsBound (slot "target"), Filter.IsBound (slot "target2")], Filter.IsInZone Zone.Battlefield])) Nothing LibraryPlacement.defaultValue]) {Clause.condition = Just (least 1 (Quantity.BoundCount (slot "chosen")))}
        ],
    entry "search that player's library for a card, then that player chooses a card name. if you searched for a creature card that doesn't have that name, you may put it onto the battlefield under your control. then that player shuffles" $
      Told
        [ clause [Effect.Search searching {Search.owner = PlayerRef.InSlot (slot "thatPlayer"), Search.slot = Just (slot "searched")}],
          clause [Effect.ChooseCardName (ChooseCardName.MkChooseCardName {ChooseCardName.player = PlayerRef.InSlot (slot "thatPlayer"), ChooseCardName.restriction = Filter.And [], ChooseCardName.among = Nothing, ChooseCardName.selection = CardSelection.ByChoice, ChooseCardName.earlier = EarlierChoices.Forgotten, ChooseCardName.likeness = Nothing, ChooseCardName.bound = Nothing})],
          (clause [moving Zone.Battlefield (ObjectRef.InSlot (slot "searched")) Nothing LibraryPlacement.defaultValue]) {Clause.condition = Just (least 1 (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Library (PlayerRef.InSlot (slot "thatPlayer")))) (Filter.And [Filter.IsBound (slot "searched"), Filter.And [Filter.HasCardType CardType.Creature, Filter.Not (Filter.HasChosenName NameChooser.AnyChooser)]]) Aggregation.Members))), Clause.optionality = Optionality.Optional you MayPass.AllSeatsFirst},
          clause [Effect.Shuffle (PlayerRef.InSlot (slot "thatPlayer"))]
        ],
    entry "search your library for a Praetor card, reveal it, and put it into your hand. Then shuffle" $
      Instructed [Effect.Search searching {Search.filter = Filter.HasSubtype (Subtype.Listed ListedSubtype.Praetor), Search.destination = SearchDestination.RevealThenHand}],
    entry "search your library for up to three monocolored cards with different names and exile them. an opponent chooses one of those cards. shuffle that card into your library. you may cast the other cards without paying their mana costs" $
      Instructed
        [ Effect.Search searching {Search.quantity = Just (Quantity.Literal 3), Search.filter = Filter.Measures (Measures.MkMeasures Measure.ColorCount Comparison.Exactly (Operand.Literal 1)), Search.upTo = True, Search.slot = Just (slot "found"), Search.differentIn = Set.singleton DifferentIn.Names},
          placing (ObjectRef.InSlot (slot "found")) Zone.Exile (Just (slot "exiled")) EntryRiders.defaultValue,
          moving Zone.Library (ObjectRef.ChosenCardFromAmong ((amongst (slot "exiled") HowMany.one (Filter.And [])) {ChosenCardFromAmong.chooser = PlayerRef.Relative PlayerRelation.Opponent})) Nothing LibraryPlacement.defaultValue,
          Effect.Shuffle you,
          Effect.OfferCast (OfferCast.MkOfferCast {OfferCast.ref = Just (those (slot "exiled") (Filter.And [])), OfferCast.outsideTheGame = Nothing, OfferCast.caster = you, OfferCast.optionality = CastObligation.Optional, OfferCast.verb = PermissionVerb.Cast, OfferCast.offer = CastOffer.MkCastOffer {CastOffer.transformed = False, CastOffer.withoutPayingManaCost = True, CastOffer.payingInstead = Nothing, CastOffer.payingManaValue = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing, CastOffer.x = Nothing, CastOffer.additionalModes = 0, CastOffer.withoutExtraTurns = False}, OfferCast.repetition = CastRepetition.AnyNumber, OfferCast.copied = False, OfferCast.controlWhileResolving = False, OfferCast.handingChoices = False, OfferCast.targeting = Nothing, OfferCast.slot = Nothing})
        ],
    entry "separate all creatures that player controls into two piles. only creatures in the pile of their choice can attack this turn" $
      Instructed
        [ Effect.ChoosePermanents ((choice you (HowMany.UpTo Nothing) Zone.Battlefield (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldByBound Holder.Controller (slot "thatPlayer")]) (slot "chosenPile")) {ChoosePermanents.pileChooser = Just (PlayerRef.InSlot (slot "thatPlayer"))}),
          Effect.ForbidAttack (ForbidAttack.MkForbidAttack Duration.UntilEndOfTurn (RestrictedCreatures.Matching (Filter.And [Filter.HasCardType CardType.Creature, Filter.Not (Filter.IsBound (slot "chosenPile"))])) Nothing)
        ],
    aiming [(slot "target", TargetSlot.required Pool.Players Nothing)] "separate all permanents target player controls into two piles. that player sacrifices all permanents in the pile of their choice" $
      Instructed
        [ Effect.ChoosePermanents ((choice you (HowMany.UpTo Nothing) Zone.Battlefield (Filter.HeldByBound Holder.Controller (slot "target")) (slot "chosenPile")) {ChoosePermanents.pileChooser = Just (PlayerRef.InSlot (slot "target"))}),
          sacrificing (ObjectRef.InSlot (slot "chosenPile"))
        ],
    after [slot "looked"] "separate them into a face-down pile and a face-up pile. an opponent chooses one of those piles. put the cards in that pile into your hand and the rest on the bottom of your library in any order" $
      Instructed
        [ moving Zone.Hand (ObjectRef.ChosenCardFromAmong ((amongst (slot "looked") (HowMany.UpTo Nothing) (Filter.And [])) {ChosenCardFromAmong.pileChooser = Just (PlayerRef.Relative PlayerRelation.Opponent), ChosenCardFromAmong.faceUpPile = True})) Nothing LibraryPlacement.defaultValue,
          moving Zone.Library (ObjectRef.InSlot (slot "looked")) Nothing LibraryPlacement.defaultValue
        ],
    after [slot "shown"] "separate them into two piles. an opponent chooses one of those piles. put a card from the chosen pile into your hand, then put all other cards revealed this way on the bottom of your library in any order" $
      Instructed
        [ holding (slot "chosenPile") (ObjectRef.ChosenCardFromAmong ((amongst (slot "shown") (HowMany.UpTo Nothing) (Filter.And [])) {ChosenCardFromAmong.pileChooser = Just (PlayerRef.Relative PlayerRelation.Opponent)})),
          moving Zone.Hand (ObjectRef.ChosenCardFromAmong (amongst (slot "chosenPile") HowMany.one (Filter.And []))) Nothing LibraryPlacement.defaultValue,
          moving Zone.Library (ObjectRef.InSlot (slot "shown")) Nothing LibraryPlacement.defaultValue
        ],
    after [slot "shown"] "starting with the next opponent in turn order, each opponent chooses a different nonland card from among them. put the chosen cards into your hand and the rest on the bottom of your library in a random order" $
      Instructed
        [ loopIn (LoopOrder.StartingWith you Nothing) (eachOf (PlayerRef.Relative PlayerRelation.Opponent)) (slot "opponent") False [holding (slot "chosen") (ObjectRef.ChosenCardFromAmong ((amongst (slot "shown") HowMany.one (Filter.And [Filter.Not (Filter.HasCardType CardType.Land), Filter.Not (Filter.IsBound (slot "thoseChosenForOthers"))])) {ChosenCardFromAmong.chooser = PlayerRef.InSlot (slot "opponent")}))],
          moving Zone.Hand (ObjectRef.InSlot (slot "chosen")) Nothing LibraryPlacement.defaultValue,
          moving Zone.Library (those (slot "shown") (Filter.Not (Filter.IsBound (slot "chosen")))) Nothing (LibraryPlacement.RandomOrder LibraryPosition.Bottom)
        ],
    after [slot "chosen"] "tap and goad the chosen creatures" $
      Instructed
        [ Effect.Tap (Tap.MkTap (ObjectRef.EachMatching (Filter.IsBound (slot "chosen"))) Nothing Nothing),
          Effect.Goad (ObjectRef.EachMatching (Filter.IsBound (slot "chosen"))) Nothing
        ],
    aiming [(slot "target", TargetSlot.required Pool.Players (Just (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent))))] "target opponent chooses a player. until your next turn, only you and the chosen player can cast spells and attack with creatures" $
      Instructed
        [ Effect.ChoosePlayer (ChoosePlayer.MkChoosePlayer {ChoosePlayer.scope = PlayerScope.Related PlayerRelation.AnyPlayer, ChoosePlayer.who = Nothing, ChoosePlayer.slot = slot "champion", ChoosePlayer.excluding = Nothing, ChoosePlayer.attaching = Nothing, ChoosePlayer.linked = False, ChoosePlayer.secret = False, ChoosePlayer.chooser = PlayerRef.InSlot (slot "target"), ChoosePlayer.perspective = you}),
          Effect.AffectPlayers (AffectPlayers.MkAffectPlayers (Duration.UntilNextTurnOf you) (AffectedPlayers.AllBut (PlayerRef.InSlot (slot "champion"))) PlayerEffect.CantCastSpells),
          Effect.AffectPlayers (AffectPlayers.MkAffectPlayers (Duration.UntilNextTurnOf you) (AffectedPlayers.AllBut (PlayerRef.InSlot (slot "champion"))) (PlayerEffect.CantAttackWithCreatures Nothing))
        ],
    aiming [(slot "target", TargetSlot.required Pool.Players Nothing)] "target player chooses a card name, then reveals the top card of their library. if that card has the chosen name, that player puts it into their hand. otherwise, they put it into their graveyard and ~ deals 2 damage to them" $
      Told
        [ clause [Effect.ChooseCardName (ChooseCardName.MkChooseCardName {ChooseCardName.player = PlayerRef.InSlot (slot "target"), ChooseCardName.restriction = Filter.And [], ChooseCardName.among = Nothing, ChooseCardName.selection = CardSelection.ByChoice, ChooseCardName.earlier = EarlierChoices.Forgotten, ChooseCardName.likeness = Nothing, ChooseCardName.bound = Nothing})],
          clause [Effect.Reveal (Reveal.MkReveal (top (PlayerRef.InSlot (slot "target")) (Quantity.Literal 1)) (Just (slot "revealed")) Nothing)],
          clause [moving Zone.Hand (those (slot "revealed") (Filter.HasChosenName NameChooser.AnyChooser)) Nothing LibraryPlacement.defaultValue],
          clause [moving Zone.Graveyard (those (slot "revealed") (Filter.Not (Filter.HasChosenName NameChooser.AnyChooser))) Nothing LibraryPlacement.defaultValue],
          (clause [dealing (ObjectRef.InSlot (slot "target")) (Quantity.Literal 2)]) {Clause.condition = Just (least 1 (Quantity.Count (Count.MkCount (Scope.Type.OverBound BoundReading.AsBound (slot "revealed")) (Filter.Not (Filter.HasChosenName NameChooser.AnyChooser)) Aggregation.Members)))}
        ],
    entry "that player chooses artifact, creature, land, or non-Aura enchantment. all nontoken permanents of that type phase out" $
      Told
        [ clause [Effect.ChooseQuality (ChooseQuality.MkChooseQuality {ChooseQuality.quality = ChosenQuality.Word (Text.pack "artifact" :| [Text.pack "creature", Text.pack "land", Text.pack "non-Aura enchantment"]), ChooseQuality.linked = False, ChooseQuality.secret = False, ChooseQuality.chooser = QualityChooser.Player (PlayerRef.InSlot (slot "thatPlayer")), ChooseQuality.among = Nothing})],
          (clause [Effect.PhaseOut (PhaseOut.MkPhaseOut {PhaseOut.ref = ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Artifact, Filter.Not Filter.IsToken]), PhaseOut.duration = Nothing, PhaseOut.slot = Nothing, PhaseOut.phasesIn = Nothing, PhaseOut.phasingIn = Nothing})]) {Clause.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.ChosenNumber ChoiceOrdinal.Latest Nothing) Comparison.Exactly (Quantity.Literal 1)))},
          (clause [Effect.PhaseOut (PhaseOut.MkPhaseOut {PhaseOut.ref = ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.Not Filter.IsToken]), PhaseOut.duration = Nothing, PhaseOut.slot = Nothing, PhaseOut.phasesIn = Nothing, PhaseOut.phasingIn = Nothing})]) {Clause.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.ChosenNumber ChoiceOrdinal.Latest Nothing) Comparison.Exactly (Quantity.Literal 2)))},
          (clause [Effect.PhaseOut (PhaseOut.MkPhaseOut {PhaseOut.ref = ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Land, Filter.Not Filter.IsToken]), PhaseOut.duration = Nothing, PhaseOut.slot = Nothing, PhaseOut.phasesIn = Nothing, PhaseOut.phasingIn = Nothing})]) {Clause.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.ChosenNumber ChoiceOrdinal.Latest Nothing) Comparison.Exactly (Quantity.Literal 3)))},
          (clause [Effect.PhaseOut (PhaseOut.MkPhaseOut {PhaseOut.ref = ObjectRef.EachMatching (Filter.And [Filter.And [Filter.HasCardType CardType.Enchantment, Filter.Not (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura))], Filter.Not Filter.IsToken]), PhaseOut.duration = Nothing, PhaseOut.slot = Nothing, PhaseOut.phasesIn = Nothing, PhaseOut.phasingIn = Nothing})]) {Clause.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.ChosenNumber ChoiceOrdinal.Latest Nothing) Comparison.Exactly (Quantity.Literal 4)))}
        ],
    entry "that player chooses draw step, main phase, or combat phase. the player skips each instance of the chosen step or phase this turn" $
      Told
        [ clause [Effect.ChooseQuality (ChooseQuality.MkChooseQuality {ChooseQuality.quality = ChosenQuality.Word (Text.pack "draw step" :| [Text.pack "main phase", Text.pack "combat phase"]), ChooseQuality.linked = False, ChooseQuality.secret = False, ChooseQuality.chooser = QualityChooser.Player (PlayerRef.InSlot (slot "thatPlayer")), ChooseQuality.among = Nothing})],
          (clause [Effect.SkipPhase (SkipPhase.MkSkipPhase {SkipPhase.player = PlayerRef.InSlot (slot "thatPlayer"), SkipPhase.selector = SkipWindow.PartOfTurn (PhaseSelector.Step (Phase.Beginning BeginningStep.DrawStep)), SkipPhase.uses = Uses.Unlimited, SkipPhase.duration = Duration.UntilEndOfTurn, SkipPhase.count = Quantity.Literal 1})]) {Clause.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.ChosenNumber ChoiceOrdinal.Latest Nothing) Comparison.Exactly (Quantity.Literal 1)))},
          (clause [Effect.SkipPhase (SkipPhase.MkSkipPhase {SkipPhase.player = PlayerRef.InSlot (slot "thatPlayer"), SkipPhase.selector = SkipWindow.PartOfTurn (PhaseSelector.Step Phase.PrecombatMain), SkipPhase.uses = Uses.Unlimited, SkipPhase.duration = Duration.UntilEndOfTurn, SkipPhase.count = Quantity.Literal 1}), Effect.SkipPhase (SkipPhase.MkSkipPhase {SkipPhase.player = PlayerRef.InSlot (slot "thatPlayer"), SkipPhase.selector = SkipWindow.PartOfTurn (PhaseSelector.Step Phase.PostcombatMain), SkipPhase.uses = Uses.Unlimited, SkipPhase.duration = Duration.UntilEndOfTurn, SkipPhase.count = Quantity.Literal 1})]) {Clause.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.ChosenNumber ChoiceOrdinal.Latest Nothing) Comparison.Exactly (Quantity.Literal 2)))},
          (clause [Effect.SkipPhase (SkipPhase.MkSkipPhase {SkipPhase.player = PlayerRef.InSlot (slot "thatPlayer"), SkipPhase.selector = SkipWindow.PartOfTurn PhaseSelector.CombatPhase, SkipPhase.uses = Uses.Unlimited, SkipPhase.duration = Duration.UntilEndOfTurn, SkipPhase.count = Quantity.Literal 1})]) {Clause.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.ChosenNumber ChoiceOrdinal.Latest Nothing) Comparison.Exactly (Quantity.Literal 3)))}
        ],
    entry "that player chooses one of those creatures. ~ deals 5 damage to that creature, and the other can't block this turn" $
      Instructed
        [ picking (PlayerRef.HoldersOfBound Holder.Controller Hop.Itself (slot "target" :| [slot "target2"])) HowMany.one Zone.Battlefield (Filter.And [Filter.HasCardType CardType.Creature, Filter.Or [Filter.IsBound (slot "target"), Filter.IsBound (slot "target2")]]) (slot "chosen"),
          dealing (ObjectRef.InSlot (slot "chosen")) (Quantity.Literal 5),
          Effect.Prohibit (Prohibit.MkProhibit Prohibition.Block Duration.UntilEndOfTurn (RestrictedCreatures.Named (ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.Or [Filter.IsBound (slot "target"), Filter.IsBound (slot "target2")], Filter.Not (Filter.IsBound (slot "chosen"))]))))
        ],
    entry "the first player may return a creature card from their graveyard to their hand" $
      Told
        [ (clause [moving Zone.Hand (buried (Chooser.BoundInSlot (slot "thatPlayer")) (ZoneScope.InSlot (slot "thatPlayer")) HowMany.one (Filter.HasCardType CardType.Creature)) Nothing LibraryPlacement.defaultValue]) {Clause.optionality = Optionality.Optional (PlayerRef.InSlot (slot "thatPlayer")) MayPass.AllSeatsFirst}
        ],
    entry "the first player may reveal cards from the top of their library until they reveal a creature card. if the first player does, that player puts that card onto the battlefield and all other cards revealed this way into their graveyard" $
      Told
        [ (clause [Effect.Reveal (Reveal.MkReveal (ObjectRef.TopOfLibraryUntil (TopOfLibraryUntil.MkTopOfLibraryUntil {TopOfLibraryUntil.player = PlayerRef.InSlot (slot "thatPlayer"), TopOfLibraryUntil.filter = Filter.HasCardType CardType.Creature, TopOfLibraryUntil.weight = Quantity.Literal 1, TopOfLibraryUntil.count = Quantity.Literal 1, TopOfLibraryUntil.cap = Nothing, TopOfLibraryUntil.deck = Nothing, TopOfLibraryUntil.end = LibraryPosition.Top})) (Just (slot "revealed")) Nothing)]) {Clause.optionality = Optionality.Optional (PlayerRef.InSlot (slot "thatPlayer")) MayPass.AllSeatsFirst},
          clause [placing (those (slot "revealed") (Filter.HasCardType CardType.Creature)) Zone.Battlefield Nothing (EntryRiders.defaultValue {EntryRiders.under = EntryController.Instructed (PlayerRef.InSlot (slot "thatPlayer"))})],
          clause [moving Zone.Graveyard (those (slot "revealed") (Filter.Not (Filter.HasCardType CardType.Creature))) Nothing LibraryPlacement.defaultValue]
        ],
    entry "they shuffle each nonland permanent they control into its owner's library" $
      Instructed
        [ Effect.ShuffleIntoLibrary (ShuffleIntoLibrary.MkShuffleIntoLibrary Nothing (ObjectRef.EachMatching (Filter.And [Filter.Not (Filter.HasCardType CardType.Land), Filter.HeldByBound Holder.Controller (slot "target")])) Nothing)
        ],
    entry "secretly choose a creature or planeswalker that player controls. that player sacrifices a creature or planeswalker of their choice, then sacrifices the chosen permanent" $
      let target = slot "target"
          either_ = Filter.Or [Filter.HasCardType CardType.Creature, Filter.HasCardType CardType.Planeswalker]
       in Instructed
            [ Effect.ChoosePermanents ((choice you HowMany.one Zone.Battlefield (Filter.And [either_, Filter.HeldByBound Holder.Controller target]) chosen) {ChoosePermanents.secret = True}),
              Effect.PlayerSacrifices PlayerSacrifices.MkPlayerSacrifices {PlayerSacrifices.players = PlayerRef.InSlot target, PlayerSacrifices.who = Nothing, PlayerSacrifices.filter = either_, PlayerSacrifices.also = [], PlayerSacrifices.quantity = Quantity.Literal 1, PlayerSacrifices.permanents = Nothing, PlayerSacrifices.buried = Nothing, PlayerSacrifices.selection = CardSelection.ByChoice},
              sacrificing (ObjectRef.InSlot chosen)
            ],
    -- The Vehicle may be no creature by then.
    entry "at the beginning of the next end step, sacrifice that vehicle. when you sacrifice a creature this way, it deals damage equal to its power to any target" $
      let sacrificed = slot "sacrificed"
          power = Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot sacrificed (Quantity.Measure Measure.Power))
          endStep = TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Ending EndingStep.EndStep) Nothing (TurnScope.PlayersTurn anyone))
          anyone = PlayerRef.Relative PlayerRelation.AnyPlayer
          harm = case dealing (ObjectRef.InSlot (slot "target")) power of
            Effect.DealDamage d -> Effect.DealDamage d {DealDamage.dealer = Just sacrificed}
            e -> e
          anything = Map.singleton (slot "target") (TargetSlot.required Pool.AnyTarget Nothing)
          single mode = (Reflexive.taking []) {Modal.modes = Seq.singleton mode}
          harming = single Mode.MkMode {Mode.clauses = Seq.singleton (clause [harm]), Mode.targetSlots = anything}
          ending = single Mode.MkMode {Mode.clauses = Seq.fromList [clause [sacrificingThat], (clause [Reflexive.arm harming]) {Clause.condition = Just wasCreature}], Mode.targetSlots = Map.empty}
          sacrificingThat = Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect (ObjectRef.InSlot crewed) Sacrificer.EffectController Nothing (Just sacrificed))
          crewed = slot "thatCrewedOrSaddled"
          wasCreature = least 1 (Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound sacrificed, Count.filter = Filter.HasCardType CardType.Creature, Count.aggregation = Aggregation.Members})
       in Instructed [Reflexive.delay ((Onset.Immediately, Nothing), endStep) Nothing ending],
    aiming [(slot "target", TargetSlot.required Pool.Players (Just (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent))))] "you and target opponent each secretly choose a creature that player controls. then those choices are revealed, and that player sacrifices those creatures" $
      Instructed
        [ Effect.ChoosePermanents ((choice you HowMany.one Zone.Battlefield (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldByBound Holder.Controller (slot "target")]) (slot "yours")) {ChoosePermanents.secret = True}),
          Effect.ChoosePermanents ((choice (PlayerRef.InSlot (slot "target")) HowMany.one Zone.Battlefield (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldByBound Holder.Controller (slot "target")]) (slot "theirs")) {ChoosePermanents.secret = True}),
          sacrificing (ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.Or [Filter.IsBound (slot "yours"), Filter.IsBound (slot "theirs")]]))
        ],
    aiming [(slot "target", TargetSlot.required Pool.Creatures (Just (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)))), (slot "target2", (TargetSlot.required Pool.Creatures Nothing) {TargetSlot.chooser = Just (SlotChooser.MkSlotChooser (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (slot "target")) Nothing)})] "you choose target creature an opponent controls, and that opponent chooses target creature. flip a coin. if you win the flip, destroy the creature you chose. if you lose the flip, destroy the creature your opponent chose" $
      Told
        [ clause [Effect.FlipCoin (FlipCoin.MkFlipCoin {FlipCoin.count = FlipCount.Coins (Quantity.Literal 1), FlipCoin.reading = CoinReading.Wins, FlipCoin.slot = slot "flip", FlipCoin.misses = Nothing, FlipCoin.flipper = you, FlipCoin.each = Nothing})],
          (clause [destroying (ObjectRef.InSlot (slot "target"))]) {Clause.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.InSlot (slot "flip")) Comparison.Exactly (Quantity.Literal 1)))},
          (clause [destroying (ObjectRef.InSlot (slot "target2"))]) {Clause.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.InSlot (slot "flip")) Comparison.Exactly (Quantity.Literal 0)))}
        ],
    aiming [(slot "target", (TargetSlot.required Pool.Creatures (Just (Filter.HeldByBound Holder.Controller (slot "modeChooser")))) {TargetSlot.count = SlotCount.Printed (TargetCount.MkTargetCount 0 (Just 2))})] "you destroy up to two target creatures that player controls. they can't be regenerated. that player draws up to three cards" $
      Instructed
        [ Effect.Destroy (Destroy.MkDestroy {Destroy.ref = ObjectRef.InSlot (slot "target"), Destroy.regenerability = Regenerability.CantBeRegenerated, Destroy.slot = Nothing, Destroy.buried = Nothing, Destroy.permanents = Nothing}),
          Effect.ChooseNumber (ChooseNumber.MkChooseNumber {ChooseNumber.slot = slot "number", ChooseNumber.least = 0, ChooseNumber.upTo = Just (Quantity.Literal 3), ChooseNumber.chooser = PlayerRef.InSlot (slot "modeChooser"), ChooseNumber.selection = CardSelection.ByChoice}),
          drawing (PlayerRef.InSlot (slot "modeChooser")) (Quantity.InSlot (slot "number"))
        ],
    aiming [(slot "target", TargetSlot.required (Pool.CardsInGraveyard (ZoneScope.InSlot (slot "thatPlayer"))) (Just (Filter.Or [Filter.HasCardType CardType.Artifact, Filter.HasCardType CardType.Battle, Filter.HasCardType CardType.Creature, Filter.HasCardType CardType.Enchantment, Filter.HasCardType CardType.Land, Filter.HasCardType CardType.Planeswalker])))] "you may have that player return target permanent card from their graveyard to their hand. if you do, that player chooses a permanent card in your graveyard, then you put it onto the battlefield under your control" $
      Told
        [ (clause [moving Zone.Hand (ObjectRef.InSlot (slot "target")) (Just Zone.Graveyard) LibraryPlacement.defaultValue]) {Clause.optionality = Optionality.Optional you MayPass.AllSeatsFirst},
          (clause [moving Zone.Battlefield (buried (Chooser.BoundInSlot (slot "thatPlayer")) (ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You)) HowMany.one (Filter.Or [Filter.HasCardType CardType.Artifact, Filter.HasCardType CardType.Battle, Filter.HasCardType CardType.Creature, Filter.HasCardType CardType.Enchantment, Filter.HasCardType CardType.Land, Filter.HasCardType CardType.Planeswalker])) Nothing LibraryPlacement.defaultValue]) {Clause.ifTaken = Just (IfTaken.AnyTaken (ClauseIndex.MkClauseIndex 0 :| []))}
        ],
    entry "you may search your library for exactly two cards not named ~ that have different names. if you do, reveal those cards. an opponent chooses one of them. put the chosen card into your hand and the other into your graveyard, then shuffle" $
      Told
        [ (clause [Effect.Search searching {Search.quantity = Just (Quantity.Literal 2), Search.filter = Filter.Not (Filter.HasName (CardName.MkCardName (Text.pack "Burning-Rune Demon"))), Search.destination = SearchDestination.Reveal, Search.slot = Just (slot "found"), Search.differentIn = Set.singleton DifferentIn.Names, Search.exactly = True}]) {Clause.optionality = Optionality.Optional you MayPass.AllSeatsFirst},
          (clause [moving Zone.Hand (ObjectRef.ChosenCardFromAmong ((amongst (slot "found") HowMany.one (Filter.And [])) {ChosenCardFromAmong.chooser = PlayerRef.Relative PlayerRelation.Opponent})) Nothing LibraryPlacement.defaultValue]) {Clause.ifTaken = Just (IfTaken.AnyTaken (ClauseIndex.MkClauseIndex 0 :| []))},
          (clause [moving Zone.Graveyard (ObjectRef.InSlot (slot "found")) Nothing LibraryPlacement.defaultValue, Effect.Shuffle you]) {Clause.ifTaken = Just (IfTaken.AnyTaken (ClauseIndex.MkClauseIndex 0 :| []))}
        ],
    entry "you put a +1/+1 counter on each creature you control and gain 4 life" $
      Instructed
        [ Effect.PutCounters (PutCounters.MkPutCounters {PutCounters.kind = CounterKind.PlusOnePlusOne, PutCounters.alternatives = [], PutCounters.quantity = Quantity.Literal 1, PutCounters.ref = ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, yours]), PutCounters.totalAtMost = Nothing, PutCounters.slot = Nothing, PutCounters.putter = Nothing, PutCounters.also = []}),
          Effect.GainLife (PlayerQuantity.MkPlayerQuantity you (Quantity.Literal 4))
        ],
    after [friends] "each friend puts a +1/+1 counter on each creature they control" $
      Instructed [loop (eachOf (PlayerRef.EachInSlot friends)) (slot "friend") False [growing (Quantity.Literal 1) (ObjectRef.EachMatching (creatureOf (slot "friend")))]],
    after [friends] "each foe chooses one untapped creature they control, then taps the rest" $
      let foes = eachOf (PlayerRef.EachPlayerExcept friends)
          kept = Filter.And [Filter.HasCardType CardType.Creature, Filter.Not Filter.IsTapped, Filter.HeldByBound Holder.Controller (slot "foe")]
          others = Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldByBound Holder.Controller (slot "tapping"), Filter.Not (Filter.IsBound chosen)]
       in Instructed
            [ loop foes (slot "foe") False [picking (PlayerRef.InSlot (slot "foe")) HowMany.one Zone.Battlefield kept chosen],
              loop foes (slot "tapping") False [Effect.Tap (Tap.MkTap (ObjectRef.EachMatching others) Nothing Nothing)]
            ],
    after [friends] "each friend creates a token that's a copy of a creature they control" $
      let friend = slot "friend"
          original = slot "copied"
       in Instructed
            [ loop
                (eachOf (PlayerRef.EachInSlot friends))
                friend
                False
                [ picking (PlayerRef.InSlot friend) HowMany.one Zone.Battlefield (creatureOf friend) original,
                  Effect.CreateCopy (copied (CopyOriginal.OfObject (ObjectRef.InSlot original)) (PlayerRef.InSlot friend))
                ]
            ],
    after [friends] "each foe returns a creature they control to its owner's hand" $
      let foe = slot "foe"
          bounced = slot "bounced"
       in Instructed
            [ loop
                (eachOf (PlayerRef.EachPlayerExcept friends))
                foe
                False
                [ picking (PlayerRef.InSlot foe) HowMany.one Zone.Battlefield (creatureOf foe) bounced,
                  moving Zone.Hand (ObjectRef.InSlot bounced) Nothing LibraryPlacement.defaultValue
                ]
            ],
    entry "for each creature that dealt damage to ~ this turn, destroy that creature unless its controller pays 2 life. a creature destroyed this way can't be regenerated" $
      let creature = slot "creature"
          price = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost []), Cost.components = [CostComponent.PayLife (CostAmount.Fixed 2)]}
          dealers = Filter.And [Filter.HasCardType CardType.Creature, Filter.DealtDamageTo DealtDamageTo.MkDealtDamageTo {DealtDamageTo.party = DamagedParty.Source, DealtDamageTo.kind = Nothing, DealtDamageTo.window = Lookback.ThisTurn, DealtDamageTo.dealer = Actor.Candidate}]
       in Instructed
            [ taxed (PlayerRef.HolderOfBound Holder.Controller Hop.Itself creature) (price :| []) $
                loop (ObjectRef.EachMatching dealers) creature False [Effect.Destroy Destroy.MkDestroy {Destroy.ref = ObjectRef.InSlot creature, Destroy.regenerability = Regenerability.CantBeRegenerated, Destroy.slot = Nothing, Destroy.buried = Nothing, Destroy.permanents = Nothing}]
            ],
    entry "for each player, ~ deals 1 damage to that player unless they pay {B} or {3}" $
      let player = slot "player"
          price symbol = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [symbol]), Cost.components = []}
       in Instructed
            [ taxed (PlayerRef.InSlot player) (price (ManaSymbol.OfType (ManaType.Colored Color.Black)) :| [price (ManaSymbol.Generic 3)]) $
                loop (eachOf (PlayerRef.Relative PlayerRelation.AnyPlayer)) player False [dealing (ObjectRef.InSlot player) (Quantity.Literal 1)]
            ],
    after [slot "shown"] "for each card type, you may exile a card of that type from among them. put the rest into your graveyard. you may cast a spell from among the exiled cards without paying its mana cost if you exiled four or more cards this way. then put the rest of the exiled cards into your hand" $
      let revealed = slot "shown"
          perType = (amongst revealed (HowMany.UpTo Nothing) (Filter.And [])) {ChosenCardFromAmong.onePer = Just (OnePer.CardType Nothing)}
          taken = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound exiled, Count.filter = Filter.And [], Count.aggregation = Aggregation.Members}
       in Told
            [ clause [placing (ObjectRef.ChosenCardFromAmong perType) Zone.Exile (Just exiled) EntryRiders.defaultValue],
              clause [moving Zone.Graveyard (ObjectRef.InSlot revealed) Nothing LibraryPlacement.defaultValue],
              (clause [Effect.OfferCast (freely (those exiled (Filter.And [])))]) {Clause.condition = Just (least 4 taken)},
              clause [moving Zone.Hand (ObjectRef.InSlot exiled) Nothing LibraryPlacement.defaultValue]
            ],
    entry "for each color, put a +1/+1 counter on a Dragon you control of that color. if you put +1/+1 counters on five Dragons this way, you win the game" $
      let dragon = slot "dragon"
          placed = slot "placed"
          hues = [(Color.White, slot "white"), (Color.Blue, slot "blue"), (Color.Black, slot "black"), (Color.Red, slot "red"), (Color.Green, slot "green")]
          pick (color, to) = Effect.ChoosePermanents (choice you HowMany.one Zone.Battlefield (Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Dragon), yours, Filter.HasColor color]) to) {ChoosePermanents.act = Just (PickedAct.PutCounter CounterKind.PlusOnePlusOne)}
          -- A Dragon of two colors may be picked for each.
          picked to = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound dragon, Count.filter = Filter.IsBound to, Count.aggregation = Aggregation.Members}
          times = Foldable.foldl1 (\a b -> Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus a b))) (fmap (picked . snd) hues)
          grown e = case e of
            Effect.PutCounters c -> Effect.PutCounters c {PutCounters.slot = Just placed}
            _ -> e
       in Told
            [ clause (fmap pick hues <> [loop (ObjectRef.EachMatching (Filter.Or (fmap (Filter.IsBound . snd) hues))) dragon False [grown (growing times (ObjectRef.InSlot dragon))]]),
              (clause [Effect.WinGame you]) {Clause.condition = Just (least 5 (Quantity.BoundCount placed))}
            ],
    entry "then, draw a card for each creature you control" $
      Instructed [drawing you (Quantity.Count (standing (Filter.And [Filter.HasCardType CardType.Creature, yours])))],
    entry "gain 3 life, draw three cards, and ~ deals 3 damage to each opponent" $
      Instructed
        [ Effect.GainLife (PlayerQuantity.MkPlayerQuantity you (Quantity.Literal 3)),
          drawing you (Quantity.Literal 3),
          dealing (eachOf (PlayerRef.Relative PlayerRelation.Opponent)) (Quantity.Literal 3)
        ],
    entry "draw a card for each tapped creature its controller controls" $
      let host = slot "host"
          controller = slot "controller"
       in Instructed
            [ holding host (ObjectRef.HostOfBound (HostOfBound.MkHostOfBound Target.selfSlot Nothing False)),
              Effect.BindPlayers BindPlayers.MkBindPlayers {BindPlayers.players = PlayerRef.HolderOfBound Holder.Controller Hop.Itself host, BindPlayers.slot = controller},
              drawing you (Quantity.Count (standing (Filter.And [Filter.HasCardType CardType.Creature, Filter.IsTapped, Filter.HeldByBound Holder.Controller controller])))
            ],
    entry "half that player's life total, rounded down" $
      Amount (halfOf Rounding.Down (Quantity.LifeTotal PlayerRef.Candidate)),
    entry "+3/+3 for each opponent whose life total is less than half their starting life total" $
      let thrice = Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal 3) halfDead))
       in Resized (ModifyPowerToughness.MkModifyPowerToughness thrice thrice),
    entry "an opponent's life total is less than half their starting life total" (Asked (least 1 halfDead)),
    entry "choose an opponent who controls more lands than you. search your library for a number of Plains cards equal to the difference, reveal those cards, put one of them onto the battlefield tapped and the rest into your hand, then shuffle" $
      let opponent = slot "opponent"
          found = slot "found"
          put = slot "put"
          land = Filter.HasCardType CardType.Land
          lands whose = Quantity.Count (standing (Filter.And [land, whose]))
          surplus = less (lands (Filter.HeldByBound Holder.Controller opponent)) (lands yours)
       in Told
            [ clause [Effect.ChoosePlayer (ChoosePlayer.MkChoosePlayer {ChoosePlayer.scope = PlayerScope.Related PlayerRelation.Opponent, ChoosePlayer.who = Just (Filter.Controls (ControlMargin.MoreThanYou 1) land), ChoosePlayer.slot = opponent, ChoosePlayer.excluding = Nothing, ChoosePlayer.attaching = Nothing, ChoosePlayer.linked = False, ChoosePlayer.secret = False, ChoosePlayer.chooser = you, ChoosePlayer.perspective = you})],
              clause [Effect.Search searching {Search.quantity = Just surplus, Search.filter = Filter.HasSubtype (Subtype.Listed ListedSubtype.Plains), Search.destination = SearchDestination.Reveal, Search.slot = Just found}],
              clause [placing (ObjectRef.ChosenCardFromAmong (amongst found HowMany.one (Filter.And []))) Zone.Battlefield (Just put) EntryRiders.defaultValue {EntryRiders.tapped = TapState.Tapped}],
              (clause [moving Zone.Hand (ObjectRef.InSlot found) Nothing LibraryPlacement.defaultValue]) {Clause.condition = Just (least 1 (Quantity.WasBound put))},
              clause [Effect.Shuffle you]
            ],
    entry "if its controller has more than four cards in hand, they exile cards from their hand equal to the difference" $
      let held = Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Hand targetsController), Count.filter = Filter.And [], Count.aggregation = Aggregation.Members}
          excess = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus held (Quantity.Literal (-4))))
       in Instructed [moving Zone.Exile (ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = targetsController, ChosenCardInHand.filter = Filter.And [], ChosenCardInHand.count = HowMany.Exactly excess, ChosenCardInHand.onePer = Nothing}) Nothing LibraryPlacement.defaultValue],
    -- Heeding "exiled" would read it of the spell exiled first too.
    entry "~ deals damage to each opponent equal to the difference between that spell's mana value and that nonland card's mana value. you may cast that card without paying its mana cost" $
      let nonland = Filter.And [Filter.IsBound exiled, Filter.Not (Filter.HasCardType CardType.Land)]
          of_ aggregation = Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Exile (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = nonland, Count.aggregation = aggregation}
          cards = of_ (Aggregation.Total (Quantity.Measure Measure.ManaValue))
          spell = Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Trigger.castSpell (Quantity.Measure Measure.ManaValue))
          over a b = Quantity.Arithmetic (Arithmetic.NonNegative (less a b))
       in Told
            [ (clause [dealing (eachOf (PlayerRef.Relative PlayerRelation.Opponent)) (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (over spell cards) (over cards spell))))]) {Clause.condition = Just (least 1 (of_ Aggregation.Members))},
              clause [Effect.OfferCast (freely (those exiled (Filter.Not (Filter.HasCardType CardType.Land))))]
            ],
    -- CR 701.57c.
    after [slot "discovered"] "if the discovered card's mana value is less than 10, create a number of tapped Treasure tokens equal to the difference" $
      let discovered = slot "discovered"
          of_ f aggregation = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound discovered, Count.filter = f, Count.aggregation = aggregation}
          cheaper = Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.LessThan (Operand.Literal 10))
          short = less (Quantity.Literal 10) (of_ (Filter.And []) (Aggregation.Total (Quantity.Measure Measure.ManaValue)))
          hoard card = Effect.Create (created card) {Create.quantity = short, Create.riders = EntryRiders.defaultValue {EntryRiders.tapped = TapState.Tapped}}
       in Told [(clause (fmap hoard (Foldable.toList (lookup (Text.pack "Treasure") Predefined.tokens)))) {Clause.condition = Just (least 1 (of_ cheaper Aggregation.Members))}],
    -- Of two players, the greater total less the lesser is twice it less both.
    entry "you create an X/X colorless Horror artifact creature token, where X is the difference between those players' life totals" $
      let among aggregation = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverPlayers (PlayerRef.EachInSlot (slot "target")), Count.filter = Filter.And [], Count.aggregation = aggregation}
          life = Quantity.LifeTotal PlayerRef.Candidate
          greatest = among (Aggregation.Greatest life)
          apart = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus greatest (less greatest (among (Aggregation.Total life)))))
          line = TypeLine.MkTypeLine {TypeLine.supertypes = Set.empty, TypeLine.types = Set.fromList [CardType.Artifact, CardType.Creature], TypeLine.subtypes = [Subtype.Listed ListedSubtype.Horror]}
          horror = Oracle.Face.bare (CardName.MkCardName (Text.pack "Horror Token")) Nothing Nothing Set.empty line (Just (Power.MkPower apart)) (Just (Toughness.MkToughness apart)) Map.empty
       in Told [(clause [Effect.Create (created Card.MkCard {Card.synthetic = False, Card.unCard = False, Card.variant = Nothing, Card.layout = Layout.Normal, Card.faces = horror :| []})]) {Clause.condition = Just (least 2 (among Aggregation.Members))}],
    -- Asked of the card in exile, or of a library with no card to exile.
    after [exiled] "if it's a permanent card, you may put it onto the battlefield under your control. if you don't, create a 1/1 blue Fish creature token" $
      let held fs = least 1 (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Exile (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.And (Filter.IsBound exiled : fs)) Aggregation.Members))
          lasting = Filter.Or (fmap Filter.HasCardType [CardType.Artifact, CardType.Battle, CardType.Creature, CardType.Enchantment, CardType.Land, CardType.Planeswalker])
          line = TypeLine.MkTypeLine {TypeLine.supertypes = Set.empty, TypeLine.types = Set.singleton CardType.Creature, TypeLine.subtypes = [Subtype.Listed ListedSubtype.Fish]}
          fish = Oracle.Face.bare (CardName.MkCardName (Text.pack "Fish Token")) Nothing Nothing (Set.singleton Color.Blue) line (Just (Power.MkPower (Quantity.Literal 1))) (Just (Toughness.MkToughness (Quantity.Literal 1))) Map.empty
          none = Condition.Compares (Compares.MkCompares (Quantity.WasBound exiled) Comparison.Exactly (Quantity.Literal 0))
       in Told
            [ (clause [moving Zone.Battlefield (ObjectRef.InSlot exiled) Nothing LibraryPlacement.defaultValue]) {Clause.condition = Just (held [lasting]), Clause.optionality = Optionality.Optional you MayPass.AllSeatsFirst},
              (clause [Effect.Create (created Card.MkCard {Card.synthetic = False, Card.unCard = False, Card.variant = Nothing, Card.layout = Layout.Normal, Card.faces = fish :| []})]) {Clause.condition = Just (Condition.Any [held [], none])}
            ],
    -- The color ahead of the size.
    entry "create a white 2/2 Cat creature token with flying" $
      let line = TypeLine.MkTypeLine {TypeLine.supertypes = Set.empty, TypeLine.types = Set.singleton CardType.Creature, TypeLine.subtypes = [Subtype.Listed ListedSubtype.Cat]}
          cat = Oracle.Face.bare (CardName.MkCardName (Text.pack "Cat Token")) Nothing Nothing (Set.singleton Color.White) line (Just (Power.MkPower (Quantity.Literal 2))) (Just (Toughness.MkToughness (Quantity.Literal 2))) (Map.singleton Keyword.Flying 1)
       in Instructed [Effect.Create (created Card.MkCard {Card.synthetic = False, Card.unCard = False, Card.variant = Nothing, Card.layout = Layout.Normal, Card.faces = cat :| []})],
    entry "put a creature card you own with lesser mana value from your hand or from the command zone onto the battlefield" $
      let cheaper = Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.LessThan (Operand.OfBound (BoundMeasure.MkBoundMeasure (slot "thatDepartedPermanent") Measure.ManaValue)))
          kin = (anyOne (Filter.And [Filter.IsCard, Filter.HasCardType CardType.Creature, owned, cheaper])) {ChosenPermanents.zone = Zone.Command, ChosenPermanents.ownZones = Set.singleton Zone.Hand}
       in Instructed [placing (ObjectRef.ChosenPermanents kin) Zone.Battlefield (Just (slot "returned")) EntryRiders.defaultValue],
    -- CR 608.2h: its power is looked at before it leaves.
    entry "return another creature you control to its owner's hand, then put a number of +1/+1 counters equal to that creature's power on ~" $
      let returned = slot "returned"
          power = slot "power"
       in Instructed
            [ picking you HowMany.one Zone.Battlefield (Filter.And [Filter.Not Filter.IsSource, Filter.HasCardType CardType.Creature, yours]) returned,
              Effect.BindAmount (BindAmount.MkBindAmount (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot returned (Quantity.Measure Measure.Power))) power),
              moving Zone.Hand (ObjectRef.InSlot returned) Nothing LibraryPlacement.defaultValue,
              growing (Quantity.InSlot power) (ObjectRef.InSlot Target.selfSlot)
            ],
    entry "that are Oozes or are named ~" (Described (Filter.Or [Filter.HasSubtype (Subtype.Listed ListedSubtype.Ooze), Filter.HasName (CardName.MkCardName (Text.pack "Slime Against Humanity"))])),
    -- Whether any was there to remove, which what mana it could make is told by (CR
    -- 106.7).
    entry "remove all flood counters from ~. if no counters were removed this way, put a flood counter on ~ and draw a card. otherwise, add {C}{G}{U}" $
      let flood = CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "flood"))
          first = ClauseIndex.MkClauseIndex 0 :| []
       in Told
            [ clause [Effect.RemoveCounters RemoveCounters.MkRemoveCounters {RemoveCounters.kind = flood, RemoveCounters.quantity = Quantity.ObjectCounters flood, RemoveCounters.ref = ObjectRef.InSlot Target.selfSlot, RemoveCounters.tally = Nothing}],
              (clause [tallying flood (Quantity.Literal 1) (ObjectRef.InSlot Target.selfSlot), drawing you (Quantity.Literal 1)]) {Clause.ifTaken = Just (IfTaken.NoneTaken first)},
              (clause (fmap adding [ManaType.Colorless, ManaType.Colored Color.Green, ManaType.Colored Color.Blue])) {Clause.ifTaken = Just (IfTaken.AnyTaken first)}
            ],
    -- Counted though it can't have counters put on it, by scenario
    -- bounding-felidar-gains-a-life-for-a-creature-that-can-t-have-counters.
    entry "put a +1/+1 counter on each other creature you control. you gain 1 life for each of those creatures" $
      Instructed
        [ Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.EachMatching (Filter.And [Filter.Not Filter.IsSource, Filter.HasCardType CardType.Creature, yours]), BindObjects.slot = slot "those", BindObjects.act = Nothing},
          tallying CounterKind.PlusOnePlusOne (Quantity.Literal 1) (ObjectRef.InSlot (slot "those")),
          Effect.GainLife (PlayerQuantity.MkPlayerQuantity you (Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound (slot "those"), Count.filter = Filter.And [], Count.aggregation = Aggregation.Members}))
        ],
    -- CR 121.2b: how many are drawn is not known as the removal is offered.
    entry "you may remove up to three stun counters from among all permanents. draw cards equal to the number of stun counters removed this way" $
      Told
        [ (clause [Effect.RemoveCountersAmong RemoveCountersAmong.MkRemoveCountersAmong {RemoveCountersAmong.count = RemovalCount.UpTo (Quantity.Literal 3), RemoveCountersAmong.from = ObjectRef.EachMatching (Filter.And []), RemoveCountersAmong.kind = WhichCounters.OfKind CounterKind.Stun, RemoveCountersAmong.tally = Just (slot "removed"), RemoveCountersAmong.removers = Nothing}]) {Clause.optionality = Optionality.Optional you MayPass.AllSeatsFirst},
          clause [drawing you (Quantity.InSlot (slot "removed"))]
        ],
    after [slot "removed"] "you draw cards and lose life equal to the number of counters removed this way" $
      Instructed [drawing you (Quantity.InSlot (slot "removed")), Effect.LoseLife LifeLoss.MkLifeLoss {LifeLoss.player = you, LifeLoss.quantity = Quantity.InSlot (slot "removed"), LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing}],
    after [slot "shown"] "put it onto the battlefield with a manifestation counter on it. that permanent is an enchantment in addition to its other types" $
      Instructed
        [ placing (ObjectRef.InSlot (slot "shown")) Zone.Battlefield Nothing $
            EntryRiders.defaultValue
              { EntryRiders.counters = Map.singleton (EntryCounter.unconditional (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "manifestation")))) (Quantity.Literal 1),
                EntryRiders.characteristics = Seq.singleton (Modification.CardType ChangeMode.InAddition CardType.Enchantment)
              }
        ],
    entry "double the number of each kind of counter on each Spider and legendary creature you control" $
      let each = slot "creature"
          kinds = Filter.And [Filter.HasCardType CardType.Creature, Filter.Or [Filter.HasSubtype (Subtype.Listed ListedSubtype.Spider), Filter.HasSupertype (Supertype.Listed ListedSupertype.Legendary)], yours]
       in Instructed [loop (ObjectRef.EachMatching kinds) each False [Effect.PutCountersFrom PutCountersFrom.MkPutCountersFrom {PutCountersFrom.from = each, PutCountersFrom.kind = Nothing, PutCountersFrom.ref = ObjectRef.InSlot each, PutCountersFrom.putter = Nothing}]],
    entry "that creature has base power and toughness 3/1 and has flying for as long as it has a feather counter on it" $
      let feathered = Filter.And [Filter.IsBound (slot "target"), bearing (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "feather")))]
          there = least 1 (Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = feathered, Count.aggregation = Aggregation.Members})
          changed m = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.ForAsLongAs there WhileLimit.Unlimited, ModifyTarget.modification = m, ModifyTarget.ref = ObjectRef.InSlot (slot "target"), ModifyTarget.each = Nothing}
       in Instructed [changed (Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness (Just (Quantity.Literal 3)) (Just (Quantity.Literal 1)))), changed (Modification.GainKeyword Keyword.Flying)],
    after [slot "token"] "for each kind of counter among creatures you control, put a counter of that kind on either of those tokens" $
      Instructed
        [ Effect.PutCounterOfEachKind
            PutCounterOfEachKind.MkPutCounterOfEachKind
              { PutCounterOfEachKind.among = CounterKindsFrom.KindsOn (ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, yours])),
                PutCounterOfEachKind.kinds = KindsPut.Every,
                PutCounterOfEachKind.onlyLacking = False,
                PutCounterOfEachKind.ref = ObjectRef.OneAmong CardSelection.ByChoice (ObjectRef.InSlot (slot "token")),
                PutCounterOfEachKind.tally = Nothing
              }
        ],
    entry "for each non-Saga permanent, choose a counter on it. you may put an additional counter of that kind on that permanent" $
      case loop (ObjectRef.EachMatching (Filter.And [Filter.Not (Filter.HasSubtype (Subtype.Listed ListedSubtype.Saga)), Filter.HasCountersOfAnyKind])) permanent False [Effect.Proliferate (Just (AnotherCounter.ChosenKind (SlotStep.MkSlotStep permanent KindStep.Another)))] of
        Effect.ForEach f -> Instructed [Effect.ForEach f {ForEach.members = LoopMembers.AnyNumber}]
        e -> Instructed [e],
    entry "choose a kind of counter at random that ~ doesn't have on it from among flying, first strike, deathtouch, hexproof, lifelink, menace, reach, trample, vigilance, and +1/+1. put a counter of that kind on ~" $
      let kinds = fmap CounterKind.Keyword [Keyword.Flying, Keyword.FirstStrike, Keyword.Deathtouch, Keyword.Hexproof Nothing, Keyword.Lifelink, Keyword.Menace, Keyword.Reach, Keyword.Trample, Keyword.Vigilance] <> [CounterKind.PlusOnePlusOne]
          lacking kind = Condition.Compares (Compares.MkCompares (Quantity.ObjectCounters kind) Comparison.Exactly (Quantity.Literal 0))
          one n kind = (clause [tallying kind (Quantity.Literal 1) (ObjectRef.InSlot Target.selfSlot)]) {Clause.condition = Just (lacking kind), Clause.orElse = Just (exclusive CardSelection.AtRandom (Foldable.length kinds) n)}
       in Told (zipWith one [0 ..] kinds),
    entry "if that permanent or card has a time counter on it, you may remove a time counter from it or put another time counter on it" $
      let aimed = ObjectRef.InSlot (slot "target")
          either_ n e = (clause [e]) {Clause.condition = Just (ofTarget (bearing CounterKind.Time)), Clause.optionality = Optionality.Optional you MayPass.AllSeatsFirst, Clause.orElse = Just (exclusive CardSelection.ByChoice 2 n)}
       in Told
            [ either_ 0 (Effect.RemoveCounters RemoveCounters.MkRemoveCounters {RemoveCounters.kind = CounterKind.Time, RemoveCounters.quantity = Quantity.Literal 1, RemoveCounters.ref = aimed, RemoveCounters.tally = Nothing}),
              either_ 1 (tallying CounterKind.Time (Quantity.Literal 1) aimed)
            ],
    entry "choose a suspended card you own and remove that many time counters from it" $
      Instructed
        [ Effect.ChoosePermanents (choice you HowMany.one Zone.Exile (Filter.And [Filter.HasKeywordFamily KeywordFamily.Suspend, bearing CounterKind.Time, owned]) chosen),
          Effect.RemoveCounters RemoveCounters.MkRemoveCounters {RemoveCounters.kind = CounterKind.Time, RemoveCounters.quantity = Quantity.InSlot Target.thatMuchSlot, RemoveCounters.ref = ObjectRef.InSlot chosen, RemoveCounters.tally = Nothing}
        ],
    entry "put the same number of each kind of counter on that creature" (Instructed [Effect.PutCountersFrom PutCountersFrom.MkPutCountersFrom {PutCountersFrom.from = Target.selfSlot, PutCountersFrom.kind = Nothing, PutCountersFrom.ref = ObjectRef.InSlot Target.becameSlot, PutCountersFrom.putter = Nothing}]),
    aiming [(slot "target", (TargetSlot.required Pool.Creatures (Just (Filter.Not Filter.IsSource))) {TargetSlot.count = SlotCount.Printed (TargetCount.upTo 1)})] "put one of each of those kinds of counters on up to one other target creature" $
      Instructed
        [ Effect.PutCounterOfEachKind
            PutCounterOfEachKind.MkPutCounterOfEachKind
              { PutCounterOfEachKind.among = CounterKindsFrom.KindsBound (slot "thoseKinds"),
                PutCounterOfEachKind.kinds = KindsPut.Every,
                PutCounterOfEachKind.onlyLacking = False,
                PutCounterOfEachKind.ref = ObjectRef.InSlot (slot "target"),
                PutCounterOfEachKind.tally = Nothing
              }
        ],
    entry "an opponent puts one or more counters on a creature they control" . Happens $
      TriggerCondition.CountersChange
        CounterTrigger.MkCounterTrigger
          { CounterTrigger.kind = Right WhichCounters.OfAnyKind,
            CounterTrigger.motion = CounterMotion.Put PlayerRelation.Opponent,
            CounterTrigger.holder = CounterHolder.Permanent (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldByBound Holder.Controller (slot "thatPutter")]) Nothing,
            CounterTrigger.threshold = Nothing,
            CounterTrigger.grouping = CounterGrouping.EachPermanent,
            CounterTrigger.frequency = TriggerFrequency.EveryTime,
            CounterTrigger.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)
          },
    entry "they put the same number and kind of counters on ~" (Instructed [Effect.PutCountersFrom PutCountersFrom.MkPutCountersFrom {PutCountersFrom.from = slot "thoseKinds", PutCountersFrom.kind = Nothing, PutCountersFrom.ref = ObjectRef.InSlot Target.selfSlot, PutCountersFrom.putter = Just (PlayerRef.InSlot (slot "thatPutter"))}]),
    -- CR 607.2a.
    entry "all cards exiled with ~ share a card type" . Asked . Condition.Compares $
      Compares.MkCompares (piled (Aggregation.MostSharing (Trait.CardType Nothing)) []) Comparison.Exactly (piled Aggregation.Members []),
    entry "they exile a nonland card from their graveyard" $
      Instructed [moving Zone.Exile (buried (Chooser.BoundInSlot (slot "target")) (ZoneScope.InSlot (slot "target")) HowMany.one (Filter.Not (Filter.HasCardType CardType.Land))) Nothing LibraryPlacement.defaultValue],
    entry "a nonland permanent an opponent owns enters the battlefield under your control" . Happens . TriggerCondition.Enters . EntersTrigger.matching $
      Filter.And [Filter.Not (Filter.HasCardType CardType.Land), Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.Opponent), yours],
    entry "they lose life equal to its mana value" $
      Instructed [Effect.LoseLife LifeLoss.MkLifeLoss {LifeLoss.player = PlayerRef.HolderOfBound Holder.Owner Hop.Itself Target.becameSlot, LifeLoss.quantity = Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Target.becameSlot (Quantity.Measure Measure.ManaValue)), LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing}],
    entry "players can't play nonbasic lands with the same name as a nontoken permanent" $
      Governed
        PlayerStaticAbility.MkPlayerStaticAbility
          { PlayerStaticAbility.scope = PlayerScope.Related PlayerRelation.AnyPlayer,
            PlayerStaticAbility.condition = Nothing,
            PlayerStaticAbility.functionsFrom = Set.empty,
            PlayerStaticAbility.name = Nothing,
            PlayerStaticAbility.effect =
              PlayerEffect.CantPlayLands $
                Filter.And [Filter.Not (Filter.HasSupertype (Supertype.Listed ListedSupertype.Basic)), Filter.Shares Trait.Name (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.Not Filter.IsToken))]
          },
    entry "~ and each other creature with the same name as it get +3/+3 until end of turn" $
      let alike = Filter.Or [Filter.IsBound Target.selfSlot, Filter.Shares Trait.Name (Anchor.Bound Nothing Target.selfSlot)]
       in Instructed [Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Literal 3) (Quantity.Literal 3)), ModifyTarget.ref = ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.IsInZone Zone.Battlefield, alike]), ModifyTarget.each = Nothing}],
    entry "choose a card at random in your graveyard. if it's a creature card, put it onto the battlefield. otherwise, put it into your hand" $
      let creature = Filter.HasCardType CardType.Creature
          is f = Just (least 1 (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Graveyard you)) (Filter.And [Filter.IsBound chosen, f]) Aggregation.Members)))
          put zone = moving zone (ObjectRef.InSlot chosen) Nothing LibraryPlacement.defaultValue
       in Told
            [ clause [looking chosen (blindly (ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You)) (Filter.And []))],
              (clause [put Zone.Battlefield]) {Clause.condition = is creature},
              (clause [put Zone.Hand]) {Clause.condition = is (Filter.Not creature)}
            ],
    aiming [(slot "target", TargetSlot.required Pool.Players (Just (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent))))] "choose a creature card at random from target opponent's graveyard. put that card onto the battlefield under your control" $
      Instructed [moving Zone.Battlefield (blindly (ZoneScope.InSlot (slot "target")) (Filter.HasCardType CardType.Creature)) Nothing LibraryPlacement.defaultValue],
    entry "each player turns face up all cards they own exiled with ~, then puts all permanent cards among them onto the battlefield" $
      let kinds = fmap Filter.HasCardType [CardType.Artifact, CardType.Battle, CardType.Creature, CardType.Enchantment, CardType.Land, CardType.Planeswalker]
       in Instructed
            [ Effect.TurnFaceUp (exiledWith Nothing),
              placing (exiledWith (Just (Filter.Or kinds))) Zone.Battlefield Nothing EntryRiders.defaultValue {EntryRiders.under = EntryController.EachOwner}
            ],
    entry "that creature's owner can't cast spells with the same name as that creature until your next turn" $
      Instructed
        [ Effect.AffectPlayers
            AffectPlayers.MkAffectPlayers
              { AffectPlayers.duration = Duration.UntilNextTurnOf you,
                AffectPlayers.players = AffectedPlayers.Named (PlayerRef.HolderOfBound Holder.Owner Hop.Itself (slot "target")),
                AffectPlayers.effect = PlayerEffect.CantCastMatching (Filter.Shares Trait.Name (Anchor.Bound Nothing (slot "target"))) Nothing
              }
        ],
    entry "choose one of them at random. you may cast it without paying its mana cost" $
      Instructed [holding chosen (ObjectRef.OneAmong CardSelection.AtRandom (exiledWith Nothing)), Effect.OfferCast (freely (ObjectRef.InSlot chosen))],
    aiming [(slot "target", TargetSlot.required Pool.Players (Just (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent))))] "target opponent exiles a creature they control and their graveyard" $
      let creature = ObjectRef.ChosenPermanents (anyOne (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldByBound Holder.Controller (slot "target")])) {ChosenPermanents.chooser = PlayerRef.EachInSlot (slot "target")}
          grave = ObjectRef.EachCardInGraveyard EachCardInGraveyard.MkEachCardInGraveyard {EachCardInGraveyard.graveyards = ZoneScope.InSlot (slot "target"), EachCardInGraveyard.filter = Filter.And []}
       in Instructed [moving Zone.Exile (ObjectRef.AllOf (creature :| [grave])) Nothing LibraryPlacement.defaultValue],
    entry "turn the exiled card face up. if it's a creature card, you lose life equal to its mana value" $
      Told
        [ clause [Effect.TurnFaceUp (exiledWith Nothing)],
          (clause [Effect.LoseLife LifeLoss.MkLifeLoss {LifeLoss.player = you, LifeLoss.quantity = piled (Aggregation.Total (Quantity.Measure Measure.ManaValue)) [], LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing}]) {Clause.condition = Just (least 1 (piled Aggregation.Members [Filter.HasCardType CardType.Creature]))}
        ],
    entry "you may put the exiled card onto the battlefield if it's a creature card. if you don't put it onto the battlefield, put it into its owner's hand" $
      Told
        [ (clause [moving Zone.Battlefield (exiledWith (Just (Filter.Not (Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery])))) Nothing LibraryPlacement.defaultValue]) {Clause.optionality = Optionality.Optional you MayPass.AllSeatsFirst, Clause.condition = Just (least 1 (piled Aggregation.Members [Filter.HasCardType CardType.Creature]))},
          clause [moving Zone.Hand (exiledWith Nothing) Nothing LibraryPlacement.defaultValue]
        ],
    entry "for each Aura attached to you, attach it to an opponent of your choice" $
      let aura = slot "aura"
          worn = Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura), Filter.IsAttachedTo (Anchor.Bound Nothing Target.youSlot)]
       in Instructed
            [ loop
                (ObjectRef.EachMatching worn)
                aura
                False
                [ Effect.ChoosePlayer ChoosePlayer.MkChoosePlayer {ChoosePlayer.scope = PlayerScope.Related PlayerRelation.Opponent, ChoosePlayer.who = Nothing, ChoosePlayer.slot = slot "opponent", ChoosePlayer.excluding = Nothing, ChoosePlayer.attaching = Just aura, ChoosePlayer.linked = False, ChoosePlayer.secret = False, ChoosePlayer.chooser = you, ChoosePlayer.perspective = you},
                  Effect.AttachBound (AttachBound.MkAttachBound aura (slot "opponent"))
                ]
            ],
    -- One hand after another, so that each is that player's own.
    entry "each opponent reveals their hand. for each opponent, exile a creature card they revealed this way until ~ leaves the battlefield" $
      let player = slot "player"
          hand = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = ZoneScope.InSlot player, EachCardInHiddenZone.filter = Nothing}
          taking e = case e of
            Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.duration = Just (MoveDuration.UntilLeavesTheBattlefield Nothing)}
            _ -> e
       in Instructed
            [ loop
                (eachOf (PlayerRef.Relative PlayerRelation.Opponent))
                player
                False
                [ Effect.Reveal Reveal.MkReveal {Reveal.ref = hand, Reveal.slot = Just (slot "revealed"), Reveal.revealer = Nothing},
                  taking (moving Zone.Exile (ObjectRef.ChosenCardFromAmong (amongst (slot "revealed") HowMany.one (Filter.HasCardType CardType.Creature))) Nothing LibraryPlacement.defaultValue)
                ]
            ],
    entry "it enters with an additional +1/+1 counter on it and gains hexproof until your next turn" $
      Instructed
        [ Effect.Replace
            Replace.MkReplace
              { Replace.duration = Duration.Indefinite,
                Replace.uses = Uses.Once,
                Replace.origin = ReplacementOrigin.Other,
                Replace.condition = Nothing,
                Replace.effect = ReplacementEffect.EntryR (EntryR.MkEntryR (Filter.IsBound Trigger.castSpell) (EntryRewrite.WithCounters (WithCounters.one CounterKind.PlusOnePlusOne (Quantity.Literal 1))))
              },
          Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilNextTurnOf you, ModifyTarget.modification = Modification.GainKeyword (Keyword.Hexproof Nothing), ModifyTarget.ref = ObjectRef.InSlot Trigger.castSpell, ModifyTarget.each = Nothing}
        ],
    entry "search your library for a Curse card that doesn't have the same name as a Curse attached to enchanted player, put it onto the battlefield attached to that player, then shuffle" $
      let player = slot "enchantedPlayer"
          curse = Filter.HasSubtype (Subtype.Listed ListedSubtype.Curse)
          worn = Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.And [curse, Filter.IsAttachedTo (Anchor.Bound Nothing player)])
       in Instructed
            [ Effect.BindPlayers (BindPlayers.MkBindPlayers (PlayerRef.PlayerHostOfBound Target.selfSlot) player),
              Effect.Search searching {Search.filter = Filter.And [curse, Filter.Not (Filter.Shares Trait.Name worn)], Search.destination = SearchDestination.BattlefieldAttached, Search.subject = Just player}
            ],
    entry "for each creature attacking you or a planeswalker you control, create a token that's a copy of that creature and that's blocking that creature" $
      let attacker = slot "attacker"
          assailants = Filter.And [Filter.HasCardType CardType.Creature, Filter.Or [Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.You), Filter.IsAttackingPlaneswalker PlayerRelation.You]]
          facing = EntryRiders.defaultValue {EntryRiders.blocking = Just (EntryBlock.Specified attacker)}
       in Instructed [loop (ObjectRef.EachMatching assailants) attacker False [Effect.CreateCopy (copied (CopyOriginal.OfObject (ObjectRef.InSlot attacker)) you) {CreateCopy.riders = facing, CreateCopy.slot = Just (slot "token")}]],
    -- CR 509.1h.
    entry "remove ~ from combat and it can't block this turn. creatures it was blocking that had become blocked by only ~ this combat become unblocked" $
      Instructed
        [ Effect.RemoveFromCombat RemoveFromCombat.MkRemoveFromCombat {RemoveFromCombat.removed = ObjectRef.InSlot Target.selfSlot, RemoveFromCombat.unblocking = Unblocking.SoleBlockedUnblocked},
          Effect.Prohibit Prohibit.MkProhibit {Prohibit.duration = Duration.UntilEndOfTurn, Prohibit.affected = RestrictedCreatures.Matching Filter.IsSource, Prohibit.what = Prohibition.Block}
        ],
    -- CR 120.4a.
    (after [Target.sacrificedSlot] "~ deals damage equal to the sacrificed artifact's mana value to target creature. if excess damage would be dealt to that creature this way, instead that damage is dealt to that creature's controller and you convert ~" (excessive (slot "target"))) {aims = [(slot "target", TargetSlot.required Pool.Creatures Nothing)]}
  ]

-- | Damage by the source to that creature, of the mana value of what was
-- sacrificed, its excess dealt to the creature's controller; and if there was
-- any, the source converted.
excessive :: SlotName.SlotName -> Meaning
excessive victim =
  let excess = slot "excess"
      worth = Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Target.sacrificedSlot (Quantity.Measure Measure.ManaValue))
      harm = case dealing (ObjectRef.InSlot victim) worth of
        Effect.DealDamage d -> Effect.DealDamage d {DealDamage.excess = Just ExcessDestination.ToRecipientController, DealDamage.excessTally = Just excess}
        e -> e
   in Told [clause [harm], (clause [Effect.Convert (ObjectRef.InSlot Target.selfSlot)]) {Clause.condition = Just (least 1 (Quantity.InSlot excess))}]

-- | A creature that player controls.
creatureOf :: SlotName.SlotName -> Filter.Filter Keyword.Keyword
creatureOf who = Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldByBound Holder.Controller who]

-- | So many +1/+1 counters put on those.
growing :: Quantity.Quantity -> ObjectRef.ObjectRef -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
growing = tallying CounterKind.PlusOnePlusOne

-- | The permanents of a description.
standing :: Filter.Filter Keyword.Keyword -> Count.Count Quantity.Quantity
standing f = Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = f, Count.aggregation = Aggregation.Members}

less :: Quantity.Quantity -> Quantity.Quantity -> Quantity.Quantity
less a b = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus a (Quantity.Arithmetic (Arithmetic.Negate b))))

halfOf :: Rounding.Rounding -> Quantity.Quantity -> Quantity.Quantity
halfOf rounding q = Quantity.Arithmetic (Arithmetic.Quotient (Quotient.MkQuotient rounding q (Quantity.Literal 2)))

-- | How many opponents have less than half their starting life total, each counted
-- by how far short twice their life falls, up to one.
halfDead :: Quantity.Quantity
halfDead =
  let twice = Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal 2) (Quantity.LifeTotal PlayerRef.Candidate)))
      short = less (Quantity.StartingLifeTotal (StartingLifeTotal.MkStartingLifeTotal PlayerRef.Candidate LifeStart.AsGameBegan)) twice
      one = Quantity.AtMost (AtMost.MkAtMost (Quantity.Arithmetic (Arithmetic.NonNegative short)) (Quantity.Literal 1 :| []))
   in Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.Opponent), Count.filter = Filter.And [], Count.aggregation = Aggregation.Total one}

-- | A loop's turn, but for who pays (CR 118.12a).
taxed :: PlayerRef.PlayerRef -> NonEmpty (Cost.Cost Keyword.Keyword) -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
taxed who prices e = case e of
  Effect.ForEach f -> Effect.ForEach f {ForEach.payGate = Just (unpaid who prices)}
  _ -> e

-- | What is done unless the player pays one of those costs.
unpaid :: PlayerRef.PlayerRef -> NonEmpty (Cost.Cost Keyword.Keyword) -> PayGate.PayGate
unpaid who prices = PayGate.MkPayGate {PayGate.payer = who, PayGate.grouping = PayerGrouping.Severally, PayGate.cost = CostChoice.MkCostChoice prices, PayGate.basis = Nothing, PayGate.branch = PayBranch.IfNotPaid, PayGate.obligation = PayObligation.Optional, PayGate.perEach = Nothing, PayGate.x = Nothing, PayGate.offeredAt = Nothing, PayGate.marks = Map.empty}

-- | One of so many clauses of which one is done, at the place given.
exclusive :: CardSelection.CardSelection -> Int -> Int -> OrElse.OrElse
exclusive how total place =
  OrElse.MkOrElse
    { OrElse.siblings = Set.fromList (fmap (ClauseIndex.MkClauseIndex . Int.toNaturalSaturating) (filter (/= place) [0 .. total - 1])),
      OrElse.chooser = you,
      OrElse.villainous = False,
      OrElse.selection = how,
      OrElse.count = 1,
      OrElse.drafted = False,
      OrElse.forEach = Nothing
    }

-- | "Prismatic", which Arena words as mana spent on the card being of any color.
prismatic :: Modification.Modification (GrantedAbility.GrantedAbility Card.Card)
prismatic =
  Modification.GainAbility . GrantedAbility.SelfSpendManaAsThough $
    SpendManaAsThough.MkSpendManaAsThough
      { SpendManaAsThough.asThough = Set.fromList (fmap ManaType.Colored Color.five),
        SpendManaAsThough.only = False,
        SpendManaAsThough.which = ManaFilter.Any,
        SpendManaAsThough.scope = SpendScope.EveryPayment,
        SpendManaAsThough.manaCost = False
      }

-- | So many counters of a kind put on something.
tallying :: CounterKind.CounterKind Keyword.Keyword -> Quantity.Quantity -> ObjectRef.ObjectRef -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
tallying kind n ref = Effect.PutCounters PutCounters.MkPutCounters {PutCounters.kind = kind, PutCounters.alternatives = [], PutCounters.quantity = n, PutCounters.ref = ref, PutCounters.totalAtMost = Nothing, PutCounters.slot = Nothing, PutCounters.putter = Nothing, PutCounters.also = []}

-- | The cards the source's abilities have exiled (CR 607.2a), those of a
-- description or all.
exiledWith :: Maybe (Filter.Filter Keyword.Keyword) -> ObjectRef.ObjectRef
exiledWith f = ObjectRef.EachCardInExiledPile EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = ExiledPile.OwnAbilities, EachCardInExiledPile.filter = f, EachCardInExiledPile.top = False, EachCardInExiledPile.departed = False}

-- | A number of those cards.
piled :: Aggregation.Aggregation Quantity.Quantity -> [Filter.Filter Keyword.Keyword] -> Quantity.Quantity
piled how fs =
  let linked = Filter.IsExiledWithSource ExiledPile.OwnAbilities
   in Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Exile (PlayerRef.Relative PlayerRelation.AnyPlayer))) (if Foldable.null fs then linked else Filter.And (linked : fs)) how)

-- | One card of a description, at random, in the graveyards given.
blindly :: ZoneScope.ZoneScope -> Filter.Filter Keyword.Keyword -> ObjectRef.ObjectRef
blindly whose f = ObjectRef.RandomCardInGraveyard RandomCardInGraveyard.MkRandomCardInGraveyard {RandomCardInGraveyard.players = whose, RandomCardInGraveyard.filter = f, RandomCardInGraveyard.count = Quantity.Literal 1}

-- | One mana of that type, added by you.
adding :: ManaType.ManaType -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
adding kind = Effect.AddMana ManaAddition.MkManaAddition {ManaAddition.player = you, ManaAddition.production = ManaProduction.OfType kind, ManaAddition.count = Quantity.Literal 1, ManaAddition.retention = ManaRetention.Ordinary, ManaAddition.restriction = Nothing, ManaAddition.rider = Nothing, ManaAddition.whenSpent = Nothing, ManaAddition.choosesColor = False}

-- | With a counter of that kind on it.
bearing :: CounterKind.CounterKind Keyword.Keyword -> Filter.Filter Keyword.Keyword
bearing = Filter.HasCounters Comparison.AtLeast (Operand.Literal 1)

-- | Of that permanent, no activated ability may be activated this turn.
dormant :: Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
dormant = Effect.Prohibit Prohibit.MkProhibit {Prohibit.duration = Duration.UntilEndOfTurn, Prohibit.affected = RestrictedCreatures.Named (ObjectRef.InSlot permanent), Prohibit.what = Prohibition.Activate}

-- | Who controls the one target, and what is so of it.
targetsController :: PlayerRef.PlayerRef
targetsController = PlayerRef.HolderOfBound Holder.Controller Hop.Itself (slot "target")

ofTarget :: Filter.Filter Keyword.Keyword -> Condition.Condition
ofTarget f = least 1 (Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound (slot "target"), Count.filter = f, Count.aggregation = Aggregation.Members})

-- | Counter that unless the player pays (CR 118.12a).
taxing :: ObjectRef.ObjectRef -> PlayerRef.PlayerRef -> Cost.Cost Keyword.Keyword -> Reflexive.Payload
taxing ref who price =
  let countering = Reflexive.taking [Effect.Counter Counter.MkCounter {Counter.ref = ref, Counter.slot = Nothing, Counter.sources = Nothing, Counter.instead = Nothing}]
      gated c = c {Clause.payGate = Just (unpaid who (price :| []))}
   in countering {Modal.modes = fmap (\m -> m {Mode.clauses = fmap gated (Mode.clauses m)}) (Modal.modes countering)}

-- | The slot an instruction or an event before the phrase put it in, by the name
-- the grammar gives it.
slot :: String -> SlotName.SlotName
slot = SlotName.MkSlotName . Text.pack

-- | An offer to cast what the slot holds, for its cost.
offering :: SlotName.SlotName -> OfferCast.OfferCast
offering held = OfferCast.MkOfferCast {OfferCast.ref = Just (ObjectRef.InSlot held), OfferCast.outsideTheGame = Nothing, OfferCast.caster = you, OfferCast.optionality = CastObligation.Optional, OfferCast.verb = PermissionVerb.Cast, OfferCast.offer = casting, OfferCast.repetition = CastRepetition.Once, OfferCast.copied = False, OfferCast.controlWhileResolving = False, OfferCast.handingChoices = False, OfferCast.targeting = Nothing, OfferCast.slot = Nothing}

casting :: CastOffer.CastOffer
casting = CastOffer.MkCastOffer {CastOffer.transformed = False, CastOffer.withoutPayingManaCost = False, CastOffer.payingInstead = Nothing, CastOffer.payingManaValue = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing, CastOffer.x = Nothing, CastOffer.additionalModes = 0, CastOffer.withoutExtraTurns = False}

-- | Leave to play those cards in exile.
playing :: Duration.Duration -> PlayerRef.PlayerRef -> ObjectRef.ObjectRef -> ManaSpending.ManaSpending -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
playing duration who cards how =
  Effect.GrantPlayFromExile
    GrantPlayFromExile.MkGrantPlayFromExile
      { GrantPlayFromExile.duration = duration,
        GrantPlayFromExile.player = who,
        GrantPlayFromExile.ref = cards,
        GrantPlayFromExile.spending = how,
        GrantPlayFromExile.alternativeCost = Nothing,
        GrantPlayFromExile.condition = Nothing,
        GrantPlayFromExile.verb = PermissionVerb.Play,
        GrantPlayFromExile.increase = 0,
        GrantPlayFromExile.increaseUnless = Nothing,
        GrantPlayFromExile.landEnters = TapState.Untapped,
        GrantPlayFromExile.spellEnters = TapState.Untapped,
        GrantPlayFromExile.upTo = Nothing,
        GrantPlayFromExile.keywords = [],
        GrantPlayFromExile.zone = GrantZone.Exile,
        GrantPlayFromExile.matching = Filter.And [],
        GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
      }

moving :: Zone.Zone -> ObjectRef.ObjectRef -> Maybe Zone.Zone -> LibraryPlacement.LibraryPlacement -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
moving zone ref origin placement = Effect.MoveToZone MoveToZone.MkMoveToZone {MoveToZone.ref = ref, MoveToZone.zone = zone, MoveToZone.riders = EntryRiders.defaultValue, MoveToZone.slot = Nothing, MoveToZone.origin = origin, MoveToZone.placement = placement, MoveToZone.duration = Nothing, MoveToZone.piling = Piling.Unpiled}

-- | Whom Done for the Day counts.
staff :: [Subtype.Subtype]
staff = [Subtype.Listed ListedSubtype.Employee, Subtype.Listed ListedSubtype.Performer, Subtype.Listed ListedSubtype.Robot]

-- | How many permanents of a description you control.
underYou :: Filter.Filter Keyword.Keyword -> Quantity.Quantity
underYou f = Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = Filter.And [f, yours], Count.aggregation = Aggregation.Members}

-- | One permanent of your choice.
anyOne :: Filter.Filter Keyword.Keyword -> ChosenPermanents.ChosenPermanents
anyOne f = ChosenPermanents.MkChosenPermanents {ChosenPermanents.filter = f, ChosenPermanents.chooser = you, ChosenPermanents.count = HowMany.one, ChosenPermanents.total = Nothing, ChosenPermanents.zone = Zone.Battlefield, ChosenPermanents.ownZones = Set.empty, ChosenPermanents.selection = CardSelection.ByChoice, ChosenPermanents.differentIn = Set.empty}

entry :: String -> Meaning -> Entry
entry literal m = MkEntry {phrase = Text.pack literal, meaning = m, heeds = [], aims = []}

-- | What a static ability replaces.
replacing :: ReplacementEffect.ReplacementEffect Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> Meaning
replacing r = Replaces PrintedReplacement.MkPrintedReplacement {PrintedReplacement.condition = Nothing, PrintedReplacement.effect = r, PrintedReplacement.functionsFrom = Set.empty, PrintedReplacement.name = Nothing}

-- | How what matches enters.
entering :: Filter.Filter Keyword.Keyword -> EntryRewrite.EntryRewrite (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> ReplacementEffect.ReplacementEffect Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card))
entering f r = ReplacementEffect.EntryR EntryR.MkEntryR {EntryR.matching = f, EntryR.rewrite = r}

-- | The same, of what an instruction says for so long and so often.
arriving :: Duration.Duration -> Uses.Uses -> Filter.Filter Keyword.Keyword -> EntryRewrite.EntryRewrite (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
arriving duration uses f r = Effect.Replace Replace.MkReplace {Replace.duration = duration, Replace.uses = uses, Replace.origin = ReplacementOrigin.Other, Replace.condition = Nothing, Replace.effect = entering f r}

-- | What a slot holds, counted as it was bound.
amongst_ :: SlotName.SlotName -> Aggregation.Aggregation Quantity.Quantity -> Count.Count Quantity.Quantity
amongst_ held how = Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound held, Count.filter = Filter.And [], Count.aggregation = how}

-- | Creatures of yours but the source.
comrades :: [Filter.Filter Keyword.Keyword] -> Quantity.Quantity
comrades fs = Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = Filter.And (Filter.Not Filter.IsSource : fs <> [Filter.HasCardType CardType.Creature, yours]), Count.aggregation = Aggregation.Members}

-- | The source, still a spell, is to enter with so many +1/+1 counters.
stocked :: Quantity.Quantity -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
stocked n =
  [ Effect.BindAmount (BindAmount.MkBindAmount n (slot "counters")),
    arriving Duration.Indefinite Uses.Once (Filter.IsBound (slot "self")) (with [(CounterKind.PlusOnePlusOne, Quantity.InSlot (slot "counters"))])
  ]

-- | Counters something enters with.
with :: [(CounterKind.CounterKind Keyword.Keyword, Quantity.Quantity)] -> EntryRewrite.EntryRewrite ability effect
with = EntryRewrite.WithCounters . WithCounters.MkWithCounters . Map.fromList

-- | A copy of a permanent, not that it must be one.
copying :: Filter.Filter Keyword.Keyword -> [CopyClause.CopyClause (GrantedAbility.GrantedAbility Card.Card)] -> AsCopy.AsCopy (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card))
copying f cs = AsCopy.MkAsCopy {AsCopy.eligible = f, AsCopy.count = Quantity.Literal 1, AsCopy.amount = Nothing, AsCopy.clauses = cs, AsCopy.tapped = False, AsCopy.whenYouDo = Seq.empty, AsCopy.among = CopyDomain.InZone Zone.Battlefield, AsCopy.duration = Nothing, AsCopy.recipient = CopyRecipient.ThisObject, AsCopy.optional = True}

-- | What a copy is besides.
excepting :: [CopyException.CopyException Integer (GrantedAbility.GrantedAbility Card.Card)] -> CopyClause.CopyClause (GrantedAbility.GrantedAbility Card.Card)
excepting es = CopyClause.MkCopyClause {CopyClause.condition = Nothing, CopyClause.exceptions = es, CopyClause.counters = Nothing, CopyClause.copiedCounters = False}

-- | An entry for words that announce targets (CR 601.2c).
aiming :: [(SlotName.SlotName, TargetSlot.TargetSlot)] -> String -> Meaning -> Entry
aiming slots literal m = (entry literal m) {aims = slots}

-- | An entry for words that speak of what an instruction before did, in the slots
-- named as the grammar names them.
after :: [SlotName.SlotName] -> String -> Meaning -> Entry
after slots literal m = (entry literal m) {heeds = slots}

owned :: Filter.Filter Keyword.Keyword
owned = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)

-- | The slot of the one 'Sentence.commanded' has chosen.
chosenCommander :: SlotName.SlotName
chosenCommander = SlotName.MkSlotName (Text.pack "commander")

-- | Yours, wherever they are (CR 903.3).
commanders :: Filter.Filter Keyword.Keyword
commanders = Filter.And [Filter.IsCommander, owned]

yours :: Filter.Filter Keyword.Keyword
yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)

acts :: PlayerAction.PlayerAction -> TriggerCondition.TriggerCondition
acts action = TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed {PlayerActed.action = action, PlayerActed.player = PlayerRelation.You, PlayerActed.causedBy = ()}) TriggerFrequency.EveryTime ActedCards.Any)

you :: PlayerRef.PlayerRef
you = PlayerRef.Relative PlayerRelation.You

least :: Integer -> Quantity.Quantity -> Condition.Condition
least k q = Condition.Compares (Compares.MkCompares q Comparison.AtLeast (Quantity.Literal k))

-- | How many the turn's record has of a description (CR 608.2i).
recorded :: EventShape.EventShape Keyword.Keyword -> [Filter.Filter Keyword.Keyword] -> Quantity.Quantity
recorded shape fs = Quantity.Count Count.MkCount {Count.scope = Scope.Type.InHistory shape, Count.filter = Filter.And fs, Count.aggregation = Aggregation.Members}

-- | One such token, created by you.
created :: Card.Card -> Create.Create Card.Card (GrantedAbility.GrantedAbility Card.Card)
created card = Create.MkCreate {Create.quantity = Quantity.Literal 1, Create.card = card, Create.riders = EntryRiders.defaultValue, Create.slot = Nothing, Create.creator = you, Create.linked = False, Create.investigate = False, Create.die = Nothing, Create.triggeredAbilitiesOf = Nothing, Create.individually = False, Create.also = [], Create.named = False, Create.alsoCommander = False}

-- | One token that is a copy of that (CR 707.2), created by whom.
copied :: CopyOriginal.CopyOriginal Card.Card -> PlayerRef.PlayerRef -> CreateCopy.CreateCopy Card.Card (GrantedAbility.GrantedAbility Card.Card)
copied original who = CreateCopy.MkCreateCopy {CreateCopy.quantity = Quantity.Literal 1, CreateCopy.original = original, CreateCopy.riders = EntryRiders.defaultValue, CreateCopy.slot = Nothing, CreateCopy.exceptions = [], CreateCopy.creator = who, CreateCopy.linked = False, CreateCopy.linkExiled = Nothing, CreateCopy.zone = Zone.Battlefield}

-- | A card of the reference conjured by you somewhere, into a slot.
conjuring :: Filter.Filter Keyword.Keyword -> Maybe Quantity.Quantity -> ConjureDestination.ConjureDestination -> Maybe SlotName.SlotName -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
conjuring f amount whither to = Effect.Conjure Conjure.MkConjure {Conjure.quantity = Conjure.defaultQuantity, Conjure.cards = ConjureCards.Reference FromReference.MkFromReference {FromReference.filter = f, FromReference.amount = amount, FromReference.set = Nothing, FromReference.pool = Nothing}, Conjure.selection = Conjure.defaultSelection, Conjure.drafted = False, Conjure.destination = whither, Conjure.slot = to, Conjure.conjurer = you, Conjure.owner = Nothing, Conjure.also = []}

-- | Onto the battlefield, attached to what the slot holds, if any.
fielded :: Maybe SlotName.SlotName -> ConjureDestination.ConjureDestination
fielded host = ConjureDestination.Battlefield ConjureEntry.defaultValue {ConjureEntry.attachedTo = host}

-- | What is done for each opponent of whom that holds, one after another or not.
foreach :: Bool -> Condition.Condition -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
foreach individually whose =
  loop (ObjectRef.Players PlayersWho.MkPlayersWho {PlayersWho.players = PlayerRef.Relative PlayerRelation.Opponent, PlayersWho.who = Nothing, PlayersWho.whose = Just whose}) (slot "that") individually

-- | A rule for those players at all times.
forbidding :: PlayerRelation.PlayerRelation -> PlayerEffect.PlayerEffect -> PlayerStaticAbility.PlayerStaticAbility
forbidding who e = PlayerStaticAbility.MkPlayerStaticAbility {PlayerStaticAbility.scope = PlayerScope.Related who, PlayerStaticAbility.condition = Nothing, PlayerStaticAbility.functionsFrom = Set.empty, PlayerStaticAbility.name = Nothing, PlayerStaticAbility.effect = e}

-- | A spell, whoever casts it, that was a card such a player drew this turn, its
-- owner (CR 121.1). A cost change's own "you" is the caster.
drawnBy :: PlayerRelation.PlayerRelation -> Filter.Filter Keyword.Keyword
drawnBy who = Filter.FromPerspective (FilterPerspective.NamedBySource SourcePlayer.Controller) (Filter.And [Filter.BeforeMove (Filter.LeftLibraryThisTurn LibraryDeparture.Drawn), Filter.HeldBy Holder.Owner (ControllerRelation.Related who)])

-- | So many random cards of a description in a player's library.
seeking :: PlayerRef.PlayerRef -> Filter.Filter Keyword.Keyword -> Quantity.Quantity -> ObjectRef.ObjectRef
seeking who f n = ObjectRef.RandomCard RandomCard.MkRandomCard {RandomCard.zone = HiddenZone.Library, RandomCard.player = who, RandomCard.filter = f, RandomCard.count = n}

-- | The cards 'Parun.Oracle.Syntax.Hand.weed' and what came before it exiled from
-- your hand.
weeded :: Quantity.Quantity
weeded = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.BoundCount exiled) (Quantity.BoundCount (slot "fromHand"))))

-- | You may play those cards for as long as they remain exiled.
granting :: ObjectRef.ObjectRef -> GrantPlayFromExile.GrantPlayFromExile
granting ref =
  GrantPlayFromExile.MkGrantPlayFromExile
    { GrantPlayFromExile.duration = Duration.Indefinite,
      GrantPlayFromExile.player = you,
      GrantPlayFromExile.ref = ref,
      GrantPlayFromExile.spending = ManaSpending.AsProduced,
      GrantPlayFromExile.alternativeCost = Nothing,
      GrantPlayFromExile.condition = Nothing,
      GrantPlayFromExile.verb = PermissionVerb.Play,
      GrantPlayFromExile.increase = 0,
      GrantPlayFromExile.increaseUnless = Nothing,
      GrantPlayFromExile.landEnters = TapState.Untapped,
      GrantPlayFromExile.spellEnters = TapState.Untapped,
      GrantPlayFromExile.upTo = Nothing,
      GrantPlayFromExile.keywords = [],
      GrantPlayFromExile.zone = GrantZone.Exile,
      GrantPlayFromExile.matching = Filter.And [],
      GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
    }

-- | So many duplicates of that, conjured into that player's hand and the slot.
duplicating :: ObjectRef.ObjectRef -> Quantity.Quantity -> SlotName.SlotName -> PlayerRef.PlayerRef -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
duplicating ref n to who = Effect.Conjure Conjure.MkConjure {Conjure.quantity = n, Conjure.cards = ConjureCards.Duplicate ref, Conjure.selection = Conjure.defaultSelection, Conjure.drafted = False, Conjure.destination = ConjureDestination.Hand, Conjure.slot = Just to, Conjure.conjurer = who, Conjure.owner = Nothing, Conjure.also = []}

-- | A change that lasts wherever the object goes.
perpetually :: Modification.Modification (GrantedAbility.GrantedAbility Card.Card) -> ObjectRef.ObjectRef -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
perpetually m ref = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Perpetual, ModifyTarget.modification = m, ModifyTarget.ref = ref, ModifyTarget.each = Nothing}

-- | So much to power and to toughness, perpetually.
sizing :: Integer -> ObjectRef.ObjectRef -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
sizing n = perpetually (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Literal n) (Quantity.Literal n)))

-- | One of the cards of these names.
anyNamed :: [String] -> Filter.Filter Keyword.Keyword
anyNamed names = case fmap (Filter.HasName . CardName.MkCardName . Text.pack) names of
  [one] -> one
  several -> Filter.Or several

-- | An ability's payload with targets of its own.
toward :: [(SlotName.SlotName, TargetSlot.TargetSlot)] -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> Reflexive.Payload
toward slots es =
  let payload = Reflexive.taking es
   in payload {Modal.modes = fmap (\m -> m {Mode.targetSlots = Map.fromList slots}) (Modal.modes payload)}

-- | Target creature or planeswalker an opponent controls.
opposed :: TargetSlot.TargetSlot
opposed = TargetSlot.required Pool.Permanents (Just (Filter.And [Filter.Or [Filter.HasCardType CardType.Creature, Filter.HasCardType CardType.Planeswalker], Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)]))

-- | You get a one-time boon with an ability that triggers on that event.
blessing :: TriggerCondition.TriggerCondition -> Reflexive.Payload -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
blessing event payload =
  Effect.ArmDelayedTrigger
    (Reflexive.holding Reflexive.postponed)
      { ArmDelayedTrigger.ability = Just (GrantedAbility.Triggered (Reflexive.triggered payload) {TriggeredAbility.condition = event}),
        ArmDelayedTrigger.boon = Just (Boon.MkBoon you 1)
      }

amounts :: Grammar.Grammar Scope.Scope Quantity.Quantity
amounts = offered (\m -> case m of Amount q -> Just q; _ -> Nothing)

conditions :: Grammar.Grammar Scope.Scope Condition.Condition
conditions = offered (\m -> case m of Asked c -> Just c; _ -> Nothing)

descriptions :: Grammar.Grammar Scope.Scope (Filter.Filter Keyword.Keyword)
descriptions = offered (\m -> case m of Described f -> Just f; _ -> Nothing)

replacements :: Grammar.Grammar Scope.Scope (PrintedReplacement.PrintedReplacement Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)))
replacements = offered (\m -> case m of Replaces r -> Just r; _ -> Nothing)

standings :: Grammar.Grammar Scope.Scope (StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Card))
standings = offered (\m -> case m of Stands a -> Just a; _ -> Nothing)

openings :: Grammar.Grammar Scope.Scope (HandAction.HandAction Card.Card)
openings = offered (\m -> case m of Opens h -> Just h; _ -> Nothing)

events :: Grammar.Grammar Scope.Scope TriggerCondition.TriggerCondition
events = offered (\m -> case m of Happens c -> Just c; _ -> Nothing)

titles :: Grammar.Grammar Scope.Scope (Mode.Mode Card.Card (GrantedAbility.GrantedAbility Card.Card))
titles = offered (\m -> case m of Titled a -> Just a; _ -> Nothing)

instructions :: Grammar.Grammar Scope.Scope [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
instructions =
  let -- What the last of them puts onto the battlefield is "that creature" after,
      -- what it creates one after another "those tokens", what it conjures "the
      -- duplicates", and what it notes "the noted number".
      entered es s = case reverse es of
        Effect.BindAmount b : _ | BindAmount.slot b == slot "noted" -> s {Scope.noted = Just (BindAmount.slot b)}
        Effect.MoveToZone m : _ | MoveToZone.zone m == Zone.Battlefield, Just to <- MoveToZone.slot m -> s {Scope.antecedent = [to], Scope.arrived = Just to, Scope.called = [], Scope.gathered = Nothing, Scope.plural = False, Scope.filled = Set.insert to (Scope.filled s)}
        Effect.ForEach f : _ | [Effect.CreateCopy c] <- Foldable.toList (ForEach.body f), Just made <- CreateCopy.slot c -> s {Scope.antecedent = [made], Scope.called = [Text.pack "token"], Scope.gathered = Nothing, Scope.plural = True, Scope.minted = True, Scope.filled = Set.insert made (Scope.filled s)}
        Effect.Conjure c : _ | ConjureCards.Duplicate _ <- Conjure.cards c, Just to <- Conjure.slot c -> s {Scope.antecedent = [to], Scope.called = [Text.pack "duplicate", Text.pack "card"], Scope.gathered = Nothing, Scope.plural = True, Scope.filled = Set.insert to (Scope.filled s)}
        _ -> s
      -- Cards taken from among those looked at leave "the rest".
      takes pile e = case e of
        Effect.MoveToZone m | ObjectRef.EachCardFromAmong c <- MoveToZone.ref m -> EachCardFromAmong.slot c == Scope.cards pile
        _ -> False
      parting es s = s {Scope.pile = fmap (\pile -> if Foldable.any (takes pile) es then pile {Scope.parted = True, Scope.left = Nothing} else pile) (Scope.pile s)}
   in noting (\es -> parting es . entered es) (offered (\m -> case m of Instructed es -> Just es; _ -> Nothing))

-- | What that player does.
deeds :: PlayerRef.PlayerRef -> Grammar.Grammar Scope.Scope [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
deeds who = Map.findWithDefault (Grammar.choice []) who (Map.fromSet (\p -> offered (\m -> case m of Does q es | q == p -> Just es; _ -> Nothing)) actors)

-- | Whom the entries say something is done by.
actors :: Set.Set PlayerRef.PlayerRef
actors = Set.fromList (Maybe.mapMaybe (\e -> case meaning e of Does who _ -> Just who; _ -> Nothing) entries)

-- | Who does these, where an entry says so.
doers :: [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> [PlayerRef.PlayerRef]
doers es = Maybe.mapMaybe (\e -> case meaning e of Does who fs | fs == es -> Just who; _ -> Nothing) entries

-- | So many clauses.
passages :: Int -> Grammar.Grammar Scope.Scope [Clause.Clause Card.Card (GrantedAbility.GrantedAbility Card.Card)]
passages n = offered (\m -> case m of Told cs | Foldable.length cs == n -> Just cs; _ -> Nothing)

-- | How many clauses the entries of several have.
sizes :: [Int]
sizes = Set.toList (Set.fromList (Maybe.mapMaybe (\e -> case meaning e of Told cs -> Just (Foldable.length cs); _ -> Nothing) entries))

keywords :: Grammar.Grammar Scope.Scope [(Condition.Condition, Keyword.Keyword)]
keywords = offered (\m -> case m of Gained ks -> Just ks; _ -> Nothing)

-- | The slots the instructions these entries follow fill, and one of their own.
exiled, permanent, destroyed, discarded, chosen, friends :: SlotName.SlotName
exiled = slot "exiled"
permanent = slot "permanent"
destroyed = slot "destroyed"
discarded = slot "discarded"
chosen = slot "chosen"
friends = slot "friends"

-- | You may cast it without paying its mana cost.
freely :: ObjectRef.ObjectRef -> OfferCast.OfferCast
freely ref = (offering chosen) {OfferCast.ref = Just ref, OfferCast.offer = casting {CastOffer.withoutPayingManaCost = True}}

-- | 'moving', into a slot and with what a permanent enters with.
placing :: ObjectRef.ObjectRef -> Zone.Zone -> Maybe SlotName.SlotName -> EntryRiders.EntryRiders Quantity.Quantity (GrantedAbility.GrantedAbility Card.Card) -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
placing ref zone to riders = case moving zone ref Nothing LibraryPlacement.defaultValue of
  Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.slot = to, MoveToZone.riders = riders}
  e -> e

-- | The same for each of some objects, in turn or not.
loop :: ObjectRef.ObjectRef -> SlotName.SlotName -> Bool -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
loop ref each inTurn body = Effect.ForEach ForEach.MkForEach {ForEach.ref = ref, ForEach.members = LoopMembers.Every, ForEach.slot = each, ForEach.body = Seq.fromList body, ForEach.individually = inTurn, ForEach.payGate = Nothing, ForEach.outcomes = Map.empty, ForEach.order = LoopOrder.Apnap}

-- | "Starting with you", in turn order.
fromYou :: Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
fromYou e = case e of
  Effect.ForEach f -> Effect.ForEach f {ForEach.order = LoopOrder.StartingWith you Nothing}
  _ -> e

-- | What is known once the words have been read.
noting :: (a -> Scope.Scope -> Scope.Scope) -> Grammar.Grammar Scope.Scope a -> Grammar.Grammar Scope.Scope a
noting after_ g = g {Grammar.parse = \s t -> fmap (\(a, s1, rest) -> (a, after_ a s1, rest)) (Grammar.parse g s t), Grammar.render = \s a -> fmap (fmap (after_ a)) (Grammar.render g s a)}

-- | Words that announce the target slots given, which take the next names there
-- are (CR 601.2c).
announcing :: (a -> [(SlotName.SlotName, TargetSlot.TargetSlot)]) -> Grammar.Grammar Scope.Scope a -> Grammar.Grammar Scope.Scope a
announcing slots g =
  let named names s = s {Scope.targeted = Scope.targeted s <> names}
   in g
        { Grammar.parse = \s t -> do
            (a, after_, rest) <- Grammar.parse g s t
            let names = fmap fst (slots a)
                (next, left) = splitAt (Foldable.length names) (Scope.supply after_)
            Monad.guard (next == names)
            pure (a, named names after_ {Scope.slots = Map.union (Map.fromList (slots a)) (Scope.slots after_), Scope.supply = left}, rest),
          Grammar.render = \s a -> do
            Monad.guard (Foldable.all (\(name, slot_) -> Map.lookup name (Scope.slots s) == Just slot_) (slots a))
            fmap (fmap (named (fmap fst (slots a)))) (Grammar.render g s {Scope.slots = Map.withoutKeys (Scope.slots s) (Set.fromList (fmap fst (slots a)))} a)
        }

-- | A clause of what is simply done.
clause :: [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> Clause.Clause Card.Card (GrantedAbility.GrantedAbility Card.Card)
clause es = Clause.MkClause {Clause.ifTaken = Nothing, Clause.condition = Nothing, Clause.orElse = Nothing, Clause.optionality = Optionality.Mandatory, Clause.payGate = Nothing, Clause.simultaneous = False, Clause.effects = Seq.fromList es}

-- | A choice by a player of so many objects of a zone and description, into a
-- slot.
choice :: PlayerRef.PlayerRef -> HowMany.HowMany -> Zone.Zone -> Filter.Filter Keyword.Keyword -> SlotName.SlotName -> ChoosePermanents.ChoosePermanents
choice who n zone f to =
  ChoosePermanents.MkChoosePermanents
    { ChoosePermanents.permanents = ChosenPermanents.MkChosenPermanents {ChosenPermanents.filter = f, ChosenPermanents.chooser = who, ChosenPermanents.count = n, ChosenPermanents.total = Nothing, ChosenPermanents.zone = zone, ChosenPermanents.ownZones = Set.empty, ChosenPermanents.selection = CardSelection.ByChoice, ChosenPermanents.differentIn = Set.empty},
      ChoosePermanents.slot = to,
      ChoosePermanents.pileChooser = Nothing,
      ChoosePermanents.rest = Nothing,
      ChoosePermanents.linked = False,
      ChoosePermanents.act = Nothing,
      ChoosePermanents.secret = False
    }

picking :: PlayerRef.PlayerRef -> HowMany.HowMany -> Zone.Zone -> Filter.Filter Keyword.Keyword -> SlotName.SlotName -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
picking who n zone f to = Effect.ChoosePermanents (choice who n zone f to)

-- | So many cards a player chooses in graveyards.
buried :: Chooser.Chooser -> ZoneScope.ZoneScope -> HowMany.HowMany -> Filter.Filter Keyword.Keyword -> ObjectRef.ObjectRef
buried who whose n f = ObjectRef.ChosenCardInGraveyard ChosenCardInGraveyard.MkChosenCardInGraveyard {ChosenCardInGraveyard.chooser = who, ChosenCardInGraveyard.players = whose, ChosenCardInGraveyard.filter = f, ChosenCardInGraveyard.count = n, ChosenCardInGraveyard.total = Nothing, ChosenCardInGraveyard.differentIn = Set.empty}

-- | So many cards you choose among those a slot holds.
amongst :: SlotName.SlotName -> HowMany.HowMany -> Filter.Filter Keyword.Keyword -> ChosenCardFromAmong.ChosenCardFromAmong
amongst from n f = ChosenCardFromAmong.MkChosenCardFromAmong {ChosenCardFromAmong.slot = from, ChosenCardFromAmong.filter = f, ChosenCardFromAmong.count = n, ChosenCardFromAmong.total = Nothing, ChosenCardFromAmong.onePer = Nothing, ChosenCardFromAmong.differentIn = Set.empty, ChosenCardFromAmong.chooser = you, ChosenCardFromAmong.pileChooser = Nothing, ChosenCardFromAmong.faceUpPile = False, ChosenCardFromAmong.selection = CardSelection.ByChoice, ChosenCardFromAmong.rest = False}

-- | All of a description that a slot holds.
those :: SlotName.SlotName -> Filter.Filter Keyword.Keyword -> ObjectRef.ObjectRef
those from f = ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong from f False)

-- | What is held in a slot from here on.
holding :: SlotName.SlotName -> ObjectRef.ObjectRef -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
holding to ref = Effect.BindObjects (BindObjects.MkBindObjects ref to Nothing)

-- | Each of those players.
eachOf :: PlayerRef.PlayerRef -> ObjectRef.ObjectRef
eachOf who = ObjectRef.Players (PlayersWho.MkPlayersWho who Nothing Nothing)

top :: PlayerRef.PlayerRef -> Quantity.Quantity -> ObjectRef.ObjectRef
top who n = ObjectRef.TopOfLibrary TopOfLibrary.MkTopOfLibrary {TopOfLibrary.player = who, TopOfLibrary.count = n, TopOfLibrary.deck = Nothing, TopOfLibrary.end = LibraryPosition.Top, TopOfLibrary.filter = Filter.And []}

-- | Damage by the source.
dealing :: ObjectRef.ObjectRef -> Quantity.Quantity -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
dealing to n = Effect.DealDamage DealDamage.MkDealDamage {DealDamage.parts = Seq.singleton (DamagePart.MkDamagePart to n), DealDamage.dealer = Nothing, DealDamage.dealers = Nothing, DealDamage.excess = Nothing, DealDamage.tally = Nothing, DealDamage.damaged = Nothing, DealDamage.excessTally = Nothing, DealDamage.unpreventable = False, DealDamage.psychic = False}

-- | A sacrifice by whoever controls each.
sacrificing :: ObjectRef.ObjectRef -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
sacrificing ref = Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect ref Sacrificer.PermanentController Nothing Nothing)

destroying :: ObjectRef.ObjectRef -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
destroying it = Effect.Destroy Destroy.MkDestroy {Destroy.ref = it, Destroy.regenerability = Regenerability.Regenerable, Destroy.slot = Nothing, Destroy.buried = Nothing, Destroy.permanents = Nothing}

-- | A look by you.
looking :: SlotName.SlotName -> ObjectRef.ObjectRef -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
looking to ref = Effect.LookAt (LookAt.MkLookAt ref to you)

-- | A search of your library by you for a card, which stays there.
searching :: Search.Search
searching = Search.MkSearch {Search.searcher = you, Search.owner = you, Search.zones = Set.singleton Zone.Library, Search.outsideTheGame = False, Search.quantity = Just (Quantity.Literal 1), Search.filter = Filter.And [], Search.descriptions = Seq.empty, Search.upTo = False, Search.destination = SearchDestination.Stay, Search.counters = Map.empty, Search.under = Nothing, Search.subject = Nothing, Search.slot = Nothing, Search.handSlot = Nothing, Search.librarySlot = Nothing, Search.differentIn = Set.empty, Search.exactly = False, Search.andOr = False, Search.portion = Nothing, Search.selection = CardSelection.ByChoice, Search.total = Nothing, Search.sharing = Nothing}

-- | 'loop', in an order of its own.
loopIn :: LoopOrder.LoopOrder -> ObjectRef.ObjectRef -> SlotName.SlotName -> Bool -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
loopIn order ref each inTurn body = case loop ref each inTurn body of
  Effect.ForEach f -> Effect.ForEach f {ForEach.order = order}
  e -> e

drawing :: PlayerRef.PlayerRef -> Quantity.Quantity -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
drawing who n = Effect.Draw Draw.MkDraw {Draw.player = who, Draw.quantity = n, Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing, Draw.fromBottom = False}

changes :: Grammar.Grammar Scope.Scope ModifyPowerToughness.ModifyPowerToughness
changes = offered (\m -> case m of Resized c -> Just c; _ -> Nothing)

rules :: Grammar.Grammar Scope.Scope PlayerStaticAbility.PlayerStaticAbility
rules = offered (\m -> case m of Governed a -> Just a; _ -> Nothing)

sets :: Grammar.Grammar Scope.Scope Text.Text
sets = offered (\m -> case m of FromSet code -> Just code; _ -> Nothing)

-- | Phrases, of which one ending in a quotation holds the sentence's period as
-- Oracle text prints it: the period is left to be read after it. What is quoted
-- calls its holder "this permanent".
quoting :: Grammar.Grammar s Text.Text -> Grammar.Grammar s Text.Text
quoting g =
  let mark = Text.pack "\""
      closing = Text.pack ".\""
      ending = Text.isSuffixOf closing
      held p = Text.intercalate mark (zipWith ($) (cycle [id, Text.replace (Text.pack "~") (Text.pack "this permanent")]) (Text.splitOn mark (Text.dropEnd 2 p <> mark)))
   in g
        { Grammar.parse = \s t -> fmap (\(p, after_, rest) -> (p, after_, if ending p then Text.pack "." <> rest else rest)) (Grammar.parse g s t),
          Grammar.render = \s p -> if ending p then fmap (Bifunctor.first held) (Grammar.render g s p) else Grammar.render g s p
        }

-- | The entries of one kind. 'Grammar.rather' puts them after the grammar's own
-- wordings.
offered :: (Ord a) => (Meaning -> Maybe a) -> Grammar.Grammar Scope.Scope a
offered kind =
  let kept = Maybe.mapMaybe (\e -> fmap ((,) (phrase e)) (kind (meaning e))) entries
      heeded = Map.fromList (fmap (\e -> (phrase e, Set.fromList (heeds e))) entries)
      -- What it speaks of was done, or paid.
      told p s = maybe True (\slots -> Set.isSubsetOf slots (Scope.filled s <> Set.fromList (fmap Scope.done (Scope.wrought s) <> foldMap (pure . Scope.cards) (Scope.pile s) <> foldMap (pure . fst) (Scope.exiled s) <> foldMap pure (Scope.friends s) <> fmap snd (Scope.yielded s)))) (Map.lookup p heeded)
      heeding p s = s {Scope.unread = Set.difference (Scope.unread s) (Map.findWithDefault Set.empty p heeded)}
      meanings = Map.fromList kept
      aimed = Map.fromList (Maybe.mapMaybe (\e -> if Foldable.null (aims e) then Nothing else Just (phrase e, aims e)) entries)
      -- Two may mean the same.
      phrases = Map.fromListWith (flip (<>)) (fmap (\(p, a) -> (a, [p])) kept)
      spelled = announcing (\p -> Map.findWithDefault [] p aimed) . noting heeding . Grammar.admitting (\s p -> Scope.forgone s /= Just p && told p s) . quoting $ Grammar.spelled (fmap (\(p, _) -> (p, p)) kept)
   in (Grammar.partial (\p -> Map.lookup p meanings) (const Nothing) spelled) {Grammar.render = \s a -> Foldable.concatMap (Grammar.render spelled s) (Map.findWithDefault [] a phrases)}
