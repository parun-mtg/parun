{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Card's lints over the shape of a printed effect and face: power
-- and toughness boxes, Aura pools, mana no payment could spend, zone-bound
-- opcodes, baked engine-minted shapes, riders, and what each card kind's face
-- must carry (CR 205.1, CR 208.1, CR 309, CR 709.5a, CR 713.1b). Split out of
-- Parun.CardSpec, which keeps the machinery.
module Parun.EffectLintSpec where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Functor.Identity as Identity
import Data.List ((\\))
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Monoid as Monoid
import Data.Sequence (ViewR ((:>)))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.CardSpec as CardSpec
import qualified Parun.Codec.Affected as Affected.Codec
import qualified Parun.Codec.CastOffer as CastOffer
import qualified Parun.Codec.Keyword as Keyword.Codec
import qualified Parun.Codec.ManaInstead as ManaInstead.Codec
import qualified Parun.Codec.ObjectRef as ObjectRef.Codec
import qualified Parun.Codec.PhaseSelector as PhaseSelector.Codec
import qualified Parun.Codec.PlayerRef as PlayerRef.Codec
import qualified Parun.Codec.PlayerScope as PlayerScope.Codec
import qualified Parun.Codec.Quantity as Quantity.Codec
import qualified Parun.Codec.RuleWaiver as RuleWaiver.Codec
import qualified Parun.Codec.Scope as Scope.Codec
import qualified Parun.Codec.SourcePlayer as SourcePlayer.Codec
import qualified Parun.Codec.TargetedSubject as TargetedSubject.Codec
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Interchangeable.Mentions as Mentions
import qualified Parun.Engine.Keyword as KeywordEngine
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.PlayerEffect as PlayerEffect.Engine
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Rewrite
import qualified Parun.Engine.Quantity as Quantity.Engine
import qualified Parun.Engine.QuantitySlot as QuantitySlot
import qualified Parun.Engine.Referent as Referent
import qualified Parun.Engine.Resolve.Common as Resolve.Common
import qualified Parun.Engine.Resolve.Slots as Resolve
import qualified Parun.Engine.Subtype as Subtype.Engine
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.FilterPositionLintSpec as FilterPositionLintSpec
import qualified Parun.Json.Array as Array
import qualified Parun.Json.Boolean as Boolean
import qualified Parun.Json.Object as Object
import qualified Parun.Json.Pair as Pair
import qualified Parun.Json.String as String
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Oracle.SharedAmount as SharedAmount
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AbilityAct as AbilityAct
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActOnPermanents as ActOnPermanents
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.AddPhases as AddPhases
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.Again as Again
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Ante as Ante
import qualified Parun.Types.AnyNumberDiscard as AnyNumberDiscard
import qualified Parun.Types.AnyNumberMatching as AnyNumberMatching
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Arrange as Arrange
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.AttachAll as AttachAll
import qualified Parun.Types.AttachBound as AttachBound
import qualified Parun.Types.AttachR as AttachR
import qualified Parun.Types.AttachRewrite as AttachRewrite
import qualified Parun.Types.AttachTarget as AttachTarget
import qualified Parun.Types.AttachedToBound as AttachedToBound
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackedDuring as AttackedDuring
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BecomeCopy as BecomeCopy
import qualified Parun.Types.BecomesBlocked as BecomesBlocked
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardArrivedIn as CardArrivedIn
import qualified Parun.Types.CardGuess as CardGuess
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer.Type
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.CeilingSpan as CeilingSpan
import qualified Parun.Types.ChangeCommander as ChangeCommander
import qualified Parun.Types.ChangeCount as ChangeCount
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChangeTargets as ChangeTargets
import qualified Parun.Types.ChangeText as ChangeText
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChooseCardName as ChooseCardName
import qualified Parun.Types.ChooseGroup as ChooseGroup
import qualified Parun.Types.ChooseNewTargets as ChooseNewTargets
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.Chooser as Chooser
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Cloak as Cloak
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorWording as ColorWording
import qualified Parun.Types.CombatPart as CombatPart
import qualified Parun.Types.Combine as Combine
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ConjurePart as ConjurePart
import qualified Parun.Types.Connive as Connive
import qualified Parun.Types.ControlDirection as ControlDirection
import qualified Parun.Types.ControlSides as ControlSides
import qualified Parun.Types.ControlSubject as ControlSubject
import qualified Parun.Types.ControlTrigger as ControlTrigger
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Copies as Copies
import qualified Parun.Types.CopyChoice as CopyChoice
import qualified Parun.Types.CopyClause as CopyClause
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.CopyPart as CopyPart
import qualified Parun.Types.CopyPowerToughness as CopyPowerToughness
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterKindsFrom as CounterKindsFrom
import qualified Parun.Types.CounteredKind as CounteredKind
import qualified Parun.Types.CounteringTrigger as CounteringTrigger
import qualified Parun.Types.CountersInstead as CountersInstead
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.CreateEmblem as CreateEmblem
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageExtent as DamageExtent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.DamageSources as DamageSources
import qualified Parun.Types.DamageTally as DamageTally
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestroyedPermanents as DestroyedPermanents
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.DiscardTally as DiscardTally
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.Divide as Divide
import qualified Parun.Types.DoesNotUntapNext as DoesNotUntapNext
import qualified Parun.Types.DraftAbility as DraftAbility
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.DrawR as DrawR
import qualified Parun.Types.DungeonRoom as DungeonRoom
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.Earthbend as Earthbend
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryAct as EntryAct
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryExtent as EntryExtent
import qualified Parun.Types.EntryHost as EntryHost
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.ExchangeCardZones as ExchangeCardZones
import qualified Parun.Types.ExchangeOwnership as ExchangeOwnership
import qualified Parun.Types.ExchangeValues as ExchangeValues
import qualified Parun.Types.ExileHaunting as ExileHaunting
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.ExtraPhase as ExtraPhase
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.Fight as Fight
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FlipCoin as FlipCoin
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.ForbidAttack as ForbidAttack
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GrantCopyCast as GrantCopyCast
import qualified Parun.Types.GrantLookAtExiled as GrantLookAtExiled
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Guess as Guess
import qualified Parun.Types.GuessSubject as GuessSubject
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.Happening as Happening
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.InstructionR as InstructionR
import qualified Parun.Types.InstructionRewrite as InstructionRewrite
import qualified Parun.Types.JoinAttack as JoinAttack
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.KeywordCount as KeywordCount
import qualified Parun.Types.KeywordTally as KeywordTally
import qualified Parun.Types.LaterPayment as LaterPayment
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LegalityTable as LegalityTable
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.MakeForetold as MakeForetold
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaInstead as ManaInstead
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Meld as Meld
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.NameLikeness as NameLikeness
import qualified Parun.Types.NamedCopySource as NamedCopySource
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.NextDamageInstance as NextDamageInstance
import qualified Parun.Types.NextDamageOutcome as NextDamageOutcome
import qualified Parun.Types.NextStepOf as NextStepOf
import qualified Parun.Types.NextWindow as NextWindow
import qualified Parun.Types.NextWindowOf as NextWindowOf
import qualified Parun.Types.ObjectDamage as ObjectDamage
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.OfferNamedCopy as OfferNamedCopy
import qualified Parun.Types.OnePer as OnePer
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.PaidResource as PaidResource
import qualified Parun.Types.Pair as Pair.Type
import qualified Parun.Types.PayAny as PayAny
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.PerCreature as PerCreature
import qualified Parun.Types.Performance as Performance
import qualified Parun.Types.PerformerR as PerformerR
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseAnchor as PhaseAnchor
import qualified Parun.Types.PhaseGrant as PhaseGrant
import qualified Parun.Types.PhaseOut as PhaseOut
import qualified Parun.Types.PhasePattern as PhasePattern
import qualified Parun.Types.PhaseR as PhaseR
import qualified Parun.Types.PhaseRewrite as PhaseRewrite
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.Planeswalk as Planeswalk
import qualified Parun.Types.PlayAllowance as PlayAllowance
import qualified Parun.Types.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.PlaysLand as PlaysLand
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PreventAllDamage as PreventAllDamage
import qualified Parun.Types.PreventNextDamage as PreventNextDamage
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingTable as PrintingTable
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.PutCounterOfEachKind as PutCounterOfEachKind
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersFrom as PutCountersFrom
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.PutSticker as PutSticker
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.RandomCardInGraveyard as RandomCardInGraveyard
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RecipientRef as RecipientRef
import qualified Parun.Types.RedirectDamage as RedirectDamage
import qualified Parun.Types.RedirectDestination as RedirectDestination
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.RemoveCommanderDamage as RemoveCommanderDamage
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.RemoveFromCombat as RemoveFromCombat
import qualified Parun.Types.RemoveFromGame as RemoveFromGame
import qualified Parun.Types.Repeat as Repeat
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.RequireAttack as RequireAttack
import qualified Parun.Types.RequireBlock as RequireBlock
import qualified Parun.Types.ReselectAttack as ReselectAttack
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.RollDie as RollDie
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.SacrificeCause as SacrificeCause
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.Scaling as Scaling
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SetClassLevel as SetClassLevel
import qualified Parun.Types.SetHalfLocked as SetHalfLocked
import qualified Parun.Types.SetOwner as SetOwner
import qualified Parun.Types.SetX as SetX
import qualified Parun.Types.ShownCards as ShownCards
import qualified Parun.Types.Shows as Shows
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Types.SkipPhase as SkipPhase
import qualified Parun.Types.SkipWindow as SkipWindow
import qualified Parun.Types.SlotArity as SlotArity
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceDealtDamage as SourceDealtDamage
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.SpecialAction as SpecialAction
import qualified Parun.Types.SpecializeInto as SpecializeInto
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.SpellTally as SpellTally
import qualified Parun.Types.SpendManaAsThough as SpendManaAsThough
import qualified Parun.Types.SpendScope as SpendScope
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.StepEdge as StepEdge
import qualified Parun.Types.Subtype as Subtype.Type
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.Superlative as Superlative
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TargetedSubject as TargetedSubject
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.TimesHappened as TimesHappened
import qualified Parun.Types.TokenPlus as TokenPlus
import qualified Parun.Types.TokenR as TokenR
import qualified Parun.Types.TopOfGraveyard as TopOfGraveyard
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.Transform as Transform
import qualified Parun.Types.TriggerAbilityOf as TriggerAbilityOf
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnFaceDown as TurnFaceDown
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure
import qualified Parun.Types.TurnUpR as TurnUpR
import qualified Parun.Types.TurnUpRewrite as TurnUpRewrite
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Undesignate as Undesignate
import qualified Parun.Types.Untap as Untap
import qualified Parun.Types.UntapR as UntapR
import qualified Parun.Types.UntapRewrite as UntapRewrite
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Vote as Vote
import qualified Parun.Types.VoteChoices as VoteChoices
import qualified Parun.Types.VoteObjects as VoteObjects
import qualified Parun.Types.WaiveRule as WaiveRule
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.WhileLimit as WhileLimit
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR
import qualified Parun.Types.ZoneScope as ZoneScope

-- Every Quantity a Duration holds, off the same enumeration. The Count walk's
-- twin, for the readers that need the Quantity itself rather than the Counts
-- under it.
durationQuantities :: Duration.Duration -> [Quantity.Type.Quantity]
durationQuantities = Foldable.concatMap Resolve.conditionQuantities . CardSpec.durationConditions

-- Every Quantity one effect carries, in its ObjectRefs and in its own fields:
-- ownCounts' twin, which keeps what Counts lose (Quantity.AgainstSlot).
--
-- No recursion into a nested effect list, which effectWithNested has already
-- flattened, nor into a MINTED object's text, evaluated in a resolution of its
-- own.
effectQuantities :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [Quantity.Type.Quantity]
effectQuantities effect = Foldable.concatMap Resolve.objectRefQuantities (Resolve.effectObjectRefs effect) <> ownQuantities effect

-- effectQuantities' half that is not an ObjectRef's: Parun.Engine.Children's
-- traversal at Const, nested effects, minted cards and replacements left out.
-- It differs from ownCounts at the entry riders, whose per-kind count is a
-- Quantity Resolve.slotsOf reads and ownCounts leaves to the Filter sweep.
ownQuantities :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [Quantity.Type.Quantity]
ownQuantities =
  Const.getConst
    . Children.effectChildren
      Children.effectLeaves
        { Children.onQuantity = \quantity -> Const.Const [quantity],
          Children.onDuration = Const.Const . durationQuantities,
          Children.onCondition = Const.Const . Resolve.conditionQuantities,
          Children.onModification = Const.Const . Projection.quantitiesOf,
          Children.onEntryRiders = Const.Const . Resolve.riderQuantities,
          Children.onPlacement = Const.Const . Resolve.placementQuantities,
          Children.onFaceDown = \listed ->
            Const.Const
              ( foldMap (\(Power.MkPower quantity) -> [quantity]) (FaceDownCharacteristics.power listed)
                  <> foldMap (\(Toughness.MkToughness quantity) -> [quantity]) (FaceDownCharacteristics.toughness listed)
              ),
          Children.onMovedKinds = Const.Const . Maybe.maybeToList . MovedKinds.quantityOf,
          Children.onRemovalCount = Const.Const . Maybe.maybeToList . RemovalCount.quantityOf,
          Children.onChosenPermanents = Const.Const . Resolve.chosenPermanentsQuantities
        }

-- Quantity.AgainstSlot aimed at Binding.paidMana, at the top.
againstPaidMana :: Quantity.Type.Quantity -> Bool
againstPaidMana quantity = case quantity of
  Quantity.Type.AgainstSlot (AgainstSlot.MkAgainstSlot slot _) -> slot == Binding.paidMana
  _ -> False

-- Anywhere in `quantity`, a payment's mana (Binding.paidMana) read for
-- anything but the mana spent: Parun.Engine.Quantity's AgainstSlot arm
-- answers only Quantity.ManaSpent there, and sums of it. Or a tap's
-- (Binding.producedMana) read at all: it says the types and no amount.
misaimedAtPaidMana :: Quantity.Type.Quantity -> Bool
misaimedAtPaidMana quantity =
  let spentOnly q = case q of
        Quantity.Type.ManaSpent _ -> True
        Quantity.Type.Arithmetic (Arithmetic.Plus (Plus.MkPlus left right)) -> spentOnly left && spentOnly right
        _ -> False
   in case quantity of
        Quantity.Type.AgainstSlot (AgainstSlot.MkAgainstSlot slot _) | slot == Binding.producedMana -> True
        Quantity.Type.AgainstSlot (AgainstSlot.MkAgainstSlot slot inner) | slot == Binding.paidMana -> not (spentOnly inner)
        _ -> Monoid.getAny (Const.getConst (Children.quantityChildren (Children.descendingQuantities (Const.Const . Monoid.Any . misaimedAtPaidMana)) quantity))

-- The shapes CR 208.1 and CR 208.2 allow in a printed power or toughness box:
-- "two numbers separated by a slash", or a value that "includes a star (*)" --
-- so a Literal, a bare Star, and the Plus and Negate that compose them into
-- Tarmogoyf's 1+* and Shapeshifter's 7-*. Exhaustive rather than a fallthrough: a new Quantity constructor must
-- say whether a card can print it, and -Werror is what asks.
printedBoxQuantity :: Quantity.Type.Quantity -> Bool
printedBoxQuantity quantity = case quantity of
  Quantity.Type.Literal _ -> True
  Quantity.Type.Star -> True
  -- CR 208.2's composite box. Recursive on both sides, so 1+* is accepted and
  -- 1 + "the number of creatures you control" is not.
  Quantity.Type.Arithmetic arithmetic -> case arithmetic of
    Arithmetic.Plus (Plus.MkPlus left right) -> printedBoxQuantity left && printedBoxQuantity right
    Arithmetic.Quotient {} -> False
    Arithmetic.Times {} -> False
    Arithmetic.Exponentiation {} -> False
    Arithmetic.SquareRoot {} -> False
    Arithmetic.NonNegative {} -> False
    Arithmetic.Negate inner -> printedBoxQuantity inner
  Quantity.Type.AtMost {} -> False
  Quantity.Type.Measure _ -> False
  Quantity.Type.Intensity -> False
  Quantity.Type.ManaSymbolCount _ -> False
  Quantity.Type.GenericMana -> False
  Quantity.Type.InSlot _ -> False
  Quantity.Type.Share _ -> False
  Quantity.Type.WasBound _ -> False
  Quantity.Type.BoundCount _ -> False
  Quantity.Type.UniqueVowelsOnSticker _ -> False
  Quantity.Type.VotesReceived _ -> False
  Quantity.Type.Count {} -> False
  Quantity.Type.ManaCount {} -> False
  Quantity.Type.LifeTotal {} -> False
  Quantity.Type.StartingLifeTotal {} -> False
  Quantity.Type.StartingDeckSize {} -> False
  Quantity.Type.MinimumDeckSize {} -> False
  Quantity.Type.Speed {} -> False
  Quantity.Type.IsMonarch {} -> False
  Quantity.Type.Boons {} -> False
  Quantity.Type.HasDaytime {} -> False
  Quantity.Type.HasPlayerDesignation {} -> False
  Quantity.Type.IsStartingPlayer {} -> False
  Quantity.Type.PlayedWholePool {} -> False
  Quantity.Type.WasWayBehind {} -> False
  Quantity.Type.NamedOutsideTheGame {} -> False
  Quantity.Type.IsActivePlayer {} -> False
  Quantity.Type.TurnsBegun {} -> False
  Quantity.Type.PlayerCounters {} -> False
  -- CR 700.5 reads the board, which CR 208.2's printed box cannot name. Daxos,
  -- Blessed by the Sun's "toughness is equal to your devotion to white" is a
  -- characteristic-defining ABILITY (CR 604.3), not a printed box.
  Quantity.Type.Devotion {} -> False
  -- CR 700.8 reads the board, as Devotion does.
  Quantity.Type.PartySize {} -> False
  Quantity.Type.ObjectCounters {} -> False
  Quantity.Type.ObjectCountersOfAnyKind -> False
  Quantity.Type.CountersMovedThisTurn {} -> False
  Quantity.Type.LettersOnNameStickers _ -> False
  Quantity.Type.LettersInName _ -> False
  Quantity.Type.ComponentsNamed _ -> False
  Quantity.Type.NameStickers _ -> False
  Quantity.Type.PowerOfStickers -> False
  Quantity.Type.ToughnessOfStickers -> False
  Quantity.Type.HasDesignation {} -> False
  Quantity.Type.DesignationValue {} -> False
  Quantity.Type.StoredResultsOfSameValue -> False
  Quantity.Type.ItsDieResult -> False
  Quantity.Type.ClassLevel -> False
  Quantity.Type.WasForetold -> False
  Quantity.Type.TributeWasPaid -> False
  Quantity.Type.TimesPaid {} -> False
  Quantity.Type.CastUsing {} -> False
  Quantity.Type.TagWasSpent {} -> False
  Quantity.Type.TagWasSpentOfOwnColor {} -> False
  Quantity.Type.ChosenColorsItIs -> False
  Quantity.Type.ChosenSubtypes -> False
  Quantity.Type.ChosenNumber {} -> False
  Quantity.Type.NotedNumber _ -> False
  Quantity.Type.Tracked _ -> False
  Quantity.Type.ManaSpent _ -> False
  Quantity.Type.WasToken -> False
  Quantity.Type.WasAttacking _ -> False
  Quantity.Type.WasBlocking _ -> False
  Quantity.Type.WasBlockedThisTurn -> False
  Quantity.Type.Convokers -> False
  Quantity.Type.ControlGained {} -> False
  Quantity.Type.PlayedBy {} -> False
  Quantity.Type.MotivatedBy {} -> False
  Quantity.Type.LaterPaymentsOffered -> False
  Quantity.Type.DamageDealtThisTurn _ -> False
  Quantity.Type.OpponentsAttacked {} -> False
  Quantity.Type.AttackersDeclaredThisTurn {} -> False
  Quantity.Type.AttackersDeclaredThisCombat -> False
  Quantity.Type.DeclaredDuring {} -> False
  Quantity.Type.AttackersInTheirLastTurn {} -> False
  Quantity.Type.Tallied {} -> False
  Quantity.Type.LifeChanged {} -> False
  Quantity.Type.PlayersDealtDamage {} -> False
  Quantity.Type.DamageDealtToPlayersThisTurn {} -> False
  Quantity.Type.SpellsCast {} -> False
  Quantity.Type.TimesHappened _ -> False
  Quantity.Type.ActivationsThisTurn _ -> False
  Quantity.Type.RollTotalsThisTurn _ -> False
  Quantity.Type.PermanentsDiedThisTurn -> False
  Quantity.Type.MostSourcesOnStack -> False
  Quantity.Type.TurnIs _ -> False
  Quantity.Type.DamagePreventedThisWay -> False
  Quantity.Type.CardsExiledWithSource -> False
  Quantity.Type.SpellsCastUsingThisTurn {} -> False
  Quantity.Type.InstructedThisTurn {} -> False
  Quantity.Type.PhasesBegunThisTurn {} -> False
  Quantity.Type.SubgamesThisMatch -> False
  Quantity.Type.Recorded {} -> False
  Quantity.Type.CommanderColors {} -> False
  Quantity.Type.CompletedDungeon {} -> False
  Quantity.Type.NoteTally {} -> False
  Quantity.Type.EnteredThisTurn -> False
  Quantity.Type.PlaneswalkedTo _ -> False
  Quantity.Type.EnteredFrom {} -> False
  Quantity.Type.WasCastFrom {} -> False
  Quantity.Type.BlockersBeyond _ -> False
  -- ENGINE-ONLY (Parun.Types.Quantity's own header): no printed box may
  -- contain it, which this lint is what enforces.
  Quantity.Type.StationMeasure -> False
  Quantity.Type.ControllerGranted _ -> False
  Quantity.Type.AsCast {} -> False
  Quantity.Type.AsLastIn {} -> False
  Quantity.Type.AgainstSlot {} -> False
  -- AgainstSlot's answer: CR 607.2a's linked pile is read off the board, which
  -- a printed box (CR 208.2) cannot name.
  Quantity.Type.AgainstExiledPile {} -> False
  Quantity.Type.AgainstLastCardExiledWith {} -> False

-- Does this face print a power or toughness box CR 208.1/208.2 could not print?
--
-- Projection.baseCharacteristics evaluates the printed box at the projection's
-- SEED, before any layer has run, so a Count there would read either an empty
-- board or, over Scope.InHistory and Scope.OverPlayers, LIVE state that changes
-- under the object; see #156.
--
-- A lint and not a codec rule, scoped to a card's own faces through `anyFace`,
-- because CR 111.3 lets a creating effect define a token's power and toughness
-- by a computed value (Rootha, Mastering the Moment), which
-- Resolve.bakeTokenCharacteristics settles as the token is created.
printedBoxOffends :: Face.Face Card.Type.Card -> Bool
printedBoxOffends card =
  not
    ( Foldable.all
        printedBoxQuantity
        ( fmap Power.unwrap (Maybe.maybeToList (Face.power card))
            <> fmap Toughness.unwrap (Maybe.maybeToList (Face.toughness card))
        )
    )

-- CR 614.1a: a token replacement that neither scales, adds a lot nor takes
-- control replaces the event with itself, which no printing says. The fields are
-- elided on the wire, so the codec cannot refuse such a row; card data is held to it here.
--
-- Unprinted: one running effects in the tokens' place that also scales them or
-- takes control, whose match (Replacement.sparedTokens) reads the count unscaled.
--
-- Exhaustive rather than a wildcard, this file's discipline for a sum.
idleTokenRowOffends :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
idleTokenRowOffends replacement = case replacement of
  ReplacementEffect.TokenR (TokenR.MkTokenR _ scaling plus underYourControl _) -> case plus of
    Nothing -> Maybe.isNothing scaling && not underYourControl
    Just (TokenPlus.RunEffects _ _) -> Maybe.isJust scaling || underYourControl
    Just (TokenPlus.One _) -> False
    Just (TokenPlus.ThatMany _) -> False
    Just (TokenPlus.Instead _) -> False
    Just (TokenPlus.InsteadCopies _) -> False
  ReplacementEffect.DamageR {} -> False
  ReplacementEffect.CounterR {} -> False
  ReplacementEffect.CounterLossR {} -> False
  ReplacementEffect.ZoneChangeR {} -> False
  ReplacementEffect.EntryR {} -> False
  ReplacementEffect.DestructionR _ -> False
  ReplacementEffect.TurnUpR {} -> False
  ReplacementEffect.AttachR {} -> False
  ReplacementEffect.TransformR {} -> False
  ReplacementEffect.SetInMotionR {} -> False
  ReplacementEffect.UntapR _ -> False
  ReplacementEffect.LifeLossR {} -> False
  ReplacementEffect.LifeGainR {} -> False
  ReplacementEffect.DrawR {} -> False
  ReplacementEffect.DrawCountR {} -> False
  ReplacementEffect.InstructionR {} -> False
  ReplacementEffect.DieRollR {} -> False
  ReplacementEffect.PerformerR {} -> False
  ReplacementEffect.ManaR {} -> False
  ReplacementEffect.BonusR {} -> False
  ReplacementEffect.GameLossR {} -> False
  ReplacementEffect.CounteringR {} -> False
  ReplacementEffect.PlaneswalkR {} -> False
  ReplacementEffect.PhaseR _ -> False

-- The non-vacuity half of idleTokenRowOffends' lint, isPhaseR's shape.
isTokenR :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
isTokenR replacement = case replacement of
  ReplacementEffect.TokenR _ -> True
  _ -> False

-- #437: does this replacement carry a PhasePattern with a BAKED player in it?
-- Card data writes PhasePattern.whosePhase relative to the row's "you"; Among is
-- baked by the engine from a resolution or a pending turn. The codec accepts
-- both, so this lint fences Among, and InSlot until a card's skip names a slot.
--
-- A LINT rather than a type-level split, as for Modification.SetController
-- (#199): the engine and card data share the whole sum. Exhaustive, so a second
-- pattern-carrying replacement breaks this build.
phasePatternOffends :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
phasePatternOffends replacement = case replacement of
  ReplacementEffect.PhaseR r -> case PhasePattern.whosePhase (PhaseR.phases r) of
    ControllerRelation.Among _ -> True
    ControllerRelation.InSlot _ -> True
    ControllerRelation.Related _ -> False
    (ControllerRelation.NamedBySource SourcePlayer.Enchanted) -> False
    (ControllerRelation.NamedBySource SourcePlayer.HostController) -> False
    (ControllerRelation.NamedBySource SourcePlayer.Chosen) -> False
    (ControllerRelation.NamedBySource (SourcePlayer.LastChoseWord _)) -> False
    (ControllerRelation.NamedBySource SourcePlayer.Defending) -> False
    (ControllerRelation.NamedBySource SourcePlayer.Attacking) -> False
    (ControllerRelation.NamedBySource SourcePlayer.AttackedThisTurn) -> False
    (ControllerRelation.NamedBySource SourcePlayer.Owner) -> False
    (ControllerRelation.NamedBySource SourcePlayer.Controller) -> False
    ControllerRelation.Neighbor _ _ -> False
  ReplacementEffect.CounterR {} -> False
  ReplacementEffect.CounterLossR {} -> False
  ReplacementEffect.ZoneChangeR {} -> False
  ReplacementEffect.EntryR {} -> False
  ReplacementEffect.DamageR {} -> False
  ReplacementEffect.DestructionR _ -> False
  ReplacementEffect.TokenR {} -> False
  ReplacementEffect.TurnUpR {} -> False
  ReplacementEffect.AttachR {} -> False
  ReplacementEffect.TransformR {} -> False
  ReplacementEffect.SetInMotionR {} -> False
  ReplacementEffect.UntapR _ -> False
  ReplacementEffect.LifeLossR {} -> False
  ReplacementEffect.LifeGainR {} -> False
  ReplacementEffect.DrawR {} -> False
  ReplacementEffect.DrawCountR {} -> False
  ReplacementEffect.InstructionR {} -> False
  ReplacementEffect.DieRollR {} -> False
  ReplacementEffect.PerformerR {} -> False
  ReplacementEffect.ManaR {} -> False
  ReplacementEffect.BonusR {} -> False
  ReplacementEffect.GameLossR {} -> False
  ReplacementEffect.CounteringR {} -> False
  ReplacementEffect.PlaneswalkR {} -> False

-- CR 614.1a: an InstructionR or a PerformerR pairing an instruction with a
-- rewrite its funnel cannot carry out. Both types admit every pair, and these
-- go silently wrong:
--
-- - DrawInstead on anything but a scry. Event.proposeFlips flips one coin
--   anyway (CR 614.6), and a draw instruction replaced by a draw instruction
--   re-proposes itself through a fresh CR 616.1 loop, where CR 614.5 no longer
--   keeps the row off it.
-- - A scaling that can settle at zero (Subtract, Halve, Multiply 0). A scry 0
--   still records CR 701.22d's event, where CR 701.22b says no scry happens,
--   and a flip of no coins asks for one.
-- - RollD20Instead on anything but a flip: only Event.proposeFlips reads a roll
--   back as what it replaced.
-- - ReturnSourceInstead on anything but a learn. Only Retriever Phoenix prints
--   it, and a flip, a WouldThrow, has no road for it.
-- - PutCountersInstead on anything but empowering Jace, which Remnants of
--   Beleren alone prints, for the same reason.
-- - PerformFirst on a flip, which is a WouldThrow and not the WouldPerform its
--   arm reads, or performing first anything but a draw or a scry, the only
--   instructions Event.performOnce carries out.
-- - SetTo on a flip, for PerformFirst's reason, and SetTo 0, a scaling settling
--   at zero.
-- - A PerformerR naming an instruction no permanent carries out: only an
--   assembly, a connive and an explore name their performer.
-- - Unprinted: an InstructionR naming an explore, which a permanent and not a
--   player carries out (CR 701.44a).
--
-- Exhaustive rather than a wildcard, this file's discipline for a sum.
instructionRowOffends :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
instructionRowOffends replacement =
  let rewriteOffends instruction rewrite = case rewrite of
        InstructionRewrite.DrawInstead -> instruction /= PlayerInstruction.Scry
        InstructionRewrite.RollD20Instead -> instruction /= PlayerInstruction.FlipCoin
        InstructionRewrite.PerformFirst first ->
          instruction == PlayerInstruction.FlipCoin
            || Foldable.notElem first [PlayerInstruction.DrawCards, PlayerInstruction.Scry]
        InstructionRewrite.ReturnSourceInstead -> instruction /= PlayerInstruction.Learn
        InstructionRewrite.PutCountersInstead _ -> instruction /= PlayerInstruction.EmpowerJace
        InstructionRewrite.SetTo count -> instruction == PlayerInstruction.FlipCoin || count == 0
        InstructionRewrite.Scaled scaling -> case scaling of
          Scaling.Multiply m -> m == 0
          -- A computed quantity can be negative (CR 107.1b) and so reach zero.
          Scaling.AddMore quantity -> case quantity of
            Quantity.Type.Literal n -> n < 0
            _ -> True
          Scaling.Subtract _ -> True
          Scaling.Halve -> True
          Scaling.Exactly quantity -> case quantity of
            Quantity.Type.Literal n -> n <= 0
            _ -> True
   in case replacement of
        ReplacementEffect.InstructionR row ->
          InstructionR.instruction row == PlayerInstruction.Explore
            || rewriteOffends (InstructionR.instruction row) (InstructionR.rewrite row)
        ReplacementEffect.PerformerR row ->
          Foldable.notElem (PerformerR.instruction row) [PlayerInstruction.Assemble, PlayerInstruction.Connive, PlayerInstruction.Explore]
            || rewriteOffends (PerformerR.instruction row) (PerformerR.rewrite row)
        ReplacementEffect.PhaseR _ -> False
        ReplacementEffect.CounterR {} -> False
        ReplacementEffect.CounterLossR {} -> False
        ReplacementEffect.ZoneChangeR {} -> False
        ReplacementEffect.EntryR {} -> False
        ReplacementEffect.DamageR {} -> False
        ReplacementEffect.DestructionR _ -> False
        ReplacementEffect.TokenR {} -> False
        ReplacementEffect.TurnUpR {} -> False
        ReplacementEffect.AttachR {} -> False
        ReplacementEffect.TransformR {} -> False
        ReplacementEffect.SetInMotionR {} -> False
        ReplacementEffect.UntapR _ -> False
        ReplacementEffect.LifeLossR {} -> False
        ReplacementEffect.LifeGainR {} -> False
        ReplacementEffect.DrawR {} -> False
        ReplacementEffect.DrawCountR {} -> False
        ReplacementEffect.DieRollR {} -> False
        ReplacementEffect.ManaR {} -> False
        ReplacementEffect.BonusR {} -> False
        ReplacementEffect.GameLossR {} -> False
        ReplacementEffect.CounteringR {} -> False
        ReplacementEffect.PlaneswalkR {} -> False

isInstructionR :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
isInstructionR replacement = case replacement of
  ReplacementEffect.InstructionR _ -> True
  ReplacementEffect.PerformerR _ -> True
  _ -> False

-- Every replacement shape the codec accepts and no card may author. A card
-- cannot name an ObjectId or a PlayerId, so the recipient a shield covers (CR
-- 615.3, 615.7), CR 609.7a's chosen SOURCE and CR 615.7's remaining amount are
-- for Resolve to write; a card says "a source of your choice" through an
-- effect's chosenSource Filter. CR 122.1c's pair is engine-only because a RULE
-- creates it off a permanent's counters.
--
-- ControllerRelation.Among, the players a resolution named, is likewise only an
-- install's to bake. So is Neighbor, which no printed pattern watches
-- (Replacement.relationHolds).
--
-- Exhaustive rather than a wildcard, this file's discipline for a sum.
engineOnlyOffends :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
engineOnlyOffends replacement =
  let isAmong rel = case rel of
        ControllerRelation.Among _ -> True
        ControllerRelation.Related _ -> False
        ControllerRelation.NamedBySource _ -> False
        ControllerRelation.InSlot _ -> False
        ControllerRelation.Neighbor _ _ -> True
   in Foldable.any isAmong (Resolve.relationsOf replacement) || engineOnlyArmOffends replacement

-- Unprinted: a replacement row watching the SOURCE's chosen player anywhere but
-- a damage recipient (Sawhorn Nemesis's) -- "if the chosen player would draw",
-- say. Replacement.relationHolds would read it; no card prints one. A DamageR's
-- one relation is that recipient (Resolve.overRelations).
chosenRelationOffends :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
chosenRelationOffends replacement = case replacement of
  ReplacementEffect.DamageR _ -> False
  _ -> Foldable.elem (ControllerRelation.NamedBySource SourcePlayer.Chosen) (Resolve.relationsOf replacement)

engineOnlyArmOffends :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
engineOnlyArmOffends replacement = case replacement of
  -- `whatRecipient` and `whoRecipient` beside it are the PRINTED halves and are
  -- not swept: a card may describe the recipient it shields (Stormwild Capridor)
  -- and name CR 109.5's relation to the row's controller (Divine Deflection's
  -- "to you"), it just may not name one by id. The REWRITE's destination is the
  -- same split one field over -- DamageRewrite.RedirectMatching describes and is
  -- printed (Pariah), a Fixed DamageRewrite.Redirect names and is swept.
  ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern rewrite _ _ _) ->
    Maybe.isJust (DamagePattern.whichRecipient damagePattern) || Maybe.isJust (DamagePattern.whichSource damagePattern) || engineMintedDamage rewrite
  -- CR 122.1c's destruction half is engine-minted for the same reason its damage
  -- half is, so the sweep reaches it through this arm rather than through a lint
  -- of its own.
  ReplacementEffect.DestructionR (DestructionR.MkDestructionR _ rewrite) -> engineMintedDestruction rewrite
  -- CR 122.1d's row is engine-minted for CR 122.1c's reason; Bewitching
  -- Leechcraft's printed rewrite shares the arm, so the test is per rewrite.
  ReplacementEffect.UntapR (UntapR.MkUntapR _ _ rewrite) -> case rewrite of
    UntapRewrite.RemoveStunCounter -> True
    UntapRewrite.RemoveCounterToUntap _ -> False
    UntapRewrite.RunEffects _ -> False
  ReplacementEffect.PhaseR _ -> False
  ReplacementEffect.CounterR {} -> False
  ReplacementEffect.CounterLossR {} -> False
  ReplacementEffect.ZoneChangeR {} -> False
  ReplacementEffect.EntryR {} -> False
  ReplacementEffect.TokenR {} -> False
  -- Every printing writes this arm whole -- CR 109.5's relation, the cause, and a
  -- rewrite that is a printed floor, a printed scaling or a printed instead-clause
  -- name nothing an engine has to bake -- so nothing here is engine-only.
  ReplacementEffect.LifeLossR {} -> False
  -- Boon Reflection writes this arm whole -- CR 109.5's relation and a printed
  -- scaling name nothing an engine has to bake. LifeLossR's answer, and for its
  -- reason.
  ReplacementEffect.LifeGainR {} -> False
  -- Words of Worship writes this arm whole -- CR 109.5's relation and a printed
  -- amount of life name nothing an engine has to bake -- so nothing here is
  -- engine-only. LifeLossR's answer, and for its reason.
  ReplacementEffect.DrawR {} -> False
  ReplacementEffect.DrawCountR {} -> False
  ReplacementEffect.InstructionR {} -> False
  ReplacementEffect.DieRollR {} -> False
  ReplacementEffect.PerformerR {} -> False
  ReplacementEffect.ManaR {} -> False
  ReplacementEffect.BonusR {} -> False
  ReplacementEffect.GameLossR {} -> False
  ReplacementEffect.CounteringR {} -> False
  ReplacementEffect.PlaneswalkR {} -> False
  ReplacementEffect.TurnUpR {} -> False
  ReplacementEffect.AttachR {} -> False
  ReplacementEffect.TransformR {} -> False
  ReplacementEffect.SetInMotionR {} -> False

-- Is this damage rewrite one the ENGINE mints and no card may print?
--
-- - CR 615.7 versus CR 615.10: a counted shield is generated by a resolution,
--   never by the static ability a card prints.
-- - CR 122.1c: the prevention shield counters create is created by the RULE
--   (Parun.Engine.Projection.shieldOf).
-- - CR 614.9: a redirection whose Fixed destination names an ObjectId or a
--   PlayerId, which only Resolve's RedirectDamage arm produces (#2378). A
--   ControllerOf destination names neither.
engineMintedDamage :: DamageRewrite.DamageRewrite (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
engineMintedDamage rewrite = case rewrite of
  DamageRewrite.PreventNext _ -> True
  DamageRewrite.PreventRemovingShieldCounter -> True
  -- Rock Hydra prints its own.
  DamageRewrite.PreventRemovingCounters _ -> False
  DamageRewrite.PreventAll -> False
  -- CR 615.10's counterpart to that first rule: a shield with an amount that a
  -- STATIC ability prints (Temple Altisaur), which names nothing an engine has to
  -- bake.
  DamageRewrite.PreventAllBut _ -> False
  -- CR 702.64a's ceiling is the same kind of printed amount, and rule 702.64a is
  -- the rulebook rather than a card, so nothing here is baked either.
  DamageRewrite.PreventUpTo {} -> False
  -- Gisela, Blade of Goldnight prints hers.
  DamageRewrite.PreventHalf _ -> False
  DamageRewrite.Scale _ -> False
  DamageRewrite.Redirect destination -> case destination of
    RedirectDestination.Fixed _ -> True
    -- A controller read at the event: no id, so a static redirection a card
    -- prints may say it (Harsh Judgment, Treacherous Link).
    RedirectDestination.ControllerOf _ -> False
  -- Redirect with CR 615.7's countdown: the remaining amount is engine-written
  -- for PreventNext's reason, whatever the destination names.
  DamageRewrite.RedirectNext _ _ -> True
  -- CR 614.9's redirection with the destination DESCRIBED rather than named,
  -- which is exactly the shape a card may print: Pariah's "dealt to enchanted
  -- creature instead" is a Filter and names no id.
  DamageRewrite.RedirectMatching _ -> False
  -- CR 614.1a's "instead [do something]" is a card's own sentence: the effects
  -- are card data and the rewrite names no id (Kill-Suit Cultist).
  DamageRewrite.RunEffects _ _ -> False
  -- Minted from Illusionary Mask's face-down status
  -- (Parun.Types.FaceDownState's `turnsUpBefore`), which is where a card writes
  -- it instead.
  DamageRewrite.TurnFaceUp -> True
  DamageRewrite.AlsoToSourceController -> True
  DamageRewrite.AddDieRoll _ -> False
  DamageRewrite.HealSourceFirst -> False

-- The destruction half of the same question. CR 701.19a's regeneration IS printed
-- (Drudge Skeletons), where CR 122.1c's removal and CR 702.89a's umbra armor are
-- minted -- the latter from Parun.Types.Keyword's UmbraArmor, which is what a card
-- writes instead (Hyena Umbra).
engineMintedDestruction :: DestructionRewrite.DestructionRewrite effect -> Bool
engineMintedDestruction rewrite = case rewrite of
  DestructionRewrite.RemoveShieldCounter -> True
  DestructionRewrite.UmbraArmor -> True
  DestructionRewrite.Regenerate _ -> False
  DestructionRewrite.Heal _ -> False
  -- Crackling Emergence's own sentence, card data like DamageRewrite.RunEffects.
  DestructionRewrite.RunEffects _ -> False

-- A destruction replacement's instead-effects, unless each names its objects
-- by slot and is one that moves or modifies them unasked: a sacrifice of a
-- named permanent, a continuous effect on one, a control change of one.
-- Anything else may ask before it moves ("CR 614.1a no destruction replacement
-- asks before it moves"). A regeneration's rider must also not name the row's
-- source, which Parun.Engine.Replacement's readsSource does not read for it.
destructionAsksOffends :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
destructionAsksOffends replacement =
  let named ref = case ref of
        ObjectRef.InSlot _ -> True
        _ -> False
      quiet effect = case effect of
        Effect.Sacrifice sacrifice -> named (SacrificeEffect.ref sacrifice)
        Effect.ModifyTarget modify -> named (ModifyTarget.ref modify)
        Effect.GainControl gain -> named (GainControl.ref gain)
        _ -> False
      quietRider effect = quiet effect && Foldable.notElem (ObjectRef.InSlot Binding.triggerSource) (fmap snd (effectObjectRefs effect))
   in case replacement of
        ReplacementEffect.DestructionR (DestructionR.MkDestructionR _ (DestructionRewrite.RunEffects effects)) -> not (Foldable.all quiet effects)
        ReplacementEffect.DestructionR (DestructionR.MkDestructionR _ (DestructionRewrite.Regenerate rider)) -> not (Foldable.all quietRider rider)
        _ -> False

-- The non-vacuity half of destructionAsksOffends' lint.
isDestructionRunEffects :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
isDestructionRunEffects replacement = case replacement of
  ReplacementEffect.DestructionR (DestructionR.MkDestructionR _ (DestructionRewrite.RunEffects _)) -> True
  _ -> False

-- The non-vacuity half of the same lint: is this the replacement that carries a
-- PhasePattern at all? A wildcard is right here, where it is not above -- this
-- asks "did the sweep have anything to look at", not "is it well-formed".
isPhaseR :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
isPhaseR replacement = case replacement of
  ReplacementEffect.PhaseR _ -> True
  _ -> False

-- CR 500.11 / 614.10a: a turn skip is spent by the turn it takes. A mandatory
-- PhaseR over a whole turn, static or floating, has no count of its own (a card
-- writes a SkipPhase, whose `count` and `uses` are that count), and an Unlimited
-- SkipPhase of a whole turn is never spent. An optional one (Time Vault) ends
-- when its controller declines, which CR 733.3 forces of a loop. One over extra
-- turns only (Stranglehold) is spent with the entry it skips.
turnSkipOffends :: (CardSpec.Surveyable a) => a -> Bool
turnSkipOffends card =
  let isTurnPhaseR replacement = case replacement of
        ReplacementEffect.PhaseR (PhaseR.MkPhaseR phasePattern PhaseRewrite.Skip) -> PhasePattern.whichPhase phasePattern == SkipWindow.WholeTurn TurnKind.AnyTurn
        _ -> False
   in Foldable.any isTurnPhaseR (CardSpec.cardReplacementEffects card) || Foldable.any unspentTurnSkip (CardSpec.cardAuthoredEffects card)

-- | A SkipPhase naming any whole turn and never spent.
unspentTurnSkip :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
unspentTurnSkip = maybe False ((== Uses.Unlimited) . SkipPhase.uses) . turnSkip

-- | The whole beginning phase as a PhaseSelector encodes.
beginningPhaseJson :: Value.Value
beginningPhaseJson = Codec.encode PhaseSelector.Codec.codec PhaseSelector.BeginningPhase

-- | How many times an encoding names the whole beginning phase outside a
-- "window" (Parun.Types.DuringPhase), the one position reading it by
-- containment rather than by its beginning or end.
beginningPhaseOutsideWindow :: Value.Value -> Int
beginningPhaseOutsideWindow value
  | value == beginningPhaseJson = 1
  | otherwise = case value of
      Value.Array a -> Foldable.sum (fmap beginningPhaseOutsideWindow (Array.unwrap a))
      Value.Object o ->
        Foldable.sum
          (fmap (beginningPhaseOutsideWindow . Pair.value) (filter (\p -> String.unwrap (Pair.name p) /= Text.pack "window") (Object.unwrap o)))
      Value.String _ -> 0
      Value.Null _ -> 0
      Value.Boolean _ -> 0
      Value.Number _ -> 0

-- | How many BecomesTargeted conditions in an encoding watch this subject. By
-- the condition's own key, since every NamedBySource carrier spells its arm alike.
targetedSubjects :: TargetedSubject.TargetedSubject -> Value.Value -> Int
targetedSubjects subject value =
  let field name o = Pair.value <$> Foldable.find ((== Text.pack name) . String.unwrap . Pair.name) (Object.unwrap o)
      here :: Int
      here = case value of
        Value.Object o
          | field "type" o == Just (Value.string "BecomesTargeted"),
            Just (Value.Object v) <- field "value" o,
            field "subject" v == Just (Codec.encode TargetedSubject.Codec.codec subject) ->
              1
        _ -> 0
   in here + case value of
        Value.Array a -> Foldable.sum (fmap (targetedSubjects subject) (Array.unwrap a))
        Value.Object o -> Foldable.sum (fmap (targetedSubjects subject . Pair.value) (Object.unwrap o))
        Value.String _ -> 0
        Value.Null _ -> 0
        Value.Boolean _ -> 0
        Value.Number _ -> 0

-- | Every subtree equal to `old` replaced by `new`.
substituteJson :: Value.Value -> Value.Value -> Value.Value -> Value.Value
substituteJson old new value
  | value == old = new
  | otherwise = case value of
      Value.Array a -> Value.Array (Array.MkArray (fmap (substituteJson old new) (Array.unwrap a)))
      Value.Object o -> Value.Object (Object.MkObject (fmap (\p -> p {Pair.value = substituteJson old new (Pair.value p)}) (Object.unwrap o)))
      Value.String _ -> value
      Value.Null _ -> value
      Value.Boolean _ -> value
      Value.Number _ -> value

-- | A SkipPhase naming any whole turn.
turnSkip :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Maybe SkipPhase.SkipPhase
turnSkip effect = case effect of
  Effect.SkipPhase e | SkipPhase.selector e == SkipWindow.WholeTurn TurnKind.AnyTurn -> Just e
  _ -> Nothing

-- TurnUpR.requiring and TurnUpR.paying, CR 702.37b's "if its megamorph cost was
-- paid to turn it face up", are a RULE's condition, minted by
-- Parun.Engine.Keyword.mintedReplacementsFor. A card's own CR 614.1e clause
-- states no procedure and applies down every road (Bubble Smuggler); see #987.
--
-- Exhaustive rather than a wildcard, so a second engine-baked field on this
-- class breaks this build.
turnUpRequiringOffends :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
turnUpRequiringOffends replacement = case replacement of
  ReplacementEffect.TurnUpR turnUpR -> Maybe.isJust (TurnUpR.requiring turnUpR) || Maybe.isJust (TurnUpR.paying turnUpR)
  ReplacementEffect.AttachR {} -> False
  ReplacementEffect.TransformR {} -> False
  ReplacementEffect.SetInMotionR {} -> False
  ReplacementEffect.CounterR {} -> False
  ReplacementEffect.CounterLossR {} -> False
  ReplacementEffect.ZoneChangeR {} -> False
  ReplacementEffect.EntryR {} -> False
  ReplacementEffect.DamageR {} -> False
  ReplacementEffect.DestructionR _ -> False
  ReplacementEffect.TokenR {} -> False
  ReplacementEffect.UntapR _ -> False
  ReplacementEffect.LifeLossR {} -> False
  ReplacementEffect.LifeGainR {} -> False
  ReplacementEffect.DrawR {} -> False
  ReplacementEffect.DrawCountR {} -> False
  ReplacementEffect.InstructionR {} -> False
  ReplacementEffect.DieRollR {} -> False
  ReplacementEffect.PerformerR {} -> False
  ReplacementEffect.ManaR {} -> False
  ReplacementEffect.BonusR {} -> False
  ReplacementEffect.GameLossR {} -> False
  ReplacementEffect.CounteringR {} -> False
  ReplacementEffect.PlaneswalkR {} -> False
  ReplacementEffect.PhaseR _ -> False

-- CR 614.1d and CR 707.9e are ENTRY riders -- "enters tapped", "enters with
-- additional counters" -- so a copy made as a permanent turns face up (CR
-- 614.1e) or becomes attached (CR 701.3a) has nowhere to put them, and
-- Parun.Engine.Event's TurnUpR and AttachR AsCopy arms place neither. A row
-- stating one is refused here rather than silently weakened. A wildcard is
-- right: this asks one rewrite one question.
nonEntryCopyRiderOffends :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
nonEntryCopyRiderOffends replacement =
  let riders asCopy = AsCopy.tapped asCopy || Foldable.any (\c -> Maybe.isJust (CopyClause.counters c) || CopyClause.copiedCounters c) (AsCopy.clauses asCopy)
   in case replacement of
        ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR _ _ _ (TurnUpRewrite.AsCopy asCopy)) -> riders asCopy
        ReplacementEffect.AttachR (AttachR.MkAttachR _ (AttachRewrite.AsCopy asCopy)) -> riders asCopy
        _ -> False

-- isPhaseR's twin: did the sweep above have anything to look at? A wildcard for
-- the same reason.
isTurnUpR :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
isTurnUpR replacement = case replacement of
  ReplacementEffect.TurnUpR _ -> True
  _ -> False

-- CR 615.5: only a PREVENTION effect includes an additional effect, so a rider
-- beside a rewrite that prevents nothing is a shape the type admits and the
-- rule does not.
--
-- Exhaustive rather than a wildcard, this file's discipline for a sum: an arm
-- that gains a riders field of its own must be classified here.
riderWithoutPreventionOffends :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
riderWithoutPreventionOffends replacement = case replacement of
  ReplacementEffect.DamageR (DamageR.MkDamageR _ rewrite riders _ _) -> not (Foldable.null riders) && not (preventsDamage rewrite)
  ReplacementEffect.CounterR {} -> False
  ReplacementEffect.CounterLossR {} -> False
  -- CR 614.1a's "instead exile it and ...": a redirect's riders are part of
  -- the modified event (CR 614.6), not CR 615.5's additional effect.
  ReplacementEffect.ZoneChangeR {} -> False
  ReplacementEffect.EntryR {} -> False
  ReplacementEffect.DestructionR _ -> False
  ReplacementEffect.TokenR {} -> False
  ReplacementEffect.TurnUpR {} -> False
  ReplacementEffect.AttachR {} -> False
  ReplacementEffect.TransformR {} -> False
  ReplacementEffect.SetInMotionR {} -> False
  ReplacementEffect.UntapR _ -> False
  ReplacementEffect.LifeLossR {} -> False
  ReplacementEffect.LifeGainR {} -> False
  ReplacementEffect.DrawR {} -> False
  ReplacementEffect.DrawCountR {} -> False
  ReplacementEffect.InstructionR {} -> False
  ReplacementEffect.DieRollR {} -> False
  ReplacementEffect.PerformerR {} -> False
  ReplacementEffect.ManaR {} -> False
  ReplacementEffect.BonusR {} -> False
  ReplacementEffect.GameLossR {} -> False
  ReplacementEffect.CounteringR {} -> False
  ReplacementEffect.PlaneswalkR {} -> False
  ReplacementEffect.PhaseR _ -> False

-- Unprinted: an optional damage row that is not a rider-less prevention, or is
-- CR 615.7's countdown or a prevention removing counters. Event.apply asks the
-- "may", but CR 615.12's inert application (Step.applyInertly) and
-- Damage.alsoDealt reach a row without going through it, so a rider, a
-- non-preventing rewrite or a counter removal would apply unasked; and
-- Replacement.askAllocation and Replacement.allocations divide a countdown or a
-- counter supply as a shield nobody may decline, a ceiling spanning recipients
-- or sources likewise; and a random ceiling is drawn before anyone is asked
-- (Replacement.drawCeilings). Battletide Alchemist is the pool's optional row.
optionalDamageOffends :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
optionalDamageOffends replacement = case replacement of
  ReplacementEffect.DamageR (DamageR.MkDamageR _ rewrite riders optional _) ->
    let actsUnasked = case rewrite of
          DamageRewrite.PreventNext _ -> True
          DamageRewrite.PreventRemovingShieldCounter -> True
          DamageRewrite.PreventRemovingCounters _ -> True
          DamageRewrite.PreventUpTo span_ least _ -> span_ /= CeilingSpan.EachRecipient || Maybe.isJust least
          _ -> False
     in optional && (not (Foldable.null riders) || not (preventsDamage rewrite) || actsUnasked)
  _ -> False

-- CR 615.1a: does this rewrite use the word "prevent"? engineMintedDamage's
-- shape, and the same classification Parun.Engine.Replacement.prevents makes --
-- restated here rather than imported so the lint holds even if that function is
-- what a change gets wrong.
preventsDamage :: DamageRewrite.DamageRewrite (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
preventsDamage rewrite = case rewrite of
  DamageRewrite.PreventAll -> True
  DamageRewrite.PreventNext _ -> True
  DamageRewrite.PreventAllBut _ -> True
  DamageRewrite.PreventUpTo {} -> True
  DamageRewrite.PreventHalf _ -> True
  DamageRewrite.PreventRemovingShieldCounter -> True
  DamageRewrite.PreventRemovingCounters _ -> True
  DamageRewrite.Scale _ -> False
  DamageRewrite.Redirect _ -> False
  DamageRewrite.RedirectNext _ _ -> False
  DamageRewrite.RedirectMatching _ -> False
  -- Kill-Suit Cultist says "destroy that creature instead" and never "prevent".
  DamageRewrite.RunEffects _ _ -> False
  -- Illusionary Mask's damage is dealt, to or from the face-up permanent.
  DamageRewrite.TurnFaceUp -> False
  DamageRewrite.AlsoToSourceController -> False
  DamageRewrite.AddDieRoll _ -> False
  DamageRewrite.HealSourceFirst -> False

-- The non-vacuity half of riderWithoutPreventionOffends' lint, isPhaseR's shape.
hasRider :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
hasRider = not . Foldable.null . CardSpec.replacementEffectRiders

-- CR 701.24a shuffles a LIBRARY, so a redirect saying to shuffle has to be
-- sending the card into one. The type cannot say that -- the destination and the
-- rider are two independent fields -- so card data is held to it here, as CR
-- 615.5's rider is one lint up.
shufflingOutsideLibraryOffends :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
shufflingOutsideLibraryOffends replacement = case replacement of
  ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR _ destination _ shuffling _ _ _ _) -> shuffling && destination /= Zone.Library
  ReplacementEffect.DamageR {} -> False
  ReplacementEffect.CounterR {} -> False
  ReplacementEffect.CounterLossR {} -> False
  ReplacementEffect.EntryR {} -> False
  ReplacementEffect.DestructionR _ -> False
  ReplacementEffect.TokenR {} -> False
  ReplacementEffect.TurnUpR {} -> False
  ReplacementEffect.AttachR {} -> False
  ReplacementEffect.TransformR {} -> False
  ReplacementEffect.SetInMotionR {} -> False
  ReplacementEffect.UntapR _ -> False
  ReplacementEffect.LifeLossR {} -> False
  ReplacementEffect.LifeGainR {} -> False
  ReplacementEffect.DrawR {} -> False
  ReplacementEffect.DrawCountR {} -> False
  ReplacementEffect.InstructionR {} -> False
  ReplacementEffect.DieRollR {} -> False
  ReplacementEffect.PerformerR {} -> False
  ReplacementEffect.ManaR {} -> False
  ReplacementEffect.BonusR {} -> False
  ReplacementEffect.GameLossR {} -> False
  ReplacementEffect.CounteringR {} -> False
  ReplacementEffect.PlaneswalkR {} -> False
  ReplacementEffect.PhaseR _ -> False

-- The non-vacuity half of shufflingOutsideLibraryOffends' lint, isPhaseR's shape.
hasZoneChangeRider :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
hasZoneChangeRider replacement = case replacement of
  ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR _ _ revealing shuffling _ _ _ _) -> revealing || shuffling
  _ -> False

-- The non-vacuity half of engineOnlyOffends' lint, isPhaseR's shape.
isDamageR :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
isDamageR replacement = case replacement of
  ReplacementEffect.DamageR {} -> True
  _ -> False

-- CR 615.1, 614.9: a shield or redirection must cover something. Each field
-- saying what is independently optional, so no schema can require one of them;
-- naming none leaves Parun.Engine.Resolve no row to install, and the card
-- silently does less than it printed.
--
-- The UNBOUNDED shield may instead name only a chosen SOURCE (Pay No Heed), CR
-- 609.7a's id being what the opcode alone can bake. With neither it is Fog's
-- shape, authored as an Effect.Replace carrying a DamageR.
shieldNamingNothingOffends :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
shieldNamingNothingOffends effect = case effect of
  -- CR 615.7's counted shield has no source-only spelling to admit here: no
  -- printing counts an amount down while naming only a source. The printings
  -- that name one -- Pilgrim of Justice, Penance, Deflecting Palm -- are CR
  -- 615.8's "the next time ... would deal damage", which is
  -- Effect.NextDamageInstance's arm below and not this one.
  Effect.PreventNextDamage (PreventNextDamage.MkPreventNextDamage _ _ ref whatRecipient whoRecipient _ _ _ _) ->
    Maybe.isNothing ref && Maybe.isNothing whatRecipient && Maybe.isNothing whoRecipient
  -- `direction` IS read: beside DealtTo, `ref` and `whatRecipient` are
  -- alternative spellings of the covered side and either installs a row, as does
  -- `chosenSource` alone. Beside DealtBy only `ref` makes rows, the description
  -- being conjoined onto each. `whatSource` never makes one: `And []` is its
  -- ordinary value.
  Effect.PreventAllDamage (PreventAllDamage.MkPreventAllDamage _ _ ref whatRecipient whoRecipient direction chosenSource _ _ _) ->
    Maybe.isNothing ref && case direction of
      DamageDirection.DealtBy -> True
      DamageDirection.DealtTo -> Maybe.isNothing whatRecipient && Maybe.isNothing whoRecipient && Maybe.isNothing chosenSource
  -- CR 614.9's redirection covers a side the same two ways -- Carom names it,
  -- Harm's Way describes it -- and one saying neither installs nothing. Beside
  -- DealtBy `from` is the SOURCE (Mirror Strike) and the description only
  -- narrows its rows, the unbounded shield's reading.
  Effect.RedirectDamage (RedirectDamage.MkRedirectDamage _ _ _ from whatRecipient whoRecipient _ _ _ _ direction _) ->
    Maybe.isNothing from && case direction of
      DamageDirection.DealtBy -> True
      DamageDirection.DealtTo -> Maybe.isNothing whatRecipient && Maybe.isNothing whoRecipient
  -- CR 615.8's shield names its covered side or describes it beside DealtTo, as
  -- the counted shield does; beside DealtBy the ref is the SOURCE and the
  -- description only narrows its rows, so only the ref installs anything. No
  -- printing of this rule shields only a source, so a chosen one is no
  -- substitute here.
  Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance _ _ ref whatRecipient whoRecipient direction _ _ _ _) ->
    Maybe.isNothing ref && case direction of
      DamageDirection.DealtBy -> True
      DamageDirection.DealtTo -> Maybe.isNothing whatRecipient && Maybe.isNothing whoRecipient
  _ -> False

-- The non-vacuity half of that lint, isPhaseR's shape.
isPreventionShield :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
isPreventionShield effect = case effect of
  Effect.PreventNextDamage {} -> True
  Effect.PreventAllDamage {} -> True
  Effect.NextDamageInstance {} -> True
  Effect.RedirectDamage {} -> True
  _ -> False

-- A shield pinned to the SOURCE side of the damage event, one field narrower
-- than isPreventionShield.
isByDirectionShield :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
isByDirectionShield effect = case effect of
  Effect.PreventAllDamage (PreventAllDamage.MkPreventAllDamage _ _ _ _ _ direction _ _ _ _) -> direction == DamageDirection.DealtBy
  Effect.RedirectDamage redirect -> RedirectDamage.direction redirect == DamageDirection.DealtBy
  _ -> False

-- Every PlayerRef a CLAUSE of this face holds: CR 118.12a's payer and CR
-- 603.5's asker. Both sit on Parun.Types.Clause rather than inside any effect,
-- so neither effect traversal reaches them;
-- Parun.Engine.Resolve.Slots.modeSlots reads the same pair. Granted carriers
-- count too, as in cardResolutionEffects (CR 613.1f).
faceClausePlayerRefs :: (CardSpec.Surveyable a) => a -> [PlayerRef.PlayerRef]
faceClausePlayerRefs card =
  Foldable.concatMap clausePlayerRefs
    . Foldable.concatMap (Foldable.toList . Mode.clauses)
    . Foldable.concatMap (Foldable.toList . Modal.modes)
    $ CardSpec.faceModals card
      <> fmap ActivatedAbility.modal (CardSpec.grantedActivatedAbilities card)
      <> fmap TriggeredAbility.modal (CardSpec.grantedTriggeredAbilities card)

-- One clause's three: the player CR 118.12's cost is offered to, the player CR
-- 603.5's "may" is asked of, and the player CR 608.2d's either-or is announced
-- by. A clause with no gate offers nobody, a mandatory one asks nobody, and one
-- printing no either-or has no branch to announce.
clausePlayerRefs :: Clause.Clause card ability -> [PlayerRef.PlayerRef]
clausePlayerRefs clause =
  fmap PayGate.payer (Maybe.maybeToList (Clause.payGate clause))
    <> fmap OrElse.chooser (Maybe.maybeToList (Clause.orElse clause))
    <> case Clause.optionality clause of
      Optionality.Mandatory -> []
      Optionality.Optional ref _ -> [ref]

-- Does this carrier pair CR 615.12's "damage can't be prevented", or CR 614.9's
-- redirection twin, with a scope narrower than the whole table?
--
-- Parun.Engine.PlayerEffect.unpreventable asks no player and gathers from the
-- whole board, exact only when the scope is PlayerScope.Related AnyPlayer. The
-- rule narrows by the damage EVENT, never by a player, so a narrower scope is
-- always an authoring error: a narrowing belongs in the DamagePattern.
--
-- Exhaustive: a second player effect whose reading depends on its scope must
-- break this build.
unpreventableScopeOffends :: AffectedPlayers.AffectedPlayers PlayerRef.PlayerRef -> PlayerEffect.PlayerEffect -> Bool
unpreventableScopeOffends scope playerEffect = case playerEffect of
  -- A NAMED seat is a narrowing like any other, and the strictest one there is:
  -- "target player" reaches one player where CR 615.12 reaches the whole table.
  PlayerEffect.DamageCantBePrevented _ -> scope /= AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer)
  -- CR 614.9's twin, banned on the same axis for the same reason: its subject is
  -- a damage event too, so Parun.Engine.PlayerEffect.unredirectable's board-wide
  -- fold is exact only while AnyPlayer is the one scope a card may write.
  PlayerEffect.DamageCantBeRedirected _ -> scope /= AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer)
  -- CR 120.3's "as though its source had" names a damage event too, and
  -- Parun.Engine.PlayerEffect.damageAsThough folds it board-wide the same way.
  PlayerEffect.DamageAsThoughSourceHad {} -> scope /= AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer)
  PlayerEffect.CantSearchLibraries _ -> False
  PlayerEffect.SearchesTopOfLibraries _ -> False
  PlayerEffect.HasProtectionFrom _ -> False
  PlayerEffect.StateBasedActionDoesntApply _ _ -> False
  PlayerEffect.CantSetSchemesInMotion -> False
  PlayerEffect.PhasesReversed -> False
  PlayerEffect.TurnEffectsDontEnd -> False
  PlayerEffect.StackReversed -> False
  PlayerEffect.BlankPlanarDieRollsAreChaos -> False
  PlayerEffect.DrawsFrom _ -> False
  PlayerEffect.TurnOrderReversed -> False
  PlayerEffect.LibraryTurnedOver -> False
  PlayerEffect.DrawsDuringDrawSteps _ -> False
  PlayerEffect.EntriesTrigger _ -> False
  PlayerEffect.BearersTrigger _ -> False
  PlayerEffect.ControlledWhileSearching -> False
  PlayerEffect.BlocksFromPiles -> False
  PlayerEffect.TargetsAtRandom -> False
  PlayerEffect.HasSubtype _ -> False
  PlayerEffect.DeletesNameInitial -> False
  PlayerEffect.YouChoose _ _ -> False
  PlayerEffect.ExilesFoundWhileSearching -> False
  PlayerEffect.CantAttackWithCreatures _ -> False
  PlayerEffect.CostToAttack _ -> False
  PlayerEffect.CostToBlock _ -> False
  -- Every other arm IS asked about a player, so its scope is read exactly as
  -- written and any of the three is legitimate: Rule of Law and Thalia say
  -- AnyPlayer, Silence's stored prohibition says Opponent, and Prowling
  -- Serpopard says You.
  PlayerEffect.ModifyCost {} -> False
  PlayerEffect.AlternativeKeywordCost {} -> False
  PlayerEffect.CantCastSpells -> False
  PlayerEffect.CantActivateAbilities {} -> False
  PlayerEffect.CantCastMoreThan {} -> False
  PlayerEffect.PlayAdditionalLands _ -> False
  PlayerEffect.NoMaximumHandSize -> False
  PlayerEffect.SetMaximumHandSize _ -> False
  PlayerEffect.IncreaseMaximumHandSize _ -> False
  PlayerEffect.IncreaseDevotion _ -> False
  PlayerEffect.PoisonTolerance _ -> False
  PlayerEffect.MultiplyCommanderDamage _ -> False
  PlayerEffect.OneCommanderInCommandZone -> False
  PlayerEffect.BargainsAnyPermanent -> False
  PlayerEffect.KeepsJumpStartSpells -> False
  PlayerEffect.MayChooseOneOrMoreModes -> False
  PlayerEffect.SacrificesInterchangeably {} -> False
  PlayerEffect.MaximumLifeTotal _ -> False
  PlayerEffect.ReduceMaximumHandSize _ -> False
  PlayerEffect.DontLoseUnspentMana {} -> False
  PlayerEffect.LoseLifeForUnspentMana -> False
  PlayerEffect.MayPayLifeForMana {} -> False
  PlayerEffect.MayPayLifeForSymbol _ -> False
  PlayerEffect.SpendManaAsThough _ -> False
  PlayerEffect.CantBeTargetedBy {} -> False
  PlayerEffect.CastAsThoughItHadFlash {} -> False
  PlayerEffect.MayPlayAsThoughItHadFlash _ -> False
  PlayerEffect.KeywordRiderGrant _ -> False
  PlayerEffect.LoyaltyGrant _ -> False
  PlayerEffect.MayTapForMana _ -> False
  PlayerEffect.MayActivateAsController _ -> False
  PlayerEffect.CantBeCountered _ -> False
  PlayerEffect.SpellsYouCast _ _ -> False
  PlayerEffect.AdaptIgnoringCounters _ -> False
  PlayerEffect.RestrictTargeting _ -> False
  PlayerEffect.TargetPastHexproof _ -> False
  PlayerEffect.CantCastMatching {} -> False
  PlayerEffect.PutTappedAsYouCascade _ -> False
  PlayerEffect.CastOnlyAtSorcerySpeed -> False
  PlayerEffect.MayForetellDuringAnyTurn -> False
  PlayerEffect.CantPlayLands _ -> False
  PlayerEffect.PlayAsCopy _ -> False
  PlayerEffect.CastFrom _ -> False
  PlayerEffect.PlayLandsFrom _ -> False
  PlayerEffect.PlotFrom _ -> False
  PlayerEffect.PayRatherThanManaCost _ -> False
  PlayerEffect.CantGetCounters _ -> False
  PlayerEffect.StateCoinFlip _ -> False
  PlayerEffect.ModifyDieRoll _ -> False
  PlayerEffect.AdditionalVotes _ -> False
  PlayerEffect.AdditionalSurveilCards _ -> False
  PlayerEffect.Cant _ -> False
  PlayerEffect.RevealsDraw _ -> False
  PlayerEffect.Precluded _ -> False
  PlayerEffect.WinsOnceGone _ -> False
  PlayerEffect.Shows _ -> False

-- Does this card author a field of that DamagePattern the engine bakes?
-- `whichRecipient` and `whichSource` name an ObjectId or PlayerId, which no card
-- can, as does a `whoRecipient` naming players by id or slot
-- (engineOnlyPatternOffends). Not `boundRecipient`: it names a SLOT, which
-- Parun.Engine.Resolve.Effect turns into `whichRecipient` as it stores the
-- effect.
--
-- Exhaustive rather than a wildcard, this file's discipline for a sum.
unpreventablePatternOffends :: PlayerEffect.PlayerEffect -> Bool
unpreventablePatternOffends playerEffect = case playerEffect of
  PlayerEffect.DamageCantBePrevented pattern_ -> engineOnlyPatternOffends pattern_
  PlayerEffect.DamageCantBeRedirected pattern_ -> engineOnlyPatternOffends pattern_
  PlayerEffect.DamageAsThoughSourceHad pattern_ _ -> engineOnlyPatternOffends pattern_
  PlayerEffect.CantSearchLibraries _ -> False
  PlayerEffect.SearchesTopOfLibraries _ -> False
  PlayerEffect.HasProtectionFrom _ -> False
  PlayerEffect.StateBasedActionDoesntApply _ _ -> False
  PlayerEffect.CantSetSchemesInMotion -> False
  PlayerEffect.PhasesReversed -> False
  PlayerEffect.TurnEffectsDontEnd -> False
  PlayerEffect.StackReversed -> False
  PlayerEffect.BlankPlanarDieRollsAreChaos -> False
  PlayerEffect.DrawsFrom _ -> False
  PlayerEffect.TurnOrderReversed -> False
  PlayerEffect.LibraryTurnedOver -> False
  PlayerEffect.DrawsDuringDrawSteps _ -> False
  PlayerEffect.EntriesTrigger _ -> False
  PlayerEffect.BearersTrigger _ -> False
  PlayerEffect.ControlledWhileSearching -> False
  PlayerEffect.BlocksFromPiles -> False
  PlayerEffect.TargetsAtRandom -> False
  PlayerEffect.HasSubtype _ -> False
  PlayerEffect.DeletesNameInitial -> False
  PlayerEffect.YouChoose _ _ -> False
  PlayerEffect.ExilesFoundWhileSearching -> False
  PlayerEffect.CantAttackWithCreatures _ -> False
  PlayerEffect.CostToAttack _ -> False
  PlayerEffect.CostToBlock _ -> False
  PlayerEffect.ModifyCost {} -> False
  PlayerEffect.AlternativeKeywordCost {} -> False
  PlayerEffect.CantCastSpells -> False
  PlayerEffect.CantActivateAbilities {} -> False
  PlayerEffect.CantCastMoreThan {} -> False
  PlayerEffect.PlayAdditionalLands _ -> False
  PlayerEffect.NoMaximumHandSize -> False
  PlayerEffect.SetMaximumHandSize _ -> False
  PlayerEffect.IncreaseMaximumHandSize _ -> False
  PlayerEffect.IncreaseDevotion _ -> False
  PlayerEffect.PoisonTolerance _ -> False
  PlayerEffect.MultiplyCommanderDamage _ -> False
  PlayerEffect.OneCommanderInCommandZone -> False
  PlayerEffect.BargainsAnyPermanent -> False
  PlayerEffect.KeepsJumpStartSpells -> False
  PlayerEffect.MayChooseOneOrMoreModes -> False
  PlayerEffect.SacrificesInterchangeably {} -> False
  PlayerEffect.MaximumLifeTotal _ -> False
  PlayerEffect.ReduceMaximumHandSize _ -> False
  PlayerEffect.DontLoseUnspentMana {} -> False
  PlayerEffect.LoseLifeForUnspentMana -> False
  PlayerEffect.MayPayLifeForMana {} -> False
  PlayerEffect.MayPayLifeForSymbol _ -> False
  PlayerEffect.SpendManaAsThough _ -> False
  PlayerEffect.CantBeTargetedBy {} -> False
  PlayerEffect.CastAsThoughItHadFlash {} -> False
  PlayerEffect.MayPlayAsThoughItHadFlash _ -> False
  PlayerEffect.KeywordRiderGrant _ -> False
  PlayerEffect.LoyaltyGrant _ -> False
  PlayerEffect.MayTapForMana _ -> False
  PlayerEffect.MayActivateAsController _ -> False
  PlayerEffect.CantBeCountered _ -> False
  PlayerEffect.SpellsYouCast _ _ -> False
  PlayerEffect.AdaptIgnoringCounters _ -> False
  PlayerEffect.RestrictTargeting _ -> False
  PlayerEffect.TargetPastHexproof _ -> False
  PlayerEffect.CantCastMatching {} -> False
  PlayerEffect.PutTappedAsYouCascade _ -> False
  PlayerEffect.CastOnlyAtSorcerySpeed -> False
  PlayerEffect.MayForetellDuringAnyTurn -> False
  PlayerEffect.CantPlayLands _ -> False
  PlayerEffect.PlayAsCopy _ -> False
  PlayerEffect.CastFrom _ -> False
  PlayerEffect.PlayLandsFrom _ -> False
  PlayerEffect.PlotFrom _ -> False
  PlayerEffect.PayRatherThanManaCost _ -> False
  PlayerEffect.CantGetCounters _ -> False
  PlayerEffect.StateCoinFlip _ -> False
  PlayerEffect.ModifyDieRoll _ -> False
  PlayerEffect.AdditionalVotes _ -> False
  PlayerEffect.AdditionalSurveilCards _ -> False
  PlayerEffect.Cant _ -> False
  PlayerEffect.RevealsDraw _ -> False
  PlayerEffect.Precluded _ -> False
  PlayerEffect.WinsOnceGone _ -> False
  PlayerEffect.Shows _ -> False

-- The fields of one such pattern only the engine writes. `whoRecipient` offends
-- as an Among, which names players by id, and as an InSlot, which only
-- Effect.Replace's install bakes and which this carrier would read as nobody.
engineOnlyPatternOffends :: DamagePattern.DamagePattern -> Bool
engineOnlyPatternOffends pattern_ =
  let bakedOnly rel = case rel of
        ControllerRelation.Among _ -> True
        ControllerRelation.InSlot _ -> True
        ControllerRelation.Related _ -> False
        ControllerRelation.NamedBySource _ -> False
        ControllerRelation.Neighbor _ _ -> False
   in Maybe.isJust (DamagePattern.whichRecipient pattern_)
        || Maybe.isJust (DamagePattern.whichSource pattern_)
        || maybe False bakedOnly (DamagePattern.whoRecipient pattern_)

-- The non-vacuity half of both lints above: is this a damage-event prohibition
-- at all -- CR 615.12's or CR 614.9's? A wildcard is right here, where it is not
-- above -- this asks "did the sweep have anything to look at", not "is it
-- well-formed". isPhaseR's shape.
isUnpreventable :: PlayerEffect.PlayerEffect -> Bool
isUnpreventable playerEffect = case playerEffect of
  PlayerEffect.DamageCantBePrevented _ -> True
  PlayerEffect.DamageCantBeRedirected _ -> True
  PlayerEffect.DamageAsThoughSourceHad {} -> True
  _ -> False

-- CR 700.5a: does this face author a devotion increase that
-- Parun.Engine.Devotion.bonusOf cannot see? That reader works off one
-- permanent's view, so it counts only a PRINTED, "your", unconditional one; a
-- stored one, another scope or an "as long as" would be dropped unread.
devotionIncreaseOffends :: (CardSpec.Surveyable a) => a -> Bool
devotionIncreaseOffends card =
  let printedOffends ability =
        isDevotionIncrease (PlayerStaticAbility.effect ability)
          && (PlayerStaticAbility.scope ability /= PlayerScope.Related PlayerRelation.You || Maybe.isJust (PlayerStaticAbility.condition ability))
   in Foldable.any printedOffends (Face.playerAbilities (CardSpec.ownFace card))
        || Foldable.any (isDevotionIncrease . snd) (Maybe.mapMaybe storedPlayerScope (CardSpec.cardResolutionEffects card))

isDevotionIncrease :: PlayerEffect.PlayerEffect -> Bool
isDevotionIncrease playerEffect = case playerEffect of
  PlayerEffect.IncreaseDevotion _ -> True
  _ -> False

-- The pattern that narrows nothing: Spider-Punk's, and what a fixture below
-- restates a card's effect to when the pattern is not the axis under test.
anyDamage :: DamagePattern.DamagePattern
anyDamage =
  DamagePattern.MkDamagePattern
    { DamagePattern.whichKind = Nothing,
      DamagePattern.whatSource = Filter.Type.And [],
      DamagePattern.whatRecipient = Nothing,
      DamagePattern.whoRecipient = Nothing,
      DamagePattern.whichRecipient = Nothing,
      DamagePattern.whichSource = Nothing,
      DamagePattern.boundRecipient = Nothing,
      DamagePattern.whatAmount = Nothing
    }

-- A Shows grant's matching Filter, if any.
shownMatching :: PlayerEffect.PlayerEffect -> Maybe (Filter.Type.Filter Keyword.Keyword)
shownMatching effect = case effect of
  PlayerEffect.Shows grant -> Shows.matching grant
  _ -> Nothing

-- A matching Filter on a grant over anything but a hand.
showsOffends :: PlayerEffect.PlayerEffect -> Bool
showsOffends effect = case effect of
  PlayerEffect.Shows grant -> Maybe.isJust (Shows.matching grant) && Shows.cards grant /= ShownCards.Hand
  _ -> False

-- Every (scope, player effect) pair a card authors, on BOTH of the carriers
-- Parun.Engine.PlayerEffect.applying folds together: the printed static ability
-- (CR 604.2, Spider-Punk) and the stored one a resolution installs (CR 611.2c,
-- Silence -- and Skullcrack's "damage can't be prevented this turn", whenever
-- the pool gains it).
cardPlayerScopes :: (CardSpec.Surveyable a) => a -> [(AffectedPlayers.AffectedPlayers PlayerRef.PlayerRef, PlayerEffect.PlayerEffect)]
cardPlayerScopes card =
  fmap printedPlayerScope (Face.playerAbilities (CardSpec.ownFace card))
    <> Maybe.mapMaybe storedPlayerScope (CardSpec.cardResolutionEffects card)

-- CR 508.1h / 509.1d: every combat cost's counted share a face writes --
-- printed, granted (CR 613.1f) or stored by a resolution (CR 611.2a) -- paired
-- with the slots it aims a read at through AgainstSlot, and True where the
-- share is read with the taxed attacker bound: a printed (object or player
-- axis) or granted cost to attack. A stored share is baked as the resolution stores it
-- (Parun.Engine.PlayerEffect.overResolutionQuantities), before any attack.
combatShareSlots :: (CardSpec.Surveyable a) => a -> [(Bool, Set.Set SlotName.SlotName)]
combatShareSlots card =
  let granted = CardSpec.grantedRuleAbilities card
      printed = fmap PlayerStaticAbility.effect (Face.playerAbilities (CardSpec.ownFace card))
      stored = fmap snd (Maybe.mapMaybe storedPlayerScope (CardSpec.cardResolutionEffects card))
      attacks = Face.attackCosts (CardSpec.ownFace card) <> Foldable.concatMap RuleAbilities.attackCosts granted <> Maybe.mapMaybe (\e -> case e of PlayerEffect.CostToAttack c -> Just c; _ -> Nothing) printed
      storedAttacks = Maybe.mapMaybe (\e -> case e of PlayerEffect.CostToAttack c -> Just c; _ -> Nothing) stored
      blocks = Face.blockCosts (CardSpec.ownFace card) <> Foldable.concatMap RuleAbilities.blockCosts granted <> Maybe.mapMaybe (\e -> case e of PlayerEffect.CostToBlock c -> Just c; _ -> Nothing) (printed <> stored)
      aimed share = case share of
        PerCreature.Fixed _ -> Set.empty
        PerCreature.Counted quantity -> Quantity.Engine.objectSlots quantity
   in fmap ((,) True . aimed . AttackCost.perAttacker) attacks
        <> fmap ((,) False . aimed . AttackCost.perAttacker) storedAttacks
        <> fmap ((,) False . aimed . BlockCost.perBlocker) blocks

-- The one slot Parun.Engine.AttackCost.costsOn binds for a counted share (the
-- taxed attacker), and none anywhere else: a read aimed at a slot nothing binds
-- taxes {0}.
combatShareSlotOffends :: (Bool, Set.Set SlotName.SlotName) -> Bool
combatShareSlotOffends (bindsAttacker, slots) =
  not (Set.isSubsetOf slots (if bindsAttacker then Set.singleton Binding.attackingCreature else Set.empty))

-- The printed carrier's pair: the record's two fields, in the order the lint
-- above reads them. Wrapped as Scoped so the two carriers read as one list --
-- a static ability has no slot, so it can never be the other arm.
printedPlayerScope :: PlayerStaticAbility.PlayerStaticAbility -> (AffectedPlayers.AffectedPlayers PlayerRef.PlayerRef, PlayerEffect.PlayerEffect)
printedPlayerScope ability = (AffectedPlayers.Scoped (PlayerStaticAbility.scope ability), PlayerStaticAbility.effect ability)

-- The stored carrier's pair, or Nothing for the overwhelming majority of
-- effects, which install no continuous effect on the player axis at all. A
-- wildcard here rather than one arm per effect, matching the control lint's own
-- sweep over this sum: Parun.Types.Effect is the open half's alphabet, and a new
-- resolution effect is not a new player carrier.
storedPlayerScope :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Maybe (AffectedPlayers.AffectedPlayers PlayerRef.PlayerRef, PlayerEffect.PlayerEffect)
storedPlayerScope effect = case effect of
  Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ scope playerEffect) -> Just (scope, playerEffect)
  _ -> Nothing

-- The resolution-time QUESTIONS an ObjectRef can put: the arms
-- Parun.Engine.Resolve.Common.askingObjects asks, and exactly the ones
-- Parun.Engine.Resolve.Slots.objectRefObjects answers [] for.
--
-- An arm splits where only some opcodes' tests reach one of its shapes: a count
-- other than one or an "up to", a choice out of another zone or the chooser's
-- own zones, an uncapped "any number", a pile split (CR 700.3).
-- ChosenPermanents splits on its count because Effect.Pair takes one partner
-- (CR 702.95a).
data Question
  = CardInGraveyard
  | AnyCardsInGraveyards
  | CardInHand
  | AnyCardsInHand
  | CardFromAmong
  | AnyCardsFromAmong
  | PileFromAmong
  | RandomInHand
  | RandomInGraveyard
  | RandomInLibrary
  | RandomAmong
  | ChosenAmong
  | OnePermanent
  | SeveralPermanents
  | PermanentsUpTo
  | OffBattlefield
  | AcrossOwnZones
  deriving (Eq, Show, Enum, Bounded)

-- Which question an ObjectRef arm puts, if any.
--
-- ObjectRef.EachCardFromAmong is NOT one: "all" states no count and hands out no
-- choice, so CR 608.2d has nobody to ask.
--
-- Exhaustive with no `_`, so a new arm has to be classified rather than
-- defaulting to "a read".
questionOf :: ObjectRef.ObjectRef -> Maybe Question
questionOf ref = case ref of
  ObjectRef.InSlot {} -> Nothing
  ObjectRef.EachMatching {} -> Nothing
  ObjectRef.EachCardInGraveyard {} -> Nothing
  ObjectRef.EachCardInYourHand -> Nothing
  ObjectRef.EachCardInHiddenZone {} -> Nothing
  ObjectRef.EachCard _ -> Nothing
  ObjectRef.EachCommander _ -> Nothing
  ObjectRef.EachAnywhere _ -> Nothing
  ObjectRef.EachCardInExiledPile _ -> Nothing
  ObjectRef.EachCardEncodedOnSource {} -> Nothing
  ObjectRef.EachSpell {} -> Nothing
  ObjectRef.EachAbility {} -> Nothing
  ObjectRef.EachOnStack {} -> Nothing
  -- Nor is an indirection to a seat: every PlayerRef arm is a read.
  ObjectRef.Players _ -> Nothing
  ObjectRef.TopOfLibrary {} -> Nothing
  ObjectRef.TopOfLibraryUntil {} -> Nothing
  ObjectRef.TopOfGraveyard {} -> Nothing
  ObjectRef.EachCardFromAmong {} -> Nothing
  ObjectRef.ChosenCardInGraveyard choice -> case ChosenCardInGraveyard.count choice of
    HowMany.UpTo _ -> Just AnyCardsInGraveyards
    HowMany.Exactly _ -> Just CardInGraveyard
  ObjectRef.ChosenCardInHand choice -> case ChosenCardInHand.count choice of
    HowMany.UpTo _ -> Just AnyCardsInHand
    HowMany.Exactly _ -> Just CardInHand
  ObjectRef.ChosenCardFromAmong choice -> case ChosenCardFromAmong.count choice of
    _ | Maybe.isJust (ChosenCardFromAmong.pileChooser choice) -> Just PileFromAmong
    HowMany.UpTo Nothing -> Just AnyCardsFromAmong
    _ -> Just CardFromAmong
  ObjectRef.RandomCard random -> case RandomCard.zone random of
    HiddenZone.Hand -> Just RandomInHand
    HiddenZone.Library -> Just RandomInLibrary
  ObjectRef.RandomCardInGraveyard {} -> Just RandomInGraveyard
  ObjectRef.OneAmong CardSelection.AtRandom _ -> Just RandomAmong
  ObjectRef.OneAmong CardSelection.ByChoice _ -> Just ChosenAmong
  ObjectRef.ChosenPermanents choice -> case ChosenPermanents.count choice of
    _ | not (Set.null (ChosenPermanents.ownZones choice)) -> Just AcrossOwnZones
    _ | ChosenPermanents.zone choice /= Zone.Battlefield -> Just OffBattlefield
    HowMany.Exactly (Quantity.Type.Literal 1) -> Just OnePermanent
    HowMany.Exactly _ -> Just SeveralPermanents
    HowMany.UpTo _ -> Just PermanentsUpTo
  ObjectRef.AttachedToBound {} -> Nothing
  ObjectRef.AttackedBy {} -> Nothing
  ObjectRef.HostOfBound {} -> Nothing
  ObjectRef.LastDamagerController {} -> Nothing
  ObjectRef.DamageSources {} -> Nothing
  ObjectRef.FromAnywhere {} -> Nothing
  ObjectRef.AtGrant inner -> questionOf inner
  ObjectRef.Specific _ -> Nothing
  -- The first question a member puts, so a member that asks is fenced as it would be alone.
  ObjectRef.AllOf refs -> Foldable.asum (fmap questionOf refs)

-- Whether an ObjectRef arm is a resolution-time question rather than a read.
chooserRef :: ObjectRef.ObjectRef -> Bool
chooserRef = Maybe.isJust . questionOf

-- The questions a card may write at a position that reaches askingObjects:
-- those a gameplay test exercises there. askingObjects asks every one wherever
-- it is reached, so this fence keeps a card from loading a combination no test
-- reaches. A position read through the pure objectRefObjects allows none.
--
-- A move's: every question but ChosenAmong, which only MoveToZone adds.
-- OffBattlefield's ask is Parun.Engine.Resolve.Effect's chosenPermanents, which
-- Mirror of Fate's scenario reaches through Effect.ChoosePermanents; no
-- permanent opcode's test reaches it.
movedQuestions :: [Question]
movedQuestions = filter (/= ChosenAmong) [minBound .. maxBound]

-- A cloak's: Vannifar, Evolved Enigma's scenario reaches CardInHand and Hide in
-- Plain Sight's CardFromAmong.
cloakedQuestions :: [Question]
cloakedQuestions = [CardInHand, CardFromAmong]

-- The battlefield questions, for the opcodes that act on PERMANENTS -- Tovolar,
-- Dire Overlord's transform, Teferi, Hero of Dominaria's untap, God-Eternal
-- Bontu's sacrifice, Mirkwood Trapper's modification.
permanentQuestions :: [Question]
permanentQuestions = [OnePermanent, PermanentsUpTo]

-- CR 701.20a's reveal and CR 701.9b's discard: the from-among choice (Carth the
-- Lion, Duress) and the random card in hand (Fall, Hymn to Tourach).
shownQuestions :: [Question]
shownQuestions = [CardFromAmong, RandomInHand]

-- | Every Repeat a printing's faces author, for the doctored-card checks.
repeatsOf :: Printing.Printing -> [Repeat.Repeat (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
repeatsOf printing =
  let loopOf effect = case effect of
        Effect.Repeat loop -> Just loop
        _ -> Nothing
   in Foldable.concatMap (Maybe.mapMaybe loopOf . CardSpec.cardAuthoredEffects) (Card.Type.faces (Printing.card printing))

-- | Every pay gate those Repeats carry.
payGatesOf :: Printing.Printing -> [PayGate.PayGate]
payGatesOf = Maybe.mapMaybe Repeat.payGate . repeatsOf

-- Every ObjectRef position one effect holds, each tagged with the questions a
-- card may write there. effectFilters takes each ref's Filters, this one takes
-- the ref.
--
-- NOT recursive into a nested effect list, unlike effectFilters: every caller
-- comes through cardAuthoredEffects, which has already closed over the nesting
-- arms with effectWithNested, and recursing here would double-count.
--
-- Exhaustive with no `_`, so a NEW opcode breaks the build until somebody
-- decides. -Werror cannot catch an arm written `[]` that does hold a ref, which
-- is what the cross-check against effectFilters below is for. A position added
-- here belongs in Resolve.effectObjectRefs too.
effectObjectRefs :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [([Question], ObjectRef.ObjectRef)]
effectObjectRefs effect =
  let read_ :: [ObjectRef.ObjectRef] -> [([Question], ObjectRef.ObjectRef)]
      read_ = fmap ((,) [])
      -- A Matching class is a Filter, no ref.
      namedRef :: RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef -> [ObjectRef.ObjectRef]
      namedRef restricted = case restricted of
        RestrictedCreatures.Named ref -> [ref]
        RestrictedCreatures.Matching _ -> []
   in case effect of
        Effect.AttachTarget {} -> []
        Effect.AttachTargetToEach {} -> []
        Effect.AttachBound {} -> []
        -- ChosenAmong: the Zack Fair scenarios.
        Effect.AttachAll (AttachAll.MkAttachAll ref _) -> [(ChosenAmong : permanentQuestions, ref)]
        -- The dealers are swept through the pure objectRefObjects too.
        Effect.DealDamage (DealDamage.MkDealDamage parts _ dealers _ _ _ _ _ _) -> read_ (Foldable.toList dealers <> fmap DamagePart.ref (Foldable.toList parts))
        -- CardInHand: the scenario
        -- riveteers-provocateur-perpetually-gives-a-creature-card-in-hand-blitz-at-its-own-mana-cost.
        Effect.ModifyTarget (ModifyTarget.MkModifyTarget _ _ ref _) -> [(CardInHand : permanentQuestions, ref)]
        Effect.ChangeText {} -> []
        Effect.AddMana {} -> []
        Effect.Firebend {} -> []
        Effect.ActivateManaAbilities {} -> []
        Effect.ActivateWithoutPaying {} -> []
        Effect.MoveMana {} -> []
        Effect.Search {} -> []
        Effect.ExileAllGraveyards -> []
        Effect.Proliferate _ -> []
        Effect.Rethrow -> []
        Effect.RerollStoredResults _ -> []
        Effect.ChooseCardName choice -> foldMap (\likeness -> [([], NameLikeness.objectOf likeness)]) (ChooseCardName.likeness choice)
        Effect.ChooseQuality _ -> []
        Effect.FromOutsideTheGame {} -> []
        Effect.ExileThisSpell -> []
        Effect.Bolster {} -> []
        Effect.Adapt {} -> []
        Effect.Amass {} -> []
        Effect.Blight {} -> []
        -- CR 701.66a's "target land you control" is an ordinary read, Detain's arm
        -- below: the animation and the counters act on it and nothing gathers.
        Effect.Earthbend (Earthbend.MkEarthbend _ ref) -> read_ [ref]
        -- CR 701.65a's objects are Effect.MoveToZone's: Parun.Engine.Airbend.exile
        -- is a MoveToZone, and the arm hands this ref to it unchanged.
        Effect.Airbend ref -> [(movedQuestions, ref)]
        -- CR 701.72b's cards are Effect.MoveToZone's, Parun.Engine.Assimilate
        -- handing the asked objects to one; CR 701.72a's permanents stay put.
        Effect.Assimilate ref -> [(movedQuestions, ref)]
        Effect.TemptWithTheRing -> []
        Effect.OpenAttraction -> []
        Effect.RollToVisit -> []
        Effect.Planeswalk p -> read_ (Maybe.maybeToList (Planeswalk.to p))
        Effect.ChaosEnsues ref -> read_ (Maybe.maybeToList ref)
        Effect.RollPlanarDie -> []
        Effect.Abandon -> []
        Effect.ResetModes -> []
        Effect.SetInMotion ref -> read_ [ref]
        Effect.ClaimPrize -> []
        Effect.Forage -> []
        Effect.Populate _ -> []
        Effect.TimeTravel -> []
        Effect.HoldTurnEffect -> []
        Effect.Recruit -> []
        Effect.Discover {} -> []
        Effect.Learn -> []
        Effect.Cloak cloak -> fmap ((,) cloakedQuestions) (Maybe.maybeToList (Cloak.cards cloak))
        Effect.ManifestDread {} -> []
        Effect.Venture {} -> []
        Effect.ExileHandThenDraw -> []
        Effect.Note {} -> []
        Effect.MarkTracker {} -> []
        Effect.PlayerSacrifices {} -> []
        Effect.Vote {} -> []
        Effect.Bid {} -> []
        -- CR 728.5's exemption, optional: a card saying nothing about it exempts
        -- nothing.
        Effect.RestartGame mRef -> read_ (Maybe.maybeToList mRef)
        Effect.ControlPlayerNext {} -> []
        Effect.ControlPlayerThisResolution {} -> []
        -- The scenario capricious-efreet-destroys-one-of-its-still-legal-targets-at-random
        -- reaches RandomAmong.
        Effect.Destroy (Destroy.MkDestroy ref _ _ _ _) -> [([RandomAmong], ref)]
        -- The scenario
        -- nahiris-lithoforming-sacrifices-x-lands-draws-and-plays-x-more-lands-tapped-this-turn
        -- reaches SeveralPermanents.
        Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect ref _ _ _) -> [(SeveralPermanents : permanentQuestions, ref)]
        -- Exhume, Elvish Piper, Commune with the Gods, Elkin Lair, Ghoulraiser,
        -- the Gates' seek, Glorious Protector and Hanweir Battlements ask here.
        -- ChosenAmong: the scenario
        -- memory-leak-exiles-the-chosen-nonland-card-of-the-targets-graveyard-or-revealed-hand.
        Effect.MoveToZone (MoveToZone.MkMoveToZone ref _ _ _ _ _ _ _) -> [(ChosenAmong : movedQuestions, ref)]
        Effect.Draw {} -> []
        Effect.Mill {} -> []
        -- Blackmail's "target player reveals three cards from their hand" asks
        -- the hand's owner, and Invasion of Tarkir's "any number of Dragon
        -- cards from your hand" its controller.
        Effect.Reveal (Reveal.MkReveal ref _ _) -> [(AnyCardsFromAmong : CardInHand : AnyCardsInHand : shownQuestions, ref)]
        -- Urza's Bauble's "a card at random in target player's hand" and
        -- Deadbridge Chant's "a card at random in your graveyard" ask here, and
        -- Extract Brain's "target opponent chooses X cards from their hand" asks
        -- the hand's owner. Thieving Aven's heist looks at three at random in a
        -- library. Mapping the Maze's "in your hand or graveyard" is ChosenAmong.
        -- Racketeer Boss's "up to two" of a hand is bound as a group.
        Effect.LookAt (LookAt.MkLookAt ref _ _) -> [([CardInHand, AnyCardsInHand, RandomInHand, RandomInGraveyard, RandomInLibrary, ChosenAmong], ref)]
        -- Master of Predicaments' "choose a card in your hand" and Squirrel
        -- Farm's "reveal a card in your hand" ask here;
        -- Liar's Pendulum's whole hand asks nothing.
        Effect.Guess guess -> case Guess.subject guess of
          GuessSubject.Cards cards -> [([CardInHand], CardGuess.cards cards)]
          GuessSubject.SecretNumber _ -> []
          GuessSubject.Permanent {} -> []
          GuessSubject.Names _ -> []
          GuessSubject.Artist card -> [([CardInHand], card)]
          GuessSubject.Characteristic _ -> []
        Effect.Scry {} -> []
        Effect.Surveil {} -> []
        Effect.Fateseal {} -> []
        Effect.Clash {} -> []
        Effect.AsYouCascade slot -> read_ [ObjectRef.InSlot slot]
        Effect.Explore ref -> read_ [ref]
        Effect.Assemble ref -> read_ (Maybe.maybeToList ref)
        Effect.Reassemble ref -> read_ [ref]
        Effect.Crank -> []
        -- Interplanar Tunnel's "a plane card from among them" asks here.
        Effect.Arrange (Arrange.MkArrange ref _ _ _ _ _) -> [([CardFromAmong], ref)]
        Effect.Connive (Connive.MkConnive _ ref) -> read_ [ref]
        Effect.Discard subject -> case subject of
          Discard.Counted {} -> []
          -- And Draconic Fealty's "target player discards a card with the
          -- greatest mana value", the discarding player choosing in their hand
          -- (CR 701.9b), asked by Resolve.Common.chooseCardsInHand.
          Discard.These (TheseDiscard.MkTheseDiscard ref _) -> [(CardInHand : shownQuestions, ref)]
          Discard.AnyNumber {} -> []
        Effect.LoseLife {} -> []
        Effect.GainLife {} -> []
        Effect.ExchangeLifeTotals {} -> []
        Effect.ExchangeValues (ExchangeValues.MkExchangeValues one other _) -> read_ (foldMap Resolve.exchangedObjectRefs [one, other])
        Effect.ExchangeZones {} -> []
        -- The aura swap's hand card (CR 702.65a) is the one question a gameplay
        -- test asks on the second side, and Mary O'Kill's permanent on the first.
        Effect.ExchangeCardZones (ExchangeCardZones.MkExchangeCardZones one other inPlace) -> [(if inPlace then [OnePermanent] else [], one), ([CardInHand], other)]
        Effect.SetLifeTotal {} -> []
        Effect.LoseGame {} -> []
        Effect.WinGame {} -> []
        Effect.ResetCommanderTax {} -> []
        Effect.AddCompanions {} -> []
        Effect.GiveFromOutsideTheGame {} -> []
        Effect.BecomeStartingPlayer {} -> []
        Effect.RemoveCommanderDamage x -> read_ [RemoveCommanderDamage.commanders x]
        Effect.RemoveFromGame x -> case x of
          RemoveFromGame.Objects ref -> read_ [ref]
          RemoveFromGame.ChosenName -> []
          RemoveFromGame.FromSideboard {} -> []
        Effect.DrawGame {} -> []
        Effect.WinnerWinsMatch {} -> []
        Effect.ReverseTurnOrder {} -> []
        Effect.RedistributeLifeTotals -> []
        Effect.IncreaseSpeed {} -> []
        Effect.SetCoolness {} -> []
        Effect.DecreaseSpeed {} -> []
        -- CR 111.1's token holds a whole card, but the refs printed ON it are another
        -- object's; mintedFaces is that axis, and every caller here sweeps one face at
        -- a time. CreateEmblem answers the same way for CR 114.2's emblem. The
        -- objects lending the token their triggered abilities are read here.
        Effect.Create create -> read_ (Maybe.maybeToList (Create.triggeredAbilitiesOf create))
        -- The WRITTEN arm is a token's case above: the card is minted text, not a
        -- ref. A DUPLICATE names an object already in the game, and reads it the
        -- way CreateCopy's arm below reads its own.
        Effect.Conjure x -> flip Foldable.concatMap (Conjure.parts x) $ \part -> case ConjurePart.cards part of
          ConjureCards.Written {} -> []
          ConjureCards.Duplicate ref -> read_ [ref]
          -- A reference pick names no object at all.
          ConjureCards.Reference {} -> []
        -- Twilight Diviner's "a copy of one of them", I Am Never Alone's
        -- "your commander" (CR 702.124e) and Orvar, the All-Form's "a copy of
        -- one of those permanents", asked by Resolve.Common.askingObjects.
        Effect.CreateCopy (CreateCopy.MkCreateCopy _ original _ _ _ _ _ _ _) -> do
          CopyOriginal.OfObject ref <- [original]
          pure ([CardFromAmong, ChosenAmong, OnePermanent], ref)
        -- Volatile Chimera's "choose a card at random", Olag, Ludevic's
        -- Hubris's "a creature card exiled with it" and Spirit of Resilience's
        -- "a card from among those cards", the original alone.
        Effect.BecomeCopy (BecomeCopy.MkBecomeCopy original subject _ _ _ _) ->
          ( do
              CopyOriginal.OfObject ref <- [original]
              pure ([CardFromAmong, RandomAmong, ChosenAmong], ref)
          )
            <> read_ [subject]
        Effect.CopyStackObject (CopyStackObject.MkCopyStackObject ref targets _ _ _ _ carrier _) -> read_ (ref : CardSpec.copyTargetsRefs targets <> Foldable.toList carrier)
        Effect.SetX (SetX.MkSetX _ ref) -> read_ [ref]
        Effect.Replace {} -> []
        Effect.SkipPhase {} -> []
        Effect.LaterPayment {} -> []
        Effect.PreventNextDamage (PreventNextDamage.MkPreventNextDamage _ _ ref _ _ _ _ _ _) -> read_ (Maybe.maybeToList ref)
        Effect.PreventAllDamage (PreventAllDamage.MkPreventAllDamage _ _ ref _ _ _ _ _ _ _) -> read_ (Maybe.maybeToList ref)
        Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance _ _ ref _ _ _ _ _ _ _) -> read_ (Maybe.maybeToList ref)
        Effect.RedirectDamage (RedirectDamage.MkRedirectDamage _ _ _ srcRef _ _ destRef _ _ _ _ _) -> read_ (Maybe.maybeToList srcRef <> Foldable.toList destRef)
        -- A READ and not an ask: CR 708.2's turning-over takes no choice of its own, and
        -- this arm never reaches the Game monad, so a ChosenPermanents ref written
        -- here would name nothing. inertChoosers is what says so at load time.
        Effect.TurnFaceDown (TurnFaceDown.MkTurnFaceDown ref _) -> read_ [ref]
        Effect.TurnFaceUp ref -> read_ [ref]
        Effect.Fight {} -> []
        Effect.RemoveFromCombat payload -> read_ [RemoveFromCombat.removed payload]
        Effect.BlockAttacker ref -> read_ [ref]
        Effect.ReselectAttack payload -> read_ [ReselectAttack.creature payload]
        Effect.JoinAttack payload -> read_ [JoinAttack.creature payload]
        Effect.BecomesBlocked payload -> read_ [BecomesBlocked.attackers payload]
        -- The pair comes out of a target slot, not an ObjectRef.
        Effect.SwitchBlockers {} -> []
        Effect.ExchangeBlocks {} -> []
        Effect.Counter (Counter.MkCounter ref _ _ _) -> read_ [ref]
        Effect.ResolveSpell ref -> read_ [ref]
        -- Only the one permanent Phylactery Lich chooses: no test reaches "up to".
        Effect.PutCounters put -> fmap (\part -> ([OnePermanent], PutCountersPart.ref part)) (Foldable.toList (PutCounters.parts put))
        -- A READ: which of the swept objects get a part is asked of the
        -- answer (Prompt.ChooseDistribution), not of the ref.
        Effect.Divide divide -> read_ [Divide.among divide]
        Effect.PutCountersFrom (PutCountersFrom.MkPutCountersFrom _ _ ref _) -> read_ [ref]
        -- The kinds are a READ; the recipient goes through askingObjects once
        -- per kind, Exotic Pets' "either of those tokens".
        Effect.PutCounterOfEachKind (PutCounterOfEachKind.MkPutCounterOfEachKind among _ _ ref _) -> read_ (case among of CounterKindsFrom.KindsOn objects -> [objects]; CounterKindsFrom.KindsBound _ -> []; CounterKindsFrom.KeywordsOn _ objects -> [objects]) <> [([ChosenAmong], ref)]
        -- BOTH sides, each a READ -- CR 122.5 takes no choice of WHICH objects the
        -- counters leave or land on, so this arm goes through the pure objectRefObjects
        -- and a chooser-shaped ref written on either side would name nothing. WHICH
        -- counters go to which recipient IS a choice, and it is asked of the answer
        -- rather than of the ref (Prompt.ChooseDistributedMovedCounters).
        Effect.MoveCounters (MoveCounters.MkMoveCounters from _ _ _ to) -> read_ [from, to]
        Effect.RemoveCounters x -> read_ [RemoveCounters.ref x]
        Effect.RemoveCountersAmong (RemoveCountersAmong.MkRemoveCountersAmong _ from _ _ _) -> read_ [from]
        Effect.GainPlayerCounters {} -> []
        Effect.RemovePlayerCounters {} -> []
        Effect.PayAny {} -> []
        Effect.ChooseNumber {} -> []
        Effect.ChooseCounterKind {} -> []
        Effect.BindAmount {} -> []
        Effect.BindPlayers {} -> []
        -- Each question here has a gameplay scenario; Truth or Tale's pile
        -- choice, Hew the Entwood's "any number", Juggle the Performance's
        -- random cards of a library, Barce, Friend Finder's "one of your
        -- commanders" and The Waffle Restaurant's "any number of Foods" are
        -- five.
        Effect.BindObjects payload -> [([PileFromAmong, CardInGraveyard, CardFromAmong, AnyCardsFromAmong, RandomAmong, RandomInLibrary, ChosenAmong, PermanentsUpTo], BindObjects.objects payload)]
        Effect.BindLeaders {} -> []
        -- The scenario
        -- sajis-torrent-taps-a-random-number-of-creatures-its-caster-picks
        -- reaches SeveralPermanents.
        Effect.Tap tap -> [([SeveralPermanents], Tap.ref tap)]
        -- The scenario
        -- mist-of-stagnation-untaps-a-permanent-per-graveyard-card-the-upkeep-player-chooses
        -- reaches SeveralPermanents.
        Effect.Untap untap -> [(SeveralPermanents : permanentQuestions, Untap.ref untap)]
        Effect.Unattach ref -> [(permanentQuestions, ref)]
        Effect.Host ref -> [(permanentQuestions, ref)]
        Effect.Detain ref -> read_ [ref]
        Effect.Goad ref _ -> read_ [ref]
        Effect.TriggerAbilityOf payload -> read_ [TriggerAbilityOf.ref payload]
        Effect.ChooseSides ref -> read_ [ref]
        -- One partner (CR 702.95a): a ref picking several would pair nothing.
        Effect.Pair x -> [([OnePermanent], Pair.Type.partner x)]
        Effect.GrantLookAtExiled grant -> read_ [GrantLookAtExiled.cards grant]
        Effect.MakePlotted ref -> read_ [ref]
        Effect.ChangeCommander x -> read_ [ChangeCommander.objects x]
        Effect.MakeForetold x -> read_ [MakeForetold.cards x]
        Effect.MakeWarped ref -> read_ [ref]
        Effect.DoesNotUntapNext payload -> read_ [DoesNotUntapNext.ref payload]
        Effect.ReturnDuringNextUntap ref -> read_ [ref]
        Effect.Transform payload -> [(permanentQuestions, Transform.ref payload)]
        -- The SAME gather, CR 701.28a routing a convert through CR 701.27a-g and
        -- Parun.Engine.Resolve applying both opcodes through one turnPermanentsOver.
        Effect.Convert ref -> [(permanentQuestions, ref)]
        -- A plain READ, unlike the two above: CR 710 states no "any number" flip, and
        -- Parun.Engine.Resolve's Flip arm sweeps the ref and asks nothing.
        Effect.Flip ref -> read_ [ref]
        -- A plain READ: Parun.Engine.Resolve's Meld arm sweeps the ref and asks nothing.
        Effect.Meld (Meld.MkMeld ref _ _) -> read_ [ref]
        Effect.PhaseOut (PhaseOut.MkPhaseOut ref _duration _slot _phasesIn _phasingIn) -> read_ [ref]
        Effect.AddPhases {} -> []
        Effect.AddStep {} -> []
        Effect.EndTurn -> []
        Effect.EndCombatPhase -> []
        Effect.GainControl (GainControl.MkGainControl _ ref _ _) -> read_ [ref]
        Effect.ExchangeControl _ -> []
        Effect.ArmDelayedTrigger {} -> []
        Effect.AffectPlayers {} -> []
        Effect.RequireBlock (RequireBlock.MkRequireBlock _ blocker attacker _) -> read_ (namedRef blocker <> foldMap namedRef attacker)
        Effect.Prohibit (Prohibit.MkProhibit _ _ affected) -> read_ (namedRef affected)
        Effect.ForbidAttack (ForbidAttack.MkForbidAttack _ affected _) -> read_ (namedRef affected)
        Effect.ForbidBeingBlocked {} -> []
        Effect.WaiveRule {} -> []
        Effect.RequireAttack (RequireAttack.MkRequireAttack _ attacker defender) ->
          read_ (namedRef attacker)
            <> case defender of
              Nothing -> []
              Just (RecipientRef.Players _) -> []
              Just (RecipientRef.Permanents ref) -> read_ [ref]
        Effect.CreateEmblem {} -> []
        Effect.BecomeMonarch {} -> []
        Effect.TakeTheInitiative {} -> []
        Effect.Designate {} -> []
        Effect.SetClassLevel {} -> []
        Effect.Undesignate (Undesignate.MkUndesignate _ ref) -> read_ [ref]
        Effect.LoseEmblem ref -> read_ [ref]
        Effect.SetHalfLocked halves -> [(permanentQuestions, SetHalfLocked.ref halves)]
        Effect.CounterAndMark {} -> []
        Effect.Specialize into -> read_ [SpecializeInto.ref into]
        Effect.Combine (Combine.MkCombine card host _ _) -> read_ [card, host]
        Effect.BecomeProtector {} -> []
        Effect.Mentor {} -> []
        Effect.Exploit -> []
        Effect.GiveGift -> []
        Effect.ItBecomes {} -> []
        Effect.ExileHaunting {} -> []
        Effect.Attach {} -> []
        Effect.AttachAsThoughCreature {} -> []
        Effect.PlaySubgame {} -> []
        Effect.ChoosePlayer {} -> []
        Effect.ChoosePlayerAtRandom {} -> []
        Effect.ChooseDamageSource {} -> []
        Effect.ChooseCastSpell {} -> []
        Effect.ChoosePermanents {} -> []
        Effect.ChooseGroup choice -> read_ (Resolve.groupingRefs (ChooseGroup.among choice) <> Foldable.toList (ChooseGroup.about choice))
        Effect.RollDie {} -> []
        -- CR 705's per-object coins: the objects the coins belong to, read and
        -- never moved.
        Effect.FlipCoin flipCoin -> read_ (Maybe.maybeToList (FlipCoin.each flipCoin))
        Effect.TakeExtraTurn {} -> []
        Effect.ShuffleIntoLibrary (ShuffleIntoLibrary.MkShuffleIntoLibrary _ ref _) -> read_ [ref]
        Effect.Ante (Ante.MkAnte _ ref _) -> read_ [ref]
        -- Proficient Pyrodancer's "a nonland permanent you own" and Scampire's "a
        -- creature card in your graveyard"; what a sticker is moved off is a READ.
        Effect.PutSticker (PutSticker.MkPutSticker _ ref _ _ _ _ _ from) -> (CardInGraveyard : permanentQuestions, ref) : read_ (Maybe.maybeToList from)
        Effect.SetOwner (SetOwner.MkSetOwner _ ref) -> read_ [ref]
        Effect.ExchangeOwnership (ExchangeOwnership.MkExchangeOwnership one other) -> read_ [one, other]
        -- No ObjectRef at all: the opcode names a library.
        Effect.Shuffle {} -> []
        -- Nor here: the opcode names cards by name.
        Effect.OfferNamedCopy {} -> []
        Effect.OfferNotedCopy {} -> []
        Effect.GrantCopyCast {} -> []
        -- Word of Command's "choose a card from it", out of the hand it looked at.
        -- And Arcane Savant's "a card you exiled with cards named Arcane Savant",
        -- chosen in exile, and Mysterious Stranger's "choose one of them at random".
        Effect.OfferCast offer -> fmap (\ref -> ([CardFromAmong, OffBattlefield, RandomAmong], ref)) (Maybe.maybeToList (OfferCast.ref offer)) <> read_ (Maybe.maybeToList (OfferCast.targeting offer))
        Effect.GrantPlayFromExile grant -> read_ [GrantPlayFromExile.ref grant]
        -- Chandra, Pyromaster's "an instant or sorcery card exiled this way" and Sylvan Library's
        -- "choose two cards in your hand", asked by
        -- Resolve.Common.loopMembers.
        Effect.ForEach (ForEach.MkForEach ref _ _ _ _ _ _ _) -> [([CardFromAmong, CardInHand], ref)]
        Effect.ForEachNumber {} -> []
        Effect.Repeat {} -> []
        Effect.RepeatIf {} -> []
        Effect.Heal ref -> read_ [ref]
        Effect.ChooseNewTargets x -> read_ [ChooseNewTargets.objects x]
        Effect.ChangeTargets x ->
          read_ . (ChangeTargets.objects x :) . flip foldMap (ChangeTargets.newTargetRefs x) $ \recipients -> case recipients of
            RecipientRef.Permanents ref -> [ref]
            RecipientRef.Players _ -> []

-- The chooser-shaped refs one effect writes where its position does not allow
-- them: the lint's offenders. At a read position the CR 608.2d choice is made by
-- nobody, so the ref names no object and the card is silently weaker than
-- printed; at an asking one, the combination is one no gameplay test reaches.
inertChoosers :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [ObjectRef.ObjectRef]
inertChoosers effect =
  do
    (allowed, ref) <- effectObjectRefs effect
    Just question <- [questionOf ref]
    Monad.guard (Foldable.notElem question allowed)
    pure ref

-- An ObjectRef.AllOf under an opcode that would read the union as a single arm.
-- An opcode is exempt when it reads the ref through something whose AllOf arm
-- is the union: Parun.Engine.Resolve.Arms.Zones's gather,
-- Resolve.Slots.objectRefObjects, or Resolve.Common's askingObjects and
-- objectRefRecipients. A scenario proves each exempt read, for instance
-- loyal-sentry-destroys-both-creatures-at-once.
--
-- CopyStackObject's exemption is its CopyTargets.ForEach candidates alone, and
-- ChangeTargets' the spells it changes alone: the copy's own ref and a ref
-- bounding the new targets stay refused.
strayAllOf :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
strayAllOf effect =
  let holdsAllOf ref = case ref of
        ObjectRef.AllOf _ -> True
        _ -> False
      fromAmong ref = case ref of
        ObjectRef.ChosenCardFromAmong _ -> True
        _ -> False
   in case effect of
        Effect.MoveToZone {} -> False
        Effect.GrantPlayFromExile {} -> False
        Effect.ForEach {} -> False
        Effect.DealDamage {} -> False
        Effect.Destroy {} -> False
        Effect.ModifyTarget {} -> False
        Effect.ShuffleIntoLibrary {} -> False
        Effect.OfferCast {} -> False
        Effect.Tap {} -> False
        Effect.Untap {} -> False
        Effect.Discard (Discard.These {}) -> False
        Effect.PutCounters {} -> False
        -- Slots.objectRefObjects names every object of each ref (Lim-Dûl's Cohort).
        Effect.Prohibit {} -> False
        -- The same (Dust of Moments).
        Effect.RemoveCounters {} -> False
        -- The same, all phasing out in one event (Dream Fighter).
        Effect.PhaseOut {} -> False
        -- The same, a duplicate of each (Viconia, Disciple of Arcana).
        Effect.Conjure {} -> False
        -- The same, all staying where they are (New Magic Game Plus).
        Effect.RestartGame {} -> False
        -- Read through Resolve.Common.askingObjects, which joins every ref an
        -- AllOf holds (Shrouded Lore's cards already chosen).
        Effect.BindObjects {} -> False
        -- Unprinted: a from-among pick in a revealed AllOf. Zones.reveal's shower
        -- reads the ref whole, so its owner would show it rather than the
        -- resolving controller; refused here.
        Effect.Reveal payload -> case Reveal.ref payload of
          ObjectRef.AllOf members -> Foldable.any fromAmong members
          _ -> Foldable.any (holdsAllOf . snd) (effectObjectRefs effect)
        -- The lenders of a token's triggered abilities, read through
        -- Resolve.Common.objectRefRecipients, which takes every ref an AllOf holds
        -- (The Book of Vile Darkness).
        Effect.Create {} -> False
        Effect.CopyStackObject x -> case CopyStackObject.targets x of
          CopyTargets.ForEach _ -> holdsAllOf (CopyStackObject.ref x)
          _ -> Foldable.any (holdsAllOf . snd) (effectObjectRefs effect)
        Effect.ChangeTargets x -> flip Foldable.any (ChangeTargets.newTargetRefs x) $ \recipients -> case recipients of
          RecipientRef.Permanents ref -> holdsAllOf ref
          RecipientRef.Players _ -> False
        _ -> Foldable.any (holdsAllOf . snd) (effectObjectRefs effect)

-- CR 709.5a: both faces of a Room carry the whole shared type line, and
-- Parun.Engine.Card.roomFace does not subtract it. Without this lint a Room whose
-- faces disagreed would load, and Card.unionTypeLines would merge them into a
-- line NEITHER prints.
--
-- Card.hasSharedTypeLine picks the cards, so the lint and the engine range over
-- the same ones. Whole-line equality, supertypes included (CR 709.5).
sharedTypeLineOffends :: Card.Type.Card -> Bool
sharedTypeLineOffends card =
  let lines_ = fmap Face.typeLine (Card.Type.faces card)
   in Card.hasSharedTypeLine card && Foldable.any (/= NonEmpty.head lines_) lines_

-- CR 713.1b: a meld card is stored as its front face alone (Parun.Types.Layout's
-- Meld arm). Every Parun.Engine.Card arm for the layout answers off NonEmpty.head,
-- so a second face would be silently dropped; this makes it loud.
meldFaceCountOffends :: Card.Type.Card -> Bool
meldFaceCountOffends card =
  isMeld card && Foldable.length (Card.Type.faces card) /= 1

isMeld :: Card.Type.Card -> Bool
isMeld card = case Card.Type.layout card of
  Layout.Meld {} -> True
  _ -> False

-- CR 713.2's pairs, as the files spell them: each meld card's counterpart is a
-- meld card in the pool naming it back. A one-sided or misspelt counterpart
-- would leave Parun.Engine.Event.Merge.meldable refusing the real pair (CR 701.42b).
-- Answers each meld card's name whose counterpart does not name it back.
unpairedMelds :: [Card.Type.Card] -> [CardName.CardName]
unpairedMelds cards =
  let counterparts =
        Map.fromList
          ( do
              card <- cards
              Layout.Meld c <- [Card.Type.layout card]
              pure (S.nameOf card, c)
          )
      paired name c = Map.lookup c counterparts == Just name
   in fmap fst (filter (\(name, c) -> not (paired name c)) (Map.toList counterparts))

-- A MINTED face's own SourceHostFramed filters, for the effect that mints it.
-- They come through effectFilters -- Effect.Create's arm ends `overFaces
-- cardFilters card` -- and inside a CARD that tag means the TOKEN's host, so
-- effectObjectRefs rightly answers [] for a Create. The mintedFaces lints read
-- a minted face's own positions.
--
-- Over effectWithNested rather than the effect alone, because effectFilters
-- recurses into a nested effect list of its own: a Create inside a rider
-- contributes its token's filters to the enclosing effect's tally too.
mintedOwn :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set (Filter.Type.Filter Keyword.Keyword)
mintedOwn effect = Set.fromList $ do
  e <- CardSpec.effectWithNested effect
  (_, face) <- CardSpec.effectMintedFaces e
  ( do
      (CardSpec.SourceHostFramed, g) <- CardSpec.cardFilters face
      pure g
    )

-- The SourceHostFramed filters a face's resolution effects reach through the
-- Filter traversal, each effect's minted faces subtracted from that effect's own
-- tally, leaving the comparison stated in the one vocabulary it means.
--
-- PER EFFECT, not card-wide: both sides are sets of filter VALUES, so subtracting
-- a card-wide minted set cancels a filter contributed by any other effect that
-- happens to carry an equal one. The case below is the counter-example.
viaFilters :: (CardSpec.Surveyable a) => a -> Set.Set (Filter.Type.Filter Keyword.Keyword)
viaFilters card =
  Set.unions
    ( fmap
        ( \effect ->
            Set.difference
              (Set.fromList (Maybe.mapMaybe (\pair -> case pair of (CardSpec.SourceHostFramed, f) -> Just f; _ -> Nothing) (CardSpec.effectFilters effect)))
              (mintedOwn effect)
        )
        (CardSpec.cardResolutionEffects card)
    )

-- Whether a damage instruction deals one amount to two groups that need no card
-- type in common, as two parts.
splitsOneAmount :: Effect.Effect card ability -> Bool
splitsOneAmount effect = case effect of
  Effect.DealDamage damage ->
    let groups = do
          part <- Foldable.toList (DealDamage.parts damage)
          ObjectRef.EachMatching f <- [DamagePart.ref part]
          pure (DamagePart.quantity part, requiredCardTypes f)
     in Foldable.or $ do
          (quantity, types) : rest <- List.tails groups
          (quantity', types') <- rest
          pure (quantity == quantity' && not (Set.null types) && not (Set.null types') && Set.disjoint types types')
  _ -> False

-- The card types a Filter's conjuncts each require.
requiredCardTypes :: Filter.Type.Filter keyword -> Set.Set CardType.CardType
requiredCardTypes predicate = case predicate of
  Filter.Type.And fs -> foldMap requiredCardTypes fs
  Filter.Type.HasCardType cardType -> Set.singleton cardType
  _ -> Set.empty

-- The reference picks among everything a conjure conjures.
conjuredFromReference :: Conjure.Conjure card -> [FromReference.FromReference]
conjuredFromReference =
  let fromReference cards = case cards of
        ConjureCards.Reference from -> Just from
        ConjureCards.Written _ -> Nothing
        ConjureCards.Duplicate _ -> Nothing
   in Maybe.mapMaybe (fromReference . ConjurePart.cards) . Conjure.parts

effectLintSpec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> Registry.Registry IO -> [(FilePath, Either Text.Text Card.Type.Card)] -> [(Printing.Printing, [CardSpec.Surveyed])] -> n ()
effectLintSpec s registry corpus pool = Spec.describe s "Lint" $ do
  -- CR 208.1 / 208.2: a printed power or toughness box holds a number, or a value
  -- including a star. The type permits any Quantity there, and a computed one
  -- would be evaluated at Projection.baseCharacteristics' seed against a board
  -- that has not been described yet -- see printedBoxOffends.
  Spec.it s "CR 208.1 / 208.2 every printed power and toughness box is a number or a star" $ do
    ps <- S.allPrintings s corpus
    let offenders = filter (CardSpec.anyFace printedBoxOffends . Printing.card) ps
    Spec.assertEqWith s "no printed box holds a computed quantity" (fmap (S.nameOf . Printing.card) offenders) []
    -- The sweep is vacuous on a predicate that accepts everything, so both
    -- directions are asserted on real card data. Rootha, Mastering the Moment
    -- prints a computed box (Miming Slime's Ooze and Phyrexian Rebirth's Horror
    -- are two more; grep data/cards/ for the shape), and it sits on a
    -- MINTED face (CR 111.3), which is exactly the shape the sweep above must not
    -- reach and the predicate must still reject.
    rootha <- S.printingOf s registry "Rootha, Mastering the Moment"
    let elemental = CardSpec.mintedFaces (S.combinedFace rootha)
    Spec.assertBool
      s
      (Foldable.any printedBoxOffends elemental)
      "CR 111.3 Rootha's minted Elemental token prints a computed box the predicate rejects"
    Spec.assertBool
      s
      (not (printedBoxOffends (S.combinedFace rootha)))
      "and Rootha's own 3/4 box is accepted"
    -- CR 208.2's star, in both the bare and the composite spelling, accepted.
    goyf <- S.printingOf s registry "Tarmogoyf"
    Spec.assertBool
      s
      (not (printedBoxOffends (S.combinedFace goyf)))
      "CR 208.2 Tarmogoyf's */1+* is accepted"
  -- CR 303.4 / 702.5a: the biconditional. An Aura without enchant has no legal
  -- target and could never be cast; a non-Aura with enchant declares a
  -- restriction nothing reads. A mode-slot lint cannot see either, because the
  -- enchant slot is not in Mode.targetSlots. An Aura may have several enchant
  -- abilities (CR 702.5c).
  Spec.it s "a card is an Aura iff it declares an enchant ability" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    Spec.assertEqWith s "a card with no enchant ability has no enchant slot" (Card.enchantSlotMap (S.combinedFace piker)) Map.empty
    ps <- S.allPrintings s corpus
    let offends c = Card.isAura c /= not (Foldable.null (Face.enchant c))
        offenders = filter (CardSpec.anyFace offends . Printing.card) ps
    Spec.assertEqWith s "Aura iff enchant" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 702.5c conjoins the instances' POOLS as well as their Filters, and
  -- Parun.Engine.Card.poolMeet writes that intersection only where one pool
  -- sits inside all the rest; otherwise the fold admits nothing, which is
  -- stricter than the rule for an overlapping pair (AnyTarget against
  -- Permanents). So every non-nesting set is refused, over both roads to the
  -- fold (CardSpec.enchantSlots), less any instance the card's own
  -- Modification.LoseEnchant takes away (Animate Dead).
  Spec.it s "every card's enchant pools nest" $ do
    let lost c = do
          Modification.LoseEnchant slot <- CardSpec.grantedModifications c
          pure slot
        live c = filter (\y -> Foldable.notElem y (lost c)) (CardSpec.enchantSlots c)
        offends c = not (Foldable.null (live c)) && Maybe.isNothing (Card.poolMeet (fmap TargetSlot.pool (live c)))
        offenders = fmap fst (filter (Foldable.any offends . snd) pool)
    Spec.assertEqWith s "no card's enchant pools fail to nest, since the fold then admits nothing" (fmap (S.nameOf . Printing.card) offenders) []
  -- #199: no card authors a layer-2 control modification into an effect that
  -- RESOLVES. A stored SetControllerToSource is INERT, so such a card would
  -- grant control to no one, and Modification.SetController bakes a PlayerId a
  -- card cannot know. Control on a card belongs on a STATIC ability (Control
  -- Magic), which the projection re-derives and never stores.
  --
  -- Asked as an EQUALITY on Layer through Projection.layer rather than by
  -- casing on Modification, which only Parun.Engine.Projection may do. Not a
  -- codec-level rejection, since staticAbilities shares the codec.
  Spec.it s "no card authors a control modification into a resolving effect (#199)" $ do
    let offends effect = case effect of
          Effect.ModifyTarget (ModifyTarget.MkModifyTarget _ modification _ _) -> Projection.layer modification == Layer.Control
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    Spec.assertEqWith s "control belongs on a static ability, never in a stored effect" (fmap (S.nameOf . Printing.card) offenders) []
  -- Unprinted: an effect making a permanent a copy of a chosen reference card,
  -- or of part of a random one (CopyOriginal.Choosing, and AtRandom's parts,
  -- under Effect.BecomeCopy); a whole random one is The Zabulous Cosplayer's.
  Spec.it s "no effect makes a permanent a copy of a chosen reference card or of part of one" $ do
    let becomesPicked effect = case effect of
          Effect.BecomeCopy x -> case BecomeCopy.original x of
            CopyOriginal.AtRandom part _ -> part /= CopyPart.Whole
            CopyOriginal.Choosing _ -> True
            _ -> False
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any becomesPicked . CardSpec.surveyedAuthoredEffects) . snd) pool)
    Spec.assertEqWith s "BecomeCopy's original is never such a pick" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: a doctored BecomeCopy offends.
    let doctored original = Effect.BecomeCopy (BecomeCopy.MkBecomeCopy original (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Nothing [] False False)
        any_ = FromReference.MkFromReference (Filter.Type.And []) Nothing Nothing Nothing
    Spec.assertBool s (Foldable.all (becomesPicked . doctored) [CopyOriginal.AtRandom CopyPart.OneHalf any_, CopyOriginal.Choosing any_]) "a picked BecomeCopy offends"
  -- Unprinted: half of a card that is no Room (CopyPart.OneHalf,
  -- Parun.Engine.Resolve.Arms.Objects.chosenHalf); Blu, Mansion Prince copies
  -- half a Room.
  Spec.it s "only a Room is copied by the half" $ do
    let room = Filter.Type.HasSubtype (Subtype.Type.Listed ListedSubtype.Room)
        roomsOnly f = case f of
          Filter.Type.And fs -> Foldable.elem room fs
          _ -> f == room
        halves effect = case effect of
          Effect.CreateCopy x | CopyOriginal.AtRandom CopyPart.OneHalf from <- CreateCopy.original x -> [from]
          _ -> []
        asked = filter (not . Foldable.null . snd) (fmap (\(printing, surveys) -> (S.nameOf (Printing.card printing), Foldable.concatMap (Foldable.concatMap halves . CardSpec.surveyedAuthoredEffects) surveys)) pool)
        offends = not . roomsOnly . FromReference.filter
    Spec.assertBool s (not (Foldable.null asked)) "no card copies half a card"
    Spec.assertEqWith s "half of another card" (fmap fst (filter (Foldable.any offends . snd) asked)) []
    -- Not vacuous: the same pick over every card offends.
    Spec.assertBool s (Foldable.all (Foldable.all (\from -> offends from {FromReference.filter = Filter.Type.And []}) . snd) asked) "half of any card offends"
  -- Layout.Room's half is a token copy's (CR 709.5b), never a printed card's.
  Spec.it s "no card is printed as one half of a Room" $ do
    let lone layout = case layout of
          Layout.Room half -> Maybe.isJust half
          _ -> False
        offenders = fmap (S.nameOf . Printing.card . fst) (filter (lone . Card.Type.layout . Printing.card . fst) pool)
    Spec.assertEqWith s "a lone half" offenders []
    -- Not vacuous: a lone half offends.
    Spec.assertBool s (lone (Layout.Room (Just minBound))) "a lone half offends"
  -- CastingCosts.becomesAsPaid names a card for each option of the first choice,
  -- and one the reference lacks would leave the spell as it is.
  Spec.it s "a spell that becomes a card as it is paid for names one in the pool for each option" $ do
    let known = Set.fromList (Foldable.concatMap (fmap Face.name . Foldable.toList . Card.Type.faces . Printing.card . fst) pool)
        becoming = do
          (printing, _) <- pool
          face <- Foldable.toList (Card.Type.faces (Printing.card printing))
          let costs = Face.castingCosts face
          Monad.guard (not (Foldable.null (CastingCosts.becomesAsPaid costs)))
          pure (Face.name face, costs)
        offends costs =
          Foldable.any (\name -> Set.notMember name known) (CastingCosts.becomesAsPaid costs)
            || fmap (Foldable.length . CostChoice.unwrap) (Maybe.listToMaybe (CastingCosts.additionalCostChoices costs)) /= Just (Foldable.length (CastingCosts.becomesAsPaid costs))
    Spec.assertBool s (not (Foldable.null becoming)) "no card becomes another as it is paid for"
    Spec.assertEqWith s "no such card, or too many or too few" (fmap fst (filter (offends . snd) becoming)) []
    Spec.assertBool s (Foldable.all (\(_, costs) -> offends costs {CastingCosts.becomesAsPaid = drop 1 (CastingCosts.becomesAsPaid costs)}) becoming) "one name too few offends"
  -- A conjure of a card by name asks the reference for it, and one it lacks
  -- conjures nothing.
  Spec.it s "every card a conjure names is in the pool" $ do
    let names f = case f of
          Filter.Type.HasName name -> [name]
          Filter.Type.Or fs -> Foldable.concatMap names fs
          _ -> []
        conjures effect = case effect of
          Effect.Conjure x -> Foldable.concatMap (names . FromReference.filter) (conjuredFromReference x)
          _ -> []
        known = Set.fromList (Foldable.concatMap (fmap Face.name . Foldable.toList . Card.Type.faces . Printing.card . fst) pool)
        asked = filter (not . Foldable.null . snd) (fmap (\(printing, surveys) -> (S.nameOf (Printing.card printing), Foldable.concatMap (Foldable.concatMap conjures . CardSpec.surveyedAuthoredEffects) surveys)) pool)
    Spec.assertBool s (not (Foldable.null asked)) "no card conjures one by name"
    Spec.assertEqWith s "conjured, but no pool card" (filter (not . Foldable.null . snd) (fmap (fmap (filter (\name -> Set.notMember name known))) asked)) []
  -- A reference pick from a set the printing table lacks, or a pool the legality
  -- table does, finds nothing.
  Spec.it s "every set and pool a reference pick names is in its table" $ do
    let picks :: Effect.Effect card ability -> [FromReference.FromReference]
        picks effect = case effect of
          Effect.Conjure x -> conjuredFromReference x
          Effect.OfferNamedCopy x -> case OfferNamedCopy.names x of
            NamedCopySource.Unchosen _ -> []
            NamedCopySource.Choosing from -> [from]
            NamedCopySource.AtRandom from -> [from]
            NamedCopySource.SameManaCostAs _ from -> [from]
          Effect.CreateCopy x | CopyOriginal.AtRandom _ from <- CreateCopy.original x -> [from]
          Effect.CreateCopy x | CopyOriginal.Choosing from <- CreateCopy.original x -> [from]
          Effect.BecomeCopy x | CopyOriginal.AtRandom _ from <- BecomeCopy.original x -> [from]
          Effect.BecomeCopy x | CopyOriginal.Choosing from <- BecomeCopy.original x -> [from]
          _ -> []
        table = PrintingTable.printings (Registry.printings registry)
        sets = Maybe.mapMaybe FromReference.set . picks
        unknown = filter (\code -> Map.notMember code table) . sets
        formats = foldMap Map.keysSet (LegalityTable.cards (Registry.legalities registry))
        pools = Maybe.mapMaybe FromReference.pool . picks
        unheard = filter (\name -> Set.notMember name formats) . pools
        named f = filter (not . Foldable.null . snd) (fmap (\(printing, surveys) -> (S.nameOf (Printing.card printing), Foldable.concatMap (Foldable.concatMap f . CardSpec.surveyedAuthoredEffects) surveys)) pool)
        doctored code = Effect.CreateCopy (CreateCopy.MkCreateCopy (Quantity.Type.Literal 1) (CopyOriginal.AtRandom CopyPart.Whole (FromReference.MkFromReference (Filter.Type.And []) Nothing (Just (Text.pack code)) Nothing)) EntryRiders.defaultValue Nothing [] (PlayerRef.Relative PlayerRelation.You) False Nothing Zone.Battlefield)
    Spec.assertBool s (not (Foldable.null (named sets))) "no card names a set"
    Spec.assertEqWith s "a set the table lacks" (named unknown) []
    -- Not vacuous: a doctored code offends, its case counting, and a real one does not.
    Spec.assertEqWith s "a typo offends" (fmap (unknown . doctored) ["ECX", "ecl", "ECL"]) [[Text.pack "ECX"], [Text.pack "ecl"], []]
    Spec.assertBool s (not (Foldable.null (named pools))) "no card names a pool"
    Spec.assertEqWith s "a pool the table lacks" (named unheard) []
  -- One amount over "each creature and each planeswalker" is dealt once to what
  -- is both (docs/decisions/whether-each-creature-and-each-planeswalker-reaches-a-permanent-twice.md),
  -- so it is one part over an Or. Parts sharing a card type are left alone:
  -- Kaervek's Hex deals its second amount in addition, and nothing is in both of
  -- Goblin Swine-Rider's groups.
  Spec.it s "no card deals one amount to two card types as two parts" $ do
    let offenders = fmap fst (filter (Foldable.any (Foldable.any splitsOneAmount . CardSpec.surveyedAuthoredEffects) . snd) pool)
        damage parts = Effect.DealDamage (DealDamage.MkDealDamage (Seq.fromList parts) Nothing Nothing Nothing Nothing Nothing Nothing False False)
        each cardType n = DamagePart.MkDamagePart (ObjectRef.EachMatching (Filter.Type.HasCardType cardType)) (Quantity.Type.Literal n)
    Spec.assertEqWith s "one amount over a union of card types is one part" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: the split shape offends, and two amounts do not.
    Spec.assertBool s (splitsOneAmount (damage [each CardType.Creature 3, each CardType.Planeswalker 3])) "3 to each creature and 3 to each planeswalker offends"
    Spec.assertBool s (not (splitsOneAmount (damage [each CardType.Creature 3, each CardType.Planeswalker 2]))) "3 and 2 are two amounts"
  -- Unprinted: one target of several, or every target alike, changed at random
  -- (ChangeTargets' AtRandom under ChangeCount.One or EveryAlike), neither of
  -- which draws; Grip of Chaos reselects a single target.
  Spec.it s "no card changes one target, or every target alike, at random" $ do
    let undrawn effect = case effect of
          Effect.ChangeTargets x -> ChangeTargets.count x /= ChangeCount.Every && ChangeTargets.selection x == CardSelection.AtRandom
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any undrawn . CardSpec.surveyedAuthoredEffects) . snd) pool)
    Spec.assertEqWith s "a random change of targets draws each target apart" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: a doctored Grip of Chaos offends under either count.
    let doctored count = Effect.ChangeTargets (ChangeTargets.MkChangeTargets (ObjectRef.InSlot Binding.castSpell) count Nothing [] CardSelection.AtRandom)
    Spec.assertBool s (undrawn (doctored ChangeCount.One)) "a random one-target change offends"
    Spec.assertBool s (undrawn (doctored ChangeCount.EveryAlike)) "a random change of every target alike offends"
  -- Unprinted: several copies of names chosen from a list (NamedCopySource.Unchosen
  -- or Choosing with a count other than one); Garth One-Eye copies one.
  Spec.it s "no card copies more than one name its controller chooses" $ do
    let severalUnchosen effect = case effect of
          Effect.OfferNamedCopy x -> case OfferNamedCopy.names x of
            NamedCopySource.Unchosen _ -> OfferNamedCopy.count x /= 1
            NamedCopySource.Choosing _ -> OfferNamedCopy.count x /= 1
            NamedCopySource.AtRandom _ -> False
            NamedCopySource.SameManaCostAs _ _ -> False
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any severalUnchosen . CardSpec.surveyedAuthoredEffects) . snd) pool)
    Spec.assertEqWith s "a chosen-name copy is one copy" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: a doctored two-copy Garth offends.
    Spec.assertBool s (severalUnchosen (Effect.OfferNamedCopy (OfferNamedCopy.MkOfferNamedCopy (NamedCopySource.Unchosen (pure (CardName.MkCardName (Text.pack "Terror")))) 2 CastOffer.defaultValue Nothing CopyChoice.CastOne CastObligation.Optional))) "two unchosen copies offend"
  -- Unprinted: anything but a mana-spent read aimed at a payment's mana
  -- (Binding.paidMana), which names no object, so it would read the resolving
  -- object itself (Parun.Engine.Quantity's AgainstSlot arm).
  Spec.it s "no card aims anything but a mana-spent read at a payment's mana" $ do
    let offends effect = Foldable.any misaimedAtPaidMana (effectQuantities effect)
    Spec.assertEqWith s "a payment's mana is read only for the mana spent" (fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedAuthoredEffects) . snd) pool)) []
    -- Not vacuous: Balduvian Fallen's {B}-or-{R} count passes, and a number
    -- aimed there offends, nested under a sum too.
    fallen <- S.printingOf s registry "Balduvian Fallen"
    Spec.assertBool s (Foldable.any (Foldable.any (Monoid.getAny . foldMap (Monoid.Any . againstPaidMana) . effectQuantities) . CardSpec.cardAuthoredEffects) (Card.Type.faces (Printing.card fallen)) && not (Foldable.any (Foldable.any offends . CardSpec.cardAuthoredEffects) (Card.Type.faces (Printing.card fallen)))) "Balduvian Fallen reads its payment and passes"
    let aimed = Quantity.Type.AgainstSlot (AgainstSlot.MkAgainstSlot Binding.paidMana (Quantity.Type.Literal 1))
    Spec.assertBool s (misaimedAtPaidMana (Quantity.Type.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Type.Literal 1) aimed)))) "a literal aimed at a payment's mana offends"
    Spec.assertBool s (misaimedAtPaidMana (Quantity.Type.AgainstSlot (AgainstSlot.MkAgainstSlot Binding.producedMana (Quantity.Type.ManaSpent ManaSpent.Total)))) "a count of a tap's mana offends"
  -- Affected.SharedByHost is Parun.Engine.Projection's own (sharingBonuses); the
  -- codec round-trips it, so a card could write one.
  Spec.it s "no card writes a set shared by a host" $ do
    let offends = (/= 0) . FilterPositionLintSpec.jsonAtoms (Text.pack "SharedByHost")
        offenders = fmap fst (filter (Foldable.any (offends . CardSpec.surveyedEncoding) . snd) pool)
    Spec.assertEqWith s "a set shared by a host is the gather's, never card data" (fmap (S.nameOf . Printing.card) offenders) []
    Spec.assertBool s (offends (Codec.encode Affected.Codec.codec (Affected.SharedByHost (Filter.Type.And []) (Filter.Type.And []) (Filter.Type.And [])))) "a planted one offends"
  -- CR 611.3a. Projection.sharersAmong reads the first sharing ability a host
  -- has, over a battlefield Filter.
  Spec.it s "a card that shares its attachments' bonuses writes one such ability, over a battlefield filter" $ do
    let shares m = case m of
          Modification.SharesBonuses _ -> True
          _ -> False
        sharing = filter (Foldable.any shares . StaticAbility.modifications) . Face.staticAbilities
        offends face = case sharing face of
          [] -> False
          [ability] | Affected.Matching _ <- StaticAbility.affected ability -> False
          _ -> True
        offenders = fmap fst (filter (Foldable.any offends . Card.Type.faces . Printing.card . fst) pool)
    Spec.assertEqWith s "no card writes another shape" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: The Kami Knight has one and passes, and a doubled one offends.
    knight <- S.printingOf s registry "The Kami Knight"
    let face = S.combinedFace knight
    Spec.assertEqWith s "The Kami Knight has one" (Foldable.length (sharing face)) 1
    Spec.assertBool s (not (offends face) && offends face {Face.staticAbilities = Face.staticAbilities face <> Face.staticAbilities face}) "two offend"
  Spec.it s "no card writes a baked goader (CR 608.2h)" $ do
    let offenders = fmap fst (filter (Foldable.any (bakesGoader . CardSpec.surveyedEncoding) . snd) pool)
    Spec.assertEqWith s "a goader is the resolving controller, never card data" (fmap (S.nameOf . Printing.card) offenders) []
    -- A resolution bakes the seat (Projection.freezeQuantities) and the codec
    -- round-trips it, so this lint is counted off the encoding. Not vacuous:
    -- Kang, Suspicious Captain's bare tag is seen and passes, and a planted
    -- seat offends.
    kang <- S.printingOf s registry "Kang, Suspicious Captain"
    let kangJson = CardSpec.encodeFace (S.combinedFace kang)
    Spec.assertBool s (FilterPositionLintSpec.jsonAtoms (Text.pack "Goaded") kangJson /= 0 && not (bakesGoader kangJson)) "Kang's bare goad passes"
    Spec.assertBool s (bakesGoader (Value.object [Value.pair "type" (Value.string "Goaded"), Value.pair "value" (Value.integer 0)])) "a baked goader offends"
  -- CR 106.6 restricts how mana "can be spent"; it never forbids spending it
  -- outright. A Parun.Types.ManaRestriction with no half set is mana no payment
  -- may ever use (or, under prohibits, mana restricted in nothing). The one
  -- exception is a prohibition barring generic mana alone (Jegantha, the
  -- Wellspring), which restricts the symbols rather than the payments. The
  -- codec cannot refuse it: every field defaults to Nothing.
  Spec.it s "no card adds mana no payment could spend (CR 106.6)" $ do
    let offends effect = case effect of
          Effect.AddMana addition -> case ManaAddition.restriction addition of
            Just restriction ->
              Foldable.null (CardSpec.restrictionFilters restriction)
                && Maybe.isNothing (ManaRestriction.keywordAbilities restriction)
                && Foldable.null (ManaRestriction.turnUpProcedures restriction)
                && Foldable.null (ManaRestriction.paysCostsContaining restriction)
                && not (ManaRestriction.prohibits restriction && not (ManaRestriction.paysGeneric restriction))
            Nothing -> False
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    Spec.assertEqWith s "a restriction admitting no kind of payment is unspendable mana" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 612.2's family gate lives on a modification's CONSTRUCTOR:
  -- Parun.Engine.Projection.Rewrite.rewriteModification swaps a land-type word
  -- only inside the land arms and a creature-type word only inside the creature
  -- arms. Subtype and RemoveSubtype carry no family (CR 205.3g, 205.3h, 205.3j)
  -- and are left unrewritten, which is sound only while neither holds a word a
  -- text changer could swap.
  Spec.it s "CR 612.2 no Subtype or RemoveSubtype carries a land type or a creature type" $ do
    -- Each subtype is paired with whether its arm adds (True) or removes it.
    let untaggedSubtypes modification = case modification of
          Modification.Subtype _ subtype -> [(True, subtype)]
          Modification.RemoveSubtype subtype -> [(False, subtype)]
          _ -> []
        stored effect = case effect of
          Effect.ModifyTarget (ModifyTarget.MkModifyTarget _ modification _ _) -> untaggedSubtypes modification
          _ -> []
        untagged card = Foldable.concatMap untaggedSubtypes (CardSpec.grantedModifications card) <> Foldable.concatMap stored (CardSpec.cardResolutionEffects card)
        misfiled subtype = Subtype.Engine.isLandType subtype || Subtype.Engine.isCreatureType subtype
        offenders = fmap fst (filter (Foldable.any (Foldable.any (misfiled . snd) . untagged) . snd) pool)
        printsArm adds = Foldable.any (Foldable.any (Foldable.any ((==) adds . fst) . untagged) . snd) pool
    -- Guards against a vacuous sweep, one arm at a time: with either arm absent
    -- from the pool this would pass whatever that arm carried. Ygra, Eater of All
    -- prints a Subtype; Haunted Plate Mail prints a RemoveSubtype.
    Spec.assertBool s (printsArm True) "the pool has a card adding a subtype outside both families"
    Spec.assertBool s (printsArm False) "the pool has a card removing a subtype outside both families"
    Spec.assertEqWith s "a land type or a creature type belongs on its own family's arm" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 712.11a's rider is about a double-faced CARD, and CR 111.1 makes a token
  -- no card at all -- so an Effect.Create that carried it would be asking for a
  -- face-turn no rule performs. Parun.Engine.Resolve's Create arm accordingly does
  -- not read the field, and this is what holds the corpus to that reading. A lint
  -- rather than a per-opcode rider type: CR 110.5b's tap state and CR 508.4's
  -- attacking genuinely are common to Create and MoveToZone, so splitting the
  -- record to keep one field off one opcode would duplicate the other two.
  Spec.it s "no Create carries CR 712.11a's transformed entry rider" $ do
    let creates effect = case effect of
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> EntryRiders.transformed riders
          _ -> False
        moves effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ _ _ _) -> EntryRiders.transformed riders
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any creates . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep: with no transformed rider in the pool at
    -- all this would pass whatever Create did. Befriending the Moths is the card
    -- that prints one.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any moves . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card returning itself transformed"
    Spec.assertEqWith s "a token is not a card, so no token is created transformed" (fmap (S.nameOf . Printing.card) offenders) []
  -- MoveToZone's Maybe SlotName binds what CR 400.7 minted at the destination:
  -- ONE incarnation for a move of one card, and a GROUP for a move of several.
  -- Parun.Engine.Resolve picks by how many actually arrived, and a SINGULAR
  -- READER sees only the first shape -- Resolve.slotOne reads Binding.targets,
  -- which a group never fills -- so reading a slot a plural move bound would
  -- silently name nothing. Filter.IsBound is NOT singular: a group is every one
  -- of its members.
  --
  -- WHICH reads are singular is `readSingly`: an opcode is one when Resolve
  -- hands its slot to legalOne or slotOne with no slotGroup fallback beside it.
  -- A MoveToZone whose own ref is an InSlot is not, asking slotGroup FIRST.
  Spec.it s "no card reads a slot a plural move bound with a singular reader" $ do
    let -- Every slot Parun.Engine.Resolve hands to a SINGULAR read with no group
        -- Every slot Parun.Engine.Resolve hands to a SINGULAR read with no
        -- group fallback beside it: `legalOne` over the legal-target map, or
        -- `slotOne` over the resolving object's own target bindings. Both are
        -- Binding.onlyOne, so a slot naming several objects answers Nothing and
        -- the instruction is skipped in silence. In Resolve's own arm order, so
        -- the enumeration is checkable by reading down that file.
        --
        -- Deliberately absent: Effect.ControlPlayerNext,
        -- Effect.ControlPlayerThisResolution, MonarchTarget's InSlot and
        -- ExchangeSides' WithController match Recipient.ToPlayer, and no binder
        -- in boundPlurally mints a player slot.
        --
        -- The other singular reads have legs of their own: a PlayerRef an
        -- effect carries (readSinglyInPlayerRefs), a slot read from inside a
        -- NUMBER (readSinglyInQuantities, which reaches a PlayerRef nested in
        -- one too), a Filter (filterSlotsReadSingly) and a DELAYED ability's
        -- condition (triggerConditionSlots and filterSlotsReadSingly). The
        -- conditions join this list inside clashesIn, which is why the sweep is
        -- over the FACE rather than over an effect list.
        readSingly effect = case effect of
          -- CR 701.14b's pair, which is why both slots count; a paired fight
          -- reads each slot's group.
          Effect.Fight (Fight.MkFight one two _ _ False) -> [one, two]
          Effect.Fight (Fight.MkFight _ _ _ _ True) -> []
          Effect.ChangeText (ChangeText.MkChangeText _ _ slot _) -> [slot]
          Effect.BecomesBlocked payload -> Foldable.toList (BecomesBlocked.by payload)
          Effect.Designate (Designate.MkDesignate _ slot _) -> [slot]
          Effect.RollDie rollDie -> Foldable.toList (RollDie.store rollDie)
          Effect.RerollStoredResults slot -> [slot]
          Effect.SetClassLevel (SetClassLevel.MkSetClassLevel _ slot) -> [slot]
          Effect.CounterAndMark (PermanentActed.MkPermanentActed _ slot () () () ()) -> [slot]
          Effect.BecomeProtector slot -> [slot]
          Effect.Mentor slot -> [slot]
          -- Effect.Attach and Effect.AttachBound are NOT: CR 301.5c makes a slot
          -- naming several objects the Equipment controller's choice, and
          -- Slots.attachDestinations hands the group to Attach.arbitrate.
          Effect.AttachTarget (AttachTarget.MkAttachTarget slot _) -> [slot]
          Effect.AttachTargetToEach (AttachTarget.MkAttachTarget slot _) -> [slot]
          -- The host alone, through legalOne: the haunting card goes through
          -- slotBoundObjects, which reads slotGroup first and exiles every member.
          Effect.ExileHaunting (ExileHaunting.MkExileHaunting _ host _) -> [host]
          -- CR 122.8's read.
          Effect.PutCountersFrom (PutCountersFrom.MkPutCountersFrom from _ _ _) -> [from]
          -- CR 701.12b's WithSource and AllWithController: WithinSlot and BetweenSlots read each
          -- slot whole.
          Effect.ExchangeControl (ControlSides.WithSource slot) -> [slot]
          Effect.ExchangeControl (ControlSides.AllWithController slot) -> [slot]
          -- CR 122.5 names NO slot read singly: both its sides are ObjectRefs and
          -- go through objectRefObjects, which reads slotGroup and moves counters
          -- off every member of one and onto every member of the other. Its third
          -- slot is not one either, being a count this opcode WRITES rather than
          -- an object it reads.
          _ -> []
        -- The slots a Filter these effects carry reads singly, MINUS the ones a
        -- card they MINT carries. effectFilters splices the WHOLE card text of
        -- a token, a conjured card, an emblem or a meld result into its Create,
        -- Conjure, CreateEmblem and Meld arms, and those Filters are read in
        -- the minted object's own resolution; without the subtraction a token's
        -- read would be attributed to its creator (#2735). effectMintedFaces
        -- reaches exactly the faces overFaces does at those arms. A MULTISET
        -- difference, so a slot the CREATING card reads in its own right
        -- survives the token reading the same one.
        readSinglyInFilters effects =
          Foldable.concatMap CardSpec.framedSlotsReadSingly (Foldable.concatMap CardSpec.effectFilters effects)
            \\ Foldable.concatMap CardSpec.framedSlotsReadSingly (Foldable.concatMap (CardSpec.cardFilters . snd) (Foldable.concatMap CardSpec.effectMintedFaces effects))
        -- A PlayerRef's slot reads, by Resolve.playerRefSlots' own
        -- classification: SlotArity.One is exactly the arm that hands its slot
        -- to legalOne. The traversals are Resolve's too, so an opcode gaining a
        -- PlayerRef field is fenced without an arm here.
        --
        -- No subtraction of a minted object's text, which readSinglyInFilters
        -- needs: neither traversal descends into the card a Create or a Conjure
        -- carries.
        --
        -- CR 118.12a's payer and CR 603.5's asker sit on a CLAUSE rather than
        -- an effect, so faceClausePlayerRefs collects them, and they go through
        -- the same slotsReadSinglyIn.
        readSinglyInPlayerRefs effects =
          slotsReadSinglyIn
            (Foldable.concatMap (\effect -> Resolve.effectPlayerRefs effect <> Foldable.concatMap Resolve.objectRefPlayerRefs (Resolve.effectObjectRefs effect)) effects)
        -- The arity classification itself, shared by the effect leg above and the
        -- clause leg clashesIn folds in below.
        slotsReadSinglyIn refs = do
          ref <- refs
          ( do
              (k, SlotArity.One) <- Map.toList (Resolve.playerRefSlots ref)
              pure k
            )
        -- A NUMBER's slot reads. Resolve.quantitySlots' SlotArity.One entries
        -- are exactly the Quantity.AgainstSlot arms, which reach
        -- Parun.Engine.Filter.soleInSlot. A Quantity.InSlot reads the slot's
        -- AMOUNT instead, a different namespace (SlotArity.Amount); see #2772.
        --
        -- No subtraction of a minted object's text, which readSinglyInFilters
        -- needs: effectQuantities does not descend into the card a Create or a
        -- Conjure carries.
        --
        -- A damage amount aimed at its instruction's own DEALER slot is not
        -- one: Parun.Engine.Resolve.Arms.Damage reads it once per dealer, the
        -- slot narrowed to that one (Master of the Wild Hunt's Wolves).
        readSinglyInQuantities effects = do
          effect <- effects
          quantity <- effectQuantities effect
          slot <- do
            (k, SlotArity.One) <- Map.toList (Resolve.quantitySlots quantity)
            pure k
          ( do
              Monad.guard (Just slot /= dealerOf effect)
              [slot]
            )
        dealerOf effect = case effect of
          Effect.DealDamage damage -> DealDamage.dealer damage
          _ -> Nothing
        -- The three READING sides at once: this resolution's own effects, the
        -- conditions of the DELAYED abilities it arms, and the PlayerRefs its
        -- CLAUSES hold. A delayed entry captures the arming resolution's
        -- environment (CR 603.7c), so its condition can name a slot an earlier
        -- clause bound; a printed trigger has none.
        clashesIn effects conditions refs =
          not
            . Set.null
            $ Set.intersection
              (Set.fromList (Foldable.concatMap boundPlurally effects))
              ( Set.unions
                  [ Set.fromList (Foldable.concatMap readSingly effects),
                    Set.fromList (readSinglyInFilters effects),
                    Set.fromList (readSinglyInPlayerRefs effects),
                    Set.fromList (readSinglyInQuantities effects),
                    Set.fromList (Foldable.concatMap CardSpec.triggerConditionSlots conditions),
                    Set.fromList (Foldable.concatMap (Foldable.concatMap CardSpec.framedSlotsReadSingly . CardSpec.triggerConditionFilters) conditions),
                    Set.fromList (slotsReadSinglyIn refs)
                  ]
              )
        clashes effects = clashesIn effects [] []
        faceClashes card = clashesIn (CardSpec.cardResolutionEffects card) (fmap TriggeredAbility.condition (CardSpec.delayedDeclarations card)) (faceClausePlayerRefs card)
        offenders = fmap fst (filter (Foldable.any faceClashes . snd) pool)
        binds effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone ref _ _ mSlot _ _ _ _) -> Maybe.isJust mSlot && not (movesAtMostOne ref)
          _ -> False
        bindsDiscarded effect = case effect of
          Effect.Discard (Discard.Counted (CountedDiscard.MkCountedDiscard _ _ mDiscarded _)) -> Maybe.isJust mDiscarded
          _ -> False
        bindsTokens effect = case effect of
          Effect.Create (Create.MkCreate _ _ _ mSlot _ _ _ _ _ _ _ _ _) -> Maybe.isJust mSlot
          _ -> False
        exiledSlot = SlotName.MkSlotName (Text.pack "exiled")
        destroyedSlot = SlotName.MkSlotName (Text.pack "destroyed")
        elsewhereSlot = SlotName.MkSlotName (Text.pack "elsewhere")
        giving slot = Effect.PutCountersFrom (PutCountersFrom.MkPutCountersFrom slot Nothing (ObjectRef.EachMatching (Filter.Type.HasCardType CardType.Creature)) Nothing)
        destruction = Effect.Destroy (Destroy.MkDestroy (ObjectRef.EachMatching (Filter.Type.HasCardType CardType.Creature)) Regenerability.Regenerable Nothing Nothing (Just (DestroyedPermanents.Destroyed destroyedSlot)))
        -- An opcode whose ObjectRef carries a Filter, so effectFilters reports it
        -- (its Tap arm is `frame SourceHostFramed (objectRefFilters ref)`).
        -- Nothing about the opcode matters here: what is on trial is the atom
        -- inside the predicate.
        tapping f = Effect.Tap (Tap.plain (ObjectRef.EachMatching f))
        -- An opcode holding a PlayerRef in a field of its own, Marchesa's Decree
        -- shape. Nothing about the opcode matters here either: what is on trial
        -- is the ARM of the reference.
        gaining ref = Effect.GainLife (PlayerQuantity.MkPlayerQuantity ref (Quantity.Type.Literal 1))
        -- The same reference NESTED IN AN OBJECTREF, CR 400.1's per-seat walk.
        revealing ref = Effect.Reveal (Reveal.MkReveal (ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary ref (Quantity.Type.Literal 1) Nothing LibraryPosition.Top (Filter.Type.And []))) Nothing Nothing)
        -- CR 608.2h's arm anywhere a PlayerRef sits in an effect, which is the
        -- corpus half of this leg. A wildcard because it is a presence probe:
        -- every other arm is not this one, however many there come to be.
        namesControllerOfBound ref = case ref of PlayerRef.HolderOfBound Holder.Controller Hop.Itself _ -> True; _ -> False
        readsController effect =
          Foldable.any
            namesControllerOfBound
            (Resolve.effectPlayerRefs effect <> Foldable.concatMap Resolve.objectRefPlayerRefs (Resolve.effectObjectRefs effect))
        -- An opcode holding a QUANTITY in a field of its own, and the arm of that
        -- quantity which aims an inner number at the one object a slot names.
        -- Nothing about the opcode matters: what is on trial is the atom inside
        -- the number.
        counting quantity = Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) quantity Nothing Nothing Nothing Nothing False)
        dealing dealer quantity = Effect.DealDamage (DealDamage.MkDealDamage (Seq.singleton (DamagePart.MkDamagePart (ObjectRef.InSlot elsewhereSlot) quantity)) (Just dealer) Nothing Nothing Nothing Nothing Nothing False False)
        against slot = Quantity.Type.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Type.Measure Measure.Power))
        -- The corpus half of the number leg: does any card read ANY slot inside a
        -- number? A presence probe over the traversal rather than over the arm,
        -- since an effectQuantities answering [] everywhere would leave the leg
        -- silently inert.
        readsSlotInNumber effect = not (Foldable.all (Set.null . QuantitySlot.slots) (effectQuantities effect))
        -- A face whose first clause binds the group and whose second carries the
        -- clause-level PlayerRef on trial. Built as a FACE rather than as an
        -- effect list because the walk from a face to its clauses is the half
        -- being proven; the second clause carries no effects at all, so nothing
        -- but the payer or the asker can name the slot.
        clauseFace gate optionality =
          (CardSpec.vanillaFace "Planted" CardSpec.instantLine)
            { Face.spell =
                Mint.oneModeOf Map.empty (Seq.fromList [Mint.mandatory (Seq.singleton destruction), Clause.MkClause Nothing Nothing Nothing optionality gate False Seq.empty])
            }
        payerFace ref = clauseFace (Just (PayGate.MkPayGate ref PayerGrouping.Severally (CostChoice.MkCostChoice (Cost.Type.MkCost Nothing [] :| [])) Nothing PayBranch.IfNotPaid PayObligation.Optional Nothing Nothing Nothing mempty)) Optionality.Mandatory
        askerFace ref = clauseFace Nothing (Optionality.Optional ref MayPass.AllSeatsFirst)
        -- CR 111.1's token, whose OWN printed text carries that same predicate:
        -- Face.enchant is a Filter position cardFilters walks, so effectFilters
        -- splices it in beside the creating card's. Binds no slot itself --
        -- Nothing, at a literal one -- so it adds nothing to the binding side.
        tokenReading f =
          Effect.Create
            ( Create.MkCreate
                (Quantity.Type.Literal 1)
                (CardSpec.oneFaced (CardSpec.vanillaFace "Soldier" (CardSpec.spellLine CardType.Creature Set.empty [])) {Face.enchant = [TargetSlot.required Pool.Creatures (Just f)]})
                EntryRiders.defaultValue
                Nothing
                (PlayerRef.Relative PlayerRelation.You)
                False
                False
                Nothing
                Nothing
                False
                []
                False
                False
            )
        victimSlot = SlotName.MkSlotName (Text.pack "victim")
        discarding = Effect.Discard (Discard.Counted (CountedDiscard.MkCountedDiscard (PlayerRef.InSlot victimSlot) (Quantity.Type.Literal 1) (Just destroyedSlot) False))
        -- CR 701.9b's chooser, capped at `n` cards of a hand at one seat.
        choosing n = Effect.Discard (Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard (PlayerRef.Relative PlayerRelation.You) (AnyNumberMatching.MkAnyNumberMatching (Filter.Type.HasCardType CardType.Creature) (Just (Quantity.Type.Literal n))) (Just destroyedSlot)))
        minting n = Effect.Create (Create.MkCreate (Quantity.Type.Literal n) (CardSpec.oneFaced (CardSpec.vanillaFace "Soldier" (CardSpec.spellLine CardType.Creature Set.empty []))) EntryRiders.defaultValue (Just destroyedSlot) (PlayerRef.Relative PlayerRelation.You) False False Nothing Nothing False [] False False)
    -- Half the rejected shape is in the pool: Act on Impulse binds a group. No
    -- card in data/cards/ pairs one with a singular read of the same slot, so the
    -- REJECTING direction is proven against a hand-built pair rather than by a
    -- corpus sweep -- the posture the phase-skip lint below takes against Eon Hub
    -- -- and the sweep is a fence against a future card authoring the shape.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any binds . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card binding what a plural move minted"
    -- The same guard for the two arms added to the binding side: an arm no card
    -- reaches is a fence the corpus sweep can never exercise. Psychic Miasma is
    -- one that writes the first and Thatcher Revolt one that writes the second.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any bindsDiscarded . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card binding what a counted discard moved"
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any bindsTokens . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card binding what a create minted"
    Spec.assertBool
      s
      ( clashes
          [ Effect.MoveToZone (MoveToZone.MkMoveToZone (ObjectRef.EachMatching (Filter.Type.HasCardType CardType.Creature)) Zone.Exile EntryRiders.defaultValue (Just exiledSlot) Nothing LibraryPlacement.defaultValue Nothing Piling.Unpiled),
            Effect.BecomeProtector exiledSlot
          ]
      )
      "a singular read of a plurally bound slot is caught"
    -- Neither BecomeProtector nor MoveToZone is the only half. The enumeration above IS
    -- the lint, so a fence only BecomeProtector's slot could trip would leave every
    -- other one-object instruction open. Paired with the board below, which
    -- differs in the slot name alone, so what catches is the intersection rather
    -- than `clashes` answering True for any two effects.
    Spec.assertBool s (clashes [destruction, giving destroyedSlot]) "a singular read outside BecomeProtector is caught"
    Spec.assertBool s (not (clashes [destruction, giving elsewhereSlot])) "a singular read of another slot is left alone"
    -- One effect, both postures: ExileHaunting's host is a legalOne read and
    -- its haunting card a group-tolerant one (slotGroup first, CR 731.3c), so
    -- the same two slot names swapped are the pair. AttachBound is the second
    -- group-tolerant read, its subject going through objectRefObjects.
    Spec.assertBool s (clashes [destruction, Effect.ExileHaunting (ExileHaunting.MkExileHaunting elsewhereSlot destroyedSlot Nothing)]) "a legalOne read of a plurally bound slot is caught"
    Spec.assertBool s (not (clashes [destruction, Effect.ExileHaunting (ExileHaunting.MkExileHaunting destroyedSlot elsewhereSlot Nothing)])) "a group-tolerant haunting card is left alone"
    Spec.assertBool s (not (clashes [destruction, Effect.AttachBound (AttachBound.MkAttachBound destroyedSlot elsewhereSlot)])) "a group-tolerant read of a plurally bound slot is left alone"
    -- The BINDING side's own two, each against the same singular read and each
    -- paired with the board that must stay legal, differing in the slot name.
    -- CR 701.9's counted discard and CR 111.1's Create both bind
    -- unconditionally: a create's printed count says nothing about how many
    -- tokens it mints, CR 614.16 being free to multiply a literal one, so the
    -- COUNT is not a pair this lint can be built on.
    Spec.assertBool s (clashes [discarding, giving destroyedSlot]) "a singular read of a counted discard's slot is caught"
    Spec.assertBool s (not (clashes [discarding, giving elsewhereSlot])) "a singular read of another slot is left alone beside a discard"
    -- An any-number discard is the counted one's shape, except that a ceiling
    -- of one at one seat binds at most one card (Disciple of Deceit): the
    -- COUNT is the pair here.
    Spec.assertBool s (clashes [choosing 2, giving destroyedSlot]) "a singular read of an any-number discard's slot is caught at a ceiling of two"
    Spec.assertBool s (not (clashes [choosing 1, giving destroyedSlot])) "a singular read of an any-number discard's slot is left alone at a ceiling of one"
    Spec.assertBool s (clashes [minting 1, giving destroyedSlot]) "a singular read of a minted token is caught even at a printed count of one"
    Spec.assertBool s (not (clashes [minting 1, giving elsewhereSlot])) "a singular read of another slot is left alone beside a create"
    -- The reading side's other carrier: CR 603.7c hands the arming resolution's
    -- environment to a delayed ability, whose condition names a slot and reads
    -- it through Binding.objectSlots. Paired with the same condition over a slot
    -- the destruction never bound.
    Spec.assertBool s (clashesIn [destruction] [TriggerCondition.ControlChanges (ControlTrigger.MkControlTrigger ControlDirection.Loses (ControlSubject.Bound destroyedSlot))] []) "a delayed condition naming a plurally bound slot is caught"
    Spec.assertBool s (not (clashesIn [destruction] [TriggerCondition.ControlChanges (ControlTrigger.MkControlTrigger ControlDirection.Loses (ControlSubject.Bound elsewhereSlot))] [])) "a delayed condition naming another slot is left alone"
    -- The reading side's third carrier: a Filter an effect carries, where CR
    -- 608.2h's Filter.IsControllerOfBound reads the slot through
    -- Parun.Engine.Filter.soleInSlot rather than through Resolve. Three boards
    -- differing in one thing each -- the ATOM against the group-tolerant
    -- Filter.IsBound, which is what proves the walk discriminates rather than
    -- reporting every slot a Filter names, and the SLOT against a name the
    -- destruction never bound.
    Spec.assertBool s (clashes [destruction, tapping (Filter.Type.IsControllerOfBound destroyedSlot)]) "a singular read inside a filter is caught"
    Spec.assertBool s (not (clashes [destruction, tapping (Filter.Type.IsBound destroyedSlot)])) "a group-tolerant read inside a filter is left alone"
    Spec.assertBool s (not (clashes [destruction, tapping (Filter.Type.IsControllerOfBound elsewhereSlot)])) "a singular read inside a filter of another slot is left alone"
    -- The same atom under a NEST, which is the half of that walk a top-level
    -- board cannot prove: an arm answering [] for Not would pass every assertion
    -- above.
    Spec.assertBool s (clashes [destruction, tapping (Filter.Type.Not (Filter.Type.IsControllerOfBound destroyedSlot))]) "a singular read nested inside a filter is caught"
    -- And the same atom in a DELAYED ability's condition, the other carrier
    -- clashesIn folds the walk over. Paired with the slot the destruction never
    -- bound, so the pair differs in the slot name alone.
    Spec.assertBool s (clashesIn [destruction] [TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching (Filter.Type.IsControllerOfBound destroyedSlot)))] []) "a singular read inside a delayed condition's filter is caught"
    Spec.assertBool s (not (clashesIn [destruction] [TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching (Filter.Type.IsControllerOfBound elsewhereSlot)))] [])) "a singular read inside a delayed condition's filter of another slot is left alone"
    -- The PlayerRef carrier, where CR 608.2h's HolderOfBound names an OBJECT
    -- slot and reads it through Resolve.playerRefPlayers' legalOne. Three boards
    -- differing in one thing
    -- each -- the ARM against the group-tolerant PlayerRef.EachInSlot, which is
    -- what proves the walk reads Resolve.playerRefSlots' arity rather than
    -- reporting every slot a reference names, and the SLOT against a name the
    -- destruction never bound.
    Spec.assertBool s (clashes [destruction, gaining (PlayerRef.HolderOfBound Holder.Controller Hop.Itself destroyedSlot)]) "a singular read inside a player reference is caught"
    Spec.assertBool s (not (clashes [destruction, gaining (PlayerRef.EachInSlot destroyedSlot)])) "a group-tolerant read inside a player reference is left alone"
    Spec.assertBool s (not (clashes [destruction, gaining (PlayerRef.HolderOfBound Holder.Controller Hop.Itself elsewhereSlot)])) "a singular read inside a player reference of another slot is left alone"
    -- The same arm NESTED IN AN OBJECTREF, which is the half a top-level field
    -- cannot prove: an objectRefPlayerRefs answering [] for the library walk
    -- would pass all three assertions above.
    Spec.assertBool s (clashes [destruction, revealing (PlayerRef.HolderOfBound Holder.Controller Hop.Itself destroyedSlot)]) "a singular read inside an object reference's own player reference is caught"
    -- And the guard that keeps the leg from fencing a shape no card writes:
    -- Rampage of the Clans' creator, Belltower Sphinx's miller, Marchesa's
    -- Decree's loser and Spikeshell Harrier's slowed player all print one.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any readsController . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card naming a player by the controller of a bound object"
    -- The boundary the leg above must not cross: a MINTED object's text is read
    -- in a resolution of its own, so the token's slot names are not this card's
    -- (#2735). The pair differs in nothing but whose text the atom sits in --
    -- the accepted board here and the rejected one four assertions up carry the
    -- same filter over the same slot.
    Spec.assertBool s (not (clashes [destruction, tokenReading (Filter.Type.IsControllerOfBound destroyedSlot)])) "a minted token's own filter is not the creating card's read"
    -- And the subtraction that buys it is a MULTISET one: the creating card's
    -- own read of the same slot survives the token reading it too. Without this
    -- leg a set difference would pass the assertion above and silently mask a
    -- real offender.
    Spec.assertBool s (clashes [destruction, tapping (Filter.Type.IsControllerOfBound destroyedSlot), tokenReading (Filter.Type.IsControllerOfBound destroyedSlot)]) "the creating card's own read survives a token reading the same slot"
    -- The reading side's fifth carrier: a NUMBER. CR 115.10a's group is what an
    -- earlier effect of the same resolution bound, and Quantity.AgainstSlot aims
    -- an inner number at the ONE object a slot names, through
    -- Parun.Engine.Filter.soleInSlot. Paired with the same number over a slot
    -- the destruction never bound.
    Spec.assertBool s (clashes [destruction, counting (against destroyedSlot)]) "a singular read inside a number is caught"
    Spec.assertBool s (not (clashes [destruction, counting (against elsewhereSlot)])) "a singular read inside a number of another slot is left alone"
    -- CR 608.2f's several dealers: the amount is read against each in turn, and
    -- the same amount under another dealer still reads the group singly.
    Spec.assertBool s (not (clashes [destruction, dealing destroyedSlot (against destroyedSlot)])) "a damage amount read off its own group of dealers is left alone"
    Spec.assertBool s (clashes [destruction, dealing elsewhereSlot (against destroyedSlot)]) "a damage amount read off a group that is not its dealer is caught"
    -- The same atom under a NEST, which is the half a top-level number cannot
    -- prove: a QuantitySlot.slots answering the empty set for Negate would pass
    -- both assertions above.
    Spec.assertBool s (clashes [destruction, counting (Quantity.Type.Arithmetic (Arithmetic.Negate (against destroyedSlot)))]) "a singular read nested inside a number is caught"
    -- The OTHER slot-naming arm of a number, on the same board: Quantity.InSlot
    -- reads Binding.amount through Parun.Engine.Binding.amountOf and reaches
    -- soleInSlot nowhere, so the group a plural binder wrote at that same
    -- name is not what it asks for and the card is legal. The pair
    -- differs from the caught board in the ARM alone -- same slot, same opcode --
    -- so it proves the walk discriminates rather than reporting every slot a
    -- number names.
    Spec.assertBool s (not (clashes [destruction, counting (Quantity.Type.InSlot destroyedSlot)])) "an amount read inside a number is left alone"
    -- And the two arms in ONE number, which is the half neither board above can
    -- prove: a walk that dropped the whole quantity on seeing an amount read
    -- would pass both of them and silently stop catching the object read beside
    -- it.
    Spec.assertBool s (clashes [destruction, counting (Quantity.Type.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Type.InSlot destroyedSlot) (against destroyedSlot))))]) "an object read beside an amount read of the same slot is still caught"
    -- And the guard that keeps the leg from being silently inert: the pool reads
    -- a slot inside a number -- Rabid Bite's damage is its dealer's power, aimed
    -- at the dealer's own slot.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any readsSlotInNumber . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card reading a slot inside a number"
    -- The PlayerRef carrier one step out: CR 118.12a's payer and CR 603.5's asker
    -- sit on a CLAUSE, so this pair goes through faceClashes rather than through
    -- `clashes` -- the walk from a face to its clauses is what is on trial. Three
    -- boards differing in one thing each, the PlayerRef leg's own posture: the
    -- ARM against the group-tolerant PlayerRef.EachInSlot, and the SLOT against a
    -- name the destruction never bound.
    Spec.assertBool s (faceClashes (payerFace (PlayerRef.HolderOfBound Holder.Controller Hop.Itself destroyedSlot))) "a resolution cost's payer naming a plurally bound slot is caught"
    Spec.assertBool s (not (faceClashes (payerFace (PlayerRef.EachInSlot destroyedSlot)))) "a group-tolerant payer is left alone"
    Spec.assertBool s (not (faceClashes (payerFace (PlayerRef.HolderOfBound Holder.Controller Hop.Itself elsewhereSlot)))) "a payer naming another slot is left alone"
    -- The same arm at the OTHER clause position, which the payer's boards cannot
    -- prove: a clausePlayerRefs answering [] for Optionality.Optional would pass
    -- all three above.
    Spec.assertBool s (faceClashes (askerFace (PlayerRef.HolderOfBound Holder.Controller Hop.Itself destroyedSlot))) "a may's asker naming a plurally bound slot is caught"
    Spec.assertBool s (not (faceClashes (askerFace (PlayerRef.HolderOfBound Holder.Controller Hop.Itself elsewhereSlot)))) "an asker naming another slot is left alone"
    -- And the guard that keeps this leg from fencing a shape no card writes: Mana
    -- Leak, Clash of Wills, Mystic Confluence and Don't Make a Sound all offer
    -- their cost to the targeted spell's controller, and Amulet of Safekeeping to
    -- the controller of the object that did the targeting.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any namesControllerOfBound . faceClausePlayerRefs) . snd) pool) "the pool has a card naming a clause's player by the controller of a bound object"
    Spec.assertEqWith s "a group binding is invisible to a singular reader" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 122.5's move onto a group: the corpus half. Synthetic Ancient
  -- Redistributor's group moves are the arms distributePair does ask about.
  Spec.it s "no card moves counters onto a group under a kinds arm the distribution cannot ask" $ do
    let offenders = fmap fst (filter (CardSpec.anySurveyedOrMinted cardMovesOntoGroupUnasked . snd) pool)
    Spec.assertEqWith s "no unasked group move" (fmap (S.nameOf . Printing.card) offenders) []
  -- And the rejecting direction: the unasked arm onto a group, whether named
  -- outright, by a slot several targets fill or by a slot a plural move bound,
  -- against the same arm onto a one-object slot and the asked arms onto a group.
  Spec.it s "the lint itself catches a move onto a group under an arm the distribution cannot ask" $ do
    let self = SlotName.MkSlotName (Text.pack "self")
        many = SlotName.MkSlotName (Text.pack "many")
        group = ObjectRef.EachMatching (Filter.Type.And [])
        moveOnto kinds to = Effect.MoveCounters (MoveCounters.MkMoveCounters (ObjectRef.InSlot self) kinds Nothing Nothing to)
        moving kinds to = (CardSpec.vanillaFace "Mover" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.singleton (moveOnto kinds to))}
        targeting slot kinds = (CardSpec.vanillaFace "Mover" CardSpec.instantLine) {Face.spell = Mint.oneModeTargeting (Map.singleton many slot) (Seq.singleton (moveOnto kinds (ObjectRef.InSlot many)))}
        binding kinds = (CardSpec.vanillaFace "Mover" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.fromList [Effect.Tap (Tap.MkTap group (Just many) Nothing), moveOnto kinds (ObjectRef.InSlot many)])}
        asked = [MovedKinds.EveryOfKind CounterKind.PlusOnePlusOne, MovedKinds.Chosen (Quantity.Type.Literal 2), MovedKinds.UpToOneChosen]
    Spec.assertBool s (cardMovesOntoGroupUnasked (moving MovedKinds.EachAbsentKind group)) "each absent kind onto a group is rejected"
    Spec.assertBool s (not (cardMovesOntoGroupUnasked (moving MovedKinds.EachAbsentKind (ObjectRef.InSlot self)))) "and onto an undeclared slot is accepted"
    Spec.assertBool s (not (cardMovesOntoGroupUnasked (targeting (TargetSlot.required Pool.Creatures Nothing) MovedKinds.EachAbsentKind))) "and onto a one-target slot is accepted"
    Spec.assertBool s (cardMovesOntoGroupUnasked (targeting (TargetSlot.upTo 2 Pool.Creatures Nothing) MovedKinds.EachAbsentKind)) "and onto a slot several targets fill is rejected"
    Spec.assertBool s (cardMovesOntoGroupUnasked (binding MovedKinds.EachAbsentKind)) "and onto a slot a plural move bound is rejected"
    Spec.assertEqWith s "and the asked arms onto a group are accepted" (fmap (\kinds -> cardMovesOntoGroupUnasked (moving kinds group)) asked) [False, False, False]
    Spec.assertEqWith s "and onto plural slots too" (fmap (\kinds -> (cardMovesOntoGroupUnasked (targeting (TargetSlot.upTo 2 Pool.Creatures Nothing) kinds), cardMovesOntoGroupUnasked (binding kinds))) asked) (replicate 3 (False, False))
  -- Unprinted: one slot named as both a fight's creatures (Parun.Types.Fight)
  -- on anything but a target slot of its own mode that several targets fill:
  -- `self` named twice, or a slot an earlier instruction bound. Scryfall
  -- `o:"fight each other" o:"two target creatures"` finds only Rivals' Duel and
  -- `o:"fights itself"` nothing (2026-12-09); a printing of either shape deletes
  -- this.
  Spec.it s "no card fights one slot as both creatures but a plural target slot" $ do
    duel <- S.printingOf s registry "Rivals' Duel"
    let offenders = fmap fst (filter (CardSpec.anySurveyedOrMinted cardFightsOneSlotOffTarget . snd) pool)
        self = SlotName.MkSlotName (Text.pack "self")
        pair = SlotName.MkSlotName (Text.pack "pair")
        fightOver slot = Effect.Fight (Fight.MkFight slot slot Hop.Itself Nothing False)
        targeting slot = (CardSpec.vanillaFace "Duel" CardSpec.instantLine) {Face.spell = Mint.oneModeTargeting (Map.singleton pair slot) (Seq.singleton (fightOver pair))}
        bound = (CardSpec.vanillaFace "Duel" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.fromList [Effect.Tap (Tap.MkTap (ObjectRef.EachMatching (Filter.Type.And [])) (Just pair) Nothing), fightOver pair])}
    Spec.assertBool s (CardSpec.anyFace (Foldable.any oneSlotFight . CardSpec.cardResolutionEffects) (Printing.card duel)) "Rivals' Duel is a one-slot fight to lint"
    Spec.assertEqWith s "a one-slot fight names a plural target slot" (fmap (S.nameOf . Printing.card) offenders) []
    Spec.assertBool s (not (cardFightsOneSlotOffTarget (targeting (TargetSlot.upTo 2 Pool.Creatures Nothing)))) "a slot several targets fill is accepted"
    Spec.assertBool s (cardFightsOneSlotOffTarget (targeting (TargetSlot.required Pool.Creatures Nothing))) "and a one-target slot is rejected"
    Spec.assertBool s (cardFightsOneSlotOffTarget ((CardSpec.vanillaFace "Duel" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.singleton (fightOver self))})) "and self as both is rejected"
    Spec.assertBool s (cardFightsOneSlotOffTarget bound) "and a slot a move bound is rejected"
  -- EndChosenBy asks a player which END of a library a card arrives at (CR
  -- 401.2), and only a library HAS ends -- so on any other destination it would
  -- put a question on the wire with no board behind it. A stated position on a
  -- non-library move is merely inert card data; this one is not, which is why it
  -- gets a lint of its own.
  Spec.it s "no MoveToZone leaves the end to an owner off a library" $ do
    let offends effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ zone _ _ _ placement _ _) -> endAsked placement && zone /= Zone.Library
          _ -> False
        asks effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ _ _ _ placement _ _) -> endAsked placement
          _ -> False
        endAsked placement = case placement of
          LibraryPlacement.EndChosenBy _ -> True
          LibraryPlacement.BeneathOrBottom _ -> True
          LibraryPlacement.Stated _ -> False
          LibraryPlacement.RandomOrder _ -> False
          LibraryPlacement.ArrangedBy _ -> False
          LibraryPlacement.Beneath _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep: with no owner-chosen end in the pool this
    -- would pass whatever a card said. Aetherspouts is the card that prints one.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any asks . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card leaving the end to each owner"
    Spec.assertEqWith s "only a library has ends" (fmap (S.nameOf . Printing.card) offenders) []
  -- A shuffled pile into a library is LibraryPlacement.RandomOrder's to say:
  -- Piling.Shuffled orders the batch before settleArrivals, where CR 401.4
  -- hands any other placement's order to the owner anyway, so the shuffle
  -- would ask a question nothing reads.
  Spec.it s "no MoveToZone shuffles a pile into a library" $ do
    let shuffledInto effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ zone _ _ _ _ _ piling) -> if piling == Piling.Shuffled then Just zone else Nothing
          _ -> Nothing
        offends effect = shuffledInto effect == Just Zone.Library
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
        doctored = Effect.MoveToZone (MoveToZone.MkMoveToZone (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "pile"))) Zone.Library EntryRiders.defaultValue Nothing Nothing LibraryPlacement.defaultValue Nothing Piling.Shuffled)
    -- Guards against a vacuous sweep: Ghastly Conscription shuffles its pile
    -- onto the battlefield.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any (Maybe.isJust . shuffledInto) . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a shuffled pile"
    Spec.assertBool s (offends doctored) "a shuffled pile into a library is rejected"
    Spec.assertEqWith s "no shuffled pile into a library" (fmap (S.nameOf . Printing.card) offenders) []
  -- Quantity.InstructedThisTurn counts what these mark, so a card printing a
  -- pile no field marks, or a mark on a card printing none, miscounts
  -- (Parun.Types.InstructedAct). Reminder text is left out.
  Spec.it s "a card marks a pile exactly where it prints one, and a guess likewise" $ do
    let piles effect = case effect of
          Effect.MoveToZone move -> MoveToZone.piling move /= Piling.Unpiled
          Effect.ChoosePermanents choice -> Maybe.isJust (ChoosePermanents.pileChooser choice) || Maybe.isJust (ChoosePermanents.rest choice)
          Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ playerEffect) -> playerEffect == PlayerEffect.BlocksFromPiles
          _ -> False
        separates ref = case ref of
          ObjectRef.ChosenCardFromAmong choice -> Maybe.isJust (ChosenCardFromAmong.pileChooser choice)
          _ -> False
        marksPile effect = piles effect || Foldable.any (separates . snd) (effectObjectRefs effect)
        guesses effect = case effect of
          -- Memory Test's naming of a pile is no guess by its own words.
          Effect.Guess guess -> case Guess.subject guess of
            GuessSubject.Names _ -> False
            _ -> True
          _ -> False
        prints stems surveyed =
          let text = Text.toLower (maybe Text.empty Text.Extra.withoutReminders (Face.oracleText (CardSpec.surveyedFace surveyed)))
           in Foldable.any (\stem -> Foldable.elem (Text.pack stem) (Text.words (Text.map (\c -> if Char.isAlpha c then c else ' ') text))) stems
        -- The Celestial Toymaker's own count prints both words.
        counts = Map.member (Text.pack "InstructedThisTurn") . CardSpec.surveyedStrings
        -- Spire Phantasm's guess is made as it is drafted, in no game.
        inTheDraft = Foldable.elem DraftAbility.GuessNextCard . Face.draftAbilities . CardSpec.surveyedFace
        aside surveyed = counts surveyed || inTheDraft surveyed
        marked p = Foldable.any (Foldable.any p . CardSpec.surveyedResolutionEffects)
        mismatched stems p surveyed = Foldable.any (prints stems) (filter (not . aside) surveyed) /= marked p (filter (not . aside) surveyed)
        offenders stems p = fmap (S.nameOf . Printing.card . fst) (filter (mismatched stems p . snd) pool)
        pileWords = ["pile", "piles"]
        guessWords = ["guess", "guesses", "guessed"]
        doctored text = foldMap (fmap (\face -> CardSpec.survey face {Face.oracleText = Just (Text.pack text)}) . Foldable.toList . Card.Type.faces . Printing.card . fst) (take 1 pool)
    Spec.assertBool s (Foldable.any (marked marksPile . snd) pool) "the pool has a pile"
    Spec.assertBool s (Foldable.any (marked guesses . snd) pool) "the pool has a guess"
    Spec.assertBool s (mismatched pileWords marksPile (doctored "Exile it in a face-down pile.")) "an unmarked pile is rejected"
    Spec.assertBool s (mismatched guessWords guesses (doctored "An opponent guesses.")) "an unmarked guess is rejected"
    Spec.assertEqWith s "a pile" (offenders pileWords marksPile) []
    Spec.assertEqWith s "a guess" (offenders guessWords guesses) []
  -- Unprinted: a stated end on an Arrange of graveyard cards, which
  -- Parun.Engine.Event.Record.arrangeGraveyard has no reading of. Fossil Find
  -- keeps the sweep from being vacuous and, doctored, is the rejecting side.
  Spec.it s "no Arrange of graveyard cards states an end" $ do
    let ofGraveyard effect = case effect of
          Effect.Arrange arrangement -> case Arrange.ref arrangement of
            ObjectRef.EachCardInGraveyard {} -> Just arrangement
            ObjectRef.ChosenCardInGraveyard {} -> Just arrangement
            ObjectRef.RandomCardInGraveyard {} -> Just arrangement
            ObjectRef.TopOfGraveyard {} -> Just arrangement
            _ -> Nothing
          _ -> Nothing
        offends arrangement = Maybe.isJust (Arrange.end arrangement)
        arrangements surveyed = Foldable.concatMap (Maybe.mapMaybe ofGraveyard . CardSpec.surveyedResolutionEffects) (snd surveyed)
        offenders = fmap fst (filter (Foldable.any offends . arrangements) pool)
        fossilFind = Foldable.concatMap arrangements (filter ((== CardName.MkCardName (Text.pack "Fossil Find")) . S.nameOf . Printing.card . fst) pool)
    Spec.assertEqWith s "Fossil Find arranges its graveyard with no end" (fmap offends fossilFind) [False]
    Spec.assertEqWith s "a doctored end is rejected" (fmap (\a -> offends a {Arrange.end = Just LibraryPosition.Top}) fossilFind) [True]
    Spec.assertEqWith s "no Arrange of graveyard cards states an end" (fmap (S.nameOf . Printing.card) offenders) []
  -- Unprinted: an Arrange that shuffles first and states no end, leaving the
  -- cards at positions the shuffle has just moved out from under them. Lim-Dûl's
  -- Vault keeps the sweep from being vacuous and, doctored, is the rejecting
  -- side.
  Spec.it s "no Arrange shuffles first without an end" $ do
    let arrangements surveyed = Foldable.concatMap (Maybe.mapMaybe (\effect -> case effect of Effect.Arrange a -> Just a; _ -> Nothing) . CardSpec.surveyedResolutionEffects) (snd surveyed)
        offends arrangement = Maybe.isJust (Arrange.shuffleFirst arrangement) && Maybe.isNothing (Arrange.end arrangement)
        offenders = fmap fst (filter (Foldable.any offends . arrangements) pool)
        vault = Foldable.concatMap (filter (Maybe.isJust . Arrange.shuffleFirst) . arrangements) (filter ((== CardName.MkCardName (Text.pack "Lim-D\251l's Vault")) . S.nameOf . Printing.card . fst) pool)
    Spec.assertEqWith s "Lim-D\251l's Vault shuffles first and states an end" (fmap offends vault) [False]
    Spec.assertEqWith s "a doctored missing end is rejected" (fmap (\a -> offends a {Arrange.end = Nothing}) vault) [True]
    Spec.assertEqWith s "no Arrange shuffles first without an end" (fmap (S.nameOf . Printing.card) offenders) []
  -- Unprinted: a trigger or count that reads a token or a spell copy put into a
  -- graveyard, hand, library or exile from anywhere: each printed one says
  -- "card". The printed card that does read one narrows this lint.
  Spec.it s "CR 108.2b / 707.10 every trigger or count of things put into a zone from anywhere asks for a card" $ do
    let offenders = fmap fst (filter (CardSpec.anySurveyedOrMinted admitsNonCardArrival . snd) pool)
        creature = CardSpec.spellLine CardType.Creature Set.empty []
        notToken = Filter.Type.Not Filter.Type.IsToken
        watching f origins = (CardSpec.vanillaFace "Watcher" creature) {Face.triggeredAbilities = [CardSpec.oneEffectTrigger (TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Graveyard) {PutIntoZoneTrigger.card = ActingPermanent.Matching f, PutIntoZoneTrigger.from = Set.fromList origins}) (CardSpec.youDraw 1)]}
    Spec.assertEqWith s "no card's arrivals admit a token or a copy" (fmap (S.nameOf . Printing.card) offenders) []
    Spec.assertEqWith s "a watcher from anywhere, or from the stack, excluding only tokens is rejected" (fmap (admitsNonCardArrival . watching notToken) [[], [Zone.Stack]]) [True, True]
    Spec.assertBool s (not (admitsNonCardArrival (watching notToken [Zone.Library]))) "and one of a library, which holds only cards, is accepted"
    Spec.assertBool s (not (admitsNonCardArrival (watching (Filter.Type.And [Filter.Type.IsCard]) []))) "and so is one asking for a card"
    -- The counting half, on Dimir Strandcatcher with its filter loosened.
    catcher <- S.printingOf s registry "Dimir Strandcatcher"
    let arrivals = filter (\count -> case Count.Type.scope count of Scope.InHistory (EventShape.CardArrivedIn _) -> True; _ -> False) (CardSpec.cardCounts (S.combinedFace catcher))
        counting count = (CardSpec.vanillaFace "Counter" creature) {Face.triggeredAbilities = [CardSpec.oneEffectTrigger (TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Graveyard)) (Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Type.Count count) Nothing Nothing Nothing Nothing False))]}
    Spec.assertEqWith s "Dimir Strandcatcher's count asks for a card" (fmap (admitsNonCardArrival . counting) arrivals) [False]
    Spec.assertEqWith s "and excluding only tokens it is rejected" (fmap (\count -> admitsNonCardArrival (counting count {Count.Type.filter = notToken})) arrivals) [True]
  -- Unprinted: a sacrifice trigger narrowed to SacrificeCause.Ordinary, and a
  -- card-written ActOnPermanents under SacrificeCause.Devour, which only
  -- Parun.Engine.Keyword's CR 702.82a row may carry (CR 702.82b). The printed
  -- card that writes either deletes its lint.
  Spec.it s "no card narrows a sacrifice trigger to ordinary sacrifices" $ do
    let offenders = fmap fst (filter (CardSpec.anySurveyedOrMinted (sacrificeTriggerCaused (== Just SacrificeCause.Ordinary)) . snd) pool)
    -- Guards against a vacuous sweep: Kresh the Bloodbraided Avatar's trigger
    -- names a cause.
    Spec.assertBool s (Foldable.any (CardSpec.anySurveyedOrMinted (sacrificeTriggerCaused Maybe.isJust) . snd) pool) "the pool has a sacrifice trigger naming a cause"
    Spec.assertEqWith s "no ordinary-only sacrifice trigger" (fmap (S.nameOf . Printing.card) offenders) []
  Spec.it s "no card writes a devour sacrifice" $ do
    let offenders = fmap fst (filter (CardSpec.anySurveyedOrMinted (sacrificeAnyNumberCaused (== SacrificeCause.Devour)) . snd) pool)
    -- Guards against a vacuous sweep: Shimatsu the Bloodcloaked writes an
    -- ordinary one.
    Spec.assertBool s (Foldable.any (CardSpec.anySurveyedOrMinted (sacrificeAnyNumberCaused (== SacrificeCause.Ordinary)) . snd) pool) "the pool writes a sacrifice-any-number"
    Spec.assertEqWith s "no card-written devour sacrifice" (fmap (S.nameOf . Printing.card) offenders) []
  Spec.it s "the sacrifice-cause lints catch an unprinted cause" $ do
    let creature = CardSpec.spellLine CardType.Creature Set.empty []
        sacrificed cause = TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger (PlayerActsOn.MkPlayerActsOn PlayerRelation.You (Filter.Type.HasCardType CardType.Creature)) Batching.EachOccurrence cause Nothing)
        triggering condition = (CardSpec.vanillaFace "Watcher" creature) {Face.triggeredAbilities = [CardSpec.oneEffectTrigger condition (CardSpec.youDraw 1)]}
        entering cause = (CardSpec.vanillaFace "Eater" creature) {Face.replacementEffects = [PrintedReplacement.MkPrintedReplacement Nothing (ReplacementEffect.EntryR (EntryR.MkEntryR Filter.Type.IsSource (EntryRewrite.ActOnPermanents (ActOnPermanents.MkActOnPermanents (Filter.Type.HasCardType CardType.Creature) (Just CounterKind.PlusOnePlusOne) (Quantity.Type.Literal 1) (EntryAct.Sacrifice cause) EntryExtent.AnyNumber Nothing)))) Set.empty Nothing]}
        ordinaryOnly, devouring :: (CardSpec.Surveyable a) => a -> Bool
        ordinaryOnly = sacrificeTriggerCaused (== Just SacrificeCause.Ordinary)
        devouring = sacrificeAnyNumberCaused (== SacrificeCause.Devour)
    Spec.assertBool s (ordinaryOnly (triggering (sacrificed (Just SacrificeCause.Ordinary)))) "an ordinary-only sacrifice trigger is rejected"
    Spec.assertBool s (ordinaryOnly (triggering (TriggerCondition.AnyOf [sacrificed (Just SacrificeCause.Ordinary)]))) "and one inside AnyOf"
    Spec.assertEqWith s "and a devour or uncaused trigger is accepted" (fmap (ordinaryOnly . triggering . sacrificed) [Just SacrificeCause.Devour, Nothing]) [False, False]
    Spec.assertBool s (devouring (entering SacrificeCause.Devour)) "a card-written devour sacrifice is rejected"
    Spec.assertBool s (not (devouring (entering SacrificeCause.Ordinary))) "and an ordinary one is accepted"
  -- Unprinted: a quality chooser naming several seats. Common.askedChooser
  -- has the controller pick one for a relation and skips the choice for a
  -- set. The printed card that writes one deletes this lint.
  Spec.it s "a ChooseQuality chooser names one seat" $ do
    let chooserOf effect = case effect of
          Effect.ChooseQuality choice -> case ChooseQuality.chooser choice of
            QualityChooser.Player ref -> Just ref
            QualityChooser.EachPlayer _ _ -> Nothing
          _ -> Nothing
        offends face = Foldable.any (maybe False (not . namesOneSeat) . chooserOf) (CardSpec.cardResolutionEffects face)
        offenders = fmap fst (filter (CardSpec.anySurveyedOrMinted offends . snd) pool)
    Spec.assertEqWith s "every quality chooser names one seat" (fmap (S.nameOf . Printing.card) offenders) []
    wayfarer <- S.printingOf s registry "Pale Wayfarer"
    let card = S.combinedFace wayfarer
        rechoose ref effect = case effect of
          Effect.ChooseQuality choice -> Effect.ChooseQuality choice {ChooseQuality.chooser = QualityChooser.Player ref}
          other -> other
        overActivated f face =
          face
            { Face.activatedAbilities =
                fmap
                  ( \ability ->
                      ability
                        { ActivatedAbility.modal =
                            (ActivatedAbility.modal ability)
                              { Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap (\c -> c {Clause.effects = fmap f (Clause.effects c)}) (Mode.clauses mode)}) (Modal.modes (ActivatedAbility.modal ability))
                              }
                        }
                  )
                  (Face.activatedAbilities face)
            }
        target = SlotName.MkSlotName (Text.pack "target")
    -- Guards against a vacuous sweep: Pale Wayfarer's chooser is its target's
    -- controller, a PlayerRef.
    Spec.assertBool s (Foldable.any (Maybe.isJust . chooserOf) (CardSpec.cardResolutionEffects card)) "setup: Pale Wayfarer names a quality chooser"
    Spec.assertBool s (not (offends card)) "its target's controller is accepted"
    Spec.assertBool s (offends (overActivated (rechoose (PlayerRef.Relative PlayerRelation.Opponent)) card)) "an opponent is rejected"
    Spec.assertBool s (offends (overActivated (rechoose (PlayerRef.EachInSlot target)) card)) "and every player a slot names is rejected"
  -- Unprinted: a secret choice by one player of any quality but a subtype, a
  -- bounded number or a word that ends with its resolution, which
  -- Event.secretChoiceOf cannot read back. The printed card that writes one
  -- deletes this lint.
  Spec.it s "one player's secret choice is of a subtype, a bounded number or an unlinked word" $ do
    let secretly effect = case effect of
          Effect.ChooseQuality choice
            | ChooseQuality.secret choice,
              QualityChooser.Player _ <- ChooseQuality.chooser choice ->
                Just choice
          _ -> Nothing
        readable choice = case ChooseQuality.quality choice of
          ChosenQuality.Word _ -> not (ChooseQuality.linked choice)
          ChosenQuality.Subtype _ -> True
          ChosenQuality.Number _ _ most _ _ -> Maybe.isJust most
          _ -> False
        offends face = Foldable.any (maybe False (not . readable) . secretly) (CardSpec.cardResolutionEffects face)
        offenders = fmap fst (filter (CardSpec.anySurveyedOrMinted offends . snd) pool)
    Spec.assertEqWith s "every such choice can be read back" (fmap (S.nameOf . Printing.card) offenders) []
    killer <- S.printingOf s registry "A Killer Among Us"
    let card = S.combinedFace killer
        choosing quality effect = case effect of
          Effect.ChooseQuality choice -> Effect.ChooseQuality choice {ChooseQuality.quality = quality}
          other -> other
        rewriting change face =
          face
            { Face.triggeredAbilities =
                fmap
                  (\ability -> ability {TriggeredAbility.modal = (TriggeredAbility.modal ability) {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap (\c -> c {Clause.effects = fmap change (Clause.effects c)}) (Mode.clauses mode)}) (Modal.modes (TriggeredAbility.modal ability))}})
                  (Face.triggeredAbilities face)
            }
        doctored quality = rewriting (choosing quality) card
        number most = ChosenQuality.Number ChoiceOrdinal.First 0 most CardSelection.ByChoice ChoiceDistinct.MayRepeat
    Spec.assertBool s (not (offends card)) "A Killer Among Us's creature type is accepted"
    Spec.assertBool s (offends (doctored ChosenQuality.Parity)) "a parity is rejected"
    Spec.assertBool s (offends (doctored (number Nothing))) "and an unbounded number"
    Spec.assertBool s (not (offends (doctored (number (Just 6))))) "and a bounded one is accepted"
    azurescale <- S.printingOf s registry "Cunning Azurescale"
    let dragon = S.combinedFace azurescale
        linking effect = case effect of
          Effect.ChooseQuality choice -> Effect.ChooseQuality choice {ChooseQuality.linked = True}
          other -> other
    Spec.assertBool s (not (offends dragon)) "Cunning Azurescale's word is accepted"
    Spec.assertBool s (offends (rewriting linking dragon)) "and a linked one is rejected"
  -- Unprinted: a total-power cost several players are offered severally.
  -- Prompt.ChooseForTotalPower does not carry what the offer's earlier payers
  -- chose (CR 101.4b), which Prompt.ChooseSacrifices does. The printed card
  -- that writes one builds it and deletes this lint.
  Spec.it s "no card offers a total-power cost to several payers severally" $ do
    let totalPower component = case component of
          CostComponent.TapForTotalPower {} -> True
          _ -> False
        several gate =
          PayGate.grouping gate == PayerGrouping.Severally
            && not (namesOneSeat (PayGate.payer gate))
            && Foldable.any (Foldable.any totalPower . Cost.Type.components) (CostChoice.unwrap (PayGate.cost gate))
        offends face = Foldable.any (Foldable.any several . CardSpec.payGatesOf) (CardSpec.faceModals face)
        offenders = fmap fst (filter (CardSpec.anySurveyedOrMinted offends . snd) pool)
    Spec.assertEqWith s "every total-power gate names one payer" (fmap (S.nameOf . Printing.card) offenders) []
    dreadnought <- S.printingOf s registry "Phyrexian Dreadnought"
    let card = S.combinedFace dreadnought
        repay ref gate = gate {PayGate.payer = ref}
        overGates f face =
          face
            { Face.triggeredAbilities =
                fmap
                  ( \ability ->
                      ability
                        { TriggeredAbility.modal =
                            (TriggeredAbility.modal ability)
                              { Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap (\c -> c {Clause.payGate = fmap f (Clause.payGate c)}) (Mode.clauses mode)}) (Modal.modes (TriggeredAbility.modal ability))
                              }
                        }
                  )
                  (Face.triggeredAbilities face)
            }
    -- Guards against a vacuous sweep: Phyrexian Dreadnought's gate is its
    -- controller's.
    Spec.assertBool s (not (Foldable.all (Foldable.null . CardSpec.payGatesOf) (CardSpec.faceModals card))) "setup: Phyrexian Dreadnought writes a gate"
    Spec.assertBool s (not (offends card)) "its controller is accepted"
    Spec.assertBool s (offends (overGates (repay (PlayerRef.Relative PlayerRelation.Opponent)) card)) "each opponent is rejected"
  -- Unprinted: Parun.Engine.Cost and Parun.Engine.Cast read a play
  -- permission's keywords, a land play's budget and a per-type budget off a
  -- card in exile only (CR 601.3, 400.7h), and no printing writes one on a permission reaching a graveyard
  -- (Scryfall o:mill o:/you may (play|cast) (a|one|up to)[^.]*(from among|of)
  -- (those|them|the milled)/, 2026-12-22: Locke, Treasure Hunter's one cast is
  -- the only standing budget). The printed card that does builds them and
  -- deletes this lint.
  Spec.it s "no play permission outside exile carries keywords, or a land play's or per-type budget" $ do
    let offenders = fmap fst (filter (CardSpec.anySurveyedOrMinted (Foldable.any nonExileRidersOffend . CardSpec.cardResolutionEffects) . snd) pool)
        riders effect = case effect of
          Effect.GrantPlayFromExile grant -> GrantPlayFromExile.zone grant == GrantZone.Exile && exileOnlyRiders grant
          _ -> False
    -- Guards against a vacuous sweep: Durnan of the Yawning Portal and
    -- Chiss-Goria, Forge Tyrant carry the riders in exile, which passes.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any riders . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has an exile permission carrying a rider"
    Spec.assertEqWith s "a permission outside exile carries no exile-only rider" (fmap (S.nameOf . Printing.card) offenders) []
  Spec.it s "the lint itself catches keywords and a land play's or per-type budget on a permission outside exile" $ do
    let bare zone = GrantPlayFromExile.MkGrantPlayFromExile Duration.UntilEndOfTurn (PlayerRef.Relative PlayerRelation.You) (ObjectRef.EachMatching (Filter.Type.And [])) ManaSpending.AsProduced Nothing Nothing PermissionVerb.Play 0 Nothing TapState.Untapped TapState.Untapped Nothing [] zone (Filter.Type.And []) PlayPermissionOrigin.Granted
        keyworded zone = (bare zone) {GrantPlayFromExile.keywords = [Keyword.Undaunted]}
        budgeted zone = (bare zone) {GrantPlayFromExile.upTo = Just (PlayAllowance.Plays 1)}
        castOnly grant = grant {GrantPlayFromExile.verb = PermissionVerb.Cast}
        perType zone = castOnly ((bare zone) {GrantPlayFromExile.upTo = Just (PlayAllowance.EachCardTypeBut Set.empty)})
        caught grant = Foldable.any nonExileRidersOffend (CardSpec.cardResolutionEffects ((CardSpec.vanillaFace "Granter" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.singleton (Effect.GrantPlayFromExile grant))}))
        zones = [GrantZone.Exile, GrantZone.Graveyard, GrantZone.AnyPublic]
    Spec.assertEqWith s "keywords are rejected outside exile" (fmap (caught . keyworded) zones) [False, True, True]
    Spec.assertEqWith s "and a budget a land play could spend" (fmap (caught . budgeted) zones) [False, True, True]
    Spec.assertEqWith s "and a per-type budget" (fmap (caught . perType) zones) [False, True, True]
    Spec.assertEqWith s "but a count of casts is accepted (Locke, Treasure Hunter)" (fmap (caught . castOnly . budgeted) zones) [False, False, False]
    Spec.assertEqWith s "and so is a bare permission" (fmap (caught . bare) zones) [False, False, False]
  -- CR 608.2d: a choice an effect offers is announced while the effect is
  -- applied, so an opcode that gathers its objects through the pure
  -- Parun.Engine.Resolve.Slots.objectRefObjects cannot make one, and a
  -- chooser-shaped ref written there names no object (CR 101.3, CR 609.3). The
  -- opcodes that reach Resolve.askingObjects ask every question, and a card may
  -- write only the ones a gameplay test exercises there -- see effectObjectRefs.
  Spec.it s "no effect asks for a chosen card where nothing can ask" $ do
    let offenders = fmap fst (filter (not . Foldable.all (Foldable.all (Foldable.null . inertChoosers) . CardSpec.surveyedAuthoredEffects) . snd) pool)
        asks = Foldable.any (Foldable.any (Foldable.any (Foldable.any (chooserRef . snd) . effectObjectRefs) . CardSpec.surveyedAuthoredEffects) . snd) pool
    -- Guards against a vacuous sweep in the ONE direction it can guard: with no
    -- chooser-shaped ref in the pool at all this would pass whatever a card said.
    -- Exhume, Elvish Piper, Commune with the Gods and Merfolk Spy print them.
    Spec.assertBool s asks "the pool has a card asking a player to pick a card"
    Spec.assertEqWith s "a chosen card under an opcode that cannot ask (CR 608.2d)" (fmap (S.nameOf . Printing.card) offenders) []
  Spec.it s "no AllOf outside a move, a play grant, a loop, a damage instruction, a destruction, a shuffle-in, a modification, a cast offer, a tap, an untap, a binding, a reveal, a discard, a counter placement or removal, a prohibition, a phase-out, a conjure, a restart, a token's lenders, a copy's candidates or a change of targets' spells" $ do
    let offenders = fmap fst (filter (Foldable.any (Foldable.any strayAllOf . CardSpec.surveyedAuthoredEffects) . snd) pool)
        moved = Foldable.any (Foldable.any (Foldable.any (Foldable.any (isAllOf . snd) . effectObjectRefs) . CardSpec.surveyedAuthoredEffects) . snd) pool
        isAllOf ref = case ref of
          ObjectRef.AllOf _ -> True
          _ -> False
    -- Guards against a vacuous sweep: Hanweir Battlements, Sandman, Shifting
    -- Scoundrel and Synthetic Tidal Recall print one under a move.
    Spec.assertBool s moved "the pool has an AllOf under a move"
    Spec.assertEqWith s "an AllOf under an opcode that reads one ref" (fmap (S.nameOf . Printing.card) offenders) []
  -- The sweep above passes VACUOUSLY: every committed card writes its chooser
  -- under an asking pair. Both directions are proven here instead, against
  -- hand-built effects (never a card file -- a misauthored card must not be
  -- loadable).
  --
  -- Every question gets an accept case AND a reject case, so no degenerate
  -- classification passes. A move allows every question, so its row rules
  -- nothing out alone.
  Spec.it s "the lint itself catches a chosen card under an opcode that cannot ask" $ do
    exhume <- S.printingOf s registry "Exhume"
    let anyCard = Filter.Type.HasCardType CardType.Creature
        group = SlotName.MkSlotName (Text.pack "revealed")
        inGraveyard = ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard Chooser.TheController (ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You)) anyCard HowMany.one Nothing Set.empty)
        inHand = ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand (PlayerRef.Relative PlayerRelation.You) anyCard HowMany.one Nothing)
        fromAmong = ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong group anyCard HowMany.one Nothing Nothing Set.empty (PlayerRef.Relative PlayerRelation.You) Nothing False CardSelection.ByChoice False)
        atRandom = ObjectRef.RandomCard (RandomCard.MkRandomCard HiddenZone.Hand (PlayerRef.Relative PlayerRelation.You) anyCard (Quantity.Type.Literal 1))
        atRandomInGraveyard = ObjectRef.RandomCardInGraveyard (RandomCardInGraveyard.MkRandomCardInGraveyard (ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You)) anyCard (Quantity.Type.Literal 1))
        sought = ObjectRef.RandomCard (RandomCard.MkRandomCard HiddenZone.Library (PlayerRef.Relative PlayerRelation.You) anyCard (Quantity.Type.Literal 1))
        anyNumber = ObjectRef.ChosenPermanents (ChosenPermanents.MkChosenPermanents anyCard (PlayerRef.Relative PlayerRelation.You) (HowMany.UpTo Nothing) Nothing Zone.Battlefield Set.empty CardSelection.ByChoice Set.empty)
        onePermanent = ObjectRef.ChosenPermanents (ChosenPermanents.MkChosenPermanents anyCard (PlayerRef.Relative PlayerRelation.You) HowMany.one Nothing Zone.Battlefield Set.empty CardSelection.ByChoice Set.empty)
        pairing ref = Effect.Pair (Pair.Type.MkPair ref CardType.Creature)
        sourceAndOne = ObjectRef.AllOf (onePermanent :| [ObjectRef.EachMatching Filter.Type.IsSource])
        moves ref = Effect.MoveToZone (MoveToZone.MkMoveToZone ref Zone.Battlefield EntryRiders.defaultValue Nothing Nothing LibraryPlacement.defaultValue Nothing Piling.Unpiled)
        reveals ref = Effect.Reveal (Reveal.MkReveal ref Nothing Nothing)
        looks ref = Effect.LookAt (LookAt.MkLookAt ref group (PlayerRef.Relative PlayerRelation.You))
        inert :: [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> [Bool]
        inert = fmap (not . Foldable.null . inertChoosers)
    Spec.assertEqWith
      s
      "a move allows the three chosen arms and the random one"
      (inert (fmap moves [inGraveyard, inHand, fromAmong, atRandom]))
      [False, False, False, False]
    Spec.assertEqWith
      s
      "CR 701.20a's reveal allows from-among, at-random and a hand's chosen cards (Blackmail), and not a graveyard's"
      (inert (fmap reveals [inGraveyard, inHand, fromAmong, atRandom]))
      [True, False, False, False]
    -- CR 701.9b's two exceptions over Discard.These, Duress's from-among and
    -- Hymn to Tourach's at-random, and its own choice in a hand (Draconic Fealty).
    Spec.assertEqWith
      s
      "CR 701.9b's discard allows a hand's chosen cards, from-among and at-random, and not a graveyard's"
      (inert (fmap discardsThese [inGraveyard, inHand, fromAmong, atRandom]))
      [True, False, False, False]
    -- Tovolar, Dire Overlord's opcode. CR 701.27a turns over PERMANENTS, so it
    -- allows the battlefield questions and NONE of the four card-shaped arms.
    Spec.assertEqWith
      s
      "a transform allows none of the four card-shaped chosen arms"
      (inert (fmap (Effect.Transform . Transform.plain) [inGraveyard, inHand, fromAmong, atRandom]))
      [True, True, True, True]
    -- "The battlefield questions are allowed everywhere": accepted under
    -- Transform, MoveToZone and Untap (Teferi, Hero of Dominaria), rejected under
    -- Reveal and Tap, which allow other questions.
    Spec.assertEqWith
      s
      "the battlefield subset is allowed by transform, move and untap and by neither other site"
      (inert [Effect.Transform (Transform.plain anyNumber), moves anyNumber, Effect.Untap (Untap.plain anyNumber), reveals anyNumber, Effect.Tap (Tap.plain anyNumber)])
      [False, False, False, True, True]
    -- The singular of the arm above -- Hanweir Battlements' "exile them, then
    -- meld them" -- at the same sites, plus Pair, which allows ONLY the singular
    -- (CR 702.95a's one partner).
    Spec.assertEqWith
      s
      "one chosen permanent is allowed by transform, move and pair and by neither other site"
      (inert [Effect.Transform (Transform.plain onePermanent), moves onePermanent, pairing onePermanent, reveals onePermanent, Effect.Tap (Tap.plain onePermanent)])
      [False, False, False, True, True]
    Spec.assertBool s (not (Foldable.null (inertChoosers (pairing anyNumber)))) "a pair allows no plural choice"
    -- "Any number from among them" is tested under a reveal and a move.
    let anyFromAmong = ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong group anyCard (HowMany.UpTo Nothing) Nothing Nothing Set.empty (PlayerRef.Relative PlayerRelation.You) Nothing False CardSelection.ByChoice False)
    Spec.assertEqWith s "any number from among them is allowed by a reveal and a move alone" (inert [reveals anyFromAmong, moves anyFromAmong, discardsThese anyFromAmong]) [False, False, True]
    -- Twilight Diviner's "a copy of one of them", I Am Never Alone's one of
    -- two commanders and Orvar, the All-Form's "one of those permanents" are
    -- the questions a copy asks.
    let tokenCopies ref = Effect.CreateCopy (CreateCopy.MkCreateCopy (Quantity.Type.Literal 1) (CopyOriginal.OfObject ref) EntryRiders.defaultValue Nothing [] (PlayerRef.Relative PlayerRelation.You) False Nothing Zone.Battlefield)
        oneOfYours = ObjectRef.OneAmong CardSelection.ByChoice (ObjectRef.EachCard anyCard)
    Spec.assertEqWith s "a copy allows one card from among them, one chosen among, one permanent, and no other chosen arm" (inert (fmap tokenCopies [inGraveyard, inHand, fromAmong, atRandom, anyFromAmong, oneOfYours, onePermanent, anyNumber])) [True, True, False, True, True, False, False, True]
    -- An exact count other than one: a move's test (Split the Party), a tap's
    -- (Saji's Torrent) and an untap's (Mist of Stagnation) reach it.
    let exactlyTwo = ObjectRef.ChosenPermanents (ChosenPermanents.MkChosenPermanents anyCard (PlayerRef.Relative PlayerRelation.You) (HowMany.Exactly (Quantity.Type.Literal 2)) Nothing Zone.Battlefield Set.empty CardSelection.ByChoice Set.empty)
    Spec.assertEqWith s "two exactly chosen permanents are allowed by a move, a tap and an untap alone" (inert [moves exactlyTwo, Effect.Transform (Transform.plain exactlyTwo), Effect.Tap (Tap.plain exactlyTwo), Effect.Untap (Untap.plain exactlyTwo)]) [False, True, False, False]
    -- A choice out of exile is not a battlefield question at any count, so the
    -- permanent opcodes refuse it and a move alone allows it.
    let exiled count = ObjectRef.ChosenPermanents (ChosenPermanents.MkChosenPermanents anyCard (PlayerRef.Relative PlayerRelation.You) count Nothing Zone.Exile Set.empty CardSelection.ByChoice Set.empty)
    Spec.assertEqWith
      s
      "an exile choice is allowed by a move alone"
      (inert [moves (exiled (HowMany.UpTo Nothing)), Effect.Transform (Transform.plain (exiled (HowMany.UpTo Nothing))), Effect.Untap (Untap.plain (exiled (HowMany.UpTo Nothing))), pairing (exiled HowMany.one)])
      [False, True, True, True]
    -- Hanweir Battlements' "exile them": the source beside one chosen
    -- permanent, fenced by its member's question, and refused outside a move, a
    -- play grant, a loop, a shuffle-in, a tap or an untap by strayAllOf.
    Spec.assertEqWith
      s
      "the source with one chosen permanent is allowed where one chosen permanent is"
      (inert [Effect.Transform (Transform.plain sourceAndOne), moves sourceAndOne, reveals sourceAndOne, Effect.Tap (Tap.plain sourceAndOne)])
      [False, False, True, True]
    Spec.assertEqWith
      s
      "AllOf is refused outside a move, a play grant, a loop, a shuffle-in, a tap or an untap"
      (fmap strayAllOf [moves sourceAndOne, Effect.ShuffleIntoLibrary (ShuffleIntoLibrary.MkShuffleIntoLibrary Nothing sourceAndOne Nothing), Effect.Tap (Tap.plain (ObjectRef.AllOf (ObjectRef.EachMatching anyCard :| []))), Effect.Untap (Untap.plain sourceAndOne), Effect.Transform (Transform.plain sourceAndOne), Effect.Detain (ObjectRef.AllOf (ObjectRef.EachMatching anyCard :| []))])
      [False, False, False, False, True, True]
    -- A reveal's may be an AllOf (Psychotic Episode), but not one holding a
    -- from-among pick, which its shower would misread.
    Spec.assertEqWith
      s
      "AllOf is allowed under a reveal unless a member is a from-among pick"
      (fmap strayAllOf [reveals (ObjectRef.AllOf (ObjectRef.EachMatching anyCard :| [])), reveals (ObjectRef.AllOf (ObjectRef.EachMatching anyCard :| [fromAmong]))])
      [False, True]
    -- A copy's per-candidate ref may be an AllOf (Radiate); its own ref and a
    -- stated target may not.
    let both = ObjectRef.AllOf (ObjectRef.EachMatching anyCard :| [ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.AnyPlayer) Nothing Nothing)])
        copies ref targets = Effect.CopyStackObject (CopyStackObject.MkCopyStackObject ref targets CopyStackObject.defaultQuantity CopyStackObject.defaultCopier [] Nothing Nothing Nothing)
        spell = ObjectRef.EachMatching anyCard
    Spec.assertEqWith
      s
      "AllOf is allowed as a copy's candidates alone"
      (fmap strayAllOf [copies spell (CopyTargets.ForEach both), copies both (CopyTargets.ForEach spell), copies spell (CopyTargets.Stated both)])
      [False, True, True]
    -- The spells a change of targets reads may be an AllOf (Chef's Kiss); a ref
    -- bounding the new targets may not.
    let changes ref onto barred = Effect.ChangeTargets (ChangeTargets.MkChangeTargets ref ChangeCount.Every onto barred CardSelection.AtRandom)
    Spec.assertEqWith
      s
      "AllOf is allowed as a change of targets' spells alone"
      (fmap strayAllOf [changes both Nothing [], changes spell (Just (RecipientRef.Permanents both)) [], changes spell Nothing [RecipientRef.Permanents both]])
      [False, True, True]
    -- The at-random arm one zone over, allowed by a move -- Ghoulraiser's
    -- "return a Zombie card at random from your graveyard to your hand" -- and
    -- by a look, which binds it for a later clause (Deadbridge Chant). Rejected
    -- under the other two sites allowing the hand's at-random arm: CR 400.2's
    -- face-up pile is already shown, and CR 701.9a discards out of a HAND.
    Spec.assertEqWith
      s
      "a random graveyard card is allowed by a move and a look alone"
      (inert [moves atRandomInGraveyard, looks atRandomInGraveyard, reveals atRandomInGraveyard, discardsThese atRandomInGraveyard, Effect.Tap (Tap.plain atRandomInGraveyard)])
      [False, False, True, True, True]
    -- The at-random arm over a LIBRARY, the Gates' seek, allowed by a
    -- move, and by a look, heist's: seek reveals nothing, and CR 701.9a
    -- discards out of a HAND.
    Spec.assertEqWith
      s
      "a sought card is allowed by a move and a look alone"
      (inert [moves sought, looks sought, reveals sought, discardsThese sought, Effect.Tap (Tap.plain sought)])
      [False, False, True, True, True]
    -- Extract Brain's "chooses X cards from their hand", the one choice a look
    -- allows: its other questions are random.
    Spec.assertEqWith
      s
      "a look allows a card chosen from hand and no other chosen arm"
      (inert (fmap looks [inHand, inGraveyard, fromAmong, anyNumber, onePermanent]))
      [False, True, True, True, True]
    -- CR 701.28a's convert, classified with Transform because it IS Transform
    -- (Parun.Engine.Resolve.Common.turnPermanentsOver).
    Spec.assertEqWith
      s
      "a convert answers exactly as a transform does"
      (inert (fmap Effect.Convert [inGraveyard, inHand, fromAmong, atRandom, anyNumber]))
      [True, True, True, True, False]
    -- The other direction on the same opcode: a ref that is a READ rather than a
    -- CR 608.2d question is fine anywhere, so the lint is about the arm and not
    -- about Transform.
    Spec.assertBool
      s
      (Foldable.null (inertChoosers (Effect.Transform (Transform.plain (ObjectRef.InSlot group)))))
      "a ref that reads rather than asks is accepted under the same opcode"
    Spec.assertBool
      s
      (Foldable.all (Foldable.null . inertChoosers) (CardSpec.cardAuthoredEffects (S.combinedFace exhume)))
      "the real card's chosen graveyard card is accepted"
  -- effectObjectRefs and effectFilters are twins, and nothing but this compares
  -- them, so an opcode added to effectFilters and forgotten in the other would
  -- leave the lint above silently blind to it.
  --
  -- SETS, not lists: effectFilters recurses into a nested effect list of its
  -- own while effectObjectRefs leaves that to cardResolutionEffects' closure,
  -- so the two differ in how often they reach a nested ref and never in WHICH.
  --
  -- `frame SourceHostFramed` on the asking side, exactly as effectFilters
  -- applies it: inside an Effect that tag means "an ObjectRef's filter". That
  -- excludes the CR 122.1b counter kind a library depth may name from BOTH
  -- sides, since `frame` fills in only the Unframed and keywordFilters tags it
  -- KeywordFramed (#2740).
  Spec.it s "every ObjectRef position the Filter traversal reaches is one the asking traversal reaches" $ do
    let viaRefs card = Set.fromList $ do
          (_, ref) <- Foldable.concatMap effectObjectRefs (CardSpec.cardResolutionEffects card)
          ( do
              (CardSpec.SourceHostFramed, g) <- CardSpec.frame CardSpec.SourceHostFramed (CardSpec.objectRefFilters ref)
              pure g
            )
        offenders = fmap fst (filter (Foldable.any (\card -> viaFilters card /= viaRefs card) . snd) pool)
    Spec.assertEqWith s "the two ObjectRef traversals agree" (fmap (S.nameOf . Printing.card) offenders) []
    -- The subtraction is PER EFFECT, and only this proves it: the sweep above
    -- is green either way. Both sides are sets of filter VALUES, so a card-wide
    -- subtraction cancels a filter wherever ANY minted face carries an equal
    -- one (#3279). Here the creating effect's token and a SECOND effect's
    -- ObjectRef carry the same predicate: the token's copy is cancelled and the
    -- ObjectRef's survives.
    let victim = Filter.Type.HasCardType CardType.Creature
        reading = Effect.Transform (Transform.plain (ObjectRef.EachMatching victim))
        oneEffectSpell effects =
          Mint.oneMode (Seq.fromList effects)
        token =
          CardSpec.oneFaced
            (CardSpec.vanillaFace "Nightmare" (CardSpec.spellLine CardType.Creature Set.empty []))
              { Face.spell = oneEffectSpell [reading]
              }
        creating = Effect.Create (Create.MkCreate (Quantity.Type.Literal 1) token EntryRiders.defaultValue Nothing (PlayerRef.Relative PlayerRelation.You) False False Nothing Nothing False [] False False)
        collided = (CardSpec.vanillaFace "Collided" CardSpec.instantLine) {Face.spell = oneEffectSpell [creating, reading]}
    Spec.assertBool s (Set.member victim (mintedOwn creating)) "the minted face does carry the predicate"
    Spec.assertBool s (Set.member victim (viaFilters collided)) "a minted face cancels its own effect's position and not another effect's"
  -- CR 406.3's rider is a rule about the EXILE ZONE, so on any other destination
  -- it is inert card data, and on a Create it is inert outright -- a token is
  -- created onto the battlefield, and CR 111.7 makes one anywhere else cease to
  -- exist, so no Create ever reaches exile. Event.changeZoneWithCause
  -- gates on the destination, so this lints an authoring mistake rather than
  -- guarding the engine.
  Spec.it s "no effect exiles face down anywhere but exile" $ do
    let offends effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ zone riders _ _ _ _ _) -> EntryRiders.exiledFaceDown riders && zone /= Zone.Exile
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> EntryRiders.exiledFaceDown riders
          _ -> False
        hides effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ _ _ _) -> EntryRiders.exiledFaceDown riders
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep: with no face-down exile in the pool at all
    -- this would pass whatever a card said. Ignorant Bliss is the card that
    -- prints one.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any hides . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card exiling face down"
    Spec.assertEqWith s "only exile keeps a card face down (CR 406.3)" (fmap (S.nameOf . Printing.card) offenders) []
  -- Parun.Types.ChosenCardFromAmong's total is proved only beside an "up to"
  -- count a player picks: a random pick never reads it, an exact count's early
  -- picks could strand it, and under a pile split no card proves it. Its onePer
  -- and differentIn are read the same way, as are
  -- Parun.Types.ChosenCardInGraveyard's total and differentIn and
  -- Parun.Types.ChosenCardInHand's onePer. Printed cards keep each half from
  -- being vacuous.
  Spec.it s "no chosen card states a total its pick cannot read" $ do
    let capped ref = case ref of
          ObjectRef.ChosenCardFromAmong chosen -> Maybe.isJust (ChosenCardFromAmong.total chosen)
          _ -> False
        cappedInGraveyard ref = case ref of
          ObjectRef.ChosenCardInGraveyard chosen -> Maybe.isJust (ChosenCardInGraveyard.total chosen)
          _ -> False
        apartInGraveyard ref = case ref of
          ObjectRef.ChosenCardInGraveyard chosen -> not (Set.null (ChosenCardInGraveyard.differentIn chosen))
          _ -> False
        bounded per ref = case ref of
          ObjectRef.ChosenCardFromAmong chosen -> fmap per (ChosenCardFromAmong.onePer chosen) == Just True
          _ -> False
        boundedInHand ref = case ref of
          ObjectRef.ChosenCardInHand chosen -> Maybe.isJust (ChosenCardInHand.onePer chosen)
          _ -> False
        byColor per = case per of
          OnePer.ColorAmong _ -> True
          OnePer.CardType _ -> False
          OnePer.Owner -> False
        keptApart ref = case ref of
          ObjectRef.ChosenCardFromAmong chosen -> not (Set.null (ChosenCardFromAmong.differentIn chosen))
          _ -> False
        offends ref = case ref of
          ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong _ _ count total onePer differentIn _ pileChooser _ selection _)
            | Maybe.isJust total || Maybe.isJust onePer || not (Set.null differentIn) ->
                case count of
                  HowMany.UpTo _ -> Maybe.isJust pileChooser || selection /= CardSelection.ByChoice
                  HowMany.Exactly _ -> True
          ObjectRef.ChosenCardInGraveyard chosen
            | Maybe.isJust (ChosenCardInGraveyard.total chosen) || not (Set.null (ChosenCardInGraveyard.differentIn chosen)) -> case ChosenCardInGraveyard.count chosen of
                HowMany.UpTo _ -> False
                HowMany.Exactly _ -> True
          ObjectRef.ChosenCardInHand chosen
            | Maybe.isJust (ChosenCardInHand.onePer chosen) -> case ChosenCardInHand.count chosen of
                HowMany.UpTo _ -> False
                HowMany.Exactly _ -> True
          ObjectRef.ChosenPermanents chosen -> misreads chosen
          _ -> False
        -- Parun.Types.ChosenPermanents' total and differentIn, read the same
        -- way, and by a pick ByChoice only; Destined Confrontation and Running
        -- Is Useless keep this half from being vacuous.
        --
        -- Unprinted: beside an exact count, Game.pickCounted's picks reach the
        -- count only under a bound no early pick can strand -- one axis giving
        -- each permanent one value. Anything else would need a search for picks
        -- that can be completed. Celestial Judgment is the exact count, and
        -- doctored below is the rejecting side.
        misreads chosen =
          (Maybe.isJust (ChosenPermanents.total chosen) || not (Set.null (ChosenPermanents.differentIn chosen)))
            && ( ChosenPermanents.selection chosen /= CardSelection.ByChoice || case ChosenPermanents.count chosen of
                   HowMany.UpTo _ -> False
                   HowMany.Exactly _ -> Maybe.isJust (ChosenPermanents.total chosen) || not (Foldable.all oneValued (ChosenPermanents.differentIn chosen) && Set.size (ChosenPermanents.differentIn chosen) == 1)
               )
        oneValued axis = case axis of
          DifferentIn.Names -> False
          DifferentIn.Powers -> True
          DifferentIn.ManaValues -> True
          DifferentIn.Toughnesses -> True
          DifferentIn.CardTypes -> False
          DifferentIn.CreatureTypes -> False
          DifferentIn.Controllers -> True
        exact chosen = case ChosenPermanents.count chosen of
          HowMany.UpTo _ -> False
          HowMany.Exactly _ -> True
        apartPermanents chosen = not (Set.null (ChosenPermanents.differentIn chosen))
        choosing effect = case effect of
          Effect.ChoosePermanents choice -> Just (ChoosePermanents.permanents choice)
          _ -> Nothing
        -- Each printing's references and choices, bound once for the guards
        -- below to share.
        gathered = fmap (fmap (\faces -> let effects = Foldable.concatMap CardSpec.surveyedAuthoredEffects faces in (Foldable.concatMap (fmap snd . effectObjectRefs) effects, Maybe.mapMaybe choosing effects))) pool
        refs = Foldable.concatMap (fst . snd) gathered
        choices = Foldable.concatMap (snd . snd) gathered
        offenders = fmap fst (filter (\(_, (rs, cs)) -> Foldable.any offends rs || Foldable.any misreads cs) gathered)
    Spec.assertBool s (Foldable.any (Maybe.isJust . ChosenPermanents.total) choices) "the pool has a card capping a choice of permanents' total"
    Spec.assertBool s (Foldable.any capped refs) "the pool has a card capping a choice's total"
    Spec.assertBool s (Foldable.any cappedInGraveyard refs) "the pool has a card capping a graveyard choice's total"
    Spec.assertBool s (Foldable.any apartInGraveyard refs) "the pool has a card keeping a graveyard choice's picks apart"
    Spec.assertBool s (Foldable.any (bounded byColor) refs) "the pool has a card bounding a choice by color"
    Spec.assertBool s (Foldable.any (bounded (not . byColor)) refs) "the pool has a card bounding a choice by card type"
    Spec.assertBool s (Foldable.any boundedInHand refs) "the pool has a card bounding a choice from hand"
    Spec.assertBool s (Foldable.any keptApart refs) "the pool has a card keeping a choice's picks apart"
    Spec.assertBool s (Foldable.any apartPermanents choices) "the pool has a card keeping a choice of permanents' picks apart"
    Spec.assertEqWith s "a total beside a count that cannot read it" (fmap (S.nameOf . Printing.card) offenders) []
    judgment <- Printing.card <$> S.printingOf s registry "Celestial Judgment"
    let picks = filter exact (Maybe.mapMaybe choosing (Foldable.concatMap CardSpec.cardAuthoredEffects (Card.Type.faces judgment)))
        doctored =
          [ id,
            \chosen -> chosen {ChosenPermanents.differentIn = Set.singleton DifferentIn.CardTypes},
            \chosen -> chosen {ChosenPermanents.differentIn = Set.fromList [DifferentIn.Powers, DifferentIn.Toughnesses]},
            \chosen -> chosen {ChosenPermanents.selection = CardSelection.AtRandom},
            \chosen -> chosen {ChosenPermanents.total = Just (TotalCap.MkTotalCap (Quantity.Type.Literal 1) (Quantity.Type.Literal 1))}
          ]
    Spec.assertEqWith
      s
      "Celestial Judgment's exact pick is refused exactly when doctored with an axis or bound that could strand it, or a random pick"
      (fmap (\doctor -> fmap (misreads . doctor) picks) doctored)
      [[False], [True], [True], [True], [True]]
  -- Unprinted: Parun.Engine.Resolve.Common.chosenPermanents' random pick asks
  -- no seat and draws an "up to" count's whole ceiling, so a chooser other than
  -- the resolving controller, or an up-to count, beside it is card data the
  -- draw misreads. Karona, False God Avatar keeps the sweep from being vacuous
  -- and, doctored, is the rejecting side.
  Spec.it s "no random permanent pick names a chooser or an up-to count" $ do
    let random chosen = ChosenPermanents.selection chosen == CardSelection.AtRandom
        offends chosen =
          random chosen
            && ( ChosenPermanents.chooser chosen /= PlayerRef.Relative PlayerRelation.You
                   || case ChosenPermanents.count chosen of
                     HowMany.UpTo _ -> True
                     HowMany.Exactly _ -> False
               )
        fromRef ref = case ref of
          ObjectRef.ChosenPermanents chosen -> Just chosen
          _ -> Nothing
        fromEffect effect = case effect of
          Effect.ChoosePermanents choice -> Just (ChoosePermanents.permanents choice)
          _ -> Nothing
        choices face = Foldable.concatMap (Maybe.mapMaybe (fromRef . snd) . effectObjectRefs) (CardSpec.cardAuthoredEffects face) <> Maybe.mapMaybe fromEffect (CardSpec.cardAuthoredEffects face)
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . choices) . snd) pool)
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any random . choices) . snd) pool) "the pool has a card choosing a permanent at random"
    Spec.assertEqWith s "a random permanent pick beside a chooser or an up-to count" (fmap (S.nameOf . Printing.card) offenders) []
    karona <- Printing.card <$> S.printingOf s registry "Karona, False God Avatar"
    let picks = Foldable.concatMap choices (Card.Type.faces karona)
        doctored =
          [ id,
            \chosen -> chosen {ChosenPermanents.chooser = PlayerRef.Relative PlayerRelation.Opponent},
            \chosen -> chosen {ChosenPermanents.count = HowMany.UpTo (Just (Quantity.Type.Literal 1))}
          ]
    Spec.assertEqWith
      s
      "Karona's random picks are refused exactly when doctored with a chooser or an up-to count"
      (fmap (\doctor -> fmap (offends . doctor) picks) doctored)
      [[False, False], [True, True], [True, True]]
  -- Parun.Types.Repeat's otherChooser is read only when a gate fails, so without
  -- a gate it is inert card data, and a pay gate's payer answers in its place.
  -- Game of Chaos keeps the sweep from being vacuous.
  Spec.it s "no Repeat names another chooser without a gate or beside a pay gate" $ do
    let names effect = case effect of
          Effect.Repeat loop -> Maybe.isJust (Repeat.otherChooser loop)
          _ -> False
        offends effect = case effect of
          Effect.Repeat loop -> Maybe.isJust (Repeat.otherChooser loop) && (Maybe.isNothing (Repeat.gate loop) || Maybe.isJust (Repeat.payGate loop))
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any names . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a Repeat naming another chooser"
    Spec.assertEqWith s "otherChooser is read only when the gate fails" (fmap (S.nameOf . Printing.card) offenders) []
    chaos <- repeatsOf <$> S.printingOf s registry "Game of Chaos"
    gates <- payGatesOf <$> S.printingOf s registry "Shrouded Lore"
    Spec.assertEqWith
      s
      "Game of Chaos's Repeat is refused exactly when doctored with Shrouded Lore's pay gate"
      (fmap (\doctor -> fmap (offends . Effect.Repeat . doctor) chaos) [id, \loop -> loop {Repeat.payGate = Maybe.listToMaybe gates}])
      [[False], [True]]
  -- A counted Repeat asks nobody, so a gate, another chooser or a pay gate
  -- beside its count is inert card data. Another Round keeps the sweep from
  -- being vacuous.
  Spec.it s "no counted Repeat carries a gate, another chooser or a pay gate" $ do
    let counted effect = case effect of
          Effect.Repeat loop -> Maybe.isJust (Resolve.moreTimes (Repeat.again loop))
          _ -> False
        offends effect = case effect of
          Effect.Repeat loop -> counted effect && (Maybe.isJust (Repeat.gate loop) || Maybe.isJust (Repeat.otherChooser loop) || Maybe.isJust (Repeat.payGate loop))
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any counted . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a counted Repeat"
    Spec.assertEqWith s "a counted Repeat asks nobody" (fmap (S.nameOf . Printing.card) offenders) []
    another <- repeatsOf <$> S.printingOf s registry "Another Round"
    gates <- payGatesOf <$> S.printingOf s registry "Shrouded Lore"
    Spec.assertEqWith
      s
      "Another Round's Repeat is refused exactly when doctored with Shrouded Lore's pay gate"
      (fmap (\doctor -> fmap (offends . Effect.Repeat . doctor) another) [id, \loop -> loop {Repeat.payGate = Maybe.listToMaybe gates}])
      [[False], [True]]
  -- CR 608.2h / 107.3i: one X read by two instructions is worked out once, by a
  -- BindAmount ahead of both, since the first may change what the second would
  -- count (the scenarios titled "CR 608.2h: ... X is one number"). An "if you
  -- do" clause is read with the clause it names (Bebop, Skull & Crossbones).
  -- Champion of Dusk, Savanti Romero and Bebop, each number counted by each
  -- instruction again, are the rejecting side.
  Spec.it s "no sentence counts one number of the board for two of its instructions" $ do
    let named clause = case Clause.ifTaken clause of
          Just (IfTaken.AnyTaken indices) -> Foldable.toList indices
          _ -> []
        together clauses clause = Foldable.concatMap (Foldable.toList . Clause.effects) (Maybe.mapMaybe (\index -> Seq.lookup (Natural.toIntSaturating (ClauseIndex.unwrap index)) clauses) (named clause) <> [clause])
        effectsOf face = Foldable.concatMap (\mode -> fmap (together (Mode.clauses mode)) (Foldable.toList (Mode.clauses mode))) (Foldable.concatMap (Foldable.toList . Modal.modes) (CardSpec.faceModals face))
        offends sentences = not (Foldable.all (Foldable.null . SharedAmount.recounted) sentences)
        offenders = fmap fst (filter (Foldable.any (offends . effectsOf) . snd) pool)
        counting :: (Eq card, Eq ability) => [[Effect.Effect card ability]] -> [[Effect.Effect card ability]]
        counting = fmap (\effects -> maybe effects snd (SharedAmount.unbind effects))
        countingSlot :: [[Effect.Effect card ability]] -> [[Effect.Effect card ability]]
        countingSlot = fmap (fmap (SharedAmount.replacing (Quantity.Type.InSlot (SlotName.MkSlotName (Text.pack "counters"))) Quantity.Type.ObjectCountersOfAnyKind))
    Spec.assertEqWith s "a number two instructions read is bound once" (fmap (S.nameOf . Printing.card) offenders) []
    Foldable.for_ [("Champion of Dusk", counting), ("Savanti Romero, Time's Exile", counting), ("Bebop, Skull & Crossbones", countingSlot)] $ \(name, doctor) -> do
      sentences <- fmap (effectsOf . S.combinedFace) (S.printingOf s registry name)
      Spec.assertEqWith s (name <> " is refused exactly when each instruction counts") (fmap offends [sentences, doctor sentences]) [False, True]
  -- Unprinted: a pay-gated ForEachNumber whose gate reads the loop's number.
  -- Parun.Engine.Resolve.Effect.numberOffers binds no number while it offers,
  -- so such a gate would read none. Delaying Shield keeps the sweep from being
  -- vacuous and, doctored, is the rejecting side.
  Spec.it s "no pay-gated ForEachNumber's gate reads its number" $ do
    let gated effect = case effect of
          Effect.ForEachNumber loop -> Maybe.isJust (ForEachNumber.payGate loop)
          _ -> False
        offends effect = case effect of
          Effect.ForEachNumber loop -> Foldable.any (Map.member (ForEachNumber.slot loop) . Resolve.payGateSlots) (ForEachNumber.payGate loop)
          _ -> False
        numberLoopsOf printing =
          let loopOf effect = case effect of
                Effect.ForEachNumber loop -> Just loop
                _ -> Nothing
           in Foldable.concatMap (Maybe.mapMaybe loopOf . CardSpec.cardAuthoredEffects) (Card.Type.faces (Printing.card printing))
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any gated . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a pay-gated ForEachNumber"
    Spec.assertEqWith s "no pay-gated ForEachNumber's gate reads its number" (fmap (S.nameOf . Printing.card) offenders) []
    shield <- numberLoopsOf <$> S.printingOf s registry "Delaying Shield"
    let perNumber loop = loop {ForEachNumber.payGate = fmap (\gate -> gate {PayGate.perEach = Just (Quantity.Type.InSlot (ForEachNumber.slot loop))}) (ForEachNumber.payGate loop)}
    Spec.assertEqWith
      s
      "Delaying Shield's ForEachNumber is refused exactly when doctored with a cost per its number"
      (fmap (\doctor -> fmap (offends . Effect.ForEachNumber . doctor) shield) [id, perNumber])
      [[False], [True]]
  -- Unprinted: a pay-gated ForEach whose gate reads what an earlier loop or
  -- vote bound for its member (Parun.Engine.Resolve.Effect.loopOffers puts no
  -- such amount in scope). Cleansing keeps the sweep from being vacuous and,
  -- doctored, is the rejecting side. An enclosing loop's bindings are refused
  -- too, though Parun.Engine.Resolve.Arms.Zones.forEach puts them in scope: no
  -- card needs one.
  Spec.it s "no pay-gated ForEach's gate reads an earlier loop's or vote's per-member amount" $ do
    let loopsOf = Maybe.mapMaybe (\effect -> case effect of Effect.ForEach loop -> Just loop; _ -> Nothing)
        -- The vote arms keeping a tally per member (Binding.perMember):
        -- Parun.Engine.Resolve.Arms.Zones.vote's objects and words, not its players.
        tallied effect = case effect of
          Effect.Vote vote -> case Vote.choices vote of
            VoteChoices.Objects objects -> Set.singleton (VoteObjects.slot objects) <> foldMap Set.singleton (VoteObjects.others objects)
            VoteChoices.Words voteWords -> Set.fromList (NonEmpty.toList voteWords)
            VoteChoices.Players _ -> Set.empty
          _ -> Set.empty
        perMember effects = foldMap (foldMap Resolve.boundSlots . Children.loopBodies) (loopsOf effects) <> foldMap tallied effects
        -- The gate's own member is in scope (Tariff's nested loop binds it,
        -- and its enclosing loop's body is that nested loop).
        offendsIn effects = Foldable.any (\loop -> Foldable.any (\gate -> not (Set.disjoint (Map.keysSet (Map.delete (ForEach.slot loop) (Resolve.payGateSlots gate))) (perMember effects))) (ForEach.payGate loop)) (loopsOf effects)
        gated = Foldable.any (Maybe.isJust . ForEach.payGate) . loopsOf
        offenders = fmap fst (filter (Foldable.any (offendsIn . CardSpec.surveyedResolutionEffects) . snd) pool)
    Spec.assertBool s (Foldable.any (Foldable.any (gated . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a pay-gated ForEach"
    Spec.assertEqWith s "no pay-gated ForEach's gate reads an earlier loop's or vote's per-member amount" (fmap (S.nameOf . Printing.card) offenders) []
    cleansing <- loopsOf . Foldable.concatMap CardSpec.cardAuthoredEffects . Card.Type.faces . Printing.card <$> S.printingOf s registry "Cleansing"
    let paid = SlotName.MkSlotName (Text.pack "paid")
        payingFirst loop =
          [ Effect.ForEach loop {ForEach.payGate = Nothing, ForEach.body = Seq.singleton (Effect.PayAny (PayAny.MkPayAny (PaidResource.Mana (ManaCost.MkManaCost [ManaSymbol.Generic 1])) paid False (PlayerRef.Relative PlayerRelation.You) Nothing))},
            Effect.ForEach loop {ForEach.payGate = fmap (\gate -> gate {PayGate.perEach = Just (Quantity.Type.InSlot paid)}) (ForEach.payGate loop)}
          ]
    Spec.assertEqWith
      s
      "Cleansing's ForEach is refused exactly when doctored to read an amount an earlier loop paid"
      (fmap (\doctor -> fmap (offendsIn . doctor) cleansing) [pure . Effect.ForEach, payingFirst])
      [[False], [True]]
    elrond <- Foldable.concatMap CardSpec.cardAuthoredEffects . Card.Type.faces . Printing.card <$> S.printingOf s registry "Elrond of the White Council"
    let votes = filter (\effect -> case effect of Effect.Vote _ -> True; _ -> False) elrond
        votingFirst word loop = votes <> [Effect.ForEach loop {ForEach.payGate = fmap (\gate -> gate {PayGate.perEach = Just (Quantity.Type.InSlot word)}) (ForEach.payGate loop)}]
        voteWords = foldMap tallied votes
    Spec.assertBool s (not (Set.null voteWords)) "Elrond of the White Council votes on words"
    Spec.assertEqWith
      s
      "Cleansing's ForEach is refused exactly when doctored to read a word Elrond of the White Council's vote tallied"
      (fmap (\doctor -> fmap (offendsIn . doctor) cleansing) (pure . Effect.ForEach : fmap votingFirst (Set.toList voteWords)))
      ([False] : fmap (const [True]) (Set.toList voteWords))
  -- Unprinted: a pay-gated Repeat whose chooser is not its payer.
  -- Parun.Engine.Resolve.Arms.Zones.repeatArm lets the gate's payer answer, the
  -- chooser deciding only whether anybody is asked, so a different chooser
  -- would be overruled silently. Shrouded Lore keeps the sweep from being
  -- vacuous and, doctored, is the rejecting side.
  Spec.it s "no pay-gated Repeat asks a chooser other than its payer" $ do
    let gated effect = case effect of
          Effect.Repeat loop -> Maybe.isJust (Repeat.payGate loop)
          _ -> False
        offends effect = case effect of
          Effect.Repeat (Repeat.MkRepeat {Repeat.again = Again.AskPlayer chooser, Repeat.payGate = Just gate}) -> chooser /= PayGate.payer gate
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any gated . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a pay-gated Repeat"
    Spec.assertEqWith s "a pay-gated Repeat's payer is its chooser" (fmap (S.nameOf . Printing.card) offenders) []
    lore <- repeatsOf <$> S.printingOf s registry "Shrouded Lore"
    let opponentPays loop = loop {Repeat.payGate = fmap (\gate -> gate {PayGate.payer = PlayerRef.Relative PlayerRelation.Opponent}) (Repeat.payGate loop)}
    Spec.assertEqWith
      s
      "Shrouded Lore's Repeat is refused exactly when doctored with an opponent paying"
      (fmap (\doctor -> fmap (offends . Effect.Repeat . doctor) lore) [id, opponentPays])
      [[False], [True]]
  -- CR 121.2b: whether a "may" can be taken is asked before its clause runs
  -- (Resolve.exercises), so a draw whose amount that clause binds can't be
  -- judged against a draw limit: an earlier clause binds it (Horrid
  -- Shadowspinner).
  Spec.it s "CR 121.2b no card binds an optional draw's amount in the draw's own clause" $ do
    let offendsIn clause =
          Clause.optionality clause /= Optionality.Mandatory
            && Foldable.or (zipWith drawsBound (List.scanl (\defined effect -> Set.union defined (Resolve.boundSlots effect)) Set.empty (Foldable.toList (Clause.effects clause))) (Foldable.toList (Clause.effects clause)))
        drawsBound defined effect = case effect of
          Effect.Draw draw -> Foldable.any (\slot -> Set.member slot defined) (Map.keys (Resolve.quantitySlots (Draw.quantity draw)))
          _ -> False
        offends face = Foldable.any (Foldable.any (Foldable.any offendsIn . Mode.clauses) . Modal.modes) (CardSpec.faceModals face)
        offenders = filter (CardSpec.anyFace offends . Printing.card . fst) pool
    Spec.assertEqWith s "every optional draw's amount is known when it is offered" (fmap (S.nameOf . Printing.card . fst) offenders) []
    shadowspinner <- S.combinedFace <$> S.printingOf s registry "Horrid Shadowspinner"
    let fused clauses = case Foldable.toList clauses of
          bind : draw : rest -> Seq.fromList (draw {Clause.effects = Clause.effects bind <> Clause.effects draw} : rest)
          _ -> clauses
        fuse ability = ability {TriggeredAbility.modal = (TriggeredAbility.modal ability) {Modal.modes = fmap (\mode -> mode {Mode.clauses = fused (Mode.clauses mode)}) (Modal.modes (TriggeredAbility.modal ability))}}
        doctored = shadowspinner {Face.triggeredAbilities = fmap fuse (Face.triggeredAbilities shadowspinner)}
    Spec.assertEqWith s "Horrid Shadowspinner is refused exactly when its two clauses are one" (fmap offends [shadowspinner, doctored]) [False, True]
  -- CR 603.12a: a "when you do" after a creation triggers once for each time
  -- the tokens it names were made, so one armed bare, next after the creation,
  -- triggers once whatever a replacement made of it (Ajani, Nacatl Avenger's
  -- 2024-06-07 ruling). A card loops the arm over its tokens instead. A clause
  -- with a choice or a cost of its own hangs its arm on that (Lithobraking).
  Spec.it s "CR 603.12a no card arms a when-you-do bare after a creation" $ do
    let creates effect = case effect of
          Effect.Create {} -> True
          Effect.CreateCopy {} -> True
          _ -> False
        bare face effect = case effect of
          Effect.ArmDelayedTrigger arm -> fmap TriggeredAbility.condition (Map.lookup (ArmDelayedTrigger.name arm) (Face.delayedAbilities face)) == Just TriggerCondition.Reflexive
          _ -> False
        -- Each instruction, and whether it goes straight on from the one before.
        goingOn clause =
          let first = Clause.optionality clause == Optionality.Mandatory && Maybe.isNothing (Clause.payGate clause)
           in zip (first : List.repeat True) (Foldable.toList (Clause.effects clause))
        offendsIn face clauses =
          let run = Foldable.concatMap goingOn clauses
           in Foldable.or (zipWith (\(_, before) (on, after) -> on && creates before && bare face after) run (drop 1 run))
        offends face = Foldable.any (Foldable.any (offendsIn face . Foldable.toList . Mode.clauses) . Modal.modes) (CardSpec.faceModals face)
        offenders = filter (CardSpec.anyFace offends . Printing.card . fst) pool
    Spec.assertEqWith s "every when-you-do after a creation counts its tokens" (fmap (S.nameOf . Printing.card . fst) offenders) []
    trick <- S.combinedFace <$> S.printingOf s registry "Faebloom Trick"
    let unlooped effect = case effect of
          Effect.ForEachNumber loop -> ForEachNumber.body loop
          _ -> Seq.singleton effect
        overClause clause = clause {Clause.effects = Foldable.foldMap unlooped (Clause.effects clause)}
        doctored = trick {Face.spell = (Face.spell trick) {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap overClause (Mode.clauses mode)}) (Modal.modes (Face.spell trick))}}
    Spec.assertEqWith s "Faebloom Trick is refused exactly when its arm leaves the loop" (fmap offends [trick, doctored]) [False, True]
  -- CR 509.4's rider is a rule about entering the BATTLEFIELD, so on any other
  -- destination it is inert card data. A Create names no destination, so only a
  -- MoveToZone can offend.
  Spec.it s "no effect enters blocking anywhere but the battlefield" $ do
    let offends effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ zone riders _ _ _ _ _) -> Maybe.isJust (EntryRiders.blocking riders) && zone /= Zone.Battlefield
          _ -> False
        creates effect = case effect of
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> Maybe.isJust (EntryRiders.blocking riders)
          _ -> False
        moves effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ _ _ _) -> Maybe.isJust (EntryRiders.blocking riders)
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep, one per road, since a lint asserting an
    -- empty offenders list proves nothing on its own: Flash Foliage creates a
    -- token that's blocking, and Aetherplasm moves a CARD out of a hand onto the
    -- battlefield blocking.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any creates . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card creating a token that's blocking"
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any moves . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card moving a card onto the battlefield blocking"
    Spec.assertEqWith s "only the battlefield can be entered blocking (CR 509.4)" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 303.4i's rider names what the entering permanent arrives attached to,
  -- and each opcode reads its own arms: Create reads EntryHost.Specified;
  -- MoveToZone narrows CR 303.4f's choice by EntryHost.Chosen's filter or to
  -- the hosts EntryHost.Specified names; CreateCopy reads EntryHost.Specified,
  -- and EntryHost.Chosen only to draw a reference original's host at random.
  -- Anything else would say something nothing performs.
  --
  -- CreateCopy's other fields are the "no CreateCopy carries an entry rider but
  -- ..." lint below.
  Spec.it s "each attachment rider is on the opcode that reads it" $ do
    ps <- S.allPrintings s corpus
    let specified riders = case EntryRiders.attachedTo riders of
          Just (EntryHost.Specified {}) -> True
          _ -> False
        chosenAmong riders = case EntryRiders.attachedTo riders of
          Just (EntryHost.Chosen {}) -> True
          _ -> False
        offends effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ zone riders _ _ _ _ _) -> (specified riders || chosenAmong riders) && zone /= Zone.Battlefield
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> chosenAmong riders
          Effect.CreateCopy (CreateCopy.MkCreateCopy _ original riders _ _ _ _ _ _) -> case (EntryRiders.attachedTo riders, original) of
            (Nothing, _) -> False
            (Just (EntryHost.Specified {}), _) -> False
            (_, CopyOriginal.OfObject _) -> True
            (_, CopyOriginal.AtRandom {}) -> True
            (_, CopyOriginal.Choosing _) -> True
            (Just (EntryHost.Chosen CardSelection.AtRandom Nothing _), _) -> False
            (Just _, _) -> True
          _ -> False
        copies effect = case effect of
          Effect.CreateCopy (CreateCopy.MkCreateCopy _ _ riders _ _ _ _ _ _) -> chosenAmong riders
          _ -> False
        copiesOnto effect = case effect of
          Effect.CreateCopy (CreateCopy.MkCreateCopy _ _ riders _ _ _ _ _ _) -> specified riders
          _ -> False
        creates effect = case effect of
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> specified riders
          _ -> False
        moves effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ _ _ _) -> chosenAmong riders
          _ -> False
        -- A Specified move is written only where what moves enters as an
        -- Aura, Equipment or Fortification: an Aura card moving itself, or the
        -- cards named below. Anything else enters unattached (CR 303.4h).
        -- The face judged is the one it enters as, its back face when
        -- transformed (CR 712.11a): Vengeful Strangler's creature front
        -- returns as Strangling Grasp, and Radiant Grace as Radiant
        -- Restraints, which enchants a player.
        selfAuraMove card face effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone ref _ riders _ _ _ _ _)
            | specified riders ->
                let entering = if EntryRiders.transformed riders then Maybe.fromMaybe face (Card.backFace card) else face
                 in not
                      (Foldable.elem ref [ObjectRef.InSlot Binding.became, ObjectRef.InSlot Binding.triggerSource] && Foldable.elem (Subtype.Type.Listed ListedSubtype.Aura) (TypeLine.subtypes (Face.typeLine entering)))
                      && Foldable.notElem ref (fmap ObjectRef.InSlot (auraLoopSlots face <> auraMoveSlots face <> attachableTargetSlots face))
                      && not (attachableCards ref)
          _ -> False
        -- Or for a target slot only an Aura, Equipment or Fortification can
        -- fill: Forum Filibuster's "target Aura or Equipment card".
        attachableTargetSlots face = do
          modal <- CardSpec.faceModals face
          mode <- Foldable.toList (Modal.modes modal)
          (name, slot) <- Map.toList (Mode.targetSlots mode)
          Monad.guard (maybe False (requires attachables) (TargetSlot.filter slot))
          pure name
        -- Or for cards picked out of a group or a hand by such a subtype:
        -- Rohirrim Chargers' revealed Equipment card, Evershrike's Aura card.
        attachableCards ref = case ref of
          ObjectRef.EachCardFromAmong among -> requires attachables (EachCardFromAmong.filter among)
          ObjectRef.ChosenCardInHand chosen -> requires attachables (ChosenCardInHand.filter chosen)
          _ -> False
        attachables = [Subtype.Type.Listed ListedSubtype.Aura, Subtype.Type.Listed ListedSubtype.Equipment, Subtype.Type.Listed ListedSubtype.Fortification]
        -- Or for a loop member drawn only from Auras that were attached to a
        -- host: Cass, Hand of Vengeance's "Aura cards that were attached to
        -- it".
        auraLoopSlots face = do
          Effect.ForEach loop <- CardSpec.cardResolutionEffects face
          Monad.guard (attachedAuras (ForEach.ref loop))
          pure (ForEach.slot loop)
        -- Or for the cards an earlier move took along with the Auras attached
        -- to its host, the host gone by then: Flickerform's "the other cards
        -- exiled this way". Or for the Aura granting the ability that moves
        -- it: Meandered Towershell.
        auraMoveSlots face = do
          Effect.MoveToZone move <- CardSpec.cardResolutionEffects face
          Monad.guard (attachedAuras (MoveToZone.ref move) || (MoveToZone.ref move == ObjectRef.InSlot Binding.grantingPermanent && Foldable.elem (Subtype.Type.Listed ListedSubtype.Aura) (TypeLine.subtypes (Face.typeLine face))))
          Maybe.maybeToList (MoveToZone.slot move)
        attachedAuras ref = case ref of
          ObjectRef.AttachedToBound bound -> requires [Subtype.Type.Listed ListedSubtype.Aura] (AttachedToBound.filter bound)
          ObjectRef.AllOf refs -> Foldable.any attachedAuras refs
          _ -> False
        -- Does every object the filter admits have one of these subtypes?
        requires subtypes filter_ = case filter_ of
          Filter.Type.HasSubtype subtype -> Foldable.elem subtype subtypes
          Filter.Type.And filters -> Foldable.any (requires subtypes) filters
          Filter.Type.Or filters -> not (Foldable.null filters) && Foldable.all (requires subtypes) filters
          _ -> False
        offendsOn card face = Foldable.any (\effect -> offends effect || selfAuraMove card face effect) (CardSpec.cardResolutionEffects face)
        offenders = filter ((\card -> CardSpec.anyFace (offendsOn card) card) . Printing.card) ps
    -- Guards against a vacuous sweep, one per arm: Preston Garvey, Minuteman
    -- creates a token attached to a target, Nomad Mythmaker moves an Aura card
    -- attached to a creature its controller controls, Necrotic Plague and
    -- Eagle's Rescue return themselves attached to a target, Peacekeeper
    -- Avatar copies Arrest onto a random host, and Arna Kennerüd, Skycaptain
    -- copies attachments onto the attacking creature.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any creates . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card creating a token attached to something"
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any copies . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card creating a copy token attached to a host it describes"
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any copiesOnto . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card creating a copy token attached to a host a slot names"
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any moves . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card moving an Aura attached to a host it describes"
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any (\effect -> case effect of Effect.MoveToZone m -> specified (MoveToZone.riders m); _ -> False) . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card moving an Aura attached to a host a slot names"
    Spec.assertEqWith s "each attachment rider is on the opcode that reads it (CR 303.4f, 303.4i)" (fmap (S.nameOf . Printing.card) offenders) []
    -- The rejecting side, Vengeful Strangler differing in its back face's
    -- Aura subtype alone: a transformed self-move is judged on the face it
    -- enters as, not the creature face whose trigger moves it.
    strangler <- Printing.card <$> S.printingOf s registry "Vengeful Strangler"
    let withBackSubtypes subtypes = case Card.Type.faces strangler of
          front :| back : rest -> strangler {Card.Type.faces = front :| (back {Face.typeLine = (Face.typeLine back) {TypeLine.subtypes = subtypes}} : rest)}
          _ -> strangler
        frontOffends card = offendsOn card (NonEmpty.head (Card.Type.faces card))
    Spec.assertEqWith
      s
      "a transformed self-move is refused exactly where its back face is no Aura"
      (fmap (frontOffends . withBackSubtypes) [[Subtype.Type.Listed ListedSubtype.Aura], []])
      [False, True]
    -- The rejecting side for a copy token's host: Peacekeeper Avatar's random
    -- host passes, and the same rider chosen by its creator does not.
    peacekeeper <- Printing.card <$> S.printingOf s registry "Peacekeeper Avatar"
    let peacekeeperCopies = do
          Effect.CreateCopy c <- Foldable.concatMap CardSpec.cardResolutionEffects (Card.Type.faces peacekeeper)
          pure c
        withSelection selection c = case EntryRiders.attachedTo (CreateCopy.riders c) of
          Just (EntryHost.Chosen _ chooser filter_) -> Effect.CreateCopy c {CreateCopy.riders = (CreateCopy.riders c) {EntryRiders.attachedTo = Just (EntryHost.Chosen selection chooser filter_)}}
          _ -> Effect.CreateCopy c
    Spec.assertEqWith
      s
      "a copy token's host is refused unless drawn at random"
      (fmap (\selection -> fmap (offends . withSelection selection) peacekeeperCopies) [CardSelection.AtRandom, CardSelection.ByChoice])
      [[False], [True]]
    -- The rejecting side for a move's companions: Flickerform's return passes
    -- over the slot its exile of the Auras bound, and not over its loop's slot,
    -- which holds the enchanted creature alone.
    flickerform <- Printing.card <$> S.printingOf s registry "Flickerform"
    let flickerFace = NonEmpty.head (Card.Type.faces flickerform)
        flickerReturns = do
          Effect.MoveToZone m <- CardSpec.cardResolutionEffects flickerFace
          Monad.guard (specified (MoveToZone.riders m))
          pure m
        overSlot name m = Effect.MoveToZone m {MoveToZone.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack name))}
    Spec.assertEqWith
      s
      "a companion move is refused unless over the slot that took the Auras"
      (fmap (\name -> fmap (selfAuraMove flickerform flickerFace . overSlot name) flickerReturns) ["exiled", "enchanted"])
      [[False], [True]]
    -- The rejecting side for a targeted move: Forum Filibuster's "target Aura
    -- or Equipment card" passes, and the same slot admitting a creature card
    -- does not.
    filibuster <- Printing.card <$> S.printingOf s registry "Forum Filibuster"
    let filibusterFace = NonEmpty.head (Card.Type.faces filibuster)
        overModal filter_ modal = modal {Modal.modes = fmap (\mode -> mode {Mode.targetSlots = fmap (\slot -> slot {TargetSlot.filter = Just filter_}) (Mode.targetSlots mode)}) (Modal.modes modal)}
        overFilter filter_ = filibusterFace {Face.delayedAbilities = fmap (\ability -> ability {TriggeredAbility.modal = overModal filter_ (TriggeredAbility.modal ability)}) (Face.delayedAbilities filibusterFace)}
        aura = Filter.Type.HasSubtype (Subtype.Type.Listed ListedSubtype.Aura)
    Spec.assertEqWith
      s
      "a targeted move is refused unless only an Aura, Equipment or Fortification can be its target"
      (fmap (offendsOn filibuster . overFilter) [Filter.Type.Or [aura, Filter.Type.HasSubtype (Subtype.Type.Listed ListedSubtype.Equipment)], Filter.Type.Or [aura, Filter.Type.HasCardType CardType.Creature]])
      [False, True]
    -- The rejecting side for a revealed card: Rohirrim Chargers' "that card",
    -- an Equipment card, passes, and the same move over the revealed artifact
    -- cards does not.
    chargers <- Printing.card <$> S.printingOf s registry "Rohirrim Chargers"
    let chargersFace = NonEmpty.head (Card.Type.faces chargers)
        chargersMoves = do
          Effect.MoveToZone m <- CardSpec.cardResolutionEffects chargersFace
          Monad.guard (specified (MoveToZone.riders m))
          ObjectRef.EachCardFromAmong among <- pure (MoveToZone.ref m)
          pure (\filter_ -> Effect.MoveToZone m {MoveToZone.ref = ObjectRef.EachCardFromAmong among {EachCardFromAmong.filter = filter_}})
    Spec.assertEqWith
      s
      "a revealed card's move is refused unless only an Aura, Equipment or Fortification card can be it"
      (fmap (\filter_ -> fmap (\overCards -> selfAuraMove chargers chargersFace (overCards filter_)) chargersMoves) [Filter.Type.HasSubtype (Subtype.Type.Listed ListedSubtype.Equipment), Filter.Type.HasCardType CardType.Artifact])
      [[False], [True]]
  -- The sibling lint for the OTHER face-down rider, one field over and pointed
  -- at the opposite zone: CR 708.3 is a rule about entering the BATTLEFIELD, so
  -- on any other destination it is inert card data. Inert on a Create outright,
  -- for the reason CR 712.11a's transformed rider is -- a token is not a card,
  -- and no rule puts one onto the battlefield face down.
  -- Event.changeZoneEntering gates on the destination, so this lints an
  -- authoring mistake rather than guarding the engine.
  Spec.it s "no effect enters face down anywhere but the battlefield" $ do
    let offends effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ zone riders _ _ _ _ _) -> Maybe.isJust (EntryRiders.faceDown riders) && zone /= Zone.Battlefield
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> Maybe.isJust (EntryRiders.faceDown riders)
          _ -> False
        entersFaceDown effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ _ _ _) -> Maybe.isJust (EntryRiders.faceDown riders)
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep: with no face-down entry in the pool at all
    -- this would pass whatever a card said. Soul Summons and Cloudform manifest
    -- (CR 701.40a) and Yedora, Grave Gardener lists its own characteristics (CR
    -- 708.2a), so the guard holds under either shape of the rider.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any entersFaceDown . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card putting a permanent onto the battlefield face down"
    Spec.assertEqWith s "only the battlefield takes a face-down entry (CR 708.3)" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 110.5b's flipped rider, read on the MoveToZone road alone and only onto
  -- the battlefield (CR 110.5d): Event.createTokens does not read it, and the
  -- move funnel writes it on a battlefield arrival only.
  Spec.it s "only a move onto the battlefield enters flipped" $ do
    let offends effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ zone riders _ _ _ _ _) -> EntryRiders.flipped riders && zone /= Zone.Battlefield
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> EntryRiders.flipped riders
          _ -> False
        flips effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ _ _ _) -> EntryRiders.flipped riders
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep. Homura, Human Ascendant returns flipped.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any flips . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card returning itself flipped"
    Spec.assertEqWith s "only a move onto the battlefield enters flipped (CR 110.5b)" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 707.14's note rides the same record and is read on the MoveToZone road
  -- alone: the noted card is the one being moved, which a token is not.
  Spec.it s "only a move onto the battlefield notes a card" $ do
    let offends effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ zone riders _ _ _ _ _) -> EntryRiders.noted riders && zone /= Zone.Battlefield
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> EntryRiders.noted riders
          _ -> False
        notes effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ _ _ _) -> EntryRiders.noted riders
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep. Magar of the Magic Strings notes one.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any notes . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card noting the card it moves"
    Spec.assertEqWith s "only a move onto the battlefield notes a card (CR 707.14)" (fmap (S.nameOf . Printing.card) offenders) []
  -- Unprinted: CR 122.6's countersOf rider anywhere but a move onto the
  -- battlefield -- a Create, or a move elsewhere, where no counter lands.
  Spec.it s "only a move onto the battlefield enters with a slot's counters" $ do
    let offends effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ zone riders _ _ _ _ _) -> Maybe.isJust (EntryRiders.countersOf riders) && zone /= Zone.Battlefield
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> Maybe.isJust (EntryRiders.countersOf riders)
          _ -> False
        copies effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ _ _ _) -> Maybe.isJust (EntryRiders.countersOf riders)
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep. Tawnos's Coffin returns its creature so.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any copies . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card returning a creature with its noted counters"
    Spec.assertEqWith s "only a move onto the battlefield enters with a slot's counters (CR 122.6)" (fmap (S.nameOf . Printing.card) offenders) []
  -- Unprinted: EntryRiders.tappedIf anywhere but a move onto the battlefield.
  -- Nothing reads it on a Create, whose token's characteristics the effect
  -- already fixes, and no tap state exists off the battlefield (CR 110.5d).
  Spec.it s "only a move onto the battlefield enters tapped on a condition" $ do
    let offends effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ zone riders _ _ _ _ _) -> Maybe.isJust (EntryRiders.tappedIf riders) && zone /= Zone.Battlefield
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> Maybe.isJust (EntryRiders.tappedIf riders)
          _ -> False
        conditions effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ _ _ _) -> Maybe.isJust (EntryRiders.tappedIf riders)
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep. Silver Surfer, Cosmic Voyager prints one.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any conditions . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card returning its lands tapped"
    Spec.assertEqWith s "only a move onto the battlefield enters tapped on a condition (CR 614.12)" (fmap (S.nameOf . Printing.card) offenders) []
  -- Unprinted: EntryRiders.stickers anywhere but a Create, the one carrier that
  -- reads it.
  Spec.it s "only a created token enters with stickers" $ do
    let offends effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ _ _ _) -> not (Foldable.null (EntryRiders.stickers riders))
          Effect.CreateCopy copy -> not (Foldable.null (EntryRiders.stickers (CreateCopy.riders copy)))
          Effect.Meld meld -> not (Foldable.null (EntryRiders.stickers (Meld.riders meld)))
          _ -> False
        creates effect = case effect of
          Effect.Create create -> not (Foldable.null (EntryRiders.stickers (Create.riders create)))
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep. Animate Object prints them.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any creates . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card creating a stickered token"
    Spec.assertEqWith s "only a created token enters with stickers (CR 123.3)" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 101.1's override of CR 400.4a is about a CARD entering the battlefield,
  -- so it rides the MoveToZone road alone and only to the battlefield.
  Spec.it s "only a move onto the battlefield admits an instant or sorcery" $ do
    let offends effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ zone riders _ _ _ _ _) -> EntryRiders.admitsInstantOrSorcery riders && zone /= Zone.Battlefield
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> EntryRiders.admitsInstantOrSorcery riders
          _ -> False
        admits effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ _ _ _) -> EntryRiders.admitsInstantOrSorcery riders
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep. Animate Spell admits one.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any admits . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card putting an instant or sorcery onto the battlefield"
    Spec.assertEqWith s "only a move onto the battlefield admits an instant or sorcery (CR 400.4a)" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 611.2e speaks about a resolution putting a NONTOKEN permanent onto the
  -- battlefield, so its effects ride the MoveToZone road alone and only to the
  -- battlefield. A Create's are CR 111.3's definitions instead, fenced below;
  -- a CreateCopy's arm reads none.
  Spec.it s "only a move onto the battlefield enters under CR 611.2e effects" $ do
    let carries riders = not (Seq.null (EntryRiders.characteristics riders))
        offends effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ zone riders _ _ _ _ _) -> carries riders && zone /= Zone.Battlefield
          Effect.CreateCopy (CreateCopy.MkCreateCopy _ _ riders _ _ _ _ _ _) -> carries riders
          _ -> False
        defines effect = case effect of
          Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ _ _ _) -> carries riders
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep. Bronzehide Lion returns as an Aura.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any defines . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card returning a permanent under CR 611.2e effects"
    Spec.assertEqWith s "only a move onto the battlefield enters under CR 611.2e effects" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 111.3: a Create's `characteristics` rider is the chosen colour and
  -- creature type its token is defined with, which
  -- Resolve.Common.bakeTokenCharacteristics writes onto the token's face
  -- (Riptide Replicator), replacing; it writes nothing else. A fixed colour or
  -- type belongs on the token card itself.
  Spec.it s "a Create's characteristics rider defines only a chosen colour and creature type" $ do
    let defines modification = case modification of
          Modification.ChosenColor ChangeMode.Replace -> True
          Modification.ChosenSubtype _ ChangeMode.Replace SubtypeFamily.CreatureType -> True
          _ -> False
        offends effect = case effect of
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> not (Foldable.all defines (EntryRiders.characteristics riders))
          _ -> False
        carries effect = case effect of
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> not (Seq.null (EntryRiders.characteristics riders))
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep: Riptide Replicator prints one.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any carries . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card defining a token's colour by its rider"
    Spec.assertBool s (not (defines (Modification.SwitchPowerToughness :: Modification.Modification (GrantedAbility.GrantedAbility Card.Type.Card)))) "the lint sees a modification no token definition writes"
    Spec.assertEqWith s "a Create's rider defines only a chosen colour and creature type" (fmap (S.nameOf . Printing.card) offenders) []
  -- Effect.CreateCopy carries the SAME EntryRiders record Create and MoveToZone
  -- do, but Parun.Engine.Resolve's arm reads only `counters`, `countersOf`,
  -- `tapped`, `attacking`, `blocking` and `attachedTo` (CR 122.6, 110.5b, 508.4,
  -- 509.4, 303.4f). This is the fence for every other field.
  --
  -- Each of the rest is inert rather than merely unwired: `under` by CR 111.2,
  -- `transformed` and `faceDown` because a token is not a card (CR 111.1) and
  -- copy rules decide a copy token's face (CR 707.8a), and `exiledFaceDown`
  -- because no effect says it of a copy created in exile.
  Spec.it s "no CreateCopy carries an entry rider but counters, countersOf, tapped, attacking, blocking and attachedTo" $ do
    let bare riders = riders == EntryRiders.defaultValue {EntryRiders.counters = EntryRiders.counters riders, EntryRiders.countersOf = EntryRiders.countersOf riders, EntryRiders.tapped = EntryRiders.tapped riders, EntryRiders.attacking = EntryRiders.attacking riders, EntryRiders.blocking = EntryRiders.blocking riders, EntryRiders.attachedTo = EntryRiders.attachedTo riders}
        offends effect = case effect of
          Effect.CreateCopy (CreateCopy.MkCreateCopy _ _ riders _ _ _ _ _ _) -> not (bare riders)
          _ -> False
        counters effect = case effect of
          Effect.CreateCopy (CreateCopy.MkCreateCopy _ _ riders _ _ _ _ _ _) -> not (Map.null (EntryRiders.counters riders))
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep: with no copy token carrying a rider at all
    -- this would pass whatever the arm read. Littjara Mirrorlake is the card that
    -- prints one.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any counters . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card creating a copy token with counters on it"
    Spec.assertEqWith s "a copy token reads only counters, countersOf, tapped, attacking, blocking and attachedTo" (fmap (S.nameOf . Printing.card) offenders) []
  -- Unprinted: a copy created anywhere but the battlefield or exile, or created
  -- in exile with what the battlefield alone gives a meaning.
  -- Parun.Engine.Resolve.Arms.Objects.createCopy would take the one for the
  -- battlefield, and reads no rider in exile.
  Spec.it s "no CreateCopy creates outside the battlefield and exile, nor in exile with a rider or a link" $ do
    let offends effect = case effect of
          Effect.CreateCopy c -> case CreateCopy.zone c of
            Zone.Battlefield -> False
            Zone.Exile -> CreateCopy.riders c /= EntryRiders.defaultValue || CreateCopy.linked c || Maybe.isJust (CreateCopy.linkExiled c)
            _ -> True
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
        into :: Zone.Zone -> Bool -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
        into zone linked = Effect.CreateCopy (CreateCopy.MkCreateCopy (Quantity.Type.Literal 1) CopyOriginal.ChosenName EntryRiders.defaultValue Nothing [] (PlayerRef.Relative PlayerRelation.You) linked Nothing zone)
    Spec.assertEqWith s "a copy is created on the battlefield, or plainly in exile" (fmap (S.nameOf . Printing.card) offenders) []
    Spec.assertBool s (not (offends (into Zone.Exile False))) "a plain copy in exile does not offend"
    Spec.assertBool s (offends (into Zone.Exile True)) "a linked copy in exile offends"
    Spec.assertBool s (offends (into Zone.Hand False)) "a copy in a hand offends"
  -- Unprinted: a meld rider other than CR 110.5b's tap state and CR 508.4's
  -- attacking (Mishra, Claimed by Gix's "It enters tapped and attacking"), which
  -- are all Parun.Engine.Resolve's Meld arm reads.
  Spec.it s "no Meld carries an entry rider but tapped or attacking" $ do
    let bare riders = riders == EntryRiders.defaultValue {EntryRiders.tapped = EntryRiders.tapped riders, EntryRiders.attacking = EntryRiders.attacking riders}
        offends effect = case effect of
          Effect.Meld (Meld.MkMeld _ _ riders) -> not (bare riders)
          _ -> False
        attacks effect = case effect of
          Effect.Meld (Meld.MkMeld _ _ riders) -> Maybe.isJust (EntryRiders.attacking riders)
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep: Mishra, Claimed by Gix prints the rider.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any attacks . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card melding into an attacking permanent"
    Spec.assertBool s (not (bare (EntryRiders.defaultValue {EntryRiders.transformed = True} :: EntryRiders.EntryRiders Quantity.Type.Quantity (GrantedAbility.GrantedAbility Card.Type.Card)))) "the lint sees a transformed meld rider"
    Spec.assertEqWith s "a meld reads only tapped and attacking" (fmap (S.nameOf . Printing.card) offenders) []
  -- Unprinted: a token's entry counters conditioned on the entrant (CR 614.12),
  -- whose characteristics the creating effect already fixes. Only MoveToZone
  -- prints one (Chief Montgomery Scott, Recommission); Event.createTokens would read the gate
  -- as the move funnel does.
  Spec.it s "no Create or CreateCopy conditions an entry counter on the entrant" $ do
    let gated riders = Foldable.any (Maybe.isJust . EntryCounter.onlyIf) (Map.keys (EntryRiders.counters riders))
        offends effect = case effect of
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> gated riders
          Effect.CreateCopy (CreateCopy.MkCreateCopy _ _ riders _ _ _ _ _ _) -> gated riders
          _ -> False
        doctored = EntryRiders.defaultValue {EntryRiders.counters = Map.singleton (EntryCounter.MkEntryCounter CounterKind.PlusOnePlusOne (Just (Filter.Type.HasCardType CardType.Creature))) (Quantity.Type.Literal 1)}
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    Spec.assertBool s (gated doctored) "the lint sees a gated entry counter"
    Spec.assertEqWith s "a token's entry counters are unconditional" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 111.2 / 110.2a: a token enters under the player who created it, whom
  -- Effect.Create names in its own field, so its rider's instructed player is
  -- read by nothing; only the MoveToZone arm resolves one.
  -- CR 122.6: Search.counters are what a found card enters the battlefield
  -- with, read only by putFound's battlefield arms.
  Spec.it s "no search carries entry counters unless it puts its find onto the battlefield" $ do
    let onto = Set.fromList [SearchDestination.Battlefield, SearchDestination.BattlefieldTapped, SearchDestination.BattlefieldAttached, SearchDestination.BattlefieldAttachedOrHand]
        counted effect = case effect of
          Effect.Search search -> not (Map.null (Search.counters search))
          _ -> False
        offends effect = case effect of
          Effect.Search search -> counted effect && Set.notMember (Search.destination search) onto
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep. Vision Quest is the card that prints one.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any counted . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a search whose find enters with counters"
    Spec.assertEqWith s "entry counters ride a battlefield destination" (fmap (S.nameOf . Printing.card) offenders) []
  -- Unprinted: Search.under beside any destination but BattlefieldTapped, or
  -- beside outsideTheGame -- putFound's plain arms are its only reader (CR
  -- 110.2a), and Yavimaya Dryad prints only the tapped one -- or naming
  -- anything but a player's control: an owner's, which no search prints
  -- (MTGJSON dump of 2026-12-10, "search" then "onto the battlefield under its
  -- owner's control" in one sentence), or a putter other than the searcher.
  Spec.it s "no search names who its find enters under unless it puts it onto the battlefield tapped under an instructed player" $ do
    let plain = Set.singleton SearchDestination.BattlefieldTapped
        handed effect = case effect of
          Effect.Search search -> Maybe.isJust (Search.under search)
          _ -> False
        offends effect = case effect of
          Effect.Search search -> handed effect && (Set.notMember (Search.destination search) plain || Search.outsideTheGame search || not (isStatedPlayer (Search.under search)))
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
        isStatedPlayer under = case under of
          Just (EntryController.Stated (Just _)) -> True
          _ -> False
        target = Just (EntryController.Stated (Just (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")))))
        doctored search = offends (Effect.Search search)
    -- Guards against a vacuous sweep. Yavimaya Dryad is the card that prints one.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any handed . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a search naming who its find enters under"
    let searchOf effect = case effect of
          Effect.Search search -> Just search
          _ -> Nothing
        isDryad = (== CardName.MkCardName (Text.pack "Yavimaya Dryad")) . S.nameOf . Printing.card . fst
        dryadSearch = Foldable.concatMap (Foldable.concatMap (Maybe.mapMaybe searchOf . CardSpec.surveyedResolutionEffects) . snd) (filter isDryad pool)
    Spec.assertBool s (Foldable.all (\search -> doctored search {Search.destination = SearchDestination.Battlefield} && doctored search {Search.outsideTheGame = True} && doctored search {Search.under = Just (EntryController.Stated Nothing)} && doctored search {Search.under = Just (EntryController.Instructed (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))} && not (doctored search {Search.under = Nothing}) && Search.under search == target) dryadSearch && not (Foldable.null dryadSearch)) "the lint sees a doctored Yavimaya Dryad"
    Spec.assertEqWith s "a search's controller rides a tapped battlefield destination" (fmap (S.nameOf . Printing.card) offenders) []
  -- Unprinted: a search of a library "and/or" another place whose own shuffle
  -- is unconditional. The search arm reads Search.andOr as the printed "If you
  -- search your library this way, shuffle" (CR 101.2).
  Spec.it s "every and/or search of a library that shuffles prints the shuffle's condition" $ do
    let conditional effect = case effect of
          Effect.Search search -> Search.andOr search && Set.member Zone.Library (Search.zones search) && Resolve.Common.shufflesAfter (Search.destination search)
          _ -> False
        subjects = filter (Foldable.any (Foldable.any conditional . CardSpec.surveyedResolutionEffects) . snd) pool
        -- Auditore Ambush's searcher is a target player, so it prints "they".
        printed text = Foldable.any (\phrase -> Text.isInfixOf (Text.pack phrase) text) ["f you search your library this way, shuffle", "f they search their library this way, they shuffle"]
        states = Foldable.any (Foldable.any printed . Face.oracleText) . Card.Type.faces . Printing.card . fst
    Spec.assertBool s (not (Foldable.null subjects)) "the pool has an and/or search to lint"
    Spec.assertEqWith s "each says it shuffles only if the library was searched" (fmap (S.nameOf . Printing.card . fst) (filter (not . states) subjects)) []
  -- Unprinted: CR 110.2a's division on anything but a move onto the battlefield.
  -- Create, CreateCopy and Meld read no EntryRiders.under, and an exile's names
  -- one exiler.
  Spec.it s "no effect divides control of what it moves unless it puts it onto the battlefield" $ do
    let divides riders = case EntryRiders.under riders of
          EntryController.Divided _ -> True
          _ -> False
        divided effect = case effect of
          Effect.MoveToZone move -> divides (MoveToZone.riders move)
          _ -> False
        offends effect = case effect of
          Effect.MoveToZone move -> divided effect && MoveToZone.zone move /= Zone.Battlefield
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> divides riders
          Effect.CreateCopy (CreateCopy.MkCreateCopy _ _ riders _ _ _ _ _ _) -> divides riders
          Effect.Meld (Meld.MkMeld _ _ riders) -> divides riders
          _ -> False
        effectsOf entry = Foldable.concatMap (Foldable.toList . CardSpec.surveyedResolutionEffects) (snd entry)
        exiling effect = case effect of
          Effect.MoveToZone move -> Effect.MoveToZone move {MoveToZone.zone = Zone.Exile}
          _ -> effect
        dividing = Foldable.concatMap (filter divided . effectsOf) pool
    -- Guards against a vacuous sweep. Rootweaver Druid is the card that prints one.
    Spec.assertBool s (not (Foldable.null dividing)) "the pool has a move dividing control of what it puts onto the battlefield"
    Spec.assertBool s (Foldable.all (offends . exiling) dividing) "the lint sees a doctored Rootweaver Druid"
    Spec.assertEqWith s "a division rides a move onto the battlefield" (fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any offends . effectsOf) pool)) []
  Spec.it s "no Create names an instructed player in its entry rider" $ do
    let offends effect = case effect of
          Effect.Create (Create.MkCreate _ _ riders _ _ _ _ _ _ _ _ _ _) -> EntryRiders.under riders /= EntryRiders.under EntryRiders.defaultValue && EntryRiders.under riders /= EntryController.Stated Nothing
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)
    Spec.assertEqWith s "a token's controller is its creator" (fmap (S.nameOf . Printing.card) offenders) []
  -- Parun.Engine.Replacement.applies gates each ROW on TurnUpR.requiring (CR
  -- 702.37b), so what must stay unauthored is that CONDITION, not the rewrite:
  -- a card's own CR 614.1e clause states no procedure and applies down every
  -- road.
  --
  -- Not vacuous: Gift of Doom and Bubble Smuggler print the two TurnUpRewrites
  -- between them.
  Spec.it s "no printing authors a turn-up procedure condition (CR 702.37b)" $ do
    let writing p = fmap fst (filter (Foldable.any (Foldable.any p . CardSpec.surveyedReplacementEffects) . snd) pool)
        offenders = writing turnUpRequiringOffends
        rows = writing isTurnUpR
    Spec.assertBool s (not (Foldable.null rows)) "the pool prints a turn-up replacement at all (Gift of Doom, Bubble Smuggler)"
    Spec.assertEqWith s "requiring is baked by the engine, never authored" (fmap (S.nameOf . Printing.card) offenders) []
  -- The sweep passes because the pool is authored correctly, so the REJECTING
  -- direction is proven here against Bubble Smuggler with a procedure baked into
  -- it -- never a card file, since a card that offends a lint must not be
  -- loadable. The whosePhase pair below is the model.
  Spec.it s "the lint itself catches a baked turn-up procedure" $ do
    smuggler <- S.printingOf s registry "Bubble Smuggler"
    let card = S.combinedFace smuggler
        bake replacement = case replacement of
          ReplacementEffect.TurnUpR turnUpR ->
            ReplacementEffect.TurnUpR turnUpR {TurnUpR.requiring = Just TurnUpProcedure.Morph}
          other -> other
        baked = card {Face.replacementEffects = fmap (\pr -> pr {PrintedReplacement.effect = bake (PrintedReplacement.effect pr)}) (Face.replacementEffects card)}
    Spec.assertBool s (not (Foldable.any turnUpRequiringOffends (CardSpec.cardReplacementEffects card))) "the real Bubble Smuggler names no procedure and is accepted"
    Spec.assertBool s (Foldable.any turnUpRequiringOffends (CardSpec.cardReplacementEffects baked)) "and the same card naming CR 702.37e's is rejected"
  -- Unprinted: a destruction replacement whose own effects ask before they
  -- move. Parun.Engine.Sba's wouldMove settles what one in a check moves, for
  -- Lich's Mirror's reset to contest, on a trial run that takes a default
  -- answer, which a "may" or a choice of what to move would decide. The
  -- doctored Emergence, with Opt's scry ahead of its sacrifice, proves the lint
  -- is not vacuous, as does Debt of Loyalty's rider doctored to take the row's
  -- source.
  Spec.it s "CR 614.1a no destruction replacement asks before it moves" $ do
    emergence <- S.printingOf s registry "Crackling Emergence"
    opt <- S.printingOf s registry "Opt"
    let face = S.combinedFace emergence
        scry = take 1 (CardSpec.cardResolutionEffects (S.combinedFace opt))
        doctor replacement = case replacement of
          ReplacementEffect.DestructionR (DestructionR.MkDestructionR matching (DestructionRewrite.RunEffects effects)) ->
            ReplacementEffect.DestructionR (DestructionR.MkDestructionR matching (DestructionRewrite.RunEffects (Seq.fromList scry <> effects)))
          other -> other
        doctored = face {Face.replacementEffects = fmap (\pr -> pr {PrintedReplacement.effect = doctor (PrintedReplacement.effect pr)}) (Face.replacementEffects face)}
        offenders = fmap fst (filter (Foldable.any (Foldable.any destructionAsksOffends . CardSpec.surveyedReplacementEffects) . snd) pool)
    Spec.assertBool s (Foldable.any isDestructionRunEffects (CardSpec.cardReplacementEffects face) && not (Foldable.any destructionAsksOffends (CardSpec.cardReplacementEffects face))) "Crackling Emergence's instead-effects ask nothing, and are accepted"
    Spec.assertBool s (Foldable.any destructionAsksOffends (CardSpec.cardReplacementEffects doctored)) "the same card scrying first is rejected"
    debt <- S.printingOf s registry "Debt of Loyalty"
    let debtFace = S.combinedFace debt
        isRider replacement = case replacement of
          ReplacementEffect.DestructionR (DestructionR.MkDestructionR _ (DestructionRewrite.Regenerate rider)) -> not (Seq.null rider)
          _ -> False
        selfRider replacement = case replacement of
          ReplacementEffect.DestructionR (DestructionR.MkDestructionR matching (DestructionRewrite.Regenerate rider)) ->
            ReplacementEffect.DestructionR (DestructionR.MkDestructionR matching (DestructionRewrite.Regenerate (fmap (\effect -> case effect of Effect.GainControl gain -> Effect.GainControl gain {GainControl.ref = ObjectRef.InSlot Binding.triggerSource}; other -> other) rider)))
          other -> other
        debtRows = CardSpec.cardReplacementEffects debtFace
    Spec.assertBool s (Foldable.any isRider debtRows && not (Foldable.any destructionAsksOffends debtRows)) "Debt of Loyalty's rider names its target, and is accepted"
    Spec.assertBool s (Foldable.any (destructionAsksOffends . selfRider) debtRows) "the same rider naming the row's source is rejected"
    Spec.assertEqWith s "no destruction replacement asks" (fmap (S.nameOf . Printing.card) offenders) []
  -- nonEntryCopyRiderOffends over the pool, and its rejecting direction against
  -- Vesuvan Shapeshifter and Dinosaur Headdress with Vesuva's `tapped` baked
  -- into their rows, the pair above's shape, and Vesuvan Shapeshifter with
  -- Dominion Saboteur's copied counters.
  Spec.it s "no turn-up or attach copy states an entry rider (CR 614.1d, 707.9e)" $ do
    ps <- S.allPrintings s corpus
    vesuvan <- S.printingOf s registry "Vesuvan Shapeshifter"
    headdress <- S.printingOf s registry "Paleontologist's Pick-Axe"
    let writes p = CardSpec.anyFace (Foldable.any p . CardSpec.cardReplacementEffects) . Printing.card
        bake f replacement = case replacement of
          ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR m r c (TurnUpRewrite.AsCopy asCopy)) ->
            ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR m r c (TurnUpRewrite.AsCopy (f asCopy)))
          ReplacementEffect.AttachR (AttachR.MkAttachR m (AttachRewrite.AsCopy asCopy)) ->
            ReplacementEffect.AttachR (AttachR.MkAttachR m (AttachRewrite.AsCopy (f asCopy)))
          other -> other
        bakedWith f card = card {Face.replacementEffects = fmap (\pr -> pr {PrintedReplacement.effect = bake f (PrintedReplacement.effect pr)}) (Face.replacementEffects card)}
        baked = bakedWith (\asCopy -> asCopy {AsCopy.tapped = True})
        -- Dominion Saboteur's copied counters, a clause of their own.
        copying = bakedWith (\asCopy -> asCopy {AsCopy.clauses = CopyClause.MkCopyClause Nothing [] Nothing True : AsCopy.clauses asCopy})
        back = NonEmpty.last (Card.Type.faces (Printing.card headdress))
    Spec.assertEqWith s "no printing states one" (fmap (S.nameOf . Printing.card) (filter (writes nonEntryCopyRiderOffends) ps)) []
    Spec.assertBool s (not (Foldable.any nonEntryCopyRiderOffends (CardSpec.cardReplacementEffects (S.combinedFace vesuvan)))) "the real Vesuvan Shapeshifter states none and is accepted"
    Spec.assertBool s (Foldable.any nonEntryCopyRiderOffends (CardSpec.cardReplacementEffects (baked (S.combinedFace vesuvan)))) "and the same card entering tapped is rejected"
    Spec.assertBool s (not (Foldable.any nonEntryCopyRiderOffends (CardSpec.cardReplacementEffects back))) "the real Dinosaur Headdress states none and is accepted"
    Spec.assertBool s (Foldable.any nonEntryCopyRiderOffends (CardSpec.cardReplacementEffects (baked back))) "and the same card entering tapped is rejected"
    Spec.assertBool s (Foldable.any nonEntryCopyRiderOffends (CardSpec.cardReplacementEffects (copying (S.combinedFace vesuvan)))) "and Vesuvan Shapeshifter with copied counters is rejected"
  -- Unprinted: what one copied object would answer, counters copied from it or a
  -- linked trigger naming it, beside a copy of several (AsCopy.count), where
  -- Parun.Engine.Event.Copy.becomeCopyAs answers the first.
  Spec.it s "no copy of several objects reads which one it copied" $ do
    ps <- S.allPrintings s corpus
    glurg <- S.printingOf s registry "It Came from Planet Glurg"
    let asking asCopy = not (Seq.null (AsCopy.whenYouDo asCopy)) || Foldable.any (\c -> Maybe.isJust (CopyClause.counters c) || CopyClause.copiedCounters c) (AsCopy.clauses asCopy)
        severalOf replacement = case replacement of
          ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.AsCopy asCopy)) | AsCopy.count asCopy /= Quantity.Type.Literal 1 -> [asCopy]
          ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR _ _ _ (TurnUpRewrite.AsCopy asCopy)) | AsCopy.count asCopy /= Quantity.Type.Literal 1 -> [asCopy]
          ReplacementEffect.AttachR (AttachR.MkAttachR _ (AttachRewrite.AsCopy asCopy)) | AsCopy.count asCopy /= Quantity.Type.Literal 1 -> [asCopy]
          _ -> []
        offends = CardSpec.anyFace (Foldable.any (Foldable.any asking . severalOf) . CardSpec.cardReplacementEffects) . Printing.card
        several = Foldable.concatMap severalOf (CardSpec.cardReplacementEffects (S.combinedFace glurg))
    Spec.assertEqWith s "no printing does" (fmap (S.nameOf . Printing.card) (filter offends ps)) []
    Spec.assertEqWith s "It Came from Planet Glurg copies several and reads none" (fmap asking several) [False]
    Spec.assertBool s (Foldable.all (\asCopy -> asking asCopy {AsCopy.clauses = [CopyClause.MkCopyClause Nothing [] Nothing True]}) several) "the lint sees it copying counters"
  -- Unprinted: an offer to copy a card of the Oracle reference as a permanent
  -- enters, several at once, or one whose counters or linked trigger read the
  -- object copied, there being none; and a named one with an entry replacement
  -- of its own, which Parun.Engine.Replacement.entryAccess would not count.
  Spec.it s "a copy of a reference card is mandatory, of one card and reads no object" $ do
    ps <- S.allPrintings s corpus
    let copyOf replacement = case replacement of
          ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.AsCopy asCopy)) -> [asCopy]
          ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR _ _ _ (TurnUpRewrite.AsCopy asCopy)) -> [asCopy]
          ReplacementEffect.AttachR (AttachR.MkAttachR _ (AttachRewrite.AsCopy asCopy)) -> [asCopy]
          _ -> []
        entering = Set.fromList (fmap (S.nameOf . Printing.card) (filter (CardSpec.anyFace (not . Foldable.null . CardSpec.cardReplacementEffects) . Printing.card) ps))
        outside asCopy = case AsCopy.among asCopy of
          CopyDomain.Named name -> [Set.member name entering]
          CopyDomain.AtRandom _ -> [False]
          _ -> []
        offends asCopy = Foldable.any (|| AsCopy.optional asCopy || AsCopy.count asCopy /= Quantity.Type.Literal 1 || not (Seq.null (AsCopy.whenYouDo asCopy)) || Foldable.any (\c -> Maybe.isJust (CopyClause.counters c) || CopyClause.copiedCounters c) (AsCopy.clauses asCopy)) (outside asCopy)
        copies face = Foldable.concatMap copyOf (CardSpec.cardReplacementEffects face)
        offenders = filter (CardSpec.anyFace (Foldable.any offends . copies) . Printing.card) ps
    inspector <- S.printingOf s registry "The Inspector Inspector"
    let real = copies (S.combinedFace inspector)
    Spec.assertEqWith s "no printing does otherwise" (fmap (S.nameOf . Printing.card) offenders) []
    Spec.assertEqWith s "The Inspector Inspector's is accepted" (fmap offends real) [False]
    Spec.assertBool s (Foldable.all (\asCopy -> offends asCopy {AsCopy.optional = True}) real) "an optional one offends"
    Spec.assertBool s (Foldable.all (\asCopy -> offends asCopy {AsCopy.among = CopyDomain.Named (CardName.MkCardName (Text.pack "Clone"))}) real) "a named Clone offends"
  -- The sibling of the lint above, for the OTHER PlayerId the engine bakes and
  -- the codec accepts. See phasePatternOffends for why a card cannot name a
  -- player, and for why this is a lint rather than a type split (#437).
  Spec.it s "no card pairs an instruction with a rewrite the engine cannot carry out" $ do
    let -- Bound once: inside the guard's predicate it is a sweep per name.
        printers = fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any (Foldable.any isInstructionR . CardSpec.surveyedReplacementEffects) . snd) pool)
        offenders = fmap fst (filter (Foldable.any (Foldable.any instructionRowOffends . CardSpec.surveyedReplacementEffects) . snd) pool)
    -- Guards against a vacuous sweep: these cards printing an InstructionR are
    -- all swept.
    Spec.assertEqWith s "the pool's instruction rows include these" (filter (\y -> Foldable.notElem y printers) (fmap (CardName.MkCardName . Text.pack) ["Bruvac the Grandiloquent", "Eligeth, Crossroads Augur", "Kenessos, Priest of Thassa", "Krark's Thumb", "Leader, Super-Genius", "Pokey, the Scallywagg", "Quantum Riddler", "Retriever Phoenix", "Steamflogger Boss", "Tekuthal, Inquiry Dominus", "The Valeyard", "Topography Tracker", "Twinning Staff", "Twists and Turns"])) []
    Spec.assertEqWith s "every instruction row is one its funnel carries out" (fmap (S.nameOf . Printing.card) offenders) []
  -- The rejecting direction, against Eligeth's and Krark's Thumb's real rows with
  -- one field changed, never a card file -- Eon Hub's posture below.
  Spec.it s "the lint itself catches an instruction row the engine cannot carry out" $ do
    eligeth <- S.printingOf s registry "Eligeth, Crossroads Augur"
    thumb <- S.printingOf s registry "Krark's Thumb"
    pokey <- S.printingOf s registry "Pokey, the Scallywagg"
    let rowsOf = filter isInstructionR . CardSpec.cardReplacementEffects . S.combinedFace
        naming instruction replacement = case replacement of
          ReplacementEffect.InstructionR row -> ReplacementEffect.InstructionR row {InstructionR.instruction = instruction}
          other -> other
        scaledBy scaling replacement = case replacement of
          ReplacementEffect.InstructionR row -> ReplacementEffect.InstructionR row {InstructionR.rewrite = InstructionRewrite.Scaled scaling}
          other -> other
    Spec.assertBool s (not (Foldable.null (rowsOf eligeth)) && not (Foldable.null (rowsOf thumb))) "setup: both cards print an instruction row"
    Spec.assertBool s (not (Foldable.any instructionRowOffends (rowsOf eligeth))) "Eligeth's draw instead of a scry is accepted"
    Spec.assertBool s (Foldable.all (instructionRowOffends . naming PlayerInstruction.FlipCoin) (rowsOf eligeth)) "while drawing instead of flipping a coin is rejected"
    Spec.assertBool s (Foldable.all (instructionRowOffends . naming PlayerInstruction.DrawCards) (rowsOf eligeth)) "and so is drawing instead of drawing"
    Spec.assertBool s (not (Foldable.any instructionRowOffends (rowsOf thumb))) "Krark's Thumb's doubling is accepted"
    Spec.assertBool s (not (Foldable.any (instructionRowOffends . scaledBy (Scaling.AddMore (Quantity.Type.Literal 1))) (rowsOf thumb))) "and so is one more coin"
    Spec.assertBool s (Foldable.all (instructionRowOffends . scaledBy (Scaling.Subtract 1)) (rowsOf thumb)) "while one coin fewer is rejected"
    Spec.assertBool s (Foldable.all (instructionRowOffends . scaledBy Scaling.Halve) (rowsOf thumb)) "and so is half as many"
    Spec.assertBool s (Foldable.all (instructionRowOffends . scaledBy (Scaling.Multiply 0)) (rowsOf thumb)) "and so is none"
    Spec.assertBool s (Foldable.all (instructionRowOffends . naming PlayerInstruction.Explore) (rowsOf thumb)) "and so is doubling an explore, a performer's instruction on the instruction row"
    Spec.assertBool s (not (Foldable.null (rowsOf pokey)) && not (Foldable.any instructionRowOffends (rowsOf pokey))) "Pokey's d20 instead of a flip is accepted"
    Spec.assertBool s (Foldable.all (instructionRowOffends . naming PlayerInstruction.Scry) (rowsOf pokey)) "while a d20 instead of a scry is rejected"
    phoenix <- S.printingOf s registry "Retriever Phoenix"
    Spec.assertBool s (not (Foldable.null (rowsOf phoenix)) && not (Foldable.any instructionRowOffends (rowsOf phoenix))) "Retriever Phoenix's return instead of a learn is accepted"
    Spec.assertBool s (Foldable.all (instructionRowOffends . naming PlayerInstruction.Scry) (rowsOf phoenix)) "while a return instead of a scry is rejected"
    twists <- S.printingOf s registry "Twists and Turns"
    let rewritten rewrite replacement = case replacement of
          ReplacementEffect.PerformerR row -> ReplacementEffect.PerformerR row {PerformerR.rewrite = rewrite}
          other -> other
    Spec.assertBool s (not (Foldable.null (rowsOf twists)) && not (Foldable.any instructionRowOffends (rowsOf twists))) "Twists and Turns' scry before an explore is accepted"
    Spec.assertBool s (Foldable.all (instructionRowOffends . rewritten (InstructionRewrite.PerformFirst PlayerInstruction.Learn)) (rowsOf twists)) "while learning before an explore is rejected"
    Spec.assertBool s (Foldable.all (instructionRowOffends . rewritten (InstructionRewrite.PutCountersInstead (CountersInstead.MkCountersInstead CounterKind.Loyalty Filter.Type.IsSource))) (rowsOf twists)) "and so are counters put instead of exploring"
    Spec.assertBool s (Foldable.all (instructionRowOffends . rewritten (InstructionRewrite.Scaled (Scaling.Multiply 0))) (rowsOf twists)) "and so is exploring no times"
  Spec.it s "no card authors a player-scoped phase skip (#437)" $ do
    let offenders = fmap fst (filter (Foldable.any (Foldable.any phasePatternOffends . CardSpec.surveyedReplacementEffects) . snd) pool)
    -- Guards against a vacuous sweep: with no PhaseR in the pool at all this
    -- would pass whatever the classification said. Eon Hub is the card that
    -- prints one.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any isPhaseR . CardSpec.surveyedReplacementEffects) . snd) pool) "the pool has a card printing a phase skip"
    Spec.assertEqWith s "whosePhase is baked by the engine, never authored" (fmap (S.nameOf . Printing.card) offenders) []
  -- The sweep passes because the pool is authored correctly, so the REJECTING
  -- direction is proven here against Eon Hub with a seat baked into it -- never
  -- a card file, since a card that offends a lint must not be loadable.
  Spec.it s "the lint itself catches a baked whosePhase" $ do
    eonHub <- S.printingOf s registry "Eon Hub"
    let card = S.combinedFace eonHub
        bake replacement = case replacement of
          ReplacementEffect.PhaseR phasePattern ->
            ReplacementEffect.PhaseR phasePattern {PhaseR.phases = (PhaseR.phases phasePattern) {PhasePattern.whosePhase = ControllerRelation.Among (Set.singleton (PlayerId.MkPlayerId 1))}}
          other -> other
        baked = card {Face.replacementEffects = fmap (\pr -> pr {PrintedReplacement.effect = bake (PrintedReplacement.effect pr)}) (Face.replacementEffects card)}
    Spec.assertBool s (not (Foldable.any phasePatternOffends (CardSpec.cardReplacementEffects card))) "the real Eon Hub is symmetric and accepted"
    Spec.assertBool s (Foldable.any phasePatternOffends (CardSpec.cardReplacementEffects baked)) "and the same card naming a seat is rejected"
    Spec.assertBool s (Foldable.any engineOnlyOffends (CardSpec.cardReplacementEffects baked)) "and whosePhase is among the relations Resolve.overRelations reaches"
    let toTheLeft replacement = case replacement of
          ReplacementEffect.PhaseR phasePattern ->
            ReplacementEffect.PhaseR phasePattern {PhaseR.phases = (PhaseR.phases phasePattern) {PhasePattern.whosePhase = ControllerRelation.Neighbor (Neighbor.MkNeighbor (Just SeatSide.Leftward) PlayerRelation.AnyPlayer) Nothing}}
          other -> other
    Spec.assertBool s (Foldable.any (engineOnlyOffends . toTheLeft) (CardSpec.cardReplacementEffects card)) "and so is one watching the player to your left"
  -- CR 500.11 / 614.10a: Engine.walkToNextTurn and takeMarkedTurn look again
  -- after every skipped turn, so a mandatory turn skip that is never spent would
  -- loop them forever. See turnSkipOffends.
  Spec.it s "no card skips a turn without limit" $ do
    let offenders = fmap fst (filter (Foldable.any turnSkipOffends . snd) pool)
        skippers = fmap fst (filter (Foldable.any (Foldable.any (Maybe.isJust . turnSkip) . CardSpec.surveyedAuthoredEffects) . snd) pool)
    -- Guards against a vacuous sweep: Meditate's spell and Eater of Days'
    -- trigger are the turn skips the pool prints.
    Spec.assertEqWith s "the sweep sees both turn skips" (filter (\y -> Foldable.notElem y (fmap (S.nameOf . Printing.card) skippers)) (fmap (CardName.MkCardName . Text.pack) ["Meditate", "Eater of Days"])) []
    Spec.assertEqWith s "a turn skip is spent" (fmap (S.nameOf . Printing.card) offenders) []
  -- The rejecting direction, against Meditate's own skip made Unlimited and Eon
  -- Hub's static skip made a whole turn's.
  Spec.it s "the lint itself catches an unspent turn skip" $ do
    meditate <- S.printingOf s registry "Meditate"
    eonHub <- S.printingOf s registry "Eon Hub"
    let skips = Maybe.mapMaybe turnSkip (CardSpec.cardAuthoredEffects (S.combinedFace meditate))
        unlimited = fmap (\e -> Effect.SkipPhase e {SkipPhase.uses = Uses.Unlimited}) skips
        wholeTurn replacement = case replacement of
          ReplacementEffect.PhaseR phasePattern -> ReplacementEffect.PhaseR phasePattern {PhaseR.phases = (PhaseR.phases phasePattern) {PhasePattern.whichPhase = SkipWindow.WholeTurn TurnKind.AnyTurn}}
          other -> other
        hub = S.combinedFace eonHub
        baked = hub {Face.replacementEffects = fmap (\pr -> pr {PrintedReplacement.effect = wholeTurn (PrintedReplacement.effect pr)}) (Face.replacementEffects hub)}
    Spec.assertBool s (not (Foldable.null skips) && not (turnSkipOffends (S.combinedFace meditate))) "the real Meditate is accepted"
    Spec.assertBool s (Foldable.all unspentTurnSkip unlimited) "and the same skip made Unlimited is rejected"
    Spec.assertBool s (not (turnSkipOffends hub)) "the real Eon Hub is accepted"
    Spec.assertBool s (turnSkipOffends baked) "and its static skip over a whole turn is rejected"
    timeVault <- S.printingOf s registry "Time Vault"
    Spec.assertBool s (not (turnSkipOffends (S.combinedFace timeVault))) "Time Vault's optional static skip over a whole turn is accepted"
  -- CR 500.10's beginning phase holding only an upkeep step (Obeka, Splitter
  -- of Seconds) is not seen to begin or end (Parun.Engine.Turn's
  -- phaseBeginningAt), so no card may name the whole beginning phase anywhere
  -- but a containment window ("window": Dose of Dawnglow): a skip, an extra
  -- turn's skips or a count of beginnings would miss that phase.
  Spec.it s "CR 500.10 no card writes the whole beginning phase outside a window" $ do
    let offenders = fmap fst (filter (Foldable.any ((/= 0) . beginningPhaseOutsideWindow . CardSpec.surveyedEncoding) . snd) pool)
    Spec.assertEqWith s "the beginning phase is named only as a window" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: Dose of Dawnglow's window is seen and accepted, and each
    -- refused position, planted over a real card's selector, is seen.
    dawnglow <- S.printingOf s registry "Dose of Dawnglow"
    stonehorn <- S.printingOf s registry "Stonehorn Dignitary"
    raphLeo <- S.printingOf s registry "Raph & Leo, Sibling Rivals"
    savor <- S.printingOf s registry "Savor the Moment"
    let dawnglowJson = CardSpec.encodeFace (S.combinedFace dawnglow)
        planted from = beginningPhaseOutsideWindow . substituteJson (Codec.encode PhaseSelector.Codec.codec from) beginningPhaseJson . CardSpec.encodeFace . S.combinedFace
    Spec.assertBool s (FilterPositionLintSpec.occurrences beginningPhaseJson dawnglowJson > 0) "Dose of Dawnglow names the beginning phase"
    Spec.assertEqWith s "as a window, which is accepted" (beginningPhaseOutsideWindow dawnglowJson) 0
    Spec.assertEqWith s "a planted skip is seen" (planted PhaseSelector.CombatPhase stonehorn) 1
    Spec.assertEqWith s "a planted count is seen" (planted PhaseSelector.CombatPhase raphLeo) 1
    Spec.assertEqWith s "a planted extra turn's skip is seen" (planted (PhaseSelector.Step (Phase.Beginning BeginningStep.Untap)) savor) 1
  -- The same lint one event class over, for the OTHER fields the codec accepts and
  -- only the engine writes: CR 615.7's shielded recipient and its remaining amount,
  -- plus CR 122.1c's minted pair. See engineOnlyOffends.
  Spec.it s "no card authors a recipient-scoped damage pattern or an engine-minted shield" $ do
    let offenders = fmap fst (filter (Foldable.any (Foldable.any engineOnlyOffends . CardSpec.surveyedReplacementEffects) . snd) pool)
    -- Guards against a vacuous sweep: Fog is the card that prints a DamageR.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any isDamageR . CardSpec.surveyedReplacementEffects) . snd) pool) "the pool has a card printing a damage replacement"
    Spec.assertEqWith s "a shield is baked by the engine, never authored" (fmap (S.nameOf . Printing.card) offenders) []
  -- The rejecting direction, proven against Fog rather than a card file, exactly
  -- as the Eon Hub case above is.
  Spec.it s "the lint itself catches a baked shield" $ do
    fog <- S.printingOf s registry "Fog"
    -- Fog's DamageR is installed by a resolution effect rather than printed as a
    -- static replacement ability, so the baking here is on what
    -- cardReplacementEffects reports rather than on Face.replacementEffects --
    -- which is the sweep's own input either way.
    let printed = CardSpec.cardReplacementEffects (S.combinedFace fog)
        bakeRecipient replacement = case replacement of
          ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern rewrite riders optional eachSource) ->
            ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern {DamagePattern.whichRecipient = Just (Recipient.ToPlayer (PlayerId.MkPlayerId 1))} rewrite riders optional eachSource)
          other -> other
        bakeShield replacement = case replacement of
          ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern _ riders optional eachSource) -> ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern (DamageRewrite.PreventNext 4) riders optional eachSource)
          other -> other
        bakeCounterShield replacement = case replacement of
          ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern _ riders optional eachSource) -> ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern DamageRewrite.PreventRemovingShieldCounter riders optional eachSource)
          other -> other
        bakeRedirect replacement = case replacement of
          ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern _ riders optional eachSource) -> ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern (DamageRewrite.Redirect (RedirectDestination.Fixed (Recipient.ToCreature (ObjectId.MkObjectId 7)))) riders optional eachSource)
          other -> other
        redirectToController replacement = case replacement of
          ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern _ riders optional eachSource) -> ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern (DamageRewrite.Redirect (RedirectDestination.ControllerOf DamageDirection.DealtBy)) riders optional eachSource)
          other -> other
        printRedirect replacement = case replacement of
          ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern _ riders optional eachSource) -> ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern (DamageRewrite.RedirectMatching Filter.Type.IsHostOfSource) riders optional eachSource)
          other -> other
    Spec.assertBool s (Foldable.any isDamageR printed) "setup: Fog prints a damage replacement to bake"
    Spec.assertBool s (not (Foldable.any engineOnlyOffends printed)) "the real Fog names no recipient and counts nothing"
    Spec.assertBool s (Foldable.any (engineOnlyOffends . bakeRecipient) printed) "the same effect naming a shielded player is rejected"
    Spec.assertBool s (Foldable.any (engineOnlyOffends . bakeShield) printed) "and so is one counting a shield down"
    -- CR 122.1c's prevention, which only Projection.shieldOf may mint.
    Spec.assertBool s (Foldable.any (engineOnlyOffends . bakeCounterShield) printed) "and so is one removing a shield counter"
    -- CR 614.9's destination, the pair this lint was blind to (#2378): a
    -- Recipient names an id and only Resolve's RedirectDamage arm may write one,
    -- where the printed twin describes and is accepted. The two assertions
    -- together are the lint, since either alone passes on a predicate that
    -- answered one way for every redirect.
    Spec.assertBool s (Foldable.any (engineOnlyOffends . bakeRedirect) printed) "and so is a redirection naming its destination by id"
    Spec.assertBool s (not (Foldable.any (engineOnlyOffends . printRedirect) printed)) "while one describing that destination is accepted"
    Spec.assertBool s (not (Foldable.any (engineOnlyOffends . redirectToController) printed)) "as is one naming the source's controller"
    Spec.assertBool s (engineOnlyOffends (ReplacementEffect.DestructionR (DestructionR.MkDestructionR Nothing DestructionRewrite.RemoveShieldCounter))) "and so is CR 122.1c's destruction half"
    Spec.assertBool s (not (engineOnlyOffends (ReplacementEffect.DestructionR (DestructionR.MkDestructionR Nothing (DestructionRewrite.Regenerate Seq.Empty))))) "while CR 701.19a's printed regeneration is accepted"
    -- CR 122.1d's row, which only Projection.stunOf may mint.
    Spec.assertBool s (engineOnlyOffends (ReplacementEffect.UntapR (UntapR.MkUntapR Nothing Nothing UntapRewrite.RemoveStunCounter))) "and so is CR 122.1d's untap replacement"
    Spec.assertBool s (not (engineOnlyOffends (ReplacementEffect.UntapR (UntapR.MkUntapR Nothing Nothing (UntapRewrite.RemoveCounterToUntap CounterKind.PlusOnePlusOne))))) "while Bewitching Leechcraft's printed one is accepted"
    -- ControllerRelation.Among, which only the Effect.Replace install bakes.
    plagiarize <- S.printingOf s registry "Plagiarize"
    let slotted = CardSpec.cardReplacementEffects (S.combinedFace plagiarize)
        bakeAmong replacement = case replacement of
          ReplacementEffect.DrawR r -> ReplacementEffect.DrawR r {DrawR.whose = ControllerRelation.Among (Set.singleton (PlayerId.MkPlayerId 1))}
          other -> other
    Spec.assertBool s (not (Foldable.any engineOnlyOffends slotted)) "Plagiarize naming its player by slot is accepted"
    Spec.assertBool s (Foldable.any (engineOnlyOffends . bakeAmong) slotted) "while the same row naming a player by id is rejected"
  -- See chosenRelationOffends.
  Spec.it s "CR 607.2d no card watches the source's chosen player in a replacement row but a damage recipient" $ do
    let offenders = fmap fst (filter (Foldable.any (Foldable.any chosenRelationOffends . CardSpec.surveyedReplacementEffects) . snd) pool)
    Spec.assertEqWith s "no offender" (fmap (S.nameOf . Printing.card) offenders) []
  Spec.it s "the lint itself catches a chosen player in a zone-change row" $ do
    wheel <- S.printingOf s registry "Wheel of Sun and Moon"
    sawhorn <- S.printingOf s registry "Sawhorn Nemesis"
    let printed = CardSpec.cardReplacementEffects (S.combinedFace wheel)
        chosen replacement = case replacement of
          ReplacementEffect.ZoneChangeR r -> ReplacementEffect.ZoneChangeR r {ZoneChangeR.matching = (ZoneChangeR.matching r) {ZoneChangePattern.whoseObject = ControllerRelation.NamedBySource SourcePlayer.Chosen}}
          other -> other
    Spec.assertBool s (Foldable.elem (ControllerRelation.NamedBySource SourcePlayer.Enchanted) (foldMap Resolve.relationsOf printed)) "setup: the Wheel watches its enchanted player"
    Spec.assertBool s (not (Foldable.any chosenRelationOffends printed)) "the real Wheel is accepted"
    Spec.assertBool s (Foldable.any (chosenRelationOffends . chosen) printed) "the same row watching the chosen player is rejected"
    Spec.assertBool s (Foldable.elem (ControllerRelation.NamedBySource SourcePlayer.Chosen) (foldMap Resolve.relationsOf (CardSpec.cardReplacementEffects (S.combinedFace sawhorn)))) "setup: Sawhorn Nemesis watches its chosen player"
    Spec.assertBool s (not (Foldable.any chosenRelationOffends (CardSpec.cardReplacementEffects (S.combinedFace sawhorn)))) "as a damage recipient, which is accepted"
  -- See TargetedSubject.NamedBySource.
  Spec.it s "CR 303.4b no card watches the enchanted player become a target" $ do
    let offenders = fmap fst (filter (Foldable.any ((/= 0) . targetedSubjects (TargetedSubject.NamedBySource SourcePlayer.Enchanted) . CardSpec.encodingWith ["BecomesTargeted"]) . snd) pool)
    Spec.assertEqWith s "no offender" (fmap (S.nameOf . Printing.card) offenders) []
  Spec.it s "the lint itself catches the enchanted player as a targeted subject" $ do
    imprison <- S.printingOf s registry "Imprison This Insolent Wretch"
    let printed = CardSpec.encodeFace (S.combinedFace imprison)
        chosen = Codec.encode SourcePlayer.Codec.codec SourcePlayer.Chosen
        enchanted = Codec.encode SourcePlayer.Codec.codec SourcePlayer.Enchanted
    Spec.assertEqWith s "setup: Imprison watches its chosen player become a target" (targetedSubjects (TargetedSubject.NamedBySource SourcePlayer.Chosen) printed) 1
    Spec.assertEqWith s "the real Imprison is accepted" (targetedSubjects (TargetedSubject.NamedBySource SourcePlayer.Enchanted) printed) 0
    Spec.assertEqWith s "the same condition watching the enchanted player is rejected" (targetedSubjects (TargetedSubject.NamedBySource SourcePlayer.Enchanted) (substituteJson chosen enchanted printed)) 1
  -- CR 615.5's rider is a PREVENTION effect's, which the type cannot say. See
  -- riderWithoutPreventionOffends.
  Spec.it s "no card hangs CR 615.5's additional effect off a rewrite that prevents nothing" $ do
    let offenders = fmap fst (filter (Foldable.any (Foldable.any riderWithoutPreventionOffends . CardSpec.surveyedReplacementEffects) . snd) pool)
    -- Guards against a vacuous sweep: Stormwild Capridor is the card that prints
    -- a rider at all.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any hasRider . CardSpec.surveyedReplacementEffects) . snd) pool) "the pool has a card printing a CR 615.5 rider"
    Spec.assertEqWith s "and every one of them rides a prevention" (fmap (S.nameOf . Printing.card) offenders) []
  -- The rejecting direction, proven against Stormwild Capridor rather than a
  -- card file, exactly as the two cases above are.
  -- A rider on Effect.NextDamageInstance runs only if the instance is prevented.
  Spec.it s "no card hangs CR 615.5's additional effect off a next instance it does not prevent" $ do
    let prevents outcome = case outcome of
          NextDamageOutcome.Prevented -> True
          NextDamageOutcome.PreventedAllBut _ -> True
          NextDamageOutcome.PreventedHalf _ -> True
          NextDamageOutcome.AlsoToSourceController -> False
          NextDamageOutcome.Multiplied _ -> False
        offends effect = case effect of
          Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance _ _ _ _ _ _ _ _ riders outcome) -> not (Foldable.null riders) && not (prevents outcome)
          _ -> False
        reachesRiderless effect = case effect of
          Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance _ _ _ _ _ _ _ _ _ outcome) -> not (prevents outcome)
          _ -> False
    -- Guards against a vacuous sweep: Eye for an Eye and Impulsive Maneuvers let
    -- the instance happen.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any reachesRiderless . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a next instance it does not prevent"
    Spec.assertEqWith s "and none of them carries a rider" (fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any (Foldable.any offends . CardSpec.surveyedResolutionEffects) . snd) pool)) []
  Spec.it s "the lint itself catches a rider on a rewrite that prevents nothing" $ do
    capridor <- S.printingOf s registry "Stormwild Capridor"
    let printed = CardSpec.cardReplacementEffects (S.combinedFace capridor)
        unprevent replacement = case replacement of
          ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern _ riders optional eachSource) -> ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern (DamageRewrite.Scale (Scaling.Multiply 2)) riders optional eachSource)
          other -> other
    Spec.assertBool s (Foldable.any hasRider printed) "setup: the Capridor prints a rider to move"
    Spec.assertBool s (not (Foldable.any riderWithoutPreventionOffends printed)) "the real Capridor hangs it off a prevention"
    Spec.assertBool s (Foldable.any (riderWithoutPreventionOffends . unprevent) printed) "and the same rider on a doubling is rejected"
  -- See optionalDamageOffends.
  Spec.it s "no card makes a damage row optional unless it is a rider-less prevention and nothing divided" $ do
    let offenders = fmap fst (filter (Foldable.any (Foldable.any optionalDamageOffends . CardSpec.surveyedReplacementEffects) . snd) pool)
        optionalRow replacement = case replacement of
          ReplacementEffect.DamageR r -> DamageR.optional r
          _ -> False
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any optionalRow . CardSpec.surveyedReplacementEffects) . snd) pool) "the pool has an optional damage row"
    Spec.assertEqWith s "and every one is a rider-less prevention" (fmap (S.nameOf . Printing.card) offenders) []
  Spec.it s "the lint itself catches an optional row with a rider, a rewrite that prevents nothing, a countdown, a counter removal or a ceiling spanning recipients" $ do
    alchemist <- S.printingOf s registry "Battletide Alchemist"
    capridor <- S.printingOf s registry "Stormwild Capridor"
    let printed = CardSpec.cardReplacementEffects (S.combinedFace alchemist)
        capridorRiders = foldMap CardSpec.replacementEffectRiders (CardSpec.cardReplacementEffects (S.combinedFace capridor))
        withRider replacement = case replacement of
          ReplacementEffect.DamageR r -> ReplacementEffect.DamageR r {DamageR.riders = Seq.fromList capridorRiders}
          other -> other
        rewritten rewrite replacement = case replacement of
          ReplacementEffect.DamageR r -> ReplacementEffect.DamageR r {DamageR.rewrite = rewrite}
          other -> other
    Spec.assertBool s (not (Foldable.null capridorRiders)) "setup: the Capridor prints a rider to move"
    Spec.assertBool s (not (Foldable.any optionalDamageOffends printed)) "the real Alchemist is accepted"
    Spec.assertBool s (Foldable.any (optionalDamageOffends . withRider) printed) "the same row with a rider is rejected"
    Spec.assertBool s (Foldable.any (optionalDamageOffends . rewritten (DamageRewrite.Scale (Scaling.Multiply 2))) printed) "the same row doubling is rejected"
    Spec.assertBool s (Foldable.any (optionalDamageOffends . rewritten (DamageRewrite.PreventNext 2)) printed) "the same row as a countdown is rejected"
    Spec.assertBool s (Foldable.any (optionalDamageOffends . rewritten DamageRewrite.PreventRemovingShieldCounter) printed) "the same row removing a shield counter is rejected"
    Spec.assertBool s (Foldable.any (optionalDamageOffends . rewritten (DamageRewrite.PreventRemovingCounters CounterKind.PlusOnePlusOne)) printed) "the same row removing +1/+1 counters is rejected"
    Spec.assertBool s (Foldable.any (optionalDamageOffends . rewritten (DamageRewrite.PreventUpTo CeilingSpan.AcrossRecipients Nothing (Quantity.Type.Literal 1))) printed) "the same row spanning recipients is rejected"
    Spec.assertBool s (Foldable.any (optionalDamageOffends . rewritten (DamageRewrite.PreventUpTo CeilingSpan.EachRecipient (Just 1) (Quantity.Type.Literal 3))) printed) "and the same row drawing its ceiling is rejected"
  -- CR 614.1a: a token row has to DO something. See idleTokenRowOffends.
  Spec.it s "no card prints a token replacement that neither scales, appends nor takes control" $ do
    let offenders = fmap fst (filter (Foldable.any (Foldable.any idleTokenRowOffends . CardSpec.surveyedReplacementEffects) . snd) pool)
    -- Guards against a vacuous sweep: Doubling Season, Queen Allenal of
    -- Ruadach, Quina, Qu Gourmet and Case of the Pilfered Proof print token
    -- rows.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any isTokenR . CardSpec.surveyedReplacementEffects) . snd) pool) "the pool has a card printing a token replacement"
    Spec.assertEqWith s "and every one of them scales, appends or takes control" (fmap (S.nameOf . Printing.card) offenders) []
  -- The rejecting direction, proven against Queen Allenal rather than a card
  -- file, exactly as the rider lint above is.
  Spec.it s "the lint itself catches a token row that does nothing" $ do
    queen <- S.printingOf s registry "Queen Allenal of Ruadach"
    let printed = CardSpec.cardReplacementEffects (S.combinedFace queen)
        idle replacement = case replacement of
          ReplacementEffect.TokenR (TokenR.MkTokenR tokenPattern _ _ underYourControl optional) -> ReplacementEffect.TokenR (TokenR.MkTokenR tokenPattern Nothing Nothing underYourControl optional)
          other -> other
    Spec.assertBool s (Foldable.any isTokenR printed) "setup: the Queen prints a token row"
    Spec.assertBool s (not (Foldable.any idleTokenRowOffends printed)) "the real Queen appends a Soldier"
    Spec.assertBool s (Foldable.any (idleTokenRowOffends . idle) printed) "and the same row with the Soldier dropped is rejected"
    let running replacement = case replacement of
          ReplacementEffect.TokenR (TokenR.MkTokenR tokenPattern _ _ _ optional) -> ReplacementEffect.TokenR (TokenR.MkTokenR tokenPattern (Just (Scaling.Multiply 2)) (Just (TokenPlus.RunEffects 0 Seq.empty)) False optional)
          _ -> replacement
    Spec.assertBool s (Foldable.any (idleTokenRowOffends . running) printed) "and one scaling the tokens it runs effects in place of is rejected"
  -- CR 707.9b: a delayed ability's "this ability" is the one that created it,
  -- and Projection.View's LoseThisAbility arm looks for that among the
  -- replacements alone.
  Spec.it s "no card's triggered or activated ability arms a delayed ability whose copy lacks this ability" $ do
    let lacking effect = Const.getConst (Children.effectChildren Children.effectLeaves {Children.onEffect = Const.Const . lacking, Children.onCopyException = \_ exception -> Const.Const (Monad.guard (exception == CopyException.LoseThisAbility) :: [()])} effect)
        offends face =
          let named = Map.keysSet (Map.filter (Foldable.any (not . Foldable.null . lacking) . Modal.allEffects . TriggeredAbility.modal) (Face.delayedAbilities face))
              modals = fmap TriggeredAbility.modal (Face.triggeredAbilities face) <> fmap ActivatedAbility.modal (Face.activatedAbilities face)
           in Foldable.any (Foldable.any (Foldable.any (flip Set.member named . ArmDelayedTrigger.name) . Referent.armsOf) . Modal.allEffects) modals
    ps <- S.allPrintings s corpus
    lotus <- S.printingOf s registry "Mirrored Lotus"
    let face = S.combinedFace lotus
        arming = Effect.ArmDelayedTrigger (ArmDelayedTrigger.MkArmDelayedTrigger (AbilityName.MkAbilityName (Text.pack "reflect")) Onset.Immediately Nothing Nothing Nothing)
        armed = Identity.runIdentity . Children.modalChildren Children.modalLeaves {Children.modalEffect = const (Identity.Identity arming)}
        doctored = face {Face.activatedAbilities = fmap (\ability -> ability {ActivatedAbility.modal = armed (ActivatedAbility.modal ability)}) (Face.activatedAbilities face)}
    Spec.assertBool s (offends doctored) "the Lotus arming reflect from its mana ability is rejected"
    Spec.assertEqWith s "and no card does" (fmap (S.nameOf . Printing.card) (filter (CardSpec.anyFace offends . Printing.card) ps)) []
  -- CR 701.24a: the shuffle rider randomizes a library, so the redirect carrying
  -- it has to name one. See shufflingOutsideLibraryOffends.
  Spec.it s "no card shuffles a redirect that does not send the card into a library" $ do
    let offenders = fmap fst (filter (Foldable.any (Foldable.any shufflingOutsideLibraryOffends . CardSpec.surveyedReplacementEffects) . snd) pool)
    -- Guards against a vacuous sweep: Nexus of Fate is the card that prints a
    -- zone-change rider at all.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any hasZoneChangeRider . CardSpec.surveyedReplacementEffects) . snd) pool) "the pool has a card printing a CR 701.20 or CR 701.24 rider on a redirect"
    Spec.assertEqWith s "and every shuffle among them lands in a library" (fmap (S.nameOf . Printing.card) offenders) []
  -- The rejecting direction, proven against Nexus of Fate rather than a card
  -- file, exactly as the pair above is.
  Spec.it s "the lint itself catches a shuffle rider on a redirect into another zone" $ do
    nexus <- S.printingOf s registry "Nexus of Fate"
    let printed = CardSpec.cardReplacementEffects (S.combinedFace nexus)
        toExile replacement = case replacement of
          ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR zoneChangePattern _ revealing shuffling position optional counters riders) -> ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR zoneChangePattern Zone.Exile revealing shuffling position optional counters riders)
          other -> other
    Spec.assertBool s (Foldable.any hasZoneChangeRider printed) "setup: the Nexus prints both riders to move"
    Spec.assertBool s (not (Foldable.any shufflingOutsideLibraryOffends printed)) "the real Nexus shuffles into a library"
    Spec.assertBool s (Foldable.any (shufflingOutsideLibraryOffends . toExile) printed) "and the same rider on a redirect to exile is rejected"
  -- CR 615.1: a prevention shield surrounds "whatever it's affecting", and every
  -- field saying what that is is separately optional, so the schema cannot ask for
  -- one of them and only this rejects a shield saying nothing at all. See
  -- shieldNamingNothingOffends.
  Spec.it s "no card authors a prevention shield that names nothing to shield" $ do
    let offenders = fmap fst (filter (Foldable.any (Foldable.any shieldNamingNothingOffends . CardSpec.surveyedResolutionEffects) . snd) pool)
    -- Guards against a vacuous sweep: with no prevention shield in the pool at
    -- all this would pass whatever a card said. Mending Hands prints the counted
    -- shield and Inkshield the unbounded one.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any isPreventionShield . CardSpec.surveyedResolutionEffects) . snd) pool) "the pool has a card printing a prevention shield"
    Spec.assertEqWith s "every shield says what it covers (CR 615.1)" (fmap (S.nameOf . Printing.card) offenders) []
  -- The rejecting direction, proven against real cards rather than a card file,
  -- exactly as the cases above are -- one per spelling of the covered side, since
  -- a lint reading only the ref would accept a stripped Divine Deflection and one
  -- reading only the description would accept a stripped Mending Hands.
  Spec.it s "the lint itself catches a prevention shield with its covered side stripped" $ do
    hands <- S.printingOf s registry "Mending Hands"
    deflection <- S.printingOf s registry "Divine Deflection"
    packLeader <- S.printingOf s registry "Pack Leader"
    dovin <- S.printingOf s registry "Dovin, Hand of Control"
    let strip effect = case effect of
          Effect.PreventNextDamage shield ->
            Effect.PreventNextDamage shield {PreventNextDamage.ref = Nothing, PreventNextDamage.whatRecipient = Nothing, PreventNextDamage.whoRecipient = Nothing}
          Effect.PreventAllDamage shield ->
            Effect.PreventAllDamage shield {PreventAllDamage.ref = Nothing, PreventAllDamage.whatRecipient = Nothing, PreventAllDamage.whoRecipient = Nothing}
          Effect.RedirectDamage redirect ->
            Effect.RedirectDamage redirect {RedirectDamage.from = Nothing, RedirectDamage.whatRecipient = Nothing, RedirectDamage.whoRecipient = Nothing}
          Effect.NextDamageInstance shield ->
            Effect.NextDamageInstance shield {NextDamageInstance.ref = Nothing, NextDamageInstance.whatRecipient = Nothing, NextDamageInstance.whoRecipient = Nothing}
          other -> other
        shieldsOf = filter isPreventionShield . CardSpec.cardResolutionEffects . S.combinedFace
    Spec.assertBool s (not (Foldable.any shieldNamingNothingOffends (shieldsOf hands))) "the real Mending Hands names its recipient"
    Spec.assertBool s (Foldable.any (shieldNamingNothingOffends . strip) (shieldsOf hands)) "and the same shield with that name removed is rejected"
    Spec.assertBool s (not (Foldable.any shieldNamingNothingOffends (shieldsOf deflection))) "the real Divine Deflection describes its recipients instead"
    Spec.assertBool s (Foldable.any (shieldNamingNothingOffends . strip) (shieldsOf deflection)) "and the same shield with that description removed is rejected"
    Spec.assertBool s (not (Foldable.any shieldNamingNothingOffends (shieldsOf packLeader))) "the real Pack Leader describes the recipients of an unbounded shield"
    Spec.assertBool s (Foldable.any (shieldNamingNothingOffends . strip) (shieldsOf packLeader)) "and the same shield with that description removed is rejected"
    -- CR 614.9's redirection, both spellings of its covered side.
    carom <- S.printingOf s registry "Carom"
    harmsWay <- S.printingOf s registry "Harm's Way"
    Spec.assertBool s (not (Foldable.any shieldNamingNothingOffends (shieldsOf carom))) "the real Carom names the creature it redirects damage from"
    Spec.assertBool s (Foldable.any (shieldNamingNothingOffends . strip) (shieldsOf carom)) "and the same redirection with that name removed is rejected"
    Spec.assertBool s (not (Foldable.any shieldNamingNothingOffends (shieldsOf harmsWay))) "the real Harm's Way describes the recipients it covers"
    Spec.assertBool s (Foldable.any (shieldNamingNothingOffends . strip) (shieldsOf harmsWay)) "and the same redirection with that description removed is rejected"
    -- CR 615.8's one-instance shield, both spellings of its covered side.
    palm <- S.printingOf s registry "Deflecting Palm"
    shadowbane <- S.printingOf s registry "Shadowbane"
    Spec.assertBool s (not (Foldable.any shieldNamingNothingOffends (shieldsOf palm))) "the real Deflecting Palm names its recipient"
    Spec.assertBool s (Foldable.any (shieldNamingNothingOffends . strip) (shieldsOf palm)) "and the same one-instance shield with that name removed is rejected"
    Spec.assertBool s (not (Foldable.any shieldNamingNothingOffends (shieldsOf shadowbane))) "the real Shadowbane describes its recipients instead"
    Spec.assertBool s (Foldable.any (shieldNamingNothingOffends . strip) (shieldsOf shadowbane)) "and the same one-instance shield with that description removed is rejected"
    -- The by-direction shield names a SOURCE rather than a recipient, which the
    -- lint accepts: a shield covering everyone still says what it covers.
    Spec.assertBool s (Foldable.any isByDirectionShield (shieldsOf dovin)) "setup: Dovin prints a by-direction shield"
    Spec.assertBool s (not (Foldable.any shieldNamingNothingOffends (shieldsOf dovin))) "and naming only the source it watches is accepted"
    Spec.assertEqWith s "while stripping that name rejects both of Dovin's shields" (Foldable.length (filter (shieldNamingNothingOffends . strip) (shieldsOf dovin))) (2 :: Int)
    -- CR 609.7a's chosen source is the fourth spelling: Pay No Heed names no
    -- recipient at all and is accepted, where the same shield with that choice
    -- removed says nothing about either end of the damage event and is rejected.
    payNoHeed <- S.printingOf s registry "Pay No Heed"
    let unchoose effect = case effect of
          Effect.PreventAllDamage shield -> Effect.PreventAllDamage shield {PreventAllDamage.chosenSource = Nothing}
          other -> other
    Spec.assertBool s (not (Foldable.any shieldNamingNothingOffends (shieldsOf payNoHeed))) "the real Pay No Heed names only the source of your choice"
    Spec.assertBool s (Foldable.any (shieldNamingNothingOffends . unchoose) (shieldsOf payNoHeed)) "and the same shield with that choice removed is rejected"
    -- The cell the lint reads `direction` for: beside DealtBy the description is
    -- the OTHER end of the damage event rather than a second spelling of the
    -- covered side, and Parun.Engine.Resolve's by-direction branch folds over the
    -- ids the ref named, so describing recipients does not save a shield naming
    -- no source. Dovin's other shield is DealtTo, where the same rewrite IS a
    -- covered side, so `any` is what distinguishes the two.
    let describeOnly effect = case effect of
          Effect.PreventAllDamage shield ->
            Effect.PreventAllDamage shield {PreventAllDamage.ref = Nothing, PreventAllDamage.whatRecipient = Just (Filter.Type.And [])}
          other -> other
    Spec.assertBool s (Foldable.any (shieldNamingNothingOffends . describeOnly) (shieldsOf dovin)) "and a by-direction shield describing recipients but naming no source is rejected"
    -- The legal neighbour that same arm must still accept: a by-direction shield
    -- writing BOTH ends, which is the shape Resolve installs one narrowed row per
    -- named source for.
    muzzle <- S.printingOf s registry "Synthetic Selective Muzzle"
    Spec.assertBool s (Foldable.any isByDirectionShield (shieldsOf muzzle)) "setup: the Muzzle prints a by-direction shield describing its recipients"
    Spec.assertBool s (not (Foldable.any shieldNamingNothingOffends (shieldsOf muzzle))) "and naming a source beside that description is accepted"
    -- The same cell on CR 614.9's redirection: Mirror Strike keeps its "to you"
    -- once its source is stripped, and still installs nothing.
    mirrorStrike <- S.printingOf s registry "Mirror Strike"
    let unsource effect = case effect of
          Effect.RedirectDamage redirect -> Effect.RedirectDamage redirect {RedirectDamage.from = Nothing}
          other -> other
    Spec.assertBool s (Foldable.any isByDirectionShield (shieldsOf mirrorStrike)) "setup: Mirror Strike prints a by-direction redirection"
    Spec.assertBool s (not (Foldable.any shieldNamingNothingOffends (shieldsOf mirrorStrike))) "and naming its source beside \"to you\" is accepted"
    Spec.assertBool s (Foldable.any (shieldNamingNothingOffends . unsource) (shieldsOf mirrorStrike)) "while the same redirection describing you but naming no source is rejected"
  -- The same shape one axis over, and the thing that makes
  -- Parun.Engine.PlayerEffect.unpreventable's board fold EXACT rather than
  -- approximate. See unpreventableScopeOffends.
  Spec.it s "no card narrows CR 615.12's \"damage can't be prevented\" by player" $ do
    let offenders = fmap fst (filter (Foldable.any (Foldable.any (uncurry unpreventableScopeOffends) . cardPlayerScopes) . snd) pool)
    -- Guards against a vacuous sweep: with no such effect in the pool at all
    -- this would pass whatever the classification said. Spider-Punk is the card
    -- that prints one.
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any (isUnpreventable . snd) . cardPlayerScopes) . snd) pool) "the pool has a card printing unpreventable damage"
    Spec.assertEqWith s "CR 615.12 names no player, so its carrier is scoped to every player" (fmap (S.nameOf . Printing.card) offenders) []
  -- Parun.Engine.Resolve.Effect's land offers play a land with madness without
  -- paying; Madlands' {0} is nothing to pay.
  Spec.it s "no land has a madness cost but {0}" $ do
    let free = KeywordCost.Stated (Cost.Type.MkCost (Just (ManaCost.MkManaCost [])) [])
        dearer cost keyword = case keyword of
          Keyword.Madness stated -> stated /= cost
          _ -> False
        offends cost surveyed =
          let face = CardSpec.ownFace surveyed
           in Set.member CardType.Land (TypeLine.types (Face.typeLine face)) && Foldable.any (dearer cost) (Face.keywordSet face)
    Spec.assertBool s (Foldable.any (Foldable.any (offends (KeywordCost.ManaCostReducedBy (ManaCost.MkManaCost []))) . snd) pool) "setup: Madlands is a land with madness"
    Spec.assertEqWith s "played without paying" (fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any (offends free) . snd) pool)) []
  -- Parun.Engine.Cast.landPlayCost asks for a land's mana cost whenever it has
  -- one, and CR 202.1b gives a land none rather than {0}.
  Spec.it s "no land has an empty mana cost" $ do
    let offends face = Set.member CardType.Land (TypeLine.types (Face.typeLine face)) && Face.manaCost face == Just (ManaCost.MkManaCost [])
        offenders = filter (CardSpec.anySurveyedOrMinted (offends . CardSpec.ownFace) . snd) pool
    forest <- S.printingOf s registry "Forest"
    Spec.assertBool s (offends (S.combinedFace forest) {Face.manaCost = Just (ManaCost.MkManaCost [])}) "the lint rejects a Forest that costs {0}"
    Spec.assertEqWith s "none costs {0} to play" (fmap (S.nameOf . Printing.card . fst) offenders) []
  -- See devotionIncreaseOffends; Altar of the Pantheon is the card that
  -- prints one, and rescoped to every player it is what the lint rejects.
  Spec.it s "no card authors a devotion increase Parun.Engine.Devotion cannot read" $ do
    let offenders = fmap fst (filter (Foldable.any devotionIncreaseOffends . snd) pool)
    altar <- S.printingOf s registry "Altar of the Pantheon"
    let card = S.combinedFace altar
        widen ability = ability {PlayerStaticAbility.scope = PlayerScope.Related PlayerRelation.AnyPlayer}
        widened = card {Face.playerAbilities = fmap widen (Face.playerAbilities card)}
    Spec.assertBool s (Foldable.any (isDevotionIncrease . PlayerStaticAbility.effect) (Face.playerAbilities card)) "setup: Altar of the Pantheon prints a devotion increase"
    Spec.assertBool s (devotionIncreaseOffends widened) "the lint rejects Altar rescoped to every player"
    Spec.assertEqWith s "CR 700.5a: every devotion increase is printed, yours and unconditional" (fmap (S.nameOf . Printing.card) offenders) []
  -- Unprinted: "every player but you and those players" with several seats
  -- named. Parun.Engine.Resolve.Arms.Objects.affectPlayers bakes one AllBut
  -- row per seat, and Parun.Engine.PlayerEffect.applies reads each row alone,
  -- so each excepted seat is caught by another's row. Choose Your Champion's
  -- "only you and the chosen player" names one.
  Spec.it s "no card excepts several seats from a stored player effect" $ do
    let offends face = Foldable.any (allButOffends . fst) (cardPlayerScopes face)
        offenders = fmap fst (filter (Foldable.any offends . snd) pool)
    Spec.assertEqWith s "an AllBut reference names at most one seat" (fmap (S.nameOf . Printing.card) offenders) []
    champion <- S.printingOf s registry "Choose Your Champion"
    let scopes = fmap fst (CardSpec.overFaces cardPlayerScopes (Printing.card champion))
        isAllBut scope = case scope of
          AffectedPlayers.AllBut _ -> True
          _ -> False
        plural scope = case scope of
          AffectedPlayers.AllBut (PlayerRef.InSlot slot) -> AffectedPlayers.AllBut (PlayerRef.EachInSlot slot)
          other -> other
    Spec.assertBool s (Foldable.any isAllBut scopes) "setup: Choose Your Champion stores an AllBut player effect"
    Spec.assertBool s (not (Foldable.any allButOffends scopes)) "its one chosen player is accepted"
    Spec.assertBool s (Foldable.any (allButOffends . plural) scopes) "and the same effect excepting every player its slot names is rejected"
  -- Unprinted: a WinsOnceGone on a static ability or over a class of players,
  -- which would need its awaited players read live: only a resolution's row
  -- over named players has them fixed
  -- (Parun.Engine.Resolve.Arms.Objects.affectPlayers).
  Spec.it s "no card waits for a win but over named players" $ do
    let offenders = fmap fst (filter (Foldable.any (Foldable.any winOffends . cardPlayerScopes) . snd) pool)
    Spec.assertEqWith s "every win waited for is stored over named players" (fmap (S.nameOf . Printing.card) offenders) []
    teamUp <- S.printingOf s registry "Team-Up!"
    let scopes = CardSpec.overFaces cardPlayerScopes (Printing.card teamUp)
        waits = filter (\(_, effect) -> case effect of PlayerEffect.WinsOnceGone _ -> True; _ -> False) scopes
        rescoped = fmap (\(_, effect) -> (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer), effect)) waits
    Spec.assertBool s (not (Foldable.null waits)) "setup: Team-Up! waits for a win"
    Spec.assertBool s (not (Foldable.any winOffends scopes)) "its named players are accepted"
    Spec.assertBool s (Foldable.any winOffends rescoped) "and the same effect over a class is rejected"
  -- Unprinted: a Shows grant narrowed by a Filter over anything but a hand,
  -- which Parun.Engine.Visibility.revealedTop would read unnarrowed.
  Spec.it s "no card narrows a shown top card or face-down creature by a Filter" $ do
    let offends face = Foldable.any (showsOffends . snd) (cardPlayerScopes face)
        offenders = fmap fst (filter (Foldable.any offends . snd) pool)
    Spec.assertEqWith s "only a hand grant carries a matching Filter" (fmap (S.nameOf . Printing.card) offenders) []
    phoenix <- S.printingOf s registry "Firestorm Phoenix"
    let effects = fmap snd (CardSpec.overFaces cardPlayerScopes (Printing.card phoenix))
        narrowed = Maybe.isJust . shownMatching
        retarget effect = case effect of
          PlayerEffect.Shows grant -> PlayerEffect.Shows grant {Shows.cards = ShownCards.TopOfLibrary}
          other -> other
    Spec.assertBool s (Foldable.any narrowed effects) "setup: Firestorm Phoenix stores a narrowed Shows grant"
    Spec.assertBool s (not (Foldable.any showsOffends effects)) "its hand grant is accepted"
    Spec.assertBool s (Foldable.any (showsOffends . retarget) effects) "and the same grant over the top of a library is rejected"
  -- The rejecting direction, proven against Spider-Punk rescoped rather than
  -- against a card file, exactly as the two cases above are.
  Spec.it s "the lint itself catches a narrowed unpreventable-damage carrier" $ do
    spiderPunk <- S.printingOf s registry "Spider-Punk"
    let card = S.combinedFace spiderPunk
        narrow ability = ability {PlayerStaticAbility.scope = PlayerScope.Related PlayerRelation.You}
        narrowed = card {Face.playerAbilities = fmap narrow (Face.playerAbilities card)}
        offends face = Foldable.any (uncurry unpreventableScopeOffends) (cardPlayerScopes face)
    Spec.assertBool s (not (offends card)) "the real Spider-Punk names nobody and is accepted"
    Spec.assertBool s (offends narrowed) "and the same card scoped to its controller is rejected"
    -- The ban is CR 615.12's alone: rescoping does not condemn a card whose
    -- effects are all asked about a player. Prowling Serpopard is the printing
    -- that legitimately says PlayerScope.Related You.
    serpopard <- S.printingOf s registry "Prowling Serpopard"
    Spec.assertBool s (not (offends (S.combinedFace serpopard))) "a You-scoped countering prohibition is accepted"
    -- And the STORED carrier, which Lava Burst really does pair with CR 615.12:
    -- restated onto Silence's own Effect.AffectPlayers here, so the rejecting
    -- direction is proven on a card whose scope is NOT AnyPlayer to begin with.
    silence <- S.printingOf s registry "Silence"
    let unpreventable effect = case effect of
          Effect.AffectPlayers (AffectPlayers.MkAffectPlayers duration scope _) -> Effect.AffectPlayers (AffectPlayers.MkAffectPlayers duration scope (PlayerEffect.DamageCantBePrevented anyDamage))
          other -> other
        widen effect = case effect of
          Effect.AffectPlayers (AffectPlayers.MkAffectPlayers duration _ playerEffect) -> Effect.AffectPlayers (AffectPlayers.MkAffectPlayers duration (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer)) playerEffect)
          other -> other
        overSpell f face =
          face
            { Face.spell =
                (Face.spell face)
                  { Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap (\c -> c {Clause.effects = fmap f (Clause.effects c)}) (Mode.clauses mode)}) (Modal.modes (Face.spell face))
                  }
            }
        silenced = S.combinedFace silence
    Spec.assertBool s (not (offends silenced)) "the real Silence, whose stored effect is scoped to its opponents, is accepted"
    Spec.assertBool s (offends (overSpell unpreventable silenced)) "a stored CR 615.12 effect scoped to opponents is rejected"
    Spec.assertBool s (not (offends (overSpell (widen . unpreventable) silenced))) "and the same stored effect scoped to every player is accepted"
  -- CR 508.1h: Parun.Engine.AttackCost.costsOn binds the taxed attacker for a
  -- counted share (Nils, Discipline Enforcer's "that creature"), and
  -- Parun.Engine.BlockCost.costsOn binds nothing. See combatShareSlotOffends.
  Spec.it s "a combat cost's counted share aims only at the slot its frame binds" $ do
    let offenders = fmap fst (filter (CardSpec.anySurveyedOrMinted (Foldable.any combatShareSlotOffends . combatShareSlots) . snd) pool)
    Spec.assertEqWith s "no counted share aims at a slot nothing binds" (fmap (S.nameOf . Printing.card) offenders) []
    nils <- S.printingOf s registry "Nils, Discipline Enforcer"
    myr <- S.printingOf s registry "Myr Prototype"
    let card = S.combinedFace nils
        offends face = Foldable.any combatShareSlotOffends (combatShareSlots face)
        reaim slot cost = case AttackCost.perAttacker cost of
          PerCreature.Counted (Quantity.Type.AgainstSlot (AgainstSlot.MkAgainstSlot _ inner)) ->
            cost {AttackCost.perAttacker = PerCreature.Counted (Quantity.Type.AgainstSlot (AgainstSlot.MkAgainstSlot slot inner))}
          _ -> cost
        -- Myr Prototype's cost to block, its share swapped for Nils'.
        asBlock cost = fmap (\b -> b {BlockCost.perBlocker = AttackCost.perAttacker cost}) (Face.blockCosts (S.combinedFace myr))
    Spec.assertEqWith s "Nils' share aims at the taxed attacker" (combatShareSlots card) [(True, Set.singleton Binding.attackingCreature)]
    Spec.assertBool s (not (offends card)) "the real Nils is accepted"
    Spec.assertBool s (offends card {Face.attackCosts = fmap (reaim Binding.blockingCreature) (Face.attackCosts card)}) "a cost to attack aimed at another slot is rejected"
    Spec.assertBool s (offends card {Face.attackCosts = [], Face.blockCosts = Foldable.concatMap asBlock (Face.attackCosts card)}) "the same share on a cost to block is rejected"
  -- The pattern axis of the same carrier, and engineOnlyOffends' twin: a card
  -- may narrow CR 615.12 by kind or by source, and may not name the RECIPIENT,
  -- which only Resolve can bake. See unpreventablePatternOffends.
  Spec.it s "no card authors a recipient into CR 615.12's damage pattern" $ do
    ps <- S.allPrintings s corpus
    let patterns = Foldable.concatMap (CardSpec.overFaces (fmap snd . cardPlayerScopes) . Printing.card) ps
        offenders = fmap fst (filter (Foldable.any (Foldable.any (unpreventablePatternOffends . snd) . cardPlayerScopes) . snd) pool)
    -- The non-vacuity guard, and the guard that the AUTHORABLE axes really are
    -- authored: Spider-Punk narrows nothing and Excruciator writes
    -- Filter.IsSource, so the sweep has both a permissive and a narrowed pattern
    -- to look at.
    Spec.assertBool s (Foldable.any isUnpreventable patterns) "the pool has a card printing unpreventable damage"
    Spec.assertBool s (Foldable.elem (PlayerEffect.DamageCantBePrevented anyDamage) patterns) "Spider-Punk's pattern narrows nothing"
    Spec.assertBool s (Foldable.elem (PlayerEffect.DamageCantBePrevented anyDamage {DamagePattern.whatSource = Filter.Type.IsSource}) patterns) "Excruciator's names its own source"
    Spec.assertEqWith s "CR 615.7's recipient is baked, never printed" (fmap (S.nameOf . Printing.card) offenders) []
  -- The rejecting direction, proven against Excruciator restated rather than
  -- against a card file, exactly as the cases above are.
  Spec.it s "the lint itself catches a printed recipient on CR 615.12" $ do
    excruciator <- S.printingOf s registry "Excruciator"
    let card = S.combinedFace excruciator
        bake playerEffect = case playerEffect of
          PlayerEffect.DamageCantBePrevented pattern_ ->
            PlayerEffect.DamageCantBePrevented pattern_ {DamagePattern.whichRecipient = Just (Recipient.ToPlayer S.alice)}
          other -> other
        restate f ability = ability {PlayerStaticAbility.effect = f (PlayerStaticAbility.effect ability)}
        over f = card {Face.playerAbilities = fmap (restate f) (Face.playerAbilities card)}
        offends face = Foldable.any (unpreventablePatternOffends . snd) (cardPlayerScopes face)
        kind playerEffect = case playerEffect of
          PlayerEffect.DamageCantBePrevented pattern_ ->
            PlayerEffect.DamageCantBePrevented pattern_ {DamagePattern.whichKind = Just DamageKind.Combat}
          other -> other
        who rel playerEffect = case playerEffect of
          PlayerEffect.DamageCantBePrevented pattern_ ->
            PlayerEffect.DamageCantBePrevented pattern_ {DamagePattern.whoRecipient = Just rel}
          other -> other
    Spec.assertBool s (not (offends card)) "the real Excruciator names a source and no recipient, and is accepted"
    Spec.assertBool s (offends (over bake)) "and the same clause naming a shielded player is rejected"
    Spec.assertBool s (offends (over (who (ControllerRelation.Among (Set.singleton S.alice))))) "and the same clause naming its player half by id is rejected"
    Spec.assertBool s (offends (over (who (ControllerRelation.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer")))))) "and the same clause naming its player half by slot is rejected"
    Spec.assertBool s (not (offends (over (who (ControllerRelation.Related PlayerRelation.You))))) "and the same clause naming its player half as you is accepted"
    -- Frenzied Baloth's axis, which is authorable and must stay so: narrowing by
    -- KIND is not what this lint bans.
    Spec.assertBool s (not (offends (over kind))) "narrowing the same clause to combat damage is accepted"
  -- A PRINTED static ability has no slots at all (see printedPlayerScope), so a
  -- DamagePattern.boundRecipient on one would name something nothing ever fills
  -- and the clause would quietly cover every recipient. Only a STORED clause
  -- can carry it (Whippoorwill). That such a slot is DECLARED by its own
  -- ability is the dataflow sweep's to check.
  --
  -- Read through Parun.Engine.PlayerEffect.boundRecipientSlots, so a future arm
  -- carrying a DamagePattern is swept once that traversal grows an arm for it.
  --
  -- So too for a printed static replacement row; a stored one (Effect.Replace) can
  -- carry it (Tornellan Protector).
  Spec.it s "no printed static ability names a recipient slot on a damage pattern" $ do
    ps <- S.allPrintings s corpus
    let printedSlots = Foldable.concatMap (CardSpec.overFaces (Foldable.concatMap (PlayerEffect.Engine.boundRecipientSlots . PlayerStaticAbility.effect) . Face.playerAbilities) . Printing.card) ps
        storedSlots = Foldable.concatMap (CardSpec.overFaces (Foldable.concatMap (PlayerEffect.Engine.boundRecipientSlots . snd) . Maybe.mapMaybe storedPlayerScope . CardSpec.cardResolutionEffects) . Printing.card) ps
    -- The non-vacuity guard: Whippoorwill really does write one, on the carrier
    -- that can read it.
    Spec.assertBool s (Foldable.elem (SlotName.MkSlotName (Text.pack "target")) storedSlots) "Whippoorwill's stored clause names its target slot"
    Spec.assertEqWith s "a static ability has no slot to name" printedSlots []
    let rowSlots replacement = case replacement of
          ReplacementEffect.DamageR r -> Maybe.maybeToList (DamagePattern.boundRecipient (DamageR.matching r))
          _ -> []
    Spec.assertEqWith s "nor has a static replacement row" (Foldable.concatMap (CardSpec.overFaces (Foldable.concatMap (rowSlots . PrintedReplacement.effect) . Face.replacementEffects) . Printing.card) ps) []
  -- CR 205.1 gives a card at least one card type and CR 205.2c a token; an
  -- EMBLEM is the one face with none (CR 114.3, 114.5), and Item Crate's four
  -- items, whose text gives them a name and an ability alone (CR 111.3).
  --
  -- A lint rather than a codec rule, because the wire cannot tell the three
  -- apart: Parun.Codec.Face decodes an absent `typeLine` as the empty one for
  -- the emblem's sake. Parun.Codec.TypeLine still rejects a type line that is
  -- PRESENT and empty.
  Spec.it s "CR 205.1 / 114.3 only an emblem's face and Item Crate's tokens have no card type" $ do
    ps <- S.allPrintings s corpus
    let typeless c = Set.null (TypeLine.types (Face.typeLine c))
        items = fmap (CardName.MkCardName . Text.pack) ["Banana", "Shell", "Star", "Best Shell"]
        mayLack kind face = kind == CardSpec.MintedEmblem || (kind == CardSpec.MintedToken && Foldable.elem (Face.name face) items && typeless face)
        offends card =
          let printed = NonEmpty.toList (Card.Type.faces card)
              minted = Foldable.concatMap CardSpec.mintedFacesTagged printed
           in Foldable.any typeless printed
                || Foldable.any (\(kind, face) -> typeless face /= mayLack kind face) minted
        offenders = filter (offends . Printing.card) ps
    Spec.assertEqWith s "only an emblem or an item is typeless" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 306.5 / 306.5a: a planeswalker without a printed loyalty has nothing for
  -- CR 306.5b's intrinsic replacement to place and would be buried by CR 704.5i
  -- as it entered; a non-planeswalker with one carries a number no rule reads.
  -- Projection.intrinsicReplacementsOf leans on both directions.
  --
  -- Two back faces alone print no loyalty (MTGJSON, 2026-12-23): each keeps its
  -- counters as it transforms, and a copy of one enters with none. Personal
  -- Decoy's * and Dungeon Master's 1d4+1 are entry replacements of their own.
  Spec.it s "a face is a planeswalker iff it has a printed loyalty, two back faces and two printed otherwise aside" $ do
    ps <- S.allPrintings s corpus
    let isPlaneswalker c = Set.member CardType.Planeswalker (TypeLine.types (Face.typeLine c))
        offends c = isPlaneswalker c /= Maybe.isJust (Face.loyalty c)
        offenders = Foldable.concatMap (filter offends . NonEmpty.toList . Card.Type.faces . Printing.card) ps
    Spec.assertEqWith
      s
      "planeswalker iff loyalty"
      (Set.fromList (fmap Face.name offenders))
      (Set.fromList (fmap (CardName.MkCardName . Text.pack) ["Arlinn, Embraced by the Moon", "Dungeon Master", "Garruk, the Veil-Cursed", "Personal Decoy"]))
  -- CR 313.6 / 313.7: the same biconditional again, and the tightest of the
  -- family, since rule 313.6 and rule 313.7 each say "each vanguard card has" one
  -- of these. A vanguard without them has no number for CR 902.4 and CR 902.5 to
  -- read; a non-vanguard with them carries two numbers no rule reads, since only
  -- rule 902 consults them and only of a card in the command zone (CR 313.2).
  Spec.it s "a card is a vanguard iff it has printed modifiers" $ do
    ps <- S.allPrintings s corpus
    let isVanguard c = Set.member CardType.Vanguard (TypeLine.types (Face.typeLine c))
        offends c = isVanguard c /= Maybe.isJust (Face.vanguard c)
        offenders = filter (CardSpec.anyFace offends . Printing.card) ps
    Spec.assertEqWith s "vanguard iff modifiers" (fmap (S.nameOf . Printing.card) offenders) []
  -- Parun.Engine.Setup.takeGameStartActions performs a vanguard's or a
  -- conspiracy's Face.gameStartActions (CR 902.7, 315.5a) without reading its
  -- HandAction.condition, and a commander's where its condition holds. Any other
  -- card's are Mulligan.deckActions' to offer from the deck, until the card has
  -- left it.
  Spec.it s "only a vanguard, a conspiracy or a commander acts as the game begins without leaving the deck" $ do
    ps <- S.allPrintings s corpus
    let leavesDeck =
          Foldable.any
            ( \effect -> case effect of
                Effect.MoveToZone move -> MoveToZone.ref move == ObjectRef.InSlot Binding.triggerSource && MoveToZone.zone move /= Zone.Library
                _ -> False
            )
            . HandAction.effects
        -- "If this creature is your commander."
        itsCommander =
          Condition.Compares
            Compares.MkCompares
              { Compares.measured =
                  Quantity.Type.Count
                    Count.Type.MkCount
                      { Count.Type.scope = Scope.InZone InZone.MkInZone {InZone.zone = Zone.Command, InZone.player = PlayerRef.Relative PlayerRelation.AnyPlayer},
                        Count.Type.filter = Filter.Type.And [Filter.Type.IsSource, Filter.Type.IsCommander],
                        Count.Type.aggregation = Aggregation.Members
                      },
                Compares.comparison = Comparison.AtLeast,
                Compares.threshold = Quantity.Type.Literal 1
              }
        admitted c action = case HandAction.condition action of
          _ | not (Set.disjoint (Set.fromList [CardType.Vanguard, CardType.Conspiracy]) (TypeLine.types (Face.typeLine c))) -> Maybe.isNothing (HandAction.condition action)
          Nothing -> leavesDeck action
          Just condition -> condition == itsCommander
        offends c = not (Foldable.all (admitted c) (Face.gameStartActions c))
        offenders = filter (CardSpec.anyFace offends . Printing.card) ps
    Spec.assertEqWith s "no other card in the pool acts as the game begins" (fmap (S.nameOf . Printing.card) offenders) []
    ogre <- S.combinedFace <$> S.printingOf s registry "Buried Ogre"
    Spec.assertBool s (not (Foldable.null (Face.gameStartActions ogre)) && not (offends ogre)) "the real Buried Ogre is accepted"
    avatar <- S.combinedFace <$> S.printingOf s registry "Elvish Champion Avatar"
    bears <- S.combinedFace <$> S.printingOf s registry "Grizzly Bears"
    Spec.assertBool s (not (offends avatar)) "the real Elvish Champion Avatar is accepted"
    Spec.assertBool s (offends bears {Face.gameStartActions = Face.gameStartActions avatar}) "Grizzly Bears printing it is rejected"
    caverns <- S.combinedFace <$> S.printingOf s registry "Gemstone Caverns"
    let gate = foldMap (Maybe.maybeToList . HandAction.condition) (Face.openingHandActions caverns)
    Spec.assertBool s (not (Foldable.null gate)) "Gemstone Caverns prints a gate"
    Spec.assertBool s (offends avatar {Face.gameStartActions = fmap (\action -> action {HandAction.condition = Maybe.listToMaybe gate}) (Face.gameStartActions avatar)}) "Gemstone Caverns' gate on it is rejected"
    general <- S.combinedFace <$> S.printingOf s registry "The Convincing General"
    Spec.assertBool s (not (Foldable.null (Face.gameStartActions general)) && not (offends general)) "the real The Convincing General is accepted"
    Spec.assertBool s (offends general {Face.gameStartActions = fmap (\action -> action {HandAction.condition = Nothing}) (Face.gameStartActions general)}) "without its condition it is rejected"
  -- CR 611.2c: the objects a resolving spell or ability modifies are fixed as
  -- its effect begins, which an ObjectRef.EachAnywhere's are not. In layer 4
  -- alone: a stored row granting an ability is read for its fixed set
  -- (Projection.View.grantedStaticAbilitiesOf).
  Spec.it s "CR 611.2c only a game-start action's type change reaches objects to come" $ do
    ps <- S.allPrintings s corpus
    let named c = CardSpec.surveyedAtoms (Text.pack "EachAnywhere") (CardSpec.survey c)
        live effect = case effect of
          Effect.ModifyTarget modify | ObjectRef.EachAnywhere _ <- ModifyTarget.ref modify -> Maybe.isNothing (ModifyTarget.each modify) && Projection.layer (ModifyTarget.modification modify) == Layer.Type
          _ -> False
        offends c = named c /= Foldable.length (filter live (Foldable.concatMap HandAction.effects (Face.gameStartActions c)))
        offenders = filter (CardSpec.anyFace offends . Printing.card) ps
    Spec.assertEqWith s "no other card names an object to come" (fmap (S.nameOf . Printing.card) offenders) []
    general <- S.combinedFace <$> S.printingOf s registry "The Convincing General"
    Spec.assertBool s (named general > 0) "the real The Convincing General names them"
    Spec.assertBool s (offends general {Face.gameStartActions = [], Face.openingHandActions = Face.gameStartActions general}) "an opening-hand action naming them is rejected"
  -- CR 116.2c: Parun.Engine.Performance.performable reads one off a face-up
  -- plane, a conspiracy or a permanent with a plane's abilities, and nothing
  -- counts how often one is taken.
  Spec.it s "only a plane or a conspiracy grants a special action of instructions" $ do
    ps <- S.allPrintings s corpus
    let grants c =
          not
            ( Foldable.null
                ( do
                    SpecialAction.Perform _ <- Face.specialActions c
                    pure ()
                )
            )
        counted c = not . Foldable.null $ do
          SpecialAction.Perform performance <- Face.specialActions c
          restriction <- Performance.restrictions performance
          Monad.guard $ case restriction of
            ActivationRestriction.TimesEver _ -> True
            ActivationRestriction.TimesEachTurn _ -> True
            _ -> False
        offends c = counted c || (grants c && Set.disjoint (Set.fromList [CardType.Plane, CardType.Conspiracy]) (TypeLine.types (Face.typeLine c)))
        offenders = filter (CardSpec.anyFace offends . Printing.card) ps
    Spec.assertEqWith s "no other card in the pool grants one" (fmap (S.nameOf . Printing.card) offenders) []
    gates <- S.combinedFace <$> S.printingOf s registry "Talon Gates"
    bears <- S.combinedFace <$> S.printingOf s registry "Grizzly Bears"
    Spec.assertBool s (grants gates && not (offends gates)) "the real Talon Gates is accepted"
    Spec.assertBool s (offends bears {Face.specialActions = Face.specialActions gates}) "Grizzly Bears granting it is rejected"
    let once action = case action of
          SpecialAction.Perform performance -> SpecialAction.Perform performance {Performance.restrictions = [ActivationRestriction.TimesEver 1]}
          _ -> action
    Spec.assertBool s (offends gates {Face.specialActions = fmap once (Face.specialActions gates)}) "Talon Gates granting it once is rejected"
  -- CR 311.2: Parun.Engine.Planechase.enteringCounters reads nothing else.
  Spec.it s "a plane enters with counters alone" $ do
    ps <- S.allPrintings s corpus
    let other row = case PrintedReplacement.effect row of
          ReplacementEffect.EntryR (EntryR.MkEntryR Filter.Type.IsSource rewrite) -> case rewrite of
            EntryRewrite.WithCounters _ -> False
            _ -> True
          _ -> False
        offends c = Set.member CardType.Plane (TypeLine.types (Face.typeLine c)) && Foldable.any other (Face.replacementEffects c)
        offenders = filter (CardSpec.anyFace offends . Printing.card) ps
        tapped = PrintedReplacement.MkPrintedReplacement Nothing (ReplacementEffect.EntryR (EntryR.MkEntryR Filter.Type.IsSource (EntryRewrite.EntersTapState TapState.Tapped))) Set.empty Nothing
    Spec.assertEqWith s "no plane in the pool says how else it enters" (fmap (S.nameOf . Printing.card) offenders) []
    plane <- S.combinedFace <$> S.printingOf s registry "No Way Out (Plane)"
    Spec.assertBool s (not (Foldable.null (Face.replacementEffects plane)) && not (offends plane)) "the real No Way Out is accepted"
    Spec.assertBool s (offends plane {Face.replacementEffects = [tapped]}) "No Way Out entering tapped is rejected"
  -- Parun.Engine.Motivate.motivateCost and Parun.Engine.EndEffect.priceOf charge
  -- the first cost they find.
  Spec.it s "no card has two motivate or two ransom costs" $ do
    ps <- S.allPrintings s corpus
    let keywordsOn = Map.keysSet . Face.keywords
        offends c = Foldable.any ((> 1) . Foldable.length) [KeywordEngine.motivateCosts (keywordsOn c), KeywordEngine.ransomCosts (keywordsOn c)]
        offenders = filter (CardSpec.anyFace offends . Printing.card) ps
        free = Cost.Type.MkCost (Just (ManaCost.MkManaCost [])) []
        also keyword c = c {Face.keywords = Map.insert keyword 1 (Face.keywords c)}
    Spec.assertEqWith s "no card in the pool has two" (fmap (S.nameOf . Printing.card) offenders) []
    goblin <- S.combinedFace <$> S.printingOf s registry "Lazier Goblin"
    squid <- S.combinedFace <$> S.printingOf s registry "Squidnapper"
    Spec.assertBool s (not (offends goblin || offends squid)) "the real Lazier Goblin and Squidnapper are accepted"
    Spec.assertBool s (offends (also (Keyword.Motivate free) goblin)) "a second motivate cost is rejected"
    Spec.assertBool s (offends (also (Keyword.Ransom free) squid)) "a second ransom is rejected"
  -- CR 310.4 / 210.1: a battle without a printed defense has nothing for CR
  -- 310.4b's intrinsic replacement to place; a non-battle with one carries a
  -- number no rule reads. Projection.intrinsicReplacementsOf leans on both
  -- directions.
  Spec.it s "a card is a battle iff it has a printed defense" $ do
    ps <- S.allPrintings s corpus
    let isBattle c = Set.member CardType.Battle (TypeLine.types (Face.typeLine c))
        offends c = isBattle c /= Maybe.isJust (Face.defense c)
        offenders = filter (CardSpec.anyFace offends . Printing.card) ps
    Spec.assertEqWith s "battle iff defense" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 309.4 / 309.1: the third biconditional, on the same terms. A dungeon
  -- without rooms has nowhere for CR 309.4a's venture marker to go; a non-dungeon
  -- with rooms carries a graph no rule reads, since CR 309.4's rooms are printed
  -- on dungeon cards and nowhere else.
  Spec.it s "a card is a dungeon iff it has rooms" $ do
    ps <- S.allPrintings s corpus
    let isDungeon c = Set.member CardType.Dungeon (TypeLine.types (Face.typeLine c))
        offends c = isDungeon c /= not (Seq.null (Face.rooms c))
        offenders = filter (CardSpec.anyFace offends . Printing.card) ps
    Spec.assertEqWith s "dungeon iff rooms" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 309.4 / 309.5a: every arrow points at a room this card actually has. An
  -- out-of-range exit would be offered by Prompt.ChooseRoom and then move the
  -- marker onto a room that does not exist, which no rule describes.
  Spec.it s "CR 309.4 every room's arrows point at rooms of the same card" $ do
    ps <- S.allPrintings s corpus
    let offends c =
          let rooms = Face.rooms c
              inRange e = RoomIndex.unwrap e < Natural.length rooms
           in not (Foldable.all (Foldable.all inRange . DungeonRoom.exits) rooms)
        offenders = filter (CardSpec.anyFace offends . Printing.card) ps
    Spec.assertEqWith s "arrows in range" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 309.6: the BOTTOMMOST room is where the dungeon ends, and
  -- Parun.Engine.Dungeon.isBottommost reads that off the position. This lint is
  -- what makes position and the absence of arrows agree: the last room has no
  -- arrows out of it, and no earlier room is a dead end the marker could never
  -- leave.
  Spec.it s "CR 309.6 a dungeon's last room is its only one with no arrows" $ do
    ps <- S.allPrintings s corpus
    let offends c = case Seq.viewr (Face.rooms c) of
          Seq.EmptyR -> False
          earlier :> lastRoom ->
            not (Set.null (DungeonRoom.exits lastRoom))
              || Foldable.any (Set.null . DungeonRoom.exits) earlier
        offenders = filter (CardSpec.anyFace offends . Printing.card) ps
    Spec.assertEqWith s "one dead end, and it is last" (fmap (S.nameOf . Printing.card) offenders) []
  -- Deliberately no biconditional pairing the creature card type with a printed
  -- power: a Vehicle prints one and is not a creature card (CR 208.3, 301.7a).
  -- What holds is CR 208.1's weaker pairing: the box holds two numbers or none.
  Spec.it s "CR 208.1 a card has a printed power iff it has a printed toughness" $ do
    ps <- S.allPrintings s corpus
    let offends c = Maybe.isJust (Face.power c) /= Maybe.isJust (Face.toughness c)
        offenders = filter (CardSpec.anyFace offends . Printing.card) ps
    Spec.assertEqWith s "power iff toughness" (fmap (S.nameOf . Printing.card) offenders) []
  -- A name belongs to one card, and to one of its faces, so a lookup by it is
  -- well-defined and so is referring to a face BY NAME (CR 709.4a,
  -- Parun.Engine.Card.faceNamed). A lazy registry parses only the files a
  -- lookup reaches and so cannot hold this for the whole corpus itself;
  -- Registry.ambiguities is the one statement of what a lookup refuses.
  Spec.it s "no two cards own one name" $ do
    let parsed = do
          (path, result) <- corpus
          card <- case result of Right card -> [card]; Left _ -> []
          pure (path, card)
        names = Set.fromList (fmap Registry.slugFor (Foldable.concatMap (fmap Face.name . NonEmpty.toList . Card.Type.faces . snd) parsed))
    -- The sibling lints' guard: a sweep that never sees a name beyond a file's
    -- own proves nothing about the names a lookup reaches only by fallback.
    Spec.assertBool s (Set.size names > Foldable.length corpus) "the pool has a card with more than one name"
    Spec.assertEqWith s "no name is owned by two cards" (Registry.ambiguities (Registry.claims parsed)) []
  -- An alternative face sharing a real card's name is that card's text again:
  -- a prepare spell reprinting it (Encouraging Aviator's Jump), which the
  -- registry leaves the name to the real card for (Parun.Registry.index). So is
  -- one sharing another card's alternative name and no card's own (Seed
  -- Suture, CR 723.4), which Parun.Interpreter.chosenCard answers with either
  -- card for. Held face for face, reminder text aside, so the copies cannot
  -- drift.
  Spec.it s "an alternative face named for a card restates that card" $ do
    let cards = do
          (_, result) <- corpus
          either (const []) pure result
        alternativesOf card = filter (\face -> Set.notMember (Face.name face) (Card.combinedNames card)) (NonEmpty.toList (Card.Type.faces card))
        -- A variant (Card.variant) leaves its name to the other card of it.
        owned = Map.fromList $ do
          card <- filter (Maybe.isNothing . Card.Type.variant) cards
          name <- Set.toList (Card.combinedNames card)
          face <- Maybe.maybeToList (Card.faceNamed name card)
          pure (name, face)
        held =
          Map.fromListWith
            (flip (<>))
            ( do
                card <- cards
                face <- alternativesOf card
                pure (Face.name face, [face])
            )
        shared = do
          (name, faces) <- Map.toList held
          case (Map.lookup name owned, faces) of
            (Just real, _) -> fmap (\face -> (face, real)) faces
            (Nothing, first : rest) -> fmap (\face -> (face, first)) rest
            (Nothing, []) -> []
        unprinted face = face {Face.oracleText = fmap (Text.strip . Text.Extra.withoutReminders) (Face.oracleText face)}
        offenders = fmap (\(alternative, _) -> Face.name alternative) (filter (\(alternative, real) -> unprinted alternative /= unprinted real) shared)
    Spec.assertBool s (Foldable.any (\y -> Map.member y owned) (Map.keys held)) "the pool has an alternative face named for a card"
    Spec.assertBool s (Foldable.any ((> 1) . Foldable.length) (Map.elems (Map.withoutKeys held (Map.keysSet owned)))) "and one two cards share"
    Spec.assertEqWith s "every such face restates its card" offenders []
  -- CR 710.1a with CR 710.1b: a flip card's frame has a top half and a bottom
  -- half, so a Flip card prints exactly two faces. Held over the pool rather
  -- than by construction, for the pairwise-distinct lint's reason -- a card file
  -- is data -- and it is what makes Parun.Engine.Card.flippedFace's empty-tail
  -- arm unreachable, where a one-faced Flip card would silently never flip.
  Spec.it s "CR 710.1 a flip card prints exactly two faces" $ do
    ps <- S.allPrintings s corpus
    let offends card = Card.Type.layout card == Layout.Flip && Foldable.length (Card.Type.faces card) /= 2
        offenders = filter (offends . Printing.card) ps
    Spec.assertBool s (Foldable.any ((== Layout.Flip) . Card.Type.layout . Printing.card) ps) "the pool has a flip card to lint"
    Spec.assertEqWith s "every flip card has two halves" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 723.1 with CR 723.2: a preparation card's frame has the card's own text
  -- box and one inset frame, so it prints exactly two faces. The flip lint's
  -- sentence one layout over, and it does the same job: it is what makes
  -- Parun.Engine.Card.prepareFace's empty-tail arm unreachable, where a one-faced
  -- preparation card would become prepared and mint nothing.
  Spec.it s "CR 723.1 a preparation card prints exactly two faces" $ do
    ps <- S.allPrintings s corpus
    let offends card = Card.Type.layout card == Layout.Preparation && Foldable.length (Card.Type.faces card) /= 2
        offenders = filter (offends . Printing.card) ps
    Spec.assertBool s (Foldable.any ((== Layout.Preparation) . Card.Type.layout . Printing.card) ps) "the pool has a preparation card to lint"
    Spec.assertEqWith s "every preparation card has two halves" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 709.5h / 709.5j: the door a "when you unlock this door" trigger names
  -- has to be one of its own card's faces.
  -- Parun.Engine.Event.Delayed.matchesTrigger compares the two names, so a
  -- condition naming anything else can never fire.
  Spec.it s "an unlock trigger names one of its own card's faces" $ do
    ps <- S.allPrintings s corpus
    let doors c = Maybe.mapMaybe (\cond -> case TriggeredAbility.condition cond of TriggerCondition.SelfHalfUnlocked n -> Just n; _ -> Nothing) (Face.triggeredAbilities c)
        offends card = Foldable.any (Foldable.any (\y -> Foldable.notElem y (fmap Face.name (NonEmpty.toList (Card.Type.faces card)))) . doors) (Card.Type.faces card)
        offenders = filter (offends . Printing.card) ps
    Spec.assertBool
      s
      (not (Foldable.all (Foldable.all (Foldable.null . doors) . Card.Type.faces . Printing.card) ps))
      "the pool has a card with an unlock trigger to lint"
    Spec.assertEqWith s "every door named is a face of the card naming it" (fmap (S.nameOf . Printing.card) offenders) []
  -- Unprinted: a revealed-card Filter on any act but an explore. Only
  -- Common.exploreOne records a reveal on its act (CR 701.44a), so such a
  -- trigger could never fire. Printed triggers only, the unlock lint's reach.
  Spec.it s "no card asks a revealed card of an act that reveals none" $ do
    ps <- S.allPrintings s corpus
    nicanzil <- S.printingOf s registry "Nicanzil, Current Conductor"
    let revealing c = Maybe.mapMaybe (\cond -> case TriggeredAbility.condition cond of TriggerCondition.PermanentActs t | Maybe.isJust (PermanentActed.revealed (PermanentActsTrigger.acted t)) -> Just (PermanentActed.action (PermanentActsTrigger.acted t)); _ -> Nothing) (Face.triggeredAbilities c)
        offends = Foldable.any (Foldable.any (/= PermanentAction.Explore) . revealing) . Card.Type.faces
        offenders = filter (offends . Printing.card) ps
        connives cond = case TriggeredAbility.condition cond of
          TriggerCondition.PermanentActs t -> cond {TriggeredAbility.condition = TriggerCondition.PermanentActs t {PermanentActsTrigger.acted = (PermanentActsTrigger.acted t) {PermanentActed.action = PermanentAction.Connive}}}
          _ -> cond
        doctored = (Printing.card nicanzil) {Card.Type.faces = fmap (\f -> f {Face.triggeredAbilities = fmap connives (Face.triggeredAbilities f)}) (Card.Type.faces (Printing.card nicanzil))}
    Spec.assertBool s (not (Foldable.all (Foldable.null . revealing) (Card.Type.faces (Printing.card nicanzil)))) "the pool has a revealed-card Filter to lint"
    Spec.assertEqWith s "every revealed-card Filter is on an explore" (fmap (S.nameOf . Printing.card) offenders) []
    Spec.assertBool s (offends doctored) "and Nicanzil's triggers moved onto a connive are rejected"
  -- CR 709.5a, swept over the pool. See sharedTypeLineOffends for what the rule
  -- asks and why the check is full type-line equality.
  Spec.it s "CR 709.5a a Room's faces agree on their shared type line" $ do
    ps <- S.allPrintings s corpus
    let offenders = filter (sharedTypeLineOffends . Printing.card) ps
        rooms = filter (Card.hasSharedTypeLine . Printing.card) ps
    -- The guard the sibling lints carry, and it bites harder here than most: over
    -- a pool with no Room at all this sweep compares nothing, and over a Room with
    -- one face it compares a line against itself.
    Spec.assertBool s (Foldable.any ((> 1) . Foldable.length . Card.Type.faces . Printing.card) rooms) "the pool has a multi-face Room to lint"
    Spec.assertEqWith s "no Room's halves disagree" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction, against the real card restated rather than a card
  -- file, as the repeated-face-name lint above does it: a Room whose halves
  -- disagree must not be loadable. Restating a printed Room rather than building
  -- one is what makes this a claim about the corpus's own shape.
  Spec.it s "the lint itself catches a Room whose halves disagree" $ do
    furnace <- S.printingOf s registry "Roaring Furnace"
    let card = Printing.card furnace
        -- Every half but the left one restated, so each mutation below is a
        -- disagreement rather than a card-wide edit the lint would accept.
        retype f = case Card.Type.faces card of
          x :| xs -> card {Card.Type.faces = x :| fmap f xs}
        addType face =
          face
            { Face.typeLine =
                (Face.typeLine face)
                  { TypeLine.types = Set.insert CardType.Artifact (TypeLine.types (Face.typeLine face))
                  }
            }
        dropSubtype face =
          face {Face.typeLine = (Face.typeLine face) {TypeLine.subtypes = []}}
        addSupertype face =
          face
            { Face.typeLine =
                (Face.typeLine face)
                  { TypeLine.supertypes = Set.singleton (Supertype.Listed ListedSupertype.Legendary)
                  }
            }
    Spec.assertBool s (not (sharedTypeLineOffends card)) "the real Roaring Furnace // Steaming Sauna is accepted"
    Spec.assertBool s (sharedTypeLineOffends (retype addType)) "one half gaining a card type is rejected"
    Spec.assertBool s (sharedTypeLineOffends (retype dropSubtype)) "one half losing the Room subtype is rejected"
    -- The set CR 709.5a does not name, and which sharedTypeLineOffends checks
    -- anyway on CR 709.5's premise that the line is one printed line.
    Spec.assertBool s (sharedTypeLineOffends (retype addSupertype)) "one half gaining a supertype is rejected"
    -- NOT an offence on a layout whose halves print their own lines: Onward //
    -- Victory is Instant against Sorcery, and CR 709.4c is what makes that legal
    -- authoring rather than a defect.
    victory <- S.printingOf s registry "Onward"
    Spec.assertBool s (not (sharedTypeLineOffends (Printing.card victory))) "a Split card's halves may differ"
  -- CR 713.1b, swept over the pool. See meldFaceCountOffends for what the rule
  -- asks and why the check is a face count.
  Spec.it s "CR 713.1b a meld card carries its front face alone" $ do
    ps <- S.allPrintings s corpus
    let melds = filter (isMeld . Printing.card) ps
        offenders = filter (meldFaceCountOffends . Printing.card) ps
    -- The guard the sibling lints carry: over a pool with no meld card this
    -- sweep counts nothing.
    Spec.assertBool s (not (Foldable.null melds)) "the pool has a meld card to lint"
    Spec.assertEqWith s "no meld card prints a second face" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 713.2, swept over the pool. See unpairedMelds.
  Spec.it s "CR 713.2 every meld card's counterpart names it back" $ do
    ps <- S.allPrintings s corpus
    let cards = fmap Printing.card ps
    Spec.assertBool s (Foldable.length (filter isMeld cards) >= 4) "the pool has two meld pairs to lint"
    Spec.assertEqWith s "no meld card is unpaired" (unpairedMelds cards) []
    -- The rejecting direction: the real pair with one half's counterpart
    -- pointed across at the other pair.
    battlements <- S.printingOf s registry "Hanweir Battlements"
    let crossed = (Printing.card battlements) {Card.Type.layout = Layout.Meld (CardName.MkCardName (Text.pack "Graf Rats"))}
        others = filter ((/= S.nameOf crossed) . S.nameOf) cards
    Spec.assertBool s (not (Foldable.null (unpairedMelds (crossed : others)))) "a counterpart that does not name it back is caught"
  -- The REJECTING direction, against the real pair restated rather than a card
  -- file, as the Room lint above does it: the two halves of a meld pair stitched
  -- into one card must not be loadable.
  Spec.it s "the lint itself catches a meld card carrying a second face" $ do
    battlements <- S.printingOf s registry "Hanweir Battlements"
    garrison <- S.printingOf s registry "Hanweir Garrison"
    ranger <- S.printingOf s registry "Daybreak Ranger"
    let card = Printing.card battlements
        stitched = card {Card.Type.faces = NonEmpty.head (Card.Type.faces card) :| [NonEmpty.head (Card.Type.faces (Printing.card garrison))]}
    Spec.assertBool s (not (meldFaceCountOffends card)) "the real Hanweir Battlements is accepted"
    Spec.assertBool s (meldFaceCountOffends stitched) "a meld card carrying a second face is rejected"
    -- NOT an offence on the double-faced layouts CR 712.1 lists: a
    -- nonmodal double-faced card prints two Magic card faces and stores both.
    Spec.assertBool s (not (meldFaceCountOffends (Printing.card ranger))) "a Transforming card may print two faces"
  -- CR 611.2a, swept over the pool. See untilUsedOffends.
  Spec.it s "CR 611.2a no card writes UntilUsed where nothing uses it up" $ do
    let offenders = fmap fst (filter (Foldable.any untilUsedOffends . snd) pool)
    Spec.assertBool s (Foldable.any (Foldable.any ((/= 0) . spendableUntilUseds) . snd) pool) "the pool has a card writing a spendable UntilUsed"
    Spec.assertEqWith s "UntilUsed sits only on a player effect a cast, a land play or an adapt uses up, or a delayed trigger" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction, against planted faces rather than card files: one
  -- on a player-effect axis no cast uses up, one on another carrier altogether.
  Spec.it s "the lint itself catches UntilUsed where nothing uses it up" $ do
    berserker <- S.printingOf s registry "Hardened Berserker"
    let planted effect =
          (CardSpec.vanillaFace "Planted" CardSpec.instantLine)
            { Face.spell =
                Mint.oneMode (Seq.singleton effect)
            }
        prohibition = Effect.AffectPlayers (AffectPlayers.MkAffectPlayers (Duration.UntilUsed Nothing WhileLimit.UntilEndOfTurn) (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You)) PlayerEffect.CantCastSpells)
        pump = Effect.ModifyTarget (ModifyTarget.MkModifyTarget (Duration.UntilUsed Nothing WhileLimit.UntilEndOfTurn) (Modification.GainKeyword Keyword.Flying) (ObjectRef.EachMatching (Filter.Type.HasCardType CardType.Creature)) Nothing)
    Spec.assertBool s (not (CardSpec.anyFace (untilUsedOffends . CardSpec.survey) (Printing.card berserker))) "the real Hardened Berserker is accepted"
    Spec.assertBool s ((untilUsedOffends . CardSpec.survey) (planted prohibition)) "a prohibition no cast uses up is rejected"
    Spec.assertBool s ((untilUsedOffends . CardSpec.survey) (planted pump)) "a continuous effect on an object is rejected"
  -- Unprinted: PlayerEffect.SpellsYouCast anywhere but a stored row. See
  -- spellsYouCastOffends.
  Spec.it s "no card prints SpellsYouCast on a static ability" $ do
    let offenders = fmap fst (filter (Foldable.any spellsYouCastOffends . snd) pool)
    Spec.assertEqWith s "SpellsYouCast sits only on a resolving effect" (fmap (S.nameOf . Printing.card) offenders) []
    yidris <- S.printingOf s registry "Yidris, Maelstrom Wielder"
    let face = S.combinedFace yidris
        rows = do
          Effect.AffectPlayers affect <- CardSpec.cardAuthoredEffects face
          pure (PlayerStaticAbility.MkPlayerStaticAbility (PlayerScope.Related PlayerRelation.You) Nothing Set.empty Nothing (AffectPlayers.effect affect))
        printed = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.playerAbilities = rows}
    Spec.assertBool s (not (spellsYouCastOffends (CardSpec.survey face))) "the real Yidris is accepted"
    Spec.assertBool s (spellsYouCastOffends (CardSpec.survey printed)) "its effect printed as a static ability is rejected"
  -- Unprinted: a clause about a mana cost in any shape but North Star's. See
  -- manaCostClauseOffends.
  Spec.it s "no card writes a mana-cost clause North Star does not" $ do
    let offenders = fmap fst (filter (Foldable.any manaCostClauseOffends . snd) pool)
    Spec.assertEqWith s "a mana-cost clause is every type over a cast spell's mana cost, on a one-shot row" (fmap (S.nameOf . Printing.card) offenders) []
    star <- S.printingOf s registry "North Star"
    let face = S.combinedFace star
        exclusive effect = case effect of
          Effect.AffectPlayers (AffectPlayers.MkAffectPlayers duration players (PlayerEffect.SpendManaAsThough clause)) ->
            Effect.AffectPlayers (AffectPlayers.MkAffectPlayers duration players (PlayerEffect.SpendManaAsThough clause {SpendManaAsThough.only = True}))
          other -> other
        planted = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.fromList (fmap exclusive (CardSpec.cardAuthoredEffects face)))}
    Spec.assertBool s (not (manaCostClauseOffends (CardSpec.survey face))) "the real North Star is accepted"
    Spec.assertBool s (manaCostClauseOffends (CardSpec.survey planted)) "its clause doctored to `only` is rejected"
  -- Unprinted: a spending confined to a mana cost (ManaSpending.AnyTypeOn),
  -- which only Parun.Engine.Cast makes, for one cast.
  Spec.it s "no card writes a spending confined to a mana cost" $ do
    let writes = (> 0) . keysHeld (Text.pack "AnyTypeOn") (const True) . CardSpec.surveyedEncoding
    Spec.assertEqWith s "no card writes AnyTypeOn" (fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any writes . snd) pool)) []
    tinybones <- S.printingOf s registry "Tinybones, the Pickpocket"
    let face = S.combinedFace tinybones
        offers = do
          Effect.OfferCast o <- CardSpec.cardAuthoredEffects face
          pure o
        confine o = Effect.OfferCast o {OfferCast.offer = (OfferCast.offer o) {CastOffer.Type.spending = ManaSpending.AnyTypeOn (ManaCost.MkManaCost []) Nothing}}
        planted effects = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.fromList effects)}
    Spec.assertBool s (not (Foldable.null offers)) "Tinybones, the Pickpocket offers a cast"
    Spec.assertBool s (not (writes (CardSpec.survey (planted (fmap Effect.OfferCast offers))))) "its offer is accepted"
    Spec.assertBool s (writes (CardSpec.survey (planted (fmap confine offers)))) "its offer doctored to AnyTypeOn is rejected"
  -- CR 707.9b, swept over the pool. See ownPowerToughnessOffends.
  Spec.it s "CR 707.9b no card writes an own power and toughness on a copy with no earlier object" $ do
    let offenders = fmap fst (filter (Foldable.any ownPowerToughnessOffends . snd) pool)
    Spec.assertEqWith s "an own power and toughness sits only where the copy has earlier values" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction: Applied Geometry's token with its 0/0 restated.
  Spec.it s "the lint itself catches an own power and toughness on a token copy" $ do
    geometry <- S.printingOf s registry "Applied Geometry"
    let restate exception = case exception of
          CopyException.SetPowerToughness _ -> CopyException.SetPowerToughness CopyPowerToughness.Own
          _ -> exception
        restated = do
          Effect.CreateCopy e <- Foldable.concatMap CardSpec.cardAuthoredEffects (Card.Type.faces (Printing.card geometry))
          pure (Effect.CreateCopy e {CreateCopy.exceptions = fmap restate (CreateCopy.exceptions e)})
        planted = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.fromList restated)}
    Spec.assertBool s (not (CardSpec.anyFace ownPowerToughnessOffends (Printing.card geometry))) "the real Applied Geometry is accepted"
    Spec.assertBool s (ownPowerToughnessOffends planted) "a token copy taking its own power and toughness is rejected"
  -- CR 707.9b, swept over the pool. See chosenColorsOffend.
  Spec.it s "CR 707.9b no card has a player choose a copy's colors outside an entry" $ do
    let offenders = fmap fst (filter (Foldable.any chosenColorsOffend . snd) pool)
    Spec.assertEqWith s "chosen colors sit only on an entering copy" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction: Applied Geometry's token with chosen colors.
  Spec.it s "the lint itself catches chosen colors on a token copy" $ do
    geometry <- S.printingOf s registry "Applied Geometry"
    let recolored = do
          Effect.CreateCopy e <- Foldable.concatMap CardSpec.cardAuthoredEffects (Card.Type.faces (Printing.card geometry))
          pure (Effect.CreateCopy e {CreateCopy.exceptions = [CopyException.ChooseColors ChangeMode.InAddition]})
        planted = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.fromList recolored)}
    Spec.assertBool s (not (CardSpec.anyFace chosenColorsOffend (Printing.card geometry))) "the real Applied Geometry is accepted"
    Spec.assertBool s (chosenColorsOffend planted) "a token copy with chosen colors is rejected"
  -- CR 607.2h, swept over the pool. See thisWayOffends.
  Spec.it s "CR 607.2h no card writes a \"when you do\" its one permission does not answer" $ do
    let offenders = fmap fst (filter (Foldable.any thisWayOffends . snd) pool)
    Spec.assertEqWith s "a thisWay trigger sits beside one permission" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction, against The Fourth Doctor misauthored.
  Spec.it s "the lint itself catches a \"when you do\" beside no or two permissions, an ordinal, a copy, or off the face" $ do
    doctor <- S.printingOf s registry "The Fourth Doctor"
    let face = S.combinedFace doctor
        offends card = thisWayOffends (CardSpec.survey card)
        casting change condition = case condition of
          TriggerCondition.AnyOf conditions -> TriggerCondition.AnyOf (fmap (casting change) conditions)
          TriggerCondition.SpellCast cast -> TriggerCondition.SpellCast (change cast)
          _ -> condition
        watching change = face {Face.triggeredAbilities = fmap (\ability -> ability {TriggeredAbility.condition = casting change (TriggeredAbility.condition ability)}) (Face.triggeredAbilities face)}
        granting = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.singleton (Effect.CreateEmblem (CreateEmblem.MkCreateEmblem (Printing.card doctor) (PlayerRef.Relative PlayerRelation.You))))}
    Spec.assertBool s (not (offends face)) "The Fourth Doctor is accepted"
    Spec.assertBool s (offends face {Face.playerAbilities = []}) "with no permission it is rejected"
    Spec.assertBool s (offends face {Face.playerAbilities = Face.playerAbilities face <> Face.playerAbilities face}) "with two it is rejected"
    Spec.assertBool s (offends (watching (\cast -> cast {SpellCast.ordinal = Just 2}))) "with an ordinal it is rejected"
    Spec.assertBool s (offends (watching (\cast -> cast {SpellCast.copies = Copies.AlsoCopies}))) "watching copies it is rejected"
    Spec.assertBool s (offends granting) "written off the face's own triggered abilities it is rejected"
  -- CR 120.1, swept over the pool. See damageRecipientOffends.
  Spec.it s "CR 120.1 no card writes a damage tally's recipient players beside DealtTo" $ do
    let offenders = fmap fst (filter (Foldable.any damageRecipientOffends . snd) pool)
    Spec.assertEqWith s "a damage tally names recipient players only beside DealtBy" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction, against planted faces: the same tally both ways.
  Spec.it s "the lint itself catches a damage tally's recipient players beside DealtTo" $ do
    let planted direction =
          (CardSpec.vanillaFace "Planted" CardSpec.instantLine)
            { Face.spell =
                Mint.oneMode (Seq.singleton (Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Type.DamageDealtThisTurn (ObjectDamage.MkObjectDamage direction Nothing Nothing (Just (PlayerRef.Relative PlayerRelation.You)) DamageExtent.Overall False)) Nothing Nothing Nothing Nothing False)))
            }
    Spec.assertBool s (not ((damageRecipientOffends . CardSpec.survey) (planted DamageDirection.DealtBy))) "recipient players beside DealtBy are accepted"
    Spec.assertBool s ((damageRecipientOffends . CardSpec.survey) (planted DamageDirection.DealtTo)) "recipient players beside DealtTo are rejected"
  -- Unprinted, swept over the pool. See controllerOfDealtToOffends.
  Spec.it s "CR 614.9 no card redirects a player's damage to its controller" $ do
    link <- S.printingOf s registry "Treacherous Link"
    harmsWay <- S.printingOf s registry "Harm's Way"
    let linkFace = S.combinedFace link
        rewritePattern f replacement = case replacement of
          ReplacementEffect.DamageR damage -> ReplacementEffect.DamageR damage {DamageR.matching = f (DamageR.matching damage)}
          other -> other
        doctorLink f = CardSpec.survey linkFace {Face.replacementEffects = fmap (\pr -> pr {PrintedReplacement.effect = rewritePattern f (PrintedReplacement.effect pr)}) (Face.replacementEffects linkFace)}
        toYou row = row {DamagePattern.whoRecipient = Just (ControllerRelation.Related PlayerRelation.You)}
        undescribed row = row {DamagePattern.whatRecipient = Nothing}
        retarget clearWho effect = case effect of
          Effect.RedirectDamage redirect ->
            Effect.RedirectDamage redirect {RedirectDamage.to = RedirectDestination.ControllerOf DamageDirection.DealtTo, RedirectDamage.whoRecipient = if clearWho then Nothing else RedirectDamage.whoRecipient redirect}
          other -> other
        plantedWay clearWho = CardSpec.survey ((CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.fromList (fmap (retarget clearWho) (CardSpec.cardResolutionEffects (S.combinedFace harmsWay))))})
        offenders = fmap fst (filter (Foldable.any controllerOfDealtToOffends . snd) pool)
    Spec.assertBool s (not (controllerOfDealtToOffends (CardSpec.survey linkFace))) "the real Treacherous Link covers its creature alone, and is accepted"
    Spec.assertBool s (controllerOfDealtToOffends (doctorLink toYou)) "the same row also covering you is rejected"
    Spec.assertBool s (controllerOfDealtToOffends (doctorLink undescribed)) "the same row describing no recipient is rejected"
    Spec.assertBool s (controllerOfDealtToOffends (plantedWay False)) "Harm's Way redirecting to the damaged permanent's controller, still covering you, is rejected"
    Spec.assertBool s (not (controllerOfDealtToOffends (plantedWay True))) "and covering only permanents you control, is accepted"
    Spec.assertEqWith s "a redirection to the damaged permanent's controller covers objects alone" (fmap (S.nameOf . Printing.card) offenders) []
  -- See miswordsMana. A mana symbol is no word (Glamerdye's ruling of 2008-08-01).
  Spec.it s "CR 612.2 every color of mana spent or produced is marked as a word where the card prints one" $ do
    paladin <- S.combinedFace <$> S.printingOf s registry "Ardenvale Paladin"
    dawn <- S.combinedFace <$> S.printingOf s registry "False Dawn"
    scrapper <- S.combinedFace <$> S.printingOf s registry "Gruul Scrapper"
    contamination <- S.combinedFace <$> S.printingOf s registry "Contamination"
    let offenders = fmap fst (filter (Foldable.any miswordsMana . snd) pool)
        reworded text f = CardSpec.survey f {Face.oracleText = Just (Text.pack text)}
    Spec.assertBool s (miswordsMana (reworded "if at least {W}{W}{W} was spent" paladin)) "a marked color of mana spent the card prints as a symbol is rejected"
    Spec.assertBool s (miswordsMana (reworded "instead add that much {W}" dawn)) "a marked color of mana produced the card prints as a symbol is rejected"
    Spec.assertBool s (miswordsMana (reworded "if red mana was spent to cast it" scrapper)) "an unmarked color of mana spent the card prints as a word is rejected"
    Spec.assertBool s (miswordsMana (reworded "it produces black mana instead" contamination)) "an unmarked color of mana produced the card prints as a word is rejected"
    Spec.assertEqWith s "every color of mana is marked as the card prints it" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 608.2i, swept over the pool. See tallyWindowOffends.
  Spec.it s "CR 608.2i no card writes a tally window nothing prints" $ do
    let offenders = fmap fst (filter (Foldable.any tallyWindowOffends . snd) pool)
    Spec.assertBool s (Foldable.any (Foldable.any writesGameDiscardTally . snd) pool) "the pool has a card writing a discard tally this game"
    Spec.assertEqWith s "every tally reads a window a printing words" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction, against planted faces: each tally over each turn.
  Spec.it s "the lint itself catches a tally window nothing prints" $ do
    let you = PlayerRef.Relative PlayerRelation.You
        planted quantity = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.singleton (Effect.Draw (Draw.MkDraw you quantity Nothing Nothing Nothing Nothing False)))}
        drawn which = planted (Quantity.Type.Tallied (TurnTally.CardsDrawn which) you)
        lost which = planted (Quantity.Type.LifeChanged (LifeTally.MkLifeTally you LifeDirection.Lost which))
        gained which = planted (Quantity.Type.LifeChanged (LifeTally.MkLifeTally you LifeDirection.Gained which))
        cast which = planted (Quantity.Type.SpellsCast (SpellTally.MkSpellTally you which))
        dealt which = planted (Quantity.Type.PlayersDealtDamage (DamageTally.MkDamageTally (DealtDamage.MkDealtDamage you Nothing Nothing) which))
        discarded way which = planted (Quantity.Type.Tallied (TurnTally.CardsDiscarded (DiscardTally.MkDiscardTally way (Filter.Type.And []) which)) you)
        times happening which = planted (Quantity.Type.TimesHappened (TimesHappened.MkTimesHappened happening which))
        arrived which = planted (Quantity.Type.Count (Count.Type.MkCount (Scope.InHistory (EventShape.CardArrivedIn (CardArrivedIn.MkCardArrivedIn Zone.Battlefield Set.empty which))) (Filter.Type.And []) Aggregation.Members))
    Spec.assertEqWith
      s
      "the printed windows are accepted"
      (fmap (tallyWindowOffends . CardSpec.survey) [drawn WhichTurn.ThisTurn, drawn WhichTurn.LastTurn, lost WhichTurn.ThisTurn, lost WhichTurn.LastTurn, cast WhichTurn.SinceOwnLastTurn, dealt WhichTurn.LastTurn, discarded DiscardWay.AnyDiscard WhichTurn.ThisTurn, discarded DiscardWay.Cycled WhichTurn.ThisGame, times Happening.Attacked WhichTurn.ThisTurn, times Happening.Attacked WhichTurn.ThisGame, times (Happening.ToAbility AbilityAct.Activated) WhichTurn.ThisTurn, times Happening.Mutated WhichTurn.ThisGame, times Happening.CastFromCommandZone WhichTurn.ThisGame, arrived WhichTurn.ThisTurn, arrived WhichTurn.LastTurn, cast WhichTurn.TheirLastTurn, arrived WhichTurn.TheirLastTurn, gained WhichTurn.ThisGame, drawn WhichTurn.TheirLastTurn])
      [False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False, False]
    Spec.assertEqWith
      s
      "the unprinted windows are rejected"
      (fmap (tallyWindowOffends . CardSpec.survey) [drawn WhichTurn.SinceOwnLastTurn, lost WhichTurn.SinceOwnLastTurn, drawn WhichTurn.ThisGame, lost WhichTurn.ThisGame, cast WhichTurn.ThisGame, dealt WhichTurn.ThisGame, discarded DiscardWay.AnyDiscard WhichTurn.LastTurn, discarded DiscardWay.AnyDiscard WhichTurn.SinceOwnLastTurn, discarded DiscardWay.ExiledForMadness WhichTurn.ThisTurn, times Happening.BecameTapped WhichTurn.ThisGame, times (Happening.ToAbility AbilityAct.Activated) WhichTurn.LastTurn, times Happening.Mutated WhichTurn.ThisTurn, times Happening.CastFromCommandZone WhichTurn.ThisTurn, arrived WhichTurn.SinceOwnLastTurn, arrived WhichTurn.ThisGame, lost WhichTurn.TheirLastTurn, dealt WhichTurn.TheirLastTurn, discarded DiscardWay.AnyDiscard WhichTurn.TheirLastTurn, times Happening.Attacked WhichTurn.TheirLastTurn])
      [True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True]
    let sourcesOf which = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.singleton (Effect.Destroy (Destroy.MkDestroy (ObjectRef.DamageSources (DamageSources.MkDamageSources (SourceDealtDamage.MkSourceDealtDamage Nothing Set.empty) (Filter.Type.And []) which)) Regenerability.Regenerable Nothing Nothing Nothing)))}
    Spec.assertEqWith
      s
      "the sources of damage are read this turn and last turn"
      (fmap (tallyWindowOffends . CardSpec.survey . sourcesOf) [WhichTurn.ThisTurn, WhichTurn.LastTurn, WhichTurn.SinceOwnLastTurn, WhichTurn.TheirLastTurn, WhichTurn.ThisGame])
      [False, False, True, True, True]
    Spec.assertEqWith
      s
      "an arrival window is read in every position"
      (fmap (fmap (tallyWindowOffends . CardSpec.survey) . scopePlantings . Scope.InHistory . EventShape.CardArrivedIn . CardArrivedIn.MkCardArrivedIn Zone.Battlefield Set.empty) [WhichTurn.ThisTurn, WhichTurn.ThisGame])
      [[False, False, False], [True, True, True]]
  -- CR 612.1, swept over the pool. See ownHistoryOffends.
  Spec.it s "CR 612.1 no activated ability counting its own history holds a changeable word" $ do
    let offenders = fmap fst (filter (Foldable.any ownHistoryOffends . snd) pool)
    Spec.assertEqWith s "no text change reaches an activated ability that reads its own history" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction: planted abilities differing in one thing each.
  Spec.it s "the lint itself catches a changeable word beside an activated ability's own history" $ do
    let resolved = Quantity.Type.TimesHappened (TimesHappened.MkTimesHappened (Happening.ToAbility AbilityAct.Resolved) WhichTurn.ThisTurn)
        tapped = Quantity.Type.TimesHappened (TimesHappened.MkTimesHappened Happening.BecameTapped WhichTurn.ThisTurn)
        counting criterion = Quantity.Type.Count (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.You))) criterion Aggregation.Members)
        planted history criterion =
          (CardSpec.vanillaFace "Planted" CardSpec.instantLine)
            { Face.activatedAbilities =
                [ CardSpec.oneEffectActivated
                    (CardSpec.costOf [])
                    (Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Type.Arithmetic (Arithmetic.Plus (Plus.MkPlus history (counting criterion)))) Nothing Nothing Nothing Nothing False))
                ]
            }
        elf = Filter.Type.HasSubtype (Subtype.Type.Listed ListedSubtype.Elf)
        green = Filter.Type.HasColor Color.Green
    Spec.assertEqWith
      s
      "rejected for a creature type and a colour, accepted without the word or without the history"
      (fmap (ownHistoryOffends . CardSpec.survey) [planted resolved elf, planted resolved green, planted resolved (Filter.Type.And []), planted tapped elf])
      [True, True, False, False]
  -- CR 110.2a, swept over the pool. See putterOffends.
  Spec.it s "CR 110.2a no card reads a putter outside an entry rewrite or an arrival look-back" $ do
    let offenders = fmap fst (filter (Foldable.any putterOffends . snd) pool)
    Spec.assertEqWith s "every putter is read off an arrival" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction, against planted faces: the holder over an arrival
  -- look-back and over the battlefield.
  Spec.it s "the lint itself catches a putter outside an entry rewrite or an arrival look-back" $ do
    let putter = Filter.Type.HeldByRecipient Holder.Putter
        arrivals = Scope.InHistory (EventShape.CardArrivedIn (CardArrivedIn.MkCardArrivedIn Zone.Battlefield Set.empty WhichTurn.ThisTurn))
        battlefield = Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))
        planted scope = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.singleton (Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Type.Count (Count.Type.MkCount scope putter Aggregation.Members)) Nothing Nothing Nothing Nothing False)))}
    Spec.assertEqWith s "accepted over arrivals, rejected over the battlefield" (fmap (putterOffends . CardSpec.survey . planted) [arrivals, battlefield]) [False, True]
  -- CR 508.1a / 509.1a, swept over the pool. See combatWindowOffends.
  Spec.it s "CR 508.1a no card writes a combat-declaration window nothing prints" $ do
    let offenders = fmap fst (filter (Foldable.any combatWindowOffends . snd) pool)
    Spec.assertEqWith s "every combat-declaration window is one a printing words" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction: a planted DeclaredDuring, and the first pool face
  -- with a player ability doctored to AttackedYou's scope.
  Spec.it s "the lint itself catches a combat-declaration window nothing prints" $ do
    let you = PlayerRef.Relative PlayerRelation.You
        declared during declarations = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.singleton (Effect.Draw (Draw.MkDraw you (Quantity.Type.DeclaredDuring during (Set.fromList declarations) you) Nothing Nothing Nothing Nothing False)))}
        both = [CombatPart.Attacker, CombatPart.Blocker]
        host = Foldable.find (not . Foldable.null . Face.playerAbilities) (fmap CardSpec.surveyedFace (Foldable.concatMap snd pool))
        attackedYou during face = face {Face.playerAbilities = fmap (\ability -> ability {PlayerStaticAbility.scope = PlayerScope.AttackedYou during (Set.singleton AttackTargetKind.OfPlayer)}) (Face.playerAbilities face)}
    Spec.assertEqWith
      s
      "the printed DeclaredDuring windows are accepted"
      (fmap (combatWindowOffends . CardSpec.survey) [declared AttackedDuring.TheirLastTurn [CombatPart.Attacker], declared AttackedDuring.SinceTheirLastUpkeep both, declared AttackedDuring.SinceTheirLastUpkeep [CombatPart.Blocker, CombatPart.BlockedCreature]])
      [False, False, False]
    Spec.assertEqWith
      s
      "the unprinted DeclaredDuring windows are rejected"
      (fmap (combatWindowOffends . CardSpec.survey) [declared AttackedDuring.ThisTurn both, declared AttackedDuring.TheirLastTurn [], declared AttackedDuring.TheirLastTurn [CombatPart.BlockedCreature], declared AttackedDuring.TheirLastTurn both, declared AttackedDuring.SinceTheirLastUpkeep [CombatPart.Attacker, CombatPart.BlockedCreature], declared AttackedDuring.TheirLastCombat [CombatPart.Attacker]])
      [True, True, True, True, True, True]
    Spec.assertEqWith
      s
      "AttackedYou is accepted over a printed window and rejected since an upkeep or during a last combat"
      (fmap (\face -> fmap (\during -> combatWindowOffends (CardSpec.survey (attackedYou during face))) [AttackedDuring.TheirLastTurn, AttackedDuring.ThisTurn, AttackedDuring.SinceTheirLastUpkeep, AttackedDuring.TheirLastCombat]) host)
      (Just [False, False, True, True])
  -- CR 701.6a, swept over the pool. See counteredAbilityOffends.
  Spec.it s "CR 701.6a no card writes a look-back over countered abilities" $ do
    let offenders = fmap fst (filter (Foldable.any counteredAbilityOffends . snd) pool)
    Spec.assertBool s (Foldable.any (Foldable.any writesCounteredSpellTally . snd) pool) "the pool has a card writing a look-back over countered spells"
    Spec.assertEqWith s "every countering look-back is over spells" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction, against planted faces.
  Spec.it s "the lint itself catches a look-back over countered abilities" $ do
    let planted kind = fmap CardSpec.survey (scopePlantings (Scope.InHistory (EventShape.Countered CounteringTrigger.defaultValue {CounteringTrigger.countered = kind})))
    Spec.assertEqWith s "a look-back over countered spells is accepted in every position" (fmap counteredAbilityOffends (planted CounteredKind.Spell)) [False, False, False]
    Spec.assertEqWith s "a look-back over countered abilities is rejected in every position" (fmap counteredAbilityOffends (planted CounteredKind.Ability)) [True, True, True]
  -- CR 611.2a, swept over the pool. See oncePerEffectOffends.
  Spec.it s "CR 611.2a no card writes OncePerEffect where no stored row carries it" $ do
    let offenders = fmap fst (filter (Foldable.any oncePerEffectOffends . snd) pool)
    Spec.assertBool s (Foldable.any (Foldable.any ((/= 0) . storedOncePerEffects) . snd) pool) "the pool has a card writing a stored OncePerEffect"
    Spec.assertEqWith s "OncePerEffect sits only on a permission a resolution stores" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction: Johann's static permission, restated.
  Spec.it s "the lint itself catches OncePerEffect on a static ability" $ do
    raphael <- S.printingOf s registry "Raphael, Most Attitude"
    johann <- S.printingOf s registry "Johann, Apprentice Sorcerer"
    let restate effect = case effect of
          PlayerEffect.CastFrom grant -> PlayerEffect.CastFrom grant {CastFromZone.limit = PermissionLimit.OncePerEffect}
          _ -> effect
        planted face = face {Face.playerAbilities = fmap (\ability -> ability {PlayerStaticAbility.effect = restate (PlayerStaticAbility.effect ability)}) (Face.playerAbilities face)}
    Spec.assertBool s (not (CardSpec.anyFace (oncePerEffectOffends . CardSpec.survey) (Printing.card raphael))) "the real Raphael is accepted"
    Spec.assertBool s (not (CardSpec.anyFace (oncePerEffectOffends . CardSpec.survey) (Printing.card johann))) "the real Johann is accepted"
    Spec.assertBool s (CardSpec.anyFace (oncePerEffectOffends . CardSpec.survey . planted) (Printing.card johann)) "a static permission budgeted per effect is rejected"
  -- CR 611.2c, swept over the pool. See grantsOverPile.
  Spec.it s "CR 611.2c no card grants a play over the cards its pile holds as it resolves" $ do
    let offenders = fmap fst (filter (Foldable.any grantsOverPile . snd) pool)
    Spec.assertEqWith s "a play of a card exiled with the source is a CastFrom over its pile" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction: Chandra's grant over "those exiled cards", restated.
  Spec.it s "the lint itself catches a play granted over a pile" $ do
    chandra <- S.printingOf s registry "Chandra, Hope's Beacon"
    let grants = do
          face <- NonEmpty.toList (Card.Type.faces (Printing.card chandra))
          Effect.GrantPlayFromExile grant <- CardSpec.cardAuthoredEffects face
          pure grant
        pile = ObjectRef.EachCardInExiledPile (EachCardInExiledPile.MkEachCardInExiledPile ExiledPile.OwnAbilities Nothing False False)
    Spec.assertEqWith s "the real Chandra is accepted" (fmap (overPile . GrantPlayFromExile.ref) grants) [False]
    Spec.assertBool s (overPile pile) "a grant over the pile is rejected"
    Spec.assertBool s (overPile (ObjectRef.AllOf (pile NonEmpty.:| fmap GrantPlayFromExile.ref grants))) "and one over the pile among other cards"
  -- CR 611.2a, swept over the pool. See windowOffends.
  Spec.it s "CR 611.2a no card writes a next-turn window where nothing asks whether it began" $ do
    let offenders = fmap fst (filter (Foldable.any windowOffends . snd) pool)
    Spec.assertBool s (Foldable.any (Foldable.any ((/= 0) . begunWindows) . snd) pool) "the pool has a card writing a window"
    Spec.assertEqWith s "a window sits only on a carrier that asks Expiry.begun" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction, against planted faces: the evasion and the
  -- continuous effect, two carriers that never ask.
  Spec.it s "the lint itself catches a window where nothing asks whether it began" $ do
    taunt <- S.printingOf s registry "Taunt"
    relay <- S.printingOf s registry "Galvanic Relay"
    let planted effect = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.singleton effect)}
        creatures = Filter.Type.HasCardType CardType.Creature
        evasion = Effect.ForbidBeingBlocked (ForbidBeingBlocked.MkForbidBeingBlocked Duration.DuringYourNextTurn creatures creatures 0)
        pump = Effect.ModifyTarget (ModifyTarget.MkModifyTarget Duration.DuringYourNextTurn (Modification.GainKeyword Keyword.Flying) (ObjectRef.EachMatching creatures) Nothing)
    Spec.assertBool s (not (CardSpec.anyFace (windowOffends . CardSpec.survey) (Printing.card taunt))) "the real Taunt is accepted"
    Spec.assertBool s (not (CardSpec.anyFace (windowOffends . CardSpec.survey) (Printing.card relay))) "the real Galvanic Relay is accepted"
    Spec.assertBool s ((windowOffends . CardSpec.survey) (planted evasion)) "an evasion is rejected"
    Spec.assertBool s ((windowOffends . CardSpec.survey) (planted pump)) "a continuous effect on an object is rejected"
  -- Swept over the pool. See combatPhaseSeatOffends.
  Spec.it s "no card counts a combat-phase window against a seat" $ do
    let offenders = fmap fst (filter (Foldable.any combatPhaseSeatOffends . snd) pool)
    Spec.assertEqWith s "a combat-phase window names a bound object's controller" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction: Sizzling Soloist's requirement against its
  -- controller's opponent.
  Spec.it s "the lint itself catches a combat-phase window counted against a seat" $ do
    soloist <- S.printingOf s registry "Sizzling Soloist"
    let opponent = PlayerRef.Relative PlayerRelation.Opponent
        requirement = Effect.RequireAttack (RequireAttack.MkRequireAttack (Duration.DuringNextOf (NextWindowOf.MkNextWindowOf NextWindow.CombatPhase opponent)) (RestrictedCreatures.Matching (Filter.Type.HasCardType CardType.Creature)) Nothing)
        planted = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.singleton requirement)}
    Spec.assertBool s (not (CardSpec.anyFace combatPhaseSeatOffends (Printing.card soloist))) "the real Sizzling Soloist is accepted"
    Spec.assertBool s (combatPhaseSeatOffends planted) "a window counted against an opponent is rejected"
  -- Swept over the pool. See boundStepEnds.
  Spec.it s "no card ends a duration at the end of a bound object's controller's step" $ do
    let offenders = fmap fst (filter (Foldable.any ((/= 0) . boundStepEnds) . snd) pool)
    Spec.assertEqWith s "a step's end is counted against a seat" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction: Halfdane's duration counted against a bound
  -- object's controller, beside Orcish Farmer's, which begins the step.
  Spec.it s "the lint itself catches the end of a bound object's controller's step" $ do
    halfdane <- S.printingOf s registry "Halfdane"
    farmer <- S.printingOf s registry "Orcish Farmer"
    let ref = PlayerRef.HolderOfBound Holder.Controller Hop.Itself (SlotName.MkSlotName (Text.pack "target"))
        lasting edge = Duration.UntilNextStepOf (NextStepOf.MkNextStepOf (Phase.Beginning BeginningStep.Upkeep) ref edge)
        pump edge = Effect.ModifyTarget (ModifyTarget.MkModifyTarget (lasting edge) (Modification.GainKeyword Keyword.Flying) (ObjectRef.EachMatching (Filter.Type.HasCardType CardType.Creature)) Nothing)
        planted edge = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.singleton (pump edge))}
        offends face = boundStepEnds (CardSpec.survey face) /= 0
    Spec.assertBool s (not (CardSpec.anyFace offends (Printing.card halfdane))) "the real Halfdane is accepted"
    Spec.assertBool s (not (CardSpec.anyFace offends (Printing.card farmer))) "the real Orcish Farmer is accepted"
    Spec.assertBool s (not (offends (planted StepEdge.Begins))) "a bound controller's step beginning is accepted"
    Spec.assertBool s (offends (planted StepEdge.Ends)) "a bound controller's step end is rejected"
  -- CR 108.3 / 108.4a, swept over the pool. See ownerAsControllerOffends.
  Spec.it s "CR 108.4a no card reads a controller where its text names only an owner" $ do
    let offenders = fmap fst (filter (Foldable.any ownerAsControllerOffends . snd) pool)
    Spec.assertEqWith s "a printed owner is read as one" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction: Extirpate's text over a controller read, and
  -- Swords to Plowshares' over a read of the card the permanent became.
  Spec.it s "the lint itself catches a printed owner read as a controller" $ do
    extirpate <- S.printingOf s registry "Extirpate"
    swords <- S.printingOf s registry "Swords to Plowshares"
    let offends face = ownerAsControllerOffends (CardSpec.survey face)
        gaining slot = Effect.GainLife (PlayerQuantity.MkPlayerQuantity (PlayerRef.HolderOfBound Holder.Controller Hop.Itself slot) (Quantity.Type.Literal 1))
        planted slot face = face {Face.spell = Mint.oneMode (Seq.singleton (gaining slot))}
        target = SlotName.MkSlotName (Text.pack "target")
        caught slot = CardSpec.anyFace (offends . planted slot) . Printing.card
    Spec.assertBool s (not (CardSpec.anyFace offends (Printing.card extirpate))) "the real Extirpate is accepted"
    Spec.assertBool s (caught target extirpate) "a controller read under Extirpate's text is rejected"
    Spec.assertBool s (not (caught target swords)) "one under Swords to Plowshares' text is accepted"
    Spec.assertBool s (caught Binding.departedCard swords) "one of the departed permanent's card is rejected"
  -- CR 731.3c / 713.8c, swept over the pool. See mergedArrivalOffends.
  Spec.it s "CR 731.3c no card reads one holder of what a permanent became" $ do
    let offenders = fmap fst (filter (Foldable.any mergedArrivalOffends . snd) pool)
    Spec.assertEqWith s "the holder of a merged permanent's cards is read off all of them" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction: a target, the source and a card a hand received.
  -- Carrion Locust's target is one card in a graveyard.
  Spec.it s "the lint itself catches one holder read of what a permanent became" $ do
    release <- S.printingOf s registry "Release to the Wind"
    locust <- S.printingOf s registry "Carrion Locust"
    let offends face = mergedArrivalOffends (CardSpec.survey face)
        exiled = SlotName.MkSlotName (Text.pack "exiled")
        drawing ref = Effect.Draw (Draw.MkDraw ref (Quantity.Type.Literal 1) Nothing Nothing Nothing Nothing False)
        exiling from = Effect.MoveToZone (MoveToZone.MkMoveToZone (ObjectRef.InSlot from) Zone.Exile EntryRiders.defaultValue (Just exiled) Nothing LibraryPlacement.defaultValue Nothing Piling.Unpiled)
        planted effects = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.fromList effects)}
        targeting face = face {Face.spell = Mint.oneModeTargeting (Modal.allTargetSlots (Face.spell face)) (Seq.fromList [exiling (SlotName.MkSlotName (Text.pack "target")), drawing (one exiled)])}
        one = PlayerRef.HolderOfBound Holder.Owner Hop.Itself
        every slot = PlayerRef.HoldersOfBound Holder.Owner Hop.Itself (NonEmpty.singleton slot)
    Spec.assertBool s (not (CardSpec.anyFace offends (Printing.card release))) "the real Release to the Wind is accepted"
    Spec.assertBool s (not (CardSpec.anyFace offends (Printing.card locust))) "the real Carrion Locust is accepted"
    Spec.assertBool s (CardSpec.anyFace (offends . targeting) (Printing.card release)) "one owner read of an exiled target is rejected"
    Spec.assertBool s (offends (planted [exiling Binding.triggerSource, drawing (one exiled)])) "one owner read of the exiled source is rejected"
    Spec.assertBool s (not (offends (planted [exiling Binding.triggerSource, drawing (every exiled)]))) "every owner of it is accepted"
    Spec.assertBool s (offends (planted [drawing (one Binding.handArrival)])) "one owner read of a hand's arrival is rejected"
  -- CR 500.8, swept over the pool. See thatCombatPhaseOffends.
  Spec.it s "CR 500.8 no card writes during or at that combat phase without adding one" $ do
    let writes = (/= 0) . CardSpec.surveyedAtoms (Text.pack "DuringThatCombatPhase")
        offenders = fmap fst (filter (Foldable.any thatCombatPhaseOffends . snd) pool)
    Spec.assertBool s (Foldable.any (Foldable.any writes . snd) pool) "the pool has a card writing the duration"
    Spec.assertEqWith s "the duration follows an added combat phase" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction: Bumi's restriction with no phase added.
  Spec.it s "the lint itself catches that combat phase with no phase added after its anchor" $ do
    bumi <- S.printingOf s registry "Bumi, Unleashed"
    let restriction = Effect.ForbidAttack (ForbidAttack.MkForbidAttack (Duration.DuringThatCombatPhase PhaseAnchor.ThisPhase) (RestrictedCreatures.Matching (Filter.Type.HasCardType CardType.Creature)) Nothing)
        planted = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.singleton restriction)}
    Spec.assertBool s (not (CardSpec.anyFace (thatCombatPhaseOffends . CardSpec.survey) (Printing.card bumi))) "the real Bumi, Unleashed is accepted"
    Spec.assertBool s ((thatCombatPhaseOffends . CardSpec.survey) planted) "a restriction naming no added phase is rejected"
    war <- S.printingOf s registry "World at War"
    let arm = Effect.ArmDelayedTrigger (ArmDelayedTrigger.MkArmDelayedTrigger (AbilityName.MkAbilityName (Text.pack "that combat")) (Onset.FromThatCombatPhase PhaseAnchor.SecondMainPhase) Nothing Nothing Nothing)
        hereOnly = Effect.AddPhases (AddPhases.MkAddPhases PhaseAnchor.ThisPhase [ExtraPhase.ExtraCombat, ExtraPhase.ExtraMain] PhaseGrant.ThereIs)
        misanchored = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.fromList [hereOnly, arm])}
    Spec.assertBool s (not (CardSpec.anyFace (thatCombatPhaseOffends . CardSpec.survey) (Printing.card war))) "the real World at War is accepted"
    Spec.assertBool s ((thatCombatPhaseOffends . CardSpec.survey) misanchored) "an onset naming a combat phase added after another anchor is rejected"
  -- Swept over the pool. See storedWaiverOffends.
  Spec.it s "CR 611.2c no card writes a stored waiver of a rule no resolution lifts" $ do
    let writes = (/= 0) . CardSpec.surveyedAtoms (Text.pack "WaiveRule")
        offenders = fmap fst (filter (Foldable.any storedWaiverOffends . snd) pool)
    Spec.assertBool s (Foldable.any (Foldable.any writes . snd) pool) "the pool has a card writing a stored waiver"
    Spec.assertEqWith s "a stored waiver lifts only the attack tap, defender or the block limit" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction: Johan's waiver, doctored to every other rule.
  Spec.it s "the lint itself catches a stored waiver of a rule no resolution lifts" $ do
    johan <- S.printingOf s registry "Johan"
    let face = S.combinedFace johan
        doctor waiver effect = case effect of
          Effect.WaiveRule waive -> Effect.WaiveRule waive {WaiveRule.waives = waiver}
          other -> other
        planted waiver = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.fromList (fmap (doctor waiver) (CardSpec.cardAuthoredEffects face)))}
        (lifted, others) = List.partition resolutionLifts RuleWaiver.Codec.values
    Spec.assertBool s (not (storedWaiverOffends (CardSpec.survey face))) "the real Johan is accepted"
    Spec.assertEqWith s "the waivers a resolution grants are accepted" (fmap (storedWaiverOffends . CardSpec.survey . planted) lifted) (False <$ lifted)
    Spec.assertEqWith s "Johan's waiver doctored to any other rule is rejected" (fmap (storedWaiverOffends . CardSpec.survey . planted) others) (True <$ others)

  -- Swept over the pool. See allowedBlockersOffends.
  Spec.it s "CR 509.1b no card allows some of the blockers a filter describes" $ do
    let offenders = fmap fst (filter (Foldable.any allowedBlockersOffends . snd) pool)
    Spec.assertEqWith s "an evasion allowing blockers bars every other" (fmap (S.nameOf . Printing.card) offenders) []
    glorfindel <- S.printingOf s registry "Glorfindel, Dauntless Rescuer"
    let face = S.combinedFace glorfindel
        doctor effect = case effect of
          Effect.ForbidBeingBlocked evasion -> Effect.ForbidBeingBlocked evasion {ForbidBeingBlocked.blockers = Filter.Type.HasCardType CardType.Creature}
          other -> other
        planted = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.fromList (fmap doctor (CardSpec.cardAuthoredEffects face)))}
    Spec.assertBool s (allowedBlockersOffends (CardSpec.survey planted)) "Glorfindel's limit doctored to a filter is rejected"

  -- CR 400.7j / 608.2h, swept over the pool. See hiddenMoveCountOffends.
  Spec.it s "CR 400.7j no card counts a slot an unrevealed move put into a hidden zone as bound" $ do
    let offenders = fmap fst (filter (Foldable.any hiddenMoveCountOffends . snd) pool)
    Spec.assertEqWith s "no unrevealed hidden arrival is counted as bound" (fmap (S.nameOf . Printing.card) offenders) []
  -- Both directions on real cards: Dark Confidant reveals what it puts into its
  -- hand, and Nurturing Pixie reads its returned permanent as it was; the same
  -- Pixie read as bound is the shape #8062 reported.
  Spec.it s "the lint itself catches a hidden arrival counted as bound" $ do
    confidant <- S.printingOf s registry "Dark Confidant"
    pixie <- S.printingOf s registry "Nurturing Pixie"
    let face = S.combinedFace pixie
        slots = hiddenMoveSlots (CardSpec.cardAuthoredEffects face)
    Spec.assertBool s (not (CardSpec.anyFace (hiddenMoveCountOffends . CardSpec.survey) (Printing.card confidant))) "the real Dark Confidant is accepted"
    Spec.assertBool s (not ((hiddenMoveCountOffends . CardSpec.survey) face)) "the real Nurturing Pixie is accepted"
    Spec.assertBool s (not (Foldable.null slots)) "Nurturing Pixie binds its unrevealed return"
    Spec.assertBool s (hiddenMoveCountOffendsIn (CardSpec.cardAuthoredEffects face) [] (Value.Array (Array.MkArray (fmap asBound slots)))) "the return counted as bound is rejected"
    outcome <- S.printingOf s registry "Paradoxical Outcome"
    let returning = S.combinedFace outcome
        counts = CardSpec.cardCounts returning
        rejected = hiddenMoveCountOffendsIn (CardSpec.cardAuthoredEffects returning)
        asking conjunct count = count {Count.Type.filter = Filter.Type.And [conjunct, Count.Type.filter count]}
    Spec.assertBool s (not ((hiddenMoveCountOffends . CardSpec.survey) returning)) "the real Paradoxical Outcome's count of cards is accepted"
    Spec.assertBool s (rejected (fmap (asking (Filter.Type.HasCardType CardType.Creature)) counts) (CardSpec.encodeFace returning)) "and the same count asking a card type is rejected"

  -- CR 113.7a / 303.4b / 608.2h, swept over the pool. See standingHostReads.
  Spec.it s "CR 608.2h no resolving ability asks HasAttached of its own source" $ do
    let count = Foldable.sum . fmap (standingHostReads . CardSpec.encodeFace) . Card.Type.faces . Printing.card
        offenders = fmap fst (filter (Foldable.any ((/= 0) . standingHostReads . CardSpec.surveyedEncoding) . snd) pool)
    Spec.assertEqWith s "only the cards no departure changes" (List.sort (fmap (S.nameOf . Printing.card) offenders)) (List.sort (fmap (CardName.MkCardName . Text.pack) standingHostReaders))
    -- The accepted side: a duration, a trigger condition and a static ability
    -- an effect gives are asked while the source is there.
    aegis <- S.printingOf s registry "Assimilation Aegis"
    earthbind <- S.printingOf s registry "Earthbind"
    Spec.assertEqWith s "a duration and a given static ability are accepted" (count aegis, count earthbind) (0, 0)
    -- The rejected side is the list above, whose reads are target slots and an
    -- effect's subject, and an intervening "if" planted in Arachnus Web's place.
    secret <- S.printingOf s registry "Secret Invasion"
    web <- S.printingOf s registry "Arachnus Web"
    let hosting = FilterPositionLintSpec.atomJson Filter.Type.IsHostOfSource
        attached = FilterPositionLintSpec.atomJson (Filter.Type.HasAttached Filter.Type.IsSource)
        planted v = case v of
          Value.Object o
            | v == hosting -> attached
            | otherwise -> Value.Object (Object.MkObject (fmap (\p -> p {Pair.value = planted (Pair.value p)}) (Object.unwrap o)))
          Value.Array a -> Value.Array (Array.MkArray (fmap planted (Array.unwrap a)))
          _ -> v
        misread = Foldable.sum (fmap (standingHostReads . planted . CardSpec.encodeFace) (Card.Type.faces (Printing.card web)))
    Spec.assertEqWith s "a target slot, a subject and an intervening if are rejected" (count secret, count web, misread) (2, 0, 1)
  -- CR 113.7a / 603.4 / 608.2h, swept over the pool. See standingSourceReads.
  Spec.it s "CR 608.2h no resolving ability reads its own source off the battlefield" $ do
    let offenders = fmap fst (filter (Foldable.any ((/= 0) . standingSourceReads . CardSpec.surveyedEncoding) . snd) pool)
    Spec.assertEqWith s "only the cards whose question is the live board, or whose answer matters to the source alone" (List.sort (fmap (S.nameOf . Printing.card) offenders)) (List.sort (fmap (CardName.MkCardName . Text.pack) standingSourceReaders))
  -- CR 607.2: Mentions.readsExilePile, which decides whether two effects exiling
  -- a card are a choice (Replacement.linkedSource), against the tags a card's
  -- data names a pile with. Replacement.linkedSource's scenarios are the
  -- gameplay half.
  Spec.it s "CR 607.2b a card reads what its source exiled exactly where its data names a pile" $ do
    let named entry = Foldable.any (\card -> Foldable.any (\tag -> CardSpec.surveyedAtoms tag card /= 0) exilePileTags) (snd entry)
        reads' = Monoid.getAny . Mentions.cardNames Mentions.readsExilePile . Printing.card . fst
        disagreeing = filter (\entry -> named entry /= reads' entry) pool
    -- Its X's card is chosen from its pile under a key no tag names (DefinedX.choice).
    Spec.assertEqWith s "the walk and the data agree" (fmap (S.nameOf . Printing.card . fst) disagreeing) [CardName.MkCardName (Text.pack "Caller of the Untamed")]
    Spec.assertBool s (Foldable.any reads' pool) "and some card reads one"
    -- Every card that shows its pile reads it some other way too.
    broker <- S.printingOf s registry "Bane Alley Broker"
    let lookOnly card = card {Card.Type.faces = fmap (\face -> face {Face.activatedAbilities = mempty}) (Card.Type.faces card)}
    Spec.assertBool s (Monoid.getAny (Mentions.cardNames Mentions.readsExilePile (lookOnly (Printing.card broker)))) "Bane Alley Broker's look alone reads its pile"
  -- The walk Filter.HasAbility's AbilityTrait.RollsDice takes.
  Spec.it s "CR 706.1 a card lets a player roll a die exactly where its data rolls one" $ do
    let rolls = Monoid.getAny . Mentions.cardNames Mentions.rollsDice
        written entry = Foldable.any (CardSpec.surveyedAnyAtoms diceTags) (snd entry)
        disagreeing = filter (\entry -> written entry /= rolls (Printing.card (fst entry))) pool
    Spec.assertEqWith s "the walk and the data agree" (fmap (S.nameOf . Printing.card . fst) disagreeing) []
    let asks name expected = do
          card <- S.printingOf s registry name
          Spec.assertEqWith s name (rolls (Printing.card card)) expected
    Foldable.for_ ["Krazy Kow", "Goblin Bookie", "Wall of Fortune", "Pixie Guide", "Fractured Powerstone", "Line Cutter", "Clay Golem", "Pokey, the Scallywagg"] (\name -> asks name True)
    Foldable.for_ ["Snickering Squirrel", "Brazen Dwarf", "Xenosquirrels", "Eelectrocute"] (\name -> asks name False)
  -- CR 707.10, swept over the pool. See castTriggerPileOffends.
  Spec.it s "CR 707.10 no card reads its exile pile beside a cast trigger of its own" $ do
    let offenders = filter (castTriggerPileOffends . Printing.card . fst) pool
    Spec.assertEqWith s "a copy of a spell shares only what paid for it" (fmap (S.nameOf . Printing.card . fst) offenders) []
  -- The REJECTING direction: Fear of Abduction's enters trigger, restated.
  Spec.it s "the lint itself catches a cast trigger beside a reader of the exile pile" $ do
    fear <- S.printingOf s registry "Fear of Abduction"
    let recast ability = case TriggeredAbility.condition ability of
          TriggerCondition.Enters _ -> ability {TriggeredAbility.condition = TriggerCondition.SpellCast SpellCast.self}
          _ -> ability
        planted card = card {Card.Type.faces = fmap (\face -> face {Face.triggeredAbilities = fmap recast (Face.triggeredAbilities face)}) (Card.Type.faces card)}
    Spec.assertBool s (not (castTriggerPileOffends (Printing.card fear))) "the real Fear of Abduction is accepted"
    Spec.assertBool s (castTriggerPileOffends (planted (Printing.card fear))) "its exile on casting is rejected"
  -- The REJECTING direction: real cards' last known reads rewritten as
  -- battlefield counts, one per position; and positions that stay allowed.
  Spec.it s "the lint itself catches a source read off the battlefield" $ do
    let written name = fmap (Foldable.sum . fmap (standingSourceReads . CardSpec.encodeFace) . Card.Type.faces . Printing.card) (S.printingOf s registry name)
        planted name = fmap (Foldable.sum . fmap (standingSourceReads . standing . CardSpec.encodeFace) . Card.Type.faces . Printing.card) (S.printingOf s registry name)
        rejected (position, name) = do
          real <- written name
          Spec.assertEqWith s (name <> " is accepted as written") real 0
          doctored <- planted name
          Spec.assertBool s (doctored /= 0) (position <> " is rejected")
        accepted (position, name) = do
          real <- written name
          Spec.assertEqWith s (position <> " is accepted") real 0
    Foldable.traverse_
      rejected
      [ ("an intervening if", "Howling Mine"),
        ("a clause condition", "Treasure Map"),
        ("an amount", "Charging Cinderhorn"),
        ("a granted ability's condition", "Sorcerer's Wand"),
        ("a delayed ability's intervening if", "Earthbender Ascension"),
        ("an entry replacement's granted ability", "Progenitor Mimic")
      ]
    Foldable.traverse_
      accepted
      [ ("an untap restriction", "Winter Orb"),
        ("a duration", "Zelyon Sword"),
        ("an entry replacement's own condition", "Spark Double"),
        ("an activation restriction", "Skarrgan Hellkite"),
        ("a static ability an effect gives", "Chimeric Mass"),
        ("whether the source is there at all", "Myr Servitor")
      ]

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> Registry.Registry IO -> [(FilePath, Either Text.Text Card.Type.Card)] -> [(Printing.Printing, [CardSpec.Surveyed])] -> n ()
spec s registry corpus pool = Spec.describe s "Parun.Engine.Card" $ do
  effectLintSpec s registry corpus pool

-- CR 500.8: Duration.DuringThatCombatPhase and Onset.FromThatCombatPhase name
-- the combat phase their own resolution added after an anchor
-- (Parun.Engine.Turn.addedCombatPhase reads the first one scheduled after it),
-- so a face writing either with no AddPhases after that anchor holding an
-- ExtraCombat would name another combat phase, and offends. A duration on a
-- carrier askingDurations misses is windowOffends'.
thatCombatPhaseOffends :: CardSpec.Surveyed -> Bool
thatCombatPhaseOffends card =
  let effects = CardSpec.surveyedAuthoredEffects card
      addsCombatAfter anchor effect = case effect of
        Effect.AddPhases added -> AddPhases.after added == anchor && Foldable.elem ExtraPhase.ExtraCombat (AddPhases.phases added)
        _ -> False
      armedAfter effect = case effect of
        Effect.ArmDelayedTrigger arm | Onset.FromThatCombatPhase anchor <- ArmDelayedTrigger.onset arm -> [anchor]
        _ -> []
      duringAfter duration = case duration of
        Duration.DuringThatCombatPhase anchor -> [anchor]
        _ -> []
      during = foldMap duringAfter (askingDurations card)
   in Foldable.any (\anchor -> not (Foldable.any (addsCombatAfter anchor) effects)) (during <> foldMap armedAfter effects)

-- CR 611.2a: a "during X's next turn" duration arms a window that
-- Parun.Engine.Expiry.begun alone holds back until that turn. Seven carriers ask
-- it -- player effects, attack prohibitions, attack requirements, exile play
-- permissions, a skip's floating replacement, object prohibitions and later
-- payments -- so a window on any other would apply from the moment it is stored, and offends. Counted against the ENCODED face for untilUsedOffends'
-- reason.
windowOffends :: CardSpec.Surveyed -> Bool
windowOffends card = Foldable.sum (fmap (\tag -> CardSpec.surveyedAtoms (Text.pack tag) card) ["DuringNextOf", "DuringYourNextTurn", "DuringThatExtraTurn", "DuringThatCombatPhase"]) /= begunWindows card

-- Unprinted: a stored waiver (Parun.Types.WaiveRule) of any rule but CR
-- 508.1f's tap (Johan), CR 702.3b's defender (Mirror Wall) and CR 509.1a's one
-- block (Valor Made Real). Parun.Engine.RulePermission.granted reads a stored
-- row with no reach and no attackers filter. Scryfall `o:"as though" (o:"this
-- turn" or o:"until end of turn")`, 2026-12-20: every other
-- resolution-generated waiver lifts defender.
storedWaiverOffends :: CardSpec.Surveyed -> Bool
storedWaiverOffends card =
  let offends effect = case effect of
        Effect.WaiveRule waive -> not (resolutionLifts (WaiveRule.waives waive))
        _ -> False
   in Foldable.any offends (CardSpec.surveyedAuthoredEffects card)

-- The rules a printed one-shot effect lifts; storedWaiverOffends' list.
resolutionLifts :: RuleWaiver.RuleWaiver -> Bool
resolutionLifts waiver = case waiver of
  RuleWaiver.AttackTap -> True
  RuleWaiver.Defender -> True
  RuleWaiver.BlockLimit _ -> True
  _ -> False

-- Unprinted: a stored evasion (Parun.Types.ForbidBeingBlocked) allowing some of
-- the blockers a filter describes, which
-- Parun.Engine.CombatRestriction.blockedLimits would count as every blocker.
-- MTGJSON's AtomicCards of 2026-12-21, "can't be blocked by more than": 35
-- cards, each followed by "one creature".
allowedBlockersOffends :: CardSpec.Surveyed -> Bool
allowedBlockersOffends card =
  let offends effect = case effect of
        Effect.ForbidBeingBlocked evasion -> ForbidBeingBlocked.allowed evasion /= 0 && ForbidBeingBlocked.blockers evasion /= Filter.Type.And []
        _ -> False
   in Foldable.any offends (CardSpec.surveyedAuthoredEffects card)

-- Unprinted: a Quantity.DamageDealtThisTurn naming recipient players
-- (Parun.Types.ObjectDamage's to) beside DealtTo, where the tallied object is
-- itself the recipient.
damageRecipientOffends :: CardSpec.Surveyed -> Bool
damageRecipientOffends = writesQuantity ["DamageDealtThisTurn"] $ \quantity -> case quantity of
  Quantity.Type.DamageDealtThisTurn (ObjectDamage.MkObjectDamage DamageDirection.DealtTo _ _ (Just _) _ _) -> True
  _ -> False

-- Unprinted: a redirection to the damaged permanent's controller
-- (RedirectDestination.ControllerOf DealtTo) covering a player, who has none,
-- so Parun.Engine.Replacement's redirectDestination answers no destination and
-- the effect does nothing (Scryfall `o:"dealt to its controller instead"`,
-- 2026-12-18). A static row covers a player through whoRecipient or by
-- describing no recipient (DamagePattern's disjunction). A one-shot
-- RedirectDamage covers objects only beside DealtTo with whatRecipient and no
-- whoRecipient; a named `from` is rejected, the lint being unable to tell its
-- slot from a player target.
controllerOfDealtToOffends :: CardSpec.Surveyed -> Bool
controllerOfDealtToOffends card =
  let toDamaged :: RedirectDestination.RedirectDestination recipient -> Bool
      toDamaged destination = case destination of
        RedirectDestination.ControllerOf DamageDirection.DealtTo -> True
        _ -> False
      objectsOnly what who = Maybe.isJust what && Maybe.isNothing who
      rowOffends matching destination = toDamaged destination && not (objectsOnly (DamagePattern.whatRecipient matching) (DamagePattern.whoRecipient matching))
      replacementOffends replacement = case replacement of
        ReplacementEffect.DamageR (DamageR.MkDamageR matching (DamageRewrite.Redirect destination) _ _ _) -> rowOffends matching destination
        ReplacementEffect.DamageR (DamageR.MkDamageR matching (DamageRewrite.RedirectNext _ destination) _ _ _) -> rowOffends matching destination
        _ -> False
      effectOffends effect = case effect of
        Effect.RedirectDamage redirect ->
          toDamaged (RedirectDamage.to redirect)
            && not (RedirectDamage.direction redirect == DamageDirection.DealtTo && objectsOnly (RedirectDamage.whatRecipient redirect) (RedirectDamage.whoRecipient redirect))
        _ -> False
   in Foldable.any replacementOffends (CardSpec.surveyedReplacementEffects card) || Foldable.any effectOffends (CardSpec.surveyedAuthoredEffects card)

-- Unprinted: a tally window Game.drawsDuring and Game.turnLog answer but no
-- printing words (Scryfall, 2026-11-29 to 2026-12-20): a draw or life tally
-- since your last turn; any tally but a discard, life-gained, attack, mutation or
-- command-zone-cast tally this game; a discard tally last turn or since your last turn, or
-- counting madness's exiles; an arrival tally since your last turn or this
-- game; the sources of damage of any but this turn and last turn (MTGJSON
-- AtomicCards, 2026-12-30, `dealt damage to you last turn`: Herald of Vengeance
-- alone); a life, damage, discard or times-happened tally during their last turn.
tallyWindowOffends :: CardSpec.Surveyed -> Bool
tallyWindowOffends card =
  let arrivalOffends scope = case scope of
        Scope.InHistory (EventShape.CardArrivedIn arrival) -> CardArrivedIn.turn arrival == WhichTurn.SinceOwnLastTurn || CardArrivedIn.turn arrival == WhichTurn.ThisGame
        _ -> False
      quantityOffends = writesQuantity ["CardsDrawn", "LifeChanged", "SpellsCast", "PlayersDealtDamage", "CardsDiscarded", "TimesHappened"] $ \quantity -> case quantity of
        Quantity.Type.Tallied (TurnTally.CardsDrawn which) _ -> Foldable.elem which [WhichTurn.SinceOwnLastTurn, WhichTurn.ThisGame]
        Quantity.Type.LifeChanged tally -> Foldable.elem (LifeTally.turn tally) [WhichTurn.SinceOwnLastTurn, WhichTurn.TheirLastTurn] || LifeTally.turn tally == WhichTurn.ThisGame && LifeTally.direction tally == LifeDirection.Lost
        Quantity.Type.SpellsCast tally -> SpellTally.turn tally == WhichTurn.ThisGame
        Quantity.Type.PlayersDealtDamage tally -> Foldable.elem (DamageTally.turn tally) [WhichTurn.TheirLastTurn, WhichTurn.ThisGame]
        Quantity.Type.Tallied (TurnTally.CardsDiscarded tally) _ -> Foldable.elem (DiscardTally.turn tally) [WhichTurn.LastTurn, WhichTurn.SinceOwnLastTurn, WhichTurn.TheirLastTurn] || DiscardTally.way tally == DiscardWay.ExiledForMadness
        Quantity.Type.TimesHappened times -> Foldable.notElem (TimesHappened.turn times) $ case TimesHappened.happening times of
          Happening.Mutated -> [WhichTurn.ThisGame]
          Happening.CastFromCommandZone -> [WhichTurn.ThisGame]
          -- Rampaging Ursaguana.
          Happening.Attacked -> [WhichTurn.ThisTurn, WhichTurn.ThisGame]
          _ -> [WhichTurn.ThisTurn]
        _ -> False
      sourcesOffend = writesTagged ObjectRef.Codec.codec ["DamageSources"] $ \ref -> case ref of
        ObjectRef.DamageSources sources -> Foldable.notElem (DamageSources.turn sources) [WhichTurn.ThisTurn, WhichTurn.LastTurn]
        _ -> False
   in quantityOffends card || writesScope arrivalOffends card || sourcesOffend card

-- Unprinted: an activated ability that reads how often it resolved or was
-- activated, or what it rolled, this turn, in text holding a colour or subtype
-- word (data/cards/, 2026-12-23: Ashling the Pilgrim, Dragon
-- Whelp, Free-Range Chicken and the rest hold none).
-- Parun.Engine.Game.sameAbility compares such an ability as it stood, so a text
-- change (CR 612.1) between two resolutions would start its count again.
ownHistoryOffends :: CardSpec.Surveyed -> Bool
ownHistoryOffends card =
  let readsHistory = writesQuantity ["TimesHappened", "RollTotalsThisTurn"] $ \quantity -> case quantity of
        Quantity.Type.TimesHappened times -> case TimesHappened.happening times of
          Happening.ToAbility _ -> True
          _ -> False
        Quantity.Type.RollTotalsThisTurn _ -> True
        _ -> False
      swaps everything = zip everything (drop 1 everything <> take 1 everything)
      changes = swaps (fmap TextWord.ColorWord Color.five) <> swaps (fmap TextWord.SubtypeWord Subtype.Type.every)
      changeable ability = Foldable.any (\swap -> Rewrite.rewriteActivatedAbility [swap] ability /= ability) changes
      alone ability = CardSpec.survey ((CardSpec.vanillaFace "Alone" CardSpec.instantLine) {Face.activatedAbilities = [ability]})
   in readsHistory card && Foldable.any (\ability -> readsHistory (alone ability) && changeable ability) (Face.activatedAbilities (CardSpec.surveyedFace card))

-- Unprinted: Holder.Putter read anywhere but an entry rewrite (Land
-- Equilibrium), during whose entry loop Scratch.enteringPutters holds it, or
-- an arrival look-back's count, where Count.snapshotView fills it (MTGJSON
-- AtomicCards, 2026-12-20, `put a (nontoken )?permanent onto`: Arboria
-- alone). Read off the encoding: an EntryR, and a Count whose scope is
-- CardArrivedIn, is skipped whole.
putterOffends :: CardSpec.Surveyed -> Bool
putterOffends card =
  let field name value = case value of
        Value.Object o -> fmap Pair.value (Foldable.find (\(Pair.MkPair (String.MkString k) _) -> k == Text.pack name) (Object.unwrap o))
        _ -> Nothing
      tagOf value = case field "type" value of
        Just (Value.String (String.MkString t)) -> Just t
        _ -> Nothing
      payloadOf = field "value"
      arrivalCount value = case field "scope" value of
        Just scope -> tagOf scope == Just (Text.pack "InHistory") && (payloadOf scope >>= tagOf) == Just (Text.pack "CardArrivedIn")
        Nothing -> False
      sweep value = case value of
        Value.Object o -> not (arrivalCount value || tagOf value == Just (Text.pack "EntryR")) && Foldable.any (sweep . Pair.value) (Object.unwrap o)
        Value.Array a -> Foldable.any sweep (Array.unwrap a)
        Value.String (String.MkString t) -> t == Text.pack "Putter"
        Value.Null _ -> False
        Value.Boolean _ -> False
        Value.Number _ -> False
   in sweep (CardSpec.surveyedEncoding card)

-- Unprinted: a combat-declaration window no printing words (Scryfall,
-- 2026-12-20): PlayerScope.AttackedYou since an upkeep or during a last combat;
-- and any Quantity.DeclaredDuring but "attacked during your last turn",
-- "attacked or blocked since your last upkeep" and "has blocked or been blocked
-- since your last upkeep" -- among them this turn, which
-- Filter.DeclaredThisTurn words, no parts, and "was blocked during your last
-- turn".
combatWindowOffends :: CardSpec.Surveyed -> Bool
combatWindowOffends card =
  let scopeOffends = writesTagged PlayerScope.Codec.codec ["AttackedYou"] $ \scope -> case scope of
        PlayerScope.AttackedYou during _ -> Foldable.elem during [AttackedDuring.SinceTheirLastUpkeep, AttackedDuring.TheirLastCombat]
        _ -> False
      printed =
        [ (AttackedDuring.TheirLastTurn, Set.fromList [CombatPart.Attacker]),
          (AttackedDuring.SinceTheirLastUpkeep, Set.fromList [CombatPart.Attacker, CombatPart.Blocker]),
          (AttackedDuring.SinceTheirLastUpkeep, Set.fromList [CombatPart.Blocker, CombatPart.BlockedCreature])
        ]
      quantityOffends = writesQuantity ["DeclaredDuring"] $ \quantity -> case quantity of
        Quantity.Type.DeclaredDuring during declarations _ -> Foldable.notElem (during, declarations) printed
        _ -> False
   in scopeOffends card || quantityOffends card

-- Unprinted: a look-back over countered abilities, which Count.snapshotView
-- does not build (Scryfall `o:"was countered"`, 2026-12-08, Summoning Trap
-- alone). Read off the scope, so a keyword's tally (Parun.Types.KeywordCount)
-- and a pick's (Parun.Types.OnePer) are swept beside a Count's.
counteredAbilityOffends :: CardSpec.Surveyed -> Bool
counteredAbilityOffends = writesScope $ \scope -> case scope of
  Scope.InHistory (EventShape.Countered trigger) -> CounteringTrigger.countered trigger == CounteredKind.Ability
  _ -> False

-- Does the face write a look-back over countered spells? The accepting
-- direction's witness.
writesCounteredSpellTally :: CardSpec.Surveyed -> Bool
writesCounteredSpellTally = writesScope $ \scope -> case scope of
  Scope.InHistory (EventShape.Countered trigger) -> CounteringTrigger.countered trigger == CounteredKind.Spell
  _ -> False

-- Does the face write a discard tally this game? The accepting direction's
-- witness.
writesGameDiscardTally :: CardSpec.Surveyed -> Bool
writesGameDiscardTally = writesQuantity ["CardsDiscarded"] $ \quantity -> case quantity of
  Quantity.Type.Tallied (TurnTally.CardsDiscarded tally) _ -> DiscardTally.turn tally == WhichTurn.ThisGame
  _ -> False

-- Does the face write a quantity, encoded under one of these tags, that
-- `offends` holds of?
writesQuantity :: [String] -> (Quantity.Type.Quantity -> Bool) -> CardSpec.Surveyed -> Bool
writesQuantity = writesTagged Quantity.Codec.codec

-- Does the face write a look-back scope that `offends` holds of, wherever it
-- sits: a Count's, or the untagged Parun.Types.KeywordTally's?
writesScope :: (Scope.Scope Keyword.Keyword -> Bool) -> CardSpec.Surveyed -> Bool
writesScope = writesTagged (Scope.Codec.codec Keyword.Codec.codec) ["InHistory"]

-- One planted face per position a look-back scope sits in: a Count, a
-- keyword's tally (mobilize's N) and a pick's (Parun.Types.OnePer's
-- CardType).
scopePlantings :: Scope.Scope Keyword.Keyword -> [Face.Face Card.Type.Card]
scopePlantings scope =
  let you = PlayerRef.Relative PlayerRelation.You
      tally = KeywordTally.MkKeywordTally scope (Filter.Type.And [])
      spell effect = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.singleton effect)}
      pick = ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong (SlotName.MkSlotName (Text.pack "picked")) (Filter.Type.And []) HowMany.one Nothing (Just (OnePer.CardType (Just tally))) Set.empty you Nothing False CardSelection.ByChoice False)
   in [ spell (Effect.Draw (Draw.MkDraw you (Quantity.Type.Count (Count.Type.MkCount scope (Filter.Type.And []) Aggregation.Members)) Nothing Nothing Nothing Nothing False)),
        (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.keywords = Map.singleton (Keyword.Mobilize (KeywordCount.Tally tally)) 1},
        spell (Effect.Destroy (Destroy.MkDestroy pick Regenerability.Regenerable Nothing Nothing Nothing))
      ]

-- CR 612.2: does the face mark a colour of mana spent or produced as a word
-- its Oracle text doesn't print ("three white mana"), or leave one it prints
-- unmarked? ManaInstead.OfType's payload is ManaSpent.OfType's without the
-- portion, so its codec reads both.
miswordsMana :: CardSpec.Surveyed -> Bool
miswordsMana card =
  let printed color = Text.isInfixOf (Text.toLower (Text.pack (show color)) <> Text.pack " mana") (Foldable.fold (Face.oracleText (CardSpec.surveyedFace card)))
      misworded instead = case instead of
        ManaInstead.OfType (ManaType.Colored color) wording -> (wording == ColorWording.Written) /= printed color
        ManaInstead.OfType ManaType.Colorless wording -> wording == ColorWording.Written
        ManaInstead.AnyColor -> False
        ManaInstead.ChosenColor -> False
      holds tag = CardSpec.surveyedAtoms (Text.pack tag) card /= 0
   in Foldable.any holds ["ManaSpent", "ManaR"] && writesTagged ManaInstead.Codec.codec ["OfType"] misworded card

-- Does the face write a value, encoded under one of these tags, that
-- `offends` holds of? Read off the encoding, so every position is swept.
writesTagged :: Codec.Codec a -> [String] -> (a -> Bool) -> CardSpec.Surveyed -> Bool
writesTagged codec tags offends card =
  let tagged o = Foldable.any (\tag -> Foldable.elem (Pair.MkPair (String.MkString (Text.pack "type")) (Value.String (String.MkString (Text.pack tag)))) (Object.unwrap o)) tags
      here value = either (const False) offends (Codec.decode codec value)
      sweep value = case value of
        Value.Object o -> (tagged o && here value) || Foldable.any (sweep . Pair.value) (Object.unwrap o)
        Value.Array a -> Foldable.any sweep (Array.unwrap a)
        Value.String _ -> False
        Value.Null _ -> False
        Value.Boolean _ -> False
        Value.Number _ -> False
   in Foldable.any (\tag -> CardSpec.surveyedAtoms (Text.pack tag) card /= 0) tags && sweep (CardSpec.surveyedEncoding card)

-- How many window durations this face writes on a carrier that asks
-- Expiry.begun.
begunWindows :: (CardSpec.Surveyable a) => a -> Int
begunWindows card =
  let window duration = case duration of
        Duration.DuringNextOf _ -> True
        Duration.DuringYourNextTurn -> True
        Duration.DuringThatExtraTurn -> True
        Duration.DuringThatCombatPhase _ -> True
        _ -> False
   in Foldable.length (filter window (askingDurations card))

-- Unprinted: a combat-phase window counted against anything but a bound
-- object's controller, which Parun.Engine.Expiry.arm does not arm. Read off
-- the carriers that ask Expiry.begun, the only ones windowOffends admits.
combatPhaseSeatOffends :: (CardSpec.Surveyable a) => a -> Bool
combatPhaseSeatOffends card =
  let offends duration = case duration of
        Duration.DuringNextOf (NextWindowOf.MkNextWindowOf NextWindow.CombatPhase ref) -> case ref of
          PlayerRef.HolderOfBound Holder.Controller Hop.Itself _ -> False
          _ -> True
        _ -> False
   in Foldable.any offends (askingDurations card)

-- How many UntilNextStepOf durations end at a step's end of a bound object's
-- controller's turn, which Parun.Engine.Expiry.arm stores nothing for. A walk of
-- the encoding, since a Duration sits in many payloads.
boundStepEnds :: CardSpec.Surveyed -> Int
boundStepEnds =
  let named k pairs = fmap Pair.value (filter (\pair -> String.unwrap (Pair.name pair) == Text.pack k) pairs)
      is tag v = case v of
        Value.String t -> String.unwrap t == Text.pack tag
        _ -> False
      keyed k tag v = case v of
        Value.Object x -> Foldable.any (is tag) (named k (Object.unwrap x))
        _ -> False
      bound v = case v of
        Value.Object x ->
          Foldable.any (is "HolderOfBound") (named "type" (Object.unwrap x))
            && Foldable.any (\w -> keyed "holder" "Controller" w && keyed "hop" "Itself" w) (named "value" (Object.unwrap x))
        _ -> False
      offends next = keyed "edge" "Ends" next && Foldable.any bound (named "player" (case next of Value.Object x -> Object.unwrap x; _ -> []))
      walk value = case value of
        Value.Array a -> Foldable.sum (fmap walk (Array.unwrap a))
        Value.Object o ->
          let pairs = Object.unwrap o
              here = do
                Monad.guard (Foldable.any (is "UntilNextStepOf") (named "type" pairs))
                filter offends (named "value" pairs)
           in Foldable.length here + Foldable.sum (fmap (walk . Pair.value) pairs)
        Value.String _ -> 0
        Value.Null _ -> 0
        Value.Boolean _ -> 0
        Value.Number _ -> 0
   in CardSpec.surveyedWalk (Text.pack "UntilNextStepOf") walk

-- Does the face read the controller of a bound object where its text names an
-- owner and neither a controller nor any other player (CR 108.3; Extirpate's
-- "its owner's graveyard"), or of the card a departed permanent became, which
-- has none (CR 108.4a) and whose permanent has a slot of its own
-- (Binding.departedPermanent)?
ownerAsControllerOffends :: CardSpec.Surveyed -> Bool
ownerAsControllerOffends card =
  let text = maybe Text.empty Text.Extra.withoutReminders (Face.oracleText (CardSpec.surveyedFace card))
      says needle = Text.isInfixOf (Text.pack needle) text
      onlyOwner = says "owner" && not (Foldable.any says ["control", "opponent", "a player", "each player", "players"])
      reads_ slots = onlyOwner || Foldable.elem Binding.departedCard slots
   in writesTagged
        PlayerRef.Codec.codec
        ["HolderOfBound", "HoldersOfBound"]
        ( \ref -> case ref of
            PlayerRef.HolderOfBound Holder.Controller Hop.Itself slot -> reads_ [slot]
            PlayerRef.HoldersOfBound Holder.Controller Hop.Itself slots -> reads_ (Foldable.toList slots)
            _ -> False
        )
        card

-- The duration of each effect this face writes on a carrier that asks
-- Expiry.begun.
askingDurations :: (CardSpec.Surveyable a) => a -> [Duration.Duration]
askingDurations card =
  let asking effect = case effect of
        Effect.AffectPlayers e -> Just (AffectPlayers.duration e)
        Effect.ForbidAttack e -> Just (ForbidAttack.duration e)
        Effect.RequireAttack e -> Just (RequireAttack.duration e)
        Effect.GrantPlayFromExile e -> Just (GrantPlayFromExile.duration e)
        Effect.GrantCopyCast e -> Just (GrantCopyCast.duration e)
        Effect.SkipPhase e -> Just (SkipPhase.duration e)
        Effect.Prohibit e -> Just (Prohibit.duration e)
        Effect.LaterPayment e -> Just (LaterPayment.duration e)
        _ -> Nothing
   in Maybe.mapMaybe asking (CardSpec.cardAuthoredEffects card)

-- | The discard of the cards a ref names, binding nothing.
discardsThese :: ObjectRef.ObjectRef -> Effect.Effect card ability
discardsThese ref = Effect.Discard (Discard.These (TheseDiscard.MkTheseDiscard ref Nothing))

-- CR 611.2a: PermissionLimit.OncePerEffect's one use is the stored row
-- Parun.Engine.PlayerEffect.spendCastPermission drops, so it has a use only on
-- a CastFrom a resolution stores; on a static ability's permission or a
-- die-roll modifier it has none, and offends. Counted against the ENCODED face
-- for jsonAtoms' reason.
oncePerEffectOffends :: CardSpec.Surveyed -> Bool
oncePerEffectOffends card = CardSpec.surveyedAtoms (Text.pack "OncePerEffect") card /= storedOncePerEffects card

-- How many OncePerEffect budgets this face writes on a stored permission.
storedOncePerEffects :: (CardSpec.Surveyable a) => a -> Int
storedOncePerEffects card =
  let stored effect = case effect of
        Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ (PlayerEffect.CastFrom grant)) -> CastFromZone.limit grant == PermissionLimit.OncePerEffect
        _ -> False
   in Foldable.length (filter stored (CardSpec.cardAuthoredEffects card))

-- CR 611.2c: Effect.GrantPlayFromExile stamps the cards it finds as it
-- resolves, so "a card exiled with [this object]" written with it misses a card
-- exiled later. PlayerEffect.CastFrom over PermissionPool.InExiledPile reads the
-- pile live.
grantsOverPile :: (CardSpec.Surveyable a) => a -> Bool
grantsOverPile card =
  let offends effect = case effect of
        Effect.GrantPlayFromExile grant -> overPile (GrantPlayFromExile.ref grant)
        _ -> False
   in Foldable.any offends (CardSpec.cardAuthoredEffects card)

-- CR 707.10: a spell's exile pile is shared with its copies as what paid for it
-- (Parun.Engine.Game.sharePaidExiles), which a card its own cast trigger exiled
-- did not. Whether the trigger exiles is not asked, erring towards rejecting.
castTriggerPileOffends :: Card.Type.Card -> Bool
castTriggerPileOffends card =
  Foldable.any (Foldable.any ((== TriggerCondition.SpellCast SpellCast.self) . TriggeredAbility.condition) . Face.triggeredAbilities) (Card.Type.faces card)
    && Monoid.getAny (Mentions.cardNames Mentions.readsExilePile card)

-- Does this reference name the source's pile, alone or among other cards?
overPile :: ObjectRef.ObjectRef -> Bool
overPile ref = case ref of
  ObjectRef.EachCardInExiledPile _ -> True
  ObjectRef.AllOf refs -> Foldable.any overPile refs
  _ -> False

-- CR 607.2h: a trigger on the bearer's own permission (SpellCast.thisWay,
-- PlaysLand.thisWay) is matched by the permission's source alone, so a second
-- permission on the bearer would answer for the first, and an ordinal or a copy
-- never reads the permission. Counted against the ENCODED face for jsonAtoms'
-- reason, so one anywhere but the face's own triggered abilities offends.
thisWayOffends :: CardSpec.Surveyed -> Bool
thisWayOffends card =
  let face = CardSpec.surveyedFace card
      printed condition = case condition of
        TriggerCondition.AnyOf conditions -> Foldable.concatMap printed conditions
        TriggerCondition.SpellCast cast | SpellCast.thisWay cast -> [Maybe.isNothing (SpellCast.ordinal cast) && SpellCast.copies cast == Copies.NoCopies]
        TriggerCondition.PlayerPlaysLand played | PlaysLand.thisWay played -> [True]
        _ -> []
      own = Foldable.concatMap (printed . TriggeredAbility.condition) (Face.triggeredAbilities face)
      permissions = do
        PlayerEffect.CastFrom grant <- fmap PlayerStaticAbility.effect (Face.playerAbilities face)
        pure grant
      walk value = case value of
        Value.Array a -> Foldable.sum (fmap walk (Array.unwrap a))
        Value.Object o -> Foldable.sum (fmap (\pair -> (if String.unwrap (Pair.name pair) == Text.pack "thisWay" then 1 else 0) + walk (Pair.value pair)) (Object.unwrap o))
        Value.String _ -> 0
        Value.Null _ -> 0
        Value.Boolean _ -> 0
        Value.Number _ -> 0
      written = if Foldable.any (\tag -> CardSpec.surveyedAtoms (Text.pack tag) card > 0) ["SpellCast", "PlayerPlaysLand"] then walk (CardSpec.surveyedEncoding card) else 0 :: Int
   in written /= Foldable.length own || (written > 0 && not (Foldable.length permissions == 1 && Foldable.and own))

-- CR 707.9b: CopyPowerToughness.Own reads the copying object's own values
-- (Projection.View.applyCopyException), which a token copy (CR 707.1) or a copy
-- of a stack object has none of, so the engine copies the numbers unchanged.
-- No printed card writes either, and this keeps it out of card data.
ownPowerToughnessOffends :: (CardSpec.Surveyable a) => a -> Bool
ownPowerToughnessOffends card =
  let own exception = exception == CopyException.SetPowerToughness CopyPowerToughness.Own
      offends effect = case effect of
        Effect.CreateCopy e -> Foldable.any own (CreateCopy.exceptions e)
        Effect.CopyStackObject e -> Foldable.any own (CopyStackObject.exceptions e)
        _ -> False
   in Foldable.any offends (CardSpec.cardAuthoredEffects card)

-- Unprinted: a resolving copy effect whose colors a player chooses, which only
-- Parun.Engine.Event.Copy.becomeCopyAs asks for.
chosenColorsOffend :: (CardSpec.Surveyable a) => a -> Bool
chosenColorsOffend card =
  let chosen exception = case exception of
        CopyException.ChooseColors _ -> True
        _ -> False
      offends effect = case effect of
        Effect.CreateCopy e -> Foldable.any chosen (CreateCopy.exceptions e)
        Effect.CopyStackObject e -> Foldable.any chosen (CopyStackObject.exceptions e)
        Effect.BecomeCopy e -> Foldable.any chosen (BecomeCopy.exceptions e)
        _ -> False
   in Foldable.any offends (CardSpec.cardAuthoredEffects card)

-- CR 611.2a: Duration.UntilUsed arms Expiry.WhenUsed, which only
-- Parun.Engine.PlayerEffect's spending functions end early, on a stored player
-- effect castUse, manaCostUse or adaptUse answers for, and a delayed trigger's
-- firing (CR 603.7b, Parun.Engine.Expiry.usesLeft). Anywhere else it would
-- last until cleanup or for good, so it offends. Counted against the ENCODED face, so a
-- carrier cardAuthoredEffects misses is an offence rather than a blind spot.
untilUsedOffends :: CardSpec.Surveyed -> Bool
untilUsedOffends card = Foldable.sum (fmap (\tag -> CardSpec.surveyedAtoms (Text.pack tag) card) ["UntilUsed", "UntilNextUsed"]) /= spendableUntilUseds card

-- Unprinted: a static ability printing PlayerEffect.SpellsYouCast, which
-- Parun.Engine.PlayerEffect.spellKeywords reads off stored rows alone; Quandrix,
-- the Proof's is a Modification of the spells. Counted against the encoding, so
-- a carrier cardAuthoredEffects misses offends.
spellsYouCastOffends :: CardSpec.Surveyed -> Bool
spellsYouCastOffends card =
  let stored = do
        Effect.AffectPlayers affect <- CardSpec.cardAuthoredEffects card
        PlayerEffect.SpellsYouCast _ _ <- [AffectPlayers.effect affect]
        pure ()
   in CardSpec.surveyedAtoms (Text.pack "SpellsYouCast") card /= Foldable.length stored

-- Unprinted: a SpendManaAsThough clause about a mana cost
-- (SpendManaAsThough.manaCost) in any shape but North Star's: every mana as
-- every type (Parun.Engine.Cast applies it as ManaSpending.AnyTypeOn, which
-- reads neither field), never `only`, about casting a spell, and on a one-shot
-- player effect binding no slot (Parun.Engine.PlayerEffect.manaCostGrants
-- reads no other). Counted against the encoding, so a carrier
-- cardAuthoredEffects misses offends.
manaCostClauseOffends :: CardSpec.Surveyed -> Bool
manaCostClauseOffends card =
  let northStar effect = case effect of
        Effect.AffectPlayers (AffectPlayers.MkAffectPlayers (Duration.UntilUsed Nothing WhileLimit.UntilEndOfTurn) _ (PlayerEffect.SpendManaAsThough clause)) ->
          SpendManaAsThough.manaCost clause
            && SpendManaAsThough.which clause == ManaFilter.Any
            && SpendManaAsThough.asThough clause == Mana.everyManaType
            && not (SpendManaAsThough.only clause)
            && case SpendManaAsThough.scope clause of
              SpendScope.Casting _ -> True
              _ -> False
        _ -> False
   in keysHeld (Text.pack "manaCost") (== Value.Boolean (Boolean.MkBoolean True)) (CardSpec.surveyedEncoding card) /= Foldable.length (filter northStar (CardSpec.cardAuthoredEffects card))

-- How many objects in an encoding hold `key` at a value `holds` accepts: an
-- externally tagged arm's tag, or a field.
keysHeld :: Text.Text -> (Value.Value -> Bool) -> Value.Value -> Int
keysHeld key holds value = case value of
  Value.Object o -> Foldable.length (filter (\pair -> String.unwrap (Pair.name pair) == key && holds (Pair.value pair)) (Object.unwrap o)) + Foldable.sum (fmap (keysHeld key holds . Pair.value) (Object.unwrap o))
  Value.Array a -> Foldable.sum (fmap (keysHeld key holds) (Array.unwrap a))
  _ -> 0

-- How many UntilUsed durations this face writes where a cast, a land play, an
-- adapt or a delayed trigger's firing uses them up.
spendableUntilUseds :: (CardSpec.Surveyable a) => a -> Int
spendableUntilUseds card =
  let spendable effect = case effect of
        Effect.AffectPlayers (AffectPlayers.MkAffectPlayers (Duration.UntilUsed used _) _ playerEffect) ->
          Maybe.isJust (PlayerEffect.Engine.castUse playerEffect)
            -- A cast its caster chooses to use it on binds no "that spell".
            || (Maybe.isNothing used && Maybe.isJust (PlayerEffect.Engine.manaCostUse playerEffect))
            -- An adapt binds no "that spell" (Parun.Engine.Cast.bindUser).
            || (Maybe.isNothing used && Maybe.isJust (PlayerEffect.Engine.adaptUse playerEffect))
        -- A delayed trigger binds its own "that spell" off the event it
        -- watches, so a slot here would bind nothing.
        Effect.ArmDelayedTrigger arm -> ArmDelayedTrigger.duration arm == Just (Duration.UntilUsed Nothing WhileLimit.UntilEndOfTurn)
        _ -> False
   in Foldable.length (filter spendable (CardSpec.cardAuthoredEffects card))

-- CR 400.7j / 608.2h: Scope.OverBound's AsBound reading finds a bound arrival
-- only in a public zone or where it was revealed (Parun.Engine.Count's
-- findableAfterMove), so counting one that a MoveToZone put unrevealed into a
-- hand or library by a characteristic always reads nothing; "returned this way"
-- is BoundReading.BeforeMove (Nurturing Pixie). Exempt: a move whose ref is a
-- revealed slot's (Dark Confidant), and a count of the CARDS moved, which asks
-- no characteristic (CR 713.8e, Paradoxical Outcome).
hiddenMoveCountOffends :: CardSpec.Surveyed -> Bool
hiddenMoveCountOffends card = hiddenMoveCountOffendsIn (CardSpec.surveyedAuthoredEffects card) (CardSpec.cardCounts (CardSpec.surveyedFace card)) (CardSpec.surveyedEncoding card)

-- hiddenMoveCountOffends over a face's effects, its counts and its encoding,
-- which is where a clause condition's Count is reached too.
hiddenMoveCountOffendsIn :: [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> [Count.Type.Count Quantity.Type.Quantity] -> Value.Value -> Bool
hiddenMoveCountOffendsIn effects counts encoded =
  let conjuncts f = case f of
        Filter.Type.And fs -> Foldable.concatMap conjuncts fs
        _ -> [f]
      ofCards slot count =
        Count.Type.scope count == Scope.OverBound BoundReading.AsBound slot
          && Foldable.elem (Filter.Type.Not Filter.Type.IsToken) (conjuncts (Count.Type.filter count))
          && Count.countsWithoutCharacteristics (Count.Type.aggregation count) (Count.Type.filter count)
   in Foldable.any (\slot -> FilterPositionLintSpec.occurrences (asBound slot) encoded > Foldable.length (filter (ofCards slot) counts)) (hiddenMoveSlots effects)

-- The slots a MoveToZone binds to its arrivals in a hidden zone, its ref not
-- a revealed slot's.
hiddenMoveSlots :: [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> [SlotName.SlotName]
hiddenMoveSlots effects =
  let revealed = do
        Effect.Reveal r <- effects
        Just slot <- [Reveal.slot r]
        pure slot
      unrevealed ref = case ref of
        ObjectRef.InSlot slot -> Foldable.notElem slot revealed
        _ -> True
   in do
        Effect.MoveToZone m <- effects
        Monad.guard (Game.isHiddenZone (MoveToZone.zone m))
        Monad.guard (unrevealed (MoveToZone.ref m))
        Just slot <- [MoveToZone.slot m]
        pure slot

-- CR 731.3c / 713.8c: does the face read ONE holder of the cards a battlefield
-- permanent became, which PlayerRef.HolderOfBound answers nobody for where a
-- merged or melded permanent became two (Release to the Wind's "its owner")?
-- PlayerRef.HoldersOfBound reads every card. The permanent is the ability's
-- source or a target from a pool with permanents in it; Binding.handArrival can
-- be one's cards too (Firestorm Phoenix).
mergedArrivalOffends :: CardSpec.Surveyed -> Bool
mergedArrivalOffends card =
  let face = CardSpec.surveyedFace card
      ofPermanents = Map.keysSet . Map.filter (Card.poolWithin Pool.Creatures . TargetSlot.pool)
      permanents = Set.insert Binding.triggerSource (foldMap (ofPermanents . Modal.allTargetSlots) (CardSpec.faceModals face))
      arrivals = Set.insert Binding.handArrival . Set.fromList $ do
        Effect.MoveToZone m <- CardSpec.surveyedAuthoredEffects card
        Monad.guard (MoveToZone.zone m /= Zone.Battlefield)
        ObjectRef.InSlot from <- [MoveToZone.ref m]
        Monad.guard (Set.member from permanents)
        Foldable.toList (MoveToZone.slot m)
   in writesTagged
        PlayerRef.Codec.codec
        ["HolderOfBound"]
        ( \ref -> case ref of
            PlayerRef.HolderOfBound _ Hop.Itself slot -> Set.member slot arrivals
            _ -> False
        )
        card

-- CR 113.7a / 603.4 / 608.2h: how many battlefield counts a resolving ability
-- takes of its own source that ask it for a quality or an amount. A source that
-- has left is no resident, so each reads nothing where Scope.OverBound on
-- `self` reads it as it last existed. An intervening "if" and a mode resolve;
-- the rest of an ability, and what is asked while the source is there (a
-- duration, a static ability, an entry replacement), does not.
standingSourceReads :: Value.Value -> Int
standingSourceReads =
  let source = FilterPositionLintSpec.atomJson Filter.Type.IsSource
      text = Value.String . String.MkString . Text.pack
      fields v = case v of Value.Object o -> Object.unwrap o; _ -> []
      conjuncts v = case (valuesUnder "type" (fields v), valuesUnder "value" (fields v)) of
        ([t], [Value.Array a]) | t == text "And" -> Foldable.concatMap conjuncts (Array.unwrap a)
        _ -> [v]
      onBattlefield v = valuesUnder "type" (fields v) == [text "InZone"] && Foldable.concatMap (valuesUnder "zone" . fields) (valuesUnder "value" (fields v)) == [text "Battlefield"]
      members v = valuesUnder "type" (fields v) == [text "Members"]
      offends pairs =
        let asked = Foldable.concatMap conjuncts (valuesUnder "filter" pairs)
         in Foldable.any onBattlefield (valuesUnder "scope" pairs)
              && Foldable.elem source asked
              && (Foldable.any (/= source) asked || not (Foldable.all members (valuesUnder "aggregation" pairs)))
   in resolvingReads offends

-- CR 113.7a / 608.2h / 303.4b: how many times a resolving ability asks what its
-- own source is attached to by Filter.HasAttached, which a source that has left
-- is no longer among. Filter.IsHostOfSource answers with the host it had.
standingHostReads :: Value.Value -> Int
standingHostReads =
  let attached = FilterPositionLintSpec.atomJson (Filter.Type.HasAttached Filter.Type.IsSource)
   in resolvingReads (\pairs -> Value.Object (Object.MkObject pairs) == attached)

-- The cards standingHostReads finds, and why each stays.
standingHostReaders :: [String]
standingHostReaders =
  -- The effect touches only the Aura.
  ["Kjeldoran Pride"]
    -- The exclusion was settled as the target was chosen.
    <> ["Due Diligence", "Pain for All", "Veteran's Voice"]
    -- The same exclusion, and a copy that ends as the Aura leaves.
    <> ["Secret Invasion"]

-- The values under a key.
valuesUnder :: String -> [Pair.Pair Value.Value] -> [Value.Value]
valuesUnder key = fmap Pair.value . filter ((== Text.pack key) . String.unwrap . Pair.name)

-- How many objects satisfying `offends` an encoding holds where a resolving
-- ability reads them. A static ability an effect gives is read afterwards, as is
-- what a card it conjures says (Giant Secrets' Aether Tunnel).
resolvingReads :: ([Pair.Pair Value.Value] -> Bool) -> Value.Value -> Int
resolvingReads offends =
  let resolves = fmap Text.pack ["intervening", "modes"]
      stands = fmap Text.pack ["combatRestrictions", "duration", "modifications", "replacementEffects", "restrictions", "staticAbilities", "while"]
      go resolving v = case v of
        Value.Array a -> Foldable.sum (fmap (go resolving) (Array.unwrap a))
        Value.Object o ->
          let pairs = Object.unwrap o
              ability = not (Foldable.null (valuesUnder "modal" pairs)) || not (Foldable.null (valuesUnder "affected" pairs) || Foldable.null (valuesUnder "modifications" pairs))
              at key = Foldable.elem key resolves || (resolving && not ability && Foldable.notElem key stands)
           in fromEnum (resolving && offends pairs) + Foldable.sum (fmap (\p -> go (at (String.unwrap (Pair.name p))) (Pair.value p)) pairs)
        Value.String _ -> 0
        Value.Null _ -> 0
        Value.Boolean _ -> 0
        Value.Number _ -> 0
   in go False

-- The wire tags of everything that rolls or rerolls a die (CR 706.1).
diceTags :: [String]
diceTags = ["EachTwice", "ExtraIgnoring", "RerollStoredResults", "Reroll", "Rethrow", "RollD20Instead", "RollDie", "RollPlanarDie", "RollToVisit"]

-- The wire tags of every read of a pile linked to the source (CR 607.2).
exilePileTags :: [Text.Text]
exilePileTags =
  fmap
    Text.pack
    [ "AgainstExiledPile",
      "AgainstLastCardExiledWith",
      "CardsExiledWithSource",
      "EachCardInExiledPile",
      "EverExiledWithSource",
      "ExiledCard",
      "ExiledWithSource",
      "InExiledPile",
      "InPile",
      "IsExiledWithSource",
      "IsLastExiledWithSource",
      "OwnersOfExiledBy",
      "SetCreatureSubtypesOfLastCardExiledWith",
      "SharedIn",
      "SourceExiledCard"
    ]

-- The cards standingSourceReads finds, and why each stays.
standingSourceReaders :: [String]
standingSourceReaders =
  -- The amount or the condition matters to the source alone.
  ["Inferno of the Star Mounts", "The Fallen Apart", "Togglodyte", "_____ _____ Rocketship"]
    -- No counter is removed from a source that has left, so "if you can't"
    -- holds.
    <> ["Cocoon"]
    -- CR 701.54e: a creature off the battlefield is no Ring-bearer, as Sauron's
    -- ruling has it.
    <> ["Frodo, Adventurous Hobbit", "Sauron, the Necromancer"]
    -- docs/decisions/whether-a-departed-meld-card-is-still-one-you-own-and-control.md
    <> ["Gisela, the Broken Blade", "Graf Rats", "Hanweir Battlements", "Mishra, Claimed by Gix", "Titania, Voice of Gaea", "Urza, Lord Protector", "Vanille, Cheerful l'Cie"]

-- Every last known read of the source in an encoding as the battlefield count
-- standingSourceReads rejects.
standing :: Value.Value -> Value.Value
standing v = case v of
  Value.Array (Array.MkArray vs) -> Value.Array (Array.MkArray (fmap standing vs))
  Value.Object (Object.MkObject ps) ->
    let named key = (== Text.pack key) . String.unwrap . Pair.name
        lastKnown = Foldable.any (\p -> named "scope" p && Pair.value p == asBound Binding.triggerSource) ps
        battlefield = Codec.encode (Scope.Codec.codec Keyword.Codec.codec) (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)) :: Scope.Scope Keyword.Keyword)
        both f = Value.Object (Object.MkObject [Pair.MkPair (String.MkString (Text.pack "type")) (Value.String (String.MkString (Text.pack "And"))), Pair.MkPair (String.MkString (Text.pack "value")) (Value.Array (Array.MkArray [FilterPositionLintSpec.atomJson Filter.Type.IsSource, f]))])
        rewritten p
          | lastKnown && named "scope" p = p {Pair.value = battlefield}
          | lastKnown && named "filter" p = p {Pair.value = both (Pair.value p)}
          | otherwise = p {Pair.value = standing (Pair.value p)}
     in Value.Object (Object.MkObject (fmap rewritten ps))
  Value.String _ -> v
  Value.Null _ -> v
  Value.Boolean _ -> v
  Value.Number _ -> v

-- Scope.OverBound's AsBound reading of a slot, encoded, as a needle.
asBound :: SlotName.SlotName -> Value.Value
asBound slot = Codec.encode (Scope.Codec.codec Keyword.Codec.codec) (Scope.OverBound BoundReading.AsBound slot :: Scope.Scope Keyword.Keyword)

-- The refs that move at most ONE object, and so bind the singular shape
-- whatever the board holds. A TopOfLibrary is `depth` cards PER LIBRARY, so it
-- qualifies only at a LITERAL depth of one over a PlayerRef naming a single
-- library. A COMPUTED depth (Commune with Lava's X) may always be more than
-- one.
movesAtMostOne :: ObjectRef.ObjectRef -> Bool
movesAtMostOne ref = case ref of
  ObjectRef.InSlot _ -> True
  ObjectRef.EachMatching _ -> False
  ObjectRef.EachCardInGraveyard {} -> False
  ObjectRef.EachCardInYourHand -> False
  ObjectRef.EachCardInHiddenZone {} -> False
  ObjectRef.EachCard _ -> False
  ObjectRef.EachCommander _ -> False
  ObjectRef.EachAnywhere _ -> False
  -- CR 607.3 is what makes this one plural even where the card's own
  -- words are singular: an ability referring to "the exiled card" whose
  -- linked ability exiled several performs its action on each of them.
  ObjectRef.EachCardInExiledPile _ -> False
  ObjectRef.EachCardEncodedOnSource {} -> False
  ObjectRef.EachSpell _ -> False
  ObjectRef.EachAbility _ -> False
  ObjectRef.EachOnStack _ -> False
  ObjectRef.Players _ -> False
  ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary player depth _ _ _) -> case depth of
    Quantity.Type.Literal n -> n <= 1 && namesOneSeat player
    _ -> False
  -- FALSE however narrow the seat and however small the count: a walk
  -- ends where the count of matches is met, and nothing about the ref
  -- bounds how many cards it passes first. The same reading the computed
  -- depth above gets -- this lint asks what a card may be written as.
  ObjectRef.TopOfLibraryUntil {} -> False
  -- TopOfLibrary's reading over CR 404.1's ordered pile.
  ObjectRef.TopOfGraveyard (TopOfGraveyard.MkTopOfGraveyard player depth _ _) -> case depth of
    Quantity.Type.Literal n -> n <= 1 && namesOneSeat player
    _ -> False
  -- The ref's COUNT per CHOOSER: the resolving controller chooses once
  -- however many graveyards the scope draws candidates from, where
  -- Exhume's "each player" is one choice each and so several cards on
  -- any board with more than one stocked graveyard. A count above one
  -- -- Fall of the Thran's printed two -- is plural under either
  -- chooser, and a COMPUTED count is plural whatever the board would
  -- make it, TopOfLibrary's reading above and for its reason.
  ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard chooser _ _ count _ _) ->
    atMostOne count && case chooser of
      Chooser.TheController -> True
      Chooser.EachInScope -> False
      -- One card per graveyard, so EachInScope's answer.
      Chooser.TheControllerInEach -> False
      -- One chooser, so one card -- TheController's answer with the
      -- chooser named by a slot instead of by CR 608.2c.
      Chooser.BoundInSlot _ -> True
  -- One card per CHOOSER again, and here the PlayerRef names the
  -- choosers: Karn Liberated's targeted seat exiles one card, and "each
  -- player" would be one each. The same per-seat count TopOfLibrary
  -- takes of its own PlayerRef, which is why they share namesOneSeat.
  -- Aquatic Subtlety's printed two makes the same seat plural, as does
  -- The Great Aurora's "any number", and a COMPUTED count is plural
  -- whatever the board would make it.
  ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand player _ count _) -> atMostOne count && namesOneSeat player
  -- One card per ONE seat, so the ref's own count is the whole of it: a
  -- chooser names a single seat or nobody, where ChosenCardInHand's
  -- PlayerRef above may name several hands. A COMPUTED count is plural
  -- here whatever the board would make it, TopOfLibrary's reading above
  -- and for its reason.
  ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong _ _ count _ _ _ _ _ _ _ _) -> atMostOne count
  -- FALSE where the arm above is True, which is the whole difference
  -- between them: "all" takes every member that matches, and nothing
  -- about the ref bounds how many a group holds.
  ObjectRef.EachCardFromAmong {} -> False
  -- One card per SEAT, the arm above's answer with randomness in the
  -- chooser's place: Merfolk Spy's slot names one seat and so one card,
  -- and Fall's printed two makes the same seat plural. A COMPUTED count
  -- is plural whatever the board would make it, ChosenCardFromAmong's
  -- reading above and for its reason.
  ObjectRef.RandomCard (RandomCard.MkRandomCard _ player _ count) -> case count of
    Quantity.Type.Literal n -> n <= 1 && namesOneSeat player
    _ -> False
  -- One card per GRAVEYARD, the arm above one zone over: randomness picks
  -- out of each graveyard the scope names, so a scope naming several is
  -- plural however small the count -- which is why this arm asks the
  -- SCOPE where ChosenCardInGraveyard above asks its chooser. A COMPUTED
  -- count is plural whatever the board would make it, that arm's reading
  -- and for its reason.
  ObjectRef.RandomCardInGraveyard (RandomCardInGraveyard.MkRandomCardInGraveyard scope _ count) -> case count of
    Quantity.Type.Literal n -> n <= 1 && namesOneGraveyard scope
    _ -> False
  -- TRUE for one permanent however many match, and for a printed ceiling
  -- of one, TopOfLibrary's answer; FALSE, EachCardFromAmong's answer
  -- over the battlefield, where "any number" states no bound.
  ObjectRef.ChosenPermanents (ChosenPermanents.MkChosenPermanents _ _ count _ _ _ _ _) -> atMostOne count
  -- FALSE: every attachment to a host moves, however many there are.
  ObjectRef.AttachedToBound _ -> False
  -- TRUE, InSlot's answer: what the slot's creature attacks.
  ObjectRef.AttackedBy _ -> True
  -- TRUE, InSlot's answer: the one host of what the slot holds (CR 701.3a).
  ObjectRef.HostOfBound _ -> True
  -- One player, the latest damage's.
  ObjectRef.LastDamagerController _ -> True
  -- FALSE: every source the damage admits, however many dealt it.
  ObjectRef.DamageSources _ -> False
  -- TRUE, InSlot's answer: the slot's object, followed.
  ObjectRef.FromAnywhere _ -> True
  -- What the grant's own reference names.
  ObjectRef.AtGrant inner -> movesAtMostOne inner
  ObjectRef.Specific oids -> Set.size oids <= 1
  -- TRUE: one draw or pick names one object, however many the pool holds.
  ObjectRef.OneAmong _ _ -> True
  -- FALSE: several refs together name several objects.
  ObjectRef.AllOf _ -> False

-- Does a choice's count name at most one? A COMPUTED count is plural
-- whatever the board would make it, TopOfLibrary's reading above.
atMostOne :: HowMany.HowMany -> Bool
atMostOne count = case count of
  HowMany.Exactly (Quantity.Type.Literal n) -> n <= 1
  HowMany.UpTo (Just (Quantity.Type.Literal n)) -> n <= 1
  _ -> False

-- A strict comparison against every other player leaves at most one.
strictSuperlative :: Superlative.Superlative -> Bool
strictSuperlative leading = Foldable.elem (Superlative.comparison leading) [Comparison.GreaterThan, Comparison.LessThan]

-- namesOneSeat one type over, for the scope that says WHOSE zone (CR
-- 400.1): a slot holds one player and CR 108.4's controller is one
-- player, where the plural PlayerScopes are the whole table, the opponents
-- or a team. A strict Superlative is at most one by its own rule.
namesOneGraveyard :: ZoneScope.ZoneScope -> Bool
namesOneGraveyard scope = case scope of
  ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You) -> True
  ZoneScope.Scoped (PlayerScope.Related PlayerRelation.Opponent) -> False
  ZoneScope.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer) -> False
  ZoneScope.Scoped (PlayerScope.Related PlayerRelation.Teammate) -> False
  ZoneScope.Scoped (PlayerScope.Related PlayerRelation.YourTeam) -> False
  ZoneScope.Scoped (PlayerScope.Related PlayerRelation.AnotherPlayer) -> False
  ZoneScope.Scoped (PlayerScope.Superlative leading) -> strictSuperlative leading
  -- A shared team turn has several active players (CR 805.4a), and a
  -- combat several defending ones (CR 802.2a).
  ZoneScope.Scoped (PlayerScope.InRole PlayerRole.Active) -> False
  ZoneScope.Scoped (PlayerScope.InRole PlayerRole.Defending) -> False
  -- CR 726.3 / 727.3: at most one seat.
  ZoneScope.Scoped (PlayerScope.InRole (PlayerRole.Holding _)) -> True
  ZoneScope.Scoped (PlayerScope.NamedBySource SourcePlayer.Chosen) -> True
  ZoneScope.Scoped (PlayerScope.NamedBySource SourcePlayer.Owner) -> True
  ZoneScope.Scoped (PlayerScope.NamedBySource SourcePlayer.Controller) -> True
  ZoneScope.Scoped (PlayerScope.NamedBySource SourcePlayer.Enchanted) -> True
  ZoneScope.Scoped (PlayerScope.NamedBySource SourcePlayer.HostController) -> True
  -- CR 508.5a: one specific defending player.
  ZoneScope.Scoped (PlayerScope.NamedBySource SourcePlayer.Defending) -> True
  -- A creature may block several players' attackers.
  ZoneScope.Scoped (PlayerScope.NamedBySource SourcePlayer.Attacking) -> False
  -- One creature may attack a player in each of several combats.
  ZoneScope.Scoped (PlayerScope.NamedBySource SourcePlayer.AttackedThisTurn) -> False
  -- Several players may have chosen one word.
  ZoneScope.Scoped (PlayerScope.NamedBySource (SourcePlayer.LastChoseWord _)) -> False
  -- Several opponents may each have attacked you.
  ZoneScope.Scoped PlayerScope.AttackedYou {} -> False
  ZoneScope.InSlot _ -> True
  ZoneScope.ControllerOfBound _ _ -> True
  ZoneScope.BoundPlayer _ -> True

-- Does a stored player effect except several seats (Unprinted, see its
-- lint)? Exhaustive, so a new carrier arm breaks this build.
allButOffends :: AffectedPlayers.AffectedPlayers PlayerRef.PlayerRef -> Bool
allButOffends affected = case affected of
  AffectedPlayers.Scoped _ -> False
  AffectedPlayers.Named _ -> False
  AffectedPlayers.AllBut player -> not (namesOneSeat player)

-- Does a player effect wait for a win over players no resolution names
-- (Unprinted, see its lint)?
winOffends :: (AffectedPlayers.AffectedPlayers PlayerRef.PlayerRef, PlayerEffect.PlayerEffect) -> Bool
winOffends (affected, effect) = case (effect, affected) of
  (PlayerEffect.WinsOnceGone _, AffectedPlayers.Named _) -> False
  (PlayerEffect.WinsOnceGone _, _) -> True
  _ -> False

-- Does this PlayerRef name at most ONE seat? A per-player count over it
-- -- a library's top card, a card chosen out of a hand -- moves at most
-- one object exactly when it does.
namesOneSeat :: PlayerRef.PlayerRef -> Bool
namesOneSeat player = case player of
  PlayerRef.Relative PlayerRelation.You -> True
  PlayerRef.Relative PlayerRelation.Opponent -> False
  -- The whole table -- Relative AnyPlayer's answer, which this relation is.
  PlayerRef.Relative PlayerRelation.AnyPlayer -> False
  -- CR 102.3's teammates, of whom a team of three has two.
  PlayerRef.Relative PlayerRelation.Teammate -> False
  -- CR 102.4's you and your teammates.
  PlayerRef.Relative PlayerRelation.YourTeam -> False
  -- The whole table but one seat, EachPlayerExcept's answer below.
  PlayerRef.Relative PlayerRelation.AnotherPlayer -> False
  PlayerRef.InSlot _ -> True
  -- A SET -- the arm above's plural, and the whole of what parts them.
  PlayerRef.EachInSlot _ -> False
  -- The whole table but one seat -- Relative AnyPlayer's answer, and for its
  -- reason.
  PlayerRef.EachPlayerExcept _ -> False
  -- The opponents but one seat -- the arm above's answer, for its reason.
  PlayerRef.EachOpponentExcept _ -> False
  -- One seat only for You -- Relative's answer, from another perspective.
  PlayerRef.RelativeToBound relation _ -> namesOneSeat (PlayerRef.Relative relation)
  -- One seat -- InSlot's answer. Unreachable from card data, which
  -- Parun.FilterPositionLintSpec's Specific sweep enforces.
  PlayerRef.Specific _ -> True
  -- NO seat at all: an ObjectRef is read by a resolution, where no fold
  -- supplies a candidate, so this names nobody and moves nothing --
  -- which is at most one.
  PlayerRef.Candidate -> True
  -- One seat -- InSlot's answer, one indirection out, whichever player
  -- of the object or its host it reads.
  PlayerRef.HolderOfBound {} -> True
  -- A SET -- the arm above's plural, EachInSlot's answer.
  PlayerRef.HoldersOfBound {} -> False
  -- A SET -- a pile may hold several owners' cards.
  PlayerRef.OwnersOfExiledBy _ _ -> False
  -- One seat -- HolderOfBound's answer, the host itself a player.
  PlayerRef.PlayerHostOfBound _ -> True
  -- One seat -- the arm above's answer, the attacked player.
  PlayerRef.AttackedByBound Nothing _ -> True
  -- A SET -- one creature may attack several players over a window's combats.
  PlayerRef.AttackedByBound (Just _) _ -> False
  -- One seat -- CR 508.5a's one specific defending player.
  PlayerRef.DefendingPlayerOfBound _ -> True
  -- One seat -- the arm above's answer, baked; unreachable from card
  -- data, Specific's answer.
  PlayerRef.HolderOfObject _ _ -> True
  -- One seat or none: baked to Specific, or naming nobody unbaked.
  PlayerRef.AtGrant _ -> True
  -- One seat -- the arm above's answer, one record over.
  PlayerRef.ChosenPlayerOfBound _ choice -> case choice of
    PlayerChoice.ChosenPlayer _ -> True
    -- A SET -- several players may have been chosen beside the one named.
    PlayerChoice.OtherChosenPlayers _ -> False
    PlayerChoice.Promised _ _ -> True
    PlayerChoice.SecretChooser -> True
    PlayerChoice.Targeted _ _ -> True
  -- A SET -- Relative Opponent's answer, and for its reason: CR 508.6 is
  -- a predicate over the table rather than a name for one seat.
  PlayerRef.Attacking _ -> False
  -- A strict lead or trail is at most one seat; any other comparison
  -- admits ties, a SET.
  PlayerRef.Superlative leading -> strictSuperlative leading
  -- A SET -- Relative Opponent's answer: CR 802.2 names every
  -- defending player.
  PlayerRef.InRole PlayerRole.Active -> False
  PlayerRef.InRole PlayerRole.Defending -> False
  -- CR 726.3 / 727.3: at most one seat.
  PlayerRef.InRole (PlayerRole.Holding _) -> True
  -- One seat -- the nearest on that side.
  PlayerRef.Neighbor _ _ -> True
  -- A SET -- any number of players may have lost.
  PlayerRef.LostTheGame -> False
  -- Several parts, so several seats.
  PlayerRef.Together _ -> False

-- An opcode belongs here when Parun.Engine.Resolve hands its slot to
-- `bindObjectsSlot`, and the guard on the arm is the CONDITION under which that
-- call is reached.
--
-- Nothing reports a `bindObjectsSlot` call added later: this case and
-- readSingly both end in `_ -> []`, so adding one to Resolve means coming back
-- here by hand.
boundPlurally :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [SlotName.SlotName]
boundPlurally effect = case effect of
  Effect.MoveToZone (MoveToZone.MkMoveToZone ref _ _ mSlot _ _ _ _) | not (movesAtMostOne ref) -> Maybe.maybeToList mSlot
  Effect.LookAt (LookAt.MkLookAt ref slot _) | not (movesAtMostOne ref) -> [slot]
  Effect.BindObjects (BindObjects.MkBindObjects ref slot _) | not (movesAtMostOne ref) -> [slot]
  Effect.Reveal (Reveal.MkReveal ref mSlot _) | not (movesAtMostOne ref) -> Maybe.maybeToList mSlot
  -- CR 701.17c's slot, plural at every depth and every seat count: an
  -- InstructionR row resizes the INSTRUCTION (Bruvac the Grandiloquent
  -- doubles it), so even a literal 1 can reach Resolve's `several ->
  -- bindObjectsSlot` arm and a singular reader over that slot would
  -- answer unanswered. No count test and no seat test, the destruction's
  -- shape -- where the draw's arm below keeps both for `slot`, which a
  -- resized instruction leaves empty.
  Effect.Mill (Mill.MkMill _ _ _ mSlot) -> Maybe.maybeToList mSlot
  -- CR 121.1's slot, whose plurality is read exactly as the mill's is:
  -- Parun.Engine.Resolve's Draw arm binds the singular shape only when one
  -- card was drawn across every drawer.
  -- `counted` holds what a replacement drew too, and `among` a resized
  -- instruction's, so any count can fill either with several.
  Effect.Draw (Draw.MkDraw player quantity mSlot _ mCounted mAmong False) ->
    (Monad.guard (not (takesAtMostOne player quantity)) *> Maybe.maybeToList mSlot) <> Maybe.maybeToList mCounted <> Maybe.maybeToList mAmong
  -- No ref test: Parun.Engine.Resolve's Destroy arm writes both through
  -- bindObjectsSlot however few permanents it destroyed, so neither is
  -- ever the singular shape -- not even for "destroy target creature".
  Effect.Destroy (Destroy.MkDestroy _ _ _ mBuried mPermanents) ->
    Maybe.maybeToList mBuried <> foldMap (pure . Resolve.destroyedPermanentsSlot) mPermanents
  -- The edict's, bound the same way.
  Effect.PlayerSacrifices edict -> Maybe.maybeToList (PlayerSacrifices.buried edict)
  -- CR 705's per-owner coins: Parun.Engine.Resolve's FlipCoin arm binds
  -- either side's owners as a group however few, the destruction's shape.
  Effect.FlipCoin flipCoin | Maybe.isJust (FlipCoin.each flipCoin) -> FlipCoin.slot flipCoin : Maybe.maybeToList (FlipCoin.misses flipCoin)
  -- CR 701.9's look-back slot, the destruction's shape and for its
  -- reason: the counted discard's arm binds the group however few cards
  -- moved, so no ref test and no count test. Psychic Miasma's "if a land
  -- card is discarded this way" is one that writes it. Discard.These and
  -- Discard.AnyNumber bind through the same burial.
  Effect.Discard (Discard.Counted (CountedDiscard.MkCountedDiscard _ _ mDiscarded _)) -> Maybe.maybeToList mDiscarded
  Effect.Discard (Discard.These (TheseDiscard.MkTheseDiscard _ mDiscarded)) -> Maybe.maybeToList mDiscarded
  -- Except a ceiling of one at one seat: the chooser picks at most that one
  -- card, a group Projection.framedBySlots measures (Disciple of Deceit's
  -- "that card"). No InstructionR row resizes a discard.
  Effect.Discard (Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard player (AnyNumberMatching.MkAnyNumberMatching _ atMost) mDiscarded))
    | not (maybe False (takesAtMostOne player) atMost) ->
        Maybe.maybeToList mDiscarded
  -- CR 111.1's minted tokens. No count test and no seat test, unlike
  -- the mill's and the draw's: Resolve.bindObjects binds every token the
  -- effect created whatever the printed count says, so CR 614.16 makes
  -- a literal one plural too -- a doubler, or Queen Allenal of Ruadach
  -- appending a Soldier.
  Effect.Create (Create.MkCreate _ _ _ mSlot _ _ _ _ _ _ _ _ _) -> Maybe.maybeToList mSlot
  -- Create's arm and Create's test: Resolve.bindObjects binds both.
  Effect.CreateCopy (CreateCopy.MkCreateCopy _ _ _ mSlot _ _ _ _ _) -> Maybe.maybeToList mSlot
  -- CR 701.36a's copy, through the same Resolve.bindObjects.
  Effect.Populate mSlot -> Maybe.maybeToList mSlot
  -- CR 707.10's copies, bound through Resolve.bindObjects as well:
  -- `quantity` and a plural `copier` each make several.
  Effect.CopyStackObject copyStackObject -> Maybe.maybeToList (CopyStackObject.slot copyStackObject)
  -- The destruction's shape: Resolve's Tap and Divide arms bind the
  -- group however few objects it holds.
  Effect.Tap (Tap.MkTap _ mTapped _) -> Maybe.maybeToList mTapped
  Effect.Divide divide -> [Divide.slot divide]
  _ -> []

-- A play permission reaching a card outside exile (GrantZone.Graveyard, or
-- GrantZone.AnyPublic's graveyard) that carries a rider only an exiled card's
-- cast reads.
nonExileRidersOffend :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
nonExileRidersOffend effect = case effect of
  Effect.GrantPlayFromExile grant -> GrantPlayFromExile.zone grant /= GrantZone.Exile && exileOnlyRiders grant
  _ -> False

-- Whether a play permission carries keywords or a budget other than a count of
-- casts.
exileOnlyRiders :: GrantPlayFromExile.GrantPlayFromExile -> Bool
exileOnlyRiders grant =
  let unreadBudget allowance = case allowance of
        PlayAllowance.EachCardTypeBut _ -> True
        PlayAllowance.Plays _ -> case GrantPlayFromExile.verb grant of
          PermissionVerb.Play -> True
          PermissionVerb.PlayLand -> True
          PermissionVerb.Cast -> False
          PermissionVerb.CastAsAdventure -> False
   in not (Foldable.null (GrantPlayFromExile.keywords grant))
        || Foldable.any unreadBudget (GrantPlayFromExile.upTo grant)

-- CR 122.5 onto a GROUP of permanents under MovedKinds.EachAbsentKind, the one
-- `kinds` arm Parun.Engine.Resolve.Arms.Counters's distributePair does not ask
-- about. A destination is a group where it names several objects outright
-- (movesAtMostOne), or where it is a slot a CR 601.2c count above one fills or
-- a plural move bound (boundPlurally). Over the whole face, so a slot name one
-- ability declares plurally condemns the same name in another, erring toward
-- rejection.
cardMovesOntoGroupUnasked :: (CardSpec.Surveyable a) => a -> Bool
cardMovesOntoGroupUnasked face =
  let effects = CardSpec.cardResolutionEffects face
      modals =
        CardSpec.faceModals face
          <> fmap ActivatedAbility.modal (CardSpec.grantedActivatedAbilities face)
          <> fmap TriggeredAbility.modal (CardSpec.grantedTriggeredAbilities face)
      targeted = do
        modal <- modals
        mode <- Foldable.toList (Modal.modes modal)
        (slot, targetSlot) <- Map.toList (Mode.targetSlots mode)
        Monad.guard (SlotCount.plural (TargetSlot.count targetSlot))
        pure slot
      plural = Set.fromList (targeted <> Foldable.concatMap boundPlurally effects)
      unasked kinds = case kinds of
        MovedKinds.Every -> False
        MovedKinds.Named _ _ -> False
        MovedKinds.EveryOfKind _ -> False
        MovedKinds.Chosen _ -> False
        MovedKinds.AnyNumber -> False
        MovedKinds.AtLeastOne -> False
        MovedKinds.AnyNumberOfKind _ -> False
        MovedKinds.EachAbsentKind -> True
        MovedKinds.UpToOneChosen -> False
      ontoGroup to = case to of
        ObjectRef.InSlot slot -> Set.member slot plural
        _ -> not (movesAtMostOne to)
      offends effect = case effect of
        Effect.MoveCounters (MoveCounters.MkMoveCounters _ kinds _ becoming to) -> (unasked kinds || Maybe.isJust becoming) && ontoGroup to
        _ -> False
   in Foldable.any offends effects

-- A fight naming one slot as both its creatures.
oneSlotFight :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
oneSlotFight effect = case effect of
  Effect.Fight (Fight.MkFight one two _ _ False) -> one == two
  _ -> False

-- Does a face carry a one-slot fight anywhere but in a mode whose own target
-- slot of that name several targets fill? Parun.Engine.Resolve.Arms.Damage's
-- `both` reads the pair off the slot's legal targets, so any other slot would
-- fight nothing. A count, so a fight outside every mode (a replacement's, a
-- static's) is an offender too.
cardFightsOneSlotOffTarget :: (CardSpec.Surveyable a) => a -> Bool
cardFightsOneSlotOffTarget face =
  let modals =
        CardSpec.faceModals face
          <> fmap ActivatedAbility.modal (CardSpec.grantedActivatedAbilities face)
          <> fmap TriggeredAbility.modal (CardSpec.grantedTriggeredAbilities face)
      targeted mode effect = case effect of
        Effect.Fight (Fight.MkFight one _ _ _ _) -> maybe False (SlotCount.plural . TargetSlot.count) (Map.lookup one (Mode.targetSlots mode))
        _ -> False
      accepted = do
        modal <- modals
        mode <- Foldable.toList (Modal.modes modal)
        effect <- Foldable.concatMap CardSpec.effectWithNested (Foldable.concatMap (Foldable.toList . Clause.effects) (Mode.clauses mode))
        Monad.guard (oneSlotFight effect && targeted mode effect)
        pure ()
   in Foldable.length (filter oneSlotFight (CardSpec.cardResolutionEffects face)) > Foldable.length accepted

takesAtMostOne :: PlayerRef.PlayerRef -> Quantity.Type.Quantity -> Bool
takesAtMostOne player quantity = case quantity of
  Quantity.Type.Literal n -> n <= 1 && namesOneSeat player
  _ -> False

-- Does this encoding hold a Goaded tag that is not the bare, unbaked one?
bakesGoader :: Value.Value -> Bool
bakesGoader encoded = FilterPositionLintSpec.jsonAtoms (Text.pack "Goaded") encoded /= FilterPositionLintSpec.occurrences (Value.object [Value.pair "type" (Value.string "Goaded")]) encoded

-- Whether a face's sacrifice trigger, printed, granted or delayed, names a cause
-- `p` accepts (CR 702.82b).
sacrificeTriggerCaused :: (CardSpec.Surveyable a) => (Maybe SacrificeCause.SacrificeCause -> Bool) -> a -> Bool
sacrificeTriggerCaused p face =
  let caused condition = case condition of
        TriggerCondition.PermanentSacrificed payload -> p (SacrificeTrigger.cause payload)
        TriggerCondition.AnyOf conditions -> Foldable.any caused conditions
        TriggerCondition.CausedBy narrowed -> caused (CausedBy.condition narrowed)
        _ -> False
   in Foldable.any (caused . TriggeredAbility.condition) (Face.triggeredAbilities (CardSpec.ownFace face) <> CardSpec.grantedTriggeredAbilities face <> CardSpec.delayedDeclarations face)

-- Whether a face watches or counts things put into a zone from anywhere, a
-- token's battlefield or a spell copy's stack among the origins, without asking
-- for a card (CR 108.2b, 111.6, 707.10): a trigger, printed, granted or
-- delayed, or a count of this turn's arrivals. An arrival on the battlefield
-- may well be a token's.
admitsNonCardArrival :: (CardSpec.Surveyable a) => a -> Bool
admitsNonCardArrival face =
  let asksForCard f = case f of
        Filter.Type.IsCard -> True
        Filter.Type.And fs -> Foldable.any asksForCard fs
        _ -> False
      triggers condition = case condition of
        TriggerCondition.PutIntoZone payload -> case PutIntoZoneTrigger.card payload of
          ActingPermanent.Matching f -> (Set.null (PutIntoZoneTrigger.from payload) || Set.member Zone.Stack (PutIntoZoneTrigger.from payload)) && not (asksForCard f)
          ActingPermanent.Self -> False
        TriggerCondition.AnyOf conditions -> Foldable.any triggers conditions
        TriggerCondition.CausedBy narrowed -> triggers (CausedBy.condition narrowed)
        _ -> False
      counts count = case Count.Type.scope count of
        Scope.InHistory (EventShape.CardArrivedIn arrival) -> CardArrivedIn.to arrival /= Zone.Battlefield && not (asksForCard (Count.Type.filter count))
        _ -> False
   in Foldable.any (triggers . TriggeredAbility.condition) (Face.triggeredAbilities (CardSpec.ownFace face) <> CardSpec.grantedTriggeredAbilities face <> CardSpec.delayedDeclarations face)
        || Foldable.any counts (CardSpec.cardCounts (CardSpec.ownFace face))

-- Whether a face authors a CR 614.1c sacrifice-any-number whose cause `p`
-- accepts.
sacrificeAnyNumberCaused :: (CardSpec.Surveyable a) => (SacrificeCause.SacrificeCause -> Bool) -> a -> Bool
sacrificeAnyNumberCaused p face =
  let caused replacement = case replacement of
        ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ActOnPermanents payload)) -> case ActOnPermanents.act payload of
          EntryAct.Sacrifice cause -> p cause
          EntryAct.RemoveCounters -> False
        _ -> False
   in Foldable.any (Foldable.any caused . CardSpec.entryMembers) (CardSpec.cardReplacementEffects face <> fmap PrintedReplacement.effect (CardSpec.grantedReplacements face))
