{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Card: card data, type-line rules, every printing, and the D4
-- dataflow lint.
module Parun.CardSpec where

-- Aliased Condition.Type, matching Parun.Types.Count below and the project-wide
-- Aliased Filter.Type, not Filter, per the project-wide convention (FilterSpec):
-- Dotted, because Parun.Types.Keyword already holds the short alias here (the
-- The json layer's own modules, for the CR 701.3a completeness cross-check
-- The logic module, alongside Parun.Types.Modal below: unambiguous under one
-- alias because the two modules export disjoint names (TriggerSpec's
-- alone: it counts the atom in a card's ENCODED form, which is a traversal of the
-- convention (FilterSpec/CardSpec's Filter.Type note): Parun.Engine.Condition may
-- hand-maintained one below.
-- later be imported and must not collide.
-- precedent), and Modal.allEffects is how this lint reaches an activated or
-- reverse of TriggerSpec's split).
-- the evaluator module Parun.Engine.Filter may later be imported and must not collide.
-- triggered ability's effects (Card.allEffects only reaches the spell).
-- whole card written by somebody else and so an independent witness to the

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Text.Encoding as TextEncoding
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card.Codec
import qualified Parun.Codec.CastOffer as CastOffer
import qualified Parun.Codec.Face as Face.Codec
import qualified Parun.Engine.AbilityZone as AbilityZone
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.BoundSlots as BoundSlots
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.CostAmount as CostAmount.Engine
import qualified Parun.Engine.Event.Binding as Event
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as KeywordEngine
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Mulligan as Mulligan
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.QuantitySlot as QuantitySlot
import qualified Parun.Engine.Resolve as Resolve
import qualified Parun.Engine.Resolve.Common as Resolve.Common
import qualified Parun.Engine.Resolve.Slots as Resolve
import qualified Parun.Engine.Saga as Saga
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Subtype as SubtypeEngine
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Json.Array as Array
import qualified Parun.Json.Object as Object
import qualified Parun.Json.Pair as Pair
import qualified Parun.Json.String as String
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Oracle.Normalise as Normalise
import qualified Parun.Registry as Registry
import qualified Parun.Slug as Slug
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.AbilityAddsMana as AbilityAddsMana
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityWatch as AbilityWatch
import qualified Parun.Types.ActOnPermanents as ActOnPermanents
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivateManaAbilities as ActivateManaAbilities
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationProhibition as ActivationProhibition
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.ActivationScope as ActivationScope
import qualified Parun.Types.ActivationsThisTurn as ActivationsThisTurn
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.Again as Again
import qualified Parun.Types.AgainstExiledPile as AgainstExiledPile
import qualified Parun.Types.AgainstLastCardExiledWith as AgainstLastCardExiledWith
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AloneUnless as AloneUnless
import qualified Parun.Types.AlternativeCost as AlternativeCost
import qualified Parun.Types.AlternativeKeywordCost as AlternativeKeywordCost
import qualified Parun.Types.Amass as Amass
import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AnchorPool as AnchorPool
import qualified Parun.Types.AnotherCounter as AnotherCounter
import qualified Parun.Types.Ante as Ante
import qualified Parun.Types.AnyNumberDiscard as AnyNumberDiscard
import qualified Parun.Types.AnyNumberMatching as AnyNumberMatching
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Arrange as Arrange
import qualified Parun.Types.ArrangedArrival as ArrangedArrival
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.AttachAll as AttachAll
import qualified Parun.Types.AttachR as AttachR
import qualified Parun.Types.AttachRestriction as AttachRestriction
import qualified Parun.Types.AttachRewrite as AttachRewrite
import qualified Parun.Types.AttachTarget as AttachTarget
import qualified Parun.Types.AttachedToBound as AttachedToBound
import qualified Parun.Types.AttachmentEnd as AttachmentEnd
import qualified Parun.Types.AttachmentTrigger as AttachmentTrigger
import qualified Parun.Types.AttackCompany as AttackCompany
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.AttackCount as AttackCount
import qualified Parun.Types.AttackLimitUnless as AttackLimitUnless
import qualified Parun.Types.AttackRequirement as AttackRequirement
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackedSubject as AttackedSubject
import qualified Parun.Types.AttackedTrigger as AttackedTrigger
import qualified Parun.Types.AttackerTarget as AttackerTarget
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.Backup as Backup
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BeamMeUp as BeamMeUp
import qualified Parun.Types.BearersTrigger as BearersTrigger
import qualified Parun.Types.BecomeCopy as BecomeCopy
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.BecomesTargetedTrigger as BecomesTargetedTrigger
import qualified Parun.Types.Behold as Behold
import qualified Parun.Types.Bid as Bid
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.Blight as Blight
import qualified Parun.Types.BlightCost as BlightCost
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.BlockPermission as BlockPermission
import qualified Parun.Types.BlockRequirement as BlockRequirement
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.Bolster as Bolster
import qualified Parun.Types.CantAttackPlayer as CantAttackPlayer
import qualified Parun.Types.CantBeBlockedBy as CantBeBlockedBy
import qualified Parun.Types.CantBlockCreatures as CantBlockCreatures
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardAbilities as CardAbilities
import qualified Parun.Types.CardGuess as CardGuess
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CardsFromHand as CardsFromHand
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.CastsCounted as CastsCounted
import qualified Parun.Types.Casualty as Casualty
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.CausingEntry as CausingEntry
import qualified Parun.Types.ChangeCount as ChangeCount
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChangeTargets as ChangeTargets
import qualified Parun.Types.ChangeText as ChangeText
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOfCounters as ChoiceOfCounters
import qualified Parun.Types.ChooseCardName as ChooseCardName
import qualified Parun.Types.ChooseCastSpell as ChooseCastSpell
import qualified Parun.Types.ChooseDamageSource as ChooseDamageSource
import qualified Parun.Types.ChooseGroup as ChooseGroup
import qualified Parun.Types.ChooseInstead as ChooseInstead
import qualified Parun.Types.ChooseNewTargets as ChooseNewTargets
import qualified Parun.Types.ChooseNumber as ChooseNumber
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.ChoosePlayerAtRandom as ChoosePlayerAtRandom
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.ChosenCounters as ChosenCounters
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Clash as Clash
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Cloak as Cloak
import qualified Parun.Types.CoinReading as CoinReading
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorAmong as ColorAmong
import qualified Parun.Types.ColorScope as ColorScope
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.CommanderDeckRule as CommanderDeckRule
import qualified Parun.Types.CompanionCondition as CompanionCondition
import qualified Parun.Types.ComparedTo as ComparedTo
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.Connive as Connive
import qualified Parun.Types.ControlPlayerNext as ControlPlayerNext
import qualified Parun.Types.ControlSpan as ControlSpan
import qualified Parun.Types.ControlSubject as ControlSubject
import qualified Parun.Types.ControlTrigger as ControlTrigger
import qualified Parun.Types.CopyClause as CopyClause
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.CopyPowerToughness as CopyPowerToughness
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAddition as CostAddition
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.CostKeyword as CostKeyword
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.CouldProduce as CouldProduce
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CountedAgainst as CountedAgainst
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterDestination as CounterDestination
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterKindsFrom as CounterKindsFrom
import qualified Parun.Types.CounterLimit as CounterLimit
import qualified Parun.Types.CounterLossR as CounterLossR
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CounterPattern as CounterPattern
import qualified Parun.Types.CounterProhibition as CounterProhibition
import qualified Parun.Types.CounterR as CounterR
import qualified Parun.Types.CounterRestriction as CounterRestriction
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.CounteringR as CounteringR
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.Craft as Craft
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.CreateEmblem as CreateEmblem
import qualified Parun.Types.CreatePart as CreatePart
import qualified Parun.Types.Cycling as Cycling
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.DamageSources as DamageSources
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.Defense as Defense
import qualified Parun.Types.DefinedX as DefinedX
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.Devour as Devour
import qualified Parun.Types.DiceReading as DiceReading
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.Discover as Discover
import qualified Parun.Types.Divide as Divide
import qualified Parun.Types.DivisionBound as DivisionBound
import qualified Parun.Types.DoesNotUntapNext as DoesNotUntapNext
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.DrawR as DrawR
import qualified Parun.Types.DrawRewrite as DrawRewrite
import qualified Parun.Types.DungeonRoom as DungeonRoom
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.EarlierChoices as EarlierChoices
import qualified Parun.Types.Earthbend as Earthbend
import qualified Parun.Types.Echo as Echo
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Emerge as Emerge
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntersWith as EntersWith
import qualified Parun.Types.EntriesTrigger as EntriesTrigger
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryFlip as EntryFlip
import qualified Parun.Types.EntryHost as EntryHost
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.EntryPrice as EntryPrice
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRestriction as EntryRestriction
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.EntryTriggering as EntryTriggering
import qualified Parun.Types.Equip as Equip
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.ExchangeCardZones as ExchangeCardZones
import qualified Parun.Types.ExchangeOwnership as ExchangeOwnership
import qualified Parun.Types.ExchangeValues as ExchangeValues
import qualified Parun.Types.ExchangeZones as ExchangeZones
import qualified Parun.Types.ExchangedValue as ExchangedValue
import qualified Parun.Types.Exert as Exert
import qualified Parun.Types.ExileCardsTotalling as ExileCardsTotalling
import qualified Parun.Types.ExileFromGraveyard as ExileFromGraveyard
import qualified Parun.Types.ExileMaterials as ExileMaterials
import qualified Parun.Types.ExilePermanents as ExilePermanents
import qualified Parun.Types.ExileTopFromGraveyard as ExileTopFromGraveyard
import qualified Parun.Types.ExiledToGraveyard as ExiledToGraveyard
import qualified Parun.Types.ExploitTrigger as ExploitTrigger
import qualified Parun.Types.ExtraTurnPlacement as ExtraTurnPlacement
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FilterPerspective as FilterPerspective
import qualified Parun.Types.FlipCoin as FlipCoin
import qualified Parun.Types.FlipCount as FlipCount
import qualified Parun.Types.FlipStop as FlipStop
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.ForbidAttack as ForbidAttack
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.ForbiddenAct as ForbiddenAct
import qualified Parun.Types.ForbiddenCausing as ForbiddenCausing
import qualified Parun.Types.ForbiddenPayment as ForbiddenPayment
import qualified Parun.Types.FreeCast as FreeCast
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GameLossR as GameLossR
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GateX as GateX
import qualified Parun.Types.GrantCopyCast as GrantCopyCast
import qualified Parun.Types.GrantLookAtExiled as GrantLookAtExiled
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.Grouping as Grouping
import qualified Parun.Types.Guess as Guess
import qualified Parun.Types.GuessOver as GuessOver
import qualified Parun.Types.GuessSubject as GuessSubject
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.HexproofExemption as HexproofExemption
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HostOfBound as HostOfBound
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.Impending as Impending
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.InsteadCost as InsteadCost
import qualified Parun.Types.InstructionR as InstructionR
import qualified Parun.Types.InstructionRewrite as InstructionRewrite
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.JoinAttack as JoinAttack
import qualified Parun.Types.JoinedAttack as JoinedAttack
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.KeywordCostRestriction as KeywordCostRestriction
import qualified Parun.Types.KeywordCount as KeywordCount
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordRiderGrant as KeywordRiderGrant
import qualified Parun.Types.KeywordTally as KeywordTally
import qualified Parun.Types.KindStep as KindStep
import qualified Parun.Types.KindsPut as KindsPut
import qualified Parun.Types.LandAllowance as LandAllowance
import qualified Parun.Types.LaterPayment as LaterPayment
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LentKeyword as LentKeyword
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeGainR as LifeGainR
import qualified Parun.Types.LifeGainRewrite as LifeGainRewrite
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LifeLossR as LifeLossR
import qualified Parun.Types.LifeLossRewrite as LifeLossRewrite
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.LimitUnless as LimitUnless
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.LosableDesignation as LosableDesignation
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.LoyaltyClause as LoyaltyClause
import qualified Parun.Types.LoyaltyGrant as LoyaltyGrant
import qualified Parun.Types.MakeForetold as MakeForetold
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaCostOf as ManaCostOf
import qualified Parun.Types.ManaCount as ManaCount
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaInstead as ManaInstead
import qualified Parun.Types.ManaProducer as ManaProducer
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaR as ManaR
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaRider as ManaRider
import qualified Parun.Types.ManaRiderEffect as ManaRiderEffect
import qualified Parun.Types.ManaScale as ManaScale
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManifestDread as ManifestDread
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Meld as Meld
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.MillTally as MillTally
import qualified Parun.Types.MillTrigger as MillTrigger
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeInstance as ModeInstance
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifiedRoll as ModifiedRoll
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.Morph as Morph
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.MoveCardsFromHand as MoveCardsFromHand
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MoveThisFrom as MoveThisFrom
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.MoveTopOfLibrary as MoveTopOfLibrary
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.NamedCopySource as NamedCopySource
import qualified Parun.Types.NewX as NewX
import qualified Parun.Types.NextDamageInstance as NextDamageInstance
import qualified Parun.Types.Ninjutsu as Ninjutsu
import qualified Parun.Types.NoteKind as NoteKind
import qualified Parun.Types.ObjectDamage as ObjectDamage
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.ObjectRestriction as ObjectRestriction
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.OfferNamedCopy as OfferNamedCopy
import qualified Parun.Types.OnePer as OnePer
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OptionalCost as OptionalCost
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.OrElseLoop as OrElseLoop
import qualified Parun.Types.OrTapped as OrTapped
import qualified Parun.Types.PaidResource as PaidResource
import qualified Parun.Types.PayAny as PayAny
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayToEnter as PayToEnter
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.PerCreature as PerCreature
import qualified Parun.Types.PerTarget as PerTarget
import qualified Parun.Types.PerformerR as PerformerR
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermanentBecomesDesignated as PermanentBecomesDesignated
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.PermanentsDealDamageToPlayer as PermanentsDealDamageToPlayer
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PermissionPool as PermissionPool
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PhaseOut as PhaseOut
import qualified Parun.Types.PhaseR as PhaseR
import qualified Parun.Types.PhaseRewrite as PhaseRewrite
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PickedAct as PickedAct
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlacesSticker as PlacesSticker
import qualified Parun.Types.Planeswalk as Planeswalk
import qualified Parun.Types.PlaneswalkAway as PlaneswalkAway
import qualified Parun.Types.PlaneswalkR as PlaneswalkR
import qualified Parun.Types.PlaneswalkRewrite as PlaneswalkRewrite
import qualified Parun.Types.PlayAsCopy as PlayAsCopy
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounters as PlayerCounters
import qualified Parun.Types.PlayerCountersPart as PlayerCountersPart
import qualified Parun.Types.PlayerDrawsNthCard as PlayerDrawsNthCard
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.PlaysLand as PlaysLand
import qualified Parun.Types.PlotFromZone as PlotFromZone
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PregameExile as PregameExile
import qualified Parun.Types.PreventAllDamage as PreventAllDamage
import qualified Parun.Types.PreventNextDamage as PreventNextDamage
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Protection as Protection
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
import qualified Parun.Types.RecipientRef as RecipientRef
import qualified Parun.Types.RedirectDamage as RedirectDamage
import qualified Parun.Types.RedirectDestination as RedirectDestination
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Reinforce as Reinforce
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.RemoveFromCombat as RemoveFromCombat
import qualified Parun.Types.RemovePlayerCounters as RemovePlayerCounters
import qualified Parun.Types.Repeat as Repeat
import qualified Parun.Types.RepeatIf as RepeatIf
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.RequireAttack as RequireAttack
import qualified Parun.Types.RequireBlock as RequireBlock
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.ReselectAttack as ReselectAttack
import qualified Parun.Types.ReselectedAttack as ReselectedAttack
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.ReturnPermanents as ReturnPermanents
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.RevealAnyNumber as RevealAnyNumber
import qualified Parun.Types.RevealedThisWay as RevealedThisWay
import qualified Parun.Types.RiderObligation as RiderObligation
import qualified Parun.Types.RollDie as RollDie
import qualified Parun.Types.RollTotalsThisTurn as RollTotalsThisTurn
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.RulePermission as RulePermission
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.Scaling as Scaling
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SelfInclusion as SelfInclusion
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.SetClassLevel as SetClassLevel
import qualified Parun.Types.SetHalfLocked as SetHalfLocked
import qualified Parun.Types.SetOwner as SetOwner
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.SetX as SetX
import qualified Parun.Types.ShownDie as ShownDie
import qualified Parun.Types.Shows as Shows
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Types.SkipPhase as SkipPhase
import qualified Parun.Types.SkipWindow as SkipWindow
import qualified Parun.Types.SlotArity as SlotArity
import qualified Parun.Types.SlotChooser as SlotChooser
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SlotStep as SlotStep
import qualified Parun.Types.SourceDealtDamage as SourceDealtDamage
import qualified Parun.Types.SpecialAction as SpecialAction
import qualified Parun.Types.SpeedDecrease as SpeedDecrease
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.SpendManaAsThough as SpendManaAsThough
import qualified Parun.Types.SpendScope as SpendScope
import qualified Parun.Types.SpentOn as SpentOn
import qualified Parun.Types.Splice as Splice
import qualified Parun.Types.StateTrigger as StateTrigger
import qualified Parun.Types.StatedFlip as StatedFlip
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.StaticRead as StaticRead
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Surveil as Surveil
import qualified Parun.Types.Suspend as Suspend
import qualified Parun.Types.SuspendCounters as SuspendCounters
import qualified Parun.Types.TakeExtraTurn as TakeExtraTurn
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TapForMana as TapForMana
import qualified Parun.Types.TapForTotalPower as TapForTotalPower
import qualified Parun.Types.TapPermanents as TapPermanents
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TappedForManaTrigger as TappedForManaTrigger
import qualified Parun.Types.TappedPermanent as TappedPermanent
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TargetStance as TargetStance
import qualified Parun.Types.TargetedSubject as TargetedSubject
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.TokenPattern as TokenPattern
import qualified Parun.Types.TokenPlus as TokenPlus
import qualified Parun.Types.TokenR as TokenR
import qualified Parun.Types.TopOfGraveyard as TopOfGraveyard
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TopOfLibraryUntil as TopOfLibraryUntil
import qualified Parun.Types.TotalPowerAct as TotalPowerAct
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TransformR as TransformR
import qualified Parun.Types.TransformRewrite as TransformRewrite
import qualified Parun.Types.TransformTrigger as TransformTrigger
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeringMove as TriggeringMove
import qualified Parun.Types.TurnFaceDown as TurnFaceDown
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnUpR as TurnUpR
import qualified Parun.Types.TurnUpRewrite as TurnUpRewrite
import qualified Parun.Types.TurnedFaceUpTrigger as TurnedFaceUpTrigger
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger
import qualified Parun.Types.Unblocking as Unblocking
import qualified Parun.Types.Undesignate as Undesignate
import qualified Parun.Types.UntapR as UntapR
import qualified Parun.Types.UntapRestriction as UntapRestriction
import qualified Parun.Types.UntapRewrite as UntapRewrite
import qualified Parun.Types.Untargetable as Untargetable
import qualified Parun.Types.UntilPaid as UntilPaid
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Vote as Vote
import qualified Parun.Types.VoteChoices as VoteChoices
import qualified Parun.Types.VoteObjects as VoteObjects
import qualified Parun.Types.WaiveRule as WaiveRule
import qualified Parun.Types.Ward as Ward
import qualified Parun.Types.WatchedAbility as WatchedAbility
import qualified Parun.Types.WhenSpent as WhenSpent
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.XConfinement as XConfinement
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR
import qualified Parun.Types.ZonePair as ZonePair

-- Not red-specific despite its first callers: just the Maybe wrapper every
-- printed mana cost needs (CR 202.1).
costOf :: [ManaSymbol.ManaSymbol] -> Maybe ManaCost.ManaCost
costOf symbols = Just (ManaCost.MkManaCost symbols)

-- A face carrying nothing but a name and a type line, every other field at the
-- value an omitted key decodes to. The cases below are about one field apiece,
-- and a 28-field literal apiece would bury which one.
vanillaFace :: String -> TypeLine.TypeLine -> Face.Face Card.Type.Card
vanillaFace name typeLine =
  Face.MkFace
    { Face.name = CardName.MkCardName $ Text.pack name,
      Face.oracleText = Nothing,
      Face.manaCost = Nothing,
      Face.typeLine = typeLine,
      Face.power = Nothing,
      Face.toughness = Nothing,
      Face.loyalty = Nothing,
      Face.defense = Nothing,
      Face.startingIntensity = Nothing,
      Face.vanguard = Nothing,
      Face.canBeYourCommander = False,
      Face.claimsStartingPlayer = False,
      Face.additionalHand = Nothing,
      Face.anteOnly = False,
      Face.circlesTwo = False,
      Face.deckLimit = Nothing,
      Face.commanderDeckRules = Set.empty,
      Face.pregameExile = Nothing,
      Face.countsAsNamedFor = Set.empty,
      Face.keywords = Map.empty,
      Face.colorIndicator = Set.empty,
      Face.staticAbilities = [],
      Face.spell = Face.defaultSpell,
      Face.activatedAbilities = [],
      Face.replacementEffects = [],
      Face.triggeredAbilities = [],
      Face.delayedAbilities = Map.empty,
      Face.lentKeywords = [],
      Face.rooms = Seq.empty,
      Face.dungeonEntryQuality = Nothing,
      Face.castingPermissions = [],
      Face.castingRestrictions = [],
      Face.characteristicPT = Nothing,
      Face.characteristicColors = Nothing,
      Face.playerAbilities = [],
      Face.blockRequirements = [],
      Face.blockPermissions = [],
      Face.attackRequirements = [],
      Face.combatRestrictions = [],
      Face.objectRestrictions = [],
      Face.untapRestrictions = [],
      Face.attachRestrictions = [],
      Face.counterRestrictions = [],
      Face.keywordCostRestrictions = [],
      Face.targetRestrictions = [],
      Face.rulePermissions = [],
      Face.activationProhibitions = [],
      Face.entryRestrictions = [],
      Face.attackCosts = [],
      Face.blockCosts = [],
      Face.counterLimits = [],
      Face.mulliganActions = [],
      Face.openingHandActions = [],
      Face.gameStartActions = [],
      Face.specialActions = [],
      Face.castingCosts = CastingCosts.none,
      Face.modeCosts = Map.empty,
      Face.modeChooser = PlayerRelation.You,
      Face.maximumX = [],
      Face.minimumX = 0,
      Face.definedX = Nothing,
      Face.chosenPlayer = Nothing,
      Face.enchant = [],
      Face.counterability = Counterability.Counterable,
      Face.copyability = Copyability.Copyable
    }

-- A spell's printed type line: one card type, plus whatever supertypes and
-- subtypes sit beside it.
spellLine :: CardType.CardType -> Set.Set Supertype.Supertype -> [Subtype.Subtype] -> TypeLine.TypeLine
spellLine cardType supertypes subtypes =
  TypeLine.MkTypeLine
    { TypeLine.supertypes = supertypes,
      TypeLine.types = Set.singleton cardType,
      TypeLine.subtypes = subtypes
    }

instantLine :: TypeLine.TypeLine
instantLine = spellLine CardType.Instant Set.empty []

-- "You draw this many cards" -- the smallest payload an ability can carry.
youDraw :: Integer -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
youDraw n = Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Type.Literal n) Nothing Nothing Nothing Nothing)

-- "This object has [keyword]" as a static ability (CR 604.1), the smallest
-- carrier Face.staticAbilities takes.
grantsItself :: Keyword.Keyword -> StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card)
grantsItself keyword =
  StaticAbility.MkStaticAbility
    (Affected.Matching Filter.Type.IsSource)
    Nothing
    Set.empty
    Nothing
    Nothing
    False
    (NonEmpty.singleton (Modification.GainKeyword keyword))

-- CR 709.4's fixture: two halves that DIFFER on every axis Parun.Engine.Card.merge2
-- unions, so a merge that dropped a union line -- or took one half's value alone
-- -- fails the group below instead of passing on a value the halves happened to
-- share. Wax is a green Arcane instant, Wane a white snow Trap sorcery.
--
-- Everything past each half's name and mana cost is there to make one merge line
-- observable, and is deliberately INERT rather than plausible: a combat keyword
-- on a spell; a static ability on a card no projection ever gathers, since
-- Parun.Engine.Projection.gather walks the battlefield and this card only ever
-- reaches a hand or the stack; and a dies trigger with no permanent to die. What
-- is under test is CR 709.4c's union, not what either printing would mean.
--
-- Built by hand for the faceNamed fixture's reason, which the printed Wax // Wane
-- does not retire: this group takes no Registry, so a card file is not reachable
-- from here at all. And the printed card could not stand in even if it were --
-- its two halves are vanilla instants that share every field but name and cost,
-- which is exactly the shape that leaves the union lines unexercised.
splitCard :: Card.Type.Card
splitCard =
  Card.Type.MkCard
    { Card.Type.layout = Layout.Split,
      Card.Type.synthetic = False,
      Card.Type.faces = waxFace :| [waneFace]
    }

-- splitCard's left half, and the one CastSpec casts: {G} buys it with a single
-- Forest, which is what makes CR 709.3a's per-half pricing observable there.
waxFace :: Face.Face Card.Type.Card
waxFace =
  (vanillaFace "Wax" (spellLine CardType.Instant Set.empty [Subtype.Arcane]))
    { Face.manaCost = costOf [ManaSymbol.OfType (ManaType.Colored Color.Green)],
      Face.keywords = Map.singleton Keyword.Flying 1,
      Face.staticAbilities = [grantsItself Keyword.Flying],
      Face.activatedAbilities = [oneEffectActivated (costOf []) (youDraw 1)],
      Face.triggeredAbilities = [oneEffectTrigger (TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self)) (youDraw 1)]
    }

-- Wax's opposite number, differing on every field Wax prints: a different card
-- type, subtype and keyword, a supertype Wax has none of, and abilities that draw
-- a different number of cards so the concatenation's ORDER is checkable too.
waneFace :: Face.Face Card.Type.Card
waneFace =
  (vanillaFace "Wane" (spellLine CardType.Sorcery (Set.singleton Supertype.Snow) [Subtype.Trap]))
    { Face.manaCost = costOf [ManaSymbol.OfType (ManaType.Colored Color.White)],
      Face.keywords = Map.singleton Keyword.Trample 1,
      Face.staticAbilities = [grantsItself Keyword.Trample],
      Face.activatedAbilities = [oneEffectActivated (costOf []) (youDraw 2)],
      Face.triggeredAbilities = [oneEffectTrigger (TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self)) (youDraw 2)],
      -- One-sided like the supertype above, and for a field with a DEFAULT rather
      -- than a printed box: Wax prints nothing, so a fold that reads the left
      -- half's Counterable as an answer -- or a record update that never looks at
      -- the right half at all, which is what merge2 did before fuse landed --
      -- leaves the combined view counterable.
      Face.counterability = Counterability.CantBeCountered Nothing,
      Face.copyability = Copyability.Copyable
    }

cardSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
cardSpec s = Spec.describe s "Card" $ do
  Spec.it s "CR 110.1 an instant is not a permanent type" $
    let face = vanillaFace "Some Instant" instantLine
     in do
          Spec.assertBool s (not (Card.isPermanent face)) "not a permanent"
          Spec.assertBool s (Card.isInstant face) "an instant"
  -- CR 709.4a: a card's faces are referred to BY NAME, so this is what a rule or
  -- a player naming one half resolves through. Built by hand rather than loaded
  -- because this group takes no Registry, and the fixture is Normal on purpose:
  -- faceNamed reads Card.faces and never Card.layout, which a Split fixture
  -- could not distinguish from a lookup that went through the layout first.
  Spec.it s "CR 709.4a faceNamed finds a two-faced card's faces by their own names" $
    let wax = vanillaFace "Wax" instantLine
        wane = vanillaFace "Wane" instantLine
        card =
          Card.Type.MkCard
            { Card.Type.layout = Layout.Normal,
              Card.Type.synthetic = False,
              Card.Type.faces = wax :| [wane]
            }
        named = CardName.MkCardName . Text.pack
     in do
          Spec.assertEqWith s "the first face" (Card.faceNamed (named "Wax") card) (Just wax)
          -- The one that matters: a hit on the SECOND face is what says this
          -- reads past Card.combined rather than through it.
          Spec.assertEqWith s "the second face" (Card.faceNamed (named "Wane") card) (Just wane)
          -- CR 709.4a again: a split card has two names and no combined one, so
          -- the joined name is not a face name and must not resolve to a face.
          Spec.assertEqWith s "a name no face carries" (Card.faceNamed (named "Wax // Wane") card) Nothing
  Spec.it s "CR 709.4 a split card's characteristics are its two halves combined" $ do
    let card = splitCard
        c = Card.combined card
    -- CR 709.4b: "The mana cost of a split card is the combined mana costs of
    -- its two halves. A split card's colors and mana value are determined from
    -- its combined mana cost."
    Spec.assertEqWith s "both colours" (Projection.printedColorsOf c) (Set.fromList [Color.Green, Color.White])
    Spec.assertEqWith s "mana value 2" (Quantity.manaValueOf c) 2
    -- The two names RENDERED as one string, unspaced -- the form
    -- data/comprehensive-rules.txt's own Examples write it in ("Fire//Ice",
    -- "Assault//Battery"). What the card HAS is both names, which is a set and
    -- is asserted through the projection (Parun.CastSpec's "in hand, the
    -- combined view has both names").
    Spec.assertEqWith s "the joined name" (Face.name c) (CardName.MkCardName (Text.pack "Wax//Wane"))
    -- CR 709.4c: "A split card has each card type specified on either of its
    -- halves and each ability in the text box of each half." Both halves
    -- contribute, and they contribute DIFFERENT values -- a merge that kept one
    -- half's type line, keyword set or ability list fails each of these.
    Spec.assertEqWith s "each card type" (TypeLine.types (Face.typeLine c)) (Set.fromList [CardType.Instant, CardType.Sorcery])
    -- CR 709.4: the rest of the type line is combined for the reason 709.4c's
    -- card types are -- a supertype and a subtype are characteristics (CR 109.3)
    -- and no subrule narrows them. See Parun.Engine.Card.unionTypeLines.
    Spec.assertEqWith s "each subtype" (TypeLine.subtypes (Face.typeLine c)) [Subtype.Arcane, Subtype.Trap]
    -- One-sided on purpose: only Wane is snow. A merge line replaced by the LEFT
    -- half's value -- which is what a record update over `l` already does -- would
    -- leave this empty.
    Spec.assertEqWith s "the right half's supertype" (TypeLine.supertypes (Face.typeLine c)) (Set.singleton Supertype.Snow)
    -- CR 709.4c again: a keyword is the printed NAME of an ability (CR 702.1).
    Spec.assertEqWith s "each keyword" (Face.keywordSet c) (Set.fromList [Keyword.Flying, Keyword.Trample])
    -- CR 709.4c reaches CR 113.6g's clause too -- "this spell can't be countered"
    -- is an ability in a half's text box -- and CR 702.102b hands the combined
    -- characteristics to a fused split spell, which is the object that reads this
    -- field (Parun.Engine.Event.Counterspell.counterOne, through Game.faceOf). Only Wane prints
    -- it. What this does NOT reach is that reader: no printing pairs fuse with a
    -- can't-be-countered clause, so the fold is what the suite holds.
    Spec.assertEqWith s "the right half's can't-be-countered clause" (Face.counterability c) (Counterability.CantBeCountered Nothing)
    -- The three ability lists CR 709.4c's "each ability in the text box of each
    -- half" reaches, each asserted in PRINTED order (left half then right), so a
    -- merge that concatenated the halves the other way round fails too.
    Spec.assertEqWith
      s
      "each static ability"
      (Face.staticAbilities c)
      [grantsItself Keyword.Flying, grantsItself Keyword.Trample]
    Spec.assertEqWith
      s
      "each activated ability"
      (Face.activatedAbilities c)
      [oneEffectActivated (costOf []) (youDraw 1), oneEffectActivated (costOf []) (youDraw 2)]
    Spec.assertEqWith
      s
      "each triggered ability"
      (Face.triggeredAbilities c)
      [oneEffectTrigger (TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self)) (youDraw 1), oneEffectTrigger (TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self)) (youDraw 2)]

-- Every Count reachable from an ObjectRef, through the Quantities it carries.
-- Delegated to Resolve.objectRefQuantities so this traversal and the engine's two
-- static-analysis passes (Resolve.slotsAreExhaustive, Resolve.hasRead) cannot
-- disagree about which ARMS of an ObjectRef hold a number -- today that is
-- ObjectRef.TopOfLibrary's depth alone -- as Resolve.effectObjectRefs keeps the
-- three from disagreeing about which OPCODES hold a ref.
refCounts :: ObjectRef.ObjectRef -> [Count.Type.Count Quantity.Type.Quantity]
refCounts = Foldable.concatMap quantityCounts . Resolve.objectRefQuantities

-- One planted effect per position an ObjectRef sits in, each ref naming its own
-- position, paired with what Resolve.effectObjectRefs owes back. The traversal
-- reads neither type parameter, so these are built at `Effect () ()`.
--
-- Written out rather than derived because there is nothing to derive it from:
-- the compiler forces an arm per OPCODE, not a ref per FIELD, so a second ref
-- field on a payload that already has one would answer with the first alone and
-- compile. This list is where that shows up.
objectRefPositions :: [(String, Effect.Effect () (), [ObjectRef.ObjectRef])]
objectRefPositions =
  let plainRiders = EntryRiders.defaultValue
      handChoice = ChosenCardInHand.MkChosenCardInHand (plantedPlayer "xh") (Filter.Type.And []) HowMany.one Nothing
   in [ ("deal-damage", Effect.DealDamage (DealDamage.MkDealDamage (Seq.fromList [DamagePart.MkDamagePart (plantedRef "dd1") (Quantity.Type.Literal 1), DamagePart.MkDamagePart (plantedRef "dd2") (Quantity.Type.Literal 1)]) (Just (SlotName.MkSlotName (Text.pack "dd"))) (Just (plantedRef "dd3")) Nothing Nothing Nothing Nothing False), [plantedRef "dd1", plantedRef "dd2", plantedRef "dd3"]),
        ("modify-target", Effect.ModifyTarget (ModifyTarget.MkModifyTarget Duration.UntilEndOfTurn (Modification.GainKeyword Keyword.Flying) (plantedRef "mt") Nothing), [plantedRef "mt"]),
        ("restart-game", Effect.RestartGame (Just (plantedRef "rg")), [plantedRef "rg"]),
        ("choose-group", Effect.ChooseGroup (ChooseGroup.MkChooseGroup (Grouping.Piles (SlotName.MkSlotName (Text.pack "cg1") :| [SlotName.MkSlotName (Text.pack "cg2")])) (SlotName.MkSlotName (Text.pack "cg")) (Just (plantedRef "cg-about")) (PlayerRef.Relative PlayerRelation.You) CardSelection.ByChoice), [plantedRef "cg1", plantedRef "cg2", plantedRef "cg-about"]),
        ("destroy", Effect.Destroy (Destroy.MkDestroy (plantedRef "de") Regenerability.Regenerable Nothing Nothing Nothing), [plantedRef "de"]),
        ("flip-coin-each", Effect.FlipCoin FlipCoin.MkFlipCoin {FlipCoin.count = FlipCoin.defaultCount, FlipCoin.reading = CoinReading.Heads, FlipCoin.slot = SlotName.MkSlotName (Text.pack "fce"), FlipCoin.misses = Nothing, FlipCoin.flipper = PlayerRef.Relative PlayerRelation.You, FlipCoin.each = Just (plantedRef "fce")}, [plantedRef "fce"]),
        ("attach-all", Effect.AttachAll (AttachAll.MkAttachAll (plantedRef "aa") Filter.Type.IsSource), [plantedRef "aa"]),
        ("cloak", Effect.Cloak (Cloak.MkCloak (plantedPlayer "ck") (Just (plantedRef "ck")) False TapState.Untapped Nothing), [plantedRef "ck"]),
        ("move-to-zone", Effect.MoveToZone (MoveToZone.MkMoveToZone (plantedRef "mz") Zone.Exile plainRiders Nothing Nothing (LibraryPlacement.EndChosenBy Nothing) Nothing Piling.Unpiled), [plantedRef "mz"]),
        ("reveal", Effect.Reveal (Reveal.MkReveal (plantedRef "rv") Nothing Nothing), [plantedRef "rv"]),
        ("look-at", Effect.LookAt (LookAt.MkLookAt (plantedRef "la") (SlotName.MkSlotName (Text.pack "seen")) (PlayerRef.Relative PlayerRelation.You)), [plantedRef "la"]),
        ("bind-objects", Effect.BindObjects (BindObjects.MkBindObjects (plantedRef "bo") (SlotName.MkSlotName (Text.pack "bound")) Nothing), [plantedRef "bo"]),
        ("guess", Effect.Guess Guess.MkGuess {Guess.subject = GuessSubject.Cards CardGuess.MkCardGuess {CardGuess.cards = plantedRef "gu", CardGuess.over = GuessOver.TheCard, CardGuess.slot = SlotName.MkSlotName (Text.pack "gs"), CardGuess.proposition = Filter.Type.And []}, Guess.guesser = PlayerRef.Relative PlayerRelation.You, Guess.right = SlotName.MkSlotName (Text.pack "gr")}, [plantedRef "gu"]),
        ("explore", Effect.Explore (plantedRef "ex"), [plantedRef "ex"]),
        ("assemble", Effect.Assemble (Just (plantedRef "as")), [plantedRef "as"]),
        ("reassemble", Effect.Reassemble (plantedRef "ra"), [plantedRef "ra"]),
        ("planeswalk", Effect.Planeswalk (Planeswalk.MkPlaneswalk (Just (plantedRef "pw")) PlaneswalkAway.FromEveryCard), [plantedRef "pw"]),
        ("arrange-in-library", Effect.Arrange (Arrange.MkArrange (plantedRef "al") (PlayerRef.Relative PlayerRelation.You) Nothing Nothing CardSelection.ByChoice Nothing), [plantedRef "al"]),
        ("connive", Effect.Connive (Connive.MkConnive (Quantity.Type.Literal 1) (plantedRef "cn")), [plantedRef "cn"]),
        ("set-x", Effect.SetX (SetX.MkSetX (NewX.Becomes (Quantity.Type.Literal 5)) (plantedRef "sx")), [plantedRef "sx"]),
        ("discard-these", Effect.Discard (Discard.These (TheseDiscard.MkTheseDiscard (plantedRef "di") Nothing)), [plantedRef "di"]),
        ("create-copy", Effect.CreateCopy (CreateCopy.MkCreateCopy (Quantity.Type.Literal 1) (CopyOriginal.OfObject (plantedRef "cc")) plainRiders Nothing [] (PlayerRef.Relative PlayerRelation.You) False Nothing), [plantedRef "cc"]),
        ("become-copy", Effect.BecomeCopy (BecomeCopy.MkBecomeCopy (CopyOriginal.OfObject (plantedRef "bc-original")) (plantedRef "bc-subject") Nothing [] False), [plantedRef "bc-original", plantedRef "bc-subject"]),
        ("copy-spell", Effect.CopyStackObject (CopyStackObject.MkCopyStackObject (plantedRef "cs") CopyTargets.Copied CopyStackObject.defaultQuantity CopyStackObject.defaultCopier [] Nothing Nothing), [plantedRef "cs"]),
        -- CR 707.10d names a SECOND ref, the candidates', which the sweep must
        -- reach: a copy effect whose candidate description reads a slot no clause
        -- binds is a dangling read like any other.
        ("copy-spell-for-each", Effect.CopyStackObject (CopyStackObject.MkCopyStackObject (plantedRef "cs-ref") (CopyTargets.ForEach (plantedRef "cs-each")) CopyStackObject.defaultQuantity CopyStackObject.defaultCopier [] Nothing Nothing), [plantedRef "cs-ref", plantedRef "cs-each"]),
        -- The carrier is a third read (Ertai's Meddling's "puts it onto the stack").
        ("copy-spell-carried", Effect.CopyStackObject (CopyStackObject.MkCopyStackObject (plantedRef "cs-spell") CopyTargets.Copied CopyStackObject.defaultQuantity CopyStackObject.defaultCopier [] Nothing (Just (plantedRef "cs-card"))), [plantedRef "cs-spell", plantedRef "cs-card"]),
        ("later-payment", Effect.LaterPayment (LaterPayment.MkLaterPayment Duration.UntilEndOfTurn (Cost.Type.MkCost Nothing []) (Seq.singleton (Effect.PreventNextDamage (PreventNextDamage.MkPreventNextDamage Duration.UntilEndOfTurn Nothing (Just (plantedRef "lp")) Nothing Nothing Nothing (Filter.Type.And []) (Quantity.Type.Literal 1) Seq.empty)))), [plantedRef "lp"]),
        ("prevent-next-damage", Effect.PreventNextDamage (PreventNextDamage.MkPreventNextDamage Duration.UntilEndOfTurn Nothing (Just (plantedRef "pn")) Nothing Nothing Nothing (Filter.Type.And []) (Quantity.Type.Literal 1) Seq.empty), [plantedRef "pn"]),
        ("prevent-all-damage", Effect.PreventAllDamage (PreventAllDamage.MkPreventAllDamage Duration.UntilEndOfTurn Nothing (Just (plantedRef "pa")) Nothing Nothing DamageDirection.DealtTo Nothing (Filter.Type.And []) Seq.empty RiderObligation.Mandatory), [plantedRef "pa"]),
        ("redirect-damage", Effect.RedirectDamage (RedirectDamage.MkRedirectDamage Duration.UntilEndOfTurn Nothing Nothing (Just (plantedRef "rd-from")) Nothing Nothing (RedirectDestination.Fixed (plantedRef "rd-to")) Nothing Uses.Unlimited (Filter.Type.And []) DamageDirection.DealtTo False), [plantedRef "rd-from", plantedRef "rd-to"]),
        ("counter", Effect.Counter (Counter.MkCounter (plantedRef "co") Nothing Nothing Nothing), [plantedRef "co"]),
        ("put-counters", Effect.PutCounters (PutCounters.MkPutCounters CounterKind.PlusOnePlusOne [] (Quantity.Type.Literal 1) (plantedRef "pc") Nothing Nothing Nothing [PutCountersPart.MkPutCountersPart CounterKind.Stun [] (Quantity.Type.Literal 1) (plantedRef "pc-also")]), [plantedRef "pc", plantedRef "pc-also"]),
        ("remove-counters", Effect.RemoveCounters (RemoveCounters.MkRemoveCounters CounterKind.PlusOnePlusOne (Quantity.Type.Literal 1) (plantedRef "rc") Nothing), [plantedRef "rc"]),
        ("divide", Effect.Divide (Divide.MkDivide (Quantity.Type.Literal 3) (plantedRef "dv") (PlayerRef.Relative PlayerRelation.You) (Quantity.Type.Literal 0) (SlotName.MkSlotName (Text.pack "split"))), [plantedRef "dv"]),
        ("move-counters", Effect.MoveCounters (MoveCounters.MkMoveCounters (plantedRef "mc-from") MovedKinds.Every Nothing (plantedRef "mc-to")), [plantedRef "mc-from", plantedRef "mc-to"]),
        ("put-counters-from", Effect.PutCountersFrom (PutCountersFrom.MkPutCountersFrom (SlotName.MkSlotName (Text.pack "giver")) Nothing (plantedRef "pf") Nothing), [plantedRef "pf"]),
        ("put-counter-of-each-kind", Effect.PutCounterOfEachKind (PutCounterOfEachKind.MkPutCounterOfEachKind (CounterKindsFrom.KindsOn (plantedRef "pk-among")) KindsPut.Every False (plantedRef "pk-ref") Nothing), [plantedRef "pk-among", plantedRef "pk-ref"]),
        ("put-counter-of-each-keyword", Effect.PutCounterOfEachKind (PutCounterOfEachKind.MkPutCounterOfEachKind (CounterKindsFrom.KeywordsOn (KeywordDesignator.OfFamily KeywordFamily.Hexproof) (plantedRef "pw-among")) KindsPut.Every False (plantedRef "pw-ref") Nothing), [plantedRef "pw-among", plantedRef "pw-ref"]),
        ("tap", Effect.Tap (Tap.plain (plantedRef "ta")), [plantedRef "ta"]),
        ("untap", Effect.Untap (plantedRef "un"), [plantedRef "un"]),
        ("set-half-locked", Effect.SetHalfLocked (SetHalfLocked.MkSetHalfLocked False False (plantedRef "hl")), [plantedRef "hl"]),
        ("unattach", Effect.Unattach (plantedRef "ua"), [plantedRef "ua"]),
        ("detain", Effect.Detain (plantedRef "dt"), [plantedRef "dt"]),
        ("earthbend", Effect.Earthbend (Earthbend.MkEarthbend (Quantity.Type.Literal 1) (plantedRef "eb")), [plantedRef "eb"]),
        ("airbend", Effect.Airbend (plantedRef "ab"), [plantedRef "ab"]),
        ("assimilate", Effect.Assimilate (plantedRef "as"), [plantedRef "as"]),
        ("set-in-motion", Effect.SetInMotion (plantedRef "sm"), [plantedRef "sm"]),
        ("goad", Effect.Goad (plantedRef "go"), [plantedRef "go"]),
        ("does-not-untap-next", Effect.DoesNotUntapNext (DoesNotUntapNext.MkDoesNotUntapNext (plantedRef "du") 1), [plantedRef "du"]),
        ("return-during-next-untap", Effect.ReturnDuringNextUntap (plantedRef "ru"), [plantedRef "ru"]),
        ("transform", Effect.Transform (plantedRef "tr"), [plantedRef "tr"]),
        ("convert", Effect.Convert (plantedRef "cv"), [plantedRef "cv"]),
        ("meld", Effect.Meld (Meld.MkMeld (plantedRef "me") () EntryRiders.defaultValue), [plantedRef "me"]),
        ("phase-out", Effect.PhaseOut (PhaseOut.MkPhaseOut (plantedRef "po") Nothing Nothing Nothing Nothing), [plantedRef "po"]),
        ("turn-face-down", Effect.TurnFaceDown (TurnFaceDown.MkTurnFaceDown (plantedRef "tf") FaceDownCharacteristics.defaultValue), [plantedRef "tf"]),
        ("turn-face-up", Effect.TurnFaceUp (plantedRef "tu"), [plantedRef "tu"]),
        ("remove-from-combat", Effect.RemoveFromCombat (RemoveFromCombat.MkRemoveFromCombat (plantedRef "rc") Unblocking.StayBlocked), [plantedRef "rc"]),
        ("block-attacker", Effect.BlockAttacker (plantedRef "ba"), [plantedRef "ba"]),
        ("reselect-attack", Effect.ReselectAttack (ReselectAttack.MkReselectAttack (plantedRef "ra") (ReselectedAttack.Among (Set.singleton AttackTargetKind.OfPlayer))), [plantedRef "ra"]),
        ("join-attack", Effect.JoinAttack (JoinAttack.MkJoinAttack (plantedRef "ja") (JoinedAttack.Alongside (PlayerRef.Relative PlayerRelation.You))), [plantedRef "ja"]),
        ("gain-control", Effect.GainControl (GainControl.MkGainControl Duration.UntilEndOfTurn (plantedRef "gc") Nothing (PlayerRef.Relative PlayerRelation.You)), [plantedRef "gc"]),
        ("require-block", Effect.RequireBlock (RequireBlock.MkRequireBlock Duration.UntilEndOfTurn (RestrictedCreatures.Named (plantedRef "rb-blocker")) (Just (RestrictedCreatures.Named (plantedRef "rb-attacker"))) RequirementArity.EachSubject), [plantedRef "rb-blocker", plantedRef "rb-attacker"]),
        ("prohibit", Effect.Prohibit (Prohibit.MkProhibit Prohibition.Regenerate Duration.UntilEndOfTurn (RestrictedCreatures.Named (plantedRef "cb"))), [plantedRef "cb"]),
        ("require-attack", Effect.RequireAttack (RequireAttack.MkRequireAttack Duration.UntilEndOfTurn (RestrictedCreatures.Named (plantedRef "ra")) (Just (RecipientRef.Players (PlayerRef.Relative PlayerRelation.You)))), [plantedRef "ra"]),
        ("require-attack-permanent", Effect.RequireAttack (RequireAttack.MkRequireAttack Duration.UntilEndOfTurn (RestrictedCreatures.Named (plantedRef "rp-attacker")) (Just (RecipientRef.Permanents (plantedRef "rp-defender")))), [plantedRef "rp-attacker", plantedRef "rp-defender"]),
        ("forbid-attack", Effect.ForbidAttack (ForbidAttack.MkForbidAttack Duration.UntilEndOfTurn (RestrictedCreatures.Named (plantedRef "fa")) Nothing), [plantedRef "fa"]),
        ("undesignate", Effect.Undesignate (Undesignate.MkUndesignate (LosableDesignation.Mark Designation.Suspected) (plantedRef "us")), [plantedRef "us"]),
        ("shuffle-into-library", Effect.ShuffleIntoLibrary (ShuffleIntoLibrary.MkShuffleIntoLibrary Nothing (plantedRef "sl") Nothing), [plantedRef "sl"]),
        ("ante", Effect.Ante (Ante.MkAnte (PlayerRef.Relative PlayerRelation.You) (plantedRef "an") Nothing), [plantedRef "an"]),
        ("put-sticker", Effect.PutSticker (PutSticker.MkPutSticker (PlayerRef.Relative PlayerRelation.You) (plantedRef "ps") (Set.singleton StickerKind.Art) Nothing False Nothing False), [plantedRef "ps"]),
        ("set-owner", Effect.SetOwner (SetOwner.MkSetOwner (PlayerRef.Relative PlayerRelation.You) (plantedRef "so")), [plantedRef "so"]),
        ("exchange-ownership", Effect.ExchangeOwnership (ExchangeOwnership.MkExchangeOwnership (plantedRef "eo") (plantedRef "ep")), [plantedRef "eo", plantedRef "ep"]),
        ("exchange-card-zones", Effect.ExchangeCardZones (ExchangeCardZones.MkExchangeCardZones (plantedRef "ec") (ObjectRef.ChosenCardInHand handChoice)), [plantedRef "ec", ObjectRef.ChosenCardInHand handChoice]),
        ("offer-cast", Effect.OfferCast (OfferCast.MkOfferCast (Just (plantedRef "oc")) False (PlayerRef.Relative PlayerRelation.You) CastObligation.Optional PermissionVerb.Cast CastOffer.defaultValue CastRepetition.Once False False Nothing), [plantedRef "oc"]),
        ("grant-play-from-exile", Effect.GrantPlayFromExile (GrantPlayFromExile.MkGrantPlayFromExile Duration.UntilEndOfTurn (PlayerRef.Relative PlayerRelation.You) (plantedRef "gp") ManaSpending.AsProduced Nothing Nothing PermissionVerb.Play 0 Nothing TapState.Untapped TapState.Untapped Nothing [] GrantZone.Exile (Filter.Type.And [])), [plantedRef "gp"]),
        ("grant-look-at-exiled", Effect.GrantLookAtExiled (GrantLookAtExiled.MkGrantLookAtExiled (plantedRef "gl") (PlayerRef.Relative PlayerRelation.You) False), [plantedRef "gl"]),
        ("make-plotted", Effect.MakePlotted (plantedRef "mp"), [plantedRef "mp"]),
        ("make-foretold", Effect.MakeForetold (MakeForetold.MkMakeForetold (plantedRef "mf") Nothing), [plantedRef "mf"]),
        ("make-warped", Effect.MakeWarped (plantedRef "mw"), [plantedRef "mw"]),
        ("for-each", Effect.ForEach (ForEach.MkForEach (plantedRef "fe") LoopMembers.Every (SlotName.MkSlotName (Text.pack "each")) Seq.empty False Nothing Map.empty LoopOrder.Apnap), [plantedRef "fe"]),
        ("heal", Effect.Heal (plantedRef "he"), [plantedRef "he"]),
        ("choose-new-targets", Effect.ChooseNewTargets (ChooseNewTargets.MkChooseNewTargets (plantedRef "cnt") (PlayerRef.Relative PlayerRelation.You)), [plantedRef "cnt"]),
        ("change-targets", Effect.ChangeTargets (ChangeTargets.MkChangeTargets (plantedRef "ct") ChangeCount.One (Just (RecipientRef.Permanents (plantedRef "cto"))) [RecipientRef.Permanents (plantedRef "ctb")] CardSelection.ByChoice), [plantedRef "ct", plantedRef "cto", plantedRef "ctb"]),
        ("exchange-values", Effect.ExchangeValues (ExchangeValues.MkExchangeValues (ExchangedValue.Power (plantedRef "xv-power")) (ExchangedValue.Toughness (plantedRef "xv-toughness")) Duration.Indefinite), [plantedRef "xv-power", plantedRef "xv-toughness"])
      ]

-- The ref plantedRef at one position, named for it so a position answering with
-- another position's ref is visible rather than merely absent.
plantedRef :: String -> ObjectRef.ObjectRef
plantedRef = ObjectRef.InSlot . SlotName.MkSlotName . Text.pack

-- One planted effect per position a PlayerRef sits in, each reference naming its
-- own position, paired with what Resolve.effectPlayerRefs owes back.
-- objectRefPositions' twin one type over, and written out for its reason: the
-- compiler forces an arm per OPCODE, not a reference per FIELD, so a second
-- PlayerRef field on a payload that already has one would answer with the first
-- alone and compile.
playerRefPositions :: [(String, Effect.Effect () (), [PlayerRef.PlayerRef])]
playerRefPositions =
  let one = Quantity.Type.Literal 1
      playerQuantity stem = PlayerQuantity.MkPlayerQuantity (plantedPlayer stem) one
      affecting effect = Effect.AffectPlayers (AffectPlayers.MkAffectPlayers Duration.UntilEndOfTurn (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You)) effect)
   in [ ("add-mana", Effect.AddMana (ManaAddition.MkManaAddition (plantedPlayer "am") (ManaProduction.AnyColor ColorSpread.OneColor) (Quantity.Type.Literal 1) ManaRetention.Ordinary Nothing Nothing Nothing False), [plantedPlayer "am"]),
        ("add-mana-pooled", Effect.AddMana (ManaAddition.MkManaAddition (plantedPlayer "amp") (ManaProduction.Pooled (ManaCount.MkManaCount (plantedPlayer "amp-pool") ManaFilter.Any)) (Quantity.Type.Literal 1) ManaRetention.Ordinary Nothing Nothing Nothing False), [plantedPlayer "amp", plantedPlayer "amp-pool"]),
        ("firebend", Effect.Firebend (ManaAddition.MkManaAddition (plantedPlayer "fb") (ManaProduction.AnyColor ColorSpread.OneColor) (Quantity.Type.Literal 1) ManaRetention.Ordinary Nothing Nothing Nothing False), [plantedPlayer "fb"]),
        ("search", Effect.Search (Search.MkSearch (plantedPlayer "se-searcher") (plantedPlayer "se-owner") Set.empty False Nothing (Filter.Type.And []) Seq.empty False SearchDestination.Battlefield Map.empty (Just (EntryController.Instructed (plantedPlayer "se-under"))) Nothing Nothing Nothing Nothing Set.empty False False Nothing CardSelection.ByChoice Nothing Nothing), [plantedPlayer "se-searcher", plantedPlayer "se-owner", plantedPlayer "se-under"]),
        ("draw", Effect.Draw (Draw.MkDraw (plantedPlayer "dr") one Nothing Nothing Nothing Nothing), [plantedPlayer "dr"]),
        ("note-number", Effect.Note (NoteKind.Number one (Just (plantedPlayer "nn"))), [plantedPlayer "nn"]),
        ("put-counters-putter", Effect.PutCounters (PutCounters.MkPutCounters CounterKind.PlusOnePlusOne [] one (ObjectRef.EachMatching (Filter.Type.And [])) Nothing Nothing (Just (plantedPlayer "pp")) []), [plantedPlayer "pp"]),
        ("put-counters-from-putter", Effect.PutCountersFrom (PutCountersFrom.MkPutCountersFrom (SlotName.MkSlotName (Text.pack "giver")) Nothing (ObjectRef.EachMatching (Filter.Type.And [])) (Just (plantedPlayer "pfp"))), [plantedPlayer "pfp"]),
        ("mill", Effect.Mill (Mill.MkMill (plantedPlayer "mi") one Nothing Nothing), [plantedPlayer "mi"]),
        ("scry", Effect.Scry (playerQuantity "sc"), [plantedPlayer "sc"]),
        ("surveil", Effect.Surveil (Surveil.MkSurveil (plantedPlayer "su") one Nothing), [plantedPlayer "su"]),
        ("amass", Effect.Amass (Amass.MkAmass (plantedPlayer "as") one (AmassKind.Army Subtype.Goblin) Nothing), [plantedPlayer "as"]),
        ("fateseal", Effect.Fateseal (playerQuantity "fs"), [plantedPlayer "fs"]),
        ("clash", Effect.Clash Clash.MkClash {Clash.slot = SlotName.MkSlotName (Text.pack "won"), Clash.opponent = Nothing, Clash.with = Just (plantedPlayer "cl")}, [plantedPlayer "cl"]),
        ("discover", Effect.Discover (Discover.MkDiscover (plantedPlayer "di") one Nothing), [plantedPlayer "di"]),
        ("reveal", Effect.Reveal (Reveal.MkReveal (plantedRef "rv") Nothing (Just (plantedPlayer "rv"))), [plantedPlayer "rv"]),
        ("look-at", Effect.LookAt (LookAt.MkLookAt (plantedRef "la") (SlotName.MkSlotName (Text.pack "seen")) (plantedPlayer "lk")), [plantedPlayer "lk"]),
        ("choose-player-at-random", Effect.ChoosePlayerAtRandom (ChoosePlayerAtRandom.MkChoosePlayerAtRandom (PlayerScope.Related PlayerRelation.Opponent) (SlotName.MkSlotName (Text.pack "chosen")) (Just (plantedPlayer "cr"))), [plantedPlayer "cr"]),
        ("guess", Effect.Guess Guess.MkGuess {Guess.subject = GuessSubject.Cards CardGuess.MkCardGuess {CardGuess.cards = plantedRef "gu", CardGuess.over = GuessOver.TheCard, CardGuess.slot = SlotName.MkSlotName (Text.pack "gs"), CardGuess.proposition = Filter.Type.And []}, Guess.guesser = plantedPlayer "gu", Guess.right = SlotName.MkSlotName (Text.pack "gr")}, [plantedPlayer "gu"]),
        ("arrange-in-library", Effect.Arrange (Arrange.MkArrange (plantedRef "al") (plantedPlayer "ac") (Just LibraryPosition.Top) Nothing CardSelection.ByChoice (Just (plantedPlayer "ah"))), [plantedPlayer "ac", plantedPlayer "ah"]),
        ("move-to-zone-arranged", Effect.MoveToZone (MoveToZone.MkMoveToZone (plantedRef "ma") Zone.Library EntryRiders.defaultValue {EntryRiders.under = EntryController.Instructed (plantedPlayer "mu")} Nothing Nothing (LibraryPlacement.ArrangedBy (ArrangedArrival.MkArrangedArrival LibraryPosition.Top (plantedPlayer "mc"))) Nothing Piling.Unpiled), [plantedPlayer "mu", plantedPlayer "mc"]),
        ("move-to-zone-end-chosen", Effect.MoveToZone (MoveToZone.MkMoveToZone (plantedRef "me") Zone.Library EntryRiders.defaultValue {EntryRiders.under = EntryController.Stated Nothing} Nothing Nothing (LibraryPlacement.EndChosenBy (Just (plantedPlayer "mx"))) Nothing Piling.Unpiled), [plantedPlayer "mx"]),
        ("lose-life", Effect.LoseLife (LifeLoss.MkLifeLoss (plantedPlayer "ll") one LifeLossCause.ByEffect Nothing), [plantedPlayer "ll"]),
        ("gain-life", Effect.GainLife (playerQuantity "gl"), [plantedPlayer "gl"]),
        ("set-life-total", Effect.SetLifeTotal (playerQuantity "sl"), [plantedPlayer "sl"]),
        ("exchange-values", Effect.ExchangeValues (ExchangeValues.MkExchangeValues (ExchangedValue.LifeTotal (plantedPlayer "xv-one")) (ExchangedValue.LifeTotal (plantedPlayer "xv-other")) Duration.Indefinite), [plantedPlayer "xv-one", plantedPlayer "xv-other"]),
        ("exchange-zones", Effect.ExchangeZones (ExchangeZones.MkExchangeZones (plantedPlayer "xz") ZonePair.HandAndGraveyard), [plantedPlayer "xz"]),
        ("lose-game", Effect.LoseGame (plantedPlayer "lg"), [plantedPlayer "lg"]),
        ("win-game", Effect.WinGame (plantedPlayer "wg"), [plantedPlayer "wg"]),
        ("increase-speed", Effect.IncreaseSpeed (playerQuantity "is"), [plantedPlayer "is"]),
        ("decrease-speed", Effect.DecreaseSpeed (SpeedDecrease.MkSpeedDecrease (plantedPlayer "ds") one 0), [plantedPlayer "ds"]),
        ("create", Effect.Create (Create.MkCreate one () EntryRiders.defaultValue Nothing (plantedPlayer "cr") False False Nothing Nothing False []), [plantedPlayer "cr"]),
        ("create-copy", Effect.CreateCopy (CreateCopy.MkCreateCopy one (CopyOriginal.OfObject (plantedRef "cp")) EntryRiders.defaultValue Nothing [] (plantedPlayer "ccp") False Nothing), [plantedPlayer "ccp"]),
        ("conjure", Effect.Conjure (Conjure.MkConjure one (ConjureCards.Written (NonEmpty.singleton ())) Conjure.defaultSelection False ConjureDestination.Hand Nothing (plantedPlayer "cj")), [plantedPlayer "cj"]),
        ("create-emblem", Effect.CreateEmblem (CreateEmblem.MkCreateEmblem () (plantedPlayer "ce")), [plantedPlayer "ce"]),
        ("skip-phase", Effect.SkipPhase SkipPhase.MkSkipPhase {SkipPhase.player = plantedPlayer "sn", SkipPhase.selector = SkipWindow.PartOfTurn PhaseSelector.CombatPhase, SkipPhase.uses = Uses.Once, SkipPhase.duration = Duration.Indefinite, SkipPhase.count = SkipPhase.defaultCount}, [plantedPlayer "sn"]),
        ("gain-player-counters", Effect.GainPlayerCounters (PlayerCounters.MkPlayerCounters (plantedPlayer "gp") PlayerCounterKind.Rad one []), [plantedPlayer "gp"]),
        ("remove-player-counters", Effect.RemovePlayerCounters (RemovePlayerCounters.MkRemovePlayerCounters (plantedPlayer "rp") PlayerCounterKind.Rad one Nothing), [plantedPlayer "rp"]),
        ("require-attack", Effect.RequireAttack (RequireAttack.MkRequireAttack Duration.UntilEndOfTurn (RestrictedCreatures.Named (plantedRef "ra")) (Just (RecipientRef.Players (plantedPlayer "ra-defender")))), [plantedPlayer "ra-defender"]),
        ("change-targets", Effect.ChangeTargets (ChangeTargets.MkChangeTargets (plantedRef "ct") ChangeCount.Every (Just (RecipientRef.Players (plantedPlayer "ct-onto"))) [RecipientRef.Players (plantedPlayer "ct-barred")] CardSelection.ByChoice), [plantedPlayer "ct-onto", plantedPlayer "ct-barred"]),
        ("choose-new-targets", Effect.ChooseNewTargets (ChooseNewTargets.MkChooseNewTargets (plantedRef "cnt") (plantedPlayer "cnt-chooser")), [plantedPlayer "cnt-chooser"]),
        ("control-player-next", Effect.ControlPlayerNext (ControlPlayerNext.MkControlPlayerNext (SlotName.MkSlotName (Text.pack "cn")) ControlSpan.NextTurn (plantedPlayer "cn-decider")), [plantedPlayer "cn-decider"]),
        ("gain-control", Effect.GainControl (GainControl.MkGainControl Duration.Indefinite (plantedRef "gc") Nothing (plantedPlayer "gc")), [plantedPlayer "gc"]),
        ("reselect-attack that player", Effect.ReselectAttack (ReselectAttack.MkReselectAttack (plantedRef "ra") (ReselectedAttack.ThatPlayer (plantedPlayer "ra"))), [plantedPlayer "ra"]),
        ("join-attack", Effect.JoinAttack (JoinAttack.MkJoinAttack (plantedRef "ja") (JoinedAttack.Alongside (plantedPlayer "ja"))), [plantedPlayer "ja"]),
        ("join-attack that player", Effect.JoinAttack (JoinAttack.MkJoinAttack (plantedRef "ja") (JoinedAttack.ThatPlayer (plantedPlayer "ja"))), [plantedPlayer "ja"]),
        ("blight", Effect.Blight (Blight.MkBlight (plantedPlayer "bl") one Nothing), [plantedPlayer "bl"]),
        ("take-extra-turn", Effect.TakeExtraTurn TakeExtraTurn.MkTakeExtraTurn {TakeExtraTurn.player = plantedPlayer "te", TakeExtraTurn.skips = Set.empty, TakeExtraTurn.count = Quantity.Type.Literal 1, TakeExtraTurn.after = ExtraTurnPlacement.ThisTurn}, [plantedPlayer "te"]),
        ("shuffle-into-library", Effect.ShuffleIntoLibrary (ShuffleIntoLibrary.MkShuffleIntoLibrary (Just (plantedPlayer "si")) (plantedRef "si") Nothing), [plantedPlayer "si"]),
        ("ante", Effect.Ante (Ante.MkAnte (plantedPlayer "ap") (plantedRef "ap") Nothing), [plantedPlayer "ap"]),
        ("put-sticker", Effect.PutSticker (PutSticker.MkPutSticker (plantedPlayer "pp") (plantedRef "pp") (Set.singleton StickerKind.Art) Nothing False Nothing False), [plantedPlayer "pp"]),
        ("set-owner", Effect.SetOwner (SetOwner.MkSetOwner (plantedPlayer "sp") (plantedRef "sp")), [plantedPlayer "sp"]),
        ("shuffle", Effect.Shuffle (plantedPlayer "sh"), [plantedPlayer "sh"]),
        ("divide", Effect.Divide (Divide.MkDivide one (plantedRef "dv") (plantedPlayer "dv") (Quantity.Type.Literal 0) (SlotName.MkSlotName (Text.pack "split"))), [plantedPlayer "dv"]),
        ("cloak", Effect.Cloak (Cloak.MkCloak (plantedPlayer "ck") (Just (plantedRef "ck-cards")) False TapState.Untapped Nothing), [plantedPlayer "ck"]),
        ("manifestDread", Effect.ManifestDread (ManifestDread.MkManifestDread (plantedPlayer "md") one Nothing), [plantedPlayer "md"]),
        ("choose-group", Effect.ChooseGroup (ChooseGroup.MkChooseGroup Grouping.Sectors (SlotName.MkSlotName (Text.pack "cgp")) Nothing (plantedPlayer "cgp") CardSelection.ByChoice), [plantedPlayer "cgp"]),
        ("choose-permanents", Effect.ChoosePermanents (ChoosePermanents.MkChoosePermanents (ChosenPermanents.MkChosenPermanents (Filter.Type.And []) (plantedPlayer "cp") (HowMany.UpTo Nothing) Nothing Zone.Battlefield Set.empty CardSelection.ByChoice Set.empty) (SlotName.MkSlotName (Text.pack "cp")) (Just (plantedPlayer "cp-piles")) Nothing False Nothing False), [plantedPlayer "cp", plantedPlayer "cp-piles"]),
        ("discard-counted", Effect.Discard (Discard.Counted (CountedDiscard.MkCountedDiscard (plantedPlayer "dc") one Nothing False)), [plantedPlayer "dc"]),
        ("discard-any-number", Effect.Discard (Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard (plantedPlayer "da") (AnyNumberMatching.MkAnyNumberMatching (Filter.Type.And []) Nothing) Nothing)), [plantedPlayer "da"]),
        ("player-sacrifices", Effect.PlayerSacrifices (PlayerSacrifices.MkPlayerSacrifices (plantedPlayer "ps") Nothing (Filter.Type.And []) [] one Nothing Nothing CardSelection.ByChoice), [plantedPlayer "ps"]),
        ("flip-coin", Effect.FlipCoin FlipCoin.MkFlipCoin {FlipCoin.count = FlipCount.Coins one, FlipCoin.reading = CoinReading.Heads, FlipCoin.slot = SlotName.MkSlotName (Text.pack "fc"), FlipCoin.misses = Nothing, FlipCoin.flipper = plantedPlayer "fc", FlipCoin.each = Nothing}, [plantedPlayer "fc"]),
        ("choose-card-name", Effect.ChooseCardName (ChooseCardName.MkChooseCardName (plantedPlayer "cn") (Filter.Type.And []) Nothing CardSelection.ByChoice EarlierChoices.Forgotten), [plantedPlayer "cn"]),
        ("choose-quality", Effect.ChooseQuality (ChooseQuality.MkChooseQuality ChosenQuality.Parity False False (QualityChooser.Player (plantedPlayer "cq")) Nothing), [plantedPlayer "cq"]),
        ("choose-quality-each", Effect.ChooseQuality (ChooseQuality.MkChooseQuality ChosenQuality.Parity False False (QualityChooser.EachPlayer (plantedPlayer "cqe") ChoiceDistinct.MayRepeat) Nothing), [plantedPlayer "cqe"]),
        ("for-each-starting-with", Effect.ForEach (ForEach.MkForEach (ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.AnyPlayer) Nothing Nothing)) LoopMembers.Every (SlotName.MkSlotName (Text.pack "each")) Seq.empty False Nothing Map.empty (LoopOrder.StartingWith (plantedPlayer "fe-start") Nothing)), [plantedPlayer "fe-start"]),
        ("repeat", Effect.Repeat (Repeat.MkRepeat (Again.AskPlayer (plantedPlayer "rp-chooser")) Seq.empty Seq.empty Nothing (Just (plantedPlayer "rp-other")) Seq.empty Nothing Set.empty), [plantedPlayer "rp-chooser", plantedPlayer "rp-other"]),
        ("pay-any", Effect.PayAny (PayAny.MkPayAny PaidResource.Life (SlotName.MkSlotName (Text.pack "pa")) False (plantedPlayer "pa-payer") Nothing), [plantedPlayer "pa-payer"]),
        ("choose-number", Effect.ChooseNumber (ChooseNumber.MkChooseNumber (SlotName.MkSlotName (Text.pack "number")) 0 Nothing (plantedPlayer "cn-chooser") CardSelection.ByChoice), [plantedPlayer "cn-chooser"]),
        ("offer-cast", Effect.OfferCast (OfferCast.MkOfferCast (Just (plantedRef "oc-ref")) False (plantedPlayer "oc-caster") CastObligation.Optional PermissionVerb.Cast CastOffer.defaultValue CastRepetition.Once False False Nothing), [plantedPlayer "oc-caster"]),
        ("grant-play-from-exile", Effect.GrantPlayFromExile (GrantPlayFromExile.MkGrantPlayFromExile Duration.UntilEndOfTurn (plantedPlayer "gp-player") (plantedRef "gp-ref") ManaSpending.AsProduced Nothing Nothing PermissionVerb.Play 0 Nothing TapState.Untapped TapState.Untapped Nothing [] GrantZone.Exile (Filter.Type.And [])), [plantedPlayer "gp-player"]),
        ("grant-look-at-exiled", Effect.GrantLookAtExiled (GrantLookAtExiled.MkGrantLookAtExiled (plantedRef "gl-ref") (plantedPlayer "gl-player") False), [plantedPlayer "gl-player"]),
        -- CR 611.2a's reference nested in the DURATION rather than in a field of
        -- the opcode -- the seat the window is counted against (Suspend
        -- Aggression). Planted on this opcode because it is the one a card writes
        -- it on; Resolve.durationPlayerRefs is the traversal, and the arms that
        -- join it in are the same ones slotsOf joins durationSlots in --
        -- ModifyTarget, BecomeCopy, Replace, the three prevention opcodes,
        -- RedirectDamage and this one.
        ("arm-delayed-trigger", Effect.ArmDelayedTrigger (ArmDelayedTrigger.MkArmDelayedTrigger (AbilityName.MkAbilityName (Text.pack "ad")) (Onset.FromNextTurnOf (Just (plantedPlayer "ad-onset"))) (Just (Duration.UntilPaid (UntilPaid.MkUntilPaid (plantedPlayer "ad-payer") (Cost.Type.MkCost Nothing [])))) Nothing (Just (plantedPlayer "ad-recipient"))), [plantedPlayer "ad-payer", plantedPlayer "ad-recipient", plantedPlayer "ad-onset"]),
        ("grant-play-from-exile-duration", Effect.GrantPlayFromExile (GrantPlayFromExile.MkGrantPlayFromExile (Duration.UntilEndOfNextTurnOf (plantedPlayer "gp-duration")) (plantedPlayer "gp-player") (plantedRef "gp-ref") ManaSpending.AsProduced Nothing Nothing PermissionVerb.Play 0 Nothing TapState.Untapped TapState.Untapped Nothing [] GrantZone.Exile (Filter.Type.And [])), [plantedPlayer "gp-duration", plantedPlayer "gp-player"]),
        -- CR 400.1's reference nested in the PLAYER EFFECT rather than in a field of
        -- the opcode -- the CR 601.3 / 305.1 / 702.170f permissions that name whose
        -- zone (Sen Triplets). All three are planted, since Parun.Engine.PlayerEffect's
        -- traversal is what the AffectPlayers arm delegates to and a missing arm
        -- there answers [] rather than failing to compile.
        ("affect-players-named", Effect.AffectPlayers (AffectPlayers.MkAffectPlayers Duration.UntilEndOfTurn (AffectedPlayers.Named (plantedPlayer "ap-named")) PlayerEffect.CantCastSpells), [plantedPlayer "ap-named"]),
        ("affect-players-all-but", Effect.AffectPlayers (AffectPlayers.MkAffectPlayers Duration.UntilEndOfTurn (AffectedPlayers.AllBut (plantedPlayer "ap-all-but")) PlayerEffect.CantCastSpells), [plantedPlayer "ap-all-but"]),
        ("affect-players-cast-from", affecting (PlayerEffect.CastFrom (CastFromZone.MkCastFromZone (Just (InZone.MkInZone Zone.Hand (plantedPlayer "ap-cast"))) (Filter.Type.And []) PermissionLimit.Unlimited PermissionVerb.Cast PermissionPool.EveryCard [] 0 ManaSpending.AsProduced Nothing Nothing TapState.Untapped Nothing Nothing Set.empty False False)), [plantedPlayer "ap-cast"]),
        ("affect-players-play-lands-from", affecting (PlayerEffect.PlayLandsFrom (InZone.MkInZone Zone.Graveyard (plantedPlayer "ap-land"))), [plantedPlayer "ap-land"]),
        ("affect-players-plot-from", affecting (PlayerEffect.PlotFrom (PlotFromZone.MkPlotFromZone (InZone.MkInZone Zone.Library (plantedPlayer "ap-plot")) (Filter.Type.And []))), [plantedPlayer "ap-plot"]),
        -- And an arm carrying none, so the traversal is shown answering nothing where
        -- there is nothing to answer.
        ("affect-players-cant-cast", affecting PlayerEffect.CantCastSpells, [])
      ]

-- The same list one type in, for the ObjectRef arms that count PER SEAT
-- (CR 400.1's per-player zones). Resolve.objectRefPlayerRefs is what owes these.
objectRefPlayerRefPositions :: [(String, ObjectRef.ObjectRef, [PlayerRef.PlayerRef])]
objectRefPlayerRefPositions =
  [ ("top-of-library", ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary (plantedPlayer "tl") (Quantity.Type.Literal 1) Nothing LibraryPosition.Top), [plantedPlayer "tl"]),
    ("top-of-library-until", ObjectRef.TopOfLibraryUntil (TopOfLibraryUntil.MkTopOfLibraryUntil (plantedPlayer "tu") (Filter.Type.And []) (Quantity.Type.Literal 1) (Quantity.Type.Literal 1) Nothing Nothing), [plantedPlayer "tu"]),
    ("top-of-graveyard", ObjectRef.TopOfGraveyard (TopOfGraveyard.MkTopOfGraveyard (plantedPlayer "tg") (Quantity.Type.Literal 1) (Filter.Type.And []) LibraryPosition.Top), [plantedPlayer "tg"]),
    ("chosen-card-in-hand", ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand (plantedPlayer "ch") (Filter.Type.And []) HowMany.one Nothing), [plantedPlayer "ch"]),
    ("random-card-in-hand", ObjectRef.RandomCard (RandomCard.MkRandomCard HiddenZone.Hand (plantedPlayer "rh") (Filter.Type.And []) (Quantity.Type.Literal 1)), [plantedPlayer "rh"]),
    ("random-card-in-library", ObjectRef.RandomCard (RandomCard.MkRandomCard HiddenZone.Library (plantedPlayer "rl") (Filter.Type.And []) (Quantity.Type.Literal 1)), [plantedPlayer "rl"]),
    -- And the two CHOOSERS, which name a seat without counting per seat --
    -- Animal Magnetism's and Wormfang Crab's opponent.
    ("chosen-card-from-among", ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong (SlotName.MkSlotName (Text.pack "group")) (Filter.Type.And []) HowMany.one Nothing Nothing Set.empty (plantedPlayer "cfa") Nothing False CardSelection.ByChoice False), [plantedPlayer "cfa"]),
    -- And Fact or Fiction's pile chooser beside the separating one (CR 700.3).
    ("chosen-card-from-among-pile", ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong (SlotName.MkSlotName (Text.pack "group")) (Filter.Type.And []) (HowMany.UpTo Nothing) Nothing Nothing Set.empty (plantedPlayer "cfa-split") (Just (plantedPlayer "cfa-pile")) False CardSelection.ByChoice False), [plantedPlayer "cfa-split", plantedPlayer "cfa-pile"]),
    ("chosen-permanents", ObjectRef.ChosenPermanents (ChosenPermanents.MkChosenPermanents (Filter.Type.And []) (plantedPlayer "cp") HowMany.one Nothing Zone.Battlefield Set.empty CardSelection.ByChoice Set.empty), [plantedPlayer "cp"])
  ]

-- plantedRef's player half, named for its position for that function's reason.
plantedPlayer :: String -> PlayerRef.PlayerRef
plantedPlayer = PlayerRef.InSlot . SlotName.MkSlotName . Text.pack

-- Every Count reachable from a Quantity, Parun.Engine.QuantitySlot's enumeration:
-- a leaf Count, plus the ones the composing arms nest. ONE enumeration, because
-- Resolve.Slots.quantitySlots reads the same Counts for the slots their FILTERS
-- name and the two must not disagree about where a Count sits.
quantityCounts :: Quantity.Type.Quantity -> [Count.Type.Count Quantity.Type.Quantity]
quantityCounts = QuantitySlot.nestedCounts

-- The Quantities a Count's AGGREGATION carries: Greatest and Total. Named so
-- quantityKindFilters below and Parun.Engine.QuantitySlot's own Count descent
-- reach the same field rather than each spelling the aggregation out.
countQuantities :: Count.Type.Count Quantity.Type.Quantity -> [Quantity.Type.Quantity]
countQuantities count = case Count.Type.aggregation count of
  Aggregation.Members -> []
  Aggregation.Distinct _ -> []
  Aggregation.MostSharing _ -> []
  Aggregation.DistinctNames -> []
  Aggregation.Greatest quantity -> [quantity]
  Aggregation.Total quantity -> [quantity]

-- Every Count reachable from a Condition, off Resolve.conditionQuantities.
conditionCounts :: Condition.Type.Condition -> [Count.Type.Count Quantity.Type.Quantity]
conditionCounts = Foldable.concatMap quantityCounts . Resolve.conditionQuantities

-- Every Condition an "activate only ..." clause holds: only CR 602.5's OnlyIf
-- carries one, the rest naming a window or, for CR 602.5b's counted rider, a
-- record of past activations, whether for the game or for the turn. Both card
-- sweeps take from it,
-- Resolve.conditionQuantities' role one type up.
restrictionConditions :: ActivationRestriction.ActivationRestriction -> [Condition.Type.Condition]
restrictionConditions = Const.getConst . Children.activationRestrictionChildren Children.permissionLeaves {Children.permissionCondition = \condition -> Const.Const [condition]}

-- Every Condition a "cast this spell only ..." clause holds: only CR 601.3's
-- OnlyIf carries one. restrictionConditions' role for the casting side.
castingRestrictionConditions :: CastingRestriction.CastingRestriction -> [Condition.Type.Condition]
castingRestrictionConditions restriction = case restriction of
  CastingRestriction.DuringPhase _ -> []
  CastingRestriction.AttackedThisStep -> []
  CastingRestriction.AfterBlockersDeclared -> []
  CastingRestriction.AfterCombat -> []
  CastingRestriction.BeforeStep _ -> []
  CastingRestriction.DuringCombatBefore _ -> []
  CastingRestriction.DuringTurn _ -> []
  CastingRestriction.NotDuringFirstTurns _ -> []
  CastingRestriction.OnlyIf condition -> [condition]
  CastingRestriction.OnlyFrom _ -> []
  CastingRestriction.SpendOnlyOnX _ -> []
  CastingRestriction.SpendOnly _ -> []

-- The Condition a CR 113.6g can't-be-countered clause holds (Exquisite
-- Firecraft's spell mastery).
counterabilityConditions :: Counterability.Counterability -> [Condition.Type.Condition]
counterabilityConditions counterability = case counterability of
  Counterability.Counterable -> []
  Counterability.CantBeCountered condition -> Maybe.maybeToList condition

-- Every Condition a casting permission holds: CR 601.3d's flash
-- permission's and a graveyard permission's (CR 601.3).
castingPermissionConditions :: CastingPermission.CastingPermission -> [Condition.Type.Condition]
castingPermissionConditions = Const.getConst . Children.castingPermissionChildren Children.permissionLeaves {Children.permissionCondition = \condition -> Const.Const [condition]}

-- Every additional cost a casting permission states (CR 118.8).
castingPermissionCosts :: CastingPermission.CastingPermission -> [CostComponent.CostComponent Keyword.Keyword]
castingPermissionCosts = Const.getConst . Children.castingPermissionChildren Children.permissionLeaves {Children.permissionCost = \cost -> Const.Const [cost]}

-- CR 701.46a's per-clause gate. Mode.allEffects and Modal.allEffects drop clause
-- boundaries by design, so every lint that reaches a card through them needs
-- this beside it, or the gate's Counts -- and through them its Filters -- go
-- unswept.
modeClauseConditions :: Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [Condition.Type.Condition]
modeClauseConditions = Maybe.mapMaybe Clause.condition . Foldable.toList . Mode.clauses

modalClauseConditions :: Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [Condition.Type.Condition]
modalClauseConditions = Foldable.concatMap modeClauseConditions . Modal.modes

-- Every Condition a Duration holds: only ForAsLongAs (CR 611.2b) carries one.
-- Resolve.conditionQuantities' role one type up -- durationCounts below and
-- durationFilters further down both take from it, so the CR 122.1b kind under a
-- "for as long as" clause's number cannot be dropped where its Count is kept
-- (#2740).
durationConditions :: Duration.Duration -> [Condition.Type.Condition]
durationConditions = Const.getConst . Children.durationChildren Children.durationLeaves {Children.durationCondition = \condition -> Const.Const [condition]}

-- Every Count reachable from a Duration, off the enumeration above.
durationCounts :: Duration.Duration -> [Count.Type.Count Quantity.Type.Quantity]
durationCounts = Foldable.concatMap conditionCounts . durationConditions

-- Every Count reachable from a Modification: its quantities (layers 7b/7c),
-- a granted permission's or restriction's condition, and a granted ability's.
-- A Filter's Counts are reached through modificationFilters and countFilters.
modificationCounts :: Projection.Modification -> [Count.Type.Count Quantity.Type.Quantity]
modificationCounts =
  Const.getConst
    . Children.modificationChildren
      Children.modificationLeaves
        { Children.modificationQuantity = Const.Const . quantityCounts,
          Children.modificationCastingPermission = Const.Const . Foldable.concatMap conditionCounts . castingPermissionConditions,
          Children.modificationRestriction = Const.Const . Foldable.concatMap conditionCounts . restrictionConditions,
          Children.modificationAbility = Const.Const . grantedAbilityCounts
        }

-- The Count sweep's visitor for an ability record: each kind of child's Counts,
-- through the sweep for that kind. A cost, a keyword stamp, an affected set and
-- a cost reduction's target Filter hold no Count of their own; their Filters'
-- Counts are reached through cardFilters and countFilters.
abilityCounts :: Children.AbilityChildren Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) (Const.Const [Count.Type.Count Quantity.Type.Quantity])
abilityCounts =
  Children.abilityLeaves
    { Children.abilityQuantity = Const.Const . quantityCounts,
      Children.abilityModal = Const.Const . modalCounts,
      Children.abilityRestriction = Const.Const . Foldable.concatMap conditionCounts . restrictionConditions,
      Children.abilityCondition = Const.Const . conditionCounts,
      Children.abilityTrigger = Const.Const . triggerConditionCounts,
      Children.abilityDuration = Const.Const . durationCounts,
      Children.abilityModification = Const.Const . modificationCounts,
      Children.abilityPlayerEffect = Const.Const . playerEffectCounts,
      Children.abilityReplacement = Const.Const . replacementCounts,
      Children.abilityRules = Const.Const . ruleAbilitiesCounts
    }

-- Every Count a modal payload holds: its clauses' effects, "if" gates (CR
-- 608.2c) and pay gates (CR 118.12), and its selection's "instead" gate and
-- "up to" count (CR 700.2).
modalCounts :: Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [Count.Type.Count Quantity.Type.Quantity]
modalCounts =
  Const.getConst
    . Children.modalChildren
      Children.modalLeaves
        { Children.modalEffect = Const.Const . effectCounts,
          Children.modalCondition = Const.Const . conditionCounts,
          Children.modalInstead = Const.Const . conditionCounts,
          Children.modalQuantity = Const.Const . quantityCounts,
          Children.modalPayGate = Const.Const . Const.getConst . Children.payGateChildren Children.countLeaves {Children.countQuantity = Const.Const . quantityCounts}
        }

-- Every Count a replacement holds: its riders' (CR 615.5) and its minted
-- token's (CR 614.1a), Create's recursion.
replacementCounts :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [Count.Type.Count Quantity.Type.Quantity]
replacementCounts replacement = Foldable.concatMap effectCounts (replacementEffectRiders replacement) <> Foldable.concatMap (overFaces cardCounts) (replacementMintedCards replacement)

-- Every Count reachable from a TriggerCondition: its conditions' (CR 603.8, an
-- attack's or a cast's "while"), nested conditions' included.
triggerConditionCounts :: TriggerCondition.TriggerCondition -> [Count.Type.Count Quantity.Type.Quantity]
triggerConditionCounts =
  Const.getConst
    . Children.triggerConditionChildren
      Children.triggerLeaves
        { Children.triggerNested = Const.Const . triggerConditionCounts,
          Children.triggerState = Const.Const . conditionCounts
        }

-- Every Count reachable from one effect: the Quantities nested in its
-- ObjectRefs, its own Quantity/Duration fields, and -- for Create/CreateEmblem
-- -- every Count in the embedded token/emblem card (the same nesting
-- Parun.Codec's round trip walks).
--
-- The refs come off Resolve.effectObjectRefs ahead of the case, so no arm below
-- names one and this traversal cannot fall behind the engine's two
-- static-analysis passes about which opcodes hold a ref.
effectCounts :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [Count.Type.Count Quantity.Type.Quantity]
effectCounts effect = Foldable.concatMap refCounts (Resolve.effectObjectRefs effect) <> ownCounts effect

-- effectCounts' half that is not an ObjectRef's: what this opcode's own fields
-- hold, and what its nested effects hold through the recursion back into
-- effectCounts.
ownCounts :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [Count.Type.Count Quantity.Type.Quantity]
ownCounts =
  let minted = Const.Const . overFaces cardCounts
   in Const.getConst
        . Children.effectChildren
          Children.effectLeaves
            { Children.onQuantity = Const.Const . quantityCounts,
              Children.onDuration = Const.Const . durationCounts,
              Children.onCondition = Const.Const . conditionCounts,
              Children.onModification = Const.Const . modificationCounts,
              Children.onEffect = Const.Const . effectCounts,
              Children.onCard = minted,
              Children.onConjured = minted,
              Children.onMelded = minted,
              Children.onReplacement = Const.Const . replacementCounts,
              Children.onAbility = Const.Const . foldMap (Const.getConst . Children.triggeredAbilityChildren abilityCounts) . carriedTrigger,
              Children.onPlayerEffect = Const.Const . playerEffectCounts,
              Children.onEntryRiders = Const.Const . foldMap modificationCounts . EntryRiders.characteristics,
              Children.onFaceDown = \listed ->
                Const.Const
                  ( foldMap (\(Power.MkPower quantity) -> quantityCounts quantity) (FaceDownCharacteristics.power listed)
                      <> foldMap (\(Toughness.MkToughness quantity) -> quantityCounts quantity) (FaceDownCharacteristics.toughness listed)
                  ),
              Children.onMovedKinds = Const.Const . foldMap quantityCounts . MovedKinds.quantityOf,
              Children.onRemovalCount = Const.Const . foldMap quantityCounts . RemovalCount.quantityOf,
              Children.onChosenPermanents = Const.Const . foldMap quantityCounts . Resolve.chosenPermanentsQuantities
            }

-- Every effect a card can RESOLVE: its spell's modes, its activated and
-- triggered abilities' modes, and its delayed abilities' modes. Deliberately
-- wider than Card.allEffects (spell modes only) -- a stored continuous effect
-- can be created from any of these, which is what the control lint below is
-- about. Static abilities are absent on purpose: a static ability's
-- modification is never stored.
--
-- CR 107.3: does this cost declare an X? Asked of a SPELL's cost and of an
-- ABILITY's activation cost -- the two costs CR 602.2b calls each other's analog
-- -- so the two halves of the "reads X iff X is declared" lint ask it in the same
-- words.
--
-- Parun.Engine.Cost.hasVariable is the ENGINE's own reading, reused rather than
-- restated so the lint and the announcement cannot disagree about which cards get
-- asked. It reads BOTH halves of a cost: CR 601.2b's "such as an {X} in its mana
-- cost" is an example, and CR 107.3a lists the additional cost beside the mana
-- cost -- Hatred's only X is a CostComponent.PayLife's. Nothing (CR 118.6, an
-- unpayable cost) declares nothing.
declaresVariable :: Cost.Type.Cost Keyword.Keyword -> Bool
declaresVariable = Cost.hasVariable

-- Does this cost REVEAL a card the payer chooses? declaresVariable's shape: CR
-- 601.2h's payment binds Binding.revealedCard (Parun.Engine.Cost.payComponent's
-- RevealCardsFromHand arm, folded onto the spell by Parun.Engine.Cast), so a spell
-- whose cost has such a component may read the slot and one whose cost has not
-- may not.
--
-- CostComponent.Behold is deliberately not counted, though CR 701.4a's hand half
-- IS a reveal: it binds a slot of its own (Binding.beheldObject), and merging
-- the two names would let a spell that beholds read "the revealed card's mana
-- value" off a permanent chosen on the battlefield, which rule 701.4a reveals to
-- nobody. Cost.announcedRecords is its exemption.
revealsAsCost :: Cost.Type.Cost Keyword.Keyword -> Bool
revealsAsCost =
  let isReveal component = case component of
        CostComponent.RevealCardsFromHand _ -> True
        _ -> False
   in Foldable.any isReveal . Cost.Type.components

-- Does this cost COLLECT EVIDENCE? revealsAsCost's shape exactly: CR 601.2h's
-- payment binds Binding.collectedEvidence (Parun.Engine.Cost.payComponent's
-- CollectEvidence arm), which is CR 701.59c's linkage -- "if evidence was
-- collected" is printed only on a card whose own cost collects it. Read by
-- AbilitySlotLintSpec's triggered-ability sweep, CR 400.7d carrying the record
-- onto the permanent the spell becomes; the spell lint below reads
-- Cost.announcedRecords.
collectsEvidenceAsCost :: Cost.Type.Cost Keyword.Keyword -> Bool
collectsEvidenceAsCost =
  let isCollect component = case component of
        CostComponent.CollectEvidence {} -> True
        CostComponent.CollectEvidenceOfTargets -> True
        _ -> False
   in Foldable.any isCollect . Cost.Type.components

-- Does this cost WATERBEND? collectsEvidenceAsCost's shape exactly: CR 601.2h's
-- payment binds Binding.waterbendCost (Parun.Engine.Cost.payComponent's
-- Waterbend arm), which is what "if this spell's additional cost was paid"
-- reads -- printed only on a card whose own cost waterbends, its amount
-- announced or not.
waterbendsAsCost :: Cost.Type.Cost Keyword.Keyword -> Bool
waterbendsAsCost =
  let isWaterbend component = case component of
        CostComponent.Waterbend _ -> True
        _ -> False
   in Foldable.any isWaterbend . Cost.Type.components

-- Does this cost sacrifice a permanent the payer CHOOSES? revealsAsCost's shape
-- exactly: CR 601.2h's payment binds Binding.sacrificedPermanent
-- (Parun.Engine.Cost.payComponent's Sacrifice arm), and each payer folds it on --
-- Parun.Engine.Activate for Jarad, Golgari Lich Lord's activation cost,
-- Parun.Engine.Cast for Fling's additional cost, and payGateBound's fold for a
-- cost paid at resolution -- so an object whose cost has such a component may
-- read the slot and one whose cost has not may not. Asked of both
-- halves of the lint, here for a spell and in AbilitySlotLintSpec for an
-- activation.
--
-- CostComponent.SacrificeThis is deliberately not counted: it sacrifices the
-- source, which CR 113.7's `triggerSource` already names and
-- Projection.viewWithLastKnown already answers off its last known information.
--
-- A CostComponent.TapForTotalPower whose act sacrifices is counted: its payment
-- goes through the Sacrifice arm (Phyrexian Dreadnought).
sacrificesAsCost :: Cost.Type.Cost Keyword.Keyword -> Bool
sacrificesAsCost =
  let isSacrifice component = case component of
        CostComponent.Sacrifice {} -> True
        CostComponent.TapForTotalPower payload -> TapForTotalPower.act payload == TotalPowerAct.Sacrifice
        _ -> False
   in Foldable.any isSacrifice . Cost.Type.components

-- The slots this cost's taps or untaps of permanents the payer CHOOSES bind:
-- CR 601.2h's payment binds Binding.tappedPermanent, or
-- Binding.untappedPermanent for an untap (Cost.payComponent's TapPermanents arm,
-- folded on by Activate and Cast), so Unerring Sling's "the tapped creature's power" and
-- Benthic Explorers' "that land" are ordinary slot reads.
--
-- CostComponent.TapThis is deliberately not counted: CR 107.5 taps the SOURCE,
-- which CR 113.7's `triggerSource` already names.
--
-- CostComponent.TapForTotalPower is counted by tapsForTotalPowerAsCost
-- (AbilitySlotLintSpec) instead, under a slot of its own, or by sacrificesAsCost
-- above where its act sacrifices.
--
-- Asked of both halves of the lint: Swallow Whole's "the creature tapped to pay
-- this spell's additional cost" is the cast side's.
turnedAsCost :: Cost.Type.Cost Keyword.Keyword -> Set.Set SlotName.SlotName
turnedAsCost cost =
  Set.fromList
    ( do
        CostComponent.TapPermanents turned <- Cost.Type.components cost
        pure (Binding.tapStatePermanent (TapPermanents.becoming turned))
    )

-- Does this cost DISCARD a card? sacrificesAsCost's shape, for
-- Binding.discardedCard (Parun.Engine.Cost.payComponent's DiscardThis and
-- DiscardCards arms), folded on by Parun.Engine.Activate and Parun.Engine.Cast:
-- Calim, Djinn Emperor's "return Calim from your graveyard", Necromancer's
-- Stockpile's "the discarded card", and Grab the Prize's additional cost. Asked
-- of both halves of the lint.
discardsAsCost :: Cost.Type.Cost Keyword.Keyword -> Bool
discardsAsCost =
  let isDiscard component = case component of
        CostComponent.DiscardThis {} -> True
        CostComponent.DiscardCards {} -> True
        _ -> False
   in Foldable.any isDiscard . Cost.Type.components

-- Does this cost remove counters from permanents the payer CHOOSES?
-- sacrificesAsCost's shape: CR 601.2h's payment binds how many under
-- Binding.removedCounters (Parun.Engine.Cost.payComponent's
-- RemoveCounters arm, folded on by Parun.Engine.Activate), so Ooze Flux's
-- "the number of +1\/+1 counters removed this way" is an ordinary slot read.
-- Asked by AbilitySlotLintSpec for an activation; no printing puts this
-- component on a spell's cost.
removesCountersAsCost :: Cost.Type.Cost Keyword.Keyword -> Bool
removesCountersAsCost =
  let isRemoval component = case component of
        CostComponent.RemoveCounters {} -> True
        _ -> False
   in Foldable.any isRemoval . Cost.Type.components

-- The costs a SPELL can be announced against: the printed one -- mana cost plus
-- CR 118.8's additional costs -- and each alternative cost the card offers, which
-- is the candidate list Parun.Engine.Cost.costsFor builds. Any one of them
-- declaring X is enough for casting to bind Binding.variableX, so the lint asks
-- `any`.
--
-- The alternatives are taken UNWRAPPED, unlike costsFor's `withAdditional`: the
-- printed cost in the head of this list already carries the additional costs, so
-- wrapping them again would change no `any`.
--
-- CR 700.2h's per-mode costs are here too: they are additional costs of the same
-- CR 601.2f total, and one declaring X would bind Binding.variableX as any other
-- does. No printing puts an X in one.
spellCostsOf :: Face.Face Card.Type.Card -> [Cost.Type.Cost Keyword.Keyword]
spellCostsOf face =
  (Cost.Type.MkCost (Face.manaCost face) (CastingCosts.additionalCosts (Face.castingCosts face)) : fmap AlternativeCost.cost (CastingCosts.alternativeCosts (Face.castingCosts face)))
    -- A keyword's alternative cost is the spell's too (CR 601.2b): Lantern
    -- Flare's cleave {X}{R}{W} declares the X its cleaved clause reads.
    <> fmap snd (KeywordEngine.plainAlternativeCosts (Face.keywordSet face))
    -- A stated foretell cost too (CR 702.143a), cast from exile rather than
    -- hand, so not plainAlternativeCosts': Starnheim Unleashed's {X}{X}{W}.
    <> do
      Keyword.Foretell (KeywordCost.Stated cost) <- Set.toList (Face.keywordSet face)
      pure cost
    -- A madness cost too (CR 702.35b), cast from exile: From Under the
    -- Floorboards' {X}{B}{B}.
    <> Maybe.mapMaybe (KeywordEngine.keywordCostFor (Face.manaCost face)) (KeywordEngine.madnessCosts (Face.keywordSet face))
    -- The gated alternative costs too, offered outside plainAlternativeCosts:
    -- freerunning (CR 702.173a), Monastery Raid's {X}{R}, and its siblings
    -- surge (CR 702.117a), spectacle (CR 702.137a) and prowl (CR 702.76a).
    <> KeywordEngine.freerunningCosts (Face.keywordSet face)
    <> KeywordEngine.surgeCosts (Face.keywordSet face)
    <> KeywordEngine.spectacleCosts (Face.keywordSet face)
    <> KeywordEngine.prowlCosts (Face.keywordSet face)
    -- A warp cost (CR 702.185a) and a harmonize cost (CR 702.180a), each
    -- offered outside plainAlternativeCosts: Broodguard Elite's {X}{G} and
    -- Nature's Rhythm's {X}{G}{G}{G}{G}.
    <> KeywordEngine.warpCosts (Face.keywordSet face)
    <> KeywordEngine.harmonizeCosts (Face.keywordSet face)
    -- An optional additional cost too (CR 107.3a, 601.2b): Thieving
    -- Skydiver's kicker {X} declares the X its enters trigger reads.
    <> Maybe.mapMaybe (fmap OptionalCost.cost . KeywordEngine.optionalCost) (Set.toList (Face.keywordSet face))
    <> fmap OptionalCost.cost (CastingCosts.optionalCosts (Face.castingCosts face))
    <> Map.elems (Face.modeCosts face)
    -- CR 118.8's choice costs, each option on its own: they are additional costs
    -- of the same CR 601.2f total, so an X in one binds Binding.variableX as
    -- any other does (Waterbender's Restoration's "waterbend {X}").
    <> Foldable.concatMap (NonEmpty.toList . CostChoice.unwrap) (CastingCosts.additionalCostChoices (Face.castingCosts face))

-- The morph and disguise costs CR 702.37e and CR 702.168d turn the permanent face
-- up for, whose X CR 702.37f and CR 702.168e hand to the permanent's
-- turned-face-up ability.
turnUpCostsOf :: Face.Face Card.Type.Card -> [Cost.Type.Cost Keyword.Keyword]
turnUpCostsOf face =
  KeywordEngine.morphCosts (Face.keywordSet face) <> KeywordEngine.disguiseCosts (Face.keywordSet face)

-- A turned-face-up triggered ability, the one CR 702.37f and CR 702.168e give
-- the X chosen for the cost.
turnedUpTriggers :: Face.Face Card.Type.Card -> [TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
turnedUpTriggers = filter ((== TriggerCondition.TurnedFaceUp TurnedFaceUpTrigger.defaultValue) . TriggeredAbility.condition) . Face.triggeredAbilities

-- Every CR 118.12 cost this payload offers at resolution, over every mode and
-- every clause, and every CR 608.2f loop's per-member offer. A READER of X
-- rather than a declarer: Clash of Wills' "unless its controller pays {X}" and
-- Killing Wave's "unless they pay X life" spend the value their own {X}
-- announced (CR 107.3a), which is what Parun.Engine.Resolve.Common.announcedXOn
-- substitutes in -- unless the gate names its X itself (PayGate.x, CR 107.3f),
-- which `announcedGateCostsOf` leaves out.
payGateCostsOf :: Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [Cost.Type.Cost Keyword.Keyword]
payGateCostsOf = Foldable.concatMap gateCosts . payGatesOf

-- The CR 118.12 costs whose {X} reads the announcement (CR 107.3a): every gate
-- but one naming its own X (PayGate.x).
announcedGateCostsOf :: Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [Cost.Type.Cost Keyword.Keyword]
announcedGateCostsOf = Foldable.concatMap gateCosts . filter (Maybe.isNothing . PayGate.x) . payGatesOf

gateCosts :: PayGate.PayGate -> [Cost.Type.Cost Keyword.Keyword]
gateCosts = NonEmpty.toList . CostChoice.unwrap . PayGate.cost

-- Every CR 118.12 gate this payload offers, over every mode and clause and every
-- CR 608.2f loop's per-member offer.
payGatesOf :: Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [PayGate.PayGate]
payGatesOf modal =
  let loopGates effect = case effect of
        Effect.ForEach loop -> Maybe.maybeToList (ForEach.payGate loop) <> Foldable.concatMap loopGates (Children.loopBodies loop)
        Effect.Repeat loop -> Maybe.maybeToList (Repeat.payGate loop) <> Foldable.concatMap loopGates (Repeat.body loop <> Repeat.ifDone loop <> Repeat.ifAgain loop)
        Effect.ForEachNumber loop -> Maybe.maybeToList (ForEachNumber.payGate loop) <> Foldable.concatMap loopGates (ForEachNumber.body loop)
        _ -> []
   in Foldable.concatMap (Maybe.mapMaybe Clause.payGate . Foldable.toList . Mode.clauses) (Modal.modes modal)
        <> Foldable.concatMap loopGates (Modal.allEffects modal)

-- The reserved slot a CR 118.12 cost this payload offers binds onto the
-- resolving object as it is paid (Parun.Engine.Resolve.Common.foldPaid), so
-- Feed the Pack's "the sacrificed creature's toughness" is an ordinary slot
-- read. Every carrier's lint grants it: spells, activations and triggers all
-- resolve through that fold. So is the slot a chosen X is named under
-- (Parun.Engine.Resolve.Common.chooseGateX), Halo Forager's reflexive "mana
-- value X".
payGateBound :: Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set SlotName.SlotName
payGateBound modal =
  Set.fromList
    ( ( do
          Monad.guard (Foldable.any sacrificesAsCost (payGateCostsOf modal))
          [Binding.sacrificedPermanent]
      )
        <> (Monad.guard (Foldable.any exilesCardAsCost (payGateCostsOf modal)) *> [Binding.exiledCard])
        <> (Monad.guard (Foldable.any exilesTotallingAsCost (payGateCostsOf modal)) *> [Binding.totalledExiles])
        <> ( do
               gate <- payGatesOf modal
               Just (GateX.Chosen slot _) <- [PayGate.x gate]
               [slot]
           )
    )

-- Does this cost EXILE a card it names? sacrificesAsCost's shape, for
-- Binding.exiledCard (Parun.Engine.Cost.payComponent's MoveThisFrom,
-- MoveCardsFromGraveyard, MoveCardsFromHand, MoveTopOfLibrary and
-- ExilePermanents arms, folded on by Activate, Cast and
-- Resolve.Common.foldPaid), so CR 702.167a's "Return this card to the
-- battlefield", Lamplight Phoenix's, Primordial Mist's "that card" and Corpse
-- Explosion's "the exiled card's power" are ordinary slot reads. Asked of both
-- halves of the lint.
exilesCardAsCost :: Cost.Type.Cost Keyword.Keyword -> Bool
exilesCardAsCost =
  let isExile component = case component of
        CostComponent.MoveThisFrom move -> MoveThisFrom.destination move == CostDestination.Exile
        CostComponent.MoveCardsFromGraveyard exile -> MoveCardsFromGraveyard.destination exile == CostDestination.Exile
        CostComponent.MoveCardsFromHand exile -> MoveCardsFromHand.destination exile == CostDestination.Exile
        CostComponent.MoveTopOfLibrary move -> MoveTopOfLibrary.destination move == Zone.Exile
        CostComponent.ExilePermanents {} -> True
        _ -> False
   in Foldable.any isExile . Cost.Type.components

-- Does this cost EXILE permanents the payer CHOOSES? sacrificesAsCost's shape:
-- CR 601.2h's payment binds Binding.exiledPermanent (Cost.payComponent's
-- ExilePermanents arm, folded on by Activate and Cast), so Food Chain's "the
-- exiled creature's mana value" and Soul Exchange's "if the exiled creature was
-- a Thrull" are ordinary slot reads. Asked of both halves of the lint.
exilesPermanentsAsCost :: Cost.Type.Cost Keyword.Keyword -> Bool
exilesPermanentsAsCost =
  let isExile component = case component of
        CostComponent.ExilePermanents {} -> True
        _ -> False
   in Foldable.any isExile . Cost.Type.components

-- Does this cost exile cards to reach a THRESHOLD? exilesPermanentsAsCost's
-- shape: CR 601.2h's payment binds Binding.totalledExiles (Cost.payComponent's
-- ExileCardsTotalling arm), so Baron Helmut Zemo's "copy those exiled cards" and
-- Winter, Cynical Opportunist's "a permanent card from among them" are ordinary
-- slot reads. Asked of an activation's cost and of a CR 118.12 one.
exilesTotallingAsCost :: Cost.Type.Cost Keyword.Keyword -> Bool
exilesTotallingAsCost =
  let isExile component = case component of
        CostComponent.ExileCardsTotalling {} -> True
        _ -> False
   in Foldable.any isExile . Cost.Type.components

-- Every effect a card AUTHORS: the ones its carriers hold, plus everything
-- nested inside one of those effects' own payloads, transitively. The nested
-- half is what makes this a CLOSURE rather than the flat concatenation the
-- carriers give -- CR 615.5's rider on a spell's prevention (Inkshield's Create)
-- is an effect the card wrote, and every lint downstream asks whether the CARD
-- authored an effect of some shape rather than which field it sat in.
--
-- Not the effects a token or emblem this card MINTS prints: those belong to
-- another object, and the sweeps that want them take `withMinted card`
-- and ask this question of each face separately.
cardResolutionEffects :: Face.Face Card.Type.Card -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
cardResolutionEffects = Foldable.concatMap effectWithNested . cardCarrierEffects

-- One effect and everything nested inside it, transitively. Terminates on card
-- data of any shape: Parun.Types.Effect nests structurally and a JSON document is
-- finite, so the depth is whatever the card printed.
effectWithNested :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
effectWithNested effect = effect : Foldable.concatMap effectWithNested (effectNestedEffects effect)

-- The effects one effect carries in its own payload: Parun.Engine.Children's
-- onEffect, an installed replacement's printed effects, and a carried delayed
-- trigger's.
--
-- A Create's token and a CreateEmblem's emblem are NOT nested effects, though
-- each embeds a whole Card: those effects are the MINTED object's, not this
-- card's, and folding them in would attribute a token's slot binding to the card
-- that created it. mintedFaces is the traversal for that axis.
effectNestedEffects :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
effectNestedEffects =
  Children.listEffectChildren
    Children.effectLeaves
      { Children.onEffect = \effect -> Const.Const [effect],
        Children.onReplacement = Const.Const . replacementPrintedEffects,
        Children.onAbility = Const.Const . foldMap (Modal.allEffects . TriggeredAbility.modal) . carriedTrigger
      }

-- The carriers themselves, before the nesting closure above: the printed ones
-- and the quoted abilities a face grants.
cardCarrierEffects :: Face.Face Card.Type.Card -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
cardCarrierEffects card =
  let printed = printedCarrierEffects card
      -- One walk for both kinds: nearly every lint reaches this function, and
      -- the grant walk is most of what it costs.
      granted = Foldable.concatMap modificationAbilities (modificationsBeside printed card)
   in printed
        -- CR 613.1f's quoted abilities, the seventh and eighth carriers: the text is
        -- printed on THIS card even though the ability ends up on another object, so
        -- every lint below has to read it here or nowhere.
        <> Foldable.concatMap (Modal.allEffects . ActivatedAbility.modal) (activatedOf granted)
        <> Foldable.concatMap (Modal.allEffects . TriggeredAbility.modal) (triggeredOf granted)

-- CR 603.7a: every delayed ability a face declares -- by name
-- (Face.delayedAbilities) or carried by an arm (ArmDelayedTrigger.ability), the
-- second carrier, which a quoted ability's arm uses. The carried half is read off
-- cardAuthoredEffects, whose nesting closure reaches an arm inside another
-- carried ability too.
delayedDeclarations :: Face.Face Card.Type.Card -> [TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
delayedDeclarations card = Map.elems (Face.delayedAbilities card) <> carriedDelayedAbilities card

-- delayedDeclarations' carried half.
carriedDelayedAbilities :: Face.Face Card.Type.Card -> [TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
carriedDelayedAbilities card = do
  Effect.ArmDelayedTrigger arm <- cardAuthoredEffects card
  Just ability <- [Game.carriedDelayedAbility arm]
  pure ability

-- The limbs of cardCarrierEffects that do NOT go through a grant, one face
-- visitor per carrier. Split out so grantedModifications below can walk them
-- without closing a loop with the two limbs above, which are defined in terms
-- of it. A Face field of a type no visitor here overrides is not reached.
printedCarrierEffects :: Face.Face Card.Type.Card -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
printedCarrierEffects =
  Children.listFaceChildren
    Children.faceLeaves
      { Children.faceModal = Const.Const . Modal.allEffects,
        Children.faceActivated = Children.activatedAbilityChildren carrierEffects,
        Children.faceReplacement = Children.printedReplacementChildren carrierEffects,
        Children.faceTriggered = Children.triggeredAbilityChildren carrierEffects,
        Children.faceRoom = Const.Const . Modal.allEffects . DungeonRoom.ability
      }

-- printedCarrierEffects' visitor for an ability record: its modes' effects,
-- and a printed replacement's (CR 614.1c, 615.5).
carrierEffects :: Children.AbilityChildren Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) (Const.Const [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)])
carrierEffects =
  Children.abilityLeaves
    { Children.abilityModal = Const.Const . Modal.allEffects,
      Children.abilityReplacement = Const.Const . replacementPrintedEffects
    }

-- CR 103.5b and CR 103.6: the actions a face grants before the game, one effect
-- list per action: every faceHandAction child, the two fields
-- Parun.Engine.Mulligan passes to handWindow and the vanguard's
-- Face.gameStartActions, which Parun.Engine.Setup.takeGameStartActions performs.
-- And CR 307.5's sorcery-timed special action (Talon Gates), the same shape: a
-- bare effect list performed on its own, with nothing announced.
--
-- A list of ACTIONS rather than one flat list, because each action is performed
-- on its own (Parun.Engine.Mulligan.handWindow performs one and asks again), so a
-- slot one action defines is not there for another to read.
--
-- Deliberately NOT a limb of cardCarrierEffects: these run from a HAND, before
-- the game begins, and each runs on its own -- so folding them into one flat
-- list would hand a dozen lints a slot-sharing claim that is false of them. The
-- sweep below and ownBoundSlots are the two readers, and both want the split.
handActions :: Face.Face Card.Type.Card -> [[Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]]
handActions =
  Children.listFaceChildren
    Children.faceLeaves
      { Children.faceHandAction = \action -> Const.Const [HandAction.effects action],
        Children.faceSpecialAction = \action ->
          Const.Const
            ( do
                SpecialAction.PerformAsASorcery effects <- [action]
                pure (Foldable.toList effects)
            )
      }

-- Every effect a card AUTHORS, its pregame actions included: what
-- cardResolutionEffects reaches, plus the hand actions it deliberately leaves
-- out, each closed over its own nesting.
--
-- The view the CR 603.7 delayed-ability lints take, and Chancellor of the Forge
-- is why: it arms its delayed ability from a CR 103.6 opening-hand action, so the
-- narrower view saw a declared entry that nothing appeared to arm. Flattening the
-- actions is sound HERE and not for ownBoundSlots -- these lints ask which names
-- and slots a card MENTIONS, never which of them share a scope.
cardAuthoredEffects :: Face.Face Card.Type.Card -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
cardAuthoredEffects card =
  cardResolutionEffects card <> Foldable.concatMap effectWithNested (Foldable.concat (handActions card))

-- Both slots of a face's characteristic-defining P/T, one quantity per box --
-- Sutured Ghoul's two totals, or on CR 709.4c's combined view of a split card one
-- half's ability per box (Parun.Engine.Card.definedBox). Both even where they
-- agree: the lints below compare a count of what a card mentions against a count
-- of the atoms in its encoded JSON, and Parun.Codec.Face writes each slot.
characteristicQuantities :: Face.Face Card.Type.Card -> [Quantity.Type.Quantity]
characteristicQuantities card = case Face.characteristicPT card of
  Nothing -> []
  Just cda -> [CharacteristicPT.power cda, CharacteristicPT.toughness cda]

-- Every Count reachable from a card: a printed or characteristic-defining P/T,
-- CR 107.3's ceiling on X, and every ability, cost and rule row's, through
-- abilityCounts and ruleCounts; a minted token or emblem's through effectCounts.
cardCounts :: Face.Face Card.Type.Card -> [Count.Type.Count Quantity.Type.Quantity]
cardCounts =
  Children.listFaceChildren
    Children.faceLeaves
      { Children.facePower = \(Power.MkPower quantity) -> Const.Const (quantityCounts quantity),
        Children.faceToughness = \(Toughness.MkToughness quantity) -> Const.Const (quantityCounts quantity),
        Children.faceCharacteristicPT = Children.characteristicPTChildren (Const.Const . quantityCounts),
        Children.faceStatic = Children.staticAbilityChildren abilityCounts,
        Children.faceModal = Const.Const . modalCounts,
        Children.faceActivated = Children.activatedAbilityChildren abilityCounts,
        Children.faceReplacement = Children.printedReplacementChildren abilityCounts,
        Children.faceTriggered = Children.triggeredAbilityChildren abilityCounts,
        Children.faceRoom = Const.Const . modalCounts . DungeonRoom.ability,
        Children.faceCastingPermission = Const.Const . Foldable.concatMap conditionCounts . castingPermissionConditions,
        Children.faceCastingRestriction = Const.Const . Foldable.concatMap conditionCounts . castingRestrictionConditions,
        Children.faceCounterability = Const.Const . Foldable.concatMap conditionCounts . counterabilityConditions,
        Children.faceQuantity = Const.Const . quantityCounts,
        Children.faceAlternativeCost = Children.alternativeCostChildren abilityCounts,
        Children.faceCostReduction = Children.costReductionChildren abilityCounts,
        Children.facePlayerStatic = Children.playerStaticAbilityChildren abilityCounts,
        Children.faceBlockRequirement = Children.blockRequirementChildren ruleCounts,
        Children.faceBlockPermission = Children.blockPermissionChildren ruleCounts,
        Children.faceAttackRequirement = Children.attackRequirementChildren ruleCounts,
        Children.faceCombatRestriction = Children.combatRestrictionChildren ruleCounts,
        Children.faceObjectRestriction = Children.objectRestrictionChildren ruleCounts,
        Children.faceUntapRestriction = Children.untapRestrictionChildren ruleCounts,
        Children.faceKeywordCostRestriction = Children.keywordCostRestrictionChildren ruleCounts,
        Children.faceTargetRestriction = Children.targetRestrictionChildren ruleCounts,
        Children.faceRulePermission = Children.rulePermissionChildren ruleCounts,
        Children.faceAttachRestriction = Children.attachRestrictionChildren ruleCounts,
        Children.faceEntryRestriction = Children.entryRestrictionChildren ruleCounts,
        Children.faceCounterRestriction = Children.counterRestrictionChildren ruleCounts,
        Children.faceActivationProhibition = Children.activationProhibitionChildren ruleCounts,
        Children.faceAttackCost = Children.attackCostChildren ruleCounts,
        Children.faceBlockCost = Children.blockCostChildren ruleCounts,
        Children.faceCounterLimit = Children.counterLimitChildren ruleCounts,
        Children.faceHandAction = Const.Const . Foldable.concatMap effectCounts . HandAction.effects,
        Children.faceSpecialAction = Children.specialActionChildren (Const.Const . effectCounts)
      }

-- The Count sweep's visitor for a CR 613.11 rule row: its gate (CR 604.2,
-- 611.3a) and its counted amounts (CR 508.1h, 509.1d).
ruleCounts :: Children.RuleChildren (Const.Const [Count.Type.Count Quantity.Type.Quantity])
ruleCounts =
  Children.ruleLeaves
    { Children.ruleCondition = Const.Const . conditionCounts,
      Children.ruleQuantity = Const.Const . quantityCounts
    }

-- Every Count reachable from a granted bundle of rule rows (modificationCounts).
ruleAbilitiesCounts :: RuleAbilities.RuleAbilities -> [Count.Type.Count Quantity.Type.Quantity]
ruleAbilitiesCounts = Const.getConst . Children.ruleAbilitiesChildren ruleCounts

-- The shared shape of the D4 dataflow lint, over EVERY carrier a card can hang
-- modes off: its spell, and its activated, triggered and delayed abilities. The
-- claim is an EQUALITY -- what ONE MODE reads, less what that mode mints and less
-- what the carrier binds on its own, is exactly what that mode DECLARES. So a
-- read nothing binds is rejected (an effect naming CR 400.7e's `became` under a
-- condition that never binds it would silently no-op), and so is a declared
-- target slot no effect reads (a card announcing a target it ignores), unless
-- it only gates the announcement (modeOffends below).
--
-- `abilityBound` is the only part that differs between the carriers: the slots
-- that carrier binds whichever mode is chosen. It is subtracted from the READ
-- side rather than added to the declared one, and that is forced rather than
-- chosen -- the "no reserved binding slot is ever a declared target slot" sweep
-- below forbids a card DECLARING any of these names, so adding them to the
-- declared side would make the two rules mutually unsatisfiable (#1043).
--
-- PER MODE, never through Modal.allEffects and Modal.allTargetSlots. Those are
-- unions across every mode, and comparing one union against the other lets a
-- mode read a slot only ANOTHER mode declares -- unbound at runtime, because
-- Parun.Engine.Activate.activateAbility and Parun.Engine.Engine's trigger placement
-- both stamp Modal.modesTargetSlots, the CHOSEN modes' slots alone. CR 700.2c is
-- the rule: "If a spell or ability targets one or more targets only if a
-- particular mode is chosen for it, its controller will need to choose those
-- targets only if they chose that mode" (#570).
--
-- Resolve.definedSlots is per mode for the mirror reason: under a ChooseExactly
-- 1 selection mode B is never resolved alongside mode A, so a token mode A mints
-- is not there for mode B to read.
modalSlotsOffend :: (Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set SlotName.SlotName) -> Set.Set SlotName.SlotName -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
modalSlotsOffend armed abilityBound modal =
  let -- What a mode reads, less what it defines and what the ability binds.
      unboundReads mode =
        let effects = Foldable.toList (Mode.allEffects mode)
            -- A slot DEFINED in this mode (a Create's minted token, or a
            -- PlaySubgame's bound subgame outcome) and then read by a later
            -- effect is legitimate dataflow, not an undeclared target.
            -- Plus what this mode's own CR 118.12 gate binds: the players its
            -- answer selected, which is how "each opponent ... unless THEY ..."
            -- says "they" (Binding.gatePlayers).
            -- Plus what this mode's own CR 603.5 "may" binds: the players who
            -- took it, which is how "each player may search THEIR library" says
            -- "they" (Binding.mayPlayers).
            -- Plus what this mode's own CR 608.2d either-or binds: the seats
            -- whose announced branch is being performed, which is how "that
            -- player sacrifices a creature of their choice" says "that player"
            -- (Binding.facingPlayers).
            defined = Set.unions [Resolve.definedSlots effects, Resolve.gateDefinedSlots mode, Resolve.mayDefinedSlots mode, Resolve.orElseDefinedSlots mode]
            -- The whole MODE's reads, not just its effect list's: CR 118.12a's
            -- "unless [a player] pays" names its payer by slot too. Plus what a
            -- delayed ability the mode arms reads of the objects it refers to
            -- (armedReads).
            wanted = Set.union (Map.keysSet (Resolve.modeSlots (withoutExclusions mode))) (armed mode)
         in Set.difference (Set.difference wanted defined) abilityBound
      -- CR 601.2c: the chosen modes' targets are one announcement, so a target
      -- slot's filter may exclude a SIBLING mode's declared slot, unbound where
      -- that mode is not chosen: Shadrix Silverquill's "each mode must target a
      -- different player". Only as a top-level Not (IsBound _) conjunct, the
      -- one form Target.exclusions reads; any other read of a sibling's slot,
      -- an effect's included, still dangles. Parun.AbilitySlotLintSpec's
      -- "the lint itself catches a mode reading a sibling mode's slot outside
      -- an exclusion" proves it. Its "no spell or activated ability reads a
      -- sibling mode's target slot" confines the exemption to triggers.
      withoutExclusions mode =
        let siblings = Set.difference declared (Map.keysSet (Mode.targetSlots mode))
            excludes f = case f of
              Filter.Type.Not (Filter.Type.IsBound name) -> Set.member name siblings
              _ -> False
            strip f = case f of
              Filter.Type.And fs -> Just (Filter.Type.And (filter (not . excludes) fs))
              _ | excludes f -> Nothing
              _ -> Just f
         in mode {Mode.targetSlots = fmap (\slot -> slot {TargetSlot.filter = TargetSlot.filter slot >>= strip}) (Mode.targetSlots mode)}
      -- CR 608.2c: the shared clauses read every mode's slots, so a mode's slot
      -- they read is read, and they may read no other.
      sharedReads = unboundReads (Modal.sharedMode modal)
      declared = foldMap (Map.keysSet . Mode.targetSlots) (Modal.modes modal)
      -- A slot carrying an asCast restriction is read by its own announcement
      -- (CR 601.2c / 602.2b), so no effect need read it: Keeper of the Beasts'
      -- "choose target opponent who controls more creatures than you" exists
      -- only to gate the activation. So is one its chooser announces judged
      -- from that chooser (CR 115.1 / 603.3d): Oath of Lieges' "that player
      -- chooses target player who controls more lands than they do" only gates
      -- the trigger. The shape cannot tell such a gate from a read dropped off
      -- Oath of Mages, whose slot is the same; Mages' scenarios are that fence.
      modeOffends mode =
        let own = Map.keysSet (Mode.targetSlots mode)
            gates slot =
              Maybe.isJust (TargetSlot.asCast slot) || case (TargetSlot.filter slot, fmap SlotChooser.player (TargetSlot.chooser slot)) of
                (Just (Filter.Type.FromPerspective (FilterPerspective.OfBound judge) _), Just (PlayerRef.InSlot chooser)) -> judge == chooser
                _ -> False
            gated = Map.keysSet (Map.filter gates (Mode.targetSlots mode))
            read_ = Set.union (unboundReads mode) (Set.intersection sharedReads own)
         in not (Set.isSubsetOf read_ own) || not (Set.isSubsetOf (Set.difference own gated) read_)
   in Foldable.any modeOffends (Modal.modes modal) || not (Set.isSubsetOf sharedReads declared)

-- The slots a delayed ability this mode arms reads of the objects the arming
-- mode refers to (CR 603.7c), which the mode must declare or define: the ones
-- its condition names outright (Fatal Fissure's, whose spell does nothing else
-- to its target) and the ones its Filters read (Hunter's Insight's "that
-- creature") and its instructions read (Rescue from the Underworld's "that
-- card") -- those less what the delayed ability binds for itself: its
-- trigger event's slots, from every branch of an AnyOf (Touch of Moonglove's
-- "a creature ... dies", Repeated Reverberation's "that spell"), the target
-- slots it declares (Speed, Young Avenger's reflexive "target") with
-- their per-player slots (Lich's Relic's), and the slots its effects define
-- (Isareth the Awakener's "returned").
armedReads :: Face.Face Card.Type.Card -> Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set SlotName.SlotName
armedReads card mode =
  Set.unions
    ( do
        Effect.ArmDelayedTrigger arm <- Foldable.toList (Mode.allEffects mode)
        Just delayed <- [Map.lookup (ArmDelayedTrigger.name arm) (Face.delayedAbilities card)]
        let condition = TriggeredAbility.condition delayed
            modal = TriggeredAbility.modal delayed
            declared = Modal.allTargetSlots modal
            own = Set.unions [Event.eventBindingSlots condition, Event.eventBindingSlotsSometimes condition, Event.stateBindingSlots condition, Map.keysSet declared, foldMap selfBoundSlots declared, Resolve.definedSlots (Foldable.toList (Modal.allEffects modal))]
            effectReads = foldMap (Map.keysSet . Resolve.modeSlots) (Modal.sharedMode modal Seq.<| Modal.modes modal)
        pure (Set.union (Set.fromList (triggerConditionSlots condition)) (Set.difference (Set.union effectReads (foldMap (BoundSlots.boundSlots . snd) (triggeredAbilityFilters delayed))) own))
    )

-- What performing a hand action binds, and the whole of it:
-- Parun.Engine.Resolve.Effect.performHandAction hands applyEffect an environment holding
-- CR 113.7's `self` and nothing else.
--
-- NOT the whole reserved set, and `you` is the difference that matters: casting
-- stamps CR 109.5's controller (Parun.Engine.Cast.castSpell) and performing a hand
-- action does not, so a hand action reading that name would read an empty binding
-- and silently no-op. Subtracting it here would hide exactly the defect this lint
-- is for.
handActionBound :: Set.Set SlotName.SlotName
handActionBound = Set.singleton Binding.triggerSource

-- modalSlotsOffend's claim, asked of a hand action. The declared side is EMPTY by
-- construction: CR 103.5b and CR 103.6 have the player PERFORM the action rather
-- than cast or activate anything, so there is no CR 601.2c announcement and
-- Parun.Types.Face gives the two windows a bare effect list with no target slots to
-- declare. The equality therefore degenerates to "what an action reads, less what
-- that action defines, less what the performer binds, is nothing".
--
-- Per ACTION for modalSlotsOffend's per-mode reason: two actions never run as one,
-- so a slot the first defines is not there for the second.
handActionSlotsOffend :: Face.Face Card.Type.Card -> Bool
handActionSlotsOffend card =
  let offends effects =
        let wanted = foldMap (Map.keysSet . Resolve.slotsOf) effects
            defined = Resolve.definedSlots effects
         in not (Set.null (Set.difference (Set.difference wanted defined) handActionBound))
   in Foldable.any offends (handActions card)

-- CR 113.6 / 613.1f: does a static ability on this face take abilities away
-- from cards in a hand? Its affected set must be able to reach a hand
-- (MatchingAnywhere or MatchingOffBattlefield, with no zone atom ruling a hand
-- out) and a modification must remove what a CR 103.5b or 103.6 action is:
-- every ability (LoseAllAbilities), or a land's rules text (CR 305.7, a
-- Gemstone Caverns). A hand action carries no name and is no keyword, so the
-- other removals cannot reach one.
stripsHandAbilities :: Face.Face Card.Type.Card -> Bool
stripsHandAbilities card =
  let removes m = case m of
        Modification.LoseAllAbilities _ -> True
        _ -> Projection.setsLandSubtype m
      reachesHand affected = case affected of
        Affected.MatchingAnywhere f -> not (excludesHand f)
        Affected.MatchingOffBattlefield f _ _ -> not (excludesHand f)
        _ -> False
      offends ability = reachesHand (StaticAbility.affected ability) && Foldable.any removes (StaticAbility.modifications ability)
   in Foldable.any offends (Face.staticAbilities card <> grantedStaticAbilities card)

-- Can this Filter provably match nothing in a hand? Only a zone atom answers
-- yes; every other atom is taken to reach one, the safe direction for
-- stripsHandAbilities.
excludesHand :: Filter.Type.Filter keyword -> Bool
excludesHand f = case f of
  Filter.Type.IsInZone zone -> zone /= Zone.Hand
  Filter.Type.Not (Filter.Type.IsInZone Zone.Hand) -> True
  Filter.Type.And fs -> Foldable.any excludesHand fs
  Filter.Type.Or fs -> Foldable.all excludesHand fs
  _ -> False

-- CR 601.2c with CR 601.2b: does this modal read the announced X through a
-- TARGET SLOT's count -- "each of X target creatures" (Rot-Curse Rakshasa),
-- "up to X target artifacts and/or enchantments" (Pest Infestation) -- or
-- through a slot's CR 202.3 computed BOUND, "mana value X or less" (Stir the
-- Grave) -- or through CR 601.2d's divided TOTAL (Rolling Thunder) -- or
-- through CR 700.2's mode count, "Choose X" (Doomsday Confluence)?
-- Four readers Resolve.hasRead cannot see, that one walking effects and these
-- sitting on the slot or the selection, so the two reads-equal-declares lints
-- below ask all five.
modalReadsAnnouncedX :: Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
modalReadsAnnouncedX modal =
  selectionReadsX (Modal.selection modal)
    || Foldable.any (\slot -> countReadsX (TargetSlot.count slot) || Foldable.any (Set.member Binding.variableX . QuantitySlot.slots) (TargetSlot.amount slot) || Foldable.any (Set.member Binding.variableX . QuantitySlot.slots) (TargetSlot.divided slot) || Foldable.any (Set.member Binding.variableX . QuantitySlot.slots) (Resolve.totalCapQuantities (TargetSlot.total slot))) (Modal.allTargetSlots modal)

-- CR 107.3m / 603.3d: does a "when this enters" trigger's target filter read X
-- through Operand.AmountInSlot? Parun.Engine.Engine.placeBorne's CR 700.2b mode
-- gate judges the trigger's own bindings, which lack the inherited X, so such a
-- filter admits nothing there; the slot's `amount` with Operand.EnclosingAmount
-- (Dune Drifter, Thieving Skydiver) is the spelling that reads it.
entersTargetFilterReadsX :: Face.Face Card.Type.Card -> Bool
entersTargetFilterReadsX face =
  Foldable.or
    ( do
        ability <- Face.triggeredAbilities face
        TriggerCondition.Enters (EntersTrigger.MkEntersTrigger ActingPermanent.Self _ _ _) <- [TriggeredAbility.condition ability]
        slot <- Map.elems (Modal.allTargetSlots (TriggeredAbility.modal ability))
        f <- Maybe.maybeToList (TargetSlot.filter slot)
        pure (Set.member Binding.variableX (BoundSlots.boundSlots f))
    )

-- CR 700.2: does this mode count read the announced X?
selectionReadsX :: ModeSelection.ModeSelection -> Bool
selectionReadsX selection = case selection of
  ModeSelection.ChooseExactly _ -> False
  ModeSelection.ChooseExactlyWithRepeats quantity -> Set.member Binding.variableX (QuantitySlot.slots quantity)
  ModeSelection.ChooseBetween _ -> False
  ModeSelection.ChooseBetweenWithRepeats _ -> False
  ModeSelection.ChooseInstead ci -> selectionReadsX (ChooseInstead.ordinary ci) || selectionReadsX (ChooseInstead.instead ci)
  ModeSelection.ChooseUpTo quantity -> Set.member Binding.variableX (QuantitySlot.slots quantity)
  ModeSelection.ChooseOptionally inner -> selectionReadsX inner
  ModeSelection.ChooseExactlyAtRandom _ -> False
  ModeSelection.ChoosePawprintsWithRepeats _ -> False

-- CR 601.2c with CR 601.2b: does this slot's COUNT read the announced X?
countReadsX :: SlotCount.SlotCount -> Bool
countReadsX count = case count of
  SlotCount.Printed _ -> False
  SlotCount.AnnouncedX -> True
  SlotCount.UpToAnnouncedX -> True
  -- A computed count reads X only where the number it counts by does -- Mogis's
  -- Marauder's devotion does not, and a count reading CR 107.3m's inherited X
  -- would.
  SlotCount.Computed howMany -> Foldable.any (Set.member Binding.variableX . QuantitySlot.slots) (HowMany.quantity howMany)

-- Every ReplacementEffect a card AUTHORS: the ones it PRINTS
-- (Face.replacementEffects, Eon Hub's) and the ones an effect of its own
-- installs (Effect.Replace, a floating one) -- and, through effectReplacements
-- below, everything a token or emblem those effects mint prints in turn. All of
-- them come out of card JSON, which is the whole of what the lint below is
-- about; a replacement the ENGINE bakes reaches GameState without passing
-- through a Card and is not swept here.
cardReplacementEffects :: Face.Face Card.Type.Card -> [ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
cardReplacementEffects card =
  fmap PrintedReplacement.effect (Face.replacementEffects card)
    <> Foldable.concatMap effectReplacements (cardResolutionEffects card)
    -- CR 614.1a's appended token on a printed row prints rows of its own, the
    -- same descent effectReplacements takes into a Create's token.
    <> Foldable.concatMap (overFaces cardReplacementEffects) (Foldable.concatMap (replacementMintedCards . PrintedReplacement.effect) (Face.replacementEffects card))

-- Every effect a replacement PRINTS, on the two axes that carry one: CR 615.5's
-- additional effect beside a prevention, and CR 614.1c's "as [this permanent]
-- enters, [do something]". Swept as one list wherever a card's effects are, since
-- what the lints downstream ask is whether a card authored the effect rather than
-- which field it sat in.
replacementPrintedEffects :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
replacementPrintedEffects =
  Const.getConst
    . Children.replacementEffectChildren
      Children.replacementLeaves
        { Children.replacementEffect = \effect -> Const.Const [effect],
          Children.replacementCopy = Const.Const . Foldable.toList . AsCopy.whenYouDo
        }

-- The effects a REWRITE runs, on the two axes that carry a program: CR 614.1c's
-- as-enters (Monstrous War-Leech's mill) and CR 614.1a's instead (Kill-Suit
-- Cultist's destruction). Kept apart from the riders below rather than folded
-- in, because CR 615.5's rider is a lint's subject in its own right
-- (riderWithoutPreventionOffends) and these are not one.
replacementRewriteEffects :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
replacementRewriteEffects replacement = case replacement of
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.RunEffects _ effects)) -> Foldable.toList effects
  -- CR 707.9g's linked trigger runs these when a copy is made, so a card
  -- authored them on this row.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.AsCopy asCopy)) -> Foldable.toList (AsCopy.whenYouDo asCopy)
  ReplacementEffect.EntryR (EntryR.MkEntryR matching (EntryRewrite.InOrder _ rewrites)) -> foldMap (replacementRewriteEffects . ReplacementEffect.EntryR . EntryR.MkEntryR matching) rewrites
  ReplacementEffect.EntryR {} -> []
  ReplacementEffect.DamageR (DamageR.MkDamageR _ (DamageRewrite.RunEffects effects ifCant) _ _ _) -> Foldable.toList (effects <> ifCant)
  ReplacementEffect.DamageR {} -> []
  ReplacementEffect.CounterR {} -> []
  -- CR 603.11's linked trigger runs these each time the redirect applies.
  -- and CR 614.6's riders as part of the modified event.
  ReplacementEffect.ZoneChangeR r -> Foldable.toList (ZoneChangeR.riders r)
  ReplacementEffect.DestructionR (DestructionR.MkDestructionR _ (DestructionRewrite.RunEffects effects)) -> Foldable.toList effects
  ReplacementEffect.DestructionR (DestructionR.MkDestructionR _ (DestructionRewrite.Regenerate rider)) -> Foldable.toList rider
  ReplacementEffect.DestructionR _ -> []
  ReplacementEffect.TokenR {} -> []
  -- The same linked trigger, on the copy a turning face up makes.
  ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR _ _ _ (TurnUpRewrite.AsCopy asCopy)) -> Foldable.toList (AsCopy.whenYouDo asCopy)
  ReplacementEffect.TurnUpR {} -> []
  ReplacementEffect.AttachR (AttachR.MkAttachR _ (AttachRewrite.AsCopy asCopy)) -> Foldable.toList (AsCopy.whenYouDo asCopy)
  ReplacementEffect.AttachR (AttachR.MkAttachR _ (AttachRewrite.ChooseQuality _)) -> []
  -- CR 701.27i's as-transforms effects (Sephiroth, One-Winged Angel's emblem).
  ReplacementEffect.TransformR (TransformR.MkTransformR _ (TransformRewrite.RunEffects effects)) -> Foldable.toList effects
  ReplacementEffect.TransformR (TransformR.MkTransformR _ (TransformRewrite.ChoosePlayer _)) -> []
  ReplacementEffect.SetInMotionR _ -> []
  -- CR 614.1a's instead-effects (Edge of Malacol).
  ReplacementEffect.UntapR (UntapR.MkUntapR _ _ (UntapRewrite.RunEffects effects)) -> Foldable.toList effects
  ReplacementEffect.UntapR _ -> []
  ReplacementEffect.LifeLossR {} -> []
  ReplacementEffect.LifeGainR {} -> []
  ReplacementEffect.CounterLossR {} -> []
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.RunEffects _ effects)) -> Foldable.toList effects
  ReplacementEffect.DrawR {} -> []
  ReplacementEffect.DrawCountR {} -> []
  ReplacementEffect.InstructionR {} -> []
  ReplacementEffect.DieRollR {} -> []
  ReplacementEffect.PerformerR {} -> []
  ReplacementEffect.ManaR {} -> []
  -- CR 614.1a's instead for a loss of the game (Lich's Mirror's reset).
  ReplacementEffect.GameLossR (GameLossR.MkGameLossR _ effects) -> Foldable.toList effects
  ReplacementEffect.CounteringR (CounteringR.MkCounteringR _ effects) -> Foldable.toList effects
  ReplacementEffect.PlaneswalkR r -> (case PlaneswalkR.rewrite r of PlaneswalkRewrite.ArrangeTopTwo -> []; PlaneswalkRewrite.RunEffects effects -> Foldable.toList effects)
  ReplacementEffect.PhaseR (PhaseR.MkPhaseR _ PhaseRewrite.Skip) -> []
  ReplacementEffect.PhaseR (PhaseR.MkPhaseR _ (PhaseRewrite.MaySkipFor effects)) -> Foldable.toList effects

-- CR 615.5: the additional effect a replacement PRINTS -- DamageR's riders, and
-- nothing else, since no other arm has a field to carry one. The card-authored
-- twin of the three prevention opcodes' `riders`.
--
-- Both halves reach cardResolutionEffects: this one as a carrier of its own, and
-- the rider a SPELL authors on Effect.PreventAllDamage, Effect.PreventNextDamage
-- or Effect.NextDamageInstance through effectNestedEffects, which is what
-- lets the CR 111.4 naming case below see Inkshield's nested token face.
replacementEffectRiders :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
replacementEffectRiders replacement = case replacement of
  ReplacementEffect.DamageR (DamageR.MkDamageR _ _ riders _ _) -> Foldable.toList riders
  ReplacementEffect.CounterR {} -> []
  ReplacementEffect.ZoneChangeR {} -> []
  ReplacementEffect.EntryR {} -> []
  ReplacementEffect.DestructionR _ -> []
  ReplacementEffect.TokenR {} -> []
  ReplacementEffect.TurnUpR {} -> []
  ReplacementEffect.AttachR {} -> []
  ReplacementEffect.TransformR {} -> []
  ReplacementEffect.SetInMotionR {} -> []
  ReplacementEffect.UntapR _ -> []
  ReplacementEffect.LifeLossR {} -> []
  ReplacementEffect.LifeGainR {} -> []
  ReplacementEffect.CounterLossR {} -> []
  ReplacementEffect.DrawR {} -> []
  ReplacementEffect.DrawCountR {} -> []
  ReplacementEffect.InstructionR {} -> []
  ReplacementEffect.DieRollR {} -> []
  ReplacementEffect.PerformerR {} -> []
  ReplacementEffect.ManaR {} -> []
  ReplacementEffect.GameLossR {} -> []
  ReplacementEffect.CounteringR {} -> []
  ReplacementEffect.PlaneswalkR {} -> []
  ReplacementEffect.PhaseR _ -> []

-- CR 111.1's token a replacement MINTS: TokenR's added token (Queen Allenal of
-- Ruadach's Soldier, Draconic Visitor's Dragon), the one arm embedding a whole
-- Card. The axis
-- effectMintedFaces walks for a Create, one carrier over.
replacementMintedCards :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [Card.Type.Card]
replacementMintedCards = Const.getConst . Children.replacementEffectChildren Children.replacementLeaves {Children.replacementCard = \card -> Const.Const [card]}

-- Every ReplacementEffect one effect authors: the one an Effect.Replace installs
-- directly, plus everything a minted token (CR 111) or emblem (CR 114.2) prints,
-- since each of those is a whole Card that can carry replacementEffects of its
-- own. The same recursion cardCounts and cardFilters take, and for the same
-- reason -- without it a baked whosePhase could hide one Card deep. A face-down
-- listing's replacements are the effect's too.
effectReplacements :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
effectReplacements =
  let minted = Const.Const . overFaces cardReplacementEffects
   in Const.getConst
        . Children.effectChildren
          Children.effectLeaves
            { Children.onEffect = Const.Const . effectReplacements,
              Children.onReplacement = \replacement -> Const.Const (replacement : Foldable.concatMap effectReplacements (replacementPrintedEffects replacement) <> Foldable.concatMap (overFaces cardReplacementEffects) (replacementMintedCards replacement)),
              Children.onCard = minted,
              Children.onConjured = minted,
              Children.onMelded = minted,
              Children.onAbility = Const.Const . Foldable.concatMap effectReplacements . foldMap (Modal.allEffects . TriggeredAbility.modal) . carriedTrigger,
              Children.onEntryRiders = Const.Const . foldMap (listedReplacements . FaceDownState.listed) . EntryRiders.faceDown,
              Children.onFaceDown = Const.Const . listedReplacements
            }

-- Every modal one face carries: its spell, its activated, triggered and delayed
-- abilities, and its rooms.
faceModals :: Face.Face Card.Type.Card -> [Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
faceModals card = faceOwnModals card <> fmap TriggeredAbility.modal (delayedDeclarations card)

-- faceModals and every quoted ability's, whose text is printed on this card too.
faceAndGrantedModals :: Face.Face Card.Type.Card -> [Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
faceAndGrantedModals card =
  faceModals card
    <> fmap ActivatedAbility.modal (grantedActivatedAbilities card)
    <> fmap TriggeredAbility.modal (grantedTriggeredAbilities card)

-- faceModals without the delayed abilities.
faceOwnModals :: Face.Face Card.Type.Card -> [Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
faceOwnModals card =
  Face.spell card
    : fmap ActivatedAbility.modal (Face.activatedAbilities card)
      <> fmap TriggeredAbility.modal (Face.triggeredAbilities card)
      <> fmap DungeonRoom.ability (Foldable.toList (Face.rooms card))

-- Does a face whose Oracle text says "Adapt" gate a +1/+1 counter put on its
-- own +1/+1 counters, the spelling that bypasses Effect.Adapt?
adaptGatedOnCounters :: Face.Face Card.Type.Card -> Bool
adaptGatedOnCounters card =
  let gated clause = readsOwnCounters (Clause.condition clause) && Foldable.any putsPlusOne (Clause.effects clause)
      readsOwnCounters condition = case condition of
        Just (Condition.Type.Compares compares) -> Compares.measured compares == Quantity.Type.ObjectCounters CounterKind.PlusOnePlusOne
        _ -> False
      putsPlusOne effect = case effect of
        Effect.PutCounters put -> Foldable.any ((== CounterKind.PlusOnePlusOne) . PutCountersPart.kind) (PutCounters.parts put)
        _ -> False
   in maybe False (Text.isInfixOf (Text.pack "Adapt ")) (Face.oracleText card)
        && Foldable.any
          gated
          ( do
              modal <- faceModals card
              mode <- Foldable.toList (Modal.modes modal)
              Foldable.toList (Mode.clauses mode)
          )

-- Does a spell or a mana ability, printed or granted, carry a mode memory?
-- Only a triggered ability's placement and an activation's announcement read
-- one (Parun.Engine.Target.rememberedModes), and a mana ability is never
-- announced (CR 605.3b).
cardRemembersUnread :: Face.Face Card.Type.Card -> Bool
cardRemembersUnread card =
  Foldable.any
    ((/= ModeMemory.NoMemory) . Modal.memory)
    (Face.spell card : fmap ActivatedAbility.modal (filter ManaAbility.isManaAbility (Face.activatedAbilities card <> grantedActivatedAbilities card)))

-- CR 608.2d: does any clause's either-or name a sibling that does not name it
-- and the rest of its group back? Clause.orElse is SYMMETRIC by design -- the
-- announcement is made at whichever branch the resolution reaches first, so
-- that one has to know the whole group -- and nothing in Parun.Engine.Resolve
-- enforces it.
--
-- What an asymmetric pair does silently, which is why this is a lint and not an
-- elision: a clause naming nobody is never excluded, so it runs whatever the
-- controller announced, and the pair becomes "always the first, and maybe the
-- second too". A clause naming an ordinal no clause has fares worse -- both
-- branches then lose, and the mode does nothing at all.
--
-- Per MODE (CR 700.2d), like every other clause-ordinal reader: Clause.ifTaken
-- is read against the clauses of one mode instance, and an ordinal means nothing
-- across modes.
cardBranchesAreAsymmetric :: Face.Face Card.Type.Card -> Bool
cardBranchesAreAsymmetric = Foldable.any (Foldable.any modeBranchesOffend . Modal.modes) . faceModals

-- One mode's half of that lint: a clause naming ITSELF offends (there is no pair
-- to choose between), and so does one naming nobody, or one whose named
-- sibling is missing or names a different group. So does a group whose members
-- name different CHOOSERS, the
-- announcement being made once at whichever branch the resolution reaches first
-- (Parun.Engine.Resolve.chosenBranch, or villainousPass for a CR 701.55a pair)
-- -- the loser's own chooser would be data
-- nothing reads. And so does a group whose members disagree about CR 701.55a's
-- villainous flag, which is read at the same single announcement.
--
-- And four shapes no card prints (OrElse.count's "Unprinted:"): a group happening
-- more than once by choice, or more often than it has members (or never), a
-- random villainous choice, and a random group naming a chooser. And a choice
-- made per member that isn't villainous (OrElse.forEach's "Unprinted:").
modeBranchesOffend :: Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
modeBranchesOffend mode =
  let indexed = zip (fmap ClauseIndex.MkClauseIndex [0 ..]) (Foldable.toList (Mode.clauses mode))
      byIndex = Map.fromList indexed
      offends (cIdx, clause) = case Clause.orElse clause of
        Nothing -> False
        Just orElse ->
          let group = Set.insert cIdx (OrElse.siblings orElse)
              namesBack sibling = fmap Clause.orElse (Map.lookup sibling byIndex) == Just (Just orElse {OrElse.siblings = Set.delete sibling group})
              random = OrElse.selection orElse == CardSelection.AtRandom
           in Set.null (OrElse.siblings orElse)
                || Set.member cIdx (OrElse.siblings orElse)
                || not (Foldable.all namesBack (OrElse.siblings orElse))
                || OrElse.count orElse == 0
                || toInteger (OrElse.count orElse) > toInteger (Set.size group)
                || (not random && OrElse.count orElse /= 1)
                || (Maybe.isJust (OrElse.forEach orElse) && not (OrElse.villainous orElse))
                || (random && (OrElse.villainous orElse || OrElse.chooser orElse /= PlayerRef.Relative PlayerRelation.You))
   in Foldable.any offends indexed

-- CR 603.2: the counter triggers a trigger condition holds, through AnyOf.
counterTriggersOf :: TriggerCondition.TriggerCondition -> [CounterTrigger.CounterTrigger]
counterTriggersOf condition = case condition of
  TriggerCondition.CountersChange counterTrigger -> [counterTrigger]
  TriggerCondition.AnyOf conditions -> Foldable.concatMap counterTriggersOf conditions
  _ -> []

-- CR 122.1: does a counter trigger name a player's counter kind where no
-- player placement can reach it -- a Self holder, a holder admitting no
-- player, or a removal?
playerKindUnreached :: CounterTrigger.CounterTrigger -> Bool
playerKindUnreached counterTrigger = case CounterTrigger.kind counterTrigger of
  Right _ -> False
  Left _ -> case (CounterTrigger.motion counterTrigger, CounterTrigger.holder counterTrigger) of
    (CounterMotion.Put _, CounterHolder.Permanent _ (Just _)) -> False
    _ -> True

-- CR 603.2h: does a "Do this only once each turn" name a clause one of its
-- ability's modes lacks? Parun.Engine.Resolve spends the limit when the named
-- clause runs, so a dangling ordinal is a limit nothing spends -- silently,
-- which is why this is a lint. Per MODE (CR 700.2d), like the ordinal above.
cardLimitDangles :: Face.Face Card.Type.Card -> Bool
cardLimitDangles face =
  let dangles ability = case TriggeredAbility.limit ability of
        TriggerLimit.PerTurn (SpentOn.TakingInstruction named) ->
          Foldable.any (Foldable.notElem named . zipWith (const . ClauseIndex.MkClauseIndex) [0 ..] . Foldable.toList . Mode.clauses) (Modal.modes (TriggeredAbility.modal ability))
        TriggerLimit.PerTurn (SpentOn.Triggering _) -> False
        TriggerLimit.Unlimited -> False
        TriggerLimit.OncePerGame -> False
   in Foldable.any dangles (Face.triggeredAbilities face)

-- CR 601.2d / 608.2d: does a divided slot go unread, or a Quantity.Share read
-- anything but a division's own slot's members? A division -- of a target
-- slot, the one an Effect.Divide binds, or each recipient's count a
-- PutCounters slot binds -- is read as the part a DealDamage clause deals, a
-- PreventNextDamage shield prevents, a PutCounters places or a RemoveCounters
-- takes, for the slot's own members, `{ref: InSlot s, quantity: Share s}`. A
-- delayed ability reads its arming mode's divisions too (CR 603.7c), Shambling
-- Swarm's end-step removal its dies trigger's `put`. A divided target or Divide
-- slot nothing reads does nothing, and a Share anywhere else answers Nothing --
-- silently, which is why this is a lint.
cardDivisionsDangle :: Face.Face Card.Type.Card -> Bool
cardDivisionsDangle face =
  let declared = Face.delayedAbilities face
      armedBy mode = do
        Effect.ArmDelayedTrigger arm <- Foldable.toList (Mode.allEffects mode)
        Maybe.maybeToList (Foldable.asum [Game.carriedDelayedAbility arm, Map.lookup (ArmDelayedTrigger.name arm) declared])
      modesOf = Foldable.toList . Modal.modes . TriggeredAbility.modal
      -- Left: whether a mode dangles given the divisions it inherits. Right: a
      -- delayed ability one of its arms reaches, whose modes inherit the arming
      -- mode's; `seen` stops an ability that arms itself.
      visits seen inherited mode =
        Left (modeDivisionDangles inherited mode) : do
          ability <- filter (\x -> Foldable.notElem x seen) (armedBy mode)
          Right ability : (modesOf ability >>= visits (ability : seen) (inherited <> modeDivisionSources mode))
      reached = faceOwnModals face >>= Foldable.toList . Modal.modes >>= visits [] Set.empty
      -- A delayed ability no mode's own arm reaches (one a grant carries)
      -- inherits nothing.
      unreached = filter (\x -> Foldable.notElem x (Either.rights reached)) (delayedDeclarations face)
   in Foldable.or (Either.lefts reached) || Foldable.any (Foldable.any (modeDivisionDangles Set.empty) . modesOf) unreached

-- The slots one mode binds a division to: its divided target slots, its
-- Effect.Divide slots and its PutCounters slots.
modeDivisionSources :: Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set SlotName.SlotName
modeDivisionSources mode =
  Map.keysSet (Map.filter (Maybe.isJust . TargetSlot.divided) (Mode.targetSlots mode))
    <> Set.fromList
      ( do
          effect <- Foldable.toList (Mode.allEffects mode)
          case effect of
            Effect.Divide divide -> [Divide.slot divide]
            Effect.PutCounters put -> Maybe.maybeToList (PutCounters.slot put)
            _ -> []
      )

-- One mode's half of that lint, given the divisions it inherits. A PutCounters
-- slot need not be read as a Share: Guinan, Ancient Advisor reads its total.
modeDivisionDangles :: Set.Set SlotName.SlotName -> Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
modeDivisionDangles inherited mode =
  let divided =
        Map.keysSet (Map.filter (Maybe.isJust . TargetSlot.divided) (Mode.targetSlots mode))
          <> Set.fromList
            ( do
                Effect.Divide divide <- Foldable.toList (Mode.allEffects mode)
                pure (Divide.slot divide)
            )
      sources = inherited <> modeDivisionSources mode
      -- Each (ref, amount) pair whose amount is read per recipient: a damage
      -- clause, a named prevention shield (CR 615.7) and a counter placement
      -- or removal.
      amounts = do
        effect <- Foldable.toList (Mode.allEffects mode)
        case effect of
          Effect.DealDamage dealt -> fmap (\part -> (Just (DamagePart.ref part), DamagePart.quantity part)) (Foldable.toList (DealDamage.parts dealt))
          Effect.PreventNextDamage shield -> [(PreventNextDamage.ref shield, PreventNextDamage.quantity shield)]
          Effect.PutCounters put -> fmap (\part -> (Just (PutCountersPart.ref part), PutCountersPart.quantity part)) (Foldable.toList (PutCounters.parts put))
          Effect.RemoveCounters remove -> [(Just (RemoveCounters.ref remove), RemoveCounters.quantity remove)]
          _ -> []
      sharing = do
        (Just ref, Quantity.Type.Share slot) <- amounts
        pure (slot, ref)
      reads_ =
        Set.fromList
          ( do
              (slot, ObjectRef.InSlot named) <- sharing
              Monad.guard (slot == named)
              pure slot
          )
      offends (slot, ref) = ref /= ObjectRef.InSlot slot || not (Set.member slot sources)
      -- "Up to" of no total.
      bounded slot = Maybe.isNothing (TargetSlot.divided slot) && TargetSlot.dividedBound slot /= DivisionBound.Exactly
   in Foldable.any offends sharing || not (Set.isSubsetOf divided reads_) || Foldable.any bounded (Mode.targetSlots mode)

-- Unprinted: a targeted Proliferate offering another-or-one-fewer
-- (KindStep.AnotherOrRemoveOne) whose slot admits a player, whose counters
-- its prompt cannot offer.
cardKindChoiceReachesPlayer :: Face.Face Card.Type.Card -> Bool
cardKindChoiceReachesPlayer =
  let offends mode =
        Foldable.or
          ( do
              Effect.Proliferate (Just targeted) <- Foldable.toList (Mode.allEffects mode)
              named <- case AnotherCounter.slotStepOf targeted of
                Just (SlotStep.MkSlotStep named KindStep.AnotherOrRemoveOne) -> [named]
                Just (SlotStep.MkSlotStep _ KindStep.Another) -> []
                Nothing -> []
              pure (maybe True (Card.poolWithin Pool.Players . TargetSlot.pool) (Map.lookup named (Mode.targetSlots mode)))
          )
   in Foldable.any (Foldable.any offends . Modal.modes) . faceModals

-- Unprinted: a counter prohibition refusing the removal of any kind but a stun
-- counter, or of every kind (Parun.Types.CounterRestriction's `act`).
cardForbidsOtherRemoval :: Face.Face Card.Type.Card -> Bool
cardForbidsOtherRemoval card =
  let offends restriction = CounterRestriction.act restriction == CounterAct.Remove && CounterRestriction.kind restriction /= Just CounterKind.Stun
   in Foldable.any (Foldable.any offends . RuleAbilities.counterRestrictions) (Face.ruleAbilities card : grantedRuleAbilities card)

-- Whether any player effect a face writes offends: its own, those it grants,
-- and those its effects store.
cardWritesPlayerEffect :: (PlayerEffect.PlayerEffect -> Bool) -> Face.Face Card.Type.Card -> Bool
cardWritesPlayerEffect offends card =
  let rows =
        fmap PlayerStaticAbility.effect (Face.playerAbilities card <> grantedPlayerAbilities card)
          <> do
            Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ effect) <- cardAuthoredEffects card
            pure effect
   in Foldable.any offends rows

-- Whether any EntriesTrigger row a face writes offends.
cardWritesEntriesTrigger :: (EntriesTrigger.EntriesTrigger -> Bool) -> Face.Face Card.Type.Card -> Bool
cardWritesEntriesTrigger offends = cardWritesPlayerEffect $ \effect -> case effect of
  PlayerEffect.EntriesTrigger e -> offends e
  _ -> False

-- CR 309.2c / 109.2: a BearersTrigger whose bearers could match a dungeon card
-- or a spell without naming one. Parun.Engine.Event.Trigger.inherentTriggers
-- asks the row of a room ability's dungeon card, and
-- Parun.Engine.Event.Match.bearerBoard of a spell, so "a permanent" (Fractured
-- Realm) or "a Wizard" (Harmonic Prodigy) must say IsInZone Battlefield itself.
-- Conservative: an atom not known to miss the object counts as matching it.
cardBearersOverreach :: Face.Face Card.Type.Card -> Bool
cardBearersOverreach =
  let settled atom filter' = case filter' of
        Filter.Type.And fs -> Foldable.any (settled atom) fs
        Filter.Type.Or fs -> Foldable.all (settled atom) fs
        -- Either is the source of no player effect, attached to nothing and
        -- bound to no slot the pool's bearers name.
        Filter.Type.IsSource -> True
        Filter.Type.HasAttached _ -> True
        Filter.Type.IsAttachedTo _ -> True
        Filter.Type.IsBound _ -> True
        _ -> atom filter'
      -- A dungeon card is in the command zone, a Dungeon with no other card
      -- type and no subtype but Undercity (CR 205.3p).
      dungeon filter' = case filter' of
        Filter.Type.IsInZone zone -> zone /= Zone.Command
        Filter.Type.HasCardType _ -> True
        Filter.Type.HasSubtype subtype -> subtype /= Subtype.Undercity
        _ -> False
      -- A spell is named by its zone, and is never a Dungeon (CR 309.2c).
      spell filter' = case filter' of
        Filter.Type.IsInZone _ -> True
        Filter.Type.HasCardType cardType -> cardType == CardType.Dungeon
        _ -> False
   in cardWritesPlayerEffect $ \effect -> case effect of
        PlayerEffect.BearersTrigger rule -> not (Foldable.all (\atom -> settled atom (BearersTrigger.bearers rule)) [dungeon, spell])
        _ -> False

-- Unprinted: a TriggeringMove.GainingLife or Drawing row naming an entrant
-- (CR 119.9's gain and CR 121.1's draw are no permanent's).
cardPlayerMoveNamesEntrant :: Face.Face Card.Type.Card -> Bool
cardPlayerMoveNamesEntrant = cardWritesEntriesTrigger $ \e ->
  Foldable.elem (EntriesTrigger.move e) [TriggeringMove.GainingLife, TriggeringMove.Drawing] && EntriesTrigger.entrants e /= Filter.Type.And []

-- Unprinted: a creature attacking (CR 508.3), a permanent leaving the
-- battlefield (CR 603.6c), a spell cast or copied (CR 601.2i, 707.10), a card
-- drawn (CR 121.1), a permanent turned face up (CR 708.8), combat damage dealt
-- to a player (CR 510.2) or damage dealt to a permanent (CR 120.3) that doesn't cause abilities to trigger, which
-- Parun.Engine.Event.Match.matchesTriggerGiven never reads.
cardSilencesUnreadMove :: Face.Face Card.Type.Card -> Bool
cardSilencesUnreadMove = cardWritesEntriesTrigger $ \e ->
  Foldable.elem (EntriesTrigger.move e) [TriggeringMove.Attacking, TriggeringMove.Leaving, TriggeringMove.CastingOrCopying, TriggeringMove.Drawing, TriggeringMove.TurningFaceUp, TriggeringMove.DealingCombatDamageToPlayer, TriggeringMove.BeingDealtDamage] && EntriesTrigger.triggering e == EntryTriggering.NoTrigger

-- Unprinted: a CounterR's barsAdditional on a pattern reaching a permanent,
-- which Parun.Engine.Event.Core.apply's object and entry arms never read; Melira,
-- the Living Cure bars only the player getting the counters.
cardBarsPermanentCounters :: Face.Face Card.Type.Card -> Bool
cardBarsPermanentCounters card =
  let offends effect = case effect of
        ReplacementEffect.CounterR r -> CounterR.barsAdditional r && (CounterPattern.onWhat (CounterR.matching r) /= Filter.Type.Or [] || Maybe.isNothing (CounterPattern.onWho (CounterR.matching r)))
        _ -> False
   in Foldable.any offends (cardReplacementEffects card)

-- Unprinted: a cast limit whose Filter reads a quality an announcement could
-- move (CR 601.3a), which Parun.Engine.PlayerEffect.prohibitsCasting judges
-- without CantCastMatching's lookahead. Every printed limit names card types or
-- subtypes, or nothing; CR 702.103b's bestow reaches those per candidate.
cardCastLimitMovable :: Face.Face Card.Type.Card -> Bool
cardCastLimitMovable card =
  let rows =
        fmap PlayerStaticAbility.effect (Face.playerAbilities card <> grantedPlayerAbilities card)
          <> do
            Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ effect) <- cardAuthoredEffects card
            pure effect
      fixed criterion = case criterion of
        Filter.Type.And fs -> Foldable.all fixed fs
        Filter.Type.Or fs -> Foldable.all fixed fs
        Filter.Type.Not f -> fixed f
        Filter.Type.HasCardType _ -> True
        Filter.Type.HasSubtype _ -> True
        _ -> False
      offends effect = case effect of
        PlayerEffect.CantCastMoreThan criterion _ _ -> not (fixed criterion)
        _ -> False
   in Foldable.any offends rows

-- Unprinted: a split card whose halves both print an optional cost (CR
-- 118.8b), or both a choice of costs, which Parun.Engine.Card.merge2 joins into
-- one list a fused cast (CR 702.102b) binds per index, so the right half would
-- read the left's count or option.
cardSplitsIndexedCosts :: Card.Type.Card -> Bool
cardSplitsIndexedCosts card =
  let onBoth none = Foldable.length (filter (not . none) (Foldable.toList (Card.Type.faces card))) > 1
   in Card.Type.layout card == Layout.Split
        && (onBoth (Foldable.null . CastingCosts.optionalCosts . Face.castingCosts) || onBoth (Foldable.null . CastingCosts.additionalCostChoices . Face.castingCosts))

-- Unprinted: a cast limit counted from now anywhere but a resolution's "this
-- turn" (CR 611.2a), or one card data bakes itself. Only a resolution begins
-- the count (Parun.Engine.PlayerEffect.startCastCount), and the baked event
-- group is read against this turn's log alone.
cardCastLimitCountedOutOfTurn :: Face.Face Card.Type.Card -> Bool
cardCastLimitCountedOutOfTurn card =
  let printed = fmap PlayerStaticAbility.effect (Face.playerAbilities card <> grantedPlayerAbilities card)
      resolved = do
        Effect.AffectPlayers (AffectPlayers.MkAffectPlayers duration _ effect) <- cardAuthoredEffects card
        pure (duration, effect)
      counted effect = case effect of
        PlayerEffect.CantCastMoreThan _ _ c -> Just c
        _ -> Nothing
      baked c = case c of
        CastsCounted.Since _ -> True
        _ -> False
   in Foldable.any (maybe False (/= CastsCounted.EachTurn) . counted) printed
        || Foldable.any (\(duration, effect) -> maybe False (\c -> baked c || (c == CastsCounted.FromNow && duration /= Duration.UntilEndOfTurn)) (counted effect)) resolved

-- Every CR 606.3 grant a face prints or its resolutions make.
cardLoyaltyGrants :: Face.Face Card.Type.Card -> [LoyaltyGrant.LoyaltyGrant]
cardLoyaltyGrants card =
  let resolved = do
        Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ effect) <- cardAuthoredEffects card
        pure effect
   in do
        PlayerEffect.LoyaltyGrant grant <- fmap PlayerStaticAbility.effect (Face.playerAbilities card <> grantedPlayerAbilities card) <> resolved
        pure grant

-- Unprinted: a grant naming one ability beside a clause other than CR 606.3's
-- one more activation (Parun.Engine.Activatable.unspentLoyalty).
cardNamesAbilityBesideOtherClause :: Face.Face Card.Type.Card -> Bool
cardNamesAbilityBesideOtherClause =
  Foldable.any (\grant -> Maybe.isJust (LoyaltyGrant.ability grant) && LoyaltyGrant.relaxes grant /= LoyaltyClause.OncePerTurn) . cardLoyaltyGrants

-- Does a face hand a combat declaration to the defending player
-- (Parun.Types.PlayerEffect.YouChoose)?
cardHandsDeclarationToDefender :: Face.Face Card.Type.Card -> Bool
cardHandsDeclarationToDefender card =
  let rows =
        fmap PlayerStaticAbility.effect (Face.playerAbilities card <> grantedPlayerAbilities card)
          <> do
            Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ effect) <- cardAuthoredEffects card
            pure effect
      toDefender effect = case effect of
        PlayerEffect.YouChoose (Just PlayerRole.Defending) _ -> True
        _ -> False
   in Foldable.any toDefender rows

-- Unprinted: an exile some other player's spell or ability can't cause you to
-- perform:
-- Parun.Engine.Event.Caused.exileProhibited
-- takes the exiling effect's controller for the player who exiles. Or a
-- destruction or a designation, which nothing asks after.
cardForbidsUnreadCausing :: Face.Face Card.Type.Card -> Bool
cardForbidsUnreadCausing card =
  let rows =
        fmap PlayerStaticAbility.effect (Face.playerAbilities card <> grantedPlayerAbilities card)
          <> do
            Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ effect) <- cardAuthoredEffects card
            pure effect
      unread effect = case effect of
        PlayerEffect.Cant (ForbiddenAct.CausedTo causing) -> case ForbiddenCausing.act causing of
          CausedAct.Discard -> False
          CausedAct.Sacrifice -> False
          CausedAct.Exile -> ForbiddenCausing.cause causing /= PlayerScope.Related PlayerRelation.You
          CausedAct.Destroy -> True
          CausedAct.Designate _ -> True
        _ -> False
   in Foldable.any unread rows

-- The CR 106.6 restrictions a face's CR 602.2 grants to tap another player's
-- permanents for mana carry (Piracy), Nothing for an unrestricted grant.
cardTapForManaRestrictions :: Face.Face Card.Type.Card -> [Maybe ManaRestriction.ManaRestriction]
cardTapForManaRestrictions card =
  let rows =
        fmap PlayerStaticAbility.effect (Face.playerAbilities card <> grantedPlayerAbilities card)
          <> do
            Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ effect) <- cardAuthoredEffects card
            pure effect
   in do
        PlayerEffect.MayTapForMana grant <- rows
        pure (TapForMana.restriction grant)

-- Unprinted: two grants with different restrictions, between which
-- Parun.Engine.Mana.routeAccess takes the first instead of asking: do the
-- faces' restricted grants carry more than one distinct restriction?
tapForManaRestrictionsDiffer :: [Face.Face Card.Type.Card] -> Bool
tapForManaRestrictionsDiffer faces = Set.size (Set.fromList (Foldable.concatMap (Maybe.catMaybes . cardTapForManaRestrictions) faces)) > 1

-- CR 118.6: does any clause state a cost DESCRIBED in terms of another object's
-- mana cost (Parun.Types.CostBasis) and a mana part of its own beside it?
--
-- The two are one field's worth of answer at the payment
-- (Parun.Engine.Resolve.Common.describedCosts overwrites Cost.mana with the derived
-- amount), so a card writing both states mana nothing pays -- silently, which is
-- why this is a lint. A card whose cost really is described states
-- `mana: null`, which is the unpayable cost CR 118.6's first sentence describes
-- and the basis then supplies. The stated COMPONENTS are untouched by the
-- derivation and untouched by this lint.
cardCostBasisStatesMana :: Face.Face Card.Type.Card -> Bool
cardCostBasisStatesMana = Foldable.any (Foldable.any modeGateStatesMana . Modal.modes) . faceModals

-- Does a face's CR 118.12 gate offer a choice of costs only some of which
-- contain {X}?
gateMixesX :: Face.Face Card.Type.Card -> Bool
gateMixesX =
  let mixed gate =
        let xs = fmap Cost.manaHasVariable (NonEmpty.toList (CostChoice.unwrap (PayGate.cost gate)))
         in Foldable.or xs && not (Foldable.and xs)
   in Foldable.any (Foldable.any mixed . payGatesOf) . faceModals

-- Does a face name the option paid (PayBranch.IfPaid's Just) anywhere but a
-- CR 608.2f loop's per-member offer -- a clause's or an instruction's gate, or
-- an act a gate marks?
namesPaidOptionOutsideLoop :: Face.Face Card.Type.Card -> Bool
namesPaidOptionOutsideLoop =
  let named branch = case branch of
        PayBranch.IfPaid (Just _) -> True
        _ -> False
      marked gate = Foldable.any named (Map.keys (PayGate.marks gate))
      loopGates effect = case effect of
        Effect.ForEach loop -> Maybe.maybeToList (ForEach.payGate loop) <> Foldable.concatMap loopGates (Children.loopBodies loop)
        Effect.Repeat loop -> Foldable.concatMap loopGates (Repeat.body loop <> Repeat.ifDone loop <> Repeat.ifAgain loop)
        Effect.ForEachNumber loop -> Foldable.concatMap loopGates (ForEachNumber.body loop)
        _ -> []
      offends modal =
        let perMember = Foldable.concatMap loopGates (Modal.allEffects modal)
         in Foldable.any (\gate -> named (PayGate.branch gate) || marked gate) (filter (\gate -> Foldable.notElem gate perMember) (payGatesOf modal)) || Foldable.any marked perMember
   in Foldable.any offends . faceModals

-- Unprinted: a joint offer (PayerGrouping.Jointly) the team cannot split --
-- a cost Parun.Engine.Resolve.Common.jointComponent refuses, a choice of
-- costs, a cost rewritten per payer (a basis, a "for each" or a chosen X), a
-- CR 608.2f loop's per-member offer, which Resolve.Effect.loopOffers makes
-- severally, or one in a mode with a CR 608.2d choice, whose
-- Resolve.chosenBranch asks each seat's affordability alone.
-- Parun.Engine.Resolve.Effect.jointOffer offers the first three to nobody.
-- Nor one offered beyond the active team (CR 805.4a's PlayerRole.Active): an
-- opponent or any player names several teams, whose permanents one pool would
-- merge against CR 805.2 and 701.21a.
cardJointUnsplittable :: Face.Face Card.Type.Card -> Bool
cardJointUnsplittable =
  let gatesIn = Maybe.mapMaybe Clause.payGate . Foldable.toList . Mode.clauses
      clauseGates = Foldable.concatMap gatesIn . Modal.modes
      chosen mode = Foldable.any (Maybe.isJust . Clause.orElse) (Mode.clauses mode) && Foldable.any joint (gatesIn mode)
      loopGates modal = filter (\y -> Foldable.notElem y (clauseGates modal)) (payGatesOf modal)
      joint gate = PayGate.grouping gate == PayerGrouping.Jointly
      refused gate = case CostChoice.unwrap (PayGate.cost gate) of
        option :| [] -> Maybe.isNothing (Resolve.Common.jointComponent option)
        _ -> True
      unsplittable gate =
        joint gate
          && (refused gate || PayGate.payer gate /= PlayerRef.InRole PlayerRole.Active || Maybe.isJust (PayGate.basis gate) || Maybe.isJust (PayGate.perEach gate) || Maybe.isJust (PayGate.x gate))
   in Foldable.any (\modal -> Foldable.any unsplittable (clauseGates modal) || Foldable.any joint (loopGates modal) || Foldable.any chosen (Modal.modes modal)) . faceModals

-- A face writing "spend only ... mana on X" (CR 107.3) with no {X} in its mana
-- cost or a kicker cost (CR 107.3a, Emblazoned Golem), or an activated ability
-- writing it with none in its activation cost (Crypt Rats).
spendOnlyOnXWithoutX :: Face.Face Card.Type.Card -> Bool
spendOnlyOnXWithoutX face =
  let kickers = Maybe.mapMaybe (\k -> case k of Keyword.Kicker cost -> Just cost; _ -> Nothing) (Map.keys (Face.keywords face))
      symbolsOf = foldMap ManaCost.unwrap . Cost.Type.mana
      lacksX symbols = Foldable.notElem ManaSymbol.Variable (symbols :: [ManaSymbol.ManaSymbol])
      activated ability =
        Foldable.any (\restriction -> case restriction of ActivationRestriction.SpendOnlyOnX _ -> True; _ -> False) (ActivatedAbility.restrictions ability)
          && lacksX (symbolsOf (ActivatedAbility.cost ability))
   in ( Foldable.any (\restriction -> case restriction of CastingRestriction.SpendOnlyOnX _ -> True; _ -> False) (Face.castingRestrictions face)
          && lacksX (foldMap ManaCost.unwrap (Face.manaCost face) <> foldMap symbolsOf kickers)
      )
        || Foldable.any activated (Face.activatedAbilities face)

-- A land, Attraction or Contraption face whose mana cost is {0}, by
-- Filter.manaCostKey.
costlessCostsZero :: Face.Face Card.Type.Card -> Bool
costlessCostsZero face =
  let typeLine = Face.typeLine face
      costless =
        Set.member CardType.Land (TypeLine.types typeLine)
          || Foldable.any (\subtype -> Foldable.elem subtype (TypeLine.subtypes typeLine)) [Subtype.Attraction, Subtype.Contraption]
   in costless
        && maybe False ((== Filter.manaCostKey (ManaCost.MkManaCost [])) . Filter.manaCostKey) (Face.manaCost face)

-- A clause's mana additions, in printed order.
clauseAdditions :: Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [ManaAddition.ManaAddition]
clauseAdditions = Maybe.mapMaybe ManaAbility.manaProduced . Foldable.toList . Clause.effects

-- Does a clause hold an addition choosing its source's colour beside another addition?
cardChoosingAdditionShares :: Face.Face Card.Type.Card -> Bool
cardChoosingAdditionShares =
  let shares additions = Foldable.any ManaAddition.choosesColor additions && Foldable.length additions > 1
   in Foldable.any (Foldable.any (Foldable.any (shares . clauseAdditions) . Mode.clauses) . Modal.modes) . faceModals

-- One mode's half of that lint.
modeGateStatesMana :: Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
modeGateStatesMana mode =
  let offends gate = Maybe.isJust (PayGate.basis gate) && Foldable.any (Maybe.isJust . Cost.Type.mana) (CostChoice.unwrap (PayGate.cost gate))
   in Foldable.any (maybe False offends . Clause.payGate) (Mode.clauses mode)

-- Do these slot-name sets overlap? True when any name appears in more than one
-- of them, which is exactly what a Map.unions over them would silently collapse.
slotNamesCollide :: [Set.Set SlotName.SlotName] -> Bool
slotNamesCollide sets = Set.size (Set.unions sets) /= Foldable.sum (fmap Set.size sets)

-- CR 700.2c: do two modes of one modal declare the same slot NAME -- or does a
-- spell mode collide with CR 303.4a's enchant slot?
--
-- Modal.modesTargetSlots, Modal.allTargetSlots and Card.allTargetSlots are all
-- Map.unions, so a shared name collapses to ONE entry: the controller is
-- prompted once and every mode holding that name reads the one answer. Harmless
-- while exactly one mode can ever be chosen, and a silent wrong answer the
-- moment two can -- CR 702.42a's entwine, "you may choose all modes of this
-- spell instead of just the number specified", is what makes that real (#399).
-- Dream's Grip authored with one shared slot would tap and untap the same
-- permanent, and could not express "tap one, untap another" at all.
--
-- A lint about NAMES, not about CR 601.2c. Two modes naming the same OBJECT as a
-- target is legal and stays legal: the player may aim distinct slots at one
-- permanent, which is what the CR 702.42b resolution-order test in CastSpec
-- does.
--
-- The enchant slot joins the SPELL's modes and no ability's, because the unions
-- that add it -- Card.modesTargetSlots and Card.allTargetSlots -- are both over
-- the spell. CR 303.4a's slot is announced when the Aura spell is cast, and
-- Activate stamps Modal.modesTargetSlots, which has no enchant half. Each ability is checked on
-- its own for the same reason: two abilities are two separate announcements, so
-- a name they share is never fused.
--
-- CR 702.140a's mutate slot joins it there, and unconditionally rather than off
-- the face's keywords: Card.modesTargetSlotsGiven fuses the three maps with the
-- same left-biased Map.unions, so a mode named `mutate` on ANY card would be
-- shadowed the moment that card were also given mutate -- and a lint that asked
-- only of the cards carrying the keyword today would go quiet on the card that
-- acquired it tomorrow. Card.mutateSlot's haddock names this lint; before
-- #3371 it named it and the lint did not cover it.
cardSlotNamesCollide :: Face.Face Card.Type.Card -> Bool
cardSlotNamesCollide card =
  let modeSlots modal = fmap (Map.keysSet . Mode.targetSlots) (Foldable.toList (Modal.modes modal))
   in slotNamesCollide (Map.keysSet (Card.enchantSlotMap card) : Set.singleton Card.mutateSlot : modeSlots (Face.spell card))
        || Foldable.any (slotNamesCollide . modeSlots) (faceAndGrantedModals card)

-- A one-mode, targetless triggered ability running one effect under one
-- condition -- the fixture the lint's own self-test misauthors on purpose. Kept
-- here rather than in data/cards, because a committed card that offends the lint
-- would fail the corpus sweep: the offender has to live where only the self-test
-- sees it.
oneEffectTrigger ::
  TriggerCondition.TriggerCondition ->
  Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) ->
  TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
oneEffectTrigger condition effect =
  Mint.trigger condition (Seq.singleton effect)

-- oneEffectTrigger's ACTIVATED twin: a one-mode, targetless ability running one
-- effect, and the fixture the read lint's self-test misauthors on purpose. Kept
-- out of data/cards for that lint's reason -- a card that offends a lint must not
-- be loadable.
--
-- The mana cost is a parameter because it is part of the available side: CR
-- 601.2b's announced X is bound only when the ACTIVATION cost prints an {X} (CR
-- 602.2b). No cost components and no timing rider, neither of which the lint
-- reads.
oneEffectActivated ::
  Maybe ManaCost.ManaCost ->
  Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) ->
  ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
oneEffectActivated mana effect =
  ActivatedAbility.MkActivatedAbility
    { ActivatedAbility.costChoices = [],
      ActivatedAbility.cost = Cost.Type.MkCost {Cost.Type.mana = mana, Cost.Type.components = []},
      ActivatedAbility.modal =
        Mint.oneMode (Seq.singleton effect),
      ActivatedAbility.maximumX = [],
      ActivatedAbility.definedX = Nothing,
      ActivatedAbility.restrictions = [],
      ActivatedAbility.activator = Activator.Related PlayerRelation.You,
      ActivatedAbility.condition = Nothing,
      ActivatedAbility.name = Nothing,
      ActivatedAbility.keyword = Nothing,
      ActivatedAbility.copyability = Copyability.Copyable,
      ActivatedAbility.chosenPlayer = Nothing
    }

-- One CR 700.2 mode for the fixtures below: the effects it runs and the target
-- slots it declares. Always mandatory -- no read lint asks about optionality.
lintMode :: [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> [SlotName.SlotName] -> Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
lintMode effects slots = Mode.MkMode (Seq.singleton (Mint.mandatory (Seq.fromList effects))) (lintSlots slots)

-- `lintMode` as the whole of a spell: one mode, selected outright.
lintModal :: [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> [SlotName.SlotName] -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
lintModal effects slots = Mint.oneModeTargeting (lintSlots slots) (Seq.fromList effects)

-- The target slots `lintMode` declares, each any target.
lintSlots :: [SlotName.SlotName] -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
lintSlots = Map.fromList . fmap (\slot -> (slot, TargetSlot.required Pool.AnyTarget Nothing))

-- oneEffectActivated widened to SEVERAL modes, free, under CR 700.2's
-- ChooseExactly 1. The fixture the per-mode read lint needs and the one-mode
-- helpers cannot express: only a multi-mode ability can have a mode read a slot
-- that only another mode declares (#570). Kept out of data/cards for the same
-- reason they are -- a card that offends a lint must not be loadable.
modalActivated :: [Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
modalActivated modes =
  ActivatedAbility.MkActivatedAbility
    { ActivatedAbility.costChoices = [],
      ActivatedAbility.cost = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = []},
      ActivatedAbility.modal = Modal.MkModal (Seq.fromList modes) (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory Seq.empty,
      ActivatedAbility.maximumX = [],
      ActivatedAbility.definedX = Nothing,
      ActivatedAbility.restrictions = [],
      ActivatedAbility.activator = Activator.Related PlayerRelation.You,
      ActivatedAbility.condition = Nothing,
      ActivatedAbility.name = Nothing,
      ActivatedAbility.keyword = Nothing,
      ActivatedAbility.copyability = Copyability.Copyable,
      ActivatedAbility.chosenPlayer = Nothing
    }

-- Parun.Engine.Binding's reserved slot names in full: the binding keys the engine
-- STAMPS rather than asks a player for. The whole module's list rather than a
-- hand-picked subset, so a new reserved slot joins BOTH sweeps below -- the
-- declaration one and the binding one -- by being added here and nowhere else.
reservedSlots :: Set.Set SlotName.SlotName
reservedSlots =
  -- Binding.optionalCostPaid for each index a face could print; Primitive
  -- Justice prints the most, two.
  Set.fromList (fmap Binding.optionalCostPaid [0 .. 3])
    -- Likewise Binding.additionalCostChosen.
    <> Set.fromList (fmap Binding.additionalCostChosen [0 .. 3])
    <> Set.fromList
      [ Binding.variableX,
        Binding.chosenForOthers,
        Binding.chosenModes,
        Binding.modeChooser,
        Binding.copySource,
        Binding.ownCopySource,
        Binding.turnedCopySource,
        Binding.upMergeSource,
        Binding.shownMergeSource,
        Binding.beneathShape,
        Binding.placedSourceCopy,
        Binding.triggerSource,
        Binding.you,
        Binding.triggerPlayer,
        Binding.gatePlayers,
        Binding.mayPlayers,
        Binding.chosenDefendingPlayers,
        Binding.facingPlayers,
        Binding.became,
        Binding.handArrival,
        Binding.departedCard,
        Binding.departedPermanent,
        Binding.sparedPermanent,
        Binding.causingSource,
        Binding.undrawnCard,
        Binding.causingController,
        Binding.earthbentLand,
        Binding.airbentObjects,
        Binding.discoveredCards,
        Binding.assimilatedPermanents,
        Binding.assimilatedCards,
        Binding.reassembledContraption,
        Binding.eventAmount,
        Binding.offeredDamage,
        Binding.rollTotal,
        Binding.thoseKinds,
        Binding.paidMana,
        Binding.preventedDamageSource,
        Binding.sacrificedAsEntered,
        Binding.devoured,
        Binding.devouredThisWay,
        Binding.sacrificedPermanent,
        Binding.sacrificedBeside,
        Binding.lifePaid,
        Binding.assistingPlayer,
        Binding.emergeSacrifice,
        Binding.returnedPermanent,
        Binding.exiledPermanent,
        Binding.exiledCard,
        Binding.craftMaterials,
        Binding.totalledExiles,
        Binding.discardedCard,
        Binding.graveyardedCard,
        Binding.milledCard,
        Binding.tappedPermanent,
        Binding.grantingPermanent,
        Binding.untappedPermanent,
        Binding.copiedObject,
        Binding.tappedForTotalPower,
        Binding.convokers,
        Binding.revealedCard,
        Binding.revealedThisWay,
        Binding.definingCard,
        Binding.unattachedPermanent,
        Binding.beheldObject,
        Binding.collectedEvidence,
        Binding.waterbendCost,
        Binding.blightCost,
        Binding.printedAlternativeCost,
        Binding.removedCounters,
        Binding.loyaltyRemoved,
        Binding.crewedOrSaddled,
        Binding.crewers,
        Binding.manaSource,
        Binding.producedMana,
        Binding.castSpell,
        Binding.playedLand,
        Binding.castSpellTargets,
        Binding.castSpellX,
        Binding.thisAbility,
        Binding.announcedTargets,
        Binding.targetingObject,
        Binding.thatAbility,
        Binding.blockingCreature,
        Binding.blockedCreature,
        Binding.blockingOrBlocked,
        Binding.attackingCreature,
        Binding.attackingCreatures,
        Binding.attackedPlayers,
        Binding.blockCreatures,
        Binding.attackingPlayer,
        Binding.damagersController,
        Binding.putter,
        Binding.combatDamager,
        Binding.combatDamagers,
        Binding.damagedPlayers,
        Binding.votedWithYou,
        Binding.votedOtherwise,
        Binding.mentoredCreature,
        Binding.exploitedCreature,
        Binding.attachedHost,
        Binding.unattachedHost,
        Binding.attachingObject
      ]

-- The binding slots a card's power, toughness and characteristic-defining P/T
-- READ. The available side is the reserved set alone: CR 604.1 and 604.3 make
-- each a static ability, so there is no resolution whose earlier effect could
-- mint a slot for it the way Resolve.definedSlots does for a spell's payload
-- (Parun.Engine.SourceContext.staticContext). Every read Resolve.quantitySlots
-- sees, a Count's Filter included: Gutter Grime's Ooze reads its granter
-- through an IsBound. A static ability's own reads are
-- Parun.AbilitySlotLintSpec's staticAbilityStrays'.
staticReadSlots :: Face.Face Card.Type.Card -> Set.Set SlotName.SlotName
staticReadSlots card =
  let quantityReads = Map.keysSet . Resolve.quantitySlots
   in Set.unions
        [ maybe Set.empty (quantityReads . Power.unwrap) (Face.power card),
          maybe Set.empty (quantityReads . Toughness.unwrap) (Face.toughness card),
          Set.unions (fmap quantityReads (characteristicQuantities card))
        ]

-- Every face a card MINTS, transitively: the faces of every token (CR 111.1)
-- and emblem (CR 114.1) its own effects create, plus everything those mint in
-- turn. The same recursion effectReplacements takes, and for the same reason --
-- CR 111.3 makes a token's defined characteristics "functionally equivalent to
-- the characteristic values that are printed on a card", and CR 114.4 makes an
-- emblem's abilities function in the command zone, so an ability arriving as an
-- effect's payload is as real as a printed one.
--
-- A separate axis from cardResolutionEffects' nesting closure, and deliberately
-- so: a minted face's effects belong to ANOTHER object, so the sweeps that want
-- them ask their question of each face in turn rather than reading one list that
-- pretends a token's text is the creating card's.
mintedFaces :: Face.Face Card.Type.Card -> [Face.Face Card.Type.Card]
mintedFaces = fmap snd . mintedFacesTagged

-- A face and every face it mints: each object whose text the face's card
-- authored.
withMinted :: Face.Face Card.Type.Card -> [Face.Face Card.Type.Card]
withMinted face = face : mintedFaces face

-- mintedFaces keeping WHICH KIND of object each face was minted for, because CR
-- 205.2c and CR 114.3 disagree about one of them: "tokens have card types even
-- though they aren't cards", and an emblem has none. One traversal carries both, so the exhaustive case below is
-- the only place that has to know.
mintedFacesTagged :: Face.Face Card.Type.Card -> [(MintedKind, Face.Face Card.Type.Card)]
mintedFacesTagged card =
  let minted =
        Foldable.concatMap effectMintedFaces (cardResolutionEffects card)
          -- CR 614.1a's appended token on a printed row (Queen Allenal of
          -- Ruadach), which no resolution effect carries.
          <> Foldable.concatMap (replacementMintedFaces . PrintedReplacement.effect) (Face.replacementEffects card)
   in minted <> Foldable.concatMap (mintedFacesTagged . snd) minted

-- The faces a replacement mints, tagged as effectMintedFaces tags a Create's:
-- CR 111.1's token, so MintedToken.
replacementMintedFaces :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [(MintedKind, Face.Face Card.Type.Card)]
replacementMintedFaces replacement = fmap ((,) MintedToken) (Foldable.concatMap (NonEmpty.toList . Card.Type.faces) (replacementMintedCards replacement))

-- CR 111.1, CR 114.1 and CR 701.42a: the kinds of object a card's own effects
-- mint a face for.
data MintedKind
  = MintedToken
  | MintedEmblem
  | -- | CR 701.42a's combined back face, which the melding ability carries
    -- inline. A face like a token's for this lint's purposes: CR 713.5c gives
    -- the melded permanent that face's characteristics, card types included.
    MintedMeld
  | -- | Alchemy's conjured card, which Parun.Types.Conjure carries inline -- every
    -- candidate of them, a printed spellbook holding more than one. A real card
    -- (it is not CR 111.1's token), so it has card types like any other. Also
    -- the card a copy effect defines (Bombardment's Missile), whose
    -- characteristics real cards take.
    MintedCard
  deriving (Eq, Ord, Show)

-- The faces one effect mints, tagged by which card visitor reached them; the
-- one card visitor two opcodes share, onCard, is told apart by the opcode.
effectMintedFaces :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [(MintedKind, Face.Face Card.Type.Card)]
effectMintedFaces effect =
  let tagged kind = Const.Const . fmap ((,) kind) . NonEmpty.toList . Card.Type.faces
   in Const.getConst
        ( Children.effectChildren
            Children.effectLeaves
              { Children.onEffect = Const.Const . effectMintedFaces,
                Children.onReplacement = \replacement -> Const.Const (Foldable.concatMap effectMintedFaces (replacementEffectRiders replacement) <> replacementMintedFaces replacement),
                Children.onCard = tagged (case effect of Effect.CreateEmblem {} -> MintedEmblem; Effect.BecomeCopy {} -> MintedCard; _ -> MintedToken),
                Children.onConjured = tagged MintedCard,
                Children.onMelded = tagged MintedMeld,
                Children.onAbility = Const.Const . Foldable.concatMap effectMintedFaces . foldMap (Modal.allEffects . TriggeredAbility.modal) . carriedTrigger
              }
            effect
        )

-- Every slot ONE FACE declares as a target: its spell modes plus CR 303.4a's
-- enchant slot (Card.allTargetSlots), and its activated, triggered and delayed
-- abilities' modes. The base case of declaredTargetSlots below, named so the
-- self-test can hold it against the widened view.
--
-- All four carriers, because all four ask the same question at different
-- moments. CR 601.2c is the question ("the player announces their choice of an
-- appropriate object or player for each target the spell requires"); CR 602.2b
-- makes activating an ability follow "rules 601.2b-i"; CR 603.3d makes putting
-- a triggered ability on the stack "identical to the process for casting a
-- spell listed in rules 601.2c-d"; and CR 603.7's delayed abilities are
-- triggered abilities, placed by that same rule. A lint about what DECLARING a
-- slot means therefore has to range over all four, not over the spell alone.
--
-- A CR 601.2c per-player slot's "that player" name counts as declared too, as
-- does a slot's chooser's seat binding (SlotChooser.slot): the announcement
-- binds it, so a reserved name there loses to the event's stamp
-- (CR 508.3a's `thatPlayer` under an attack trigger answers every copy).
ownDeclaredTargetSlots :: Face.Face Card.Type.Card -> Set.Set SlotName.SlotName
ownDeclaredTargetSlots card =
  let enchant = Card.enchantSlotMap card
      declaring :: Children.AbilityChildren Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) (Const.Const (Set.Set SlotName.SlotName))
      declaring = Children.abilityLeaves {Children.abilityModal = Const.Const . modalDeclaredSlots}
   in Map.keysSet enchant
        <> foldMap selfBoundSlots enchant
        <> Const.getConst
          ( Children.faceChildren
              Children.faceLeaves
                { Children.faceModal = Const.Const . modalDeclaredSlots,
                  Children.faceActivated = Children.activatedAbilityChildren declaring,
                  Children.faceTriggered = Children.triggeredAbilityChildren declaring,
                  Children.faceRoom = Const.Const . modalDeclaredSlots . DungeonRoom.ability
                }
              card
          )
        <> foldMap (modalDeclaredSlots . TriggeredAbility.modal) (carriedDelayedAbilities card)

-- Every slot a modal payload's modes declare (CR 601.2c), each slot's
-- selfBoundSlots included.
modalDeclaredSlots :: Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set SlotName.SlotName
modalDeclaredSlots =
  Const.getConst
    . Children.modalChildren
      Children.modalLeaves
        { Children.modalSlot = Const.Const . Set.singleton,
          Children.modalTargetSlot = Const.Const . selfBoundSlots
        }

-- The player names a target slot binds itself (CR 601.2c): a per-player slot's
-- "that player" and the seat announcing it (SlotChooser.slot).
selfBoundSlots :: TargetSlot.TargetSlot -> Set.Set SlotName.SlotName
selfBoundSlots slot = foldMap (Set.singleton . PlayerSlot.slot) (TargetSlot.perPlayer slot) <> foldMap Set.singleton (SlotChooser.slot =<< TargetSlot.chooser slot)

-- Every slot a card DECLARES as a target: the four carriers above, on the card's
-- own face AND on every face it mints. A token's triggered ability
-- declares its targets through CR 603.3d exactly as the minting card's does, so
-- the question the lint asks is a property of the ABILITY rather than of how the
-- card carrying it reached the game.
declaredTargetSlots :: Face.Face Card.Type.Card -> Set.Set SlotName.SlotName
declaredTargetSlots card = Set.unions (fmap ownDeclaredTargetSlots (withMinted card))

-- The reserved names a card declares as target slots -- empty for every card
-- authored correctly, which is the whole of the sweep's assertion.
--
-- Declaring one is the SECOND INVARIANT's failure mode rather than a dataflow
-- nicety: the slot is prompted (CR 601.2c) and the answer then thrown away. On
-- a triggered or delayed ability, Parun.Engine.Engine stamps CR 113.7's `self` and CR
-- 109.5's `you` OVER the chosen targets, so the player is asked and overruled.
-- CR 400.7e's `became` and CR 603.2's `thatPlayer` run the other way -- the
-- chosen target wins the union and the event's own stamp is lost, so the
-- payload silently reads the answer to a question about something else. Either
-- way the engine asked a question it did not use.
reservedDeclarations :: Face.Face Card.Type.Card -> Set.Set SlotName.SlotName
reservedDeclarations = Set.intersection reservedSlots . declaredTargetSlots

-- Every slot ONE FACE binds: the names its own effects author for a later effect
-- to read back -- Resolve.definedSlots over every effect that face authors
-- (cardResolutionEffects), which is every carrier cardCarrierEffects lists and
-- everything nested inside one of their effects.
--
-- ownDeclaredTargetSlots' sibling and the other half of the same question.
-- Declaring a target slot is not the only way a card names a slot: MoveToZone and Create
-- name the incarnation CR 400.7 mints, PlaySubgame names CR 730.1b's winner, and
-- Destroy names how many it destroyed.
--
-- The base case of boundSlots below, named so the self-test can hold it against
-- the widened view.
--
-- The two pregame windows are here too, though cardResolutionEffects does not
-- reach them: a hand action's effects run through the same
-- Parun.Engine.Resolve.Effect.applyEffect the resolution carriers do, so a MoveToZone in
-- one that names CR 113.7's `self` as the incarnation it minted would overwrite
-- the very binding Parun.Engine.Resolve.Effect.performHandAction stamped, mid-action.
--
-- So are TriggeredAbility.fixed's slots, written where Event.eventBindings
-- writes as the ability triggers.
ownBoundSlots :: Face.Face Card.Type.Card -> Set.Set SlotName.SlotName
ownBoundSlots card =
  Set.union
    (Resolve.definedSlots (cardResolutionEffects card <> Foldable.concat (handActions card)))
    (Set.fromList (fmap BindAmount.slot (Foldable.concatMap TriggeredAbility.fixed (Face.triggeredAbilities card <> Foldable.toList (Face.delayedAbilities card)))))

-- The same, over the card's own face AND every face it mints --
-- declaredTargetSlots' recursion, for the same reason.
boundSlots :: Face.Face Card.Type.Card -> Set.Set SlotName.SlotName
boundSlots card = Set.unions (fmap ownBoundSlots (withMinted card))

-- The reserved names a card BINDS -- reservedDeclarations' sibling, and empty
-- for every card authored correctly for the same reason.
--
-- A DIFFERENT failure from declaring one, and the more dangerous of the two,
-- because nothing about it is a discarded prompt: the card's own write lands on
-- the very key the engine stamps. Event.eventBindings and Resolve.bindAmountSlot
-- both write to the object on the stack, so a card binding CR 615.13's `thatMuch`
-- from a Destroy would OVERWRITE the amount the event supplied with its own
-- count, silently.
reservedBindings :: Face.Face Card.Type.Card -> Set.Set SlotName.SlotName
reservedBindings = Set.intersection reservedSlots . boundSlots

-- CR 111.4: "A spell or ability that creates a token sets both its name and its
-- subtype(s). If the spell or ability doesn't specify the name of the token, its
-- name is the same as its subtype(s) plus the word 'Token.'" True of every token
-- this pool creates whose instruction does not name it, which is all but the two
-- exemptions below.
--
-- Compared against every PERMUTATION of the subtypes rather than one rendering,
-- because rule 111.4 names the subtypes and not their order: "Zombie Berserker
-- Token" over "Berserker Zombie Token" is Oracle convention, recorded only in
-- the name the card data writes. Permuting also keeps the lint correct for CR
-- 205.3b's two-WORD creature types, which splitting the name on spaces would
-- not. The factorial is bounded by a token's subtype count, at most two here.
--
-- EXEMPT: CR 111.9's legendary tokens, "create [name], a . . ." -- Tomb of
-- Annihilation's "create The Atropal, a legendary 4/4 black God Horror creature
-- token with deathtouch". That wording is rule 111.4's "the spell or ability
-- specifies the name", so the rule supplies nothing and the name is whatever the
-- card says. Keyed on the Legendary supertype, which is the only mark the card
-- data carries of having been written in rule 111.9's form.
--
-- EXEMPT TOO: a NONLEGENDARY token the instruction names -- Flock of Rabid
-- Sheep's "create a 2\/2 green Sheep creature token named Rabid Sheep", and Pia
-- Nalaar, Chief Mechanic's "create an X\/X colorless Vehicle artifact token named
-- Nalaar Aetherjet". The same half of rule 111.4 as the legendary case, but
-- nothing in the card data marks it, so this is a hand-kept list rather than a
-- predicate. CR 111.10's named predefined tokens are listed too (111.10j's
-- Cursed, 111.10k's Monster, 111.10m's Royal, 111.10p's Virtuous, 111.10q's
-- Wicked, 111.10r's Young Hero, 111.10d's Walker); the other Roles and the copy tokens of CR 111.4's own
-- Spitting Image example (named Doomed Dissenter, "not Human Token or Doomed
-- Dissenter Token") will each want a line here as their cards arrive.
namedTokens :: Set.Set CardName.CardName
namedTokens =
  Set.fromList
    [ -- Arzakon's "Create a Black Lotus token", and the like from Feroz,
      -- Greensleeves, Thomil and Worzel.
      CardName.MkCardName (Text.pack "Black Lotus"),
      CardName.MkCardName (Text.pack "Feroz's Ban"),
      CardName.MkCardName (Text.pack "Giant Badger"),
      CardName.MkCardName (Text.pack "Lord of the Pit"),
      CardName.MkCardName (Text.pack "Scryb Sprites"),
      -- Soundwave, Superior Captain's "create Laserbeak, a legendary 2/2 blue
      -- Robot artifact creature token".
      CardName.MkCardName (Text.pack "Laserbeak"),
      -- Soundwave, Superior Captain's "create Ravage, a legendary 3/3 black
      -- Robot artifact creature token".
      CardName.MkCardName (Text.pack "Ravage"),
      -- Ajani, Strength of the Pride's "a 2/2 white Cat Soldier creature token
      -- named Ajani's Pridemate".
      CardName.MkCardName (Text.pack "Ajani's Pridemate"),
      -- Dáin Ironfoot's "a colorless Equipment artifact token named Axe".
      CardName.MkCardName (Text.pack "Axe"),
      -- Nahiri, the Lithomancer's "a colorless Equipment artifact token named
      -- Stoneforged Blade".
      CardName.MkCardName (Text.pack "Stoneforged Blade"),
      -- Fire Navy Trebuchet's "a 2/1 colorless Construct artifact creature
      -- token with flying named Ballistic Boulder".
      CardName.MkCardName (Text.pack "Ballistic Boulder"),
      -- Pink Horror's "two 2/2 blue and red Demon Horror creature tokens named
      -- Blue Horror".
      CardName.MkCardName (Text.pack "Blue Horror"),
      -- Gemini Engine's "a colorless Construct artifact creature token named
      -- Twin that's attacking".
      CardName.MkCardName (Text.pack "Twin"),
      -- Balefang the Unslayable's "a tapped Baneslayer Angel token", its
      -- reminder text the token's whole card.
      CardName.MkCardName (Text.pack "Baneslayer Angel"),
      -- Kibo, Uktabi Prince's "a colorless artifact token named Banana".
      CardName.MkCardName (Text.pack "Banana"),
      -- CR 111.10d's predefined Walker (Hansk, Slayer Zealot).
      CardName.MkCardName (Text.pack "Walker"),
      -- Synthetic Ursine Rite's, whose card-authored name spells its own Bear
      -- subtype inside a longer word -- the CR 612.2 boundary case.
      CardName.MkCardName (Text.pack "Bearer of the Wilds"),
      -- Megaflora Jungle's "a 1/1 green Insect creature token with flying
      -- named Butterfly".
      CardName.MkCardName (Text.pack "Butterfly"),
      -- Command the Stage's "a 2/2 colorless Wizard Soldier creature token named
      -- Cadet".
      CardName.MkCardName (Text.pack "Cadet"),
      -- Tooth and Claw's "a 3/1 red Beast creature token named Carnivore".
      CardName.MkCardName (Text.pack "Carnivore"),
      -- Cloudseeder's "a 1/1 blue Faerie creature token named Cloud Sprite".
      CardName.MkCardName (Text.pack "Cloud Sprite"),
      -- Scriv, the Obligator's "a white Aura enchantment token named Contract".
      CardName.MkCardName (Text.pack "Contract"),
      -- CR 111.10j's Cursed Role (Spiteful Hexmage).
      CardName.MkCardName (Text.pack "Cursed"),
      -- Castle Doom's "a 3/3 colorless Robot Villain artifact creature token
      -- named Doombot".
      CardName.MkCardName (Text.pack "Doombot"),
      -- Tezzeret the Schemer's "a colorless artifact token named Etherium
      -- Cell".
      CardName.MkCardName (Text.pack "Etherium Cell"),
      -- Goldmeadow Lookout's "a 1/1 white Kithkin Soldier creature token named
      -- Goldmeadow Harrier".
      CardName.MkCardName (Text.pack "Goldmeadow Harrier"),
      -- Hornet Cannon's "a 1/1 colorless Insect artifact creature token with
      -- flying and haste named Hornet".
      CardName.MkCardName (Text.pack "Hornet"),
      -- Llanowar Mentor's "a 1/1 green Elf Druid creature token named Llanowar
      -- Elves".
      CardName.MkCardName (Text.pack "Llanowar Elves"),
      -- Overlord of the Hauntwoods's "a tapped colorless land token named
      -- Everywhere that is every basic land type".
      CardName.MkCardName (Text.pack "Everywhere"),
      -- Everquill Phoenix's "a red artifact token named Feather".
      CardName.MkCardName (Text.pack "Feather"),
      -- Skirk Ridge Exhumer's "a 1/1 black Zombie Goblin creature token named
      -- Festering Goblin".
      CardName.MkCardName (Text.pack "Festering Goblin"),
      -- Ginger, Queen of Sweets' "a Gingerbrute token", its reminder text the
      -- card Gingerbrute's.
      CardName.MkCardName (Text.pack "Gingerbrute"),
      -- Murmuration's "1/2 blue Bird creature token with flying named Storm
      -- Crow".
      CardName.MkCardName (Text.pack "Storm Crow"),
      -- Svella, Ice Shaper's "a colorless snow artifact token named Icy
      -- Manalith".
      CardName.MkCardName (Text.pack "Icy Manalith"),
      -- Kher Keep's "a 0/1 red Kobold creature token named Kobolds of Kher
      -- Keep".
      CardName.MkCardName (Text.pack "Kobolds of Kher Keep"),
      -- Koma, World-Eater's "3/3 blue Serpent creature tokens named Koma's Coil".
      CardName.MkCardName (Text.pack "Koma's Coil"),
      -- Goblin Kaboomist's "a colorless artifact token named Land Mine".
      CardName.MkCardName (Text.pack "Land Mine"),
      -- Rite of the Raging Storm's "a 5/1 red Elemental creature token named
      -- Lightning Rager".
      CardName.MkCardName (Text.pack "Lightning Rager"),
      -- Kwia Vigorbloom's "a colorless artifact token named Lotus".
      CardName.MkCardName (Text.pack "Lotus"),
      -- Roxanne, Starfall Savant's "a tapped colorless artifact token named
      -- The Rani's "a red Aura enchantment token named Mark of the Rani".
      CardName.MkCardName (Text.pack "Mark of the Rani"),
      -- Meteorite".
      CardName.MkCardName (Text.pack "Meteorite"),
      -- Mole Man, Moloid Master's "a 1/1 green Minion creature token named
      -- Moloid".
      CardName.MkCardName (Text.pack "Moloid"),
      -- Sliversmith's "a 1/1 colorless Sliver artifact creature token named
      -- Metallic Sliver".
      CardName.MkCardName (Text.pack "Metallic Sliver"),
      -- Boris Devilboon's "a 1/1 black and red Demon creature token named Minor
      -- Demon".
      CardName.MkCardName (Text.pack "Minor Demon"),
      -- CR 111.10k's Monster Role (Become Brutes).
      CardName.MkCardName (Text.pack "Monster"),
      -- Weapons Manufacturing's "a colorless artifact token named Munitions".
      CardName.MkCardName (Text.pack "Munitions"),
      -- Mutable Explorer's "a tapped Mutavault token", the card Mutavault's
      -- characteristics under its name.
      CardName.MkCardName (Text.pack "Mutavault"),
      CardName.MkCardName (Text.pack "Nalaar Aetherjet"),
      -- Gwyndala, the Progeny's "a colorless Equipment artifact token named
      -- Neuroflux Heirloom".
      CardName.MkCardName (Text.pack "Neuroflux Heirloom"),
      -- David and Carol Marcus, Creators' "a tapped Planet land token named New
      -- Planet".
      CardName.MkCardName (Text.pack "New Planet"),
      -- Yotia Declares War's "a 0/2 colorless Thopter artifact creature token
      -- with flying named Ornithopter".
      CardName.MkCardName (Text.pack "Ornithopter"),
      CardName.MkCardName (Text.pack "Rabid Sheep"),
      -- Dragonbroods' Relic's "a 4/4 Dragon creature token named Reliquary
      -- Dragon".
      CardName.MkCardName (Text.pack "Reliquary Dragon"),
      -- Replicating Ring's "eight colorless snow artifact tokens named
      -- Replicated Ring".
      CardName.MkCardName (Text.pack "Replicated Ring"),
      -- Toggo, Goblin Weaponsmith's "a colorless Equipment artifact token named
      -- Rock".
      CardName.MkCardName (Text.pack "Rock"),
      -- CR 111.10m's Royal Role (Besotted Knight).
      CardName.MkCardName (Text.pack "Royal"),
      -- Preston Garvey, Minuteman's "create a green Aura enchantment token named
      -- Settlement attached to up to one target land you control".
      CardName.MkCardName (Text.pack "Settlement"),
      -- CR 111.10n's Sorcerer Role (Living Lectern).
      CardName.MkCardName (Text.pack "Sorcerer"),
      -- Sparkspitter's "a 3/1 red Elemental creature token named Spark
      -- Elemental".
      CardName.MkCardName (Text.pack "Spark Elemental"),
      -- Stone-Giant of High Pass's "a 3/1 colorless Wall artifact creature token
      -- with defender named Stone Boulder".
      CardName.MkCardName (Text.pack "Stone Boulder"),
      -- U.S.Agent, John Walker's "a colorless Equipment artifact token named
      -- Sturdy Shield".
      CardName.MkCardName (Text.pack "Sturdy Shield"),
      -- Blacksmith's Talent's "a colorless Equipment artifact token named
      -- Sword".
      CardName.MkCardName (Text.pack "Sword"),
      -- Tombstone Stairwell's "a 2/2 black Zombie creature token with haste named
      -- Tombspawn".
      CardName.MkCardName (Text.pack "Tombspawn"),
      -- The Hive's "a 1/1 colorless Insect artifact creature token with flying
      -- named Wasp".
      CardName.MkCardName (Text.pack "Wasp"),
      -- Smoke Spirits' Aid's "a red Aura enchantment token named Smoke Blessing".
      CardName.MkCardName (Text.pack "Smoke Blessing"),
      -- CR 111.10p's Virtuous Role (Ellivere of the Wild Court).
      CardName.MkCardName (Text.pack "Virtuous"),
      -- CR 111.10q's Wicked Role (Witch's Mark, Twisted Fealty).
      CardName.MkCardName (Text.pack "Wicked"),
      -- Wall of Kelp's "a 0/1 blue Plant Wall creature token with defender named
      -- Kelp".
      CardName.MkCardName (Text.pack "Kelp"),
      -- Wirefly Hive's "a 2/2 colorless Insect artifact creature token with
      -- flying named Wirefly".
      CardName.MkCardName (Text.pack "Wirefly"),
      -- Master of the Hunt's "a 1/1 green Wolf creature token named Wolves of
      -- the Hunt".
      CardName.MkCardName (Text.pack "Wolves of the Hunt"),
      -- Jungle Patrol's "a 0/1 green Wall creature token with defender named
      -- Wood".
      CardName.MkCardName (Text.pack "Wood"),
      -- CR 111.10r's Young Hero Role (Cut In).
      CardName.MkCardName (Text.pack "Young Hero"),
      -- Lita, Mechanical Engineer's "a 5/5 colorless Vehicle artifact token named
      -- Zeppelin with flying and crew 3".
      CardName.MkCardName (Text.pack "Zeppelin"),
      -- Great Unclean One's and Nurgle's Rot's "a 1/3 black Demon creature token
      -- named Plaguebearer of Nurgle".
      CardName.MkCardName (Text.pack "Plaguebearer of Nurgle"),
      -- Ral and the Implicit Maze's "a Spellgorger Weird token", CR 111.11's
      -- token by name.
      CardName.MkCardName (Text.pack "Spellgorger Weird"),
      -- Moira Brown, Guide Author's "a colorless Book Equipment artifact token
      -- named Wasteland Survival Guide".
      CardName.MkCardName (Text.pack "Wasteland Survival Guide"),
      -- Farid, Enterprising Salvager's "a colorless artifact token named Scrap".
      CardName.MkCardName (Text.pack "Scrap"),
      -- Abby, Merciless Soldier's and Ellie, Brick Master's "1/1 black Fungus
      -- Zombie creature token named Cordyceps Infected".
      CardName.MkCardName (Text.pack "Cordyceps Infected"),
      -- Estrid, the Masked's "a white Aura enchantment token named Mask".
      CardName.MkCardName (Text.pack "Mask"),
      -- Zagorka, Mother of Sanctum's "a tapped land token named Sanctum".
      CardName.MkCardName (Text.pack "Sanctum")
    ]

tokenNameOffends :: Face.Face Card.Type.Card -> Bool
tokenNameOffends token
  | Set.member Supertype.Legendary (TypeLine.supertypes (Face.typeLine token)) = False
  | Set.member (Face.name token) namedTokens = False
  | otherwise =
      Foldable.notElem
        (CardName.unwrap $ Face.name token)
        (fmap (\ordering -> Text.unwords (ordering <> [Text.pack "Token"])) (List.permutations (fmap Subtype.subtypeWord (TypeLine.subtypes (Face.typeLine token)))))

-- CR 702.16h's "protection from each [characteristic]", which a card file writes
-- expanded, one Keyword.Protection per quality, and so carries no mark of: the
-- cards printing it, hand-kept for namedTokens' reason. Each must name every
-- quality of the domain.
protectionFromEach :: Set.Set CardName.CardName
protectionFromEach = Set.fromList (fmap (CardName.MkCardName . Text.pack) ["Akroma's Will", "Eldritch Immunity", "Etched Champion", "Favor of the Mighty", "Iridescent Angel", "Spectra Ward", "Sygg, Wanderbrine Shield"])

-- CR 702.16g's "protection from [A] and from [B]": the cards printing a list,
-- which any subset of the domain satisfies. Council Guardian's per-colour
-- grants, each gated on that colour's votes, are listed the same way, and so
-- are Akroma, Angel of Wrath Avatar's, two branches of a random group, and
-- Eight-and-a-Half-Tails Avatar's five, one drawn at random. Pristine Angel's
-- "from artifacts and from each color" is a list (CR 702.16g) whose second
-- member is a whole domain.
protectionListed :: Set.Set CardName.CardName
protectionListed = Set.fromList (fmap (CardName.MkCardName . Text.pack) ["Akroma, Angel of Fury", "Akroma, Angel of Wrath", "Akroma, Angel of Wrath Avatar", "Akroma's Memorial", "Animar, Soul of Elements", "Auriok Champion", "Blood Baron of Vizkopa", "Council Guardian", "Crown of Awe", "Dominaria's Judgment", "Eight-and-a-Half-Tails Avatar", "Great Sable Stag", "Grotesque Hybrid", "Mask of Law and Grace", "Masked Gorgon", "Mirran Crusader", "Mystic Crusader", "Oversoul of Dusk", "Paladin en-Vec", "Phyrexian Crusader", "Pristine Angel", "Questing Phelddagrif", "Sabertooth Nishoba", "Sanctifier en-Vec", "Shield of Duty and Reason", "Sphinx of the Steel Wind", "Stillmoon Cavalier", "Sword of Body and Mind", "Sword of Feast and Famine", "Sword of Fire and Ice", "Sword of Forge and Frontier", "Sword of Hearth and Home", "Sword of Light and Shadow", "Sword of Once and Future", "Sword of Sinew and Steel", "Sword of Truth and Justice", "Sword of War and Peace", "Sword of Wealth and Power", "Ureni, the Song Unending"])

-- The qualities of each protection group a face prints: its own keywords, each
-- static ability's grants, and every grant its resolution effects make.
protectionGroups :: Face.Face Card.Type.Card -> [[Filter.Type.Filter Keyword.Keyword]]
protectionGroups face =
  let qualities keywords = do
        Keyword.Protection protection <- keywords
        pure (Protection.quality protection)
      granted modification = case modification of
        Modification.GainKeyword keyword -> Just keyword
        _ -> Nothing
      grantedBy effect = case effect of
        Effect.ModifyTarget modifyTarget -> Maybe.maybeToList (granted (ModifyTarget.modification modifyTarget))
        _ -> []
   in qualities (Map.keys (Face.keywords face))
        : qualities (Foldable.concatMap grantedBy (cardResolutionEffects face))
        : fmap (qualities . Maybe.mapMaybe granted . NonEmpty.toList . StaticAbility.modifications) (Face.staticAbilities face)

-- Each fixed domain of CR 702.16h a group names two or more qualities of --
-- CR 105.1's colours, CR 205.2a's card types -- and whether it names them all.
protectionDomains :: [Filter.Type.Filter Keyword.Keyword] -> [(String, Bool)]
protectionDomains qualities =
  let unwritten quality = case quality of
        Filter.Type.Unwritten nested -> nested
        _ -> quality
      domain :: (Bounded a, Enum a, Ord a) => String -> [a] -> Maybe (String, Bool)
      domain label named =
        let size = Set.size (Set.fromList named)
         in if size < 2 then Nothing else Just (label, size == Foldable.length (universe named))
      universe :: (Bounded a, Enum a) => [a] -> [a]
      universe _ = [minBound .. maxBound]
   in Maybe.catMaybes
        [ domain
            "color"
            ( do
                Filter.Type.HasColor color <- fmap unwritten qualities
                pure color
            ),
          domain
            "card type"
            ( do
                Filter.Type.HasCardType cardType <- fmap unwritten qualities
                pure cardType
            )
        ]

-- What a face owes CR 702.16g and 702.16h: a group from one domain is
-- classified, and a "from each" group is the whole domain, each quality under
-- Filter.Unwritten since the card writes no word a CR 612.2 text change could
-- swap.
protectionOffences :: Face.Face Card.Type.Card -> [String]
protectionOffences face =
  let isUnwritten quality = case quality of
        Filter.Type.Unwritten _ -> True
        _ -> False
      judge (label, complete)
        | Set.member (Face.name face) protectionFromEach =
            Monad.guard (not complete) *> ["protection from each " <> label <> " misses one"]
        | Set.member (Face.name face) protectionListed = []
        | otherwise = ["protection from two or more of one " <> label <> " is in neither protectionFromEach nor protectionListed"]
   in Foldable.concatMap judge (Foldable.concatMap protectionDomains (protectionGroups face))
        <> fmap (const "protection from each holds a written quality") (Foldable.concatMap (filter (\quality -> Set.member (Face.name face) protectionFromEach && not (isUnwritten quality))) (protectionGroups face))

-- Every Filter a keyword carries: CR 702.29e's typecycling predicate, CR
-- 702.14c's landwalk criterion, plus the components of any Cost a keyword names
-- (CR 702.29a cycling, 702.34a flashback, 702.42a entwine), since
-- CostComponent.Sacrifice carries one.
--
-- The exhaustiveness guard that protects the Filter traversal is on the FILTER
-- case, not on this one, so a keyword that grows a Filter payload compiles here
-- silently and drops it -- which is exactly what happened when landwalk's
-- Subtype became a Filter (#499). A new Filter-bearing keyword needs its arm
-- added here by hand.
-- The Filter positions an entry rider has: the counter KINDS it is keyed by (CR
-- 122.1b's keyword counter carries a whole Keyword), each kind's entrant gate and
-- the tapped one (CR 614.12), the COUNTS it holds (CR 122.6, each a Quantity, which may carry a
-- Count whose Filter is card text), and the host filter CR 303.4f's choice is
-- narrowed by, under the framing the carrying arm's reader earns it.
-- One function so the effect arms that carry a rider cannot sweep different
-- halves of it.
riderFilters :: Framing -> EntryRiders.EntryRiders Quantity.Type.Quantity (GrantedAbility.GrantedAbility Card.Type.Card) -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
riderFilters hostFraming riders =
  let hostFilters host = case host of
        EntryHost.Specified _ -> []
        EntryHost.Chosen _ _ f -> [(hostFraming, f)]
   in Foldable.concatMap (counterKindFilters . EntryCounter.kind) (Map.keys (EntryRiders.counters riders))
        <> Foldable.concatMap (foldMap (\f -> [(Unframed, f)]) . EntryCounter.onlyIf) (Map.keys (EntryRiders.counters riders))
        <> foldMap (\f -> [(Unframed, f)]) (EntryRiders.tappedIf riders)
        <> Foldable.concatMap quantityFilters (Map.elems (EntryRiders.counters riders))
        -- CR 611.2e's effects, ModifyTarget's modification read.
        <> foldMap (modificationFilters Unframed) (EntryRiders.characteristics riders)
        -- CR 303.4f's narrowing of the host choice (EntryHost.Chosen).
        <> foldMap hostFilters (EntryRiders.attachedTo riders)

-- Both Filter positions a CR 614.1c counter row has: the KINDS it is keyed by
-- (CR 122.1b's keyword counter carries a whole Keyword) and the COUNTS it holds
-- (each a Quantity, which may carry a Count whose Filter is card text).
-- riderFilters' two, over the payload entryRewriteFilters and
-- turnUpRewriteFilters share -- one function so the two rewrites that carry it
-- cannot sweep different halves.
withCountersFilters :: WithCounters.WithCounters -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
withCountersFilters w =
  Foldable.concatMap counterKindFilters (Map.keys (WithCounters.counters w))
    <> Foldable.concatMap quantityFilters (Map.elems (WithCounters.counters w))

-- Both Filter positions a CR 118.12 gate has: the COST the payer is offered,
-- whose components carry card text (Lithophage's "unless you sacrifice a
-- Mountain"), and the "for each" MULTIPLIER, a Quantity whose Counts and counter
-- kinds are card text too (Rakshasa's Disdain's graveyard). One function for the
-- same reason riderFilters is one -- the two halves of a gate must not be swept
-- apart.
--
-- The COST half is SlotPoolFramed: Parun.Engine.Resolve.Effect.payGatePaidBy
-- measures and pays it with the resolving object's slots (Cost.canPayReading,
-- Cost.payReading), the map Cost.announcedSlots hands an announced cost, so
-- Filter.IsBound there reads them -- Calim, Djinn Emperor's "two other cards
-- named Calim". It was SlotlessCostFramed while the gate read no slots (#2881).
--
-- The MULTIPLIER half is left as quantityFilters tags it, which is Unframed for
-- an ordinary Count and KeywordFramed for a CR 122.1b keyword counter. Unframed
-- is the honest promise there: payGatePaidBy
-- evaluates the multiplier against Resolve.Slots.effectContext, which carries the
-- resolution's slots.
payGateFilters :: PayGate.PayGate -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
payGateFilters gate =
  fmap ((,) SlotPoolFramed) (Foldable.concatMap costFilters (CostChoice.unwrap (PayGate.cost gate)))
    <> Foldable.concatMap quantityFilters (Maybe.maybeToList (PayGate.perEach gate))
    <> frame ResolutionAmountFramed (foldMap quantityFilters (foldMap Children.gateXQuantities (PayGate.x gate)))

-- CR 122.1b: the one counter kind with a Filter under it, since it carries a
-- whole Keyword. Exhaustive so a new kind with a payload breaks this build.
--
-- EVERY card-authored CounterKind position goes through this, and the list is
-- greppable rather than asserted: `counterKindFilters` above the effect
-- traversals, plus riderFilters and withCountersFilters, is the whole of the
-- positions that name a KIND; see #2728. The positions that name a NUMBER reach
-- it through quantityKindFilters instead, and every traversal that reaches a
-- Quantity goes through quantityFilters to get there -- CR 118.12's gate
-- multiplier among them (payGateFilters, #2876); see #2740.
--
-- Tagged pairs and not bare Filters, so that CR 122.1b's keyword counter carries
-- KeywordFramed out through every quoting position rather than inheriting the
-- promise of whichever one quoted it -- `frame` below fills in only the
-- positions still Unframed.
-- counterKindFilters over the kind a removal names, where it names one.
whichCountersFilters :: WhichCounters.WhichCounters Keyword.Keyword -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
whichCountersFilters which = case which of
  WhichCounters.OfKind kind -> counterKindFilters kind
  WhichCounters.OfAnyKind -> []

-- counterKindFilters over the kind a picked act puts, where it puts one.
pickedActFilters :: PickedAct.PickedAct -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
pickedActFilters act = case act of
  PickedAct.Caused _ -> []
  PickedAct.AttachTo _ -> []
  PickedAct.AttachSource -> []
  PickedAct.PutCounter kind -> counterKindFilters kind
  PickedAct.PutOntoBattlefield -> []

counterKindFilters :: CounterKind.CounterKind Keyword.Keyword -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
counterKindFilters kind = case kind of
  CounterKind.Keyword keyword -> keywordFilters keyword
  CounterKind.PlusOnePlusOne -> []
  CounterKind.MinusOneMinusOne -> []
  CounterKind.Loyalty -> []
  CounterKind.Lore -> []
  CounterKind.Defense -> []
  CounterKind.Time -> []
  CounterKind.Fade -> []
  CounterKind.Age -> []
  CounterKind.Shield -> []
  CounterKind.Finality -> []
  CounterKind.Stun -> []
  CounterKind.Level -> []
  CounterKind.Hone -> []
  CounterKind.UnsafePowerToughness _ _ -> []
  CounterKind.Named _ -> []

-- A keyword's own Filters, tagged. Almost all of them are KeywordFramed, whose
-- argument is that no evaluator of a keyword payload supplies a slot-carrying
-- Context; CR 702.6c's equip quality is the exception, because rule 702.6a's
-- minted ability carries it into a TARGET SLOT -- see MintedTargetSlot.
--
-- The exception is drawn HERE rather than inside keywordPayloadFilters below, so
-- that walk stays a bare list and stays the exhaustive one: a Keyword
-- constructor added without an arm there fails to compile, where this selector's
-- fallthrough decides only a FRAMING and answers KeywordFramed for it. A new
-- rule-702 keyword that transplanted its payload into a minted slot the way
-- equip does would owe an arm here, and nothing but this comment says so.
designatorFilters :: KeywordDesignator.KeywordDesignator Keyword.Keyword -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
designatorFilters designator = case designator of
  KeywordDesignator.OfKeyword keyword -> keywordFilters keyword
  KeywordDesignator.OfInstance keyword _ -> keywordFilters keyword
  KeywordDesignator.OfFamily _ -> []
  KeywordDesignator.Printed _ -> []

keywordFilters :: Keyword.Keyword -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
keywordFilters keyword = case keyword of
  Keyword.Equip (Equip.MkEquip cost choices _ mQuality _ _) -> keywordFramed (foldMap costFilters (cost : Foldable.concatMap NonEmpty.toList choices)) <> mintedTargetSlot (Maybe.maybeToList mQuality)
  _ -> keywordFramed (keywordPayloadFilters keyword)

-- The Filters a keyword's N carries: a tally's, and a keyword counter's.
keywordCountFilters :: KeywordCount.KeywordCount Keyword.Keyword -> [Filter.Type.Filter Keyword.Keyword]
keywordCountFilters n = case n of
  KeywordCount.Tally tally -> [KeywordTally.filter tally]
  KeywordCount.Fixed _ -> []
  KeywordCount.Power -> []
  KeywordCount.PlayerCounters _ -> []
  KeywordCount.LifeTotal _ -> []
  KeywordCount.ObjectCounters kind -> fmap snd (counterKindFilters kind)

keywordPayloadFilters :: Keyword.Keyword -> [Filter.Type.Filter Keyword.Keyword]
keywordPayloadFilters keyword = case keyword of
  Keyword.Cycling (Cycling.MkCycling cost mFilter) -> costFilters cost <> Maybe.maybeToList mFilter
  Keyword.Flashback cost -> costFilters cost
  -- CR 702.138a: the escape cost, flashback's shape -- its "exile N other cards
  -- from your graveyard" component carries the Filter that names them.
  Keyword.Escape cost -> costFilters cost
  -- CR 702.74a: the evoke cost, flashback's shape.
  Keyword.Evoke cost -> costFilters cost
  -- CR 702.109a and CR 702.152a: the dash and blitz costs, flashback's shape.
  Keyword.Dash cost -> costFilters cost
  Keyword.Blitz cost -> costFilters cost
  Keyword.Warp cost -> costFilters cost
  -- CR 702.148a and CR 702.96a: the cleave and overload costs, flashback's
  -- shape.
  Keyword.Cleave cost -> costFilters cost
  Keyword.Overload cost -> costFilters cost
  Keyword.Awaken cost -> costFilters cost
  -- CR 702.119a: the emerge cost, flashback's shape, plus CR 702.119b's quality
  -- beside it, Cycling's shape. The sacrifice the rule states is appended at the
  -- offer (Parun.Engine.Cost.candidateCostsGiven) and is not part of the payload.
  Keyword.Emerge (Emerge.MkEmerge cost mFilter) -> costFilters cost <> Maybe.maybeToList mFilter
  -- CR 702.188a and CR 702.190a: the web-slinging and sneak costs, flashback's
  -- shape. The return each rule states is appended at the offer
  -- (Parun.Engine.Keyword.plainAlternativeCosts) and is not part of the payload.
  Keyword.WebSlinging cost -> costFilters cost
  Keyword.Sneak cost -> costFilters cost
  -- CR 702.117a and CR 702.137a: the surge and spectacle costs, flashback's shape.
  Keyword.Surge cost -> costFilters cost
  Keyword.Spectacle cost -> costFilters cost
  -- CR 702.76a and CR 702.173a: the prowl and freerunning costs, flashback's shape.
  Keyword.Prowl cost -> costFilters cost
  Keyword.Freerunning cost -> costFilters cost
  Keyword.Impending (Impending.MkImpending _ cost) -> costFilters cost
  -- CR 702.103a: the bestow cost, whose components may hold a Filter exactly as
  -- flashback's may.
  Keyword.Bestow cost -> costFilters cost
  -- CR 702.140a: the mutate cost, bestow's shape. The target slot rule 702.140a
  -- adds is the RULE's (Parun.Engine.Keyword.mutateTarget) rather than a payload
  -- here, so nothing else on this arm reaches a Filter.
  Keyword.Mutate cost -> costFilters cost
  -- CR 702.162a: the more than meets the eye cost, whose components may hold a
  -- Filter exactly as flashback's and bestow's may.
  Keyword.MoreThanMeetsTheEye cost -> costFilters cost
  Keyword.Kicker cost -> costFilters cost
  Keyword.Multikicker cost -> costFilters cost
  Keyword.StickerKicker cost -> costFilters cost
  -- CR 702.156a names no quality: the counter kind and the threshold are the
  -- rule's own nouns, so neither reaches a Filter.
  Keyword.Ravenous -> []
  -- CR 702.157a and CR 702.175a: the squad and offspring costs, kicker's shape.
  Keyword.Squad cost -> costFilters cost
  Keyword.Offspring cost -> costFilters cost
  -- CR 702.174a: the [something], which carries no Filter.
  Keyword.Gift _ -> []
  -- CR 702.56a: the replicate cost, kicker's shape.
  Keyword.Replicate cost -> costFilters cost
  Keyword.Recover cost -> costFilters cost
  Keyword.Entwine cost -> costFilters cost
  -- CR 702.120a: the escalate cost, whose components may hold a Filter exactly as
  -- entwine's may.
  Keyword.Escalate cost -> costFilters cost
  -- CR 702.27a: the buyback cost, whose components may hold a Filter exactly as
  -- kicker's and entwine's may.
  Keyword.Buyback cost -> costFilters cost
  -- CR 702.170a: the plot cost, whose components may hold a Filter exactly as
  -- flashback's and entwine's may.
  Keyword.Plot cost -> costFilters cost
  -- CR 702.168a: the disguise cost, reached the same way as morph's below.
  Keyword.Disguise cost -> costFilters cost
  -- CR 702.143a: the foretell cost, reached the same way. A cost read off the
  -- card's own mana cost names no Filter.
  Keyword.Foretell (KeywordCost.Stated cost) -> costFilters cost
  Keyword.Foretell (KeywordCost.ManaCostReducedBy _) -> []
  -- CR 702.62a: the suspend cost, reached the same way; its N is a number. A
  -- granted suspend has no cost.
  Keyword.Suspend (Just (Suspend.MkSuspend _ cost)) -> costFilters cost
  Keyword.Suspend Nothing -> []
  -- CR 702.139a's condition, which is a Filter rather than a Cost. KeywordFramed
  -- like the rest: Parun.Engine.Companion.fulfilled matches it against a printed
  -- face through a bare Context, so no slot is in scope.
  Keyword.Companion (CompanionCondition.EachCard predicate) -> [predicate]
  Keyword.Companion (CompanionCondition.CardsOverMinimum _) -> []
  Keyword.Companion (CompanionCondition.DifferentNames predicate) -> [predicate]
  Keyword.Companion (CompanionCondition.SharedCardType predicate) -> [predicate]
  -- CR 702.21a's cost, and rule 702.21b's perEach as mobilize's N.
  Keyword.Ward w -> Foldable.concatMap costFilters (Ward.cost w) <> foldMap keywordCountFilters (Ward.perEach w)
  -- CR 702.94a's payload is a Cost too, so its filters are reached the same way.
  Keyword.Miracle (KeywordCost.Stated cost) -> costFilters cost
  Keyword.Miracle (KeywordCost.ManaCostReducedBy _) -> []
  -- CR 702.37a: the morph cost, whose components may hold a Filter exactly as
  -- flashback's and entwine's may.
  Keyword.Morph (Morph.MkMorph cost _) -> costFilters cost
  -- CR 702.22: plain banding names no quality, so it filters nothing.
  Keyword.Banding -> []
  -- CR 702.22b's quality.
  Keyword.BandsWithOther quality -> [quality]
  -- CR 702.26a: phasing names no quality -- who phases is "the permanents that
  -- player controls", written into the CR 502.1 turn-based action rather than
  -- into the keyword.
  Keyword.Phasing -> []
  -- CR 702.28b names no quality: the only thing it asks about a blocker is
  -- whether it has shadow too.
  Keyword.Shadow -> []
  -- CR 702.31b names no quality either: the only thing it asks about a blocker is
  -- whether it has horsemanship too.
  Keyword.Horsemanship -> []
  -- CR 702.118b names no quality either: the comparison is against the skulking
  -- creature's own power, written into the rule rather than into the keyword.
  Keyword.Skulk -> []
  Keyword.SpaceSculptor -> []
  -- CR 702.124h, CR 702.124i, CR 702.124k and CR 702.124m name no quality
  -- either: all four are read before the game begins, by
  -- Parun.Engine.Commander.designations, and mint no Filter at all.
  Keyword.Partner -> []
  Keyword.PartnerText _ -> []
  Keyword.ChooseABackground -> []
  Keyword.DoctorsCompanion -> []
  -- CR 702.124j's payload is a card NAME, not a quality: the Filter.HasName its
  -- minted ability carries is the engine's, never a card's.
  Keyword.PartnerWith _ -> []
  -- CR 702.121a names no quality: the bonus is computed from the combat record
  -- by the ability Parun.Engine.Keyword mints, not from anything the card prints.
  Keyword.Melee -> []
  -- CR 702.23a's payload is a NUMBER, not a quality: the Filter its minted
  -- ability carries is the engine's, never a card's.
  Keyword.Rampage _ -> []
  -- CR 702.25a is payload-free: the Filter its minted ability carries is the
  -- ENGINE's, never a card's.
  Keyword.Flanking -> []
  -- CR 702.127a names no quality: which zone an aftermath half may be cast from is
  -- written into the rule, not into the keyword.
  Keyword.Aftermath -> []
  -- CR 702.133a names no quality either: both the zone and the discard are the
  -- rule's own words, so the card supplies nothing to filter over.
  Keyword.JumpStart -> []
  -- CR 702.130a names no quality either: "defending player loses N life" is
  -- written into the ability Parun.Engine.Keyword mints, not into the keyword.
  Keyword.Afflict _ -> []
  Keyword.Deathtouch -> []
  Keyword.Defender -> []
  Keyword.DoubleStrike -> []
  -- CR 702.6a's payload carries a COST, level up's and outlast's shape below, so
  -- its Filters are its components'. The "target creature you control" filter
  -- its minted ability carries is the ENGINE's, never a card's.
  --
  -- The COST HALF ONLY. CR 702.6c's quality is a card's Filter too, but it is
  -- not KeywordFramed and so is handed out by keywordFilters above rather than
  -- here; repeating it in this arm would report it twice.
  Keyword.Equip (Equip.MkEquip cost choices _ _ _ _) -> foldMap costFilters (cost : Foldable.concatMap NonEmpty.toList choices)
  -- CR 702.67a's payload is equip's, and so is this: the "target land you
  -- control" filter its minted ability carries is the ENGINE's, never a card's.
  Keyword.Fortify cost -> costFilters cost
  Keyword.AuraSwap cost -> costFilters cost
  -- CR 702.49a carries a whole Cost, so a Filter inside it is the card's. The
  -- "unblocked attacking creature you control" filter its minted ability carries
  -- is the ENGINE's, never a card's.
  Keyword.Ninjutsu (Ninjutsu.MkNinjutsu cost _) -> costFilters cost
  -- CR 702.24a carries a whole Cost, so a Filter inside it is the card's.
  Keyword.CumulativeUpkeep cost -> costFilters cost
  Keyword.Echo (Echo.MkEcho cost definedX) -> costFilters cost <> foldMap keywordCountFilters definedX
  Keyword.FirstStrike -> []
  -- CR 702.8a: flash is a static ability with no payload -- it changes WHEN the
  -- card may be cast, and names nothing to filter.
  Keyword.Flash -> []
  Keyword.Flying -> []
  Keyword.Haste -> []
  -- CR 702.11d's "[quality]", which the variant carries and rule 702.11b's plain
  -- hexproof does not.
  Keyword.Hexproof quality -> Maybe.maybeToList quality
  Keyword.Indestructible -> []
  -- CR 702.14c's criterion, which is a Filter since #499.
  Keyword.Landwalk criterion -> [criterion]
  -- CR 702.15a: lifelink is a static ability with no payload -- its rider rides
  -- the damage event, not the keyword.
  Keyword.Lifelink -> []
  Keyword.LivingMetal -> []
  -- CR 702.16a's "[quality]", which every protection ability states, and CR
  -- 702.16n's exception, which Spectra Ward and White Ward state.
  Keyword.Protection protection -> Protection.quality protection : Maybe.maybeToList (Protection.spares protection)
  Keyword.Reach -> []
  Keyword.Shroud -> []
  Keyword.Trample -> []
  Keyword.TrampleOverPlaneswalkers -> []
  Keyword.Vigilance -> []
  Keyword.Fear -> []
  -- CR 702.13b names no quality either: the colours a blocker may have are the
  -- ATTACKER's own, read off the projection at declare blockers rather than
  -- written into the keyword.
  Keyword.Intimidate -> []
  Keyword.Poisonous _ -> []
  Keyword.Champion quality -> [quality]
  Keyword.Offering quality -> [quality]
  -- CR 702.45a names no quality either: the "+N/+N" and the two combat events
  -- are written into the abilities Parun.Engine.Keyword mints, not into the
  -- keyword.
  Keyword.Bushido n -> keywordCountFilters n
  -- CR 702.46a names no quality either: "Spirit card with mana value N or less"
  -- is written into the ability Parun.Engine.Keyword mints, not into the keyword.
  Keyword.Soulshift n -> keywordCountFilters n
  Keyword.Dredge _ -> []
  -- CR 702.54a names no quality either: "an opponent" is a player and the +1/+1
  -- counters are the rule's own noun, so neither reaches a Filter.
  Keyword.Bloodthirst _ -> []
  Keyword.Tribute _ -> []
  -- CR 702.55a names no quality either: its minted ability's bare "target
  -- creature" pool carries no Filter at all.
  Keyword.Haunt -> []
  -- CR 702.61a names no quality: the sentence speaks about what OTHER players
  -- may do, and "mana ability" is CR 605.1a's classification rather than a
  -- Filter.
  Keyword.SplitSecond -> []
  -- CR 702.75a names no quality either: "the top N cards of your library" is a
  -- position and a count, and both are written into the ability
  -- Parun.Engine.Keyword.hideaway mints.
  Keyword.Hideaway _ -> []
  -- CR 702.77a's cost can carry one, as cycling's can; its N and "target
  -- creature" are written into the ability Parun.Engine.Keyword mints.
  Keyword.Reinforce (Reinforce.MkReinforce _ cost) -> costFilters cost
  -- CR 702.85a names no quality: the nonland-card filter its minted ability
  -- carries is written in Parun.Engine.Keyword, not into the keyword.
  Keyword.Cascade -> []
  -- CR 702.60a names no quality either: its N is a count, and the same-name
  -- filter its minted ability carries reads the SOURCE's own name.
  Keyword.Ripple _ -> []
  -- CR 702.40a names no quality: its count is written into the minted ability.
  Keyword.Storm -> []
  -- CR 702.69a names none either, for the arm above's reason.
  Keyword.Gravestorm -> []
  -- CR 702.78a names its creatures in the rulebook rather than on the card, so
  -- the Filter is in the cost Parun.Engine.Keyword.conspireCost mints.
  Keyword.Conspire -> []
  -- CR 702.153a names its creature in the rulebook rather than on the card, so
  -- the Filter is in the cost Parun.Engine.Keyword.casualtyCost mints.
  Keyword.Casualty _ -> []
  -- CR 702.166a and CR 702.194a: neither payload is a Filter -- bargain has none
  -- and teamwork's is an N -- the permanents they name living in the costs
  -- Parun.Engine.Keyword mints.
  Keyword.Bargain -> []
  Keyword.Teamwork _ -> []
  -- CR 702.86a names no quality either: "N permanents" is written into the
  -- ability Parun.Engine.Keyword mints, not into the keyword.
  Keyword.Annihilator n -> keywordCountFilters n
  -- CR 702.181a's and CR 702.189a's N is a count whose Filter the card may
  -- write (Avenger of the Fallen's creature cards); the Warrior token and the
  -- {R} are written into the abilities Parun.Engine.Keyword mints.
  Keyword.Mobilize n -> keywordCountFilters n
  Keyword.Firebending n -> keywordCountFilters n
  -- CR 702.91a: battle cry names no quality either -- the "each other attacking
  -- creature" set is written into the ability Parun.Engine.Keyword mints, not
  -- into the keyword.
  Keyword.BattleCry -> []
  -- CR 702.107a's payload is a COST, and a cost's Filters are its components'.
  Keyword.LevelUp cost -> costFilters cost
  Keyword.Unearth cost -> costFilters cost
  Keyword.Embalm cost -> costFilters cost
  Keyword.Eternalize cost -> costFilters cost
  Keyword.Outlast cost -> costFilters cost
  -- CR 702.108a, CR 702.101a and CR 702.191a name no quality either: the payload
  -- and the spell condition are written into the ability Parun.Engine.Keyword
  -- mints, not into the keyword.
  Keyword.Prowess -> []
  Keyword.Extort -> []
  Keyword.Increment -> []
  Keyword.Infect -> []
  -- CR 702.80a names no quality either: what it changes is where damage goes.
  Keyword.Wither -> []
  -- CR 702.82c's [quality] IS a card-written Filter (Caprichrome's artifacts).
  -- Rule 702.82a's bare "creatures" is Nothing here and written into the row
  -- Parun.Engine.Keyword mints instead.
  Keyword.Devour devour -> Maybe.maybeToList (Devour.quality devour)
  Keyword.Amplify _ -> []
  -- CR 702.83a names no quality: "a creature you control" is written into the
  -- ability Parun.Engine.Keyword mints, not into the keyword.
  Keyword.Exalted -> []
  Keyword.LivingWeapon -> []
  Keyword.ForMirrodin -> []
  Keyword.JobSelect -> []
  Keyword.Spree -> []
  Keyword.Tiered -> []
  -- CR 702.134a is payload-free too: the Filter its minted ability carries -- the
  -- target slot's -- is the ENGINE's, never a card's.
  Keyword.Mentor -> []
  -- CR 702.135a's payload is a count. The token its minted ability creates
  -- carries no Filter either.
  Keyword.Afterlife _ -> []
  Keyword.Provoke -> []
  Keyword.Menace -> []
  Keyword.Renown _ -> []
  Keyword.Changeling -> []
  Keyword.Devoid -> []
  -- CR 702.115a names no quality: which card moves and where it goes are the
  -- rule's own words, written into the ability Parun.Engine.Keyword mints.
  Keyword.Ingest -> []
  Keyword.Myriad -> []
  -- CR 702.122a's payload is a threshold, not a Filter: the criterion the crew
  -- ability is built with lives in Parun.Engine.Keyword and is not card data.
  Keyword.Crew _ -> []
  Keyword.Saddle _ -> []
  -- CR 702.123a's payload is a count. Neither the counters its minted ability
  -- puts on nor the Servo token it creates carries a Filter.
  Keyword.Fabricate _ -> []
  Keyword.Riot -> []
  -- CR 702.98a names no quality either: the +1/+1 counter its minted replacement
  -- places and the Filter its minted combat restriction carries are written in
  -- Parun.Engine.Keyword, not into the keyword.
  Keyword.Unleash -> []
  -- CR 702.147a names no quality either: the Filter its minted combat
  -- restriction carries is written in Parun.Engine.Keyword, not into the keyword.
  Keyword.Decayed -> []
  Keyword.Demonstrate -> []
  Keyword.Daybound -> []
  Keyword.Nightbound -> []
  Keyword.Compleated -> []
  -- CR 702.151a's payload is equip's: a COST, whose Filters are its components'.
  -- The "another target creature you control" filter its minted ability carries
  -- is the ENGINE's, never a card's.
  Keyword.Reconfigure costs -> foldMap costFilters costs
  Keyword.ReadAhead -> []
  Keyword.BedtimeStory -> []
  Keyword.Training -> []
  -- CR 702.100a is payload-free: the Filter its minted ability carries -- the
  -- entering creature's -- is the ENGINE's, never a card's.
  Keyword.Evolve -> []
  Keyword.Exploit -> []
  -- CR 702.105a is payload-free too, and names no quality at all: what its minted
  -- ability compares is life totals, which no Filter reaches.
  Keyword.Dethrone -> []
  Keyword.HiddenAgenda -> []
  Keyword.DoubleAgenda -> []
  -- CR 702.102a is payload-free: the permission names no quality, and the halves
  -- it fuses are the CARD's own faces rather than anything this value carries.
  Keyword.Fuse -> []
  -- CR 702.131b and CR 702.195a are payload-free: what each names is a count of
  -- permanents the rules state, which no Filter this value carries reaches.
  Keyword.Ascend -> []
  Keyword.Storied -> []
  -- CR 702.132a is payload-free: what it names is the generic mana in the
  -- spell's own total cost, which no Filter this value carries reaches.
  Keyword.Assist -> []
  -- CR 702.177a is payload-free: the rider it adds is the rules', and the ability
  -- it modifies is the CARD's own, so any Filter in it is swept there.
  Keyword.Exhaust -> []
  -- CR 702.142a is payload-free for rule 702.177a's reason: the two riders it
  -- adds are the rules', and the ability it modifies is the CARD's own.
  Keyword.Boast -> []
  -- CR 702.57a is payload-free for the same reason: the ability is the CARD's.
  Keyword.Forecast -> []
  -- CR 702.193a is payload-free for exhaust's reason: the ability is the CARD's.
  Keyword.PowerUp -> []
  -- CR 717.2's payload is a level; the ability it indicates is the CARD's.
  Keyword.ClassLevel _ -> []
  Keyword.StartYourEngines -> []
  -- CR 701.43d's linked trigger is the CARD's own TriggeredAbility, swept
  -- there; the Filter here is the offer's gate.
  Keyword.Exert exert -> Maybe.maybeToList (Exert.gate exert)
  Keyword.Enlist -> []
  -- CR 702.43a names no quality: the +1/+1 counters and the "target artifact
  -- creature" are written into the replacement effect and the ability
  -- Parun.Engine.Keyword mints, not into the keyword.
  Keyword.Modular _ -> []
  -- CR 702.44a names no quality either: the counter kinds are the rule's own and
  -- the count is the entering object's mana record, neither of them a Filter.
  Keyword.Sunburst -> []
  -- CR 702.79a and CR 702.93a name no quality either: the counter kind and the
  -- "if" clause are written into the abilities Parun.Engine.Keyword mints.
  Keyword.Persist -> []
  Keyword.Undying -> []
  Keyword.Soulbond -> []
  -- CR 702.63a names no quality: the time counters and the upkeep are written
  -- into the replacement effect and the two abilities Parun.Engine.Keyword mints,
  -- not into the keyword.
  Keyword.Vanishing _ -> []
  -- CR 702.32a names no quality either, for rule 702.63a's reason above: the fade
  -- counters and the upkeep are in what Parun.Engine.Keyword mints.
  Keyword.Fading _ -> []
  -- CR 702.68a names no quality: the payload is a NUMBER, and the +N/+0 is
  -- written into the ability Parun.Engine.Keyword.frenzy mints.
  Keyword.Frenzy _ -> []
  -- CR 702.58a and CR 702.64a name no quality either, for the arm above's reason:
  -- each payload is a NUMBER, and what it counts is written into what
  -- Parun.Engine.Keyword mints.
  Keyword.Graft _ -> []
  Keyword.Absorb _ -> []
  -- CR 719.1's inset frame is a mana cost and a printed box; neither reaches a
  -- Filter, and rule 702.160a's ability names no quality.
  Keyword.Prototype _ -> []
  Keyword.Toxic _ -> []
  -- The keywords printed above the backup line are card text like any other.
  Keyword.Backup b -> Foldable.concatMap keywordPayloadFilters (Set.toList (Backup.printedAbove b))
  -- CR 702.184a is payload-free: the "another untapped creature you control" the
  -- cost taps is written into the ability Parun.Engine.Keyword.station mints, not
  -- into the keyword.
  Keyword.Station -> []
  Keyword.UmbraArmor -> []
  Keyword.Epic -> []
  Keyword.Paradigm -> []
  Keyword.Cipher -> []
  Keyword.Convoke -> []
  Keyword.Delve -> []
  Keyword.Improvise -> []
  -- CR 702.41a's [text], which is a Filter rather than a Cost. KeywordFramed like
  -- the rest: Parun.Engine.Keyword.selfCostReductionsFor drops it into a Count over
  -- the battlefield, which Parun.Engine.Cost.selfReductions evaluates through a
  -- bare Context, so no slot is in scope.
  Keyword.Affinity quality -> [quality]
  -- CR 702.125a names no quality: the opponents it counts are written into the
  -- reduction Parun.Engine.Keyword.selfCostReductionsFor mints.
  Keyword.Undaunted -> []
  -- CR 702.81a names no quality the CARD supplies: the land its discard names is
  -- the rule's own word, written into the criterion
  -- Parun.Engine.Cost.candidateCostsGiven mints.
  Keyword.Retrace -> []
  -- CR 702.187b's payload is a whole Cost, flashback's shape, and CR 702.187c's is none.
  Keyword.Mayhem cost -> foldMap costFilters cost
  -- CR 702.35a's stated payload is a whole Cost, mayhem's shape; the card's own
  -- mana cost carries no filter.
  Keyword.Madness (KeywordCost.Stated cost) -> costFilters cost
  Keyword.Madness (KeywordCost.ManaCostReducedBy _) -> []
  -- CR 702.88a carries no payload, retrace's position.
  Keyword.Rebound -> []
  -- CR 702.97a's and CR 702.141a's payloads are whole Costs, embalm's shape.
  Keyword.Scavenge cost -> costFilters cost
  Keyword.Encore cost -> costFilters cost
  -- CR 702.53a's and CR 702.71a's payloads are whole Costs too, the pair above's
  -- shape.
  Keyword.Transmute cost -> costFilters cost
  Keyword.Transfigure cost -> costFilters cost
  -- CR 702.146a's and CR 702.180a's payloads are whole Costs too. Harmonize's
  -- tap and its criterion are NOT here: rule 702.180a's "tapping up to one
  -- untapped creature you control" is the RULE's own words, written into the
  -- candidate Parun.Engine.Cost.candidateCostsGiven mints, retrace's position.
  Keyword.Disturb cost -> costFilters cost
  Keyword.Harmonize cost -> costFilters cost
  Keyword.BeamMeUp beamMeUp -> costFilters (BeamMeUp.cost beamMeUp) <> Maybe.maybeToList (BeamMeUp.unreturnable beamMeUp)
  -- CR 702.167a's payload is a Cost AND the [materials] criterion, which no
  -- other keyword's is: rule 702.167a writes the materials into the ability's
  -- cost, so both halves are the card's own words.
  Keyword.Craft crafting -> costFilters (Craft.cost crafting) <> (ExileMaterials.whichObjects (Craft.materials crafting) : ExileMaterials.oneEach (Craft.materials crafting))
  -- CR 702.47a's payload is a [quality] and a Cost, both printed.
  Keyword.Splice splicing -> Splice.onto splicing : costFilters (Splice.cost splicing)

-- CR 118.1: a cost's Filters are its components'; the mana part holds none.
costFilters :: Cost.Type.Cost Keyword.Keyword -> [Filter.Type.Filter Keyword.Keyword]
costFilters = Foldable.concatMap costComponentFilters . Cost.Type.components

-- | A stated cost's filters; a suspend cost is the offered card's own, walked
-- with its keywords.
insteadFilters :: InsteadCost.InsteadCost -> [Filter.Type.Filter Keyword.Keyword]
insteadFilters instead = case instead of
  InsteadCost.Stated cost -> costFilters cost
  InsteadCost.ManaCostReducedBy _ -> []
  InsteadCost.SuspendCost -> []

-- CR 118.9: an alternative cost reaches a Filter through its components, as any
-- Cost does, and through the Condition CR 604.2 may gate it with.
--
-- The COST half is Unframed for CastingCosts.additionalCosts' reason: CR 118.9's
-- alternative is paid at CR 601.2h, after CR 601.2c's targets exist, and
-- Parun.Engine.Cost.pay reads them (Cost.announcedSlots). It was
-- SlotlessCostFramed between #2883 and #2924. The CONDITION half is a separate
-- question and keeps whatever the quoting position frames it as.
alternativeCostFilters :: AlternativeCost.AlternativeCost -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
alternativeCostFilters alternative =
  unframed (costFilters (AlternativeCost.cost alternative))
    <> Foldable.concatMap conditionFilters (Maybe.maybeToList (AlternativeCost.condition alternative))

-- CR 116.2: which spells a printed special action names -- only through the cost
-- CR 116.2d's ignore carries.
specialActionFilters :: SpecialAction.SpecialAction effect -> [Filter.Type.Filter Keyword.Keyword]
specialActionFilters specialAction = case specialAction of
  SpecialAction.IgnoreThisUntilEndOfTurn _ cost -> costFilters cost
  -- CR 116.2e names one card and nothing about it.
  SpecialAction.DiscardThisAnyTime -> []
  -- CR 307.5's effects, walked by specialActionEffectFilters.
  SpecialAction.PerformAsASorcery _ -> []

-- CR 307.5: the Filter positions a sorcery-timed special action's effects hold,
-- handActionFilters' effect half.
specialActionEffectFilters :: SpecialAction.SpecialAction (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
specialActionEffectFilters specialAction = case specialAction of
  SpecialAction.PerformAsASorcery effects -> Foldable.concatMap effectFilters effects
  SpecialAction.IgnoreThisUntilEndOfTurn {} -> []
  SpecialAction.DiscardThisAnyTime -> []

costComponentFilters :: CostComponent.CostComponent Keyword.Keyword -> [Filter.Type.Filter Keyword.Keyword]
costComponentFilters component = case component of
  -- CR 601.2f's "sacrificing permanents": Village Rites' "a creature".
  CostComponent.Sacrifice (Sacrifice.MkSacrifice _ f _) -> [f]
  -- CR 702.122a's "other untapped creatures you control".
  CostComponent.TapForTotalPower (TapForTotalPower.MkTapForTotalPower _ f _ _) -> [f]
  -- CR 601.2f's "tapping permanents": Springleaf Drum's "an untapped creature
  -- you control".
  CostComponent.TapPermanents (TapPermanents.MkTapPermanents _ f _ _) -> [f]
  -- CR 118.1 as a cost: Meloku the Clouded Mirror's "a land you control".
  CostComponent.ReturnPermanents (ReturnPermanents.MkReturnPermanents _ f) -> [f]
  -- CR 406.2 as a cost: Food Chain's "a creature you control".
  CostComponent.ExilePermanents (ExilePermanents.MkExilePermanents _ f _) -> [f]
  CostComponent.Unattach f -> [f]
  -- CR 406.2 as a cost: Headless Skaab's "a creature card from your graveyard".
  CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard _ f _ _ _) -> [f]
  -- CR 406.2 with a threshold: Baron Helmut Zemo's "black cards".
  CostComponent.ExileCardsTotalling (ExileCardsTotalling.MkExileCardsTotalling _ _ _ _ f _) -> [f]
  -- CR 702.167a over the battlefield and the graveyard at once: Tithing Blade's
  -- "a creature", which CR 702.167b reads in both zones.
  CostComponent.ExileMaterials (ExileMaterials.MkExileMaterials _ _ f oneEach _) -> f : oneEach
  -- CR 406.2 again: Circling Vultures' "the top creature card of your
  -- graveyard".
  CostComponent.ExileTopFromGraveyard exile -> [ExileTopFromGraveyard.whichCards exile]
  CostComponent.PutExiledIntoGraveyard f -> [f]
  -- CR 701.59a carries no filter: the cards are described by a total mana value.
  CostComponent.CollectEvidence {} -> []
  CostComponent.CollectEvidenceOfTargets -> []
  -- CR 601.2f's discard as a cost: Magmatic Insight's "a land card".
  CostComponent.DiscardCards (DiscardCards.MkDiscardCards _ f _ _ _) -> [f]
  CostComponent.PutCardFromHandOntoBattlefield f -> [f]
  -- CR 406.2 out of the hand: Cadaverous Bloom's "a card".
  CostComponent.MoveCardsFromHand (MoveCardsFromHand.MkMoveCardsFromHand _ f _) -> [f]
  -- CR 701.20a out of the hand: Living Destiny's "a creature card".
  CostComponent.RevealCardsFromHand (CardsFromHand.MkCardsFromHand _ f _) -> [f]
  -- CR 701.4a over the hand and the battlefield at once: Caustic Exhale's "a
  -- Dragon".
  CostComponent.Behold behold -> [Behold.whichObjects behold]
  -- The same, then exiled: Champion of the Weird's "a Goblin".
  CostComponent.BeholdAndExile f -> [f]
  CostComponent.TapThis -> []
  CostComponent.UntapThis -> []
  CostComponent.ExertThis -> []
  CostComponent.SacrificeThis -> []
  CostComponent.ReturnThis -> []
  CostComponent.PayLife _ -> []
  CostComponent.PayComputedLife _ -> []
  CostComponent.DiscardThis _ -> []
  CostComponent.RevealThis -> []
  CostComponent.PayEnergy _ -> []
  CostComponent.AddLoyaltyToThis _ -> []
  CostComponent.RemoveLoyaltyFromThis _ -> []
  CostComponent.RemoveCountersFromThis _ -> []
  -- CR 118.1's removal aimed elsewhere: Zameck Guildmage's "a creature you
  -- control", Retribution of the Ancients' "creatures you control".
  CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents _ _ f _ _) -> [f]
  CostComponent.PutCountersOnThis _ -> []
  CostComponent.PutCountersOnPayer _ -> []
  CostComponent.Blight blight -> foldMap (pure . ChosenCounters.whichPermanent) (BlightCost.plain blight)
  CostComponent.Forage _ -> []
  CostComponent.RollDie _ -> []
  CostComponent.FlipCoin -> []
  CostComponent.MoveThisFrom _ -> []
  -- CR 701.17a takes the cards off the top, so this component carries no Filter
  -- to narrow -- MoveThisFrom's answer above and for its reason.
  CostComponent.MoveTopOfLibrary _ -> []
  CostComponent.RevealTopOfLibrary _ -> []
  CostComponent.DrawCard -> []
  CostComponent.RevealSecretChoice -> []
  -- CR 119.3 / 111.2 has players gain life or create a token rather than
  -- naming an object, so this component carries no Filter either.
  CostComponent.PlayersAct _ -> []
  CostComponent.AddMana _ -> []
  -- Herald of Leshrac's "a land you don't control".
  CostComponent.GainControl f -> [f]
  CostComponent.ChooseOpponent _ -> []
  CostComponent.ChooseQuality _ -> []
  CostComponent.Waterbend _ -> []
  CostComponent.WaterbendInstead _ -> []
  -- Heirloom Epic's "an untapped creature you control".
  CostComponent.TapInsteadOfMana f -> [f]
  CostComponent.VariableAtLeast _ -> []
  CostComponent.OneInstruction _ -> []
  CostComponent.PayManaCostOf _ -> []

-- The Filter narrowing a target slot's CR 115 pool -- "target creature with
-- flying" -- and CR 303.4a's enchant slot, which is a TargetSlot too.
targetSlotFilters :: TargetSlot.TargetSlot -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
targetSlotFilters slot =
  unframed (Maybe.maybeToList (TargetSlot.filter slot) <> Maybe.maybeToList (TargetSlot.asCast slot))
    -- CR 202.3's computed bound is a Quantity, and a Quantity reaches a Count and
    -- so a Filter -- so the slot's `amount` is a Filter position like any other
    -- and has to be swept, or the cross-checks below would report an atom buried
    -- in one as zero rather than as an offence.
    <> Foldable.concatMap quantityFilters (Maybe.maybeToList (TargetSlot.amount slot))
    -- CR 601.2c's computed count is a Quantity on the same footing.
    <> Foldable.concatMap quantityFilters (Maybe.maybeToList (SlotCount.quantity (TargetSlot.count slot)))
    -- And CR 601.2d's divided total.
    <> Foldable.concatMap quantityFilters (Maybe.maybeToList (TargetSlot.divided slot))
    -- And CR 601.2c's total cap, weight and ceiling.
    <> Foldable.concatMap quantityFilters (Resolve.totalCapQuantities (TargetSlot.total slot))

-- A continuous effect's affected set (Parun.Types.Affected), wherever one is
-- written -- a static ability, a combat restriction, an attack or block
-- requirement. Only the predicate arms carry a Filter; the fixed id set
-- (CR 611.2c) and CR 303.4m's "enchanted permanent" carry none.
affectedFilters :: Affected.Affected -> [Filter.Type.Filter Keyword.Keyword]
affectedFilters affected = case affected of
  Affected.TheseObjects _ -> []
  Affected.Matching f -> [f]
  Affected.MatchingAnywhere f -> [f]
  -- The amount is evaluated in the set's own Context (Projection.affectsCandidate).
  Affected.MatchingOffBattlefield f _ amount -> f : foldMap (fmap snd . quantityFilters) amount
  Affected.Attached -> []
  Affected.AttachedPlayerControls f -> [f]
  Affected.PlayedThisWay _ -> []

-- CR 508.1h's per-attacker share. Both arms reach a Filter: the Counted arm
-- through its Quantity (Sphere of Safety counts "enchantments you control"), and
-- the Fixed arm through its cost's components (Exalted Dragon sacrifices "a
-- land").
--
-- The Fixed arm is SlotlessCostFramed: a declaration announces no targets (CR
-- 508.1h, CR 509.1d), so Parun.Engine.Cost.payTagged hands the toll no slots and
-- a slot read in one has nothing to be about. Unframed promised otherwise until
-- #2927.
perCreatureFilters :: PerCreature.PerCreature -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
perCreatureFilters perCreature = case perCreature of
  PerCreature.Fixed cost -> slotlessCost (costFilters cost)
  PerCreature.Counted quantity -> quantityFilters quantity

-- refCounts' Filter twin: BOTH axes of every Quantity an ObjectRef holds, off
-- the same Resolve.objectRefQuantities enumeration, so a CR 122.1b counter kind
-- named in a library depth cannot be dropped where its Count is kept (#2740).
refFilters :: ObjectRef.ObjectRef -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
refFilters = Foldable.concatMap quantityFilters . Resolve.objectRefQuantities

-- The refs a CR 707.10 answer names -- CR 707.10d's candidates, and nothing for
-- the other two. Both sweeps below fold over it, so a candidate description is
-- linted and its slot reads are seen by the dataflow lint.
copyTargetsRefs :: CopyTargets.CopyTargets -> [ObjectRef.ObjectRef]
copyTargetsRefs targets = case targets of
  CopyTargets.Copied -> []
  CopyTargets.ChosenByController -> []
  CopyTargets.ForEach ref -> [ref]
  CopyTargets.Stated ref -> [ref]

copyTargetsFilters :: CopyTargets.CopyTargets -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
copyTargetsFilters = Foldable.concatMap objectRefFilters . copyTargetsRefs

-- objectRefFilters below asked of an Alchemy conjure's card half: a written list
-- names no object and carries no ref, and a duplicate's ref is the only Filter
-- position that half has. A reference pick names no object either:
-- conjureReferenceFilters below takes its Filters.
conjureCardsRefFilters :: ConjureCards.ConjureCards Card.Type.Card -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
conjureCardsRefFilters cards = case cards of
  ConjureCards.Written {} -> []
  ConjureCards.Duplicate ref -> objectRefFilters ref
  ConjureCards.Reference {} -> []

-- A conjure reference pick's own Filters, Unframed:
-- Parun.Engine.Projection.View.referenceAdmits reads the filter in a context
-- carrying the bound alone, and the bound is a Quantity like any other.
conjureReferenceFilters :: ConjureCards.ConjureCards card -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
conjureReferenceFilters cards = case cards of
  ConjureCards.Written {} -> []
  ConjureCards.Duplicate {} -> []
  ConjureCards.Reference from -> (Unframed, FromReference.filter from) : foldMap quantityFilters (FromReference.amount from)

-- A named copy's reference pick's own Filters, conjureReferenceFilters' reading.
namedCopyReferenceFilters :: NamedCopySource.NamedCopySource -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
namedCopyReferenceFilters names = case names of
  NamedCopySource.Unchosen {} -> []
  NamedCopySource.AtRandom from -> (Unframed, FromReference.filter from) : foldMap quantityFilters (FromReference.amount from)
  -- The objects whose mana costs narrow the picks are named by a ref of their own.
  NamedCopySource.SameManaCostAs ref from -> namedCopyReferenceFilters (NamedCopySource.AtRandom from) <> objectRefFilters ref

-- A conjure reference pick's bound, the one Quantity the card half carries.
conjureCardsAmount :: ConjureCards.ConjureCards card -> [Quantity.Type.Quantity]
conjureCardsAmount cards = case cards of
  ConjureCards.Written {} -> []
  ConjureCards.Duplicate {} -> []
  ConjureCards.Reference from -> Maybe.maybeToList (FromReference.amount from)

-- A named original carries no filter, a defined one's are its card's, walked
-- by the copy arms of the effect collector, and a reference pick's are
-- copyOriginalReferenceFilters' below.
copyOriginalFilters :: CopyOriginal.CopyOriginal card -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
copyOriginalFilters original = case original of
  CopyOriginal.OfObject ref -> objectRefFilters ref
  CopyOriginal.Named _ -> []
  CopyOriginal.Defined _ -> []
  CopyOriginal.AtRandom _ -> []

-- A copy's reference pick's own Filters, conjureReferenceFilters' reading.
copyOriginalReferenceFilters :: CopyOriginal.CopyOriginal card -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
copyOriginalReferenceFilters original = case original of
  CopyOriginal.AtRandom from -> (Unframed, FromReference.filter from) : foldMap quantityFilters (FromReference.amount from)
  CopyOriginal.OfObject _ -> []
  CopyOriginal.Named _ -> []
  CopyOriginal.Defined _ -> []

-- TAGGED pairs, PR #2739's reader's test: a path from here reaches
-- keywordFilters, through the CounterKind a depth's Quantity may name.
objectRefFilters :: ObjectRef.ObjectRef -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
objectRefFilters ref = case ref of
  ObjectRef.InSlot _ -> []
  -- Day of Judgment's "all creatures", Boil's "all Islands".
  ObjectRef.EachMatching f -> unframed [f]
  -- Rise of the Dark Realms' "all creature cards from all graveyards"; its
  -- ZoneScope names players rather than characteristics, so the Filter is
  -- the whole of what there is to lint.
  ObjectRef.EachCardInGraveyard (EachCardInGraveyard.MkEachCardInGraveyard _ f) -> unframed [f]
  -- Ignorant Bliss' "all cards from your hand" holds none: the printing takes
  -- the whole hand and states no characteristic, so the arm carries no Filter.
  ObjectRef.EachCardInYourHand -> []
  -- Amnesia's "all nonland cards" and Caldera Breaker's "all Mountain cards
  -- from your library" do state one, and state it here. Optional, so a reveal
  -- of the whole hand and Leveler's "all cards from your library" lint nothing,
  -- exactly as the linked exile arm below does for the printings that take all
  -- of their set. A hand's is HandSweepFramed, a library's unframed.
  ObjectRef.EachCardInHiddenZone (EachCardInHiddenZone.MkEachCardInHiddenZone hidden _ f) -> case hidden of
    HiddenZone.Hand -> handSweepFramed (Foldable.toList f)
    HiddenZone.Library -> unframed (Foldable.toList f)
  -- Static Discharge's "cards you own named Static Discharge".
  ObjectRef.EachCard f -> unframed [f]
  -- Hoarding Dragon's "the exiled card" usually holds none: CR 607.2a's set is
  -- named by which object exiled the cards rather than by their characteristics.
  -- Karn Liberated's "all non-Aura permanent cards exiled with Karn" is the one
  -- printing that also states characteristics, and states them here.
  -- The pile itself is a selection too (CR 607.2a), and IsExiledWithSource
  -- names the same cards, so it is listed as that atom beside the stated
  -- Filter: Parun.AbilitySlotLintSpec's exile-name join reads it here.
  ObjectRef.EachCardInExiledPile e -> unframed (Filter.Type.IsExiledWithSource (EachCardInExiledPile.pile e) : Foldable.toList (EachCardInExiledPile.filter e))
  ObjectRef.EachCardEncodedOnSource f -> unframed (Foldable.toList f)
  -- Swift Silence's "all other spells" states its own -- CR 109.2b's set is
  -- named by characteristics exactly as CR 109.2's battlefield sweep is.
  ObjectRef.EachSpell f -> unframed [f]
  -- Kadena's Silencer's "all abilities your opponents control" states its own,
  -- for the arm above's reason: what the set holds is said in characteristics.
  ObjectRef.EachAbility f -> unframed [f]
  -- Glen Elendra's Answer's "all spells your opponents control and all
  -- abilities your opponents control" states its own too, for the same reason.
  ObjectRef.EachOnStack f -> unframed [f]
  -- The PlayerRef names players by relation, by slot or through CR 108.4's
  -- controller, never by characteristics; Disorder's "who controls a white
  -- creature" is the narrowing Filter, matched against each player. A
  -- narrowing Condition's Quantities go through refFilters, TopOfLibrary's way.
  ObjectRef.Players (PlayersWho.MkPlayersWho _ who _) -> unframed (Foldable.toList who) <> refFilters ref
  -- Count on Luck's "the top card of your library" names a POSITION, so it states
  -- no Filter of its own, and its PlayerRef names players. Its DEPTH is a
  -- Quantity, which reaches one through a Count -- "the top X cards" where X is
  -- itself a fold -- so the depth goes through refFilters for the reason a damage
  -- clause's quantity does, on BOTH of a Quantity's axes.
  ObjectRef.TopOfLibrary {} -> refFilters ref
  -- Treasure Hunt's "until you reveal a nonland card" states its Filter directly
  -- as well as carrying the arm above's count, so both are linted: the
  -- match-defining Filter here, and whatever a Count or a CR 122.1b counter kind
  -- under the count would hold via the arm above's route.
  ObjectRef.TopOfLibraryUntil (TopOfLibraryUntil.MkTopOfLibraryUntil _ f _ _ _ _) -> unframed [f] <> refFilters ref
  -- Phyrexian Grimoire's "the top two cards of your graveyard": TopOfLibrary's
  -- position and depth over the other ordered pile, linted that arm's way, plus
  -- the Filter Corpse Dance's "top creature card" states, TopOfLibraryUntil's way.
  ObjectRef.TopOfGraveyard (TopOfGraveyard.MkTopOfGraveyard _ _ f _) -> unframed [f] <> refFilters ref
  -- Port of Karfell's "a creature card from your graveyard"; its ZoneScope and
  -- its Chooser name players, so the Filter is linted as for the graveyard
  -- sweep above, and Fall of the Thran's count goes through refFilters beside
  -- it, TopOfLibrary's route above.
  ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard _ _ f _ _ _) -> unframed [f] <> refFilters ref
  -- Elvish Piper's "a creature card from your hand"; its PlayerRef names the
  -- choosers, who are also the hands' owners (CR 402.3), so the Filter and
  -- Aquatic Subtlety's count are what there is to lint -- the chosen graveyard
  -- card's arm's answer, for its reason.
  ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand _ f _ onePer) -> unframed (f : foldMap onePerFilters onePer) <> refFilters ref
  -- Commune with the Gods' "a creature or enchantment card from among them"; its
  -- slot names the group and holds no characteristic, so the Filter is what there
  -- is to lint -- the two chosen arms above's answer -- beside the count's and
  -- the total's Quantities, through refFilters as theirs go. Sanar, Innovative
  -- First-Year's onePer is a second Filter, over the permanents whose colors
  -- bound the picks.
  ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong _ f _ _ onePer _ _ _ _ _ _) -> unframed (f : foldMap onePerFilters onePer) <> refFilters ref
  -- The arm above's plural: the same Filter position, saying which members are
  -- taken rather than which may be picked, and linted the same way.
  ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong _ f) -> unframed [f]
  -- Lumbering Lightshield's "a nonland card at random from their hand" and the
  -- Gates' "seek a nonland card"; its PlayerRef names the seats whose zones are
  -- reached, so the Filter is the whole of what there is to lint -- the chosen
  -- hand card's arm's answer, for its reason -- and Fall's count goes through
  -- refFilters beside it, TopOfLibrary's route above.
  ObjectRef.RandomCard (RandomCard.MkRandomCard _ _ f _) -> unframed [f] <> refFilters ref
  -- Ghoulraiser's "a Zombie card at random from your graveyard"; its ZoneScope
  -- names the graveyards reached and holds no characteristic, so the Filter is
  -- the whole of what there is to lint -- the arm above's answer, for its
  -- reason -- and Make a Wish's count goes through refFilters beside it.
  ObjectRef.RandomCardInGraveyard (RandomCardInGraveyard.MkRandomCardInGraveyard _ f _) -> unframed [f] <> refFilters ref
  -- Tovolar's "any number of Human Werewolves you control" and the Garrison in
  -- Hanweir Battlements' "If you both own and control this land and a creature
  -- named Hanweir Garrison": EachMatching's Filter position exactly -- same
  -- zone, same sweep, the chooser standing between the matches and the set --
  -- so it is framed the same way. The ownership and control the card prints are
  -- conjuncts of that Filter, which is what this traversal hands to the Filter
  -- lints; the ceiling is reached through refFilters beside it.
  ObjectRef.ChosenPermanents (ChosenPermanents.MkChosenPermanents f _ _ _ _ _ _ _) -> unframed [f] <> refFilters ref
  -- Rhuk's "all Equipment attached to that creature".
  ObjectRef.AttachedToBound (AttachedToBound.MkAttachedToBound _ f _) -> unframed [f]
  ObjectRef.AttackedBy _ -> []
  ObjectRef.HostOfBound (HostOfBound.MkHostOfBound _ f _) -> unframed (Foldable.toList f)
  -- Suffocation's "red instant or sorcery spell", matched against the damage
  -- source as it dealt the damage.
  ObjectRef.LastDamagerController f -> unframed [f]
  -- The arm above's source Filter, and a permanent recipient's qualifier.
  ObjectRef.DamageSourcesThisTurn (DamageSources.MkDamageSources (SourceDealtDamage.MkSourceDealtDamage _ recipients) by) ->
    unframed
      ( by : do
          DamageRecipient.Permanent _ qualifier <- Set.toList recipients
          pure qualifier
      )
  ObjectRef.FromAnywhere _ -> []
  ObjectRef.OneAmong _ inner -> objectRefFilters inner
  ObjectRef.AtGrant inner -> objectRefFilters inner
  ObjectRef.Specific _ -> []
  ObjectRef.AllOf refs -> foldMap objectRefFilters refs

-- The Filter a Count folds over (CR 608.2h). Delegated to the *Counts family
-- above rather than re-walked: those traversals are already the project's answer
-- to "every Count a card can author", and a Count's Filter is the only Filter it
-- holds. That reuse is also the one seam here that -Werror does not police -- a
-- Count added to a NEW carrier has to be added there, not here.
countFilters :: [Count.Type.Count Quantity.Type.Quantity] -> [Filter.Type.Filter Keyword.Keyword]
countFilters = fmap Count.Type.filter

-- BOTH axes a Quantity holds card text on: the Filter of every Count reachable
-- from it, and the Filter a CR 122.1b keyword counter hides under a CounterKind;
-- see #2728. The second is a separate walk because the first goes through
-- quantityCounts, whose answer is a list of Counts and so cannot carry it.
--
-- THE funnel: every traversal that reaches a Quantity takes both axes from here
-- rather than from countFilters directly, which is the half conditionFilters,
-- durationFilters and objectRefFilters used to take; see #2740.
quantityFilters :: Quantity.Type.Quantity -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
quantityFilters quantity = unframed (countFilters (quantityCounts quantity)) <> quantityKindFilters quantity

-- Every Filter a CounterKind inside a Quantity carries. CR 122.1b lets a counter's
-- kind be a whole Keyword, and a Keyword may hold a Filter (keywordFilters), so
-- ObjectCounters' kind is card text like any other -- and the shape of the descent
-- is quantityCounts' above, arm for arm, since a nested Quantity may hide one
-- wherever a nested Count may.
--
-- Exhaustive with no catch-all, this file's discipline for a sum: a new Quantity
-- arm that comes to carry a CounterKind must be classified here rather than drop
-- its Filter silently, which is how this position went unswept in the first place.
quantityKindFilters :: Quantity.Type.Quantity -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
quantityKindFilters quantity = case quantity of
  Quantity.Type.Literal _ -> []
  Quantity.Type.Measure _ -> []
  Quantity.Type.Intensity -> []
  Quantity.Type.ManaSymbolCount _ -> []
  Quantity.Type.InSlot _ -> []
  Quantity.Type.Share _ -> []
  Quantity.Type.WasBound _ -> []
  Quantity.Type.BoundCount _ -> []
  Quantity.Type.UniqueVowelsOnSticker _ -> []
  Quantity.Type.VotesReceived _ -> []
  Quantity.Type.Star -> []
  Quantity.Type.Arithmetic arithmetic -> foldMap quantityKindFilters arithmetic
  Quantity.Type.AtMost atMost -> foldMap quantityKindFilters atMost
  -- The Count's own Filter is countFilters' half above; what this half adds is
  -- the CounterKind a Greatest's per-member Quantity may hide, which is
  -- QuantitySlot.nestedCounts' descent.
  Quantity.Type.Count count -> Foldable.concatMap quantityKindFilters (countQuantities count)
  Quantity.Type.ManaCount _ -> []
  Quantity.Type.LifeTotal _ -> []
  Quantity.Type.StartingLifeTotal _ -> []
  Quantity.Type.StartingDeckSize _ -> []
  Quantity.Type.Speed _ -> []
  Quantity.Type.IsMonarch _ -> []
  Quantity.Type.Boons _ -> []
  Quantity.Type.HasDaytime _ -> []
  Quantity.Type.HasPlayerDesignation {} -> []
  Quantity.Type.OnEventTeam {} -> []
  Quantity.Type.IsStartingPlayer _ -> []
  Quantity.Type.IsActivePlayer _ -> []
  Quantity.Type.TurnsBegun {} -> []
  Quantity.Type.HasDesignation _ -> []
  Quantity.Type.DesignationValue _ -> []
  Quantity.Type.StoredResultsOfSameValue -> []
  Quantity.Type.ItsDieResult -> []
  Quantity.Type.ClassLevel -> []
  Quantity.Type.WasForetold -> []
  Quantity.Type.TributeWasPaid -> []
  Quantity.Type.TimesPaid {} -> []
  Quantity.Type.CastUsing {} -> []
  Quantity.Type.TagWasSpent {} -> []
  Quantity.Type.TagWasSpentOfOwnColor {} -> []
  Quantity.Type.ChosenColorsItIs -> []
  Quantity.Type.ChosenSubtypes -> []
  Quantity.Type.ChosenNumber _ -> []
  Quantity.Type.NotedNumber _ -> []
  Quantity.Type.ManaSpent _ -> []
  Quantity.Type.WasToken -> []
  Quantity.Type.WasAttacking _ -> []
  Quantity.Type.WasBlocking _ -> []
  Quantity.Type.WasBlockedThisTurn -> []
  Quantity.Type.Convokers -> []
  Quantity.Type.ControlGained _ _ -> []
  Quantity.Type.PlayedBy _ -> []
  Quantity.Type.DamageDealtThisTurn damage -> fmap ((,) Unframed) (Foldable.toList (ObjectDamage.by damage))
  -- CR 122.1's PER-PLAYER tally, whose kind is a Parun.Types.PlayerCounterKind --
  -- a disjoint domain from the object kinds, carrying no Keyword and so no
  -- Filter. See Parun.Types.PlayerCounterKind.
  Quantity.Type.PlayerCounters {} -> []
  -- CR 700.5's payload is a PlayerRef and a set of colours: no CounterKind, so
  -- no Keyword and so no Filter.
  Quantity.Type.Devotion {} -> []
  -- CR 700.8's payload is a PlayerRef: no CounterKind.
  Quantity.Type.PartySize _ -> []
  -- The position this whole function exists for: CR 122.1's per-OBJECT tally
  -- names the kind on the card, and "the number of hexproof-from-Goblins
  -- counters" would carry a Filter under it.
  Quantity.Type.ObjectCounters kind -> counterKindFilters kind
  -- The kind-agnostic reading of that same tally: no CounterKind beside it, so
  -- nothing to dig out.
  Quantity.Type.ObjectCountersOfAnyKind -> []
  Quantity.Type.CountersMovedThisTurn _ kind -> foldMap counterKindFilters kind
  Quantity.Type.LettersOnNameStickers _ -> []
  Quantity.Type.NameStickers _ -> []
  Quantity.Type.PowerOfStickers -> []
  Quantity.Type.ToughnessOfStickers -> []
  Quantity.Type.OpponentsAttacked _ _ -> []
  Quantity.Type.AttackersDeclaredThisTurn _ -> []
  Quantity.Type.AttackersDeclaredThisCombat -> []
  Quantity.Type.DeclaredDuring {} -> []
  Quantity.Type.AttackersInTheirLastTurn _ _ -> []
  Quantity.Type.Tallied _ _ -> []
  Quantity.Type.LifeChanged _ -> []
  Quantity.Type.PlayersDealtDamage _ -> []
  Quantity.Type.DamageDealtToPlayersThisTurn _ -> []
  Quantity.Type.SpellsCast _ -> []
  Quantity.Type.TimesHappened _ -> []
  -- Its own Filter, which no Count holds and countFilters cannot see.
  Quantity.Type.ActivationsThisTurn tally -> [(Unframed, ActivationsThisTurn.source tally)]
  Quantity.Type.RollTotalsThisTurn tally -> quantityKindFilters (RollTotalsThisTurn.total tally)
  Quantity.Type.PermanentsDiedThisTurn -> []
  Quantity.Type.TurnIs _ -> []
  Quantity.Type.DamagePreventedThisWay -> []
  Quantity.Type.CardsExiledWithSource -> []
  Quantity.Type.SpellsCastUsingThisTurn {} -> []
  Quantity.Type.InstructedThisTurn {} -> []
  Quantity.Type.PhasesBegunThisTurn {} -> []
  Quantity.Type.SubgamesThisMatch -> []
  Quantity.Type.Recorded _ _ -> []
  Quantity.Type.CommanderColors _ -> []
  Quantity.Type.CompletedDungeon {} -> []
  Quantity.Type.DraftNotes {} -> []
  Quantity.Type.EnteredThisTurn -> []
  Quantity.Type.PlaneswalkedTo _ -> []
  Quantity.Type.EnteredFrom _ -> []
  Quantity.Type.WasCastFrom _ -> []
  Quantity.Type.BlockersBeyond _ -> []
  -- Carries no CounterKind at all, Power's shape.
  Quantity.Type.StationMeasure -> []
  Quantity.Type.ControllerGranted _ -> []
  Quantity.Type.AsCast inner -> quantityKindFilters inner
  -- quantityCounts' descent: aiming the evaluation at another object does not
  -- stop the payload from naming a kind.
  Quantity.Type.AgainstSlot (AgainstSlot.MkAgainstSlot _ inner) -> quantityKindFilters inner
  -- AgainstSlot's answer: aiming the evaluation at CR 607.2a's linked cards
  -- does not stop the payload from naming a kind. The pile it aims at is
  -- listed as the IsExiledWithSource atom naming the same cards, refFilters'
  -- EachCardInExiledPile posture, beside its own Filter, which no Count holds
  -- and countFilters cannot see.
  Quantity.Type.AgainstExiledPile a -> (Unframed, Filter.Type.IsExiledWithSource (AgainstExiledPile.pile a)) : (Unframed, AgainstExiledPile.filter a) : quantityKindFilters (AgainstExiledPile.quantity a)
  -- And its own Filter, which no Count holds and countFilters cannot see.
  Quantity.Type.AgainstLastCardExiledWith (AgainstLastCardExiledWith.MkAgainstLastCardExiledWith criterion inner) -> (Unframed, criterion) : quantityKindFilters inner

-- CR 707.5's domain as the atom selecting the same cards: a linked pile
-- (CR 607.2a) is one, a whole zone none, and a slot's object (CR 608.2h) none
-- either: it is a slot read, which Parun.Engine.Children's copySlot reaches, and
-- an IsBound here would be an atom the encoded card does not hold.
domainFilters :: CopyDomain.CopyDomain -> [Filter.Type.Filter Keyword.Keyword]
domainFilters domain = case domain of
  CopyDomain.InZone _ -> []
  CopyDomain.InPile pile -> [Filter.Type.IsExiledWithSource pile]
  CopyDomain.InSlot _ -> []

-- CR 601.3's pool as the atom selecting the same cards: none for the whole zone,
-- nor for ExiledByYou or TopCard, which no Filter atom states.
poolFilters :: PermissionPool.PermissionPool -> [Filter.Type.Filter Keyword.Keyword]
poolFilters pool = case pool of
  PermissionPool.EveryCard -> []
  PermissionPool.ExiledByYou -> []
  PermissionPool.TopCard -> []
  PermissionPool.InExiledPile pile -> [Filter.Type.IsExiledWithSource pile]

-- BOTH axes of every Quantity a Condition compares, off Resolve.conditionQuantities
-- above rather than off conditionCounts beside it: reading the Counts alone drops
-- the Filter a CR 122.1b keyword counter hides under an ObjectCounters kind
-- (#2740). TAGGED for that reason -- a path from here reaches keywordFilters.
conditionFilters :: Condition.Type.Condition -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
conditionFilters = Foldable.concatMap quantityFilters . Resolve.conditionQuantities

-- CR 103.5b / CR 103.6: the Filter positions one hand action holds -- its effects'
-- and its own gate's. The gate is a Condition like any other, so it is reached
-- exactly as a static ability's "as long as" clause is.
-- UNFRAMED, the conservative tag, unlike a static ability's CR 604.2 clause one
-- field over: no card writes a hand action's gate in a framed position yet.
handActionFilters :: HandAction.HandAction Card.Type.Card -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
handActionFilters action =
  Foldable.concatMap effectFilters (HandAction.effects action)
    <> frame Unframed (Foldable.concatMap conditionFilters (Maybe.maybeToList (HandAction.condition action)))

-- A Duration reaches a Filter two ways: through a CR 611.2b clause, which is a
-- Condition and so both of a Quantity's axes, and through the non-mana
-- components of CR 116.2c's price. TAGGED, because the first half reaches
-- keywordFilters.
--
-- The price is SlotlessCostFramed: CR 116.2c's is a special action, which uses
-- no stack (CR 116.1) and so announces no target for a slot read to be about --
-- Face.specialActions' CR 116.2d reason exactly, and Parun.Engine.EndEffect pays
-- it through the same Parun.Engine.Cost.pay with nothing announced. Unframed
-- promised otherwise until #2927.
durationFilters :: Duration.Duration -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
durationFilters duration =
  Foldable.concatMap conditionFilters (durationConditions duration)
    <> slotlessCost
      ( case duration of
          Duration.UntilPaid untilPaid -> costFilters (UntilPaid.cost untilPaid)
          Duration.UntilEndOfTurn -> []
          Duration.Indefinite -> []
          Duration.Perpetual -> []
          Duration.UntilNextTurnOf _ -> []
          Duration.UntilNextStepOf _ -> []
          Duration.UntilEndOfYourNextTurn -> []
          Duration.UntilEndOfNextTurn -> []
          Duration.UntilEndOfNextTurnOf _ -> []
          Duration.DuringNextOf _ -> []
          Duration.DuringYourNextTurn -> []
          Duration.DuringThatExtraTurn -> []
          Duration.DuringThatCombatPhase _ -> []
          Duration.ForAsLongAs _ _ -> []
          Duration.UntilEndOfCombat -> []
          Duration.UntilEndOfCombatOnYourNextTurn -> []
          Duration.UntilUsed _ -> []
          Duration.UntilEvent _ -> []
      )
    <> case duration of
      -- CR 601.2i: a cast's criterion, read as TriggerCondition.SpellCast's is.
      Duration.UntilEvent (DurationEvent.SpellCast f) -> unframed [f]
      _ -> []

-- A Modification reaches a Filter two ways: through its layer-7 quantities (a
-- Count) and through the keyword a layer-6 grant hands out or takes away (CR
-- 702.29e again). The quantities carry `amounts`: ResolutionAmountFramed where
-- a resolution locks them (Effect.ModifyTarget), AffectedSetFramed where a
-- static ability re-reads them.
modificationFilters :: Framing -> Projection.Modification -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
modificationFilters amounts modification = case modification of
  Modification.GainKeyword keyword -> keywordFilters keyword
  -- Payload-free but for a beam me up's unreturnable (Scotty, Miracle
  -- Worker), the keyword's own Filter -- see modificationCounts.
  Modification.GainKeywordAtManaCost keyword -> case keyword of
    CostKeyword.Flashback -> []
    CostKeyword.Scavenge -> []
    CostKeyword.Unearth -> []
    CostKeyword.Embalm -> []
    CostKeyword.Encore _ -> []
    CostKeyword.Disguise -> []
    CostKeyword.Blitz -> []
    CostKeyword.Harmonize -> []
    CostKeyword.Mayhem -> []
    CostKeyword.Replicate -> []
    CostKeyword.Emerge -> []
    CostKeyword.Escape _ -> []
    CostKeyword.BeamMeUp unreturnable -> keywordFramed (Maybe.maybeToList unreturnable)
  -- CR 702.5a again: the granted slot's own Filter, which is card text like any
  -- other and has to be swept. NOT [] -- this, LoseEnchant beside it,
  -- GainKeyword above, GainKeywordsAmong, GainAbilitiesOfStickers, LoseKeyword,
  -- CantHaveKeyword, SetCreatureSubtypesOfLastCardExiledWith and AddNamesMatching below are the
  -- arms that answer with something, and every other one carries no Filter at
  -- all, LoseKeywordFamily's payload-free family included.
  Modification.GainEnchant slot -> targetSlotFilters slot
  Modification.LoseEnchant slot -> targetSlotFilters slot
  Modification.GainCastingPermission permission -> Foldable.concatMap conditionFilters (castingPermissionConditions permission) <> Foldable.concatMap (unframed . costComponentFilters) (castingPermissionCosts permission)
  -- Nothing HERE, and that is not a hole: a granted ability's Filters are swept
  -- by grantedActivatedAbilities, grantedTriggeredAbilities and
  -- grantedStaticAbilities below, at the outer level, so they keep the Framing that a printed ability's do. Answering
  -- here would flatten them to unframed and lose CR 701.3a's attach-destination
  -- distinction.
  Modification.GainAbility _ -> []
  -- Minted, and swept as the Backup keyword -- see modificationCounts.
  Modification.GainAbilitiesOfSource _ -> []
  -- The permanents swept for the keywords, and a written keyword's own Filter.
  Modification.GainKeywordsAmong designator _ among ->
    (Unframed, among) : designatorFilters designator
  -- The rider's CR 602.5 conditions, as a printed ability's are swept, and the
  -- Filter naming the exiled cards.
  Modification.GainCardAbilities (CardAbilities.MkCardAbilities _ cards _ _ _ extra) -> (Unframed, cards) : frame Unframed (Foldable.concatMap conditionFilters (Foldable.concatMap restrictionConditions extra))
  Modification.GainLentKeyword lent -> frame Unframed (Foldable.concatMap conditionFilters (Foldable.concatMap restrictionConditions (LentKeyword.restrictions lent)))
  -- The objects whose stickers are read.
  Modification.GainAbilitiesOfStickers stickered -> [(Unframed, stickered)]
  Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness p t) -> frame amounts (foldMap quantityFilters p <> foldMap quantityFilters t)
  Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness p t) -> frame amounts (quantityFilters p <> quantityFilters t)
  Modification.Intensify n -> frame amounts (quantityFilters n)
  Modification.LoseAllAbilities _ -> []
  Modification.LoseNamedAbility _ -> []
  -- CR 702.14a again, from the other side: a removal names the keyword in full,
  -- so its Filter is card text this sweep has to reach.
  Modification.LoseKeyword keyword -> keywordFilters keyword
  -- CR 702.14a's generic term instead of a written instance, and a KeywordFamily
  -- carries no Filter at all -- Hammerheim's "all landwalk abilities" names no
  -- land type for this sweep to reach.
  Modification.LoseKeywordFamily _ -> []
  Modification.CantHaveKeyword designator -> designatorFilters designator
  Modification.LandSubtype {} -> []
  Modification.ChosenSubtype {} -> []
  Modification.CreatureSubtype {} -> []
  Modification.AddEverySubtype _ -> []
  Modification.LoseEverySubtype _ -> []
  -- Its Filter picks the card it reads, which is card text like any other.
  Modification.SetCreatureSubtypesOfLastCardExiledWith f -> unframed [f]
  Modification.Subtype {} -> []
  Modification.RemoveSubtype _ -> []
  Modification.CardType {} -> []
  Modification.LoseCardType _ -> []
  Modification.AddSupertype _ -> []
  Modification.RemoveSupertype _ -> []
  Modification.ChangeWord {} -> []
  Modification.ChosenColorWord -> []
  Modification.SetController _ -> []
  Modification.SetControllerToSource _ -> []
  Modification.Colors {} -> []
  Modification.ChosenColor _ -> []
  Modification.SwitchPowerToughness -> []
  Modification.ExchangeTextBoxes -> []
  -- CR 612.7's filter is card text like GainEnchant's slot, and is swept.
  Modification.AddNamesMatching f -> unframed [f]
  Modification.SetName _ -> []
  Modification.InsertNameWords _ -> []
  -- Nothing HERE, GainAbility's answer: grantedModifications hands the extra
  -- text to the outer granted-ability sweeps.
  Modification.HasFullText _ -> []
  -- No Filter in any of these payloads to sweep.
  Modification.AssignCombatDamage _ -> []
  Modification.GrantsController _ -> []
  Modification.LoyaltyIsToughness -> []
  Modification.NotesExiled -> []
  Modification.LethalDamage _ -> []
  Modification.Goaded _ -> []
  -- The permanent each keyword's cost sits on, card text like any other.
  Modification.TapsCounting keywords _ -> unframed (Map.elems keywords)
  -- An enum payload holds neither.
  Modification.AssignCombatDamageAs {} -> []

-- Four Filter positions, not two: the affected set, each modification's own
-- keywords and Counts, -- since CR 604.2's "as long as" gate landed -- the
-- Counts inside that condition, and the leaves-the-battlefield duration's own,
-- which a CR 611.2b "for as long as" would carry.
-- Tagged rather than flat, because one of the four is framed: CR 604.2's clause is
-- answered by Parun.Engine.Projection.conditionHolds, which supplies the source's
-- host, and the affected set beside it is not.
staticAbilityFilters :: StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card) -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
staticAbilityFilters ability =
  frame
    Unframed
    ( fmap ((,) AffectedSetFramed) (affectedFilters (StaticAbility.affected ability))
        <> frame Unframed (Foldable.concatMap durationFilters (Maybe.maybeToList (StaticAbility.lingers ability)))
        <> Foldable.concatMap (modificationFilters AffectedSetFramed) (StaticAbility.modifications ability)
    )
    <> frame StandingHostFramed (Foldable.concatMap conditionFilters (Maybe.maybeToList (StaticAbility.condition ability)))

-- CR 603.6a's "whenever [a permanent] enters" carries one directly; CR 603.8's
-- state trigger carries one through its Condition's Counts.
triggerConditionFilters :: TriggerCondition.TriggerCondition -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
triggerConditionFilters triggerCondition =
  let actingFilters watched = case watched of
        ActingPermanent.Self -> []
        ActingPermanent.Matching f -> unframed [f]
   in case triggerCondition of
        TriggerCondition.Enters t -> case EntersTrigger.permanent t of
          ActingPermanent.Matching f -> unframed [f]
          ActingPermanent.Self -> []
        -- CR 709.5h names a half by name; nothing about the door is a Filter.
        TriggerCondition.SelfHalfUnlocked _ -> []
        -- CR 709.5i names a PlayerRelation; nothing about it is a Filter.
        TriggerCondition.RoomFullyUnlocked _ -> []
        -- Recursive, for triggerConditionCounts' reason: Balemurk Leech's AnyOf holds a
        -- Matching Enters, whose Filter would otherwise never be swept.
        TriggerCondition.AnyOf conditions -> Foldable.concatMap triggerConditionFilters conditions
        -- CR 113.7's source Filter is card text: Firesong and Sunspeaker's "a white
        -- instant or sorcery spell".
        TriggerCondition.CausedBy narrowed -> unframed (Maybe.maybeToList (CausedBy.sourceFilter narrowed)) <> triggerConditionFilters (CausedBy.condition narrowed)
        -- CR 708.7's carries one under a Matching subject, and Aven Farseer's is the
        -- trivial `And []` -- which this sweep must still see, an empty Filter being a
        -- Filter.
        TriggerCondition.TurnedFaceUp t -> case TurnedFaceUpTrigger.permanent t of
          ActingPermanent.Matching f -> unframed [f]
          ActingPermanent.Self -> []
        -- CR 701.27f's face is a name and no Filter; a bystander subject carries one
        -- -- Cult of the Waxing Moon's "a permanent you control ... into a non-Human
        -- creature".
        TriggerCondition.Transforms t -> actingFilters (TransformTrigger.permanent t)
        TriggerCondition.FaceDownPermanentLeavesRevealed -> []
        -- CR 702.112b's carries one too -- Valeron Wardens' "a creature you control".
        TriggerCondition.PermanentBecomesDesignated (PermanentBecomesDesignated.MkPermanentBecomesDesignated _ f) -> unframed [f]
        -- A bystander's PermanentActs DOES carry one, a predicate over the actor --
        -- Wildgrowth Walker's "a creature you control" -- which the card lint must
        -- sweep. The self-scoped reading carries nothing. A revealed-card Filter is
        -- one more, Nicanzil, Current Conductor's "a land card".
        TriggerCondition.PermanentActs acts -> actingFilters (PermanentActed.permanent (PermanentActsTrigger.acted acts)) <> unframed (Maybe.maybeToList (PermanentActed.revealed (PermanentActsTrigger.acted acts)))
        -- CR 702.134c's carries none either: "equipped creature" is CR 301.5f's one
        -- permanent rather than a class of them, and "a creature" narrows by nothing.
        TriggerCondition.AttachedCreatureMentors -> []
        -- Thoughtleech's "an Island an opponent controls" and Deeproot Pilgrimage's
        -- "nontoken Merfolk you control" are card text, swept like Leaves'.
        TriggerCondition.BecomesTapState watched -> actingFilters (BecomesTapState.actor watched) <> foldMap (frame Unframed . conditionFilters) (BecomesTapState.while watched)
        -- Skull Skaab's two, both card text.
        TriggerCondition.Exploits (ExploitTrigger.MkExploitTrigger exploiter exploited) -> actingFilters exploiter <> unframed [exploited]
        -- CR 702.122e's carries none either: it names "this Vehicle" and nothing about
        -- it to narrow by.
        -- Nor does CR 702.122b's: it names "this creature" and nothing about the
        -- Vehicle to narrow by.
        TriggerCondition.Crews _ -> []
        -- CR 106.12a's bystander reading DOES carry a Filter -- Autumn Willow,
        -- Harmony's "a land creature" -- and is swept like the PermanentSacrificed arm
        -- below; the attachment link carries none.
        TriggerCondition.TappedForMana payload -> case TappedForManaTrigger.permanent payload of
          TappedPermanent.Attached -> []
          TappedPermanent.Matching f -> unframed [f]
        -- Caged Sun's "a land's" is a Filter over the ability's source, swept alike.
        TriggerCondition.AbilityAddsMana payload -> unframed [AbilityAddsMana.source payload]
        TriggerCondition.SelfManaAbilityResolves -> []
        -- CR 701.21a's Filter narrows the sacrificed permanent -- Vengeful Tracker's
        -- "an artifact" -- and is swept like Leaves' below.
        TriggerCondition.PermanentSacrificed payload -> unframed [PlayerActsOn.filter (SacrificeTrigger.acts payload)]
        -- CR 715.2d's watcher names a PlayerRelation; the Saga is found through its
        -- final chapter number rather than through a Filter. An entry's names its
        -- entrant through one, Aboleth Spawn's "a creature".
        TriggerCondition.AbilityWatch watch -> case AbilityWatch.ability watch of
          WatchedAbility.SagaFinalChapter _ -> []
          WatchedAbility.CausedByOwnAttack -> []
          WatchedAbility.CausedByEntry entry -> unframed [CausingEntry.entrant entry]
        -- A card-zone trigger's Matching card is card text like any other: Planar
        -- Void's "another card", Dutiful Knowledge Seeker's "cards".
        TriggerCondition.LeavesZone t -> actingFilters (LeavesZoneTrigger.card t)
        TriggerCondition.PutIntoZone t -> actingFilters (PutIntoZoneTrigger.card t)
        -- A bystander subject's Filter is card text: Bomb Squad's "a creature".
        TriggerCondition.StateIs (StateTrigger.MkStateTrigger subject condition) -> actingFilters subject <> frame Unframed (conditionFilters condition)
        TriggerCondition.StepBegins {} -> []
        -- A bystander's damage conditions carry one over the watched permanent, swept
        -- for PermanentActs' reason: Noble Purpose's "a creature you control", Death
        -- Pits of Rath's "a creature", Spirit Link's and Curiosity's "enchanted
        -- creature", Tovolar's "a Wolf or Werewolf you control". The self-scoped
        -- readings carry nothing, and a recipient holds no Filter.
        TriggerCondition.DealsDamage watched ->
          actingFilters (DamageTrigger.actor watched)
            <> unframed
              ( do
                  DamageRecipient.Permanent _ f <- Set.toList (DamageTrigger.recipients watched)
                  pure f
              )
        TriggerCondition.IsDealtDamage watched -> actingFilters (DealtDamage.recipient (PermanentIsDealtDamage.dealt watched))
        TriggerCondition.PlayerIsDealtDamage _ -> []
        -- CR 603.2c's batch reading of the same written form carries the same Filter,
        -- swept the same way as a OneOrMore Leaves: answering [] here would exempt
        -- Pia Nalaar's "artifact creatures you control" from every corpus filter lint.
        TriggerCondition.PermanentsDealDamageToPlayer p -> unframed [PermanentsDealDamageToPlayer.filter p] <> foldMap (frame Unframed . conditionFilters) (PermanentsDealDamageToPlayer.while p)
        TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> []
        TriggerCondition.CreaturesDealtCombatDamageToInitiative -> []
        TriggerCondition.PlayerTookInitiative -> []
        -- CR 508.3 names a quality of the attacker (rule 702.83a's "a creature you
        -- control"), of the permanent attacked (Thrashing Frontliner's "a battle"), of
        -- the other attackers (CR 702.149a's "power greater than this creature's
        -- power") and of the creatures a declaration or an attacked target counts
        -- (Hermes, Overseer of Elpis' "Birds", Attuma, Atlantean Warlord's
        -- "Merfolk"); players carry none.
        TriggerCondition.Attacks trigger -> case trigger of
          AttackTrigger.Attacker (AttackerTrigger.MkAttackerTrigger creature target company _ while_) ->
            unframed
              ( creature
                  : ( do
                        AttackerTarget.Permanent f <- [target]
                        pure f
                    )
                    <> do
                      AttackCompany.WithAnother f <- [company]
                      pure f
              )
              <> foldMap
                (frame Unframed . conditionFilters)
                ( do
                    AttackerTarget.PlayerWho condition <- [target]
                    pure condition
                )
              <> foldMap (frame Unframed . conditionFilters) while_
          AttackTrigger.Attacked t ->
            unframed
              ( do
                  Just count <- [AttackedTrigger.attackers t]
                  pure (AttackCount.filter count)
              )
              <> foldMap
                (frame Unframed . conditionFilters)
                ( do
                    AttackedSubject.PlayerWho condition <- [AttackedTrigger.attacked t]
                    pure condition
                )
          AttackTrigger.Declaration t ->
            unframed
              ( do
                  Just count <- [DeclarationTrigger.attackers t]
                  pure (AttackCount.filter count)
              )
              <> foldMap (frame Unframed . conditionFilters) (DeclarationTrigger.while t)
          AttackTrigger.Unblocked t -> unframed [UnblockedTrigger.creature t]
        -- CR 509.3 names a quality of the creature that blocks or becomes blocked
        -- (Venom's "enchanted creature", CR 701.54c's "your Ring-bearer") and of the
        -- creatures on the other side (Netcaster Spider's "with flying", rule
        -- 702.25a's "without flanking", Serra Inquisitors' "black").
        TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger _ creature count _ _ while_) ->
          unframed
            ( creature : case count of
                BlockCount.Once -> []
                BlockCount.EachCreature others -> [others]
                BlockCount.AtLeast _ others -> [others]
            )
            <> foldMap (frame Unframed . conditionFilters) while_
        -- CR 603.6c names a quality of the departed permanent ("a creature you
        -- control", Tameshi's "noncreature permanents"), read off last known
        -- information; the other subjects carry none.
        TriggerCondition.Leaves t -> case LeavesTrigger.permanent t of
          LeavingPermanent.Matching f -> [(DepartedPermanentFramed, f)]
          _ -> []
        TriggerCondition.SelfRevealedForMiracle -> []
        TriggerCondition.RevealedThisWay r -> unframed [RevealedThisWay.card r]
        -- Waste Not's "a creature card", card text swept like PermanentSacrificed's.
        TriggerCondition.Discards discardTrigger -> case DiscardTrigger.subject discardTrigger of
          DiscardSubject.Self -> []
          DiscardSubject.Discarder payload -> unframed [PlayerActsOn.filter payload]
        TriggerCondition.Mills t -> unframed [MillTrigger.filter t]
        TriggerCondition.PlayerDrawsNthCard t -> foldMap (frame Unframed . conditionFilters) (PlayerDrawsNthCard.playerWho t)
        -- CR 726.1's crowning condition is a PlayerRelation, which holds no Filter.
        TriggerCondition.PlayerBecomesMonarch _ -> []
        -- CR 603.7's slot-named subject holds a SlotName, which is no Filter -- what
        -- the slot holds was selected by the arming spell's own target slot -- and CR
        -- 603.10d's self subject carries nothing at all. Its Matching subject's
        -- Filter, Zidane, Tantalus Thief's "a permanent", is swept like
        -- PermanentSacrificed's.
        TriggerCondition.ControlChanges trigger -> case ControlTrigger.subject trigger of
          ControlSubject.Self -> []
          ControlSubject.Bound _ -> []
          ControlSubject.Matching payload -> unframed [PlayerActsOn.filter payload]
        TriggerCondition.RoomEntered _ -> []
        -- CR 603.2's PlayerActs carries a PlayerAction and a PlayerRelation, neither
        -- a Filter.
        TriggerCondition.PlayerActs _ -> []
        -- CR 603.9's too.
        TriggerCondition.PlayerLosesGame _ -> []
        TriggerCondition.PlayerPlaysLand payload -> unframed [PlaysLand.filter payload]
        TriggerCondition.PlayerManifestsDread _ -> []
        TriggerCondition.PlayerFacesDilemma _ -> []
        TriggerCondition.PlayerCommitsCrime _ -> []
        TriggerCondition.PlayerExpends _ -> []
        TriggerCondition.PlayerRollsResult _ -> []
        TriggerCondition.Visit -> []
        TriggerCondition.ChaosEnsues -> []
        TriggerCondition.DaytimeChanges -> []
        TriggerCondition.PlayersFinishVoting -> []
        TriggerCondition.GameBegins -> []
        TriggerCondition.PlayerRollsPlanarDie _ -> []
        TriggerCondition.TurnedUpOffDeck subject -> actingFilters subject
        TriggerCondition.SelfPlaneswalkedAwayFrom -> []
        TriggerCondition.FlipsCoin _ -> []
        TriggerCondition.SelfBecomesPlotted -> []
        TriggerCondition.PlacesSticker placesSticker -> unframed [PlacesSticker.object placesSticker]
        -- CR 701.3a's carries one over the other end -- Bramble Elemental's "an
        -- Aura", Enormous Energy Blade's "a creature" -- which this sweep must see for
        -- a Matching TurnedFaceUp's reason. A Neither end carries a second, over the
        -- attachment (Eriette, the Beguiler's "an Aura you control").
        TriggerCondition.AttachmentChanges t -> case AttachmentTrigger.end t of
          AttachmentEnd.Neither f -> [(Unframed, f), (AttachingHostFramed, AttachmentTrigger.other t)]
          AttachmentEnd.Host -> unframed [AttachmentTrigger.other t]
          AttachmentEnd.Attachment -> unframed [AttachmentTrigger.other t]
        -- CR 603.12's carries nothing, so no Filter either.
        TriggerCondition.Reflexive -> []
        TriggerCondition.Countered _ -> []
        TriggerCondition.DamageToPlayerPrevented _ -> []
        -- Rule 615.13's other reading DOES carry one, a predicate over the damage's
        -- source -- Samite Ministration's "black or red" -- which this sweep must see
        -- for PermanentActs' reason.
        TriggerCondition.SelfPreventsDamage f -> unframed [f]
        TriggerCondition.SelfRegenerates -> []
        TriggerCondition.LifeChanges t -> foldMap (frame Unframed . conditionFilters) (LifeTrigger.playerWho t)
        -- A counter trigger may name a counter kind, and CR 122.1b's kind may be a
        -- whole Keyword carrying a Filter -- "whenever the second
        -- hexproof-from-Goblins counter is put on this permanent"; see #2728. A
        -- Permanent holder carries one
        -- over the permanents the counters moved on, swept like Leaves', so a
        -- card's "one or more creatures" is not exempt from the corpus filter lints.
        TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger kind _ holder _ _ _ _) ->
          foldMap whichCountersFilters kind <> case holder of
            CounterHolder.Self -> []
            CounterHolder.Permanent f _ -> unframed [f]
        TriggerCondition.SelfBecomesClassLevel _ -> []
        -- CR 601.2i's "whenever you cast a [type] spell" carries one directly, over
        -- the spell rather than over a permanent; "this spell" names the bearer and
        -- needs no Filter to say so.
        TriggerCondition.SpellCast c -> actingFilters (SpellCast.spell c) <> foldMap (frame Unframed . conditionFilters) (SpellCast.while c)
        TriggerCondition.AbilityActivated f -> unframed [f]
        TriggerCondition.PutOntoStack f -> unframed [f]
        -- Rule 702.21a's Self subject names the bearer and a You subject CR 109.5's
        -- "you", and neither carries a Filter; a Matching one's is card text like any
        -- other: Professor Hojo's "creatures you control".
        TriggerCondition.BecomesTargeted c -> foldMap actingFilters (TargetedSubject.permanentOf (BecomesTargetedTrigger.subject c)) <> unframed (Maybe.maybeToList (BecomesTargetedTrigger.sourceFilter c)) <> unframed (Maybe.maybeToList (BecomesTargetedTrigger.exceptChangedBy c))

-- Every SlotName a TriggerCondition names OUTRIGHT: Parun.Engine.Children's
-- triggerSlot, and the slots a damage recipient's PlayerRef reads at arity One
-- (Resolve.playerRefSlots), nested conditions' included.
--
-- What makes the answer worth having is that the reader is SINGULAR.
-- Parun.Engine.Event.Core matches CR 603.7's slot-named condition through
-- Binding.objectSlots, which is Binding.onlyOne and so declines a slot naming
-- several objects rather than picking one of them, and which never consults
-- Binding.groupsOf at all -- so a slot bound as a group is not merely declined
-- but invisible, and the delayed ability never fires, in silence.
--
-- A slot a condition names through a FILTER rather than outright is fenced too,
-- by filterSlotsReadSingly below rather than by this walk: clashesIn folds both
-- over a delayed ability's condition.
triggerConditionSlots :: TriggerCondition.TriggerCondition -> [SlotName.SlotName]
triggerConditionSlots =
  Const.getConst
    . Children.triggerConditionChildren
      Children.triggerLeaves
        { Children.triggerSlot = \slot -> Const.Const [slot],
          Children.triggerPlayer = Const.Const . Map.keys . Map.filter (== SlotArity.One) . Resolve.playerRefSlots,
          Children.triggerNested = Const.Const . triggerConditionSlots
        }

-- Every SlotName a Filter reads SINGLY: Parun.Engine.BoundSlots.singularSlots, the
-- classification the engine's arity lint reads too. Parun.Engine.Count answers
-- IsControllerOfBound through Parun.Engine.Filter.soleInSlot, which declines
-- a slot naming several objects rather than picking one of them, so the atom
-- is False for every candidate and the count is zero, in silence.
--
-- Reported wherever the atom sits, not only where it is ANSWERED. Within one
-- card's own text that is the conservative direction, an atom in one of those
-- other positions naming no slot at all. It says nothing about a position in
-- ANOTHER object's text, which is read for real in a resolution of its own --
-- see clashesIn, which is where that boundary is kept (#2735).
--
-- A keyword's own Filter is not descended into; sweptForSingularSlots below is
-- the argument for that, and every reader reaches this walk through
-- framedSlotsReadSingly beside it (#2741).
filterSlotsReadSingly :: Filter.Type.Filter Keyword.Keyword -> [SlotName.SlotName]
filterSlotsReadSingly = Set.toList . BoundSlots.singularSlots

-- Every Count a player effect holds: the Quantities it carries.
playerEffectCounts :: PlayerEffect.PlayerEffect -> [Count.Type.Count Quantity.Type.Quantity]
playerEffectCounts = Const.getConst . Children.playerEffectChildren Children.playerEffectLeaves {Children.playerQuantity = Const.Const . quantityCounts}

-- The Filters a DamagePattern carries -- its source half and its printed
-- recipient half, the two axes of that type that ARE predicates over an object.
damagePatternFilters :: DamagePattern.DamagePattern -> [Filter.Type.Filter Keyword.Keyword]
damagePatternFilters pattern_ = DamagePattern.whatSource pattern_ : Maybe.maybeToList (DamagePattern.whatRecipient pattern_)

-- CR 613.11: which objects a player effect names -- a cost modifier's (CR
-- 601.2f), a timing permission's (CR 601.3b) or a countering prohibition's (CR
-- 701.6a).
playerEffectFilters :: PlayerEffect.PlayerEffect -> [Filter.Type.Filter Keyword.Keyword]
playerEffectFilters playerEffect = case playerEffect of
  -- CR 601.2f at either moment: the criterion names the SPELL or the ability's
  -- SOURCE PERMANENT. The two target Filters (Kopala's "that target a Merfolk",
  -- Dwarven Mauler's "that target this creature", Hinata's "for each target")
  -- ask about a chosen TARGET instead, but Parun.Engine.PlayerEffect builds the
  -- same Context for them, so the same framing and the same atom vocabulary
  -- apply. An addition's components carry one each ("sacrifice a SWAMP"), held
  -- to a printed component's standard through costComponentFilters. The
  -- subject's criteria are not returned: neither a rule-702 designator nor CR
  -- 605.1a's or 606.2's classification is a Filter. A `perEach` or per-target
  -- count's Filters are read with the same Context, so they take the same
  -- framing.
  PlayerEffect.ModifyCost (CostModifier.MkCostModifier _ f targets _ perTarget perEach _ _ change) ->
    f
      : Maybe.maybeToList targets <> foldMap (pure . PerTarget.matching) perTarget <> foldMap (fmap snd . quantityFilters) (Maybe.maybeToList (PerTarget.each =<< perTarget) <> Maybe.maybeToList perEach) <> case change of
        CostChange.Add addition -> Foldable.concatMap costComponentFilters (CostAddition.components addition)
        CostChange.Increase _ -> []
        CostChange.AtLeast _ -> []
        CostChange.Reduce _ -> []
  -- The criterion names the ability's SOURCE PERMANENT, a cost modifier's
  -- framing; the cost's components are a printed component's.
  PlayerEffect.AlternativeKeywordCost alternative ->
    AlternativeKeywordCost.criterion alternative : Foldable.concatMap costComponentFilters (Cost.Type.components (AlternativeKeywordCost.cost alternative))
  PlayerEffect.CantCastSpells -> []
  PlayerEffect.CantActivateAbilities f _ -> [f]
  PlayerEffect.CantCastMoreThan f _ _ -> [f]
  -- CR 305.2's count of extra land plays is a Quantity, whose Filters take the
  -- row's Context, SetMaximumHandSize's below; it never names which spells.
  PlayerEffect.PlayAdditionalLands (LandAllowance.Additional extra) -> fmap snd (quantityFilters extra)
  PlayerEffect.PlayAdditionalLands LandAllowance.AnyNumber -> []
  PlayerEffect.NoMaximumHandSize -> []
  -- CR 402.2's set reads a Quantity, whose Filters (Winter, Misanthropic
  -- Guide's cards in your graveyard) take the row's Context, as a `perEach`'s
  -- do. The other two number-carrying arms carry a bare count of cards: each
  -- names by how much that number moves, never which spells.
  PlayerEffect.SetMaximumHandSize limit -> fmap snd (quantityFilters limit)
  PlayerEffect.IncreaseMaximumHandSize _ -> []
  PlayerEffect.IncreaseDevotion _ -> []
  PlayerEffect.ReduceMaximumHandSize _ -> []
  -- CR 500.5 carries a ManaFilter, not a Filter: the set it names is MANA, and
  -- this traversal is about the spells a player effect names.
  PlayerEffect.DontLoseUnspentMana {} -> []
  PlayerEffect.LoseLifeForUnspentMana -> []
  PlayerEffect.MayPayLifeForMana {} -> []
  PlayerEffect.MayPayLifeForSymbol _ -> []
  -- CR 609.4b's ManaFilter and set of types name MANA, for the same reason; its
  -- `scope` names spells or ability sources.
  PlayerEffect.SpendManaAsThough clause -> case SpendManaAsThough.scope clause of
    SpendScope.EveryPayment -> []
    SpendScope.Casting spell -> [spell]
    SpendScope.Activating (ActivationScope.MkActivationScope source lentBy) -> source : Maybe.maybeToList lentBy
  -- CR 702.18a / 702.11c's scope is a PlayerScope, not a Filter: the set it names
  -- is players. CR 702.11d's quality is a Filter over the aiming object.
  PlayerEffect.CantBeTargetedBy _ quality _ -> Maybe.maybeToList quality
  -- CR 601.3b's "a spell with certain qualities", which is a Filter over the
  -- spell exactly as a cost modifier's is (Vedalken Orrery's is `And []`).
  PlayerEffect.CastAsThoughItHadFlash f _ -> [f]
  PlayerEffect.SpellsYouCast f _ -> [f]
  PlayerEffect.AdaptIgnoringCounters f -> [f]
  -- CR 601.1a / 601.3b's play-scoped sibling, the same shape (Scout's Warning's
  -- is HasCardType Creature).
  PlayerEffect.MayPlayAsThoughItHadFlash f -> [f]
  -- CR 602.5's rider grant names the permanents it reaches (Birgi's are
  -- creatures you control).
  PlayerEffect.KeywordRiderGrant grant -> [KeywordRiderGrant.permanents grant]
  -- CR 606.3's names the permanent whose loyalty abilities it reaches (The
  -- Wandering Emperor's is `IsSource`).
  PlayerEffect.LoyaltyGrant grant -> [LoyaltyGrant.permanents grant]
  -- CR 602.2's names the permanents it reaches (Piracy's are lands), and CR
  -- 106.6's restriction on the mana names what it may pay for.
  PlayerEffect.MayTapForMana grant -> TapForMana.permanents grant : Foldable.concatMap restrictionFilters (Maybe.maybeToList (TapForMana.restriction grant))
  -- CR 701.6a's "a spell or ability", narrowed by the victim's own qualities
  -- exactly as a cost modifier's is (Spider-Punk's is `And []`, Prowling
  -- Serpopard's is HasCardType Creature), and by the countering object's
  -- (Autumn's Veil's "blue or black spells").
  PlayerEffect.CantBeCountered p -> [CounterProhibition.countered p, CounterProhibition.counterers p]
  -- CR 115's protected permanents and its aiming spells (Autumn's Veil).
  PlayerEffect.RestrictTargeting r -> TargetRestriction.affected r : TargetRestriction.aimers r : Maybe.maybeToList (TargetRestriction.canTargetOnly r)
  -- CR 702.11e's exempted permanents (Detection Tower's creatures).
  PlayerEffect.TargetPastHexproof e -> [HexproofExemption.permanents e]
  -- CR 615.12 narrows by a DamagePattern, two of whose axes are Filters over an
  -- object: the damage's SOURCE (Excruciator's "by this creature", `IsSource`)
  -- and its printed RECIPIENT (Lava Burst's "to a creature"). The kind, the
  -- player relation and the two baked fields beside them are not predicates over
  -- an object. The pattern's authorability is linted by
  -- unpreventablePatternOffends below.
  PlayerEffect.DamageCantBePrevented pattern_ -> damagePatternFilters pattern_
  -- CR 614.9's twin, patterned by the same type and read the same way.
  PlayerEffect.DamageCantBeRedirected pattern_ -> damagePatternFilters pattern_
  -- CR 120.3's "as though its source had", patterned by the same type too.
  PlayerEffect.DamageAsThoughSourceHad pattern_ _ -> damagePatternFilters pattern_
  -- CR 701.23's prohibition narrows by WHOSE library and WHOSE spell or
  -- ability, both PlayerScopes, and by no quality a Filter could state.
  PlayerEffect.CantSearchLibraries _ -> []
  PlayerEffect.SearchesTopOfLibraries _ -> []
  -- CR 702.16a's quality IS a Filter the card writes (The Stasis Coffin's
  -- rule 702.16j "everything"), so it is linted like every other written one.
  PlayerEffect.HasProtectionFrom f -> [f]
  -- The permanents an exemption reaches are a Filter the card writes
  -- (Spider-Verse's Spiders).
  PlayerEffect.StateBasedActionDoesntApply _ exempted -> [exempted]
  PlayerEffect.CantSetSchemesInMotion -> []
  PlayerEffect.PhasesReversed -> []
  PlayerEffect.BlankPlanarDieRollsAreChaos -> []
  PlayerEffect.DrawsFromBottom -> []
  PlayerEffect.TurnOrderReversed -> []
  PlayerEffect.DrawsDuringDrawSteps _ -> []
  PlayerEffect.EntriesTrigger e -> [EntriesTrigger.entrants e, EntriesTrigger.bearers e]
  PlayerEffect.BearersTrigger e -> [BearersTrigger.bearers e]
  PlayerEffect.ControlledWhileSearching -> []
  PlayerEffect.BlocksFromPiles -> []
  PlayerEffect.YouChoose _ _ -> []
  PlayerEffect.ExilesFoundWhileSearching -> []
  PlayerEffect.CantAttackWithCreatures _ -> []
  -- CR 508.1h: the taxed creatures, a counted share's and an "as long as"'s
  -- Filters, as ruleAbilitiesFilters reads a printed cost's.
  PlayerEffect.CostToAttack cost ->
    affectedFilters (AttackCost.subject cost)
      <> fmap snd (perCreatureFilters (AttackCost.perAttacker cost))
      <> foldMap (fmap snd . conditionFilters) (AttackCost.while cost)
  -- CR 509.1d: the same Filters of a cost to block, its attacker filter too.
  PlayerEffect.CostToBlock cost ->
    affectedFilters (BlockCost.subject cost)
      <> fmap snd (perCreatureFilters (BlockCost.perBlocker cost))
      <> Maybe.maybeToList (BlockCost.attackers cost)
      <> foldMap (fmap snd . conditionFilters) (BlockCost.while cost)
  -- CR 601.3a's Filter half, which is exactly a quality of the spell (Damping
  -- Engine's "artifact, creature, or enchantment spells"), and its amount's
  -- (Lavinia, Azorius Renegade's "lands that player controls").
  PlayerEffect.CantCastMatching f amount -> f : foldMap (fmap snd . quantityFilters) amount
  -- CR 702.85b's quality of the exiled card the row may put onto the
  -- battlefield (Averna, the Chaos Bloom's "land card").
  PlayerEffect.PutTappedAsYouCascade f -> [f]
  -- CR 307.5 narrows a MOMENT rather than a class of spell, so there is no
  -- quality here either (Teferi, Mage of Zhalfir).
  PlayerEffect.CastOnlyAtSorcerySpeed -> []
  PlayerEffect.MayForetellDuringAnyTurn -> []
  -- CR 305.1's play-side prohibition, narrowed by the land's own qualities
  -- exactly as the cast-side one above is (City in a Bottle's is an Or of
  -- HasName, Damping Engine's is `And []`).
  PlayerEffect.CantPlayLands f -> [f]
  -- CR 305.1's play-as-copy permission: the played card's qualities, and the
  -- reference card's, read against the printed card (CR 400.11).
  PlayerEffect.PlayAsCopy (PlayAsCopy.MkPlayAsCopy f original) -> [f, original]
  -- CR 601.3's zone permission, narrowed by the card's own qualities exactly as
  -- the timing permission beside it is (Yawgmoth's Will's is `And []`, Garruk's
  -- Horde's "creature spells"). WHOSE zone rides beside the Filter and is no
  -- quality of the card, so it is not a position this lint sweeps. A linked
  -- pool (CR 607.2a) is listed as the IsExiledWithSource atom naming the same
  -- cards, refFilters' EachCardInExiledPile posture. An `amount` count's
  -- Filters take the same framing, as a free-cast grant's below do.
  PlayerEffect.CastFrom grant -> CastFromZone.matching grant : poolFilters (CastFromZone.pool grant) <> Foldable.concatMap costComponentFilters (CastFromZone.additionalCosts grant) <> fmap snd (foldMap withCountersFilters (CastFromZone.entersWith grant)) <> foldMap (fmap snd . quantityFilters) (CastFromZone.amount grant)
  -- CR 305.1's play-side permission narrows nothing: a land play has already
  -- fixed the card type, and Crucible of Worlds' sentence says no more.
  PlayerEffect.PlayLandsFrom _ -> []
  -- CR 702.170f's permission, narrowed by the card's own qualities exactly as
  -- the cast-side one above is (Fblthp, Lost on the Range's "nonland cards").
  PlayerEffect.PlotFrom grant -> [PlotFromZone.matching grant]
  -- CR 118.9's standing alternative cost, narrowed by the spell's own qualities
  -- exactly as the zone permission above is (Omniscience's is `And []`). An
  -- `amount` count's Filters are read with perEachCount's Context, so they
  -- take the same framing; a stated payment's, the zone permission's
  -- additional costs' standard.
  PlayerEffect.PayRatherThanManaCost grant -> FreeCast.spells grant : Foldable.concatMap costComponentFilters (FreeCast.instead grant) <> foldMap (fmap snd . quantityFilters) (FreeCast.amount grant)
  -- CR 101.2's counter prohibition narrows by counter KIND, not by a Filter over
  -- objects: the object-side half of the same printings is
  -- Parun.Types.CounterRestriction, whose affected filter this lint reaches
  -- through Face.counterRestrictions instead.
  PlayerEffect.CantGetCounters _ -> []
  -- CR 705.3's statement narrows by nothing at all: it names a face, a win and
  -- a once-per-turn flag, and no Filter over objects.
  PlayerEffect.StateCoinFlip _ -> []
  -- CR 706.2's modifier narrows by a die size and a number, neither a Filter
  -- over objects. Its CR 706.2a cost holds them, Wall of Fortune's "an untapped
  -- Wall you control" being one.
  PlayerEffect.ModifyDieRoll modified -> foldMap costFilters (ModifiedRoll.cost modified)
  PlayerEffect.AdditionalVotes _ -> []
  PlayerEffect.AdditionalSurveilCards _ -> []
  -- CR 701.21a's quality of a permanent no cast or activation may sacrifice
  -- (Yasharn, Implacable Earth's "nonland permanents").
  PlayerEffect.Cant (ForbiddenAct.PayToCastOrActivate (ForbiddenPayment.Sacrificing criterion) _) -> [criterion]
  PlayerEffect.Cant (ForbiddenAct.CausedTo causing) -> [ForbiddenCausing.matching causing]
  PlayerEffect.Cant _ -> []
  PlayerEffect.RevealsDraw _ -> []
  PlayerEffect.Precluded _ -> []
  PlayerEffect.Shows grant -> Foldable.toList (Shows.matching grant)

-- CR 707.9's "except ..." clauses. The keyword arms reach a Filter
-- through the keyword they name, a defined power and toughness through its
-- Counts, and a stated one through `statedFilters`; CR 707.9b's other arms name
-- the copier's own pair, a name, colours, the absence of a mana cost, and sets
-- over the parts of CR 205.1's type line, none of which narrows anything.
copyExceptionFilters :: (count -> [(Framing, Filter.Type.Filter Keyword.Keyword)]) -> CopyException.CopyException count (GrantedAbility.GrantedAbility Card.Type.Card) -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
copyExceptionFilters statedFilters exception = case exception of
  CopyException.SetPowerToughness (CopyPowerToughness.Numbers (SetPowerToughness.MkSetPowerToughness power toughness)) -> frame Unframed (statedFilters power <> statedFilters toughness)
  CopyException.SetPowerToughness CopyPowerToughness.Own -> []
  -- AffectedSetFramed for cardFilters' characteristic-defining reason.
  CopyException.SetPowerToughness (CopyPowerToughness.Defined defined) ->
    frame AffectedSetFramed (Foldable.concatMap quantityFilters [CharacteristicPT.power defined, CharacteristicPT.toughness defined])
  CopyException.GainKeywords keywords -> Foldable.concatMap keywordFilters (Set.toList keywords)
  CopyException.LoseKeywords keywords -> Foldable.concatMap keywordFilters (Set.toList keywords)
  CopyException.CardTypes {} -> []
  CopyException.AddSubtypes _ -> []
  CopyException.SetSubtypes _ -> []
  CopyException.AddSupertypes _ -> []
  CopyException.RemoveSupertypes _ -> []
  CopyException.SetName _ -> []
  CopyException.SetLoyalty _ -> []
  CopyException.SetColors {} -> []
  CopyException.NoManaCost -> []
  -- CR 707.9c's clause names a characteristic and no keyword either.
  CopyException.DontCopy _ -> []
  -- CR 707.9a's "this ability" carries no payload, so nothing to narrow. The
  -- ability it points at is the resolving one, which this walk reaches where the
  -- card prints it.
  CopyException.GainThisAbility -> []
  -- Nothing HERE, for modificationFilters' GainAbility reason: a quoted ability
  -- is swept by grantedActivatedAbilities, grantedTriggeredAbilities and
  -- grantedStaticAbilities, which keep its Framing (copyGrants).
  CopyException.GainAbility _ -> []

-- CR 614.1c's price for an untapped entry: a reveal's, a behold's, a
-- return's or an exiled card's criterion.
entryPriceFilters :: EntryPrice.EntryPrice -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
entryPriceFilters price = case price of
  EntryPrice.PayLife _ -> []
  EntryPrice.Reveal f -> unframed [f]
  EntryPrice.Behold f -> unframed [f]
  EntryPrice.ReturnToHand f -> unframed [f]
  EntryPrice.PutExiledIntoGraveyard exiled -> unframed [ExiledToGraveyard.filter exiled]

-- CR 208.2b's entry option. The P/T pair narrows nothing; the keywords reach a
-- Filter apiece, copyExceptionFilters' road one rule over.
entryOptionFilters :: EntryOption.EntryOption -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
entryOptionFilters option = Foldable.concatMap keywordFilters (Set.toList (EntryOption.keywords option))

-- The Filters an EntryRewrite carries, on five different axes. CR 201.4a's is the
-- restriction on which cards' names an as-enters name choice may name (Null
-- Chamber's "other than a basic land card name"), a predicate over a CARD in the
-- Oracle card reference rather than over an object on the board -- the same shape
-- Effect.Search's is, and why it belongs in this walk. CR 614.1c's as-enters
-- sacrifice carries one of the ordinary kind, over permanents on the battlefield
-- (Shimatsu the Bloodcloaked's "any number of permanents"). CR 614.1c's as-enters
-- reveal carries a third, over a CARD IN A HAND (Rustic Clachan's "a Kithkin
-- card"). CR 707.5's copy choice carries a fourth, over permanents on the
-- battlefield (Copy Enchantment's "any enchantment"). CR 707.9a's copy exception
-- carries a fifth, through the keyword it grants (a landwalk's). CR 614.1c's
-- as-enters exile carries a sixth, over a CARD IN A GRAVEYARD (Living Lore's "an
-- instant or sorcery card"). None of the six is framed.
--
-- The as-enters host choice is the seventh axis and the one that IS framed:
-- Grifter's Blade's "a creature you control it could be attached to" is
-- evaluated by Parun.Engine.Attach.hostsFor, the same function the two attach
-- opcodes' destinations go through, so it is framed as one, apart from them
-- only in its Context (EntryAttachDestination).
entryRewriteFilters :: EntryRewrite.EntryRewrite (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
entryRewriteFilters entryRewrite = case entryRewrite of
  EntryRewrite.ChooseCardNames f -> unframed [f]
  -- The price's criterion over a card in hand or a beheld object, unframed, and
  -- the waiver's Condition (Fortified Beachhead's "you control a Soldier").
  EntryRewrite.OrTapped (OrTapped.MkOrTapped price unless_ counters) -> entryPriceFilters price <> foldMap conditionFilters unless_ <> foldMap withCountersFilters counters
  -- CR 614.1c's as-enters exile carries a criterion over a CARD IN A GRAVEYARD
  -- (Living Lore's "an instant or sorcery card"), the reveal's axis one zone over
  -- and unframed with it.
  EntryRewrite.ExileFromGraveyard (ExileFromGraveyard.MkExileFromGraveyard f _players count _orGraveyard kinds each) -> unframed [f] <> foldMap quantityFilters (HowMany.quantity count) <> Foldable.concatMap counterKindFilters kinds <> quantityFilters each
  -- CR 614.1c's as-enters host choice, evaluated by Parun.Engine.Attach.hostsFor
  -- against a view whose `canHostSubject` is filled in -- the same position
  -- Effect.AttachTarget's destination is, so the same Framing. The one arm of
  -- this walk that is framed.
  EntryRewrite.EntersAttachedTo f -> [(EntryAttachDestination, f)]
  -- CR 707.5's eligible set -- Clone's "any creature", Copy Enchantment's "any
  -- enchantment" -- is a criterion over permanents on the battlefield, so it
  -- belongs in this walk; asCopyFilters says what else the payload holds.
  EntryRewrite.AsCopy asCopy -> asCopyFilters asCopy
  -- CR 208.2b's options grant KEYWORDS, and a keyword may carry a Filter of its
  -- own (CR 702.14c's landwalk) -- the axis the AsCopy arm above reaches through
  -- CR 707.9a, on the payload beside it. Vacuous over `data/cards/` while Primal
  -- Plasma's and Molten Sentry's options grant flying, defender and haste, none of
  -- which carries one; Parun.FilterPositionLintSpec's "CR 702 a keyword's own
  -- filter is framed by the keyword and not by whatever quotes it" plants one and
  -- is what proves the descent.
  EntryRewrite.ChoiceOf options -> Foldable.concatMap entryOptionFilters options
  EntryRewrite.ChoiceByCoinFlip f -> entryOptionFilters (EntryFlip.heads f) <> entryOptionFilters (EntryFlip.tails f)
  EntryRewrite.ChooseQuality _ quality -> chosenQualityFilters quality
  EntryRewrite.ChoosePlayer {} -> []
  EntryRewrite.ReadAhead -> []
  -- CR 614.1c's amount is a Quantity (Undergrowth Scavenger's "equal to the number
  -- of creature cards in all graveyards"), so a Count inside it holds card text on
  -- the same axis EntryRiders' counts do -- riderFilters walks those, and this
  -- walks this.
  -- EVERY kind's amount, since the row carries a map of them (#2314) -- and
  -- every KIND, the map's keys being CR 122.1b's, any of which may be a whole
  -- Keyword carrying a Filter; see #2728.
  EntryRewrite.WithCounters w -> withCountersFilters w
  -- The pool the choice is made from, the arm above's map.
  EntryRewrite.ChoiceOfCounters choice -> withCountersFilters (ChoiceOfCounters.from choice)
  -- The permanents on the battlefield the kinds are read off.
  EntryRewrite.WithCounterOfEachKind f -> unframed [f]
  -- BOTH halves of CR 614.1c's grant-bearing sentence: the counters take
  -- WithCounters' sweep, and the granted keywords are the option arms' payload
  -- without the choice around it, reached the same way.
  -- The quoted abilities are swept by grantedModifications instead
  -- (replacementGrants), for copyExceptionFilters' GainAbility reason.
  EntryRewrite.EntersWith e -> foldMap withCountersFilters (EntersWith.counters e) <> Foldable.concatMap keywordFilters (Set.toList (EntersWith.keywords e))
  EntryRewrite.UnderControlOf _ -> []
  EntryRewrite.Riot -> []
  EntryRewrite.Unleash -> []
  EntryRewrite.Sunburst -> []
  EntryRewrite.ModularSunburst -> []
  EntryRewrite.Bloodthirst _ -> []
  EntryRewrite.Tribute _ -> []
  EntryRewrite.Compleated _ -> []
  EntryRewrite.EntersTapState _ -> []
  EntryRewrite.Prepared -> []
  EntryRewrite.EntersAttacking -> []
  -- The cap is a Quantity, reaching Filters the way withCountersFilters' do.
  EntryRewrite.PayAnyLife cap -> foldMap quantityFilters cap
  EntryRewrite.EntersTransformed -> []
  -- ALL FOUR fields: the permanents the sacrifice may take, CR 122.1b's kind
  -- the entering permanent takes one of per sacrifice, which may be a whole
  -- Keyword carrying a Filter (see #2728), and the multiplier and the size beside
  -- them, Quantities that reach Filters the way withCountersFilters' do.
  EntryRewrite.ActOnPermanents (ActOnPermanents.MkActOnPermanents f kind each _ _ size) -> unframed [f] <> Foldable.concatMap counterKindFilters (Maybe.maybeToList kind) <> quantityFilters each <> foldMap (\pt -> quantityFilters (CharacteristicPT.power pt) <> quantityFilters (CharacteristicPT.toughness pt)) size
  EntryRewrite.PayToEnter (PayToEnter.MkPayToEnter _ f _) -> unframed [f]
  EntryRewrite.RevealAnyNumber (RevealAnyNumber.MkRevealAnyNumber f _ _) -> unframed [f]
  -- CR 614.1c's as-enters effects hold no Filter of their own; the ones inside
  -- them are reached as ordinary effect filters, through cardResolutionEffects.
  EntryRewrite.RunEffects _ _ -> []
  EntryRewrite.InOrder _ rewrites -> foldMap entryRewriteFilters rewrites

-- A row with CR 614.1c's sequence of rewrites, as one row per member, for a
-- reader asking what any member holds.
entryMembers :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
entryMembers replacement = case replacement of
  ReplacementEffect.EntryR (EntryR.MkEntryR matching (EntryRewrite.InOrder _ rewrites)) -> Foldable.concatMap (entryMembers . ReplacementEffect.EntryR . EntryR.MkEntryR matching) (NonEmpty.toList rewrites)
  _ -> [replacement]

-- The Filter a TurnUpRewrite carries. CR 303.4k's destination text -- Gift of
-- Doom's "you may attach it to a creature" -- and NOT framed, even though an
-- attach is what it describes: the enchant-ability narrowing is added by
-- Parun.Engine.Attach.turnUpHosts because rule 303.4k mandates it, so a card
-- writing Filter.CanHostSubject here would be stating a rule rather than its own
-- text. That is why this position is tagged like any other rather than as an
-- attach destination.
turnUpRewriteFilters :: TurnUpRewrite.TurnUpRewrite (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
turnUpRewriteFilters turnUpRewrite = case turnUpRewrite of
  -- entryRewriteFilters' WithCounters arm, on the rewrite that shares the payload.
  -- Vacuous over `data/cards/` while Bubble Smuggler's four +1/+1 counters are the
  -- pool's only authored turn-up rewrite of this shape -- a plain kind and a
  -- literal count, so neither half carries a Filter -- and walked anyway so the
  -- two halves of one payload cannot be swept differently.
  TurnUpRewrite.WithCounters w -> withCountersFilters w
  TurnUpRewrite.MayAttachTo f -> unframed [f]
  TurnUpRewrite.AsCopy asCopy -> asCopyFilters asCopy
  TurnUpRewrite.ChoiceOf options -> Foldable.concatMap entryOptionFilters options

-- The Filters a copy rewrite carries, on either event class (CR 614.1c,
-- 614.1e): the printed noun phrase after "a copy of", and CR 707.9's exceptions,
-- which reach a Filter through a KEYWORD rather than by stating a criterion of
-- their own -- CR 707.9a's gained ability is a Parun.Types.Keyword, and CR
-- 702.14c's landwalk is one that holds a Filter. The CR 614.1d `tapped` flag
-- holds none (Vesuva). CR 707.9e's additional counters hold card text on the
-- WithCounters arm's axis, and CR 707.9f's conditions are Conditions. CR
-- 707.9g's linked trigger is effects, walked as such by
-- replacementRewriteEffects. The duration's condition, if any, is
-- durationFilters'.
asCopyFilters :: AsCopy.AsCopy (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
asCopyFilters asCopy =
  unframed (AsCopy.eligible asCopy : domainFilters (AsCopy.among asCopy))
    <> foldMap copyClauseFilters (AsCopy.clauses asCopy)
    <> foldMap durationFilters (AsCopy.duration asCopy)

-- One clause of a copy exception: its CR 707.9f condition, judged in the copy
-- row's own context (Parun.Engine.Replacement.candidateContext), its exceptions
-- and its CR 707.9e counters.
copyClauseFilters :: CopyClause.CopyClause (GrantedAbility.GrantedAbility Card.Type.Card) -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
copyClauseFilters part =
  foldMap conditionFilters (CopyClause.condition part)
    <> Foldable.concatMap (copyExceptionFilters (const [])) (CopyClause.exceptions part)
    <> foldMap withCountersFilters (CopyClause.counters part)

-- CR 614.1c-e: four replacement patterns narrow by a Filter. CounterPattern.onWhat
-- is "one or more counters would be put on a creature YOU control"; EntryR's
-- whole pattern is one -- CR 614.1c's "as [THIS PERMANENT] enters" (Filter.IsSource)
-- and CR 614.1d's "[Objects] enter [the battlefield] . . ." (Gather Specimens'
-- creature clause) -- and TurnUpR's is CR 614.1e's "as [THIS PERMANENT] is turned
-- face up"; and DamagePattern.whatSource is CR 615.1's shield naming the source it
-- watches, by characteristic (Luminesce) or by identity (Galvanic Blast). The
-- other three narrow by zone, destruction, token or phase, none of which holds
-- one.
--
-- EntryR's and TurnUpR's REWRITES hold one too, on a second axis: each pattern
-- says which objects the replacement applies to, and entryRewriteFilters and
-- turnUpRewriteFilters above say which cards a name choice inside it may name,
-- which permanents an as-enters sacrifice may take, and where CR 303.4k's
-- attachment may land.
replacementEffectFilters :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
replacementEffectFilters replacementEffect = case replacementEffect of
  -- BOTH of the pattern's Filter-bearing fields: the permanents it watches, and
  -- CR 122.1b's kind, which may be a whole Keyword carrying a Filter; see #2728.
  -- `whichKind` is a Maybe, and Nothing there is Doubling Season's ANY kind
  -- rather than a kind holding nothing.
  ReplacementEffect.CounterR (CounterR.MkCounterR counterPattern scaling _) ->
    unframed [CounterPattern.onWhat counterPattern] <> Foldable.concatMap counterKindFilters (Maybe.maybeToList (CounterPattern.whichKind counterPattern)) <> scalingFilters scaling
  ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR zoneChangePattern _ _ _ _ _ counters _) -> unframed [ZoneChangePattern.whatObject zoneChangePattern] <> Foldable.concatMap withCountersFilters counters
  ReplacementEffect.EntryR (EntryR.MkEntryR entryPattern entryRewrite) -> unframed [entryPattern] <> entryRewriteFilters entryRewrite
  -- CR 615.1's shields narrow by their source, which is a Filter over the object
  -- dealing the damage (Luminesce's "black sources and red sources", Galvanic
  -- Blast's `IsSource`), and by their printed RECIPIENT, which is a second
  -- Filter over the object being dealt to (Stormwild Capridor's `IsSource`). The
  -- kind and the baked recipient beside them are not Filters; the amount's
  -- threshold is a Quantity, whose Count may hold one.
  --
  -- The REWRITE holds one too, on a third axis: CR 614.9's printed destination
  -- (Pariah's "enchanted creature") or a counted ceiling's Count, which
  -- damageRewriteFilters below answers.
  ReplacementEffect.DamageR (DamageR.MkDamageR damagePattern rewrite _ _ _) ->
    unframed (DamagePattern.whatSource damagePattern : Maybe.maybeToList (DamagePattern.whatRecipient damagePattern))
      <> foldMap (quantityFilters . ComparedTo.threshold) (DamagePattern.whatAmount damagePattern)
      <> damageRewriteFilters rewrite
  -- CR 614.1a's printed subject (Pyramids' "target land").
  ReplacementEffect.DestructionR (DestructionR.MkDestructionR matching _) -> unframed (Maybe.maybeToList matching)
  -- CR 111.1: what the token being created is (Queen Allenal of Ruadach's
  -- "creature tokens"). The appended token's own Filters are the MINTED
  -- object's, and reach the sweep through replacementMintedCards instead.
  ReplacementEffect.TokenR (TokenR.MkTokenR tokenPattern scaling plus _ _) -> unframed (TokenPattern.whatToken tokenPattern : foldMap tokenPlusFilters plus) <> foldMap scalingFilters scaling
  ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR turnUpPattern _ _ turnUpRewrite) -> unframed [turnUpPattern] <> turnUpRewriteFilters turnUpRewrite
  ReplacementEffect.AttachR (AttachR.MkAttachR attachPattern (AttachRewrite.AsCopy asCopy)) -> unframed [attachPattern] <> asCopyFilters asCopy
  ReplacementEffect.AttachR (AttachR.MkAttachR attachPattern (AttachRewrite.ChooseQuality quality)) -> unframed [attachPattern] <> chosenQualityFilters quality
  ReplacementEffect.TransformR (TransformR.MkTransformR transformPattern _) -> unframed [transformPattern]
  ReplacementEffect.SetInMotionR _ -> []
  -- CR 614.1a's printed subject (Edge of Malacol's "a creature you control").
  ReplacementEffect.UntapR (UntapR.MkUntapR matching _ _) -> unframed (Maybe.maybeToList matching)
  -- A computed scaling's Quantity is the one Filter a life row can hold.
  ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR _ (LifeLossRewrite.Scaled scaling)) -> scalingFilters scaling
  ReplacementEffect.LifeLossR {} -> []
  ReplacementEffect.LifeGainR (LifeGainR.MkLifeGainR _ _ (LifeGainRewrite.Scaled scaling)) -> scalingFilters scaling
  ReplacementEffect.LifeGainR {} -> []
  -- CR 120.3c: the permanent losing the counters, and the kind, which may
  -- carry a Filter as CounterR's does.
  ReplacementEffect.CounterLossR row -> unframed [CounterLossR.onWhat row] <> counterKindFilters (CounterLossR.whichKind row)
  -- The cause's source (Unpredictable Cyclone's "another nonland card"), then
  -- the rewrite's: the wish filter a FromOutsideTheGame rewrite carries (Ring of
  -- Maʼrûf) is CR 400.11c's, so it takes the same framing
  -- Effect.FromOutsideTheGame's does, and a KeepOneOfTopThenDraw count reads one.
  ReplacementEffect.DrawR row ->
    unframed (Maybe.maybeToList (DrawR.sourceFilter row)) <> case DrawR.rewrite row of
      DrawRewrite.FromOutsideTheGame payload -> outsideTheGameFramed [FromOutsideTheGame.filter payload]
      DrawRewrite.GainLife _ -> []
      DrawRewrite.Dredge _ -> []
      DrawRewrite.YouDraw -> []
      DrawRewrite.OthersMayPayLife _ -> []
      DrawRewrite.FromGraveyardOrLose filter_ _ -> unframed [filter_]
      DrawRewrite.RevealUntilChosenKind _ -> []
      DrawRewrite.DrawInstead _ -> []
      DrawRewrite.DiscardThenDrawOrMill -> []
      DrawRewrite.KeepOneOfTopThenDraw keep -> foldMap quantityFilters keep
      DrawRewrite.RunEffects _ _ -> []
  ReplacementEffect.DrawCountR {} -> []
  ReplacementEffect.InstructionR (InstructionR.MkInstructionR _ _ (InstructionRewrite.Scaled scaling)) -> scalingFilters scaling
  ReplacementEffect.InstructionR {} -> []
  ReplacementEffect.DieRollR {} -> []
  ReplacementEffect.PerformerR (PerformerR.MkPerformerR _ _ (InstructionRewrite.Scaled scaling)) -> scalingFilters scaling
  ReplacementEffect.PerformerR {} -> []
  ReplacementEffect.ManaR r -> unframed [ManaR.matching r]
  ReplacementEffect.GameLossR {} -> []
  ReplacementEffect.CounteringR {} -> []
  ReplacementEffect.PlaneswalkR {} -> []
  ReplacementEffect.PhaseR _ -> []

-- CR 614.9's printed destination, the one Filter a damage REWRITE carries, and
-- CR 702.64a's counted ceiling, whose Count holds one (Shield of the Avatar's
-- "creatures you control").
--
-- Exhaustive rather than a wildcard, this file's discipline for a sum: a second
-- rewrite that describes something must be classified here rather than have its
-- Filter go unlinted.
damageRewriteFilters :: DamageRewrite.DamageRewrite (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
damageRewriteFilters rewrite = case rewrite of
  DamageRewrite.RedirectMatching f -> unframed [f]
  DamageRewrite.Redirect _ -> []
  DamageRewrite.RedirectNext _ _ -> []
  DamageRewrite.PreventAll -> []
  DamageRewrite.PreventRemovingShieldCounter -> []
  DamageRewrite.PreventRemovingCounters _ -> []
  DamageRewrite.PreventNext _ -> []
  DamageRewrite.PreventAllBut _ -> []
  DamageRewrite.PreventHalf _ -> []
  DamageRewrite.PreventUpTo _ quantity -> quantityFilters quantity
  DamageRewrite.Scale scaling -> scalingFilters scaling
  -- CR 614.1a's instead-effects hold no Filter of their own; the ones inside
  -- them are reached as ordinary effect filters, through cardResolutionEffects
  -- -- EntryRewrite.RunEffects' answer, and for its reason.
  DamageRewrite.RunEffects _ _ -> []
  DamageRewrite.TurnFaceUp -> []
  DamageRewrite.AlsoToSourceController -> []
  DamageRewrite.HealSourceFirst -> []

-- A computed AddMore's Quantity, the one Filter a scaling can hold.
-- CR 707.2: the permanent a copying token row names (Mirrormind Crown's
-- "equipped creature"); a written token's own Filters are the minted object's.
tokenPlusFilters :: TokenPlus.TokenPlus card -> [Filter.Type.Filter Keyword.Keyword]
tokenPlusFilters plus = case plus of
  TokenPlus.One _ -> []
  TokenPlus.ThatMany _ -> []
  TokenPlus.Instead _ -> []
  TokenPlus.InsteadCopies copied -> [copied]

scalingFilters :: Scaling.Scaling -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
scalingFilters scaling = case scaling of
  Scaling.AddMore quantity -> quantityFilters quantity
  Scaling.Multiply _ -> []
  Scaling.Subtract _ -> []
  Scaling.Halve -> []
  Scaling.Exactly quantity -> quantityFilters quantity

-- A face's printed replacement ability reaches a Filter on a second axis beside
-- the rewrite's: CR 604.2's "as long as" clause counts objects, exactly as the
-- clause on Effect.Replace does (effectFilters' Replace arm) and as a static
-- ability's does (staticAbilityFilters).
--
-- The two axes are framed DIFFERENTLY, which is why this returns tagged pairs
-- where its neighbours return bare Filters: the row's own Filters are read
-- through Parun.Engine.Replacement.candidateContext, which supplies the source's
-- host, and the CR 604.2 clause beside them through
-- Parun.Engine.Projection.replacementsOf, whose bare Filter.contextFor does not.
printedReplacementFilters :: PrintedReplacement.PrintedReplacement Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
printedReplacementFilters printedReplacement =
  frame Unframed (foldMap conditionFilters (PrintedReplacement.condition printedReplacement))
    <> frame ReplacementRowFramed (replacementEffectFilters (PrintedReplacement.effect printedReplacement))
    -- CR 614.1a's instead-effects, a resolution's own positions: the drain runs
    -- them through Parun.Engine.Resolve.Effect.runCarrying, whose context is
    -- effectContext's (Unpredictable Cyclone's Shares CardType Bound).
    <> Foldable.concatMap effectFilters (replacementRewriteEffects (PrintedReplacement.effect printedReplacement))
    -- CR 614.1a's appended token is a whole card, Create's recursion.
    <> Foldable.concatMap (overFaces cardFilters) (replacementMintedCards (PrintedReplacement.effect printedReplacement))

-- Both the subject and CR 508.1c's "unless some condition is met": Blind-Spot
-- Giant's gate carries `Not IsSource`, which is as much card data as the affected
-- set beside it.
--
-- The SIZE-BOUNDING arms have no subject, so they contribute only their gate.
-- Nothing stands in for the missing Affected on purpose: a `Matching Anything`
-- there would report a filter Silent Arbiter does not print.
-- EVERY one of an attachment prohibition's Filter positions -- CR 303.4's
-- restricted permanents, the attachers barred from them and those CR 702.16n's
-- spare leaves standing -- the pairing combatRestrictionFilters'
-- CantBeBlockedBy arm takes over its own two. Its "as long as" is read beside it.
attachRestrictionFilters :: AttachRestriction.AttachRestriction -> [Filter.Type.Filter Keyword.Keyword]
attachRestrictionFilters restriction =
  affectedFilters (AttachRestriction.affected restriction)
    <> [AttachRestriction.attachers restriction]
    <> Maybe.maybeToList (AttachRestriction.spares restriction)

-- CR 502.3's affected set, plus the CR 611.3a "as long as" it applies under
-- (Static Orb's "as long as this artifact is untapped"), whose Count holds a
-- Filter. The set is AffectedSetFramed for combatRestrictionFilters' reason:
-- Parun.Engine.UntapRestriction.gathered matches it through
-- Projection.affectsOn (Imprison This Insolent Wretch's chosen player).
untapRestrictionFilters :: UntapRestriction.UntapRestriction -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
untapRestrictionFilters restriction =
  fmap ((,) AffectedSetFramed) (affectedFilters (UntapRestriction.affected restriction))
    <> foldMap conditionFilters (UntapRestriction.while restriction)

-- CR 508.1d's subject and the attackers its declaration condition names (War's
-- Toll), plus the CR 604.2 clause the second reading of that rule rides on
-- (Otarian Juggernaut's threshold), whose Count holds a Filter.
attackRequirementFilters :: AttackRequirement.AttackRequirement -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
attackRequirementFilters requirement =
  unframed (affectedFilters (AttackRequirement.subject requirement) <> foldMap affectedFilters (AttackRequirement.ifAttacking requirement))
    <> foldMap conditionFilters (AttackRequirement.while requirement)

combatRestrictionFilters :: CombatRestriction.CombatRestriction -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
combatRestrictionFilters restriction =
  let -- AffectedSetFramed for staticAbilityFilters' reason: Parun.Engine.CombatRestriction
      -- matches it through Projection.affectsOn, whose context is
      -- SourceContext.sourceContext (Teferi's Moat). The pairwise blockers and
      -- attackers are read in the OTHER creature's frame, so stay Unframed.
      affectedSet = fmap ((,) AffectedSetFramed) . affectedFilters
   in case restriction of
        CombatRestriction.CantAttack (AffectedUnless.MkAffectedUnless affected condition _ amount) -> affectedSet affected <> foldMap conditionFilters condition <> foldMap quantityFilters amount
        CombatRestriction.CantBlock (AffectedUnless.MkAffectedUnless affected condition _ amount) -> affectedSet affected <> foldMap conditionFilters condition <> foldMap quantityFilters amount
        CombatRestriction.CantBeAttacked (AffectedUnless.MkAffectedUnless affected condition _ amount) -> affectedSet affected <> foldMap conditionFilters condition <> foldMap quantityFilters amount
        -- Four positions on the PAIRWISE arm: the attackers restricted, the blockers
        -- barred from them, the gate, and the number they compare against.
        CombatRestriction.CantBeBlockedBy (CantBeBlockedBy.MkCantBeBlockedBy affected blockers _ condition _ amount) -> affectedSet affected <> unframed [blockers] <> foldMap conditionFilters condition <> foldMap quantityFilters amount
        CombatRestriction.CantBlockCreatures (CantBlockCreatures.MkCantBlockCreatures affected attackers condition _) -> affectedSet affected <> unframed [attackers] <> foldMap conditionFilters condition
        -- Two on the attacking one: the creatures restricted and the gate. The
        -- players they may not attack are a PlayerScope and the announcements barred
        -- at those seats are CR 506.3 kinds, both card data with no Filter in them --
        -- so nothing stands in for either here, the size-bounding arms' posture.
        CombatRestriction.CantAttackPlayer (CantAttackPlayer.MkCantAttackPlayer affected _ _ condition _) -> affectedSet affected <> foldMap conditionFilters condition
        -- Three on the "alone" arms: the creatures restricted, the company they
        -- want, read pairwise in the restricted creature's context, and the gate.
        CombatRestriction.CantAttackAlone (AloneUnless.MkAloneUnless affected alongside _ condition _) -> affectedSet affected <> unframed (Maybe.maybeToList alongside) <> foldMap conditionFilters condition
        CombatRestriction.CantBlockAlone (AloneUnless.MkAloneUnless affected alongside _ condition _) -> affectedSet affected <> unframed (Maybe.maybeToList alongside) <> foldMap conditionFilters condition
        CombatRestriction.CantAttackMoreThan (AttackLimitUnless.MkAttackLimitUnless _ _ condition) -> foldMap conditionFilters condition
        -- The attackers a per-attacker bound counts against are an Affected, and
        -- the bound a Quantity (Tromokratis counts creatures).
        CombatRestriction.CantBlockMoreThan (LimitUnless.MkLimitUnless limit _ attackers counting condition) -> quantityFilters limit <> foldMap affectedSet attackers <> foldMap affectedSet counting <> foldMap conditionFilters condition

-- ALL THREE of a blocking requirement's Filter positions -- CR 509.1c's subject
-- axis (Razorgrass Screen), its object axis (Lure) and the CR 604.2 clause the
-- second reading of that rule rides on (Seton's Desire), whose Count holds a
-- Filter. Each is optional, and an absent one contributes nothing rather
-- than a stand-in filter, combatRestrictionFilters' posture for its
-- size-bounding arms.
blockRequirementFilters :: BlockRequirement.BlockRequirement -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
blockRequirementFilters requirement =
  unframed (foldMap affectedFilters (BlockRequirement.subject requirement))
    <> unframed (foldMap affectedFilters (BlockRequirement.attacker requirement))
    <> foldMap conditionFilters (BlockRequirement.while requirement)

-- All three of a blocking permission's Filter positions: the subject it names, CR
-- 604.2's "as long as" gate beside it (Entourage of Trest), and the counted arity
-- (Kemba's Legion).
blockPermissionFilters :: BlockPermission.BlockPermission -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
blockPermissionFilters permission =
  unframed (affectedFilters (BlockPermission.affected permission))
    <> foldMap quantityFilters (BlockPermission.additional permission)
    <> frame Unframed (foldMap conditionFilters (BlockPermission.while permission))

-- WHICH position of a card's text a Filter sits in, for the lints that are about
-- position rather than about the atom. Each atom they police is answered off a
-- field only certain callers fill -- a Filter.View's or a Filter.Context's,
-- which the constructors below name one by one -- so the position IS the
-- soundness question. Most name ONE position; CR 303.4b's names several, which
-- is why this is a tag on the position rather than a Bool.
--
--   * AttachDestination -- the destination of Effect.AttachTarget,
--     Effect.AttachTargetToEach or Effect.AttachAll, the positions evaluated
--     against a view whose `canHostSubject` is filled in
--     (Parun.Engine.Attach.hostsFor, groupHostsFor) and a Context built by
--     Parun.Engine.Resolve.Slots.effectContext. CR 701.3a's atom belongs here
--     and in EntryAttachDestination, and nowhere else.
--   * EntryAttachDestination -- EntryRewrite.EntersAttachedTo's host choice:
--     AttachDestination's view, but a bare Filter.contextFor with no
--     resolution's slots behind it, so CR 110.2's slot atoms are unfilled.
--   * InTargetSlot -- a MODE's target slot filter, the one position matched by
--     Parun.Engine.Target.admittedGiven, one of the two sites that fill
--     Filter.Context.slotControllers and one of the callers that fill
--     Filter.Context.slotNames. CR 110.2's Filter.ControllerRelatesToBound belongs
--     here, in AttachDestination, the other, and in SourceHostFramed (Flame
--     Wave); CR 709.4a's Filter.Shares Name Bound belongs here and
--     in SearchFramed, HandSweepFramed and ResolutionAmountFramed below, the
--     other positions slotNames is filled at and a card writes it in. Their
--     vacuous directions differ: an unfilled slotNames answers False, an
--     unfilled slotControllers answers True. So a misplaced Shares Name Bound
--     admits nothing and a misplaced ControllerRelatesToBound admits everything,
--     so this tag carries more for the second than for the first.
--   * SourceHostFramed -- an EFFECT's Parun.Types.ObjectRef
--     (Parun.Engine.Resolve.Slots.objectRefObjects), which fills
--     Filter.Context.sourceAttachedTo and, being a resolution's own context,
--     everything else effectContext fills too.
--   * StandingHostFramed -- the positions framed by their source outside a
--     resolution: a static
--     ability's CR 604.2 clause (Parun.Engine.Projection.conditionHolds), a
--     triggered ability's CR 603.4 clause
--     (Parun.Engine.Event.Trigger.interveningHolds and Parun.Engine.Stack's CR
--     608.2a re-check), a printed PLAYER ability's own clause, and an activated
--     ability's CR 602.5 one (Parun.Engine.ActivationRestriction.onlyIfHolds).
--
--     Split off SourceHostFramed by #3320 over ONE atom: CR 201.4's
--     Filter.HasChosenName, which Parun.Engine.SourceContext answers here too but
--     whose lint admits only where a card asks. Not a general
--     "these supply nothing" tag -- `hostFramed` treats the two alike, and the
--     intervening "if" fills Filter.Context.slotObjects off the TRIGGER's
--     bindings, which is why isBoundCounts admits it exactly as before.
--
--     A CR 614.1 replacement ROW's own Filters -- its pattern's two and CR
--     614.9's printed destination -- fill the host as well, through
--     Parun.Engine.Replacement.candidateContext (Pariah's "enchanted creature"),
--     and carry ReplacementRowFramed below for the reason that constructor
--     gives.
--
--     A printed replacement's CR 604.2 clause is NOT one of them, though it sits
--     on the same ability: Parun.Engine.Projection.replacementsOf evaluates it
--     through a bare Filter.contextFor. printedReplacementFilters is where that
--     split is made.
--
--     The fifth of those positions carries its OWN constructor below rather than
--     this one, for a reason that is about the lints and not about the rule:
--     `hostFramed` treats the two alike, and only the ObjectRef twin lint tells
--     them apart.
--   * KeywordFramed -- a KEYWORD's own Filter, wherever the keyword is written.
--     One of the two tags applied by the leaf that PRODUCES the Filter rather
--     than by the position that quotes it, which `frame` below is what keeps.
--   * MintedTargetSlot -- the other, and the one keyword payload that is a
--     TARGET SLOT filter: CR 702.6c's equip quality. Answered by
--     Parun.Engine.Target.admittedGiven like InTargetSlot, with the bindings and
--     the chosen player of SlotlessCostFramed, which is to say none.
--   * HandSweepFramed -- ObjectRef.EachCardInHiddenZone's own filter over a hand, one of the
--     positions a card may write CR 709.4a's Filter.Shares Name Bound in (Hour of
--     Glory) and CR 201.4's Filter.HasChosenName in (Cabal Therapy):
--     Resolve.Slots.objectRefObjects matches it through
--     Resolve.Slots.effectContext, which fills the names. Not SourceHostFramed,
--     which the arm's siblings carry, for the ObjectRef twin lint's sake.
--   * ResolvedMatchFramed -- CR 701.17's mill tally filter, a guess's
--     proposition and a cast offer's restriction, positions a card may write CR
--     201.4's Filter.HasChosenName in (Predict, Liar's Pendulum): their arms read the resolution's own
--     context, which fills Filter.Context.sourceChosenNames, as the search arm
--     does. Not SearchFramed,
--     whose other promise -- a view filling Filter.View.canAttachToSubject -- it
--     does not keep.
--   * ClauseGateFramed -- a mode clause's own "if" (Clause.condition), read by
--     Parun.Engine.Resolve.gateHolds through Resolve.Slots.effectContext, so
--     CR 205.3m's Filter.Shares CreatureType Bound answers there (Mudbutton
--     Clanger).
--   * SlotPoolFramed -- a pool of permanents matched through
--     Projection.contextWithSlots over a resolution's slot map, an earlier
--     clause's among them, so CR 205.2a's Filter.Shares CardType Bound answers
--     there: CR 118.12's gate cost, over the map Resolve.Common.gateCostOf
--     builds (Braids, Arisen Nightmare), and CR 701.21a's edict filter, through
--     Replacement.sacrificeCandidates (Fatal Grudge), and CR 608.2d's chosen
--     permanents, through Slots.chosenCandidates. Unframed until that lint
--     admitted it, and Unframed's posture in every other lint.
--   * ChosenEntryHostFramed -- EntryHost.Chosen's filter on a MoveToZone or a
--     CreateCopy, matched through Resolve.Slots.matchingFromAmong in the
--     resolution's own context, so CR 205.3m's Filter.Shares CreatureType Bound
--     answers there (Reins of the Vinesteed). Unframed's posture in every other
--     lint, as SlotPoolFramed's.
--   * RepeatGateFramed -- a RepeatIf's condition, read by
--     Parun.Engine.Resolve.Arms.Zones.repeatIf through Resolve.Slots.effectContext
--     and a view filling Filter.View.canEnterBattlefield (Thieves' Auction),
--     which a ChosenCardFromAmong's own filter alone also has.
--   * ResolutionAmountFramed -- an amount a resolution reads through
--     Resolve.Slots.effectContext: CR 119.3's, which the Effect.LoseLife arm
--     reads per recipient, so Filter.Context.slotNames is filled and CR
--     709.4a's Filter.Shares Name Bound answers in its Count filter (Grim
--     Reminder), CR 121.1's, which the Effect.Draw arm reads per drawer
--     (Curse of Surveillance), and CR 701.17a's, which the Effect.Mill arm
--     reads per miller (Fraying Sanity), CR 120.1's, which the Effect.DealDamage
--     arm reads per recipient (Curse of Thirst), CR 119.3's gain, which the
--     Effect.GainLife arm reads per gainer (Aven Shrine), CR 701.9a's, which
--     Discard.Counted reads per discarder (Cabal Shrine), CR 111.1's, which the
--     Effect.Create arm reads per creator (Nantuko Shrine), a PayGate.x,
--     which Resolve.Common.gateCostOf reads (CR 107.3, Cephalid Shrine), and
--     CR 608.2h's bound number, which the Effect.BindAmount arm reads (Evil's
--     Thrall); and the quantities an Effect.ModifyTarget's modification
--     carries, which CR 608.2h locks as it resolves
--     (Parun.Engine.Projection.freezeQuantities), so CR 205.3m's
--     Filter.Shares CreatureType Bound answers there (Shared Animosity).
--   * AffectedSetFramed -- a static ability's or a combat restriction's own
--     affected set, matched by Parun.Engine.Projection.affectsWith through
--     affectedContext, which fills Filter.Context.sourceChosenColors and
--     sourceChosenSubtype (CR 607.2d, Gauntlet of Power, Obelisk of Urd,
--     Teferi's Moat), and a characteristic-defining ability's Counts and a
--     static modification's, read through SourceContext.sourceContext too (CR
--     604.3, Caller of the Hunt; CR 607.3, Strata Scythe).
--   * ActivationCostFramed -- an activated ability's own cost, whose pools in
--     Parun.Engine.Cost and Parun.Engine.Replacement.matchesPermanent fill the
--     same two fields off the source (SourceContext.framedBy, Doom Cannon).
--   * ManaRestrictionFramed -- CR 106.6's restriction on the mana an ability
--     adds, matched by Parun.Engine.Mana.admitsUnder, which fills the source's
--     CR 607.2d choices off the mana unit (Pillar of Origins, Throne of
--     Eldraine).
--   * SpentOnFramed -- a CR 106.6 rider's condition or a spend trigger's
--     spells, matched by Parun.Engine.ManaRider.spentOnMatches, which fills the
--     "you"'s commanders' creature types (CR 903.3e, Path of Ancestry).
--   * TriggerConditionFramed -- a triggered ability's own CR 603.2 trigger
--     condition, matched by Parun.Engine.Event.Match against the bearer through
--     Parun.Engine.SourceContext, which fills the bearer's CR 607.2d choices
--     (Kindred Discovery). Unframed's answer for every other atom.
--   * DepartedPermanentFramed -- a leaves-the-battlefield trigger's departed
--     permanent Filter, TriggerConditionFramed's frame with the bearer's host
--     read off the board before the event (CR 603.10a, Event.Match.leaves).
--   * AttachingHostFramed -- the host Filter of an AttachmentEnd.Neither
--     trigger condition, which Parun.Engine.Event.Match frames with the
--     attachment bound at Binding.attachingObject (Eriette, the Beguiler's
--     "that Aura's mana value").
--   * StoredClassFramed -- a combat restriction's class a resolution stores
--     (RestrictedCreatures.Matching, AimedAt.permanents, ForbidBeingBlocked's
--     affected), baked by Parun.Engine.Resolve.Common.storedClass and then
--     matched through Projection.sourceContext (Parun.Engine.RestrictedCreatures.covered,
--     Parun.Engine.CombatRestriction's storedEvasions and cantAttackPermanent),
--     which fills the source's host through CR 608.2h (Wings of Hubris).
--     Unframed's answer for every other atom but CR 110.2's
--     Filter.ControllerRelatesToBound, which the bake writes in (Mark for Death).
--   * StoredBlockersFramed -- ForbidBeingBlocked's blockers, baked as
--     StoredClassFramed's class is but matched in the ATTACKER's frame
--     (Projection.pairwiseContext), where the source's host is unknown.
--   * ChosenSourceFramed -- CR 609.7a's chosen source on a prevention or
--     redirection effect, matched against each candidate by
--     Parun.Engine.Resolve.Common.damageSourceCandidates through
--     Resolve.Slots.effectContext and rechecked at the damage event (CR 615.9)
--     by Parun.Engine.Replacement.matchesDamageSource in the row's
--     candidateContext; both fill the source's CR 607.2d choices (Story
--     Circle).
--   * SelfReductionFramed -- the count and condition of CR 601.2f's reduction a
--     spell applies to its own cost, read by Parun.Engine.Cost.selfReductions, which fills
--     Filter.Context.couldProduce (Obsidian Charmaw). Unframed's answer for
--     every other atom.
--   * Unframed -- everything else.
--
-- CR 303.4a's enchant slot (Face.enchant) is Unframed rather than InTargetSlot,
-- and that is the load-bearing call: it is a TargetSlot, but two of its readers
-- reach Target.admittedRecipients, which passes NO bindings, so slotNames and
-- slotControllers are both empty there -- Parun.Engine.Attach.attachmentFor's CR
-- 303.4j move and Parun.Engine.Sba.stillLegalEnchant's CR 303.4c check. A
-- Shares Name Bound written into an enchant ability would answer one way at CR
-- 601.2c and another way at every later reading; a ControllerRelatesToBound would do
-- the same in the widening direction, admitting every host at those later
-- readings, so this tag is what refuses the atom rather than merely narrowing it.
-- Modification.GainEnchant's granted slot lands Unframed the same way, through
-- modificationFilters below.
data Framing
  = Unframed
  | AttachDestination
  | EntryAttachDestination
  | InTargetSlot
  | SourceHostFramed
  | -- | CR 604.2's, CR 603.4's and a printed player ability's own Filters: the
    -- positions framed by their source outside a resolution. See the overview
    -- above for the evaluators and for what the split buys.
    StandingHostFramed
  | -- | CR 603.4's intervening "if": StandingHostFramed's frame, plus the
    -- trigger's own slots (Projection.framedByBindings), at both checks.
    InterveningFramed
  | -- | A printed or granted PLAYER ability's own effect Filters, read through
    -- Parun.Engine.PlayerEffect.contextFor off the row `applying` returns: the
    -- source's host and its CR 607.2d choices (Parun.Engine.SourceContext) are
    -- both supplied (Oppressive Rays, Null Chamber, Runed Halo).
    PlayerEffectFramed
  | -- | Effect.AffectPlayers' effect Filters, a CR 611.2c stored row's: the same
    -- evaluator as PlayerEffectFramed, so the source's choices are supplied
    -- through CR 608.2h (Conjurer's Ban), but not host-framed, a resolved
    -- spell having no permanent behind it to be attached to anything.
    StoredPlayerEffectFramed
  | -- | CR 701.23's search filter, the one position whose evaluator supplies the
    -- object a CR 701.3a question can be asked ABOUT from the candidate's side:
    -- Parun.Engine.Resolve's Effect.Search arm overlays
    -- Filter.View.canAttachToSubject with the object or player Parun.Types.Search.subject
    -- names -- the searching ability's own source, or a slot the resolution
    -- bound.
    --
    -- It is also the second position that fills Filter.Context.slotNames: that
    -- arm takes its context from the resolution (Resolve.effectContext), so CR
    -- 709.4a's Filter.Shares Name Bound answers here as it does in a target slot
    -- (Bifurcate).
    --
    -- CR 702.29e's typecycling filter is deliberately NOT one, though
    -- Parun.Engine.Keyword turns it into an Effect.Search that would answer: the
    -- card writes it as a keyword payload, so it is tagged where cardFilters
    -- reaches it. The mistagging can only REJECT a legal card, never admit an
    -- unanswerable one, and no printing writes the atom there.
    SearchFramed
  | -- | A CR 614.1 replacement ROW's own Filters -- its DamagePattern's source
    -- and printed-recipient halves, CR 614.9's printed destination, an entry
    -- pattern, and every other Filter a ReplacementEffect holds. Every one of
    -- them is read through Parun.Engine.Replacement.candidateContext, so the
    -- source's host IS supplied and `hostFramed` below admits this exactly as it
    -- admits SourceHostFramed.
    --
    -- A constructor of its own only because effectFilters' SourceHostFramed
    -- positions are compared, tag for tag, against effectObjectRefs' by the twin
    -- lint below -- SourceHostFramed inside an Effect means "an ObjectRef's
    -- filter" to that lint, and a stored Effect.Replace's row would otherwise
    -- appear on one side of the comparison and not the other.
    ReplacementRowFramed
  | -- | CR 400.11c's wish filter -- Effect.FromOutsideTheGame's -- and CR 201.4a's
    -- naming restriction, Effect.ChooseCardName's: the card-authored positions whose
    -- candidate is a printed FACE rather than an object in the game: matched by
    -- Parun.Engine.Event.Outside.eligible and by Parun.Interpreter.legalCardName,
    -- each against Parun.Engine.Projection.View.viewOfCard. Marked not because their
    -- evaluators FILL a field the others leave empty but because that candidate
    -- view leaves one empty which every other position fills -- `identity` -- so
    -- Filter.IsBound is a silent False in these and nowhere else.
    OutsideTheGameFramed
  | -- | A KEYWORD's own Filter -- CR 702.29e's typecycling predicate, CR 702.11d's
    -- "hexproof from", a cost-carrying keyword's CostComponent.Sacrifice, and CR
    -- 122.1b's keyword counter, which carries a whole Keyword. Read off a
    -- continuous effect or off the printed face, and never in a context carrying
    -- the resolution's SLOTS -- sweptForSingularSlots below is where that is
    -- argued. `hostFramed` below is the conservative half of the same posture:
    -- the CR 702.16e route does reach a context filling the source's host, and
    -- refusing the atom anyway only narrows what a card may write.
    --
    -- The one constructor applied at the LEAF that produces the Filter rather
    -- than at the position that quotes it, which is what `frame` below exists
    -- for: a keyword counter's Filter is reached through counterKindFilters from
    -- positions that are themselves framed, and the quoting position's promise is
    -- not the keyword's.
    KeywordFramed
  | -- | A COST paid with NO ANNOUNCEMENT behind it, so Parun.Engine.Cost.pay
    -- hands its pools no slots (Cost.announcedSlots is empty for it) and
    -- Filter.IsBound there is a silent False -- exactly as it is under
    -- OutsideTheGameFramed, and for the mirror-image reason: the candidate is
    -- an object all right, but no slot of any announcement names it.
    --
    -- The positions: CR 116.2d's ignore cost, paid by Parun.Engine.Ignore; CR
    -- 116.2c's UntilPaid price, paid by Parun.Engine.EndEffect; and CR 508.1h's
    -- and CR 509.1d's per-creature combat tolls, paid by
    -- Parun.Engine.Cost.payTagged. Each is unanswerable by the RULE and not
    -- merely by this engine: a special action uses no stack (CR 116.1), and a
    -- declaration announces no target. The ignore cost was tagged first, see
    -- #2883; the toll and the price last, see #2927. CR 118.12's gate cost was
    -- here too (#2881) until Parun.Engine.Resolve.Effect.payGatePaidBy handed it the
    -- resolving object's slots.
    --
    -- NOT the costs an announcement pays -- CR 601.2f's additional cost, CR
    -- 118.9's alternative, an activated ability's own, and CR 613.11's two
    -- added lists -- which are Unframed: CR 601.2c chooses the targets before
    -- CR 601.2h pays, Parun.Engine.Cast and Parun.Engine.Activate stamp them on
    -- the stack object first, and Cost.announcedSlots reads them there. The two
    -- cast positions were tagged here between #2883 and #2924, when no cost saw
    -- a slot. Synthetic Spiteful Rite and Synthetic Spiteful Altar are the cards
    -- (Parun.CostSpec's "Synthetic Spiteful Rite" group).
    SlotlessCostFramed
  | -- | A keyword PAYLOAD Filter that rule 702 transplants into the target slot
    -- of an ability it mints -- CR 702.6c's equip quality, the only one, which
    -- Parun.Engine.Keyword.equip conjoins with rule 702.6a's "you control".
    --
    -- Neither of its neighbours. Not KeywordFramed, whose whole argument is that
    -- no evaluator of a keyword's payload supplies a slot-carrying Context: this
    -- one is answered by Parun.Engine.Target.admittedGiven like any target slot.
    -- Not InTargetSlot either, because the minted ability has ONE slot and no
    -- announcement behind it, so the bindings that position's atoms compare
    -- against are empty -- Filter.Context.slotNames, slotControllers and
    -- carrierStickers are all unfilled, exactly as they are for a
    -- SlotlessCostFramed cost.
    --
    -- So every atom lint treats it as an offence and the sweep still reaches it,
    -- which is the conservative direction on both axes: a card writing CR
    -- 123.6's carrier stickers, CR 709.4a's bound name, CR 110.2's bound
    -- controller or CR 115.10a's bound object into an equip quality is rejected
    -- rather than silently vacuous.
    MintedTargetSlot
  | -- | A Filter an effect matches against cards it has already named rather
    -- than candidates it is choosing among, and not as an ObjectRef's: CR
    -- 701.17's mill TALLY (Predict), a guess's proposition (Liar's Pendulum) and
    -- a CR 608.2g cast offer's restriction (CastOffer.restriction, Counterlash).
    -- One of the positions a CARD may write CR 201.4's chosen name in:
    -- Parun.Engine.Resolve.Arms.Zones's Effect.Mill and Effect.Guess arms build
    -- their context through Resolve.Slots.effectContext, which fills
    -- Filter.Context.sourceChosenNames, exactly as the Effect.Search arm does.
    --
    -- Not SearchFramed, whose other promise this position does not keep:
    -- Filter.View.canAttachToSubject is unfilled here, so CR 701.3a's atom would
    -- be a silent False. Not Unframed either, which is what it was until the
    -- chosen name became answerable.
    ResolvedMatchFramed
  | -- | CR 608.2c's hand SWEEP filter -- ObjectRef.EachCardInHiddenZone's, one of the
    -- positions a card may write CR 709.4a's Filter.Shares Name Bound in (Hour of
    -- Glory): Parun.Engine.Resolve.Slots.objectRefObjects matches it in the
    -- resolution's own context (Resolve.Slots.effectContext), so
    -- Filter.Context.slotNames is filled.
    --
    -- Not SourceHostFramed, which every other ObjectRef Filter carries, for the
    -- ObjectRef twin lint's sake.
    HandSweepFramed
  | -- | CR 608.2c's clause "if", evaluated in the resolution's own context. See
    -- the overview above.
    ClauseGateFramed
  | -- | A gate cost's or an edict's pool, matched over the resolution's slots
    -- (CR 118.12, 701.21a). See the overview above.
    SlotPoolFramed
  | -- | A RepeatIf's condition, evaluated in the resolution's own context. See
    -- the overview above.
    RepeatGateFramed
  | -- | An amount evaluated in the resolution's own context: CR 119.3's
    -- per-recipient life loss, CR 120.1's damage, CR 608.2h's locked
    -- modification. See the overview above.
    ResolutionAmountFramed
  | -- | A static ability's or a combat restriction's own affected set. See the
    -- overview above.
    AffectedSetFramed
  | -- | An activated ability's own cost. See the overview above.
    ActivationCostFramed
  | -- | CR 106.6's restriction on added mana. See the overview above.
    ManaRestrictionFramed
  | -- | What mana was spent on, for a rider or a spend trigger. See the overview
    -- above.
    SpentOnFramed
  | -- | A triggered ability's own trigger condition. See the overview above.
    TriggerConditionFramed
  | -- | A leaves-the-battlefield trigger's departed permanent Filter. See the
    -- overview above.
    DepartedPermanentFramed
  | -- | The host Filter of a bystander's attachment trigger. See the overview
    -- above.
    AttachingHostFramed
  | -- | A resolution's stored CR 611.2c combat restriction class. See the
    -- overview above.
    StoredClassFramed
  | -- | A stored CR 509.1b evasion's blocker class. See the overview above.
    StoredBlockersFramed
  | -- | CR 609.7a's chosen source. See the overview above.
    ChosenSourceFramed
  | -- | CR 303.4f's host filter, matched in the resolution's own context. See
    -- the overview above.
    ChosenEntryHostFramed
  | -- | CR 601.2f's reduction a spell applies to its own cost. See the overview
    -- above.
    SelfReductionFramed
  -- Bounded and Enum so the framing coverage case below enumerates
  -- [minBound .. maxBound] rather than a hand-kept list: a constructor added
  -- here joins that case with no edit, which is the tripwire a hand-kept list
  -- would not be (#2741).
  deriving (Bounded, Enum, Eq, Ord, Show)

-- Is this position's Filter swept for a slot read singly (filterSlotsReadSingly
-- above)? Every framing but a keyword's own, which is not: no evaluator of a
-- keyword's payload Filter supplies SLOT OBJECTS, so Filter.IsControllerOfBound
-- reads nothing at any of them. That is the test to put a new evaluator to,
-- rather than a list of today's: the question is what the EVALUATING context
-- holds, not how many builders there are -- Parun.Engine.Projection.framedBySlots
-- has callers across the engine. None reaches a keyword's payload: CR
-- 702.11d and CR 702.16b (Parun.Engine.Target.targetable), CR 702.14c
-- (Parun.Engine.Combat), CR 702.16c/d (Parun.Engine.AttachRestriction), CR
-- 702.16f (Parun.Engine.CombatRestriction) and the CR 702.29e cycling mint's
-- Search filter all evaluate in a context built with no slots, a keyword cost's
-- criterion (Parun.Engine.Cost) in one whose slots are an announcement's targets
-- and never the keyword's own, and the CR 702.16e quality Parun.Engine.Keyword transplants into
-- a DamageR's source half goes through candidateContext on the PERMANENT segment,
-- whose ReplacementCandidate.slots is empty because no resolution installed a
-- printed static ability. Target.slotContext's map is answered only by
-- admittedGiven and lastKnownAdmits, which match a target slot's own Filter --
-- Unframed, InTargetSlot, or, for the one payload rule 702 transplants into a
-- slot (CR 702.6c's equip quality), MintedTargetSlot: never KeywordFramed, which
-- is why that quality carries a framing of its own rather than this one.
-- Filter.HasKeyword is not even a read: it asks Set membership of the whole
-- keyword.
--
-- The lint is conservative everywhere else, reporting the atom wherever it sits
-- rather than only where it is answered, so this is the one exemption and it is
-- stated once. BOTH routes to the sweep now take it: the nested pairs
-- filterSlotsReadSingly's own non-descent into Filter.HasKeyword and
-- Filter.HasCounters already excluded, and the top-level KeywordFramed pairs
-- counterKindFilters hands out, which were swept anyway (#2741).
sweptForSingularSlots :: Framing -> Bool
sweptForSingularSlots framing = case framing of
  KeywordFramed -> False
  Unframed -> True
  AttachDestination -> True
  EntryAttachDestination -> True
  InTargetSlot -> True
  SourceHostFramed -> True
  -- SWEPT, as these positions were under SourceHostFramed before #3320 split them
  -- off: CR 603.4's clause really does read the trigger's slots
  -- (Projection.framedByBindings), and where the other two read none the sweep can
  -- only reject more, SlotlessCostFramed's argument.
  StandingHostFramed -> True
  InterveningFramed -> True
  -- SWEPT, as both were before they were split off: the split is about CR
  -- 607.2d's chosen values, not about slots.
  PlayerEffectFramed -> True
  StoredPlayerEffectFramed -> True
  SearchFramed -> True
  OutsideTheGameFramed -> True
  ReplacementRowFramed -> True
  -- SWEPT, though no slot is readable here at all: what this walk reports is a
  -- BATCH slot read singly, and the atoms it reads are not only Filter.IsBound,
  -- which isBoundCounts rejects outright at this position. Keeping the sweep is
  -- what Unframed did before #2881, and it can only reject more.
  SlotlessCostFramed -> True
  -- SWEPT for the same reason, and here the slot map really is a target slot's
  -- -- it is only the BINDINGS in it that are empty, so a batch slot read singly
  -- is as reportable as at InTargetSlot.
  MintedTargetSlot -> True
  -- SWEPT, and here the slots are a resolution's own: effectContext fills them,
  -- so a batch slot read singly is as reportable as at Unframed, which is the
  -- framing this position carried before.
  ResolvedMatchFramed -> True
  -- SWEPT for ResolvedMatchFramed's reason: effectContext fills the slots here too.
  HandSweepFramed -> True
  -- SWEPT for ResolvedMatchFramed's reason: gateHolds' context carries the slots.
  ClauseGateFramed -> True
  -- SWEPT, as it was while Unframed: gateCostOf hands the cost the slots.
  SlotPoolFramed -> True
  -- SWEPT for ResolvedMatchFramed's reason: repeatIf's context carries the slots.
  RepeatGateFramed -> True
  -- SWEPT for ResolvedMatchFramed's reason: the LoseLife, GainLife, Draw, Mill,
  -- DealDamage, Discard, Create, BindAmount and ModifyTarget arms and gateCostOf read
  -- effectContext.
  ResolutionAmountFramed -> True
  -- SWEPT, as all three were while they were Unframed: the split is about CR
  -- 607.2d's chosen values, not about slots.
  AffectedSetFramed -> True
  ActivationCostFramed -> True
  ManaRestrictionFramed -> True
  -- SWEPT, as it was while Unframed: the split is about CR 903.3e's
  -- commanders, not about slots.
  SpentOnFramed -> True
  TriggerConditionFramed -> True
  DepartedPermanentFramed -> True
  -- SWEPT: the framing fills one slot, Binding.attachingObject.
  AttachingHostFramed -> True
  -- SWEPT, as it was while Unframed: the split is about CR 110.2's bake.
  StoredClassFramed -> True
  -- SWEPT, as StoredClassFramed is: the split is about the source's host.
  StoredBlockersFramed -> True
  -- SWEPT, as it was while Unframed: the split is about CR 607.2d's chosen
  -- values, not about slots.
  ChosenSourceFramed -> True
  -- SWEPT for ResolvedMatchFramed's reason: matchingFromAmong reads effectContext.
  ChosenEntryHostFramed -> True
  -- SWEPT, as it was while Unframed: the split is about CR 106.7, not slots.
  SelfReductionFramed -> True

-- filterSlotsReadSingly against a TAGGED position, and the one funnel every
-- reader of that walk goes through, so two routes to the same keyword filter
-- cannot answer differently.
framedSlotsReadSingly :: (Framing, Filter.Type.Filter Keyword.Keyword) -> [SlotName.SlotName]
framedSlotsReadSingly (framing, predicate)
  | sweptForSingularSlots framing = filterSlotsReadSingly predicate
  | otherwise = []

-- Whether a loop names the player its walk starts with (Thieves' Auction).
startsWithAPlayer :: ForEach.ForEach effect -> Bool
startsWithAPlayer loop = case ForEach.order loop of
  LoopOrder.StartingWith _ _ -> True
  LoopOrder.Apnap -> False
  LoopOrder.ByController -> False

-- Tag a Filter position as UNFRAMED -- one none of the framings above applies
-- to, which is every position in the type except the ones they name.
-- The Filter a per-quality bound holds: Sanar, Innovative First-Year's
-- permanents whose colors bound the picks, or Hurkyl, Master Wizard's spells
-- whose card types do.
onePerFilters :: OnePer.OnePer -> [Filter.Type.Filter Keyword.Keyword]
onePerFilters per = case per of
  OnePer.ColorAmong among -> [among]
  OnePer.Owner -> []
  OnePer.CardType among -> foldMap (pure . KeywordTally.filter) among

unframed :: [Filter.Type.Filter Keyword.Keyword] -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
unframed = fmap ((,) Unframed)

-- A Parun.Types.RestrictedCreatures' Filters: a Named arm is an effect's
-- ObjectRef, and a Matching class is a stored one (StoredClassFramed).
restrictedFilters :: RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
restrictedFilters restricted = case restricted of
  RestrictedCreatures.Named ref -> frame SourceHostFramed (objectRefFilters ref)
  RestrictedCreatures.Matching f -> [(StoredClassFramed, f)]

-- Tag a Filter position as an EFFECT's ObjectRef -- one whose evaluator supplies
-- the SOURCE's host AND the resolution's own state. An ObjectRef's own Filter is
-- always one, whatever
-- effect carries it, because Parun.Engine.Resolve.Slots.objectRefObjects is the single
-- site that turns an ObjectRef into objects.
sourceHosted :: [Filter.Type.Filter Keyword.Keyword] -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
sourceHosted = fmap ((,) SourceHostFramed)

-- Tag a Filter position as a SEARCH's, the one position whose evaluator supplies
-- Filter.View.canAttachToSubject (CR 701.3a from the candidate's side).
searchFramed :: [Filter.Type.Filter Keyword.Keyword] -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
searchFramed = fmap ((,) SearchFramed)

-- Tag a Filter position as a WISH's -- matched against a printed face rather than
-- against an object (CR 400.11c).
-- The Filters a choice of a quality states: an exiled card's, listed beside
-- the pile as ObjectRef.EachCardInExiledPile's are.
chosenQualityFilters :: ChosenQuality.ChosenQuality Keyword.Keyword -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
chosenQualityFilters quality = case quality of
  ChosenQuality.Colors {} -> []
  ChosenQuality.Subtype {} -> []
  ChosenQuality.CardType {} -> []
  ChosenQuality.Number {} -> []
  ChosenQuality.Parity -> []
  ChosenQuality.Word _ -> []
  ChosenQuality.Letter -> []
  ChosenQuality.ExiledCard pile cards -> unframed [Filter.Type.IsExiledWithSource pile, cards]
  ChosenQuality.CardName names -> unframed [names]

outsideTheGameFramed :: [Filter.Type.Filter Keyword.Keyword] -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
outsideTheGameFramed = fmap ((,) OutsideTheGameFramed)

-- Tag a Filter position as a COST paid with no announcement behind it -- the
-- positions SlotlessCostFramed names.
slotlessCost :: [Filter.Type.Filter Keyword.Keyword] -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
slotlessCost = fmap ((,) SlotlessCostFramed)

-- Tag a Filter position as a KEYWORD's own. One of the two tags applied at the
-- leaf that produces the Filter, keywordFilters, rather than at a quoting
-- position.
keywordFramed :: [Filter.Type.Filter Keyword.Keyword] -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
keywordFramed = fmap ((,) KeywordFramed)

-- Tag a Filter position as a keyword payload rule 702 carries into a MINTED
-- ability's target slot -- CR 702.6c's equip quality, the other tag keywordFilters
-- applies at the leaf.
mintedTargetSlot :: [Filter.Type.Filter Keyword.Keyword] -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
mintedTargetSlot = fmap ((,) MintedTargetSlot)

-- Tag a Filter position as one an effect matches against cards it has already
-- named: a mill TALLY's (CR 701.17), a guess's proposition.
resolvedMatchFramed :: [Filter.Type.Filter Keyword.Keyword] -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
resolvedMatchFramed = fmap ((,) ResolvedMatchFramed)

-- Tag a Filter position as a hand SWEEP's, the one ObjectRef position whose
-- evaluator supplies the resolution's slots but not the source's host.
handSweepFramed :: [Filter.Type.Filter Keyword.Keyword] -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
handSweepFramed = fmap ((,) HandSweepFramed)

-- Apply a quoting position's Framing to filters that are ALREADY tagged, filling
-- in only the ones still Unframed. The lifts above take a bare list, which is
-- the shape of a traversal that cannot reach a keyword; the traversals that can
-- reach one hand back tagged pairs, and a deeper tag wins because the deeper
-- position is the one whose evaluator actually reads the Filter.
--
-- KeywordFramed and MintedTargetSlot are the only tags any of those traversals
-- produces, both from keywordFilters, so "a deeper tag wins" has two cases
-- today; it is written as the general rule because the alternative -- letting
-- the quoting position overwrite -- is the narrowing this replaced, see #2730
-- and #2733.
frame :: Framing -> [(Framing, Filter.Type.Filter Keyword.Keyword)] -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
frame framing = fmap (\(inner, f) -> (if inner == Unframed then framing else inner, f))

-- Every predicate a CR 106.6 restriction can carry. Its own type has a field per
-- payment kind and no traversal, so a lint that reached only one of them would
-- go quiet on the others -- which is why this is a function and not an inlined
-- selector.
restrictionFilters :: ManaRestriction.ManaRestriction -> [Filter.Type.Filter Keyword.Keyword]
restrictionFilters restriction =
  Maybe.maybeToList (ManaRestriction.casts restriction)
    <> Maybe.maybeToList (ManaRestriction.activations restriction)
    <> Maybe.maybeToList (ManaRestriction.unlocks restriction)
    <> Maybe.maybeToList (ManaRestriction.turnsFaceUp restriction)
    <> Maybe.maybeToList (ManaRestriction.foretells restriction)

-- The predicate a CR 106.6 rider carries. A function beside restrictionFilters
-- for the same reason: the two clauses ride Parun.Types.ManaAddition
-- independently, so a lint that reached one would go quiet on the other.
-- Prefixed, because `riderFilters` above is Parun.Types.EntryRiders -- what a
-- permanent enters WITH -- and the two have nothing to do with each other.
--
-- No lint in this module distinguishes a collected rider condition from an
-- uncollected one today: neutralising this function leaves the suite green, so
-- it is here for the next Filter-wide lint rather than for one that exists.
manaRiderFilters :: ManaRider.ManaRider -> [Filter.Type.Filter Keyword.Keyword]
manaRiderFilters rider = [ManaRider.condition rider]

-- What a rider's payload carries: a grant's keyword's and duration's Filters,
-- or its counters', framed as each frames its own.
manaRiderEffectFilters :: ManaRiderEffect.ManaRiderEffect -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
manaRiderEffectFilters effect = case effect of
  ManaRiderEffect.CantBeCountered -> []
  ManaRiderEffect.GainsKeyword keyword duration -> keywordFilters keyword <> durationFilters duration
  ManaRiderEffect.EntersWithCounters counters -> withCountersFilters counters

-- The predicate CR 106.7's "could produce" carries, or "each color among".
manaProductionFilters :: ManaProduction.ManaProduction -> [Filter.Type.Filter Keyword.Keyword]
manaProductionFilters production = case production of
  ManaProduction.OfType _ -> []
  ManaProduction.OneOf _ -> []
  ManaProduction.AnyColor _ -> []
  ManaProduction.Chosen -> []
  ManaProduction.SnowSymbol -> []
  ManaProduction.Noted _ -> []
  ManaProduction.CouldProduce could -> [CouldProduce.among could]
  ManaProduction.Pooled _ -> []
  ManaProduction.ProducedByTapped -> []
  ManaProduction.InCommanderIdentity -> []
  ManaProduction.Circled -> []
  ManaProduction.DraftNoted _ -> []
  ManaProduction.ColorAmong among -> [ColorAmong.among among]
  ManaProduction.ManaCostOf among -> [ManaCostOf.among among]

-- AddMana's and Firebend's shared payload: CR 106.7's group, CR 106.3's
-- count, CR 106.6's restriction, rider and spend trigger.
manaAdditionFilters :: ManaAddition.ManaAddition -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
manaAdditionFilters addition =
  unframed (manaProductionFilters (ManaAddition.production addition))
    <> quantityFilters (ManaAddition.count addition)
    <> fmap ((,) ManaRestrictionFramed) (Foldable.concatMap restrictionFilters (Maybe.maybeToList (ManaAddition.restriction addition)))
    <> fmap ((,) SpentOnFramed) (Foldable.concatMap manaRiderFilters (Maybe.maybeToList (ManaAddition.rider addition)))
    <> foldMap (manaRiderEffectFilters . ManaRider.effect) (ManaAddition.rider addition)
    <> fmap ((,) SpentOnFramed . WhenSpent.casts) (Maybe.maybeToList (ManaAddition.whenSpent addition))

-- Every Filter one effect carries, paired with its Framing. Two arms answer
-- AttachDestination -- Effect.AttachTarget's destination and
-- Effect.AttachTargetToEach's, which with EntryRewrite.EntersAttachedTo's host
-- choice (entryRewriteFilters) are the CARD-AUTHORED Filter positions
-- evaluated against a view whose `canHostSubject` is filled in
-- (Parun.Engine.Attach.hostsFor, from attachmentFor). TurnUpRewrite.MayAttachTo reaches the same evaluator and is
-- still unframed, deliberately: CR 303.4k's enchant-ability conjunct is added by
-- Attach.turnUpHosts because the rule mandates it, so the atom appearing in that
-- card's data would be a card restating a rule. Everywhere else the field is
-- False by construction --
-- Projection.viewOfCard, Projection.viewOfCharacteristics, Filter.playerView and
-- Count's event snapshot all set it so -- because outside an attach there is no
-- subject for CR 701.3a to be about. The MIRROR question, whose fixed object is
-- the host rather than the moving permanent, is Filter.CanAttachToSubject, and
-- SearchFramed marks the one position that answers it.
effectFilters :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
effectFilters effect = case effect of
  -- THE one attach-framed position. CR 701.3a: "An Aura, Equipment, or
  -- Fortification can't be attached to an object or player it couldn't enchant,
  -- equip, or fortify, respectively." Aura Graft's "another permanent it can
  -- enchant".
  Effect.AttachTarget (AttachTarget.MkAttachTarget _ f) -> [(AttachDestination, f)]
  -- Rule 701.3a frames this opcode's destination filter exactly as it frames
  -- AttachTarget's; CR 303.4d only moves whose choice it is.
  Effect.AttachTargetToEach (AttachTarget.MkAttachTarget _ f) -> [(AttachDestination, f)]
  -- The dealer is a SlotName and carries no Filter; a sweep of dealers is
  -- framed like a recipient's ref.
  Effect.DealDamage (DealDamage.MkDealDamage parts _ dealers _ _ _ _ _) -> foldMap (frame SourceHostFramed . objectRefFilters) dealers <> foldMap (\part -> frame SourceHostFramed (objectRefFilters (DamagePart.ref part)) <> frame ResolutionAmountFramed (quantityFilters (DamagePart.quantity part))) parts
  Effect.ModifyTarget (ModifyTarget.MkModifyTarget duration modification ref _) ->
    frame Unframed (durationFilters duration) <> frame Unframed (modificationFilters ResolutionAmountFramed modification) <> frame SourceHostFramed (objectRefFilters ref)
  Effect.ChangeText x -> frame Unframed (durationFilters (ChangeText.duration x))
  -- CR 106.6's two clauses, and every predicate in them: the restriction's half
  -- per payment kind and the rider's condition are each an ordinary
  -- Filter, and collecting one of them would take every lint in this module off
  -- the others. UNFRAMED: each is evaluated against the object being paid for
  -- (Parun.Engine.Mana.admitsUnder for the restriction,
  -- Parun.Engine.ManaRider.uncounterable for the rider), which is neither an
  -- attach destination nor a target slot.
  Effect.AddMana addition -> manaAdditionFilters addition
  Effect.Firebend addition -> manaAdditionFilters addition
  -- THE one search-framed position. CR 701.3a from the candidate's side:
  -- Auratouched Mage's "an Aura card that could enchant it", where the host is
  -- fixed for the whole evaluation and the Aura varies per candidate.
  Effect.Search (Search.MkSearch _ _ _ _ _ f descriptions _ _ counters _ _ _ _ _ _ _ _ portion _ total _) ->
    searchFramed (f : Foldable.toList descriptions)
      -- The entry counters' kinds and counts, riderFilters' first two halves.
      <> Foldable.concatMap counterKindFilters (Map.keys counters)
      <> Foldable.concatMap quantityFilters (Map.elems counters)
      <> Foldable.concatMap quantityFilters (Resolve.searchPortionQuantities portion)
      <> Foldable.concatMap quantityFilters (Resolve.totalCapQuantities total)
  Effect.ExileAllGraveyards -> []
  Effect.Proliferate _ -> []
  Effect.Rethrow -> []
  Effect.RerollStoredResults _ -> []
  -- CR 201.4a's restriction, and the WISH's frame: what judges it is
  -- Parun.Interpreter.legalCardName, on the far side of
  -- Parun.Engine.Engine.runGameAsked, and it matches a printed FACE
  -- (Parun.Engine.Projection.View.viewOfCard) exactly as CR 400.11c's filter does.
  -- The named card is one the reference has. An `among` slot also matches the
  -- restriction against the cards it holds, which are in the game, but a
  -- filter a printed face can answer those can too, so this frame is the
  -- stricter of the two.
  Effect.ChooseCardName (ChooseCardName.MkChooseCardName _ restriction _ _ _) -> outsideTheGameFramed [restriction]
  Effect.ChooseQuality choice -> chosenQualityFilters (ChooseQuality.quality choice)
  -- THE one wish-framed position. CR 400.11c's filter is matched against a
  -- PRINTED FACE (Parun.Engine.Projection.View.viewOfCard) rather than against an
  -- object any of the other framings' evaluators project, which is what makes
  -- Filter.IsBound a silent False in it.
  Effect.FromOutsideTheGame payload -> outsideTheGameFramed [FromOutsideTheGame.filter payload]
  Effect.ExileThisSpell -> []
  -- Only the count's Filters: rule 701.39a describes the candidate pool, so no
  -- Filter on the card names it.
  Effect.Bolster (Bolster.MkBolster quantity _) -> frame Unframed (quantityFilters quantity)
  Effect.Adapt quantity -> frame Unframed (quantityFilters quantity)
  -- Only the count's Filters: rule 701.47a describes the candidate pool, so no
  -- Filter on the card names it.
  Effect.Amass (Amass.MkAmass _ quantity _ _) -> frame Unframed (quantityFilters quantity)
  -- Only the count's Filters: rule 701.68a describes the candidate pool, so no
  -- Filter on the card names it, and a PlayerRef carries none either -- Draw's
  -- arm below answers the same way.
  Effect.Blight (Blight.MkBlight _ quantity _) -> frame Unframed (quantityFilters quantity)
  -- PutCounters' shape above: rule 701.66a's count and the target land's own
  -- Filters, the latter framed by the source's host as every ObjectRef is.
  Effect.Earthbend (Earthbend.MkEarthbend quantity ref) -> frame Unframed (quantityFilters quantity) <> frame SourceHostFramed (objectRefFilters ref)
  -- Rule 701.65a states no count, so the exiled objects' own Filters are all of it.
  Effect.Airbend ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.Assimilate ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.TemptWithTheRing -> []
  Effect.OpenAttraction -> []
  Effect.RollToVisit -> []
  Effect.Planeswalk p -> foldMap (frame SourceHostFramed . objectRefFilters) (Planeswalk.to p)
  Effect.ChaosEnsues ref -> foldMap (frame SourceHostFramed . objectRefFilters) ref
  Effect.RollPlanarDie -> []
  Effect.Abandon -> []
  Effect.SetInMotion ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.ClaimPrize -> []
  Effect.Forage -> []
  Effect.Populate _ -> []
  Effect.TimeTravel -> []
  Effect.Recruit -> []
  Effect.Discover (Discover.MkDiscover _ quantity _) -> frame Unframed (quantityFilters quantity)
  Effect.Learn -> []
  -- The move's answer: the cards' ref is read where the move's is.
  Effect.Cloak (Cloak.MkCloak _ cards _ _ _) -> frame SourceHostFramed (foldMap objectRefFilters cards)
  -- Blight's answer: the count's Filters only.
  Effect.ManifestDread (ManifestDread.MkManifestDread _ quantity _) -> frame Unframed (quantityFilters quantity)
  Effect.Venture {} -> []
  Effect.ExileHandThenDraw -> []
  Effect.Note (NoteKind.Number quantity _) -> frame Unframed (quantityFilters quantity)
  Effect.Note NoteKind.ManaSpent -> []
  -- The edict's pool is Replacement.sacrificeCandidates', matched over the
  -- resolution's slots (Fatal Grudge).
  Effect.PlayerSacrifices (PlayerSacrifices.MkPlayerSacrifices _ who f also quantity _ _ _) -> unframed (Foldable.toList who) <> fmap ((,) SlotPoolFramed) (f : also) <> frame Unframed (quantityFilters quantity)
  -- Unframed: rule 701.38b's listed choices are judged against each candidate
  -- on the battlefield or in a graveyard, which is neither an attach
  -- destination nor a target slot.
  Effect.Bid bid -> frame Unframed (quantityFilters (Bid.opening bid))
  Effect.Vote (Vote.MkVote _ choices _ _) -> case choices of
    VoteChoices.Objects objects -> unframed [VoteObjects.filter objects]
    -- Rule 701.38b's words carry no filter to frame.
    VoteChoices.Words _ -> []
    -- Nor do rule 701.38b's players.
    VoteChoices.Players _ -> []
  -- Unframed: the filter names permanents on the battlefield, judged by the
  -- ordinary projection.
  Effect.ActivateManaAbilities (ActivateManaAbilities.MkActivateManaAbilities _ f) -> unframed [f]
  -- No filter: CR 106.13 moves a pool, and a pool is not a set of objects.
  Effect.MoveMana _ -> []
  -- CR 728.5's exemption is an ObjectRef like every other, and Karn Liberated's
  -- "all non-Aura permanent cards exiled with Karn" states characteristics in it
  -- -- so an empty list here took a Filter a card author writes out of the lint.
  Effect.RestartGame mRef -> frame SourceHostFramed (Foldable.concatMap objectRefFilters (Maybe.maybeToList mRef))
  Effect.ControlPlayerNext _ -> []
  Effect.ControlPlayerThisResolution _ -> []
  Effect.Destroy (Destroy.MkDestroy ref _ _ _ _) -> frame SourceHostFramed (objectRefFilters ref)
  Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect ref _ _ _) -> frame SourceHostFramed (objectRefFilters ref)
  -- The riders reach a Filter by TWO roads one level further down than the
  -- ObjectRef: CR 122.6's counters are keyed by CounterKind, and CR 122.1b's
  -- keyword counter carries a whole Keyword; and each count is a Quantity, which
  -- may carry a Count whose Filter is card text. KEYS AND ELEMS both, therefore
  -- -- a keys-only sweep would leave the counts unlinted. Swept for the reason
  -- canHostSubjects sweeps the same shape -- the lint is about the positions a
  -- card author can write, not about which of them the pool has used.
  Effect.MoveToZone (MoveToZone.MkMoveToZone ref _ riders _ _ placement _ _) -> frame SourceHostFramed (objectRefFilters ref) <> frame Unframed (riderFilters ChosenEntryHostFramed riders <> Foldable.concatMap quantityFilters (Resolve.placementQuantities placement))
  Effect.Draw (Draw.MkDraw _ quantity _ _ _ _) -> frame ResolutionAmountFramed (quantityFilters quantity)
  -- The tally's Filter is a position a card author writes, so the lint reaches
  -- it: rule 729.1's "nonland card" is one of these, and Predict's chosen name
  -- another -- which is why the tally carries ResolvedMatchFramed.
  Effect.Mill (Mill.MkMill _ quantity mTally _) -> frame ResolutionAmountFramed (quantityFilters quantity) <> resolvedMatchFramed (fmap MillTally.filter (Maybe.maybeToList mTally))
  -- The ObjectRef's Filter is a position a card author writes, so the lint
  -- reaches it, as Explore's does. Both halves of CR 701.20 answer alike.
  Effect.Reveal (Reveal.MkReveal ref _ _) -> frame SourceHostFramed (objectRefFilters ref)
  Effect.LookAt (LookAt.MkLookAt ref _ _) -> frame SourceHostFramed (objectRefFilters ref)
  -- The proposition is matched in the resolution's own context, as a mill
  -- tally is, so Liar's Pendulum's chosen name answers there.
  Effect.Guess guess -> case Guess.subject guess of
    GuessSubject.Cards cards -> frame SourceHostFramed (objectRefFilters (CardGuess.cards cards)) <> resolvedMatchFramed [CardGuess.proposition cards]
    GuessSubject.SecretNumber _ -> []
  Effect.Scry (PlayerQuantity.MkPlayerQuantity _ quantity) -> frame Unframed (quantityFilters quantity)
  Effect.Surveil (Surveil.MkSurveil _ quantity _) -> frame Unframed (quantityFilters quantity)
  Effect.Fateseal (PlayerQuantity.MkPlayerQuantity _ quantity) -> frame Unframed (quantityFilters quantity)
  Effect.Clash {} -> []
  Effect.AsYouCascade {} -> []
  -- The ObjectRef's Filter is a position a card author writes, so the lint
  -- reaches it, as PutCounters' does.
  Effect.Explore ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.Assemble ref -> foldMap (frame SourceHostFramed . objectRefFilters) ref
  Effect.Reassemble ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.Crank -> []
  Effect.Arrange (Arrange.MkArrange ref _ _ _ _ _) -> frame SourceHostFramed (objectRefFilters ref)
  Effect.Connive (Connive.MkConnive quantity ref) -> frame Unframed (quantityFilters quantity) <> frame SourceHostFramed (objectRefFilters ref)
  -- The These arm's ref carries a Filter a card author writes -- Amnesia's
  -- "nonland" -- so the lint reaches it, as Reveal's does.
  Effect.Discard subject -> case subject of
    Discard.Counted (CountedDiscard.MkCountedDiscard _ quantity _ _) -> frame ResolutionAmountFramed (quantityFilters quantity)
    Discard.These (TheseDiscard.MkTheseDiscard ref _) -> frame SourceHostFramed (objectRefFilters ref)
    -- The card filter is a position a card author writes -- Borborygmos and
    -- Fblthp's "land" -- read as ObjectRef.ChosenPermanents' is.
    Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard _ (AnyNumberMatching.MkAnyNumberMatching f atMost) _) -> unframed [f] <> frame Unframed (foldMap quantityFilters atMost)
  Effect.LoseLife (LifeLoss.MkLifeLoss _ quantity _ _) -> frame ResolutionAmountFramed (quantityFilters quantity)
  Effect.GainLife (PlayerQuantity.MkPlayerQuantity _ quantity) -> frame ResolutionAmountFramed (quantityFilters quantity)
  Effect.ExchangeLifeTotals _ -> []
  Effect.ExchangeValues (ExchangeValues.MkExchangeValues one other duration) -> frame Unframed (durationFilters duration) <> frame SourceHostFramed (foldMap objectRefFilters (foldMap Resolve.exchangedObjectRefs [one, other]))
  Effect.ExchangeZones _ -> []
  Effect.ExchangeCardZones (ExchangeCardZones.MkExchangeCardZones one other) -> frame SourceHostFramed (objectRefFilters one <> objectRefFilters other)
  Effect.SetLifeTotal (PlayerQuantity.MkPlayerQuantity _ quantity) -> frame Unframed (quantityFilters quantity)
  Effect.LoseGame {} -> []
  Effect.WinGame {} -> []
  Effect.DrawGame {} -> []
  Effect.ReverseTurnOrder {} -> []
  Effect.RedistributeLifeTotals -> []
  Effect.IncreaseSpeed (PlayerQuantity.MkPlayerQuantity _ quantity) -> frame Unframed (quantityFilters quantity)
  Effect.DecreaseSpeed d -> frame Unframed (quantityFilters (SpeedDecrease.quantity d))
  -- CR 111.1's token is a whole card, and every Filter position it has is one a
  -- card author can write -- the same nesting Parun.Codec's round trip walks.
  Effect.Create create -> foldMap (\part -> frame ResolutionAmountFramed (quantityFilters (CreatePart.quantity part)) <> overFaces cardFilters (CreatePart.card part)) (Create.parts create) <> frame Unframed (foldMap (quantityFilters . ShownDie.result) (Create.die create) <> riderFilters Unframed (Create.riders create)) <> frame SourceHostFramed (foldMap objectRefFilters (Create.triggeredAbilitiesOf create))
  -- A DUPLICATE names an object rather than writing a card out, so the Filters
  -- it can carry are the ref's, framed the way CreateCopy's arm below frames its
  -- own.
  Effect.Conjure (Conjure.MkConjure quantity cards _ _ _ _ _) -> frame Unframed (quantityFilters quantity <> conjureReferenceFilters cards) <> foldMap (overFaces cardFilters) (ConjureCards.written cards) <> frame SourceHostFramed (conjureCardsRefFilters cards)
  -- An EachMatching ref's Filter is card text like RequireBlock's below, and the
  -- count's and the riders' Filters are as much card text as Create's. The
  -- exceptions frame themselves, BecomeCopy's arm below.
  Effect.CreateCopy (CreateCopy.MkCreateCopy quantity original riders _ exceptions _ _ _) ->
    frame Unframed (quantityFilters quantity <> riderFilters ChosenEntryHostFramed riders <> copyOriginalReferenceFilters original)
      <> frame SourceHostFramed (copyOriginalFilters original)
      <> Foldable.concatMap (copyExceptionFilters quantityFilters) exceptions
      <> Foldable.concat
        ( do
            CopyOriginal.Defined card <- [original]
            pure (overFaces cardFilters card)
        )
  -- BOTH refs, RequireBlock's arm below: each EachMatching Filter is card text.
  -- The exceptions beside them carry Filters through a KEYWORD, and frame them
  -- themselves (copyExceptionFilters) -- EntryRewrite's AsCopy arm takes the same
  -- walk over the same list.
  Effect.BecomeCopy (BecomeCopy.MkBecomeCopy original subject duration exceptions _) ->
    frame SourceHostFramed (copyOriginalFilters original <> objectRefFilters subject)
      <> frame Unframed (foldMap durationFilters duration <> copyOriginalReferenceFilters original)
      <> Foldable.concatMap (copyExceptionFilters quantityFilters) exceptions
      <> Foldable.concat
        ( do
            CopyOriginal.Defined card <- [original]
            pure (overFaces cardFilters card)
        )
  -- BOTH refs, CreateCopy's arm above: an EachMatching Filter is card text, and
  -- CR 707.10d's candidates are named by one.
  Effect.CopyStackObject (CopyStackObject.MkCopyStackObject ref targets quantity _ exceptions _ carrier) -> frame Unframed (quantityFilters quantity) <> frame SourceHostFramed (objectRefFilters ref <> copyTargetsFilters targets <> foldMap objectRefFilters carrier) <> Foldable.concatMap (copyExceptionFilters quantityFilters) exceptions
  Effect.SetX (SetX.MkSetX value ref) -> frame Unframed (Foldable.concatMap quantityFilters (NewX.quantities value)) <> frame SourceHostFramed (objectRefFilters ref)
  -- The ROW's own Filters are framed for printedReplacementFilters' reason: a
  -- stored row is read through the same
  -- Parun.Engine.Replacement.candidateContext a printed one is, where the
  -- duration and the CR 604.2 clause beside it are not.
  Effect.Replace (Replace.MkReplace duration _ _ condition replacement) -> frame Unframed (durationFilters duration <> foldMap conditionFilters condition) <> frame ReplacementRowFramed (replacementEffectFilters replacement) <> Foldable.concatMap effectFilters (replacementEffectRiders replacement) <> Foldable.concatMap (overFaces cardFilters) (replacementMintedCards replacement)
  Effect.SkipPhase (SkipPhase.MkSkipPhase _ _ _ duration count) -> frame Unframed (durationFilters duration <> quantityFilters count)
  -- The rider's Filters too, for CR 615.5. This is the traversal that dropped
  -- landwalk's payload once, so a nested effect list is exactly what it must not
  -- stop at.
  --
  -- CR 609.7a's chosen source is ChosenSourceFramed (see the overview); the
  -- recipient description is UNFRAMED: Parun.Engine.Replacement evaluates it
  -- against the damage's own recipient, not against this card's frame.
  Effect.LaterPayment (LaterPayment.MkLaterPayment duration _ effects) -> frame Unframed (durationFilters duration) <> Foldable.concatMap effectFilters effects
  --
  -- CR 609.7b's property-named source is ReplacementRowFramed: it becomes the
  -- row's DamagePattern.whatSource, matched in the row's
  -- Parun.Engine.Replacement.candidateContext, which fills the source's CR
  -- 607.2d choices as the row baked them (Avacyn, Guardian Angel).
  Effect.PreventNextDamage (PreventNextDamage.MkPreventNextDamage duration _ ref whatRecipient _ chosenSource whatSource quantity rider) ->
    frame Unframed (durationFilters duration) <> frame Unframed (quantityFilters quantity) <> fmap ((,) ChosenSourceFramed) (Maybe.maybeToList chosenSource) <> unframed (Maybe.maybeToList whatRecipient) <> [(ReplacementRowFramed, whatSource)] <> frame SourceHostFramed (foldMap objectRefFilters ref) <> Foldable.concatMap effectFilters rider
  Effect.PreventAllDamage (PreventAllDamage.MkPreventAllDamage duration _ ref whatRecipient _ _ chosenSource whatSource rider _) ->
    frame Unframed (durationFilters duration) <> fmap ((,) ChosenSourceFramed) (Maybe.maybeToList chosenSource) <> unframed (Maybe.maybeToList whatRecipient) <> [(ReplacementRowFramed, whatSource)] <> frame SourceHostFramed (foldMap objectRefFilters ref) <> Foldable.concatMap effectFilters rider
  -- The arm above's reads over the fields CR 615.8's shield carries.
  Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance duration _ ref whatRecipient _ _ chosenSource whatSource rider _) ->
    frame Unframed (durationFilters duration) <> fmap ((,) ChosenSourceFramed) (Maybe.maybeToList chosenSource) <> unframed (Maybe.maybeToList whatRecipient) <> [(ReplacementRowFramed, whatSource)] <> frame SourceHostFramed (foldMap objectRefFilters ref) <> Foldable.concatMap effectFilters rider
  -- BOTH refs, or a Filter inside a redirect's destination escapes this lint.
  -- The chosen source, the recipient description and the property-named source
  -- are framed as the two prevention arms above frame them.
  Effect.RedirectDamage (RedirectDamage.MkRedirectDamage duration _ amount srcRef whatRecipient _ destRef chosenSource _ whatSource _ _) ->
    frame Unframed (durationFilters duration) <> frame Unframed (foldMap quantityFilters amount) <> fmap ((,) ChosenSourceFramed) (Maybe.maybeToList chosenSource) <> unframed (Maybe.maybeToList whatRecipient) <> [(ReplacementRowFramed, whatSource)] <> frame SourceHostFramed (foldMap objectRefFilters srcRef <> foldMap objectRefFilters destRef)
  -- CR 708.2's listed characteristics hold no Filter, but the ref does -- Ixidron's
  -- "all other nontoken creatures" is an ObjectRef Filter like Destroy's, so the
  -- lint reaches it.
  Effect.TurnFaceDown (TurnFaceDown.MkTurnFaceDown ref _) -> frame SourceHostFramed (objectRefFilters ref)
  Effect.TurnFaceUp ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.Fight _ -> []
  Effect.RemoveFromCombat payload -> frame SourceHostFramed (objectRefFilters (RemoveFromCombat.removed payload))
  Effect.BlockAttacker ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.ReselectAttack payload -> frame SourceHostFramed (objectRefFilters (ReselectAttack.creature payload))
  Effect.JoinAttack payload -> frame SourceHostFramed (objectRefFilters (JoinAttack.creature payload))
  Effect.BecomesBlocked _ -> []
  Effect.SwitchBlockers _ -> []
  Effect.ExchangeBlocks _ -> []
  -- Swift Silence's "all other spells" is an ObjectRef Filter like Destroy's,
  -- so the lint reaches it.
  -- Desertion's "if an artifact or creature spell" is no ObjectRef's filter:
  -- the Counter arm matches it through Resolve.Slots.effectContext, but it is
  -- Unframed, the conservative tag, until a card asks more of it.
  Effect.Counter (Counter.MkCounter ref _ _ instead) -> frame SourceHostFramed (objectRefFilters ref) <> fmap ((,) Unframed) (foldMap (Foldable.toList . CounterDestination.only) instead)
  -- All THREE positions: the ObjectRef carries Renegade Krasis' "each other
  -- creature you control with a +1/+1 counter on it", and a Filter there would
  -- otherwise escape the lint; the count is a Quantity like any other; and CR
  -- 122.1b's kind may be a whole Keyword with a Filter under it; see #2728.
  Effect.PutCounters put -> foldMap (\part -> frame Unframed (foldMap counterKindFilters (PutCountersPart.kind part : PutCountersPart.alternatives part) <> quantityFilters (PutCountersPart.quantity part)) <> frame SourceHostFramed (objectRefFilters (PutCountersPart.ref part))) (PutCounters.parts put)
  Effect.Divide (Divide.MkDivide quantity among _ fewest _) -> frame Unframed (quantityFilters quantity <> quantityFilters fewest) <> frame SourceHostFramed (objectRefFilters among)
  -- The destination and CR 122.1b's kind, PutCounters' framing: `from` is a bare
  -- SlotName and carries no Filter, and the kind is the one rule 122.8's second
  -- sentence lets a card name, which may be a whole Keyword with a Filter under
  -- it; see #2728.
  Effect.PutCountersFrom (PutCountersFrom.MkPutCountersFrom _ kind ref _) -> frame Unframed (foldMap counterKindFilters kind) <> frame SourceHostFramed (objectRefFilters ref)
  -- Both sides ObjectRefs, MoveCounters' framing; no count is written, and the
  -- kinds offered instead are PutCounters' alternatives.
  -- A bound slot's kinds carry no Filter.
  Effect.PutCounterOfEachKind (PutCounterOfEachKind.MkPutCounterOfEachKind among kinds _ ref _) ->
    let kindFilters = case among of
          CounterKindsFrom.KindsOn objects -> objectRefFilters objects
          CounterKindsFrom.KindsBound _ -> mempty
          CounterKindsFrom.KeywordsOn _ objects -> objectRefFilters objects
        -- A keyword written whole may carry a Filter of its own.
        named = case among of
          CounterKindsFrom.KindsOn _ -> []
          CounterKindsFrom.KindsBound _ -> []
          CounterKindsFrom.KeywordsOn designator _ -> designatorFilters designator
        offered = case kinds of
          KindsPut.Every -> []
          KindsPut.MayEach alternatives -> alternatives
          KindsPut.OneChosen -> []
     in frame Unframed (foldMap counterKindFilters offered) <> named <> frame SourceHostFramed (kindFilters <> objectRefFilters ref)
  -- FOUR positions, PutCounters' framing: BOTH sides are ObjectRefs and carry a
  -- Filter apiece -- Spike Cannibal's "all creatures" on the first, Forgotten
  -- Ancient's "other creatures" on the second. The moved kinds hold the other
  -- two -- a count under the two arms that write one (MovedKinds.quantityOf) and
  -- CR 122.1b's kind under the three that name one (MovedKinds.kindOf); see
  -- #2728.
  Effect.MoveCounters (MoveCounters.MkMoveCounters from kinds _ to) -> frame Unframed (foldMap counterKindFilters (MovedKinds.kindOf kinds) <> foldMap quantityFilters (MovedKinds.quantityOf kinds)) <> frame SourceHostFramed (objectRefFilters from <> objectRefFilters to)
  -- The count and CR 122.1b's kind, PutCounters' two unframed positions: the
  -- slot beside them is a bare SlotName and carries no Filter.
  Effect.RemoveCounters (RemoveCounters.MkRemoveCounters kind quantity ref _) -> frame Unframed (counterKindFilters kind <> quantityFilters quantity) <> frame SourceHostFramed (objectRefFilters ref)
  -- RemoveCounters' two unframed positions, and MoveCounters' `from`.
  Effect.RemoveCountersAmong (RemoveCountersAmong.MkRemoveCountersAmong count from which _) -> frame Unframed (whichCountersFilters which <> foldMap quantityFilters (RemovalCount.quantityOf count)) <> frame SourceHostFramed (objectRefFilters from)
  Effect.GainPlayerCounters gain -> frame Unframed (foldMap (quantityFilters . PlayerCountersPart.quantity) (PlayerCounters.parts gain))
  Effect.RemovePlayerCounters removal -> frame Unframed (quantityFilters (RemovePlayerCounters.quantity removal))
  Effect.PayAny payload -> frame Unframed (foldMap quantityFilters (PayAny.upTo payload))
  Effect.ChooseNumber number -> frame Unframed (foldMap quantityFilters (ChooseNumber.upTo number))
  Effect.BindAmount payload -> frame ResolutionAmountFramed (quantityFilters (BindAmount.quantity payload))
  Effect.BindPlayers _ -> []
  Effect.BindObjects payload -> frame SourceHostFramed (objectRefFilters (BindObjects.objects payload)) <> foldMap pickedActFilters (BindObjects.act payload)
  Effect.BindLeaders _ -> []
  Effect.Tap tap -> frame SourceHostFramed (objectRefFilters (Tap.ref tap))
  Effect.Untap ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.Unattach ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.Detain ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.Goad ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.Pair ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.GrantLookAtExiled grant -> frame SourceHostFramed (objectRefFilters (GrantLookAtExiled.cards grant))
  Effect.MakePlotted ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.MakeForetold x -> frame SourceHostFramed (objectRefFilters (MakeForetold.cards x))
  Effect.MakeWarped ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.DoesNotUntapNext payload -> frame SourceHostFramed (objectRefFilters (DoesNotUntapNext.ref payload))
  Effect.ReturnDuringNextUntap ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.Transform ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.Convert ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.Flip ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.Meld (Meld.MkMeld ref card riders) -> frame SourceHostFramed (objectRefFilters ref) <> frame Unframed (riderFilters Unframed riders) <> overFaces cardFilters card
  Effect.PhaseOut (PhaseOut.MkPhaseOut ref _duration _slot _phasesIn phasingIn) -> frame SourceHostFramed (objectRefFilters ref) <> unframed (Maybe.maybeToList phasingIn)
  Effect.AddPhases _ -> []
  Effect.AddStep _ -> []
  Effect.EndTurn -> []
  Effect.EndCombatPhase -> []
  Effect.GainControl (GainControl.MkGainControl duration ref _ _) -> frame Unframed (durationFilters duration) <> frame SourceHostFramed (objectRefFilters ref)
  Effect.ExchangeControl _ -> []
  Effect.ArmDelayedTrigger arm@(ArmDelayedTrigger.MkArmDelayedTrigger _ _ mDuration _ _) -> frame Unframed (Foldable.concatMap durationFilters (Maybe.maybeToList mDuration)) <> foldMap triggeredAbilityFilters (Game.carriedDelayedAbility arm)
  Effect.AffectPlayers (AffectPlayers.MkAffectPlayers duration _ playerEffect) -> frame Unframed (durationFilters duration) <> fmap ((,) StoredPlayerEffectFramed) (playerEffectFilters playerEffect)
  Effect.RequireBlock (RequireBlock.MkRequireBlock duration blocker attacker _) -> frame Unframed (durationFilters duration) <> restrictedFilters blocker <> foldMap restrictedFilters attacker
  -- RequireBlock's arm one axis narrower.
  Effect.Prohibit (Prohibit.MkProhibit _ duration affected) -> frame Unframed (durationFilters duration) <> restrictedFilters affected
  -- The AimedAt's permanents filter is a stored class beside the affected one,
  -- baked and read alike.
  Effect.ForbidAttack (ForbidAttack.MkForbidAttack duration affected aimedAt) ->
    frame Unframed (durationFilters duration) <> restrictedFilters affected <> fmap ((,) StoredClassFramed) (Maybe.maybeToList (aimedAt >>= AimedAt.permanents))
  -- ForbidAttack's Matching arm, read at
  -- Parun.Engine.CombatRestriction.storedEvasions.
  Effect.ForbidBeingBlocked (ForbidBeingBlocked.MkForbidBeingBlocked duration f barred _) -> frame Unframed (durationFilters duration) <> [(StoredClassFramed, f), (StoredBlockersFramed, barred)]
  -- The class as ForbidBeingBlocked's, matched at Parun.Engine.RulePermission.granted.
  Effect.WaiveRule (WaiveRule.MkWaiveRule duration f _ while) -> frame Unframed (durationFilters duration <> foldMap conditionFilters while) <> [(StoredClassFramed, f)]
  -- A defender naming players carries no Filter; one naming permanents is an
  -- ObjectRef like the Named attacker.
  Effect.RequireAttack (RequireAttack.MkRequireAttack duration attacker defender) ->
    frame Unframed (durationFilters duration)
      <> restrictedFilters attacker
      <> case defender of
        Nothing -> []
        Just (RecipientRef.Players _) -> []
        Just (RecipientRef.Permanents ref) -> frame SourceHostFramed (objectRefFilters ref)
  -- CR 114.2's emblem is a whole card too.
  Effect.CreateEmblem emblem -> overFaces cardFilters (CreateEmblem.card emblem)
  Effect.BecomeMonarch _ -> []
  Effect.TakeTheInitiative _ -> []
  -- CR 701.37c's X is a Quantity like any other, so its Filters are reachable
  -- from here. A designation set with no number has none to reach.
  Effect.Designate (Designate.MkDesignate _ _ value) -> foldMap quantityFilters value
  Effect.SetClassLevel (SetClassLevel.MkSetClassLevel _ _) -> []
  Effect.Undesignate (Undesignate.MkUndesignate _ ref) -> frame SourceHostFramed (objectRefFilters ref)
  Effect.SetHalfLocked halves -> frame SourceHostFramed (objectRefFilters (SetHalfLocked.ref halves))
  Effect.CounterAndMark _ -> []
  Effect.BecomeProtector _ -> []
  Effect.Mentor _ -> []
  Effect.Exploit -> []
  Effect.GiveGift -> []
  Effect.ItBecomes _ -> []
  Effect.ExileHaunting {} -> []
  -- CR 701.3's other attach, which moves the SOURCE rather than a target and
  -- carries no destination filter at all.
  Effect.Attach _ -> []
  Effect.AttachAsThoughCreature _ -> []
  Effect.AttachBound {} -> []
  -- The movers' ref is swept as Destroy's is; the destination is AttachTarget's
  -- position, matched by Parun.Engine.Attach.groupHostsFor.
  Effect.AttachAll (AttachAll.MkAttachAll ref destination) -> frame SourceHostFramed (objectRefFilters ref) <> [(AttachDestination, destination)]
  Effect.PlaySubgame _ -> []
  Effect.ChoosePlayer choice -> unframed (Foldable.toList (ChoosePlayer.who choice))
  Effect.ChoosePlayerAtRandom _ -> []
  Effect.ChooseGroup _ -> []
  -- CR 609.7a's candidates, framed as the shields' chosenSource is.
  Effect.ChooseDamageSource choice -> [(ChosenSourceFramed, ChooseDamageSource.filter choice)]
  -- CR 608.2i: matched against each cast's snapshot in the resolution's own
  -- context, ChoosePermanents' posture.
  Effect.ChooseCastSpell choice -> unframed [ChooseCastSpell.filter choice]
  Effect.ChoosePermanents (ChoosePermanents.MkChoosePermanents choice _ _ _ _ act _) -> [(SlotPoolFramed, ChosenPermanents.filter choice)] <> frame Unframed (foldMap quantityFilters (Resolve.chosenPermanentsQuantities choice)) <> foldMap pickedActFilters act
  -- CR 706.2's modifier is a Quantity, so its filters are reachable here.
  Effect.RollDie rollDie -> frame Unframed (quantityFilters (RollDie.count rollDie) <> foldMap quantityFilters (RollDie.modifier rollDie))
  -- CR 705.1's number of coins is a Quantity, so its filters are reachable here.
  Effect.FlipCoin flipCoin -> frame Unframed (case FlipCoin.count flipCoin of FlipCount.Coins coins -> quantityFilters coins; FlipCount.UntilLoss (FlipStop.AtLossOrCount coins) -> quantityFilters coins; FlipCount.UntilLoss {} -> []) <> foldMap (frame SourceHostFramed . objectRefFilters) (FlipCoin.each flipCoin)
  -- CR 500.7's number of turns is a Quantity, so its filters are reachable here.
  Effect.TakeExtraTurn takeExtraTurn -> frame Unframed (quantityFilters (TakeExtraTurn.count takeExtraTurn))
  Effect.ShuffleIntoLibrary (ShuffleIntoLibrary.MkShuffleIntoLibrary _ ref _) -> frame SourceHostFramed (objectRefFilters ref)
  Effect.Ante (Ante.MkAnte _ ref _) -> frame SourceHostFramed (objectRefFilters ref)
  Effect.PutSticker (PutSticker.MkPutSticker _ ref _ cap _ _ _) -> frame SourceHostFramed (objectRefFilters ref) <> frame Unframed (foldMap quantityFilters cap)
  Effect.SetOwner (SetOwner.MkSetOwner _ ref) -> frame SourceHostFramed (objectRefFilters ref)
  Effect.ExchangeOwnership (ExchangeOwnership.MkExchangeOwnership one other) -> frame SourceHostFramed (objectRefFilters one <> objectRefFilters other)
  -- A PlayerRef carries no Filter, exactly as GainPlayerCounters' does not.
  Effect.Shuffle {} -> []
  -- Nor do card names.
  -- A reference pick's Filters, conjureReferenceFilters' reading, and the
  -- offer's own, OfferCast's arm below.
  Effect.OfferNamedCopy x ->
    namedCopyReferenceFilters (OfferNamedCopy.names x)
      <> slotlessCost (foldMap insteadFilters (CastOffer.payingInstead (OfferNamedCopy.offer x)))
      <> resolvedMatchFramed (Maybe.maybeToList (CastOffer.restriction (OfferNamedCopy.offer x)))
  Effect.OfferNotedCopy {} -> []
  Effect.GrantCopyCast grant -> frame Unframed (durationFilters (GrantCopyCast.duration grant)) <> foldMap conditionFilters (GrantCopyCast.recopy grant)
  -- All THREE positions the opcode can hold a Filter in: the reference, CR 118.9's
  -- stated alternative cost, and CR 702.85a's `restriction`. The cost half is SlotlessCostFramed, and NOT because
  -- the announcement has no slots: CR 608.2g sends the offered cast through rule
  -- 601.2a-i, so Cast.castSpellWith stamps rule 601.2c's targets before Cost.pay
  -- reads them through Cost.announcedSlots -- which is why alternativeCostFilters
  -- calls a PRINTED rule 118.9 alternative Unframed. The slots that are there
  -- belong to the OFFERED card's namespace, and this Filter is the OFFERING
  -- card's text, so no name it could write names one of them.
  --
  -- The cost half is a FENCE rather than a proved rejection: it puts three more
  -- cases in the sweep (Synthetic Woodland Bargainer's "sacrifice a Forest"), and
  -- all three pass, so neutralising it shrinks the suite without reddening it. It
  -- is here so the card that writes a filter this lint would reject cannot escape
  -- through the one Filter position the opcode's own arm did not report.
  -- The restriction is ResolvedMatchFramed: offerCastOnce matches it in
  -- Resolve.Slots.effectContext against the spell each named card's half would be
  -- (Projection.viewOfSpell), which keeps the card's identity.
  Effect.OfferCast offer ->
    frame SourceHostFramed (foldMap objectRefFilters (OfferCast.ref offer))
      <> slotlessCost (foldMap insteadFilters (CastOffer.payingInstead (OfferCast.offer offer)))
      <> resolvedMatchFramed (Maybe.maybeToList (CastOffer.restriction (OfferCast.offer offer)))
      <> Foldable.concatMap quantityFilters (Resolve.repetitionQuantities (OfferCast.repetition offer))
  -- Both, as GainControl's arm does: the Duration's Condition carries Victor
  -- Mancha, Runaway's IsSource and HeldBy Controller, and an empty list here would
  -- take them out of the lint without failing anything.
  Effect.GrantPlayFromExile grant ->
    frame Unframed (durationFilters (GrantPlayFromExile.duration grant))
      <> frame SourceHostFramed (objectRefFilters (GrantPlayFromExile.ref grant))
      <> fmap ((,) Unframed) (GrantPlayFromExile.matching grant : Maybe.maybeToList (GrantPlayFromExile.increaseUnless grant))
  -- The swept ref's Filters AND the body's, the rider's shape: a nested effect
  -- list is exactly what this traversal must not stop at.
  Effect.ForEach loop@(ForEach.MkForEach ref _ _ _ _ gate _ _) -> frame SourceHostFramed (objectRefFilters ref) <> Foldable.concatMap effectFilters (Children.loopBodies loop) <> Foldable.concatMap payGateFilters (Maybe.maybeToList gate)
  Effect.ForEachNumber (ForEachNumber.MkForEachNumber _ _ body gate _) -> Foldable.concatMap effectFilters body <> Foldable.concatMap payGateFilters (Maybe.maybeToList gate)
  Effect.Repeat (Repeat.MkRepeat again body ifDone gate _ ifAgain payGate _) -> Foldable.concatMap quantityFilters (Resolve.moreTimes again) <> foldMap (frame Unframed . conditionFilters) gate <> Foldable.concatMap effectFilters (body <> ifDone <> ifAgain) <> Foldable.concatMap payGateFilters (Maybe.maybeToList payGate)
  Effect.RepeatIf (RepeatIf.MkRepeatIf process condition ifHolds _) -> frame RepeatGateFramed (conditionFilters condition) <> Foldable.concatMap effectFilters (process <> ifHolds)
  Effect.Heal ref -> frame SourceHostFramed (objectRefFilters ref)
  Effect.ChooseNewTargets x -> frame SourceHostFramed (objectRefFilters (ChooseNewTargets.objects x))
  Effect.ChangeTargets x ->
    frame SourceHostFramed . (objectRefFilters (ChangeTargets.objects x) <>) . flip foldMap (ChangeTargets.newTargetRefs x) $ \recipients -> case recipients of
      RecipientRef.Permanents ref -> objectRefFilters ref
      RecipientRef.Players _ -> []

-- Per MODE rather than through Modal.allTargetSlots, which is a Map.unions and so
-- collapses two modes declaring the same slot name (#475) -- the cross-check
-- below counts occurrences, and a collapse there would read as a Filter this
-- traversal cannot see.
modalFilters :: Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
modalFilters modal =
  Foldable.concatMap
    ( \mode ->
        Foldable.concatMap effectFilters (Mode.allEffects mode)
          <> frame ClauseGateFramed (Foldable.concatMap conditionFilters (modeClauseConditions mode))
          -- CR 118.12's gate, the fourth thing a clause carries that a card
          -- writes filters into; see #2876.
          <> Foldable.concatMap payGateFilters (Maybe.mapMaybe Clause.payGate (Foldable.toList (Mode.clauses mode)))
          -- THE target-slot-framed position: a mode's own slot, matched by
          -- Parun.Engine.Target.admittedGiven at both of CR 115's moments.
          <> frame InTargetSlot (Foldable.concatMap targetSlotFilters (Map.elems (Mode.targetSlots mode)))
    )
    (Modal.modes modal)

-- Every ACTIVATED ability this face's static abilities GRANT to another object
-- (CR 613.1f). Swept alongside the printed ones: the quoted text is this card's,
-- so every corpus lint that reads a printed activated ability has to read these
-- too.
grantedActivatedAbilities :: Face.Face Card.Type.Card -> [ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
grantedActivatedAbilities = activatedOf . grantedAbilities

-- The activated abilities among granted ones.
activatedOf :: [GrantedAbility.GrantedAbility Card.Type.Card] -> [ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
activatedOf granted = do
  GrantedAbility.Activated ability <- granted
  pure ability

-- The TRIGGERED half of the same grant, swept for the same reason: Sixth Sense's
-- quoted "whenever this creature deals combat damage to a player" is text
-- printed on the Aura.
grantedTriggeredAbilities :: Face.Face Card.Type.Card -> [TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
grantedTriggeredAbilities = triggeredOf . grantedAbilities

-- The triggered abilities among granted ones.
triggeredOf :: [GrantedAbility.GrantedAbility Card.Type.Card] -> [TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
triggeredOf granted = do
  GrantedAbility.Triggered ability <- granted
  pure ability

-- Every Filter the fifteen CR 613.11 rule-ability families carry, a printed
-- face's (cardFilters) and a granted bundle's alike.
ruleAbilitiesFilters :: RuleAbilities.RuleAbilities -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
ruleAbilitiesFilters rules =
  frame
    Unframed
    ( Foldable.concatMap (frame Unframed . blockRequirementFilters) (RuleAbilities.blockRequirements rules)
        <> Foldable.concatMap blockPermissionFilters (RuleAbilities.blockPermissions rules)
        <> Foldable.concatMap (frame Unframed . attackRequirementFilters) (RuleAbilities.attackRequirements rules)
        <> Foldable.concatMap (unframed . affectedFilters . AttackCost.subject) (RuleAbilities.attackCosts rules)
        <> Foldable.concatMap (perCreatureFilters . AttackCost.perAttacker) (RuleAbilities.attackCosts rules)
        <> Foldable.concatMap (unframed . affectedFilters . BlockCost.subject) (RuleAbilities.blockCosts rules)
        <> Foldable.concatMap (perCreatureFilters . BlockCost.perBlocker) (RuleAbilities.blockCosts rules)
        <> Foldable.concatMap (unframed . Maybe.maybeToList . BlockCost.attackers) (RuleAbilities.blockCosts rules)
        -- CR 611.3a's "as long as" on either cost (Archangel of Tithes).
        <> Foldable.concatMap (Foldable.concatMap conditionFilters . Maybe.maybeToList . AttackCost.while) (RuleAbilities.attackCosts rules)
        <> Foldable.concatMap (Foldable.concatMap conditionFilters . Maybe.maybeToList . BlockCost.while) (RuleAbilities.blockCosts rules)
        <> Foldable.concatMap (frame Unframed . combatRestrictionFilters) (RuleAbilities.combatRestrictions rules)
        <> Foldable.concatMap (unframed . affectedFilters . ObjectRestriction.affected) (RuleAbilities.objectRestrictions rules)
        -- CR 611.3a's "as long as" on either prohibition (Guardian Beast).
        <> Foldable.concatMap (Foldable.concatMap conditionFilters . Maybe.maybeToList . ObjectRestriction.while) (RuleAbilities.objectRestrictions rules)
        <> Foldable.concatMap (Foldable.concatMap conditionFilters . Maybe.maybeToList . AttachRestriction.while) (RuleAbilities.attachRestrictions rules)
        <> Foldable.concatMap untapRestrictionFilters (RuleAbilities.untapRestrictions rules)
        <> Foldable.concatMap (unframed . affectedFilters . KeywordCostRestriction.affected) (RuleAbilities.keywordCostRestrictions rules)
        <> Foldable.concatMap (unframed . affectedFilters . TargetRestriction.affected) (RuleAbilities.targetRestrictions rules)
        <> Foldable.concatMap (unframed . pure . TargetRestriction.aimers) (RuleAbilities.targetRestrictions rules)
        <> Foldable.concatMap (unframed . Maybe.maybeToList . TargetRestriction.canTargetOnly) (RuleAbilities.targetRestrictions rules)
        <> Foldable.concatMap (unframed . affectedFilters . RulePermission.affected) (RuleAbilities.rulePermissions rules)
        <> Foldable.concatMap (Foldable.concatMap conditionFilters . Maybe.maybeToList . RulePermission.while) (RuleAbilities.rulePermissions rules)
        <> Foldable.concatMap (unframed . Maybe.maybeToList . RulePermission.attackers) (RuleAbilities.rulePermissions rules)
        <> Foldable.concatMap (unframed . attachRestrictionFilters) (RuleAbilities.attachRestrictions rules)
        <> Foldable.concatMap (unframed . affectedFilters . EntryRestriction.affected) (RuleAbilities.entryRestrictions rules)
        <> Foldable.concatMap (unframed . affectedFilters . CounterRestriction.affected) (RuleAbilities.counterRestrictions rules)
        -- And the KIND the prohibition names (Melira, Sylvok Outcast's -1/-1
        -- counters), which may be a whole Keyword carrying a Filter (CR 122.1b);
        -- see #2728. Nothing there is Solemnity's "counters" -- any kind at all.
        <> Foldable.concatMap (Foldable.concatMap counterKindFilters . Maybe.maybeToList . CounterRestriction.kind) (RuleAbilities.counterRestrictions rules)
        -- CR 122.4's limited kind, for the same reason.
        <> Foldable.concatMap (counterKindFilters . CounterLimit.kind) (RuleAbilities.counterLimits rules)
        -- CR 602.2's activation prohibition. Its own KIND beside the affected
        -- set is CR 605.1a's classification, which holds no Filter at all --
        -- unlike the counter kind one line up. The affected set is
        -- AffectedSetFramed for combatRestrictionFilters' reason:
        -- Parun.Engine.ActivationProhibition matches it through
        -- Projection.affectsOn (Pithing Needle's chosen name).
        <> Foldable.concatMap (fmap ((,) AffectedSetFramed) . affectedFilters . ActivationProhibition.affected) (RuleAbilities.activationProhibitions rules)
    )

-- The RULE kind of the same grant (CR 613.11), swept for the same reason.
grantedRuleAbilities :: Face.Face Card.Type.Card -> [RuleAbilities.RuleAbilities]
grantedRuleAbilities card = do
  GrantedAbility.Rules ability <- grantedAbilities card
  pure ability

-- The REPLACEMENT kind of the same grant, swept for the same reason.
grantedReplacements :: Face.Face Card.Type.Card -> [PrintedReplacement.PrintedReplacement Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
grantedReplacements card = do
  GrantedAbility.Replacement ability <- grantedAbilities card
  pure ability

-- The PLAYER kind of the same grant (CR 613.10), swept for the same reason.
grantedPlayerAbilities :: Face.Face Card.Type.Card -> [PlayerStaticAbility.PlayerStaticAbility]
grantedPlayerAbilities card = do
  GrantedAbility.Player ability <- grantedAbilities card
  pure ability

-- One reduction of a spell's own cost: its count, its clause and its target
-- test. The test is Unframed: Parun.Engine.Cost.aimingSignature reads it too,
-- with no Filter.Context.couldProduce.
--
-- Unprinted: a spell costing less for targeting a land that could produce a
-- type of mana. Parun.FilterPositionLintSpec's "CR 106.7 no card asks
-- CouldProduceTypeOf outside a target slot, an effect's ref or a spell's own
-- cost reduction" keeps one out of card data.
selfReductionFilters :: CostReduction.CostReduction -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
selfReductionFilters reduction =
  frame
    SelfReductionFramed
    ( quantityFilters (CostReduction.perEach reduction)
        <> foldMap conditionFilters (CostReduction.condition reduction)
    )
    <> foldMap (unframed . pure) (CostReduction.whichTargets reduction)

-- The COST-REDUCTION kind of the same grant (CR 601.2f), swept for the same
-- reason.
grantedCostReductions :: Face.Face Card.Type.Card -> [CostReduction.CostReduction]
grantedCostReductions card = do
  GrantedAbility.SelfCostReduction ability <- grantedAbilities card
  pure ability

-- The ALTERNATIVE-COST kind of the same grant (CR 118.9), swept for the same
-- reason.
grantedAlternativeCosts :: Face.Face Card.Type.Card -> [AlternativeCost.AlternativeCost]
grantedAlternativeCosts card = do
  GrantedAbility.SelfAlternativeCost ability <- grantedAbilities card
  pure ability

-- CR 708.2: the replacement effects a face-down listing's abilities carry.
listedReplacements :: FaceDownCharacteristics.FaceDownCharacteristics (GrantedAbility.GrantedAbility Card.Type.Card) -> [ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
listedReplacements listed = do
  GrantedAbility.Replacement r <- FaceDownCharacteristics.abilities listed
  pure (PrintedReplacement.effect r)

-- The STATIC kind of the same grant, swept for the same reason.
grantedStaticAbilities :: Face.Face Card.Type.Card -> [StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card)]
grantedStaticAbilities card = do
  GrantedAbility.Static ability <- grantedAbilities card
  pure ability

-- Every modification this face carries, the shared walk the grant sweeps above
-- index into. TWO sources, not one: a PRINTED static ability's modifications (CR
-- 613.1f as card text), and the modifications a RESOLUTION stores through
-- Effect.ModifyTarget (CR 611.2) -- Retraction Helix's quoted "{T}: Return
-- target nonland permanent to its owner's hand" is the second kind, and reading
-- only the first would let it escape every lint below.
--
-- A THIRD source rides beside them as a GainAbility: CR 707.9a's quoted ability
-- in a copy exception (copyGrants), text printed on this card that ends up on
-- the copy; and CR 614.1c's quoted ability in an entry clause
-- (replacementGrants).
--
-- Iterated, because a granted ability's own effects may store a grant in turn:
-- each round feeds the abilities just found back through abilityGrants,
-- and it bottoms out because every round descends strictly further into one
-- card's finite text. Seeded from printedCarrierEffects rather than
-- cardCarrierEffects, which is what keeps this out of a loop with the two grant
-- limbs that function ends with.
grantedModifications :: Face.Face Card.Type.Card -> [Projection.Modification]
grantedModifications card = modificationsBeside (printedCarrierEffects card) card

-- grantedModifications of a face whose printedCarrierEffects are in hand.
modificationsBeside :: [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Face.Face Card.Type.Card -> [Projection.Modification]
modificationsBeside carriers card =
  let printed =
        Children.listFaceChildren
          Children.faceLeaves
            { Children.faceStatic = Children.staticAbilityChildren abilityGrants,
              Children.faceReplacement = Children.printedReplacementChildren abilityGrants
            }
          card
      deeper modifications =
        if Foldable.null modifications
          then []
          else modifications <> deeper (Foldable.concatMap (Const.getConst . Children.grantedAbilityChildren abilityGrants) (Foldable.concatMap modificationAbilities modifications))
   in deeper (printed <> Foldable.concatMap effectGrants (Foldable.concatMap effectWithNested carriers))

-- Every ability a modification grants (CR 113.3), a full text's (CR 612.6)
-- included.
modificationAbilities :: Projection.Modification -> [GrantedAbility.GrantedAbility Card.Type.Card]
modificationAbilities = Const.getConst . Children.modificationChildren Children.modificationLeaves {Children.modificationAbility = \ability -> Const.Const [ability]}

-- Every ability this face grants another object, the shared walk the grant
-- sweeps above index into.
grantedAbilities :: Face.Face Card.Type.Card -> [GrantedAbility.GrantedAbility Card.Type.Card]
grantedAbilities = Foldable.concatMap modificationAbilities . grantedModifications

-- The grant sweep's visitor for an ability record: the modifications its modes'
-- effects store, a static ability's own (CR 613.1f) and a replacement's quoted
-- ones.
abilityGrants :: Children.AbilityChildren Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) (Const.Const [Projection.Modification])
abilityGrants =
  Children.abilityLeaves
    { Children.abilityModal = Const.Const . Foldable.concatMap effectGrants . Foldable.concatMap effectWithNested . Modal.allEffects,
      Children.abilityModification = \modification -> Const.Const [modification],
      Children.abilityReplacement = Const.Const . replacementGrants
    }

-- The modifications one effect stores (CR 611.2, 611.2e) or quotes: a face-down
-- listing's abilities (CR 708.2), a copy exception's (CR 707.9a), an installed
-- replacement's.
effectGrants :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [Projection.Modification]
effectGrants =
  Children.listEffectChildren
    Children.effectLeaves
      { Children.onModification = \modification -> Const.Const [modification],
        Children.onEntryRiders = Children.entryRidersChildren copyGrants,
        Children.onFaceDown = Children.faceDownChildren copyGrants,
        Children.onCopyException = \onCount -> Children.copyExceptionChildren onCount copyGrants,
        Children.onReplacement = Const.Const . replacementGrants
      }

-- The modifications a replacement quotes: an "as a copy" rewrite's exceptions
-- (CR 707.9a) and the abilities an entering permanent gains (CR 614.1c).
replacementGrants :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [Projection.Modification]
replacementGrants =
  Const.getConst
    . Children.replacementEffectChildren
      Children.replacementLeaves
        { Children.replacementCopy = Children.asCopyChildren copyGrants,
          Children.replacementAbility = \ability -> Const.Const [Modification.GainAbility ability]
        }

-- The grant sweep's visitor for a copy or entry payload: a quoted ability, as
-- the grant it amounts to, and a characteristic an entry sets (CR 611.2e).
copyGrants :: Children.CopyChildren (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) (Const.Const [Projection.Modification])
copyGrants =
  Children.copyLeaves
    { Children.copyAbility = \ability -> Const.Const [Modification.GainAbility ability],
      Children.copyModification = \modification -> Const.Const [modification]
    }

-- The enchant slots this face GRANTS rather than prints: CR 613.1f layer 6's
-- Modification.GainEnchant, which Cloudform and Gliding Licid write and CR
-- 702.103b's bestow grants from the engine. Indexed off grantedModifications, so
-- both roads to a modification are covered -- a printed static ability's, and the
-- ones Effect.ModifyTarget stores, which is the road both cards take.
grantedEnchantSlots :: Face.Face Card.Type.Card -> [TargetSlot.TargetSlot]
grantedEnchantSlots card =
  Maybe.mapMaybe
    ( \modification -> case modification of
        Modification.GainEnchant slot -> Just slot
        _ -> Nothing
    )
    (grantedModifications card)

-- Every enchant slot a face declares, by either road. Parun.Engine.Projection
-- seeds ProjectedCharacteristics.enchant from Face.enchant and appends the grants
-- to it, and Parun.Engine.Card.foldEnchant conjoins the result into the one slot CR
-- 601.2c answers -- so a lint reading only the printed half judges only half the
-- text that reaches that slot.
enchantSlots :: Face.Face Card.Type.Card -> [TargetSlot.TargetSlot]
enchantSlots card = Face.enchant card <> grantedEnchantSlots card

triggeredAbilityFilters :: TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
triggeredAbilityFilters ability =
  frame TriggerConditionFramed (triggerConditionFilters (TriggeredAbility.condition ability))
    -- THE CR 603.4 position: Parun.Engine.Event.Trigger.interveningHolds and
    -- Parun.Engine.Stack's CR 608.2a re-check both supply the source's host here,
    -- and the trigger CONDITION above them is matched by Event.matchesTrigger,
    -- which does not.
    <> frame InterveningFramed (Foldable.concatMap conditionFilters (Maybe.maybeToList (TriggeredAbility.intervening ability)))
    <> modalFilters (TriggeredAbility.modal ability)

-- | Every cost an activation may announce off its printed cost, one per way of
-- paying its cost choices (Parun.Engine.Activatable.costsFor's printed half).
activationCostsOf :: ActivatedAbility.ActivatedAbility card ability -> [Cost.Type.Cost Keyword.Keyword]
activationCostsOf ability = Cost.withChoices (ActivatedAbility.costChoices ability) (ActivatedAbility.cost ability)

activatedAbilityFilters :: ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
activatedAbilityFilters ability =
  -- CR 602.2b sends an activation through CR 601.2c before CR 601.2h, and
  -- Parun.Engine.Activate stamps the chosen targets on the ability object before
  -- Parun.Engine.Cost.pay reads them (Cost.announcedSlots) -- so a slot read in
  -- the cost is answered, and Unframed's promise holds (Synthetic Spiteful
  -- Altar). See SlotlessCostFramed for the positions where it does not. Its own
  -- tag only for CR 607.2d's chosen values, which no other Unframed position
  -- answers.
  fmap ((,) ActivationCostFramed) (Foldable.concatMap costFilters (activationCostsOf ability))
    -- CR 101.1's ceiling on this ability's own X, through a Count -- cardFilters'
    -- treatment of Face.maximumX one type over (Blighted Nightmare).
    <> frame Unframed (Foldable.concatMap quantityFilters (ActivatedAbility.maximumX ability))
    -- CR 107.3c's defined X, the same position.
    <> frame Unframed (foldMap (quantityFilters . DefinedX.quantity) (ActivatedAbility.definedX ability))
    -- CR 702.178a's "as long as" gate, the triggeredAbilityFilters treatment of
    -- CR 603.4's intervening "if" one field over.
    <> frame Unframed (Foldable.concatMap conditionFilters (Maybe.maybeToList (ActivatedAbility.condition ability)))
    -- CR 602.5's rider. Parun.Engine.ActivationRestriction's OnlyIf arm asks it
    -- through Projection.sourceContext, which fills the source's host
    -- (Earthlore), and reads no announcement: slotAmount is Nothing there and
    -- sourceMeasures, slotObjects, slotNames and slotControllers are empty. The tag is
    -- what FENCES the atoms that would read those rather than leaving them
    -- silent -- CR 709.4a's Shares Name Bound and CR 110.2's
    -- ControllerRelatesToBound, which belong to InTargetSlot and whose vacuous
    -- directions differ (see the Framing haddock). The two source-power
    -- comparisons have no tag of their own and are fenced corpus-wide instead, by
    -- Parun.FilterPositionLintSpec's CR 702.134a / CR 702.149a case, which
    -- refuses them in every card-authored position but a pairwise combat
    -- restriction and a wish's filter rather than in the ones a tag names.
    <> frame StandingHostFramed (Foldable.concatMap conditionFilters (Foldable.concatMap restrictionConditions (ActivatedAbility.restrictions ability)))
    <> modalFilters (ActivatedAbility.modal ability)

-- EVERY Filter position reachable from a card, each paired with whether an attach
-- frames it. Most of Parun.Types.Face's fields can hold one, and here is where
-- each one's comes from:
--
--   * `keywords` -- CR 702.29e typecycling (Ash Barrens' landcycling).
--   * `power`, `toughness`, `characteristicPT` -- CR 208.2's printed star,
--     through a Count.
--   * `maximumX` -- CR 101.1's ceiling on X, through a Count (Soul Immolation).
--   * `staticAbilities` -- the affected set, CR 604.2's "as long as" condition,
--     and the layer-6/7 modifications' own keywords and Counts.
--   * `replacementEffects` -- CR 614.1's counter-placement pattern, plus CR
--     604.2's "as long as" condition gating the ability that prints it.
--   * `enchant` -- CR 303.4a's enchant ability, a TargetSlot.
--   * `additionalCosts` -- CR 601.2f's sacrifice component.
--   * `additionalCostChoices` -- the same components, one option's Cost at a
--     time (CR 118.8).
--   * `optionalCosts` -- the same components, one optional Cost at a time (CR
--     118.8b).
--   * `alternativeCosts` -- that same component, plus CR 604.2's "as long as"
--     condition gating one.
--   * `specialActions` -- CR 116.2d's ignore cost, a Cost like the two above.
--   * `playerAbilities` -- CR 613.11's cost modifiers and CR 601.3b's timing
--     permission.
--   * `combatRestrictions` (CR 508.1c / 509.1b), `objectRestrictions` (CR
--     701.21a / 101.2), `untapRestrictions` (CR 502.3 / 101.2),
--     `keywordCostRestrictions` (CR 702.122d / 101.2),
--     `targetRestrictions` (CR 115 / 101.2),
--     `rulePermissions` (CR 702.3b / 302.6 / 514.2),
--     `entryRestrictions` (CR 400.4a / 101.2),
--     `counterRestrictions` (CR 122.6 / 101.2),
--     `counterLimits` (CR 122.4, its kind alone),
--     `activationProhibitions` (CR 602.2 / 101.2),
--     `attackRequirements` (CR 508.1d), `blockRequirements`
--     (CR 509.1c), `attackCosts` (CR 508.1h) and `blockCosts` (CR 509.1d) --
--     an affected set each, plus each combat cost's Counted share, which is a
--     Quantity, plus the CR 604.2 "as long as" clause an attacking or blocking
--     requirement may carry (CR 508.1d's and CR 509.1c's second readings).
--   * `spell`, `activatedAbilities`, `triggeredAbilities`, `delayedAbilities` --
--     every mode's target slots and effects, plus an activation cost, a
--     trigger's own condition and its intervening clause.
--   * `castingRestrictions` -- CR 601.3's OnlyIf condition.
--   * `castingPermissions` -- CR 601.3d's flash permission condition and a
--     graveyard permission's (CR 601.3).
--   * `counterability` -- CR 113.6g's condition (Exquisite Firecraft).
--   * `mulliganActions` (CR 103.5b), `openingHandActions` (CR 103.6) and
--     `gameStartActions` (a vanguard's) -- the three pregame actions, which
--     `cardResolutionEffects` above does not reach.
--   * `commanderDeckRules` -- CR 903.5e's cards of any colour identity, matched
--     before the game with a bare context (Parun.Legality's inIdentity).
--   * `pregameExile` -- CR 607.2n's cards exiled before the game, matched
--     likewise (Parun.Legality's exiledBeforeGame).
--
-- The remaining fields hold none: `name`, `manaCost`, `typeLine`, `loyalty`,
-- `defense`, `vanguard`, `canBeYourCommander`, `claimsStartingPlayer`,
-- `additionalHand`, `anteOnly` and `colorIndicator`.
-- That is checkable rather than asserted: none of the
-- types those fields reach imports Parun.Types.Filter, which
-- `grep -rl 'import qualified Parun.Types.Filter' source/library/Parun/Types/` over
-- each one's closure answers.
--
-- The import graph is a NECESSARY condition and not a sufficient one, and CR
-- 122.1b's keyword counter is why: Parun.Types.CounterKind is parametric in its
-- keyword and so imports no Filter, yet every card-side use instantiates it at
-- Parun.Types.Keyword, which does. A type parameterised over a Filter-bearing
-- type is invisible to the grep, so each such carrier is walked by hand instead
-- -- counterKindFilters' callers above are the whole set; see #2728.
--
-- The two lists together are the whole record.
--
-- Every case BELOW this function is exhaustive with no catch-all, so a new
-- constructor on any of those types fails to compile until it is classified. This
-- record fold is the exception: a NEW Face field that can hold a Filter would
-- bypass it silently. That is what the codec cross-check in
-- canHostSubjectOffends is for.
cardFilters :: Face.Face Card.Type.Card -> [(Framing, Filter.Type.Filter Keyword.Keyword)]
cardFilters card =
  frame
    Unframed
    ( Foldable.concatMap keywordFilters (Set.toList (Face.keywordSet card))
        <> Foldable.concatMap quantityFilters (Face.maximumX card)
        <> foldMap quantityFilters (Face.definedX card)
        <> Foldable.concatMap (\(Power.MkPower quantity) -> quantityFilters quantity) (Maybe.maybeToList (Face.power card))
        <> Foldable.concatMap (\(Toughness.MkToughness quantity) -> quantityFilters quantity) (Maybe.maybeToList (Face.toughness card))
        <> Foldable.concatMap targetSlotFilters (Face.enchant card)
        -- CR 601.2f's additional cost is paid AFTER CR 601.2c has chosen the
        -- targets, and Parun.Engine.Cost.pay reads them off the spell
        -- (Cost.announcedSlots), so a slot read here is answered -- Unframed's
        -- promise, kept. SlotlessCostFramed says which cost positions are not.
        <> Foldable.concatMap (unframed . costComponentFilters) (CastingCosts.additionalCosts (Face.castingCosts card))
        <> Foldable.concatMap (unframed . costComponentFilters) (Foldable.concatMap castingPermissionCosts (Face.castingPermissions card))
        -- CR 118.8's other carrier, Unframed for the line above's reason: a
        -- choice's options are paid at CR 601.2h like the components beside
        -- them, and each option is a whole Cost.
        <> Foldable.concatMap (unframed . Foldable.concatMap costFilters . NonEmpty.toList . CostChoice.unwrap) (CastingCosts.additionalCostChoices (Face.castingCosts card))
        <> Foldable.concatMap (unframed . costFilters . OptionalCost.cost) (CastingCosts.optionalCosts (Face.castingCosts card))
        <> Foldable.concatMap (frame Unframed . alternativeCostFilters) (CastingCosts.alternativeCosts (Face.castingCosts card))
        -- CR 601.3's rider, Unframed for activatedAbilityFilters' CR 602.5 reason:
        -- the cast gate reads no announcement.
        <> Foldable.concatMap (Foldable.concatMap conditionFilters . castingRestrictionConditions) (Face.castingRestrictions card)
        <> Foldable.concatMap (Foldable.concatMap conditionFilters . castingPermissionConditions) (Face.castingPermissions card)
        <> Foldable.concatMap conditionFilters (counterabilityConditions (Face.counterability card))
        <> Foldable.concatMap (slotlessCost . specialActionFilters) (Face.specialActions card)
        <> ruleAbilitiesFilters (Face.ruleAbilities card)
        <> ( do
               CommanderDeckRule.AnyColorIdentity matching <- Set.toList (Face.commanderDeckRules card)
               pure (Unframed, matching)
           )
        <> ( do
               CommanderDeckRule.ChosenExtraColor matching <- Set.toList (Face.commanderDeckRules card)
               pure (Unframed, matching)
           )
        <> fmap (\exile -> (Unframed, PregameExile.filter exile)) (Maybe.maybeToList (Face.pregameExile card))
    )
    -- AffectedSetFramed: CR 604.3's characteristic-defining ability is a static
    -- ability whose Counts Parun.Engine.Projection.applyCharacteristicPT reads
    -- through SourceContext.sourceContext, an affected set's context (Caller of
    -- the Hunt's chosen type).
    <> frame AffectedSetFramed (Foldable.concatMap quantityFilters (characteristicQuantities card))
    <> Foldable.concatMap printedReplacementFilters (Face.replacementEffects card)
    <> Foldable.concatMap staticAbilityFilters (Face.staticAbilities card)
    -- SOURCE-HOSTED for staticAbilityFilters' reason: a clause on a static
    -- ability is framed against the permanent that has it, so an IsSource inside
    -- it names that permanent rather than being unframed.
    <> Foldable.concatMap (frame StandingHostFramed . Foldable.concatMap conditionFilters . Maybe.maybeToList . PlayerStaticAbility.condition) (Face.playerAbilities card)
    -- And the EFFECT beside that clause, for the same reason and see #1242:
    -- Parun.Engine.PlayerEffect.matchesObjectFrom is handed the row's own source,
    -- so CR 303.4b's atom is answerable in every arm of a printed player ability
    -- (Oppressive Rays' "enchanted creature"). The STORED CR 611.2c carrier is
    -- not -- Effect.AffectPlayers' own filters are StoredPlayerEffectFramed.
    <> Foldable.concatMap (fmap ((,) PlayerEffectFramed) . playerEffectFilters . PlayerStaticAbility.effect) (Face.playerAbilities card)
    <> modalFilters (Face.spell card)
    <> Foldable.concatMap activatedAbilityFilters (Face.activatedAbilities card)
    <> Foldable.concatMap activatedAbilityFilters (grantedActivatedAbilities card)
    <> Foldable.concatMap triggeredAbilityFilters (grantedTriggeredAbilities card)
    <> Foldable.concatMap staticAbilityFilters (grantedStaticAbilities card)
    <> Foldable.concatMap ruleAbilitiesFilters (grantedRuleAbilities card)
    <> Foldable.concatMap printedReplacementFilters (grantedReplacements card)
    -- A granted player ability is its RECEIVER's, so it is framed against the
    -- permanent holding it, exactly as a printed one above is.
    <> Foldable.concatMap (frame StandingHostFramed . Foldable.concatMap conditionFilters . Maybe.maybeToList . PlayerStaticAbility.condition) (grantedPlayerAbilities card)
    <> Foldable.concatMap (fmap ((,) PlayerEffectFramed) . playerEffectFilters . PlayerStaticAbility.effect) (grantedPlayerAbilities card)
    -- A spell's reductions of its own cost, printed and granted alike.
    <> Foldable.concatMap selfReductionFilters (CastingCosts.costReductions (Face.castingCosts card) <> grantedCostReductions card)
    -- A granted alternative cost, Unframed for the printed one's reason.
    <> Foldable.concatMap (frame Unframed . alternativeCostFilters) (grantedAlternativeCosts card)
    <> Foldable.concatMap triggeredAbilityFilters (Face.triggeredAbilities card)
    <> Foldable.concatMap triggeredAbilityFilters (Map.elems (Face.delayedAbilities card))
    <> Foldable.concatMap (modalFilters . DungeonRoom.ability) (Face.rooms card)
    <> Foldable.concatMap handActionFilters (Face.mulliganActions card)
    <> Foldable.concatMap handActionFilters (Face.openingHandActions card)
    <> Foldable.concatMap handActionFilters (Face.gameStartActions card)
    <> Foldable.concatMap specialActionEffectFilters (Face.specialActions card)

-- A lint fixture built as a FACE, put back into the one-face card an
-- Effect.Create's token payload has to be.
oneFaced :: Face.Face Card.Type.Card -> Card.Type.Card
oneFaced face = Card.Type.MkCard {Card.Type.synthetic = False, Card.Type.layout = Layout.Normal, Card.Type.faces = NonEmpty.singleton face}

-- CR 709.2 / 712.6: every lint below is stated about ONE face's printed text,
-- and a card offends when ANY of its faces does. Every card in the pool but
-- Wax // Wane has exactly one face, so this mostly fans out over a singleton --
-- and it is what keeps the second half of a card going unlinted from being
-- possible at all.
-- CR 701.16a: do a face's Oracle text and its Create.investigate flags
-- disagree, ability by ability? As many abilities outside reminder text say
-- "investigate", a line being one ability but a chapter line one per numeral
-- (CR 715.2c), as abilities or modes (investigateUnits) hold a flagged Create,
-- each making a Clue (CR 111.10f). So a face with two investigating abilities,
-- one written as a bare Clue Create, offends, and so does a bare "create a Clue
-- token" (Air Nomad Legacy) written flagged beside an investigate.
investigateMisflagged :: Face.Face Card.Type.Card -> Bool
investigateMisflagged face =
  let paragraphs = Text.lines (maybe Text.empty Normalise.withoutReminders (Face.oracleText face))
      says line = Foldable.any (\x -> Foldable.elem x (fmap Text.pack ["investigate", "investigates"])) (Text.split (not . Char.isAlpha) (Text.toLower line))
      -- "I, III -- ..." is two abilities, and a line no chapter symbol heads is one.
      abilities line =
        let (heading, rest) = Text.Extra.breakOn (Text.pack " \8212 ") line
            numerals = Text.Extra.splitOn (',' :| " ") heading
            isNumeral x = not (Text.null x) && Text.all (\c -> Foldable.elem c ("IVX" :: String)) x
         in if not (Text.null rest) && Foldable.all isNumeral numerals then Foldable.length numerals else 1
      flagged = fmap (Foldable.concatMap (Maybe.mapMaybe flaggedClue . effectWithNested)) (investigateUnits face)
      flaggedClue effect = case effect of
        Effect.Create c | Create.investigate c -> Just (Create.card c)
        _ -> Nothing
      makesClue token = Foldable.any (Foldable.elem Subtype.Clue . TypeLine.subtypes . Face.typeLine) (Card.Type.faces token)
   in Foldable.sum (fmap abilities (filter says paragraphs)) /= Foldable.length (filter (not . Foldable.null) flagged) || not (Foldable.all (Foldable.all makesClue) flagged)

-- CR 205.1a / 205.1b: does a face write the type change one of its Oracle
-- paragraphs prints in the wrong mode? Read off each "becomes", "is" or "are"
-- followed by creature types and "creature": where the paragraph says "still"
-- or "in addition to", neither those types nor the creature card type may
-- replace (docs/decisions/a-still-a-land-artifact-creature-keeps-its-creature-types.md);
-- else "becomes a Bird artifact creature" replaces creature types alone, and
-- "becomes a Gargoyle creature" card types too. The first creature type named
-- carries the replacing, the rest adding to it (Phyrexian Totem).
typeChangeMisset :: Face.Face Card.Type.Card -> Bool
typeChangeMisset face =
  let modifications = grantedModifications face
      typeWords = Map.fromList (Maybe.mapMaybe (\m -> case m of Modification.CreatureSubtype _ subtype -> Just (Subtype.subtypeWord subtype, subtype); _ -> Nothing) modifications)
      wrote mode subtype = Foldable.elem (Modification.CreatureSubtype mode subtype) modifications
      wroteCreature mode = Foldable.elem (Modification.CardType mode CardType.Creature) modifications
      bare = Text.dropAround (not . Char.isAlpha)
      -- The words from a verb up to the "creature" it sets, with the verb.
      settings ws = case ws of
        verb : rest
          | Foldable.elem verb (fmap Text.pack ["become", "becomes", "is", "are"]),
            (set, _ : _) <- break (\w -> Foldable.elem (bare w) (fmap Text.pack ["creature", "creatures"])) rest,
            Foldable.all (not . Text.isSuffixOf (Text.pack ".")) set ->
              (verb, set) : settings rest
          | otherwise -> settings rest
        [] -> []
      offends paragraph =
        let retains = Foldable.any (\phrase -> Text.isInfixOf (Text.pack phrase) paragraph) ["still a", "still land", "in addition to"]
            wrong (verb, set) = case Maybe.mapMaybe (\w -> Map.lookup (bare w) typeWords) set of
              [] -> False
              named@(first : _)
                | retains -> Foldable.any (wrote ChangeMode.Replace) named || wroteCreature ChangeMode.Replace
                | not (Text.isPrefixOf (Text.pack "become") verb) -> False
                | otherwise -> wrote ChangeMode.InAddition first || (Foldable.notElem (Text.pack "artifact") set && wroteCreature ChangeMode.InAddition)
         in Foldable.any wrong (settings (Text.words paragraph))
   in Foldable.any offends (Text.lines (maybe Text.empty Normalise.withoutReminders (Face.oracleText face)))

-- The effects of each ability or mode a face prints, one list per Oracle
-- paragraph it is written in, or per numeral of a chapter line: each mode of its spell, rooms and printed and
-- granted abilities, its shared clauses, and each pregame action. Nested
-- effects are left to the reader to close over.
investigateUnits :: Face.Face Card.Type.Card -> [[Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]]
investigateUnits face =
  let modalUnits modal = Foldable.toList (Mode.allEffects (Modal.sharedMode modal)) : Modal.modeEffects modal
      units =
        Children.abilityLeaves
          { Children.abilityModal = Const.Const . modalUnits,
            Children.abilityReplacement = Const.Const . pure . replacementPrintedEffects
          }
   in Children.listFaceChildren
        Children.faceLeaves
          { Children.faceModal = Const.Const . modalUnits,
            Children.faceActivated = Children.activatedAbilityChildren units,
            Children.faceReplacement = Children.printedReplacementChildren units,
            Children.faceTriggered = Children.triggeredAbilityChildren units,
            Children.faceRoom = Const.Const . modalUnits . DungeonRoom.ability
          }
        face
        <> Foldable.concatMap (modalUnits . ActivatedAbility.modal) (grantedActivatedAbilities face)
        <> Foldable.concatMap (modalUnits . TriggeredAbility.modal) (grantedTriggeredAbilities face)
        <> handActions face

-- The keywords the pool's faces print whose rules mint a triggered ability
-- (Parun.Engine.Keyword.abilitiesFor): echo, and not equip.
triggeredKeywordsOf :: [Printing.Printing] -> Set.Set Keyword.Keyword
triggeredKeywordsOf ps = Set.fromList $ do
  p <- ps
  face <- Foldable.toList (Card.Type.faces (Printing.card p))
  keyword <- Map.keys (Face.keywords face)
  Monad.guard (not (Foldable.null (KeywordEngine.abilitiesFor keyword 1)))
  pure keyword

-- Whether a face prints an AlternativeKeywordCost carrying an ordinal and
-- designating one of `triggering`.
ordinalTriggerAlternative :: Set.Set Keyword.Keyword -> Face.Face Card.Type.Card -> Bool
ordinalTriggerAlternative triggering card =
  let rows = do
        PlayerEffect.AlternativeKeywordCost row <- fmap PlayerStaticAbility.effect (Face.playerAbilities card <> grantedPlayerAbilities card)
        pure row
   in Foldable.any (\row -> Maybe.isJust (AlternativeKeywordCost.onlyFirst row) && Foldable.any (KeywordEngine.designates (AlternativeKeywordCost.grantedBy row)) (Set.toList triggering)) rows

anyFace :: (Face.Face Card.Type.Card -> Bool) -> Card.Type.Card -> Bool
anyFace p = Foldable.any p . Card.Type.faces

-- A face beside the walks the pool-wide lints share: its cardFilters, its
-- encoding, its encoding's string leaves counted, its effects, its
-- replacement effects, the faces it mints and the slots it and they declare
-- and bind.
-- Gathering them is most of what a lint costs, so the pool's are gathered once
-- ('surveyedPool'), each field when a case first reads it, and every case reads
-- those; a lint's proof on a face it doctored surveys that face itself.
data Surveyed = MkSurveyed
  { surveyedFace :: Face.Face Card.Type.Card,
    surveyedFilters :: [(Framing, Filter.Type.Filter Keyword.Keyword)],
    surveyedEncoding :: Value.Value,
    surveyedStrings :: Map.Map Text.Text Int,
    surveyedResolutionEffects :: [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)],
    surveyedAuthoredEffects :: [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)],
    surveyedReplacementEffects :: [ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))],
    surveyedMinted :: [Face.Face Card.Type.Card],
    surveyedDeclaredTargetSlots :: Set.Set SlotName.SlotName,
    surveyedBoundSlots :: Set.Set SlotName.SlotName
  }

survey :: Face.Face Card.Type.Card -> Surveyed
survey card =
  let encoded = encodeFace card
   in MkSurveyed
        { surveyedFace = card,
          surveyedFilters = cardFilters card,
          surveyedEncoding = encoded,
          surveyedStrings = stringLeaves encoded,
          surveyedResolutionEffects = cardResolutionEffects card,
          surveyedAuthoredEffects = cardAuthoredEffects card,
          surveyedReplacementEffects = cardReplacementEffects card,
          surveyedMinted = mintedFaces card,
          surveyedDeclaredTargetSlots = declaredTargetSlots card,
          surveyedBoundSlots = boundSlots card
        }

-- How many times each string sits in this encoding as a value, never a key.
stringLeaves :: Value.Value -> Map.Map Text.Text Int
stringLeaves =
  let go acc value = case value of
        Value.String t -> Map.insertWith (+) (String.unwrap t) 1 acc
        Value.Array a -> Foldable.foldl' go acc (Array.unwrap a)
        Value.Object o -> Foldable.foldl' (\m pair -> go m (Pair.value pair)) acc (Object.unwrap o)
        Value.Null _ -> acc
        Value.Boolean _ -> acc
        Value.Number _ -> acc
   in go Map.empty

-- How many times a string sits in a face's encoding as a value: an atom's
-- codec tag, counted as FilterPositionLintSpec.jsonAtoms counts it.
surveyedAtoms :: Text.Text -> Surveyed -> Int
surveyedAtoms tag = Map.findWithDefault 0 tag . surveyedStrings

-- Whether a face's encoding can hold this value somewhere: every string the
-- value carries, as often as it carries it. A needle it fails occurs nowhere.
surveyedMayHold :: Value.Value -> Surveyed -> Bool
surveyedMayHold needle card = Foldable.and (Map.mapWithKey (\t n -> surveyedAtoms t card >= n) (stringLeaves needle))

-- A walk of a face's encoding that counts only what sits under that string,
-- skipped where the encoding never writes it.
surveyedWalk :: Text.Text -> (Value.Value -> Int) -> Surveyed -> Int
surveyedWalk tag walk card = if surveyedAtoms tag card == 0 then 0 else walk (surveyedEncoding card)

-- A face as card JSON spells it.
encodeFace :: Face.Face Card.Type.Card -> Value.Value
encodeFace = Codec.encode (Face.Codec.codec Card.Codec.codec)

-- Every card that loaded, each face surveyed. S.allPrintings is what fails a
-- case over a file that did not load.
surveyedPool :: [(FilePath, Either Text.Text Card.Type.Card)] -> [(Printing.Printing, [Surveyed])]
surveyedPool loaded = do
  (_, Right card) <- loaded
  pure (Printing.ofCard card, fmap survey (Foldable.toList (Card.Type.faces card)))

-- anyFace over withMinted, for a lint a minted face owes as much as a printed
-- one: CR 111.3's token, CR 114.4's emblem and a conjured card each answer for
-- their own text, against what their own object binds rather than the minter's.
anyFaceOrMinted :: (Face.Face Card.Type.Card -> Bool) -> Card.Type.Card -> Bool
anyFaceOrMinted p = anyFace (Foldable.any p . withMinted)

-- anyFaceOrMinted over a printing's surveyed faces.
anySurveyedOrMinted :: (Face.Face Card.Type.Card -> Bool) -> [Surveyed] -> Bool
anySurveyedOrMinted p = Foldable.any (\c -> p (surveyedFace c) || Foldable.any p (surveyedMinted c))

-- A one-faced spell whose only text mints a face through `mint`, and the
-- fixture the minted-face self-tests misauthor: whatever the minted face
-- prints, a lint can find only by descending through mintedFaces.
mintingSpell :: (Face.Face Card.Type.Card -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Face.Face Card.Type.Card -> Card.Type.Card
mintingSpell mint face =
  oneFaced
    ( (vanillaFace "Minter" instantLine)
        { Face.spell = lintModal [mint face] []
        }
    )

-- CR 111.1: "create a token", the token being `face`.
createToken :: Face.Face Card.Type.Card -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
createToken face = Effect.Create (Create.MkCreate (Quantity.Type.Literal 1) (oneFaced face) EntryRiders.defaultValue Nothing (PlayerRef.Relative PlayerRelation.You) False False Nothing Nothing False [])

-- "Conjure a card named ... into your hand", the card being `face`.
conjureCard :: Face.Face Card.Type.Card -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
conjureCard face = Effect.Conjure (Conjure.MkConjure Conjure.defaultQuantity (ConjureCards.Written (NonEmpty.singleton (oneFaced face))) Conjure.defaultSelection False ConjureDestination.Hand Nothing (PlayerRef.Relative PlayerRelation.You))

-- The same fanout for a lint that GATHERS rather than decides.
overFaces :: (Face.Face Card.Type.Card -> [a]) -> Card.Type.Card -> [a]
overFaces f = Foldable.concatMap f . NonEmpty.toList . Card.Type.faces

-- Every activated ability a printing's faces and the faces they mint print,
-- beside the printing's name.
namedActivatedAbilities :: Printing.Printing -> [(CardName.CardName, ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
namedActivatedAbilities printing = fmap ((,) (S.nameOf (Printing.card printing))) (overFaces (Foldable.concatMap Face.activatedAbilities . withMinted) (Printing.card printing))

-- Every claim parun makes about how its own card files are authored, swept over
-- the whole corpus. A sweep alone proves nothing about the lint it runs -- a
-- correctly authored pool passes a lint that never fires -- so most cases here
-- pair their sweep with a hand-built offender proving the REJECTING direction.
lintSpec :: (Stack.HasCallStack, Monad n) => DataRoot.DataRoot -> Spec.Spec IO n -> Registry.Registry IO -> [(FilePath, Either Text.Text Card.Type.Card)] -> [(Printing.Printing, [Surveyed])] -> n ()
lintSpec dataRoot s registry corpus pool = Spec.describe s "Lint" $ do
  -- The SPELL half of the D4 dataflow lint: every slot an effect reads is
  -- declared, and every declared slot is read. Equality, not subset: a slot no
  -- effect reads is a card announcing a target it ignores -- representable in
  -- Magic, not in this pool. Loosen to superset if such a card ever lands. A
  -- slot only a delayed ability the mode arms reads is read (armedReads).
  --
  -- The ability carriers get the same equality through the same
  -- modalSlotsOffend, in the three sweeps further down (#1043).
  --
  -- Over withMinted: a conjured card is cast like a printed one (CR 601.2), so
  -- its spell owes the same equality against its own costs.
  Spec.it s "every mode's slot reads equal its declared slots" $ do
    let -- What CASTING binds rather than a target slot declaring it, subtracted
        -- from the READ side. It cannot be added to the declared side instead:
        -- the "no reserved binding slot is ever a declared target slot" sweep
        -- below forbids a card declaring either of these, so the two rules would
        -- be mutually unsatisfiable.
        --
        --   * Binding.you, unconditionally. CR 109.5's first sentence covers a
        --     spell ("the object's controller, its would-be controller (if a
        --     player is attempting to play, cast, or activate it)"), and
        --     Parun.Engine.Cast.castSpell stamps the caster for EVERY spell at CR
        --     601.2i -- so Char's "and 2 damage to you" is a slot read on a spell
        --     exactly as Brothers of Fire's is on an activated ability.
        --   * Binding.variableX, and only when the cost declares an X -- in
        --     either half of it, per `declaresVariable`. CR 601.2b's X is an
        --     ordinary slot read since #14 retired Quantity.X, so it arrives here
        --     like any other -- but casting binds it, so it belongs here exactly
        --     when the cost declares it. That IS the "reads X iff the cost
        --     declares X" lint, now falling out of the ordinary comparison
        --     instead of needing its own pass. activatedAbilityOffends says the
        --     same thing about an activation cost.
        --   * Binding.triggerSource, unconditionally, for Binding.you's reason
        --     one rule over: CR 201.5's "text that refers to the object it's on
        --     by name means just that particular object" covers a spell, and
        --     Parun.Engine.Cast.castSpell stamps CR 601.2a's stack incarnation for
        --     EVERY spell at the same step -- so Chronomantic Escape's "exile
        --     Chronomantic Escape with three time counters on it" is a slot read
        --     on a spell exactly as a kinship card's "this creature" is on a
        --     trigger.
        --   * Binding.revealedCard, and only when the cost reveals a card the
        --     payer chooses, per `revealsAsCost`. CR 601.2h's payment binds it
        --     and Parun.Engine.Cast folds it onto the spell, so Living Destiny's
        --     "the revealed card's mana value" is an ordinary slot read.
        --     activatedAbilityOffends offers no such exemption: no printing puts
        --     this component on an activation cost.
        --   * the record a cost's own payment binds, per
        --     Cost.announcedRecords, and only when the cost has that component.
        --     CR 601.2h's payment binds it and Parun.Engine.Cast folds it onto
        --     the spell, so each is an ordinary slot read of the BINDING alone:
        --     Binding.beheldObject for CR 701.4b's "if a Dragon was beheld"
        --     (Osseous Exhale), Binding.collectedEvidence for CR 701.59c's "if
        --     evidence was collected", and Binding.waterbendCost and
        --     Binding.blightCost for "if this spell's additional cost was paid"
        --     (Spirit Water Revival, Cinder Strike).
        --   * Binding.sacrificedPermanent, and only when the cost sacrifices a
        --     permanent the payer chooses, per `sacrificesAsCost`. CR 601.2h's
        --     payment binds it and Parun.Engine.Cast folds it onto the spell, so
        --     Fling's "the sacrificed creature's power" is an ordinary slot read --
        --     answered off CR 608.2h's last known information by
        --     Parun.Engine.Resolve.Slots.effectViewOf, the permanent being in a
        --     graveyard by then. activatedAbilityOffends grants the same exemption
        --     against the same `sacrificesAsCost` for Jarad, Golgari Lich Lord.
        --   * Binding.discardedCard, and only when the cost discards a card,
        --     per `discardsAsCost`: Parun.Engine.Cast folds it onto the spell,
        --     so Grab the Prize's "the discarded card" is an ordinary slot read.
        --   * Binding.exiledCard, and only when the cost exiles a card, per
        --     `exilesCardAsCost`: Parun.Engine.Cast folds it onto the spell, so
        --     Corpse Explosion's "the exiled card's power" is an ordinary slot
        --     read.
        --   * Binding.exiledPermanent, and only when the cost exiles permanents
        --     the payer chooses, per `exilesPermanentsAsCost`: Soul Exchange's
        --     "if the exiled creature was a Thrull".
        --   * Binding.tappedPermanent or Binding.untappedPermanent, and only
        --     when the cost taps or untaps permanents the payer chooses, per
        --     `turnedAsCost`: Swallow Whole's "the creature tapped to pay this
        --     spell's additional cost".
        --   * the numbers announced apart from X, per Cost.announcedCounts, and
        --     only when the cost announces them (CR 601.2b): Burn at the Stake's
        --     "the number of creatures tapped this way".
        --   * Binding.convokers, and only when the face has convoke:
        --     Parun.Engine.Cast binds it, so Everything Comes to Dust's "a
        --     creature that convoked this spell" is an ordinary slot read.
        --   * the slot a CR 118.12 cost paid at resolution binds, per
        --     `payGateBound`.
        --   * Binding.printedAlternativeCost, and only when the face prints an
        --     alternative cost: Parun.Engine.Cast binds it for a spell cast for
        --     one, so Baleful Mastery's "if the {1}{B} cost was paid" is an
        --     ordinary Quantity.WasBound read.
        --   * Binding.optionalCostPaid at each index into CastingCosts.optionalCosts:
        --     Parun.Engine.Cast binds every one, so Taste of Paradise's "for
        --     each additional {1}{G} you paid" is an ordinary slot read.
        --   * Binding.additionalCostChosen at each index into
        --     CastingCosts.additionalCostChoices, for the same reason: Lethal
        --     Throwdown's "if the modified creature was sacrificed".
        --   * Binding.modeChooser, and only when the face names a chooser other
        --     than its caster (Face.modeChooser): Parun.Engine.Cast stamps CR
        --     700.2e's chooser for exactly those, so Fatal Lore's "that player"
        --     is an ordinary slot read.
        cardOffends card =
          let announcedX =
                if Foldable.any declaresVariable (spellCostsOf card)
                  then Set.singleton Binding.variableX
                  else Set.empty
              revealed =
                if Foldable.any revealsAsCost (spellCostsOf card)
                  then Set.singleton Binding.revealedCard
                  else Set.empty
              sacrificed =
                if Foldable.any sacrificesAsCost (spellCostsOf card)
                  then Set.singleton Binding.sacrificedPermanent
                  else Set.empty
              discarded =
                if Foldable.any discardsAsCost (spellCostsOf card)
                  then Set.singleton Binding.discardedCard
                  else Set.empty
              exiled =
                if Foldable.any exilesCardAsCost (spellCostsOf card)
                  then Set.singleton Binding.exiledCard
                  else Set.empty
              exiledPermanents =
                if Foldable.any exilesPermanentsAsCost (spellCostsOf card)
                  then Set.singleton Binding.exiledPermanent
                  else Set.empty
              tapped = foldMap turnedAsCost (spellCostsOf card)
              counted = Set.fromList (Foldable.concatMap Cost.announcedCounts (spellCostsOf card))
              convoking =
                if Map.member Keyword.Convoke (Face.keywords card)
                  then Set.singleton Binding.convokers
                  else Set.empty
              recorded = Set.unions (fmap Cost.announcedRecords (spellCostsOf card))
              chooser =
                if Face.modeChooser card /= PlayerRelation.You
                  then Set.singleton Binding.modeChooser
                  else Set.empty
              alternative =
                if Foldable.null (CastingCosts.alternativeCosts (Face.castingCosts card))
                  then Set.empty
                  else Set.singleton Binding.printedAlternativeCost
              optional = Set.fromList (zipWith const (fmap Binding.optionalCostPaid [0 ..]) (CastingCosts.optionalCosts (Face.castingCosts card)))
              choices = Set.fromList (zipWith const (fmap Binding.additionalCostChosen [0 ..]) (CastingCosts.additionalCostChoices (Face.castingCosts card)))
           in modalSlotsOffend (armedReads card) (Set.unions [Set.fromList [Binding.you, Binding.triggerSource], announcedX, revealed, sacrificed, discarded, exiled, exiledPermanents, tapped, counted, convoking, recorded, chooser, alternative, optional, choices, payGateBound (Face.spell card)]) (Face.spell card)
        sweeps = anyFaceOrMinted cardOffends
        offenders = fmap fst (filter (anySurveyedOrMinted cardOffends . snd) pool)
        slot = SlotName.MkSlotName (Text.pack "creature")
        conjuredReading declared = (vanillaFace "Conjured" instantLine) {Face.spell = lintModal [Effect.Tap (Tap.plain (ObjectRef.InSlot slot))] declared}
    Spec.assertEqWith s "no dangling or unused slots" (fmap (S.nameOf . Printing.card) offenders) []
    -- The rejecting direction through the descent, which the corpus never
    -- exercises: the pair differs in the conjured spell declaring its slot.
    Spec.assertBool s (sweeps (mintingSpell conjureCard (conjuredReading []))) "a conjured spell reading a slot it never declares is caught"
    Spec.assertBool s (not (sweeps (mintingSpell conjureCard (conjuredReading [slot])))) "and one declaring it is accepted"
    -- CR 702.51c: a pair differing in the convoke the slot is bound by.
    let convokedReading keywords = oneFaced ((vanillaFace "Convoked" instantLine) {Face.keywords = keywords, Face.spell = lintModal [Effect.Tap (Tap.plain (ObjectRef.InSlot Binding.convokers))] []})
    Spec.assertBool s (sweeps (convokedReading Map.empty)) "a spell without convoke reading its convokers is caught"
    Spec.assertBool s (not (sweeps (convokedReading (Map.singleton Keyword.Convoke 1)))) "and one with it is accepted"
    -- CR 608.2c: shared clauses (Call Damage Control's) read the modes' slots,
    -- and only those. The first reading is a mode's slot only they read; the
    -- second is a name no mode declares, beside a mode reading its own.
    let tapping read_ = Effect.Tap (Tap.plain (ObjectRef.InSlot read_))
        sharedReading own read_ = oneFaced ((vanillaFace "Shared" instantLine) {Face.spell = (lintModal own [slot]) {Modal.shared = Seq.singleton (Mint.mandatory (Seq.singleton (tapping read_)))}})
    Spec.assertBool s (not (sweeps (sharedReading [] slot))) "shared clauses reading a mode's slot are accepted"
    Spec.assertBool s (sweeps (sharedReading [tapping slot] (SlotName.MkSlotName (Text.pack "other")))) "shared clauses reading no mode's slot are caught"
  -- The ENCHANT half, which the sweep above cannot reach: CR 303.4a's slot is
  -- declared on the FACE beside the modes (Card.enchantSlotMap), so it is in no
  -- mode's targetSlots and Resolve.modeSlots never folds it.
  --
  -- A one-sided claim rather than the equality above, and the asymmetry is where
  -- the slot is DECLARED: CR 303.4a puts it on the enchant ability, beside the
  -- modes rather than in one, so there is no mode whose declared set it belongs to
  -- and nothing for an equality to compare it against. What CR 601.2c answers it
  -- with is bound under Card.enchantSlot like any other target (Parun.Engine.Stack
  -- reads it back from there), so "reads nothing" is the whole of what there is to
  -- say. What it fences is a pool, filter or CR 202.3 computed bound naming a
  -- slot: it would compile, pass every lint here, and then be judged in
  -- Target.slotContext against whatever the announcement happened to seed.
  --
  -- BOTH roads to that slot, printed and granted (enchantSlots), and the granted
  -- one owes the claim even harder: a CR 613.1f grant is a CR 611.2 continuous
  -- effect that outlives the resolution that wrote it, so nothing that resolution
  -- bound is in scope when CR 601.2c chooses for a bestowed spell or CR 303.4c's
  -- state-based action re-reads CR 702.5a against a permanent. Declaring the name
  -- in the granting mode would not rescue it, which is why this is a "reads
  -- nothing" claim rather than a fold into Resolve.slotsOf's ModifyTarget arm.
  Spec.it s "an enchant slot reads no slot, printed or granted" $ do
    ps <- S.allPrintings s corpus
    let reads_ face = Set.unions (fmap (Map.keysSet . Resolve.targetSlotSlots) (enchantSlots face))
        offenders = filter (anyFace (not . Set.null . reads_) . Printing.card) ps
        prints field = Foldable.any (anyFace (not . Foldable.null . field) . Printing.card) ps
    -- One guard per road, because a pool with no enchant slot at all would pass
    -- saying nothing -- and a pool that only PRINTS them would say nothing about
    -- the granted half.
    Spec.assertBool s (prints Face.enchant) "the pool prints an enchant slot"
    Spec.assertBool s (prints grantedEnchantSlots) "the pool grants an enchant slot"
    Spec.assertEqWith s "no enchant slot names a slot" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 604.3 / 604.3a: a static ability is flagged characteristic-defining,
  -- which the projection applies first in its layer (CR 613.3), exactly when
  -- it has the rule's shape: it defines only its own subtypes (criteria 1 and
  -- 3), unconditionally (criterion 5), and functions in every zone (CR 604.3).
  -- Both ways, so an unflagged "is also a ..." cannot fall back to timestamps.
  Spec.it s "CR 604.3a a static ability is characteristic-defining exactly when it has the rule's shape" $ do
    ps <- S.allPrintings s corpus
    let flagged = filter StaticAbility.characteristicDefining . Face.staticAbilities
        definesSubtype m = case m of
          Modification.CreatureSubtype {} -> True
          Modification.LandSubtype {} -> True
          Modification.Subtype {} -> True
          Modification.AddEverySubtype _ -> True
          _ -> False
        shaped sa =
          StaticAbility.affected sa == Affected.MatchingAnywhere Filter.Type.IsSource
            && Maybe.isNothing (StaticAbility.condition sa)
            && StaticAbility.functionsFrom sa == Set.fromList [minBound .. maxBound]
            && Foldable.all definesSubtype (StaticAbility.modifications sa)
        mismatched sa = StaticAbility.characteristicDefining sa /= shaped sa
        offenders = filter (anyFace (Foldable.any mismatched . Face.staticAbilities) . Printing.card) ps
        abilities = Foldable.concatMap (overFaces flagged . Printing.card) ps
    Spec.assertBool s (not (Foldable.null abilities)) "the pool prints a characteristic-defining static ability"
    Spec.assertEqWith s "no static ability's flag departs from its shape" (fmap (S.nameOf . Printing.card) offenders) []
    Spec.assertBool s (Foldable.all (\sa -> mismatched sa {StaticAbility.functionsFrom = Set.empty}) abilities) "and a flagged one functioning on the battlefield alone is caught"
    Spec.assertBool s (Foldable.all (\sa -> mismatched sa {StaticAbility.characteristicDefining = False}) abilities) "and an unflagged one with the shape is caught"
  -- CR 118.8 / 601.2b: a choice with ONE option is a mandatory additional cost,
  -- which CastingCosts.additionalCosts carries unless it holds MANA -- Water Whip's
  -- waterbend {5}, a CostComponent list having no mana part. The empty choice is
  -- refused on the wire (Parun.Codec.CostChoice), so one option stating no mana
  -- is the mistranscription left for a lint to catch.
  Spec.it s "a choice cost offers more than one payment or pays mana" $ do
    ps <- S.allPrintings s corpus
    let choicesOf = Foldable.concatMap (CastingCosts.additionalCostChoices . Face.castingCosts) . Card.Type.faces . Printing.card
        paysMana cost = not (Foldable.null (foldMap ManaCost.unwrap (Cost.Type.mana cost)))
        misfiled choice = case CostChoice.unwrap choice of
          only :| [] -> not (paysMana only)
          _ -> False
        offenders = filter (Foldable.any misfiled . choicesOf) ps
    -- Guards, since a pool printing neither shape would pass saying nothing
    -- (Caustic Exhale, Water Whip).
    Spec.assertBool s (Foldable.any (Foldable.any ((> 1) . Foldable.length . CostChoice.unwrap) . choicesOf) ps) "the pool prints a choice cost"
    Spec.assertBool s (Foldable.any (Foldable.any ((== 1) . Foldable.length . CostChoice.unwrap) . choicesOf) ps) "the pool prints a mandatory additional cost paying mana"
    Spec.assertEqWith s "no one-option choice cost states a cost CastingCosts.additionalCosts could carry" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 706.4's "the other result", which only a TWO-die instruction has: with
  -- any other count what the roller did not choose is not one number, and
  -- Parun.Engine.Resolve leaves the slot unbound rather than guessing which of
  -- them the card meant. So a card writing the slot at another count is asking
  -- for a number nothing will ever bind, which compiles and reads as zero. A
  -- total chooses nothing, so it has no other result either. Nor does an
  -- instruction several players roll: each roller has their own, and one
  -- ignoring a roll of its own (CR 706.6) has one left. A pair read
  -- each on its own (Celebr-8000) binds its second die there, so it owes the
  -- slot. A roll whose results are counted (Luck Bobblehead) binds its second
  -- count there at any number of dice, so it owes the slot exactly where it
  -- names a second class; several rollers would each have their own counts.
  Spec.it s "a roll binds the other result only where it rolls two dice" $ do
    let binds effect = case effect of
          Effect.RollDie rollDie -> Maybe.isJust (RollDie.other rollDie)
          _ -> False
        offends effect = case effect of
          Effect.RollDie rollDie ->
            let hasOther = Maybe.isJust (RollDie.other rollDie)
                several = not (oneRoller (RollDie.roller rollDie))
                notAPair = RollDie.count rollDie /= Quantity.Type.Literal 2 || Maybe.isJust (RollDie.keep rollDie) || several
             in case RollDie.reading rollDie of
                  DiceReading.ChooseOne -> hasOther && notAPair
                  DiceReading.Total -> hasOther
                  DiceReading.Both -> not hasOther || notAPair
                  DiceReading.Matching _ second -> hasOther /= Maybe.isJust second || several
          _ -> False
        -- CR 109.5's "you" or one seat a slot names (GO TO JAIL's "that
        -- player"); any other reference may name several.
        oneRoller ref = case ref of
          PlayerRef.Relative PlayerRelation.You -> True
          PlayerRef.InSlot _ -> True
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . surveyedResolutionEffects) . snd) pool)
    -- A guard, since a pool binding no other result at all would pass saying
    -- nothing (Valiant Endeavor).
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any binds . surveyedResolutionEffects) . snd) pool) "the pool binds a roll's other result"
    Spec.assertEqWith s "no roll binds an other result it cannot name" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 608.2f, kept as a rule rather than as a card's default, in both
  -- directions. An action that can't be processed simultaneously makes its loop
  -- owe ForEach.individually: a draw (CR 121.2), a cast (CR 608.2g) and a
  -- repeated read or mill (CR 701.17a) of one library's top, rule 608.2f's own
  -- Soulfire Eruption example.
  -- The loop's own member's library is not one, each member's being another
  -- library.
  -- Every other action is processed for every member at once, so a loop saying
  -- `individually` owes one of those, another action taken in sequence, or
  -- LoopOrder.StartingWith.
  --
  -- The body is read TRANSITIVELY (effectWithNested), so a loop nested inside a
  -- loop makes the outer one sequential too: the outer action contains the inner.
  Spec.it s "a ForEach is individually processed exactly where its body is not simultaneous" $ do
    let loopsOf = Maybe.mapMaybe (\effect -> case effect of Effect.ForEach loop -> Just loop; _ -> Nothing)
        notTheMember loop player = player /= PlayerRef.InSlot (ForEach.slot loop)
        sharedLibrary loop ref = case ref of
          ObjectRef.TopOfLibrary top -> notTheMember loop (TopOfLibrary.player top)
          ObjectRef.TopOfLibraryUntil top -> notTheMember loop (TopOfLibraryUntil.player top)
          _ -> False
        sequentialAction loop effect = case effect of
          Effect.Draw {} -> True
          Effect.OfferCast {} -> True
          Effect.MoveToZone move -> sharedLibrary loop (MoveToZone.ref move)
          Effect.Mill mill -> notTheMember loop (Mill.player mill)
          _ -> False
        -- Sequential by a ruling or by the action itself: Liege of the
        -- Hollows' payments (2008-04-01), Hive Mind's copies, put on the stack
        -- one at a time, a repeated proliferate, and Kaboom!'s reveals; and
        -- Sword-Point Diplomacy's per-card offer (2017-09-29).
        inSequence loop effect =
          sequentialAction loop effect || case effect of
            Effect.PayAny {} -> True
            Effect.CopyStackObject {} -> True
            Effect.Proliferate {} -> True
            Effect.Reveal reveal -> sharedLibrary loop (Reveal.ref reveal)
            _ -> Maybe.isJust (ForEach.payGate loop)
        holds action loop = Foldable.any (Foldable.any (action loop) . effectWithNested) (Children.loopBodies loop)
        owes loop = holds sequentialAction loop && not (ForEach.individually loop)
        -- Every reveal a pass makes at once walks from the same library top, so
        -- two members sharing a library find one card.
        revealsShared loop effect = case effect of
          Effect.Reveal reveal -> sharedLibrary loop (Reveal.ref reveal)
          _ -> False
        together loop = holds revealsShared loop && not (ForEach.individually loop)
        stray loop = ForEach.individually loop && not (startsWithAPlayer loop) && not (holds inSequence loop)
        cardsWith p = fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any (Foldable.any p . loopsOf . surveyedResolutionEffects) . snd) pool)
    -- A guard, since a pool with no such loop at all would pass saying nothing
    -- (Soulfire Eruption reads the library top, Diminishing Returns draws).
    Spec.assertBool s (not (Foldable.null (cardsWith (holds sequentialAction)))) "the pool holds a loop whose body cannot be processed simultaneously"
    Spec.assertEqWith s "CR 608.2f every such loop states it" (cardsWith owes) []
    Spec.assertEqWith s "CR 608.2f no other loop does" (cardsWith stray) []
    -- Exempt: no player controls two members of either loop, Chaos Mutation's
    -- targets having different controllers and each player sacrificing one
    -- permanent to Vaevictis Asmadi.
    Spec.assertEqWith s "CR 608.2f no loop reveals from one library for several members at once" (cardsWith together) (fmap (CardName.MkCardName . Text.pack) ["Chaos Mutation", "Vaevictis Asmadi, the Dire"])
  -- Two shapes Parun.Engine.Resolve.Arms.Zones.forEach would misread: a choice in
  -- the body of an offer several players answer, which names no one of them to
  -- make it ahead (Resolve.Effect.loopOffers), and an individually processed
  -- offer with a body for another outcome.
  Spec.it s "CR 101.4 no per-member offer leaves its shape to the engine" $ do
    portal <- S.printingOf s registry "Possessed Portal"
    let loopsOf = Maybe.mapMaybe (\effect -> case effect of Effect.ForEach loop -> Just loop; _ -> Nothing)
        shared payer = case payer of
          PlayerRef.Relative relation -> relation /= PlayerRelation.You
          _ -> False
        manyChoose loop = Foldable.any (\gate -> shared (PayGate.payer gate) && Resolve.Common.announces gate (Foldable.toList (ForEach.body loop))) (ForEach.payGate loop)
        otherOutcomes loop = ForEach.individually loop && not (Map.null (ForEach.outcomes loop))
        offends loop = manyChoose loop || otherOutcomes loop
        printed = loopsOf (cardResolutionEffects (S.combinedFace portal))
        opponents loop = loop {ForEach.payGate = fmap (\gate -> gate {PayGate.payer = PlayerRef.Relative PlayerRelation.Opponent}) (ForEach.payGate loop)}
        branching loop = loop {ForEach.individually = True, ForEach.outcomes = Map.singleton (PayBranch.IfPaid Nothing) (ForEach.body loop)}
    Spec.assertEqWith s "no card writes either" (fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any (Foldable.any offends . loopsOf . surveyedResolutionEffects) . snd) pool)) []
    Spec.assertEqWith s "a doctored Possessed Portal offered to every opponent is caught" (fmap (offends . opponents) printed) [True]
    Spec.assertEqWith s "and one with a body for paying, one member at a time" (fmap (offends . branching) printed) [True]
  -- Parun.Engine.Resolve.Common.poolFor makes a pass's damage, losses, gains and counters
  -- happen together, so what one member's part did is not known as its body
  -- runs. A loop over numbers has no pool for damage.
  Spec.it s "CR 608.2f no loop tallies what its members do together" $ do
    ps <- S.allPrintings s corpus
    brawl <- S.printingOf s registry "Alpha Brawl"
    let bodyOf face =
          Foldable.concatMap
            ( \effect -> case effect of
                Effect.ForEach loop | not (ForEach.individually loop) -> fmap ((,) False) (Foldable.toList (Children.loopBodies loop))
                Effect.ForEachNumber loop | not (ForEachNumber.individually loop) -> fmap ((,) True) (Foldable.toList (ForEachNumber.body loop))
                _ -> []
            )
            (cardResolutionEffects face)
        unpooled numbered effect = case effect of
          Effect.DealDamage {} -> numbered || Maybe.isNothing (Resolve.Common.poolFor effect)
          Effect.LoseLife {} -> Maybe.isNothing (Resolve.Common.poolFor effect)
          Effect.PutCounters put -> Maybe.isJust (PutCounters.totalAtMost put)
          _ -> False
        offends (numbered, effect) = Foldable.any (unpooled numbered) (effectWithNested effect)
        printed = bodyOf (S.combinedFace brawl)
        tallied (numbered, effect) = (numbered, case effect of Effect.DealDamage damage -> Effect.DealDamage damage {DealDamage.tally = Just (SlotName.MkSlotName (Text.pack "dealt"))}; _ -> effect)
    Spec.assertEqWith s "no card writes one" (fmap (S.nameOf . Printing.card) (filter (anyFace (Foldable.any offends . bodyOf) . Printing.card) ps)) []
    Spec.assertEqWith s "a doctored Alpha Brawl counting its damage is caught" (fmap (offends . tallied) printed) [True, True]
    Spec.assertEqWith s "and one dealing it once for each number" (fmap (\(_, effect) -> offends (True, effect)) printed) [True, True]
  -- CR 101.4 / 608.2e: a loop over several players makes each choice for every
  -- member before it acts, but only a choice that is an instruction of its own
  -- (Parun.Engine.Children.choosesOnly). One made inside the action is made as
  -- that member acts, showing the next player a card CR 101.4a keeps hidden: so
  -- one instruction names all the players instead (Show and Tell), and a number
  -- to draw is chosen in a loop ahead of the drawing one (Indentured Djinn).
  -- Players searching libraries decide before any card found moves (CR 701.23i),
  -- which one Search naming them all does; so does one player searching all
  -- their libraries (Jace, Architect of Thought).
  -- Diminishing Returns is the exception, by its ruling of 2016-06-08; a loop
  -- with a printed starting player goes one at a time by its text (Eureka).
  Spec.it s "no loop over players hides a choice inside its action" $ do
    let loopsOf = Maybe.mapMaybe (\effect -> case effect of Effect.ForEach loop -> Just loop; _ -> Nothing)
        overSeveral loop =
          not (startsWithAPlayer loop) && case ForEach.ref loop of
            ObjectRef.Players who -> case PlayersWho.players who of
              PlayerRef.Relative PlayerRelation.You -> False
              PlayerRef.Relative _ -> True
              PlayerRef.EachPlayerExcept _ -> True
              PlayerRef.RelativeToBound relation _ -> relation /= PlayerRelation.You
              _ -> False
            _ -> False
        fromHand effect =
          case effect of
            Effect.Discard (Discard.Counted _) -> True
            Effect.Discard (Discard.AnyNumber _) -> True
            _ -> False
            || Foldable.any (\ref -> case ref of ObjectRef.ChosenCardInHand _ -> True; _ -> False) (Resolve.effectObjectRefs effect)
        bodyOf = Foldable.concatMap effectWithNested . Children.loopBodies
        choosesInHand loop = overSeveral loop && Foldable.any fromHand (bodyOf loop)
        searches loop = overSeveral loop && Foldable.any (\effect -> case effect of Effect.Search search -> Foldable.elem (PlayerRef.InSlot (ForEach.slot loop)) [Search.searcher search, Search.owner search]; _ -> False) (bodyOf loop)
        numbersADraw loop = overSeveral loop && Foldable.any (\effect -> case effect of Effect.ChooseNumber _ -> True; _ -> False) (bodyOf loop) && Foldable.any (\effect -> case effect of Effect.Draw _ -> True; _ -> False) (bodyOf loop)
        cardsWith p = fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any (Foldable.any p . loopsOf . surveyedResolutionEffects) . snd) pool)
    Spec.assertEqWith s "CR 101.4a no loop chooses a card in hand as it acts" (cardsWith choosesInHand) []
    Spec.assertEqWith s "CR 701.23i no loop has its players search, or be searched, one after another" (cardsWith searches) []
    Spec.assertEqWith s "CR 608.2e no loop but Diminishing Returns' chooses a number as it draws" (cardsWith numbersADraw) [CardName.MkCardName (Text.pack "Diminishing Returns")]
  -- The REJECTING direction, against printed Auras restated rather than card
  -- files, as the hand-action lint below does it. Filter.IsBound is the atom, since
  -- BoundSlots.boundSlots is one of the three folds targetSlotSlots joins.
  Spec.it s "the lint itself catches an enchant slot naming a slot" $ do
    pacifism <- S.printingOf s registry "Pacifism"
    let face = S.combinedFace pacifism
        stray = SlotName.MkSlotName (Text.pack "stray")
        named = fmap (\slot -> slot {TargetSlot.filter = Just (Filter.Type.IsBound stray)}) (Face.enchant face)
        reads_ slots = Set.unions (fmap (Map.keysSet . Resolve.targetSlotSlots) slots)
    Spec.assertEqWith s "the real Pacifism's enchant slot reads nothing" (reads_ (Face.enchant face)) Set.empty
    Spec.assertEqWith s "a filter naming a slot is reported" (reads_ named) (Set.singleton stray)
  -- And the same rejection on the GRANTED road, which is a separate case because
  -- it is a separate reader: Gliding Licid prints no enchant ability at all and
  -- writes CR 613.1f's grant from an activated ability's Effect.ModifyTarget, so
  -- the slot arrives through grantedModifications and nothing else.
  Spec.it s "the lint itself catches a granted enchant slot naming a slot" $ do
    licid <- S.printingOf s registry "Gliding Licid"
    let face = S.combinedFace licid
        stray = SlotName.MkSlotName (Text.pack "stray")
        named = fmap (\slot -> slot {TargetSlot.filter = Just (Filter.Type.IsBound stray)}) (enchantSlots face)
        reads_ slots = Set.unions (fmap (Map.keysSet . Resolve.targetSlotSlots) slots)
    -- FIRST, because it is the whole of what this case proves: drop the granted
    -- road from enchantSlots and there is no slot left to plant a filter on, so
    -- this reads Set.empty. The two below are preconditions on the fixture.
    Spec.assertEqWith s "a granted enchant slot naming a slot is reported" (reads_ named) (Set.singleton stray)
    Spec.assertEqWith s "Gliding Licid prints no enchant ability" (Face.enchant face) []
    Spec.assertEqWith s "the real granted slot reads nothing" (reads_ (enchantSlots face)) Set.empty
  -- The same equality over the two PREGAME windows, which the sweep above does not
  -- reach: Card.allEffects is the spell's modes, and CR 103.5b's and CR 103.6's
  -- actions hang off Parun.Types.Face beside it. See handActionSlotsOffend for why
  -- the declared side is empty and why only `self` comes off the read side.
  Spec.it s "every hand action reads only what performing it binds" $ do
    ps <- S.allPrintings s corpus
    let offenders = filter (anyFace handActionSlotsOffend . Printing.card) ps
        prints field = Foldable.any (anyFace (not . Foldable.null . field) . Printing.card) ps
    -- The guards, because a sweep over an empty traversal passes saying nothing.
    -- One per window, so the sweep cannot go quiet by the pool losing either, and
    -- one for a hand action that actually READS a slot -- without that last the
    -- subtraction above is never exercised and the lint would pass with any
    -- `handActionBound` at all.
    Spec.assertBool s (prints Face.mulliganActions) "the pool prints a mulligan action"
    Spec.assertBool s (prints Face.openingHandActions) "the pool prints an opening-hand action"
    Spec.assertBool s (prints Face.gameStartActions) "the pool prints a game-start action"
    Spec.assertBool
      s
      (Foldable.any (anyFace (not . Foldable.all (Foldable.all (Map.null . Resolve.slotsOf)) . handActions) . Printing.card) ps)
      "the pool has a hand action that reads a slot"
    Spec.assertEqWith s "no hand action reads an unbound slot" (fmap (S.nameOf . Printing.card) offenders) []
  -- The REJECTING direction, against the printed card restated rather than a card
  -- file, as the Room and repeated-face-name lints do it. Leyline of the Void is
  -- the card that makes the trap concrete: its CR 103.6a action reads `self`, so a
  -- sweep that did not subtract the performer's binding would demand a targetSlots
  -- entry the reserved-name sweep below forbids, and the two would be mutually
  -- unsatisfiable.
  -- CR 103.6a and CR 103.6b are the only opening-hand actions, and
  -- Mulligan.handWindowExcept's termination rests on it: it caps a reveal per
  -- card and relies on the other kind leaving the hand. An action that is
  -- neither would be re-offered for as long as the player took it.
  Spec.it s "CR 103.6 every opening-hand action reveals its card or puts it onto the battlefield" $ do
    ps <- S.allPrintings s corpus
    let entersItself =
          Foldable.any
            ( \effect -> case effect of
                Effect.MoveToZone move -> MoveToZone.ref move == ObjectRef.InSlot Binding.triggerSource && MoveToZone.zone move == Zone.Battlefield
                _ -> False
            )
            . HandAction.effects
        offends = Foldable.any (\action -> not (Mulligan.revealsItself action || entersItself action)) . Face.openingHandActions
        offenders = filter (anyFace offends . Printing.card) ps
    Spec.assertBool s (Foldable.any (anyFace (Foldable.any Mulligan.revealsItself . Face.openingHandActions) . Printing.card) ps) "the pool prints an opening-hand reveal"
    Spec.assertEqWith s "every opening-hand action is rule 103.6a's or rule 103.6b's" (fmap (S.nameOf . Printing.card) offenders) []
    chancellor <- S.printingOf s registry "Chancellor of the Forge"
    let face = S.combinedFace chancellor
    Spec.assertBool s (not (offends face)) "the real Chancellor of the Forge is accepted"
    Spec.assertBool s (offends face {Face.openingHandActions = [HandAction.MkHandAction Nothing []]}) "an action that does neither is rejected"
  -- Mulligan.actionsFor reads the printed face, so an effect taking abilities
  -- away from cards in a hand would leave their CR 103.5b and 103.6 actions
  -- standing. No printed card writes one; that reader and Parun.Types.Face cite
  -- this case.
  Spec.it s "CR 113.6 no card writes an ability removal reaching a hand" $ do
    ps <- S.allPrintings s corpus
    let offenders = filter (anyFace stripsHandAbilities . Printing.card) ps
    Spec.assertEqWith s "no card removes abilities from cards in a hand" (fmap (S.nameOf . Printing.card) offenders) []
    -- Yixlid Jailer's "Cards in graveyards lose all abilities" is the shape one
    -- zone over, so it is accepted, and moved to a hand it is rejected.
    jailer <- S.printingOf s registry "Yixlid Jailer"
    let face = S.combinedFace jailer
        reaching affected = face {Face.staticAbilities = fmap (\ability -> ability {StaticAbility.affected = affected}) (Face.staticAbilities face)}
        landSubtype = face {Face.staticAbilities = fmap (\ability -> ability {StaticAbility.affected = Affected.MatchingAnywhere (Filter.Type.And []), StaticAbility.modifications = pure (Modification.LandSubtype ChangeMode.Replace Subtype.Swamp)}) (Face.staticAbilities face)}
    Spec.assertBool s (not (stripsHandAbilities face)) "the real Yixlid Jailer is accepted"
    Spec.assertBool s (stripsHandAbilities (reaching (Affected.MatchingOffBattlefield (Filter.Type.IsInZone Zone.Hand) Nothing Nothing))) "cards in hands losing all abilities is rejected"
    Spec.assertBool s (stripsHandAbilities (reaching (Affected.MatchingAnywhere (Filter.Type.HasCardType CardType.Land)))) "lands in every zone losing all abilities is rejected"
    Spec.assertBool s (not (stripsHandAbilities (reaching (Affected.Matching (Filter.Type.And []))))) "permanents losing all abilities is accepted"
    Spec.assertBool s (stripsHandAbilities landSubtype) "CR 305.7 a land type set in every zone is rejected"
  -- Parun.Types.FlipCoin's `each` gives each object or player one coin by one
  -- flipper; several coins an owner, or several flippers save where each flips
  -- their own (Goblin Assassin), would leave unsaid which coin is the owner's.
  -- No printed card writes either.
  Spec.it s "a per-owner coin flip is one coin, by its controller or by its owner" $ do
    let offends effect = case effect of
          Effect.FlipCoin flipCoin -> Maybe.isJust (FlipCoin.each flipCoin) && (FlipCoin.count flipCoin /= FlipCoin.defaultCount || (FlipCoin.flipper flipCoin /= FlipCoin.defaultFlipper && FlipCoin.each flipCoin /= Just FlipCoin.eachFlipper))
          _ -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . surveyedAuthoredEffects) . snd) pool)
    Spec.assertEqWith s "no card flips a per-owner coin otherwise" (fmap (S.nameOf . Printing.card) offenders) []
    rakdos <- S.printingOf s registry "Rakdos, the Showstopper"
    let flips = do
          Effect.FlipCoin flipCoin <- cardAuthoredEffects (S.combinedFace rakdos)
          Monad.guard (Maybe.isJust (FlipCoin.each flipCoin))
          pure flipCoin
    Spec.assertBool s (not (Foldable.null flips) && not (Foldable.any (offends . Effect.FlipCoin) flips)) "the real Rakdos, the Showstopper is accepted"
    Spec.assertBool s (Foldable.all (\flipCoin -> offends (Effect.FlipCoin flipCoin {FlipCoin.count = FlipCount.Coins (Quantity.Type.Literal 2)})) flips) "two coins an object are rejected"
    Spec.assertBool s (Foldable.all (\flipCoin -> offends (Effect.FlipCoin flipCoin {FlipCoin.count = FlipCount.UntilLoss FlipStop.AtLoss})) flips) "coins an object until a loss are rejected"
    Spec.assertBool s (Foldable.all (\flipCoin -> offends (Effect.FlipCoin flipCoin {FlipCoin.flipper = PlayerRef.Relative PlayerRelation.AnyPlayer})) flips) "several flippers are rejected"
  -- Parun.Types.FlipCount's UntilLoss stops at CR 705.2's lost flip, which a
  -- flip read for its faces never has. No printed card writes one, nor an
  -- until-loss flip by anyone but "you" (Scryfall o:"until you lose a flip",
  -- 2026-11-30).
  Spec.it s "an until-loss coin flip is a win/lose flip by its controller" $ do
    let offends effect = case effect of
          Effect.FlipCoin flipCoin -> untilLoss (FlipCoin.count flipCoin) && (FlipCoin.reading flipCoin /= CoinReading.Wins || FlipCoin.flipper flipCoin /= FlipCoin.defaultFlipper)
          _ -> False
        untilLoss count = case count of
          FlipCount.UntilLoss {} -> True
          FlipCount.Coins {} -> False
        offenders = fmap fst (filter (Foldable.any (Foldable.any offends . surveyedAuthoredEffects) . snd) pool)
    Spec.assertEqWith s "no card flips for faces, or by another player, until a loss" (fmap (S.nameOf . Printing.card) offenders) []
    march <- S.printingOf s registry "Mirror March"
    let flips = do
          Effect.FlipCoin flipCoin <- cardAuthoredEffects (S.combinedFace march)
          Monad.guard (untilLoss (FlipCoin.count flipCoin))
          pure flipCoin
    Spec.assertBool s (not (Foldable.null flips) && not (Foldable.any (offends . Effect.FlipCoin) flips)) "the real Mirror March is accepted"
    Spec.assertBool s (Foldable.all (\flipCoin -> offends (Effect.FlipCoin flipCoin {FlipCoin.reading = CoinReading.Heads})) flips) "an until-loss flip for faces is rejected"
    Spec.assertBool s (Foldable.all (\flipCoin -> offends (Effect.FlipCoin flipCoin {FlipCoin.flipper = PlayerRef.Relative PlayerRelation.AnyPlayer})) flips) "an until-loss flip by every player is rejected"
  -- Unprinted: a CR 705.3 statement reaching past the turn's first flip. Edgar,
  -- King of Figaro's is the only printed statement (Scryfall o:"come up heads"
  -- and o:"win those flips", 2026-11-30); a stated win on every flip would loop
  -- an until-loss flip (CR 104.4b).
  Spec.it s "a stated coin flip is the turn's first" $ do
    let offends = cardWritesPlayerEffect $ \effect -> case effect of
          PlayerEffect.StateCoinFlip statement -> not (StatedFlip.firstEachTurn statement)
          _ -> False
    Spec.assertEqWith s "no card states a coin flip outside the turn's first" (fmap (S.nameOf . Printing.card . fst) (filter (anySurveyedOrMinted offends . snd) pool)) []
    edgar <- S.printingOf s registry "Edgar, King of Figaro"
    let face = S.combinedFace edgar
        everyFlip effect = case effect of
          PlayerEffect.StateCoinFlip statement -> PlayerEffect.StateCoinFlip statement {StatedFlip.firstEachTurn = False}
          other -> other
        doctored = face {Face.playerAbilities = fmap (\ability -> ability {PlayerStaticAbility.effect = everyFlip (PlayerStaticAbility.effect ability)}) (Face.playerAbilities face)}
    Spec.assertBool s (not (offends face)) "the real Edgar, King of Figaro is accepted"
    Spec.assertBool s (offends doctored) "its statement reaching every flip is rejected"
  -- Unprinted: a resolved CR 601.2c targeting requirement, which
  -- Parun.Engine.PlayerEffect.forbidsTargeting would read as a prohibition.
  -- Scryfall o:"must choose at least one", 2026-12-14, finds Coalition Flag,
  -- Coalition Honor Guard and Standard Bearer, each a printed static; a spell
  -- making a player choose one would refute it.
  Spec.it s "no card writes a resolved targeting requirement" $ do
    let demanding effect = case effect of
          PlayerEffect.RestrictTargeting restriction -> TargetRestriction.stance restriction == TargetStance.OneMustBeChosen
          _ -> False
        offends = cardWritesPlayerEffect demanding
    Spec.assertEqWith s "no card writes a resolved targeting requirement" (fmap (S.nameOf . Printing.card . fst) (filter (anySurveyedOrMinted offends . snd) pool)) []
    veil <- S.printingOf s registry "Autumn's Veil"
    let face = S.combinedFace veil
        restrictions = do
          Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ (PlayerEffect.RestrictTargeting restriction)) <- cardAuthoredEffects face
          pure restriction
    Spec.assertBool s (not (Foldable.null restrictions) && not (offends face)) "the real Autumn's Veil is accepted"
    Spec.assertBool s (Foldable.all (\restriction -> demanding (PlayerEffect.RestrictTargeting restriction {TargetRestriction.stance = TargetStance.OneMustBeChosen})) restrictions) "its prohibition doctored to a requirement is rejected"
  -- Unprinted: a resolved "can target only" narrowing, which
  -- Parun.Engine.PlayerEffect.forbidsTargeting does not read. Scryfall o:"can
  -- target only", 2026-12-20, finds Wall of Shadows alone, a printed static; a
  -- spell stopping what can target only some objects would refute it.
  Spec.it s "no card writes a resolved can-target-only narrowing" $ do
    let narrowing effect = case effect of
          PlayerEffect.RestrictTargeting restriction -> Maybe.isJust (TargetRestriction.canTargetOnly restriction)
          _ -> False
        offends = cardWritesPlayerEffect narrowing
    Spec.assertEqWith s "no card writes a resolved can-target-only narrowing" (fmap (S.nameOf . Printing.card . fst) (filter (anySurveyedOrMinted offends . snd) pool)) []
    veil <- S.printingOf s registry "Autumn's Veil"
    let face = S.combinedFace veil
        restrictions = do
          Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ (PlayerEffect.RestrictTargeting restriction)) <- cardAuthoredEffects face
          pure restriction
    Spec.assertBool s (not (Foldable.null restrictions) && not (offends face)) "the real Autumn's Veil is accepted"
    Spec.assertBool s (Foldable.all (\restriction -> narrowing (PlayerEffect.RestrictTargeting restriction {TargetRestriction.canTargetOnly = Just (Filter.Type.HasSubtype Subtype.Wall)})) restrictions) "its prohibition narrowed to what can target only Walls is rejected"
  -- Unprinted: a shroud waiver reaching players, which
  -- Parun.Engine.PlayerEffect.ignoresPlayerHexproof would drop. Scryfall
  -- o:"as though it didn't have shroud" and o:"as though they didn't have
  -- shroud", 2026-12-19, find Autumn Willow alone, which waives its own; a
  -- card letting a player target players past shroud would refute it.
  Spec.it s "no card waives shroud for players" $ do
    let playersPastShroud effect = case effect of
          PlayerEffect.TargetPastHexproof e -> HexproofExemption.players e && HexproofExemption.waives e == Untargetable.Shroud
          _ -> False
        offends = cardWritesPlayerEffect playersPastShroud
    Spec.assertEqWith s "no card waives shroud for players" (fmap (S.nameOf . Printing.card . fst) (filter (anySurveyedOrMinted offends . snd) pool)) []
    willow <- S.printingOf s registry "Autumn Willow"
    let face = S.combinedFace willow
        exemptions = do
          Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ (PlayerEffect.TargetPastHexproof e)) <- cardAuthoredEffects face
          pure e
    Spec.assertBool s (not (Foldable.null exemptions) && not (offends face)) "the real Autumn Willow is accepted"
    Spec.assertBool s (Foldable.all (\e -> playersPastShroud (PlayerEffect.TargetPastHexproof e {HexproofExemption.players = True})) exemptions) "its waiver doctored to reach players is rejected"
  Spec.it s "the lint itself catches a hand action naming a slot nothing binds" $ do
    leyline <- S.printingOf s registry "Leyline of the Void"
    let face = S.combinedFace leyline
        overActions f card = card {Face.openingHandActions = fmap (\action -> action {HandAction.effects = fmap f (HandAction.effects action)}) (Face.openingHandActions card)}
        readSlot slot effect = case effect of
          Effect.MoveToZone move -> Effect.MoveToZone move {MoveToZone.ref = ObjectRef.InSlot slot}
          other -> other
        bindSlot slot effect = case effect of
          Effect.MoveToZone move -> Effect.MoveToZone move {MoveToZone.slot = Just slot}
          other -> other
        stray = SlotName.MkSlotName (Text.pack "stray")
    Spec.assertBool s (not (handActionSlotsOffend face)) "the real Leyline of the Void is accepted"
    Spec.assertBool s (handActionSlotsOffend (overActions (readSlot stray) face)) "a slot nothing binds is rejected"
    let asGameStart card = card {Face.openingHandActions = [], Face.gameStartActions = Face.openingHandActions card}
    Spec.assertBool s (handActionSlotsOffend (asGameStart (overActions (readSlot stray) face))) "and in a vanguard's game-start action"
    -- The dataflow the lint must NOT reject: an action that defines a slot and then
    -- reads it back, which is Resolve.definedSlots' whole job on the resolution
    -- carriers.
    Spec.assertBool
      s
      (not (handActionSlotsOffend (overActions (bindSlot stray . readSlot stray) face)))
      "a slot the action itself defines is accepted"
    -- And the BINDING half, which ownBoundSlots now reaches through the same two
    -- fields: writing CR 113.7's reserved name from inside the action clobbers what
    -- performHandAction stamped.
    Spec.assertEqWith
      s
      "CR 113.7 self bound by a hand action is caught, and the real card binds nothing"
      (reservedBindings (overActions (bindSlot Binding.triggerSource) face), reservedBindings face)
      (Set.singleton Binding.triggerSource, Set.empty)
  -- The D4 lint above is strictly per mode, so two modes of one card sharing a
  -- slot NAME pass it. This is the missing half, and the check both
  -- Modal.allTargetSlots and Modal.modesTargetSlots now name in their own
  -- comments as the thing that lets them union safely (#475). See
  -- cardSlotNamesCollide for what a shared name silently does.
  Spec.it s "no card's modes share a target slot name" $ do
    ps <- S.allPrintings s corpus
    let declaring modal =
          Foldable.length (filter (not . Map.null . Mode.targetSlots) (Foldable.toList (Modal.modes modal)))
        offenders = filter (anyFaceOrMinted cardSlotNamesCollide . Printing.card) ps
    -- Guards against passing vacuously: a pool whose every modal had at most one
    -- slot-declaring mode could not collide whatever the lint said. Dream's Grip
    -- is the spell that makes it real; Aether Channeler's triggered ability is
    -- the multi-mode ability nearest to it, with one declaring mode of three.
    Spec.assertBool s (Foldable.any (Foldable.any ((> 1) . declaring) . overFaces faceAndGrantedModals . Printing.card) ps) "the pool has a modal with two slot-declaring modes"
    Spec.assertEqWith s "no fused mode slot" (fmap (S.nameOf . Printing.card) offenders) []
  -- The sweep above passes because the pool is authored correctly, so it proves
  -- nothing about the lint. The REJECTING direction is proven here, against
  -- hand-built offenders and against Dream's Grip misauthored on purpose --
  -- never a card file, since a card that offends a lint must not be loadable.
  Spec.it s "the lint itself catches two modes declaring one slot name" $ do
    dreamsGrip <- S.printingOf s registry "Dream's Grip"
    let creature = SlotName.MkSlotName (Text.pack "creature")
        victim = SlotName.MkSlotName (Text.pack "victim")
        tap slot = Effect.Tap (Tap.plain (ObjectRef.InSlot slot))
        shared = modalActivated [lintMode [tap creature] [creature], lintMode [tap creature] [creature]]
        distinct = modalActivated [lintMode [tap creature] [creature], lintMode [tap victim] [victim]]
        collides = anyFaceOrMinted cardSlotNamesCollide
        sharing = (vanillaFace "Sharer" instantLine) {Face.activatedAbilities = [shared]}
        melding result = Effect.Meld (Meld.MkMeld (plantedRef "me") (oneFaced result) EntryRiders.defaultValue)
        quoting ability = oneFaced ((vanillaFace "Granter" instantLine) {Face.spell = lintModal [Effect.ModifyTarget (ModifyTarget.MkModifyTarget Duration.UntilEndOfTurn (Modification.GainAbility ability) (plantedRef "mt") Nothing)] []})
        sharedTrigger = (oneEffectTrigger (TriggerCondition.Enters EntersTrigger.defaultValue) (tap creature)) {TriggeredAbility.modal = ActivatedAbility.modal shared}
        -- Dream's Grip's own two modes, renamed to one shared slot: the exact
        -- authoring the card avoids, and the CR 702.42a fusion it would cause.
        face = S.combinedFace dreamsGrip
        fuse mode = mode {Mode.targetSlots = Map.mapKeys (const creature) (Mode.targetSlots mode)}
        fused = face {Face.spell = (Face.spell face) {Modal.modes = fmap fuse (Modal.modes (Face.spell face))}}
    Spec.assertBool s (cardSlotNamesCollide (face {Face.activatedAbilities = [shared]})) "two modes sharing one name are rejected"
    Spec.assertBool s (not (cardSlotNamesCollide (face {Face.activatedAbilities = [distinct]}))) "and two modes naming distinct slots are accepted"
    Spec.assertBool s (cardSlotNamesCollide fused) "Dream's Grip with both modes on one slot is rejected"
    Spec.assertBool s (not (collides (Printing.card dreamsGrip))) "and the real card, naming them 'tapped' and 'untapped', is accepted"
    Spec.assertBool s (collides (mintingSpell melding sharing)) "a melded permanent's modes sharing one name are rejected"
    Spec.assertBool s (collides (mintingSpell createToken sharing)) "and a token's"
    Spec.assertBool s (collides (quoting (GrantedAbility.Activated shared))) "and a quoted activated ability's"
    Spec.assertBool s (collides (quoting (GrantedAbility.Triggered sharedTrigger))) "and a quoted triggered ability's"
    Spec.assertBool s (not (collides (quoting (GrantedAbility.Activated distinct)))) "and a quoted ability naming distinct slots is accepted"
    -- CR 702.140a's slot, which Card.modesTargetSlotsGiven fuses into the SPELL's
    -- modes the way CR 303.4a's enchant slot is: a spell mode named `mutate`
    -- would be shadowed on any card that also carried the keyword, so the lint
    -- rejects the name on every card rather than only on the ones carrying it.
    let mutated = face {Face.spell = (Face.spell face) {Modal.modes = Seq.singleton (lintMode [tap Card.mutateSlot] [Card.mutateSlot])}}
    Spec.assertBool s (cardSlotNamesCollide mutated) "a spell mode declaring the mutate slot's name is rejected"
  -- CR 601.2d's division, which a card must read as the part each of the
  -- divided slot's own targets is dealt.
  Spec.it s "no card's division goes unread or is read elsewhere" $ do
    ps <- S.allPrintings s corpus
    let offenders = filter (anyFaceOrMinted cardDivisionsDangle . Printing.card) ps
    Spec.assertBool s (Foldable.any (anyFace (Foldable.any (Foldable.any (Foldable.any (Maybe.isJust . TargetSlot.divided) . Mode.targetSlots) . Modal.modes) . faceModals) . Printing.card) ps) "the pool has a divided slot"
    Spec.assertEqWith s "no dangling division" (fmap (S.nameOf . Printing.card) offenders) []
  -- And the rejecting direction, against Forked Lightning misauthored on
  -- purpose.
  Spec.it s "the lint itself catches a division nothing reads, and a part read elsewhere" $ do
    lightning <- S.printingOf s registry "Forked Lightning"
    let face = S.combinedFace lightning
        rewrite f = face {Face.spell = (Face.spell face) {Modal.modes = fmap f (Modal.modes (Face.spell face))}}
        undivided mode = mode {Mode.targetSlots = fmap (\slot -> slot {TargetSlot.divided = Nothing}) (Mode.targetSlots mode)}
        unread mode = mode {Mode.clauses = fmap (\clause -> clause {Clause.effects = Seq.empty}) (Mode.clauses mode)}
        upToNothing =
          let bare = lintMode [Effect.Tap (Tap.plain (ObjectRef.InSlot Card.mutateSlot))] [Card.mutateSlot]
           in bare {Mode.targetSlots = fmap (\slot -> slot {TargetSlot.dividedBound = DivisionBound.UpTo}) (Mode.targetSlots bare)}
    Spec.assertBool s (not (cardDivisionsDangle face)) "Forked Lightning reads its division, and is accepted"
    Spec.assertBool s (cardDivisionsDangle (rewrite undivided)) "a part read off an undivided slot is rejected"
    Spec.assertBool s (cardDivisionsDangle (rewrite unread)) "a division nothing reads is rejected"
    Spec.assertBool s (cardDivisionsDangle face {Face.spell = (Face.spell face) {Modal.modes = Seq.singleton upToNothing}}) "up to a total no slot divides is rejected"
  -- And through a delayed ability, against Shambling Swarm misauthored on
  -- purpose: its removal reads the division its dies trigger's PutCounters
  -- slot binds.
  Spec.it s "the lint itself follows a counter placement's division into the delayed removal it arms" $ do
    swarm <- S.printingOf s registry "Shambling Swarm"
    let face = S.combinedFace swarm
        overEffects f mode = mode {Mode.clauses = fmap (\clause -> clause {Clause.effects = fmap f (Clause.effects clause)}) (Mode.clauses mode)}
        overModes f modal = modal {Modal.modes = fmap f (Modal.modes modal)}
        rewrite f = face {Face.triggeredAbilities = fmap (\ability -> ability {TriggeredAbility.modal = overModes (overEffects f) (TriggeredAbility.modal ability)}) (Face.triggeredAbilities face)}
        unslotted effect = case effect of
          Effect.PutCounters put -> Effect.PutCounters put {PutCounters.slot = Nothing}
          _ -> effect
        pot = SlotName.MkSlotName (Text.pack "pot")
        misspelled effect = case effect of
          Effect.RemoveCounters remove -> Effect.RemoveCounters remove {RemoveCounters.quantity = Quantity.Type.Share pot, RemoveCounters.ref = ObjectRef.InSlot pot}
          _ -> effect
        misread effect = case effect of
          Effect.ArmDelayedTrigger arm -> Effect.ArmDelayedTrigger arm {ArmDelayedTrigger.ability = fmap rearmed (ArmDelayedTrigger.ability arm)}
          _ -> effect
        rearmed granted = case granted of
          GrantedAbility.Triggered ability -> GrantedAbility.Triggered ability {TriggeredAbility.modal = overModes (overEffects misspelled) (TriggeredAbility.modal ability)}
          _ -> granted
    Spec.assertBool s (not (cardDivisionsDangle face)) "Shambling Swarm reads the division its placement binds, and is accepted"
    Spec.assertBool s (cardDivisionsDangle (rewrite misread)) "a removal reading a slot nothing divides is rejected"
    Spec.assertBool s (cardDivisionsDangle (rewrite unslotted)) "a removal whose arming placement binds no slot is rejected"
  -- Dramatist's Puppet's and Clockspinning's another-or-one-fewer is offered
  -- among a PERMANENT's counters only.
  Spec.it s "no card's another-or-one-fewer proliferate slot admits a player" $ do
    ps <- S.allPrintings s corpus
    Spec.assertEqWith s "no another-or-one-fewer over a player" (fmap (S.nameOf . Printing.card) (filter (anyFace cardKindChoiceReachesPlayer . Printing.card) ps)) []
  Spec.it s "the lint itself catches an another-or-one-fewer slot admitting a player" $ do
    module_ <- S.printingOf s registry "Animation Module"
    puppet <- S.printingOf s registry "Dramatist's Puppet"
    broker <- S.printingOf s registry "Powerful Broker"
    clockspinning <- S.printingOf s registry "Clockspinning"
    let widen mode = mode {Mode.targetSlots = fmap (\slot -> slot {TargetSlot.pool = Pool.PermanentsAnd PermanentPartner.Players}) (Mode.targetSlots mode)}
        widenModal modal = modal {Modal.modes = fmap widen (Modal.modes modal)}
        widened face =
          face
            { Face.activatedAbilities = fmap (\ability -> ability {ActivatedAbility.modal = widenModal (ActivatedAbility.modal ability)}) (Face.activatedAbilities face),
              Face.triggeredAbilities = fmap (\ability -> ability {TriggeredAbility.modal = widenModal (TriggeredAbility.modal ability)}) (Face.triggeredAbilities face),
              Face.spell = widenModal (Face.spell face)
            }
    Spec.assertBool s (not (cardKindChoiceReachesPlayer (S.combinedFace module_))) "Animation Module's chosen kind reaches a player, and is accepted"
    Spec.assertBool s (not (cardKindChoiceReachesPlayer (S.combinedFace clockspinning))) "Clockspinning targets a permanent or a suspended card, and is accepted"
    Spec.assertBool s (cardKindChoiceReachesPlayer (widened (S.combinedFace clockspinning))) "a chosen kind's another-or-one-fewer slot admitting players is rejected"
    Spec.assertBool s (not (cardKindChoiceReachesPlayer (S.combinedFace puppet))) "Dramatist's Puppet targets a permanent, and is accepted"
    Spec.assertBool s (cardKindChoiceReachesPlayer (widened (S.combinedFace puppet))) "an another-or-one-fewer slot admitting players is rejected"
    Spec.assertBool s (not (cardKindChoiceReachesPlayer (S.combinedFace broker))) "Powerful Broker's another of each kind reaches a player, and is accepted"
  Spec.it s "no card forbids removing any but a stun counter" $ do
    ps <- S.allPrintings s corpus
    Spec.assertEqWith s "no other removal is forbidden" (fmap (S.nameOf . Printing.card) (filter (anyFaceOrMinted cardForbidsOtherRemoval . Printing.card) ps)) []
  Spec.it s "the lint itself catches a removal of another kind forbidden" $ do
    fear <- fmap S.combinedFace (S.printingOf s registry "Fear of Sleep Paralysis")
    solemnity <- fmap S.combinedFace (S.printingOf s registry "Solemnity")
    let naming kind = fear {Face.counterRestrictions = fmap (\restriction -> restriction {CounterRestriction.kind = kind}) (Face.counterRestrictions fear)}
    Spec.assertBool s (not (cardForbidsOtherRemoval fear)) "Fear of Sleep Paralysis names stun counters, and is accepted"
    Spec.assertBool s (not (cardForbidsOtherRemoval solemnity)) "Solemnity forbids a placement, and is accepted"
    Spec.assertBool s (cardForbidsOtherRemoval (naming (Just CounterKind.Loyalty))) "a loyalty counter's removal forbidden is rejected"
    Spec.assertBool s (cardForbidsOtherRemoval (naming Nothing)) "every counter's removal forbidden is rejected"
  -- Demonic Pact's "that hasn't been chosen" on a spell or a mana ability is
  -- read by nothing, so a chosen mode would be offered again.
  Spec.it s "only a triggered or a non-mana activated ability remembers its chosen modes" $ do
    ps <- S.allPrintings s corpus
    pact <- S.printingOf s registry "Demonic Pact"
    porridge <- S.printingOf s registry "Three Bowls of Porridge"
    elves <- S.printingOf s registry "Llanowar Elves"
    let face = S.combinedFace pact
        remembering = Foldable.any ((/= ModeMemory.NoMemory) . Modal.memory . TriggeredAbility.modal) . Face.triggeredAbilities
        sweeps = anyFaceOrMinted cardRemembersUnread
        offenders = filter (sweeps . Printing.card) ps
        onSpell = face {Face.spell = (Face.spell face) {Modal.memory = ModeMemory.ObjectLifetime}}
        elvesFace = S.combinedFace elves
        onMana = elvesFace {Face.activatedAbilities = fmap (\ability -> ability {ActivatedAbility.modal = (ActivatedAbility.modal ability) {Modal.memory = ModeMemory.ObjectLifetime}}) (Face.activatedAbilities elvesFace)}
    Spec.assertBool s (remembering face && not (cardRemembersUnread face)) "Demonic Pact's trigger remembers, and is accepted"
    Spec.assertBool s (not (cardRemembersUnread (S.combinedFace porridge))) "Three Bowls of Porridge's activated ability remembers, and is accepted"
    Spec.assertBool s (cardRemembersUnread onSpell) "a spell's memory is rejected"
    Spec.assertBool s (Foldable.any ManaAbility.isManaAbility (Face.activatedAbilities elvesFace) && cardRemembersUnread onMana) "a mana ability's memory is rejected"
    Spec.assertBool s (sweeps (mintingSpell createToken onMana)) "and a token's is rejected"
    Spec.assertEqWith s "no spell or mana ability remembers" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 603.2h's qualified clause, by ordinal: the corpus half, and the rejecting
  -- direction against Planetarium of Wan Shi Tong misauthored on purpose.
  Spec.it s "no card's 'Do this only once each turn' names a clause its ability lacks" $ do
    ps <- S.allPrintings s corpus
    planetarium <- S.printingOf s registry "Planetarium of Wan Shi Tong"
    let face = S.combinedFace planetarium
        renamed n = face {Face.triggeredAbilities = fmap (\ability -> ability {TriggeredAbility.limit = TriggerLimit.PerTurn (SpentOn.TakingInstruction (ClauseIndex.MkClauseIndex n))}) (Face.triggeredAbilities face)}
        sweeps = anyFaceOrMinted cardLimitDangles
        offenders = filter (sweeps . Printing.card) ps
    Spec.assertBool s (not (Foldable.null (Face.triggeredAbilities face)) && not (cardLimitDangles face)) "Planetarium's limit names its second clause, and is accepted"
    Spec.assertBool s (not (cardLimitDangles (renamed 0))) "as is one naming its first"
    Spec.assertBool s (cardLimitDangles (renamed 2)) "one naming a third clause is rejected"
    Spec.assertBool s (sweeps (mintingSpell createToken (renamed 2))) "and so is a token's"
    Spec.assertEqWith s "no dangling limit" (fmap (S.nameOf . Printing.card) offenders) []
  -- TriggeredAbility.checked qualifies a condition; with none it is a key that
  -- says nothing. The doctored Quakebringer proves the lint is not vacuous.
  -- Parun.Engine.Projection.departedDamageColors reads no departed spell's
  -- ordinal for an AsDamageSource colour change over an nth-cast affected set
  -- (CR 601.2i). Unprinted: Ghostly Flame's change reaches every black or red
  -- permanent and spell. Every carrier of a static ability is walked: a face's
  -- own, one a modification or a resolution's stored effect grants
  -- (grantedStaticAbilities), and a minted token's. The doctored Flame, over
  -- Maelstrom Nexus's affected set, on each carrier proves the lint is not
  -- vacuous.
  Spec.it s "no card writes an AsDamageSource colour change over an nth-cast affected set" $ do
    flame <- S.printingOf s registry "Ghostly Flame"
    nexus <- S.printingOf s registry "Maelstrom Nexus"
    let face = S.combinedFace flame
        counted sa = case StaticAbility.affected sa of
          Affected.MatchingOffBattlefield _ (Just _) _ -> True
          _ -> False
        asDamageSource m = case m of
          Modification.Colors ColorScope.AsDamageSource _ _ -> True
          _ -> False
        changes sa = Foldable.any asDamageSource (StaticAbility.modifications sa)
        offending f = Foldable.any (\sa -> counted sa && changes sa) (Face.staticAbilities f <> grantedStaticAbilities f)
        borrowed = filter counted (Face.staticAbilities (S.combinedFace nexus))
        bad = Foldable.concatMap (\sa -> fmap (\b -> sa {StaticAbility.affected = StaticAbility.affected b}) borrowed) (Face.staticAbilities face)
        doctored = face {Face.staticAbilities = bad}
        granting = GrantedAbility.Static <$> bad
        grantedByStatic = face {Face.staticAbilities = Foldable.concatMap (\sa -> fmap (\g -> sa {StaticAbility.modifications = pure (Modification.GainAbility g)}) granting) (Face.staticAbilities face)}
        grantedByResolution = oneFaced ((vanillaFace "Granter" instantLine) {Face.spell = lintModal (fmap (\g -> Effect.ModifyTarget (ModifyTarget.MkModifyTarget Duration.UntilEndOfTurn (Modification.GainAbility g) (plantedRef "mt") Nothing)) granting) []})
        offenders = fmap fst (filter (anySurveyedOrMinted offending . snd) pool)
    Spec.assertBool s (Foldable.any changes (Face.staticAbilities face) && not (offending face) && not (Foldable.null bad)) "Ghostly Flame's change is accepted"
    Spec.assertBool s (offending doctored) "the lint itself catches one over an nth-cast set"
    Spec.assertBool s (offending grantedByStatic) "and one a static ability grants"
    Spec.assertBool s (anyFaceOrMinted offending grantedByResolution) "and one a resolution's stored effect grants"
    Spec.assertBool s (anyFaceOrMinted offending (mintingSpell createToken doctored)) "and one a token prints"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) offenders) []
  Spec.it s "no card writes a condition check without a condition" $ do
    ps <- S.allPrintings s corpus
    quakebringer <- S.printingOf s registry "Quakebringer"
    let face = S.combinedFace quakebringer
        triggers f = Face.triggeredAbilities f <> delayedDeclarations f <> grantedTriggeredAbilities f
        offends ability = Maybe.isNothing (TriggeredAbility.intervening ability) && TriggeredAbility.checked ability /= InterveningCheck.OnTriggerAndResolution
        offending f = Foldable.any offends (triggers f)
        doctored = face {Face.triggeredAbilities = fmap (\a -> a {TriggeredAbility.intervening = Nothing}) (Face.triggeredAbilities face)}
        offenders = filter (anyFace offending . Printing.card) ps
    Spec.assertBool s (Foldable.any (\a -> TriggeredAbility.checked a == InterveningCheck.OnTriggerOnly) (triggers face) && not (offending face)) "Quakebringer's checked condition is accepted"
    Spec.assertBool s (offending doctored) "the lint itself catches a check with no condition"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 400.7d carries a cost's chosen subtype to the permanent a spell becomes
  -- (Parun.Engine.Event.Core's changeZoneWithCause) and no other quality.
  -- Unprinted: a permanent spell choosing another quality as a cost (Caller of
  -- the Hunt chooses a type; Liquid Fire, a sorcery, a number). The doctored
  -- Caller proves the lint is not vacuous.
  Spec.it s "no permanent card chooses a quality other than a subtype as a cost" $ do
    ps <- S.allPrintings s corpus
    caller <- S.printingOf s registry "Caller of the Hunt"
    let face = S.combinedFace caller
        uncarried component = case component of
          CostComponent.ChooseQuality ChosenQuality.Subtype {} -> False
          CostComponent.ChooseQuality _ -> True
          _ -> False
        offending f = Card.isPermanent f && Foldable.any (Foldable.any uncarried . Cost.Type.components) (spellCostsOf f)
        doctored = face {Face.castingCosts = (Face.castingCosts face) {CastingCosts.additionalCosts = [CostComponent.ChooseQuality (ChosenQuality.Number 0 (Just 5) CardSelection.ByChoice ChoiceDistinct.MayRepeat)]}}
        offenders = filter (anyFace offending . Printing.card) ps
    Spec.assertBool s (not (Foldable.null (CastingCosts.additionalCosts (Face.castingCosts face))) && not (offending face)) "Caller of the Hunt's creature type is accepted"
    Spec.assertBool s (offending doctored) "a number is rejected"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 118.1: CostComponent.OneInstruction groups what one printed verb names,
  -- so two or more parts follow it, all of the one verb Cost.payTogether pays
  -- with. Say Its Name, doctored, proves the lint is not vacuous.
  Spec.it s "CR 118.1 one instruction of a cost groups two or more parts of one verb" $ do
    ps <- S.allPrintings s corpus
    say <- S.printingOf s registry "Say Its Name"
    let written f = spellCostsOf f <> Foldable.concatMap activationCostsOf (Face.activatedAbilities f) <> Foldable.concatMap payGateCostsOf (faceModals f)
        malformed components = case components of
          CostComponent.OneInstruction n : rest ->
            let joined = List.genericTake n rest
             in n < 2 || List.genericLength joined /= n || Foldable.any (Maybe.isNothing . Cost.jointAct) joined || Set.size (Set.fromList (fmap Cost.jointAct joined)) /= 1 || malformed rest
          _ : rest -> malformed rest
          [] -> False
        offending = Foldable.any (malformed . Cost.Type.components) . written
        costs = written (S.combinedFace say)
        isGroup component = case component of
          CostComponent.OneInstruction _ -> True
          _ -> False
    Spec.assertBool s (Foldable.any (Foldable.any isGroup . Cost.Type.components) costs && not (offending (S.combinedFace say))) "Say Its Name's two parts are accepted"
    Spec.assertBool s (malformed [CostComponent.OneInstruction 2, CostComponent.SacrificeThis]) "a group short of its count is rejected"
    Spec.assertBool s (malformed [CostComponent.OneInstruction 2, CostComponent.SacrificeThis, CostComponent.MoveThisFrom (MoveThisFrom.MkMoveThisFrom Zone.Graveyard CostDestination.Exile)]) "two verbs are rejected"
    Spec.assertBool s (malformed [CostComponent.OneInstruction 2, CostComponent.TapThis, CostComponent.TapThis]) "a verb no group pays with is rejected"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) (filter (anyFace offending . Printing.card) ps)) []
  -- CR 122.1: a player's counter kind is put on a player alone, so a counter
  -- trigger naming one on the Left watches a player-admitting holder's
  -- placement (Parun.Engine.Event.Match's admitsPlayerKind); a Self holder, a
  -- holder admitting no player, or a removal never fires. No printing writes
  -- one; the doctored Fabrication Modules prove the lint is not vacuous.
  Spec.it s "no card writes a player's counter kind on a trigger no player placement reaches" $ do
    ps <- S.allPrintings s corpus
    fabrication <- S.printingOf s registry "Fabrication Module"
    let face = S.combinedFace fabrication
        triggers f = Face.triggeredAbilities f <> delayedDeclarations f <> grantedTriggeredAbilities f
        watched = Foldable.concatMap (counterTriggersOf . TriggeredAbility.condition) . triggers
        offending = Foldable.any playerKindUnreached . watched
        doctor g = face {Face.triggeredAbilities = fmap (\a -> a {TriggeredAbility.condition = g (TriggeredAbility.condition a)}) (Face.triggeredAbilities face)}
        rewrite g condition = case condition of
          TriggerCondition.CountersChange counterTrigger -> TriggerCondition.CountersChange (g counterTrigger)
          _ -> condition
        selfHeld = rewrite (\t -> t {CounterTrigger.holder = CounterHolder.Self})
        offenders = filter (anyFace offending . Printing.card) ps
    Spec.assertBool s (Foldable.any (Either.isLeft . CounterTrigger.kind) (watched face) && not (offending face)) "Fabrication Module's energy on its controller is accepted"
    Spec.assertBool s (offending (doctor selfHeld)) "a Self holder is rejected"
    Spec.assertBool s (offending (doctor (rewrite (\t -> t {CounterTrigger.holder = CounterHolder.Permanent (Filter.Type.And []) Nothing})))) "a holder admitting no player is rejected"
    Spec.assertBool s (offending (doctor (rewrite (\t -> t {CounterTrigger.motion = CounterMotion.Removed Nothing})))) "a removal is rejected"
    Spec.assertBool s (offending (doctor (\c -> TriggerCondition.AnyOf [selfHeld c]))) "one inside an AnyOf is rejected"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 701.46a: an adapting face writes Effect.Adapt, the one arm reading
  -- PlayerEffect.AdaptIgnoringCounters (Biomancer's Familiar), never a
  -- PutCounters gated on its own +1/+1 counters. Benthic Biomancer doctored to
  -- that spelling proves the lint is not vacuous.
  Spec.it s "CR 701.46a no adapting card writes adapt as a counter-gated put" $ do
    ps <- S.allPrintings s corpus
    biomancer <- S.printingOf s registry "Benthic Biomancer"
    let face = S.combinedFace biomancer
        bare = Condition.Type.Compares (Compares.MkCompares (Quantity.Type.ObjectCounters CounterKind.PlusOnePlusOne) Comparison.Exactly (Quantity.Type.Literal 0))
        put = Effect.PutCounters (PutCounters.MkPutCounters CounterKind.PlusOnePlusOne [] (Quantity.Type.Literal 1) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))) Nothing Nothing Nothing [])
        respell clause = clause {Clause.condition = Just bare, Clause.effects = pure put}
        respellMode mode = mode {Mode.clauses = fmap respell (Mode.clauses mode)}
        respellAbility ability = ability {ActivatedAbility.modal = (ActivatedAbility.modal ability) {Modal.modes = fmap respellMode (Modal.modes (ActivatedAbility.modal ability))}}
        doctored = face {Face.activatedAbilities = fmap respellAbility (Face.activatedAbilities face)}
    Spec.assertBool s (not (adaptGatedOnCounters face)) "Benthic Biomancer's Effect.Adapt is accepted"
    Spec.assertBool s (adaptGatedOnCounters doctored) "its counter-gated put is rejected"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) (filter (anyFace adaptGatedOnCounters . Printing.card) ps)) []
  -- CR 605.4a leaves a triggered mana ability no stack object, so nothing spends
  -- its "triggers only once" rider (Event.withinTriggerLimit) or raises its CR
  -- 700.2b mode choice (Engine.placeBorne), and
  -- Resolve.Effect.performTriggeredManaAbility reads a clause's "if" and "may"
  -- but not its "if you do", "or" or CR 118.12 cost. No printing carries any of
  -- those, so none may; the doctored Wild Growths prove the lint is not vacuous.
  Spec.it s "CR 605.1b no card writes a trigger limit, a mode choice or an unread clause rider on a triggered mana ability" $ do
    ps <- S.allPrintings s corpus
    growth <- S.printingOf s registry "Wild Growth"
    let face = S.combinedFace growth
        triggers f = Face.triggeredAbilities f <> delayedDeclarations f <> grantedTriggeredAbilities f
        unread clause = Maybe.isJust (Clause.ifTaken clause) || Maybe.isJust (Clause.orElse clause) || Maybe.isJust (Clause.payGate clause)
        clausesOf m = Modal.shared m <> foldMap Mode.clauses (Modal.modes m)
        offends ability = TriggeredAbility.limit ability /= TriggerLimit.Unlimited || Modal.modeCount (TriggeredAbility.modal ability) > 1 || Foldable.any unread (clausesOf (TriggeredAbility.modal ability))
        offending f = Foldable.any offends (filter ManaAbility.mayBeTriggeredManaAbility (triggers f))
        doctor g = face {Face.triggeredAbilities = fmap g (Face.triggeredAbilities face)}
        limited = doctor (\a -> a {TriggeredAbility.limit = TriggerLimit.OncePerGame})
        hanging = doctor (\a -> a {TriggeredAbility.modal = (TriggeredAbility.modal a) {Modal.modes = fmap (\m -> m {Mode.clauses = fmap (\c -> c {Clause.ifTaken = Just (IfTaken.AnyTaken (pure (ClauseIndex.MkClauseIndex 0)))}) (Mode.clauses m)}) (Modal.modes (TriggeredAbility.modal a))}})
        modal = doctor (\a -> a {TriggeredAbility.modal = (TriggeredAbility.modal a) {Modal.modes = Modal.modes (TriggeredAbility.modal a) <> Modal.modes (TriggeredAbility.modal a)}})
        offenders = filter (anyFace offending . Printing.card) ps
    Spec.assertBool s (Foldable.any ManaAbility.mayBeTriggeredManaAbility (triggers face) && not (offending face)) "Wild Growth's trigger is a triggered mana ability, and is accepted"
    Spec.assertBool s (offending limited) "the lint itself catches a limited one"
    Spec.assertBool s (offending modal) "the lint itself catches a two-mode one"
    Spec.assertBool s (offending hanging) "the lint itself catches an \"if you do\" clause"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 605.5a: ManaAbility.firedFromManaAbility tells no activated mana ability's
  -- resolution from a triggered one's. Wild Growth doctored to Tyvar the
  -- Bellicose's condition proves the lint is not vacuous.
  Spec.it s "CR 605.5a no card adds mana whenever its own mana ability resolves" $ do
    ps <- S.allPrintings s corpus
    growth <- S.printingOf s registry "Wild Growth"
    let face = S.combinedFace growth
        offends ability = TriggeredAbility.condition ability == TriggerCondition.SelfManaAbilityResolves && ManaAbility.mayBeTriggeredManaAbility ability
        offending f = Foldable.any offends (Face.triggeredAbilities f <> delayedDeclarations f <> grantedTriggeredAbilities f)
        doctored = face {Face.triggeredAbilities = fmap (\a -> a {TriggeredAbility.condition = TriggerCondition.SelfManaAbilityResolves}) (Face.triggeredAbilities face)}
    Spec.assertBool s (not (offending face)) "Wild Growth is accepted"
    Spec.assertBool s (offending doctored) "the lint itself catches one"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) (filter (anyFace offending . Printing.card) ps)) []
  -- CR 601.2c / 608.2b: a target slot whose Filter reads the seat announcing
  -- it (SlotChooser.slot) is stamped with that seat by the cast and activation
  -- roads only (Target.stampChoosers); Engine.placeBorne's "Unprinted:" says
  -- why a trigger is not. Scryfall o:"choice they control", 2026-12-10, finds
  -- Evangelize, Preacher, Arena and Magus of the Arena, none triggered;
  -- Mausoleum Turnkey doctored to bind its chooser proves the lint is not
  -- vacuous.
  Spec.it s "no card writes a chooser's seat binding on a triggered ability" $ do
    turnkey <- S.combinedFace <$> S.printingOf s registry "Mausoleum Turnkey"
    let binds slot = Maybe.isJust (SlotChooser.slot =<< TargetSlot.chooser slot)
        modalBinds modal = Foldable.any (Foldable.any binds . Mode.targetSlots) (Modal.modes modal)
        offending f =
          Foldable.any (modalBinds . TriggeredAbility.modal) (Face.triggeredAbilities f <> delayedDeclarations f <> grantedTriggeredAbilities f)
            || Foldable.any (modalBinds . DungeonRoom.ability) (Face.rooms f)
        bound = SlotName.MkSlotName (Text.pack "chooser")
        bindChooser slot = slot {TargetSlot.chooser = fmap (\c -> c {SlotChooser.slot = Just bound}) (TargetSlot.chooser slot)}
        doctored = turnkey {Face.triggeredAbilities = fmap (\a -> a {TriggeredAbility.modal = (TriggeredAbility.modal a) {Modal.modes = fmap (\m -> m {Mode.targetSlots = fmap bindChooser (Mode.targetSlots m)}) (Modal.modes (TriggeredAbility.modal a))}}) (Face.triggeredAbilities turnkey)}
        offenders = fmap fst (filter (anySurveyedOrMinted offending . snd) pool)
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any (Maybe.isJust . TargetSlot.chooser) . Mode.targetSlots) . Modal.modes . TriggeredAbility.modal) (Face.triggeredAbilities turnkey) && not (offending turnkey)) "Mausoleum Turnkey's trigger names a chooser binding no seat, and is accepted"
    Spec.assertBool s (offending doctored) "the lint itself catches a trigger binding its chooser's seat"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 601.7a: each slot's chooser is its own choice (Target.chooseTargets), so
  -- two bound under one name would overwrite each other in Target.stampChoosers.
  -- Evangelize doctored with a second slot of its own proves the lint is not
  -- vacuous.
  Spec.it s "CR 601.7a no ability binds two target choosers under one name" $ do
    evangelize <- S.combinedFace <$> S.printingOf s registry "Evangelize"
    let bound modal = foldMap (Maybe.mapMaybe (SlotChooser.slot Monad.<=< TargetSlot.chooser) . Map.elems . Mode.targetSlots) (Modal.modes modal)
        offending = Foldable.any ((\names -> Set.size (Set.fromList names) /= Foldable.length names) . bound) . faceAndGrantedModals
        beside slots = Map.union slots (Map.mapKeys (const (SlotName.MkSlotName (Text.pack "second"))) slots)
        doctored = evangelize {Face.spell = (Face.spell evangelize) {Modal.modes = fmap (\m -> m {Mode.targetSlots = beside (Mode.targetSlots m)}) (Modal.modes (Face.spell evangelize))}}
        offenders = fmap fst (filter (anySurveyedOrMinted offending . snd) pool)
    Spec.assertBool s (Foldable.any (not . Foldable.null . bound) (faceAndGrantedModals evangelize) && not (offending evangelize)) "Evangelize binds its one chooser, and is accepted"
    Spec.assertBool s (offending doctored) "the lint itself catches two choosers under one name"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) offenders) []
  -- Target.playerChose answers once for a whole announcement, so a target drawn
  -- at random beside a chosen one would count as chosen by a player. Scab-Clan
  -- Giant doctored to choose a second target proves the lint is not vacuous.
  Spec.it s "CR 601.2c no ability mixes a target drawn at random with a chosen one" $ do
    giant <- S.combinedFace <$> S.printingOf s registry "Scab-Clan Giant"
    let selections modal = foldMap (Set.fromList . fmap TargetSlot.selection . Map.elems . Mode.targetSlots) (Modal.modes modal)
        offending = Foldable.any ((> 1) . Set.size . selections) . faceAndGrantedModals
        beside slots = Map.union slots (Map.mapKeys (const (SlotName.MkSlotName (Text.pack "second"))) (fmap (\slot -> slot {TargetSlot.selection = CardSelection.ByChoice}) slots))
        doctored = giant {Face.triggeredAbilities = fmap (\a -> a {TriggeredAbility.modal = (TriggeredAbility.modal a) {Modal.modes = fmap (\m -> m {Mode.targetSlots = beside (Mode.targetSlots m)}) (Modal.modes (TriggeredAbility.modal a))}}) (Face.triggeredAbilities giant)}
        offenders = fmap fst (filter (anySurveyedOrMinted offending . snd) pool)
    Spec.assertBool s (Foldable.any (Set.member CardSelection.AtRandom . selections) (faceAndGrantedModals giant) && not (offending giant)) "Scab-Clan Giant draws its one target at random, and is accepted"
    Spec.assertBool s (offending doctored) "the lint itself catches a second, chosen target"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 734.1 with CR 508.1g: a mana ability exerting an attacker exerted as it
  -- attacks writes Object.exertedBy the value the declaration did, which
  -- Reversal.objectWith cannot tell from no write. No printing exerts as it
  -- attacks and exerts itself for mana, nor grants either, so none may; the
  -- doctored Glory-Bound Initiate, Manaweft Sliver and Levitation prove the lint
  -- is not vacuous.
  Spec.it s "CR 734.1 no card writes an attack exert beside a mana ability that exerts" $ do
    ps <- S.allPrintings s corpus
    initiate <- S.combinedFace <$> S.printingOf s registry "Glory-Bound Initiate"
    elves <- S.combinedFace <$> S.printingOf s registry "Llanowar Elves"
    sliver <- S.combinedFace <$> S.printingOf s registry "Manaweft Sliver"
    levitation <- S.combinedFace <$> S.printingOf s registry "Levitation"
    let exertsAttacking keywords = Foldable.any (\keyword -> case keyword of Keyword.Exert _ -> True; _ -> False) (keywords :: [Keyword.Keyword])
        exertsForMana ability = ManaAbility.isManaAbility ability && Foldable.elem CostComponent.ExertThis (Cost.Type.components (ActivatedAbility.cost ability))
        grantedKeywords f = do
          Modification.GainKeyword keyword <-
            Foldable.concatMap (NonEmpty.toList . StaticAbility.modifications) (Face.staticAbilities f) <> do
              Effect.ModifyTarget m <- cardResolutionEffects f
              pure (ModifyTarget.modification m)
          pure keyword
        offending f =
          (exertsAttacking (Map.keys (Face.keywords f)) && Foldable.any exertsForMana (Face.activatedAbilities f))
            || Foldable.any exertsForMana (grantedActivatedAbilities f)
            || exertsAttacking (grantedKeywords f)
        exerting ability = ability {ActivatedAbility.cost = (ActivatedAbility.cost ability) {Cost.Type.components = Cost.Type.components (ActivatedAbility.cost ability) <> [CostComponent.ExertThis]}}
        ritualist = elves {Face.activatedAbilities = fmap exerting (Face.activatedAbilities elves)}
        both = initiate {Face.activatedAbilities = Face.activatedAbilities ritualist}
        regrant g f = f {Face.staticAbilities = fmap (\a -> a {StaticAbility.modifications = fmap g (StaticAbility.modifications a)}) (Face.staticAbilities f)}
        grantingMana =
          regrant
            ( \m -> case m of
                Modification.GainAbility (GrantedAbility.Activated a) -> Modification.GainAbility (GrantedAbility.Activated (exerting a))
                _ -> m
            )
            sliver
        grantingExert =
          regrant
            ( \m -> case m of
                Modification.GainKeyword _ -> Modification.GainKeyword (Keyword.Exert Exert.plain)
                _ -> m
            )
            levitation
        offenders = filter (anyFace offending . Printing.card) ps
    Spec.assertBool s (exertsAttacking (Map.keys (Face.keywords initiate)) && not (offending initiate)) "Glory-Bound Initiate exerts as it attacks, and is accepted"
    Spec.assertBool s (Foldable.any exertsForMana (Face.activatedAbilities ritualist) && not (offending ritualist)) "a mana ability exerting itself alone is accepted"
    Spec.assertBool s (not (offending sliver) && not (offending levitation)) "Manaweft Sliver's and Levitation's grants are accepted"
    Spec.assertBool s (offending both) "the lint itself catches a face carrying both"
    Spec.assertBool s (offending grantingMana) "the lint itself catches a granted mana ability that exerts"
    Spec.assertBool s (offending grantingExert) "the lint itself catches a granted attack exert"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 607.2h: a "when you do" and its exert paragraph are joined by name on one
  -- face, one offer to a name; a trigger on every exert of its own creature is
  -- one no card prints, "when you do" being linked.
  Spec.it s "CR 607.2h every exert paragraph's name is watched, and every when you do names one" $ do
    ps <- S.allPrintings s corpus
    initiate <- S.combinedFace <$> S.printingOf s registry "Glory-Bound Initiate"
    twins <- S.combinedFace <$> S.printingOf s registry "Trueheart Twins"
    let named f = do
          (Keyword.Exert exert, n) <- Map.toList (Face.keywords f)
          name <- Maybe.maybeToList (Exert.linked exert)
          List.genericReplicate n name
        watched f = do
          TriggerCondition.PermanentActs watching <- fmap TriggeredAbility.condition (Face.triggeredAbilities f <> grantedTriggeredAbilities f)
          pure (PermanentActsTrigger.acted watching)
        unlinked acted = PermanentActed.action acted == PermanentAction.Exert && PermanentActed.permanent acted == ActingPermanent.Self && Maybe.isNothing (PermanentActed.linked acted)
        offending f =
          let names = named f
           in Set.fromList names /= Set.fromList (Maybe.mapMaybe PermanentActed.linked (watched f))
                || Set.size (Set.fromList names) /= Foldable.length names
                || Foldable.any unlinked (watched f)
        rewatch linked f = f {Face.triggeredAbilities = fmap (\t -> t {TriggeredAbility.condition = case TriggeredAbility.condition t of TriggerCondition.PermanentActs p -> TriggerCondition.PermanentActs p {PermanentActsTrigger.acted = (PermanentActsTrigger.acted p) {PermanentActed.linked = linked}}; c -> c}) (Face.triggeredAbilities f)}
        offenders = filter (anyFace offending . Printing.card) ps
    Spec.assertBool s (not (Foldable.null (named initiate)) && not (offending initiate)) "Glory-Bound Initiate's pair is accepted"
    Spec.assertBool s (not (Foldable.null (watched twins)) && not (offending twins)) "Trueheart Twins, linked to no paragraph, is accepted"
    Spec.assertBool s (offending initiate {Face.keywords = Map.empty}) "a name no paragraph gives is caught"
    Spec.assertBool s (offending initiate {Face.triggeredAbilities = []}) "a name nothing watches is caught"
    Spec.assertBool s (offending initiate {Face.keywords = fmap (+ 1) (Face.keywords initiate)}) "two paragraphs of one name are caught"
    Spec.assertBool s (offending (rewatch Nothing initiate) {Face.keywords = Map.empty}) "a trigger on every exert of its own creature is caught"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 106.6 / 107.4c: Parun.Engine.Mana's offer road asks a nested mana
  -- ability's own payment as one whose cost holds no {C}, so Cultivator Drone's
  -- clause could not buy one that did. No printing writes such a mana ability,
  -- so none may; Llanowar Elves doctored to cost {C} proves it is not vacuous.
  Spec.it s "CR 106.6 no card writes a mana ability whose cost contains {C}" $ do
    ps <- S.allPrintings s corpus
    elves <- S.combinedFace <$> S.printingOf s registry "Llanowar Elves"
    let colorless = ManaSymbol.OfType ManaType.Colorless
        costsColorless ability = ManaAbility.isManaAbility ability && Foldable.any (Foldable.elem colorless . ManaCost.unwrap) (Cost.Type.mana (ActivatedAbility.cost ability))
        offending f = Foldable.any costsColorless (Face.activatedAbilities f <> grantedActivatedAbilities f)
        doctored = elves {Face.activatedAbilities = fmap (\a -> a {ActivatedAbility.cost = (ActivatedAbility.cost a) {Cost.Type.mana = Just (ManaCost.MkManaCost [colorless])}}) (Face.activatedAbilities elves)}
    Spec.assertBool s (not (offending elves)) "Llanowar Elves is accepted"
    Spec.assertBool s (offending doctored) "the lint itself catches a mana ability costing {C}"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) (filter (anyFace offending . Printing.card) ps)) []
  -- Unprinted: a ManaProducer.SpellOrAbility row resizing, scaling,
  -- offering a color choice, reading a chosen color or keyed to an amount. Replacement.resolutionUnit
  -- applies such a row's retypes alone; False Dawn retypes to white and keeps
  -- the amount.
  Spec.it s "CR 614.1a no card writes a spell-or-ability mana replacement beyond a retype" $ do
    ps <- S.allPrintings s corpus
    dawn <- S.combinedFace <$> S.printingOf s registry "False Dawn"
    let beyond row =
          ManaR.producer row == ManaProducer.SpellOrAbility
            && ( ManaR.amount row /= ManaScale.Keeps
                   || Maybe.isJust (ManaR.atLeast row)
                   || not (Foldable.all (\p -> case p of ManaInstead.OfType _ _ -> True; ManaInstead.AnyColor -> False; ManaInstead.ChosenColor -> False) (ManaR.produces row))
               )
        offending f = Foldable.any (\r -> case r of ReplacementEffect.ManaR row -> beyond row; _ -> False) (cardReplacementEffects f)
        doctor r = case r of
          ReplacementEffect.ManaR row -> ReplacementEffect.ManaR row {ManaR.amount = ManaScale.Times 2}
          _ -> r
        doctorEffect e = case e of
          Effect.Replace replace -> Effect.Replace replace {Replace.effect = doctor (Replace.effect replace)}
          _ -> e
        doctored = dawn {Face.spell = (Face.spell dawn) {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap (\clause -> clause {Clause.effects = fmap doctorEffect (Clause.effects clause)}) (Mode.clauses mode)}) (Modal.modes (Face.spell dawn))}}
    Spec.assertBool s (not (offending dawn)) "False Dawn is accepted"
    Spec.assertBool s (offending doctored) "the lint itself catches a doubling row"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) (filter (anyFace offending . Printing.card) ps)) []
  -- Unprinted: a ManaR row asking for more than two mana, an amount
  -- Parun.Engine.Production's settlements never tries (CR 106.7).
  Spec.it s "CR 106.12b no card's mana replacement asks for more than two mana" $ do
    ps <- S.allPrintings s corpus
    sphere <- S.combinedFace <$> S.printingOf s registry "Damping Sphere"
    let offending f = Foldable.any (\r -> case r of ReplacementEffect.ManaR row -> Foldable.any (> 2) (ManaR.atLeast row); _ -> False) (cardReplacementEffects f)
        doctor r = case r of
          ReplacementEffect.ManaR row -> ReplacementEffect.ManaR row {ManaR.atLeast = Just 3}
          _ -> r
        doctored = sphere {Face.replacementEffects = fmap (\row -> row {PrintedReplacement.effect = doctor (PrintedReplacement.effect row)}) (Face.replacementEffects sphere)}
    Spec.assertBool s (not (offending sphere)) "Damping Sphere is accepted"
    Spec.assertBool s (offending doctored) "the lint itself catches a row asking for three"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) (filter (anyFace offending . Printing.card) ps)) []
  -- CR 608.2d's either-or, whose two branches must name each other: the corpus
  -- half, with the same shape the slot-name pair above has.
  Spec.it s "no card's either-or names a sibling that does not name it back" $ do
    ps <- S.allPrintings s corpus
    let branching = Foldable.any (Foldable.any (Maybe.isJust . Clause.orElse) . Mode.clauses) . Modal.modes
        offenders = filter (anyFaceOrMinted cardBranchesAreAsymmetric . Printing.card) ps
    -- Guards against passing vacuously: a pool where no clause branches at all
    -- could not offend whatever the lint said. Twiddle, Teardrop Kami, Keys to
    -- the House, Worms of the Earth, Great Intelligence's Plan and Shifting
    -- Ceratops all carry one -- spells, activated abilities and a triggered one
    -- -- and Keys, the Plan and the Ceratops print no "may" over the branches.
    Spec.assertBool s (Foldable.any (anyFace (Foldable.any branching . faceModals) . Printing.card) ps) "the pool has a clause carrying an either-or"
    Spec.assertEqWith s "no half-named branch" (fmap (S.nameOf . Printing.card) offenders) []
  -- And the rejecting direction, against Twiddle misauthored on purpose -- never
  -- a card file, since a card that offends a lint must not be loadable.
  Spec.it s "the lint itself catches an either-or whose sibling does not name it back" $ do
    twiddle <- S.printingOf s registry "Twiddle"
    let face = S.combinedFace twiddle
        -- Every offender is built by rewriting BOTH clauses where the defect is
        -- symmetric, so that each assertion fails for the arm it names: leaving
        -- one clause pointing at a healthy sibling would make the OTHER clause
        -- the offender and the assertion pass without the arm under test.
        rewrite :: [(Int, Maybe OrElse.OrElse)] -> Face.Face Card.Type.Card
        rewrite edits =
          let overClauses clauses = Foldable.foldr (\(i, orElse) -> Seq.adjust' (\clause -> clause {Clause.orElse = orElse}) i) clauses edits
              overMode mode = mode {Mode.clauses = overClauses (Mode.clauses mode)}
           in face {Face.spell = (Face.spell face) {Modal.modes = fmap overMode (Modal.modes (Face.spell face))}}
        -- Twiddle's own chooser, the unmarked "you" (CR 405.4): every offender
        -- below keeps it, so each assertion fails for the arm it names rather
        -- than for the chooser half.
        branchTo n = Just (OrElse.MkOrElse (Set.singleton (ClauseIndex.MkClauseIndex n)) (PlayerRef.Relative PlayerRelation.You) False CardSelection.ByChoice 1 Nothing)
        nobody = Just (OrElse.MkOrElse Set.empty (PlayerRef.Relative PlayerRelation.You) False CardSelection.ByChoice 1 Nothing)
        selfNaming, dangling, disagreeing, halfVillainous :: [(Int, Maybe OrElse.OrElse)]
        selfNaming = [(0, branchTo 0), (1, branchTo 1)]
        dangling = [(0, branchTo 7), (1, branchTo 7)]
        disagreeing = [(0, Just (OrElse.MkOrElse (Set.singleton (ClauseIndex.MkClauseIndex 1)) (PlayerRef.Relative PlayerRelation.AnyPlayer) False CardSelection.ByChoice 1 Nothing))]
        halfVillainous = [(0, Just (OrElse.MkOrElse (Set.singleton (ClauseIndex.MkClauseIndex 1)) (PlayerRef.Relative PlayerRelation.You) True CardSelection.ByChoice 1 Nothing))]
    Spec.assertBool s (not (cardBranchesAreAsymmetric face)) "Twiddle's tap and untap name each other, and are accepted"
    Spec.assertBool s (cardBranchesAreAsymmetric (rewrite [(1, Nothing)])) "a branch whose sibling names nobody back is rejected"
    Spec.assertBool s (cardBranchesAreAsymmetric (rewrite selfNaming)) "two branches each naming themselves are rejected"
    Spec.assertBool s (cardBranchesAreAsymmetric (rewrite dangling)) "branches naming an ordinal no clause has are rejected"
    Spec.assertBool s (cardBranchesAreAsymmetric (rewrite disagreeing)) "and a pair whose halves name different choosers is rejected"
    Spec.assertBool s (cardBranchesAreAsymmetric (rewrite halfVillainous)) "CR 701.55a a pair only one half of which is villainous is rejected"
    Spec.assertBool s (cardBranchesAreAsymmetric (rewrite [(0, nobody), (1, nobody)])) "two branches naming nobody are rejected"
  -- The same direction for a group of three, against Shifting Ceratops.
  Spec.it s "the lint itself catches a group of three one member of which omits another" $ do
    ceratops <- S.printingOf s registry "Shifting Ceratops"
    let face = S.combinedFace ceratops
        overAbility f ability = ability {ActivatedAbility.modal = (ActivatedAbility.modal ability) {Modal.modes = fmap (\mode -> mode {Mode.clauses = f (Mode.clauses mode)}) (Modal.modes (ActivatedAbility.modal ability))}}
        rewrite i orElse = face {Face.activatedAbilities = fmap (overAbility (Seq.adjust' (\clause -> clause {Clause.orElse = orElse}) i)) (Face.activatedAbilities face)}
        naming ns = Just (OrElse.MkOrElse (Set.fromList (fmap ClauseIndex.MkClauseIndex ns)) (PlayerRef.Relative PlayerRelation.You) False CardSelection.ByChoice 1 Nothing)
    Spec.assertBool s (not (cardBranchesAreAsymmetric face)) "reach, trample and haste each name the other two, and are accepted"
    Spec.assertBool s (cardBranchesAreAsymmetric (rewrite 2 (naming [0]))) "haste naming only reach is rejected"
    Spec.assertBool s (cardBranchesAreAsymmetric (rewrite 2 (naming [0, 1, 2]))) "and haste naming itself among the three is rejected"
  -- The unprinted selections, against Shifting Ceratops with every member of its
  -- group rewritten alike, so only the arm under test can offend.
  Spec.it s "the lint itself catches a random or repeated either-or no card prints" $ do
    ceratops <- S.printingOf s registry "Shifting Ceratops"
    let face = S.combinedFace ceratops
        overAbility f ability = ability {ActivatedAbility.modal = (ActivatedAbility.modal ability) {Modal.modes = fmap (\mode -> mode {Mode.clauses = f (Mode.clauses mode)}) (Modal.modes (ActivatedAbility.modal ability))}}
        everyMember f = face {Face.activatedAbilities = fmap (overAbility (fmap (\clause -> clause {Clause.orElse = fmap f (Clause.orElse clause)}))) (Face.activatedAbilities face)}
        drawing n orElse = orElse {OrElse.selection = CardSelection.AtRandom, OrElse.count = n}
    Spec.assertBool s (not (cardBranchesAreAsymmetric (everyMember (drawing 2)))) "two of the three drawn at random are accepted"
    Spec.assertBool s (cardBranchesAreAsymmetric (everyMember (\orElse -> orElse {OrElse.count = 2}))) "two of the three by choice are rejected"
    Spec.assertBool s (cardBranchesAreAsymmetric (everyMember (drawing 4))) "four of the three drawn are rejected"
    Spec.assertBool s (cardBranchesAreAsymmetric (everyMember (drawing 0))) "none of the three drawn are rejected"
    Spec.assertBool s (cardBranchesAreAsymmetric (everyMember (\orElse -> (drawing 1 orElse) {OrElse.villainous = True}))) "a random villainous choice is rejected"
    Spec.assertBool s (cardBranchesAreAsymmetric (everyMember (\orElse -> (drawing 1 orElse) {OrElse.chooser = PlayerRef.Relative PlayerRelation.AnyPlayer}))) "and a random group naming a chooser is rejected"
    let looped orElse = orElse {OrElse.forEach = Just (OrElseLoop.MkOrElseLoop (SlotName.MkSlotName (Text.pack "creatures")) (SlotName.MkSlotName (Text.pack "creature")))}
    Spec.assertBool s (not (cardBranchesAreAsymmetric (everyMember (\orElse -> (looped orElse) {OrElse.villainous = True})))) "CR 608.2f a villainous choice made per member is accepted"
    Spec.assertBool s (cardBranchesAreAsymmetric (everyMember looped)) "and one that isn't villainous is rejected"
  -- CR 118.6's described cost, whose mana part comes from the object its basis
  -- names: the corpus half.
  Spec.it s "no card states a mana part beside a cost described in terms of another object" $ do
    ps <- S.allPrintings s corpus
    let describes = Foldable.any (Foldable.any (Foldable.any (maybe False (Maybe.isJust . PayGate.basis) . Clause.payGate) . Mode.clauses) . Modal.modes) . faceModals
        offenders = filter (anyFace cardCostBasisStatesMana . Printing.card) ps
    -- Guards against passing vacuously, the either-or sweep's reason: Flash is
    -- the one card in the pool describing its cost at all.
    Spec.assertBool s (Foldable.any (anyFace describes . Printing.card) ps) "the pool has a gate whose cost is described"
    Spec.assertEqWith s "no doubly stated mana part" (fmap (S.nameOf . Printing.card) offenders) []
  -- And the rejecting direction, against Flash misauthored on purpose.
  Spec.it s "the lint itself catches a described cost that also states mana" $ do
    flash <- S.printingOf s registry "Flash"
    let face = S.combinedFace flash
        overGate f = face {Face.spell = (Face.spell face) {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap (\clause -> clause {Clause.payGate = fmap f (Clause.payGate clause)}) (Mode.clauses mode)}) (Modal.modes (Face.spell face))}}
        stated gate = gate {PayGate.cost = CostChoice.MkCostChoice (fmap (\option -> option {Cost.Type.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])}) (CostChoice.unwrap (PayGate.cost gate)))}
        undescribed gate = gate {PayGate.basis = Nothing}
    Spec.assertBool s (not (cardCostBasisStatesMana face)) "Flash, whose gate states no mana of its own, is accepted"
    Spec.assertBool s (cardCostBasisStatesMana (overGate stated)) "a described cost stating a mana part of its own is rejected"
    Spec.assertBool s (not (cardCostBasisStatesMana (overGate (stated . undescribed)))) "and a gate stating mana and describing nothing is what every other card writes"
  -- The joint offer's lint: the corpus half, guarded against passing
  -- vacuously by the pool's joint offers, My Forces Are Innumerable's and Bow
  -- to My Command's.
  Spec.it s "no card writes a joint offer the team cannot split" $ do
    ps <- S.allPrintings s corpus
    let joint = Foldable.any (Foldable.any ((== PayerGrouping.Jointly) . PayGate.grouping) . payGatesOf) . faceModals
    Spec.assertBool s (Foldable.any (anyFace joint . Printing.card) ps) "the pool has a joint offer"
    Spec.assertEqWith s "no unsplittable joint offer" (fmap (S.nameOf . Printing.card) (filter (anyFace cardJointUnsplittable . Printing.card) ps)) []
  -- And the rejecting direction, against My Forces Are Innumerable misauthored
  -- on purpose.
  Spec.it s "the lint itself catches a joint offer the team cannot split" $ do
    forces <- S.printingOf s registry "My Forces Are Innumerable"
    let face = S.combinedFace forces
        overGate f = face {Face.triggeredAbilities = fmap (\ability -> ability {TriggeredAbility.modal = (TriggeredAbility.modal ability) {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap (\clause -> clause {Clause.payGate = fmap f (Clause.payGate clause)}) (Mode.clauses mode)}) (Modal.modes (TriggeredAbility.modal ability))}}) (Face.triggeredAbilities face)}
        options f gate = gate {PayGate.cost = CostChoice.MkCostChoice (f (CostChoice.unwrap (PayGate.cost gate)))}
        withMana :: NonEmpty.NonEmpty (Cost.Type.Cost Keyword.Keyword) -> NonEmpty.NonEmpty (Cost.Type.Cost Keyword.Keyword)
        withMana = fmap (\option -> option {Cost.Type.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])})
    Spec.assertBool s (not (cardJointUnsplittable face)) "My Forces Are Innumerable's sacrifice is accepted"
    bow <- S.printingOf s registry "Bow to My Command"
    Spec.assertBool s (not (cardJointUnsplittable (S.combinedFace bow))) "Bow to My Command's total-power tap is accepted"
    Spec.assertBool s (cardJointUnsplittable (overGate (options withMana))) "a joint cost with mana is rejected"
    Spec.assertBool s (cardJointUnsplittable (overGate (options (\costs -> costs <> costs)))) "a choice of joint costs is rejected"
    Spec.assertBool s (cardJointUnsplittable (overGate (\gate -> gate {PayGate.perEach = Just (Quantity.Type.Literal 2)}))) "a joint cost for each of something is rejected"
    Spec.assertBool s (cardJointUnsplittable (overGate (\gate -> gate {PayGate.payer = PlayerRef.Relative PlayerRelation.AnyPlayer}))) "a joint cost offered to every player is rejected"
    Spec.assertBool s (cardJointUnsplittable (overGate (\gate -> gate {PayGate.payer = PlayerRef.Relative PlayerRelation.Opponent}))) "a joint cost offered to each opponent is rejected"
    let chosen = face {Face.triggeredAbilities = fmap (\ability -> ability {TriggeredAbility.modal = (TriggeredAbility.modal ability) {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap (\clause -> clause {Clause.orElse = Just (OrElse.MkOrElse Set.empty (PlayerRef.Relative PlayerRelation.You) False CardSelection.ByChoice 1 Nothing)}) (Mode.clauses mode)}) (Modal.modes (TriggeredAbility.modal ability))}}) (Face.triggeredAbilities face)}
    Spec.assertBool s (cardJointUnsplittable chosen) "a joint cost beside a CR 608.2d choice is rejected"
    Spec.assertBool s (not (cardJointUnsplittable (overGate (\gate -> (options withMana gate) {PayGate.grouping = PayerGrouping.Severally})))) "and a cost with mana offered severally is what every other card writes"
  -- Unprinted: a CR 118.12 choice of costs only some of which contain {X},
  -- which Parun.Engine.Resolve.Common.gateSubject reads as all containing it
  -- (Rosheen Meanderer's mana). None in MTGJSON (2026-12-09).
  Spec.it s "CR 118.12 no card writes a choice of costs only some of which contain {X}" $ do
    ps <- S.allPrintings s corpus
    Spec.assertEqWith s "no gate mixing {X} and not" (fmap (S.nameOf . Printing.card) (filter (anyFace gateMixesX . Printing.card) ps)) []
  -- And the rejecting direction, against Power Sink misauthored on purpose.
  Spec.it s "the lint itself catches a choice of costs only some of which contain {X}" $ do
    sink <- S.printingOf s registry "Power Sink"
    let face = S.combinedFace sink
        plusOne gate = gate {PayGate.cost = CostChoice.MkCostChoice (CostChoice.unwrap (PayGate.cost gate) <> pure (Cost.Type.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])) []))}
        doctored = face {Face.spell = (Face.spell face) {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap (\clause -> clause {Clause.payGate = fmap plusOne (Clause.payGate clause)}) (Mode.clauses mode)}) (Modal.modes (Face.spell face))}}
    Spec.assertBool s (not (gateMixesX face)) "Power Sink's {X} alone is accepted"
    Spec.assertBool s (gateMixesX doctored) "Power Sink's {X} or {1} is rejected"
  -- Unprinted: a branch naming the option paid outside a CR 608.2f loop's
  -- per-member offer, whose reading in Parun.Engine.Resolve.Effect.payOffers no
  -- card reaches. None in MTGJSON (2026-12-19) beside Winter's Chill's loop.
  Spec.it s "CR 118.12 no card names the option paid outside a loop's per-member offer" $ do
    ps <- S.allPrintings s corpus
    chill <- S.printingOf s registry "Winter's Chill"
    erosion <- S.printingOf s registry "Erosion"
    let face = S.combinedFace erosion
        onlyOne gate = gate {PayGate.branch = PayBranch.IfPaid (Just 0)}
        doctored = face {Face.triggeredAbilities = fmap (\t -> t {TriggeredAbility.modal = (TriggeredAbility.modal t) {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap (\clause -> clause {Clause.payGate = fmap onlyOne (Clause.payGate clause)}) (Mode.clauses mode)}) (Modal.modes (TriggeredAbility.modal t))}}) (Face.triggeredAbilities face)}
    Spec.assertBool s (not (namesPaidOptionOutsideLoop (S.combinedFace chill))) "Winter's Chill's loop is accepted"
    Spec.assertBool s (namesPaidOptionOutsideLoop doctored) "Erosion's gate naming {1} is rejected"
    Spec.assertEqWith s "no option named outside a loop" (fmap (S.nameOf . Printing.card) (filter (anyFace namesPaidOptionOutsideLoop . Printing.card) ps)) []
  -- Unprinted: an ordinal on an alternative to a TRIGGERED keyword's cost
  -- ("the first echo cost you pay each turn"), which
  -- Parun.Engine.PlayerEffect.alternativeTriggerCosts never offers, the
  -- ordinal counting activations. Thick-Skinned Goblin doctored to one proves
  -- the lint is not vacuous.
  Spec.it s "no card writes an ordinal alternative to a triggered keyword's cost" $ do
    ps <- S.allPrintings s corpus
    goblin <- S.printingOf s registry "Thick-Skinned Goblin"
    let triggering = triggeredKeywordsOf ps
        face = S.combinedFace goblin
        ordinal effect = case effect of
          PlayerEffect.AlternativeKeywordCost row -> PlayerEffect.AlternativeKeywordCost row {AlternativeKeywordCost.onlyFirst = Just (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))}
          _ -> effect
        doctored = face {Face.playerAbilities = fmap (\ability -> ability {PlayerStaticAbility.effect = ordinal (PlayerStaticAbility.effect ability)}) (Face.playerAbilities face)}
    Spec.assertBool s (not (ordinalTriggerAlternative triggering face)) "Thick-Skinned Goblin's echo alternative is accepted"
    Spec.assertBool s (ordinalTriggerAlternative triggering doctored) "the same with an ordinal is rejected"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) (filter (anyFace (ordinalTriggerAlternative triggering) . Printing.card) ps)) []
  -- A land, Attraction or Contraption face writing {0} for CR 202.1b's absent
  -- mana cost: no printed one costs {0} (MTGJSON, 2026-12-23), and
  -- Filter.HasManaCost would match it.
  Spec.it s "CR 202.1b no land, Attraction or Contraption face writes the mana cost {0}" $ do
    ps <- S.allPrintings s corpus
    Spec.assertEqWith s "none costing {0}" (fmap (S.nameOf . Printing.card) (filter (anyFace costlessCostsZero . Printing.card) ps)) []
  -- And the rejecting direction, against one card of each misauthored on purpose.
  Spec.it s "the lint itself catches a land, Attraction or Contraption face costing {0}" $ do
    cave <- S.printingOf s registry "Forgotten Cave"
    ornithopter <- S.printingOf s registry "Ornithopter"
    let face = S.combinedFace cave
    Spec.assertBool s (not (costlessCostsZero face)) "Forgotten Cave, with no mana cost, is accepted"
    Spec.assertBool s (not (costlessCostsZero (S.combinedFace ornithopter))) "Ornithopter's {0}, not a land's, is accepted"
    Spec.assertBool s (costlessCostsZero face {Face.manaCost = Just (ManaCost.MkManaCost [])}) "Forgotten Cave costing {0} is rejected"
    Foldable.for_ ["Bumper Cars", "Arms Depot"] $ \name -> do
      card <- fmap S.combinedFace (S.printingOf s registry name)
      Spec.assertBool s (not (costlessCostsZero card)) (name <> ", with no mana cost, is accepted")
      Spec.assertBool s (costlessCostsZero card {Face.manaCost = Just (ManaCost.MkManaCost [])}) (name <> " costing {0} is rejected")
  -- Zenith Flare once carried SpendOnlyOnX on a spell with no {X} (#12369).
  Spec.it s "CR 107.3 no face spends only on X without an {X} in its cost" $ do
    ps <- S.allPrintings s corpus
    Spec.assertBool s (not (Foldable.all (Foldable.all (Foldable.null . Face.castingRestrictions) . overFaces pure . Printing.card) ps)) "the pool has a face with a casting restriction"
    Spec.assertEqWith s "no X-less spend-only-on-X" (fmap (S.nameOf . Printing.card) (filter (anyFace spendOnlyOnXWithoutX . Printing.card) ps)) []
  Spec.it s "the lint itself catches spend-only-on-X without an {X}" $ do
    flare <- S.printingOf s registry "Zenith Flare"
    drain <- S.printingOf s registry "Drain Life"
    let restriction = CastingRestriction.SpendOnlyOnX (XConfinement.EachAs (ManaSymbol.OfType (ManaType.Colored Color.Black)))
        doctored = (S.combinedFace flare) {Face.castingRestrictions = [restriction]}
    Spec.assertBool s (not (spendOnlyOnXWithoutX (S.combinedFace flare))) "Zenith Flare is accepted"
    Spec.assertBool s (spendOnlyOnXWithoutX doctored) "Zenith Flare doctored with the restriction is rejected"
    Spec.assertBool s (not (spendOnlyOnXWithoutX (S.combinedFace drain))) "Drain Life's restriction beside its {X} is accepted"
    golem <- S.printingOf s registry "Emblazoned Golem"
    Spec.assertBool s (not (spendOnlyOnXWithoutX (S.combinedFace golem))) "Emblazoned Golem's restriction beside its kicker {X} is accepted"
    rats <- fmap S.combinedFace (S.printingOf s registry "Crypt Rats")
    let costing ability = ability {ActivatedAbility.cost = (ActivatedAbility.cost ability) {Cost.Type.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])}}
    Spec.assertBool s (not (spendOnlyOnXWithoutX rats)) "Crypt Rats' restriction beside its {X} is accepted"
    Spec.assertBool s (spendOnlyOnXWithoutX rats {Face.activatedAbilities = fmap costing (Face.activatedAbilities rats)}) "Crypt Rats' ability doctored to cost {1} is rejected"
  -- Unprinted: a cost holding a confined X's mana (ManaSymbol.ConfinedX),
  -- which only Parun.Engine.Cost.splitX lays on a total cost, or any number of a
  -- symbol (ManaSymbol.Endless), which only a payability question asks.
  Spec.it s "no card writes a confined X symbol, or an endless one" $ do
    let writes surveyed = Foldable.any (\tag -> surveyedAtoms (Text.pack tag) surveyed > 0) ["ConfinedX", "Endless"]
    Spec.assertEqWith s "no card writes a confined X symbol, or an endless one" (fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any writes . snd) pool)) []
    drain <- S.printingOf s registry "Drain Life"
    let face = S.combinedFace drain
        doctored symbol = face {Face.manaCost = Just (ManaCost.MkManaCost [symbol])}
    Spec.assertBool s (not (writes (survey face))) "the real Drain Life is accepted"
    Spec.assertBool s (writes (survey (doctored (ManaSymbol.ConfinedX (Set.singleton (ManaType.Colored Color.Black)))))) "its cost doctored to a confined X symbol is rejected"
    Spec.assertBool s (writes (survey (doctored (ManaSymbol.Endless ManaSymbol.Variable)))) "and to an endless one"
  -- Unprinted: a life gain's doubler naming an entrant, which
  -- PlayerEffect.moveTriggerings never reads (CR 119.9): the corpus half.
  -- Unprinted: an enters trigger's target filter reading CR 107.3m's X through
  -- Operand.AmountInSlot (entersTargetFilterReadsX); Thieving Skydiver doctored
  -- to that spelling proves the lint is not vacuous.
  Spec.it s "CR 107.3m no card reads an enters trigger's X in its target filter" $ do
    ps <- S.allPrintings s corpus
    skydiver <- S.printingOf s registry "Thieving Skydiver"
    let face = S.combinedFace skydiver
        atMostX = Filter.Type.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.AmountInSlot Binding.variableX))
        respell slot = slot {TargetSlot.amount = Nothing, TargetSlot.filter = Just (Filter.Type.And [Filter.Type.HasCardType CardType.Artifact, atMostX])}
        respellMode mode = mode {Mode.targetSlots = fmap respell (Mode.targetSlots mode)}
        respellAbility ability = ability {TriggeredAbility.modal = (TriggeredAbility.modal ability) {Modal.modes = fmap respellMode (Modal.modes (TriggeredAbility.modal ability))}}
        doctored = face {Face.triggeredAbilities = fmap respellAbility (Face.triggeredAbilities face)}
    Spec.assertBool s (not (entersTargetFilterReadsX face)) "Thieving Skydiver's EnclosingAmount is accepted"
    Spec.assertBool s (entersTargetFilterReadsX doctored) "its AmountInSlot X is rejected"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) (filter (anyFace entersTargetFilterReadsX . Printing.card) ps)) []
  Spec.it s "CR 119.9 / 121.1 no card names an entrant for a life gain or a draw" $ do
    Spec.assertEqWith s "no entrant under GainingLife or Drawing" (fmap (S.nameOf . Printing.card . fst) (filter (anySurveyedOrMinted cardPlayerMoveNamesEntrant . snd) pool)) []
  -- And the rejecting direction, against Teysa Karlov misauthored on purpose.
  Spec.it s "the lint itself catches an entrant under GainingLife or Drawing" $ do
    teysa <- S.printingOf s registry "Teysa Karlov"
    crusher <- S.printingOf s registry "Dr. Beverly Crusher"
    let face = S.combinedFace teysa
        doctoredTo move =
          let moved effect = case effect of
                PlayerEffect.EntriesTrigger e -> PlayerEffect.EntriesTrigger e {EntriesTrigger.move = move}
                other -> other
           in face {Face.playerAbilities = fmap (\ability -> ability {PlayerStaticAbility.effect = moved (PlayerStaticAbility.effect ability)}) (Face.playerAbilities face)}
    Spec.assertBool s (not (cardPlayerMoveNamesEntrant (S.combinedFace crusher))) "Dr. Beverly Crusher, naming no entrant, is accepted"
    Spec.assertBool s (not (cardPlayerMoveNamesEntrant face)) "Teysa Karlov's creature dying is accepted"
    Spec.assertBool s (cardPlayerMoveNamesEntrant (doctoredTo TriggeringMove.GainingLife)) "her creature entrant under GainingLife is rejected"
    Spec.assertBool s (cardPlayerMoveNamesEntrant (doctoredTo TriggeringMove.Drawing)) "her creature entrant under Drawing is rejected"
  -- Unprinted: an attack, a leaving, a cast, a draw, a turning face up or
  -- damage that doesn't cause abilities to trigger: the corpus half.
  Spec.it s "CR 508.3 / 603.6c / 601.2i / 121.1 / 708.8 / 120.3 no card keeps an attack, a leaving, a cast, a draw, a turning face up or damage from causing abilities to trigger" $ do
    Spec.assertEqWith s "no NoTrigger under Attacking, Leaving, CastingOrCopying, Drawing, TurningFaceUp, DealingCombatDamageToPlayer or BeingDealtDamage" (fmap (S.nameOf . Printing.card . fst) (filter (anySurveyedOrMinted cardSilencesUnreadMove . snd) pool)) []
  -- And the rejecting direction, against Hushbringer misauthored on purpose.
  Spec.it s "the lint itself catches an attack, a leaving, a cast, a draw, a turning face up or damage that doesn't cause abilities to trigger" $ do
    hushbringer <- S.printingOf s registry "Hushbringer"
    isshin <- S.printingOf s registry "Isshin, Two Heavens as One"
    gandalf <- S.printingOf s registry "Gandalf the White"
    let face = S.combinedFace hushbringer
        doctoredTo move =
          let moved effect = case effect of
                PlayerEffect.EntriesTrigger e -> PlayerEffect.EntriesTrigger e {EntriesTrigger.move = move}
                other -> other
           in face {Face.playerAbilities = fmap (\ability -> ability {PlayerStaticAbility.effect = moved (PlayerStaticAbility.effect ability)}) (Face.playerAbilities face)}
    Spec.assertBool s (not (cardSilencesUnreadMove (S.combinedFace isshin))) "Isshin, Two Heavens as One's additional attack trigger is accepted"
    Spec.assertBool s (not (cardSilencesUnreadMove (S.combinedFace gandalf))) "Gandalf the White's additional leaving trigger is accepted"
    Spec.assertBool s (not (cardSilencesUnreadMove face)) "Hushbringer's creatures entering or dying are accepted"
    Spec.assertBool s (cardSilencesUnreadMove (doctoredTo TriggeringMove.Attacking)) "its creatures attacking without triggering are rejected"
    Spec.assertBool s (cardSilencesUnreadMove (doctoredTo TriggeringMove.Leaving)) "its creatures leaving without triggering are rejected"
    Spec.assertBool s (cardSilencesUnreadMove (doctoredTo TriggeringMove.CastingOrCopying)) "its spells cast without triggering are rejected"
    Spec.assertBool s (cardSilencesUnreadMove (doctoredTo TriggeringMove.Drawing)) "its draws without triggering are rejected"
    Spec.assertBool s (cardSilencesUnreadMove (doctoredTo TriggeringMove.TurningFaceUp)) "its creatures turned face up without triggering are rejected"
    Spec.assertBool s (cardSilencesUnreadMove (doctoredTo TriggeringMove.DealingCombatDamageToPlayer)) "its creatures dealing combat damage without triggering are rejected"
    Spec.assertBool s (cardSilencesUnreadMove (doctoredTo TriggeringMove.BeingDealtDamage)) "its creatures dealt damage without triggering are rejected"
  Spec.it s "CR 309.2c / 109.2 no bearer filter reaches a dungeon card or a spell unless it names one" $ do
    Spec.assertEqWith s "no bearers reaching a dungeon or a spell" (fmap (S.nameOf . Printing.card . fst) (filter (anySurveyedOrMinted cardBearersOverreach . snd) pool)) []
  -- And the rejecting direction, against Fractured Realm misauthored on purpose.
  Spec.it s "the lint itself catches a bearer filter reaching a dungeon card or a spell" $ do
    room <- S.printingOf s registry "Mirror Room"
    hama <- S.printingOf s registry "Hama Pashar, Ruin Seeker"
    echoes <- S.printingOf s registry "Echoes of Eternity"
    let face = S.combinedFace room
        widened bearers effect = case effect of
          PlayerEffect.BearersTrigger rule -> PlayerEffect.BearersTrigger rule {BearersTrigger.bearers = bearers}
          other -> other
        doctored bearers = face {Face.playerAbilities = fmap (\ability -> ability {PlayerStaticAbility.effect = widened bearers (PlayerStaticAbility.effect ability)}) (Face.playerAbilities face)}
    Spec.assertBool s (not (cardBearersOverreach (S.combinedFace hama))) "Hama Pashar, Ruin Seeker's dungeons are accepted"
    Spec.assertBool s (not (cardBearersOverreach face)) "Fractured Realm's permanents are accepted"
    Spec.assertBool s (not (cardBearersOverreach (S.combinedFace echoes))) "Echoes of Eternity's spells and permanents are accepted"
    Spec.assertBool s (cardBearersOverreach (doctored (Filter.Type.And []))) "its bearers widened to every object are rejected"
    Spec.assertBool s (cardBearersOverreach (doctored (Filter.Type.HasSubtype Subtype.Wizard))) "its bearers widened to every Wizard are rejected"
    Spec.assertBool s (cardBearersOverreach (doctored (Filter.Type.IsInZone Zone.Command))) "its bearers moved to the command zone are rejected"
  -- Unprinted: a counter bar on a permanent: the corpus half.
  Spec.it s "barsAdditional only on a player pattern" $ do
    Spec.assertEqWith s "no bar reaching a permanent" (fmap (S.nameOf . Printing.card . fst) (filter (anySurveyedOrMinted cardBarsPermanentCounters . snd) pool)) []
  -- And the rejecting direction, against Melira, the Living Cure misauthored on purpose.
  Spec.it s "the lint itself catches a bar on a pattern reaching a permanent" $ do
    melira <- S.printingOf s registry "Melira, the Living Cure"
    let face = S.combinedFace melira
        widened effect = case effect of
          ReplacementEffect.CounterR r -> ReplacementEffect.CounterR r {CounterR.matching = (CounterR.matching r) {CounterPattern.onWhat = Filter.Type.And []}}
          other -> other
        doctored = face {Face.replacementEffects = fmap (\row -> row {PrintedReplacement.effect = widened (PrintedReplacement.effect row)}) (Face.replacementEffects face)}
    Spec.assertBool s (not (cardBarsPermanentCounters face)) "Melira, the Living Cure's player-only pattern is accepted"
    Spec.assertBool s (cardBarsPermanentCounters doctored) "the same bar on every permanent is rejected"
  -- Unprinted: a cast limit reading a quality an announcement could move,
  -- which prohibitsCasting judges without a CR 601.3a lookahead: the corpus half.
  Spec.it s "no card's cast limit reads a quality its announcement could move" $ do
    Spec.assertEqWith s "no movable cast limit" (fmap (S.nameOf . Printing.card . fst) (filter (anySurveyedOrMinted cardCastLimitMovable . snd) pool)) []
  -- And the rejecting direction, against Phyrexian Censor misauthored on purpose.
  Spec.it s "the lint itself catches a cast limit reading mana value" $ do
    censor <- S.printingOf s registry "Phyrexian Censor"
    let face = S.combinedFace censor
        costly effect = case effect of
          PlayerEffect.CantCastMoreThan _ n counted -> PlayerEffect.CantCastMoreThan (Filter.Type.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtLeast (Operand.Literal 4))) n counted
          other -> other
        doctored = face {Face.playerAbilities = fmap (\ability -> ability {PlayerStaticAbility.effect = costly (PlayerStaticAbility.effect ability)}) (Face.playerAbilities face)}
    Spec.assertBool s (not (cardCastLimitMovable face)) "Phyrexian Censor's non-Phyrexian spells are accepted"
    Spec.assertBool s (cardCastLimitMovable doctored) "a limit on spells with mana value 4 or greater is rejected"
  -- Unprinted: a split card whose halves both print an optional cost or a
  -- choice of costs: the corpus half.
  Spec.it s "CR 702.102b no split card prints an optional cost or a cost choice on both halves" $ do
    Spec.assertEqWith s "no optional cost or cost choice on both halves" (fmap (S.nameOf . Printing.card) (filter (cardSplitsIndexedCosts . Printing.card) (fmap fst pool))) []
  -- And the rejecting direction, against Alive // Well misauthored on purpose
  -- with Taste of Paradise's {1}{G}.
  Spec.it s "the lint itself catches an optional cost or a cost choice on both halves of a split card" $ do
    card <- S.cardOf s registry "Alive"
    taste <- S.printingOf s registry "Taste of Paradise"
    let optional = CastingCosts.optionalCosts (Face.castingCosts (S.combinedFace taste))
        costing face = face {Face.castingCosts = (Face.castingCosts face) {CastingCosts.optionalCosts = optional}}
        oneHalf = card {Card.Type.faces = NonEmpty.zipWith ($) (costing :| [id]) (Card.Type.faces card)}
        bothHalves = card {Card.Type.faces = fmap costing (Card.Type.faces card)}
    Spec.assertBool s (not (cardSplitsIndexedCosts card)) "Alive // Well, printing none, is accepted"
    Spec.assertBool s (not (cardSplitsIndexedCosts oneHalf)) "the {1}{G} on Alive alone is accepted"
    Spec.assertBool s (cardSplitsIndexedCosts bothHalves) "the {1}{G} on both halves is rejected"
    -- And a choice of additional costs, Lethal Throwdown's.
    throwdown <- S.printingOf s registry "Lethal Throwdown"
    let choosing face = face {Face.castingCosts = (Face.castingCosts face) {CastingCosts.additionalCostChoices = CastingCosts.additionalCostChoices (Face.castingCosts (S.combinedFace throwdown))}}
    Spec.assertBool s (not (cardSplitsIndexedCosts card {Card.Type.faces = NonEmpty.zipWith ($) (choosing :| [id]) (Card.Type.faces card)})) "the choice on Alive alone is accepted"
    Spec.assertBool s (cardSplitsIndexedCosts card {Card.Type.faces = fmap choosing (Card.Type.faces card)}) "the choice on both halves is rejected"
  -- CR 701.13a: the engine takes an effect's controller for who exiles.
  Spec.it s "no card forbids an exile another player's spell or ability causes, or any destruction or designation" $ do
    Spec.assertEqWith s "no exile forbidden of another's cause" (fmap (S.nameOf . Printing.card . fst) (filter (anySurveyedOrMinted cardForbidsUnreadCausing . snd) pool)) []
    master <- S.printingOf s registry "The Master, Multiplied"
    let face = S.combinedFace master
        doctoredBy change =
          let changed effect = case effect of
                PlayerEffect.Cant (ForbiddenAct.CausedTo causing) -> PlayerEffect.Cant (ForbiddenAct.CausedTo (change causing))
                other -> other
           in face {Face.playerAbilities = fmap (\ability -> ability {PlayerStaticAbility.effect = changed (PlayerStaticAbility.effect ability)}) (Face.playerAbilities face)}
    Spec.assertBool s (not (cardForbidsUnreadCausing face)) "The Master, Multiplied's own abilities are accepted"
    Spec.assertBool s (cardForbidsUnreadCausing (doctoredBy (\causing -> causing {ForbiddenCausing.cause = PlayerScope.Related PlayerRelation.Opponent}))) "the same row over an opponent's abilities is rejected"
    Spec.assertBool s (cardForbidsUnreadCausing (doctoredBy (\causing -> causing {ForbiddenCausing.act = CausedAct.Destroy}))) "the same row over a destruction is rejected"
    Spec.assertBool s (cardForbidsUnreadCausing (doctoredBy (\causing -> causing {ForbiddenCausing.act = CausedAct.Designate Designation.Suspected}))) "the same row over a designation is rejected"
    sigarda <- S.printingOf s registry "Sigarda, Host of Herons"
    Spec.assertBool s (not (cardForbidsUnreadCausing (S.combinedFace sigarda))) "Sigarda's sacrifice is accepted"
  -- Unprinted: a cast limit counted from now outside a resolution's "this
  -- turn", or baked by card data: the corpus half.
  Spec.it s "no card counts a cast limit from now outside a resolution" $ do
    Spec.assertEqWith s "no cast limit counted out of turn" (fmap (S.nameOf . Printing.card . fst) (filter (anySurveyedOrMinted cardCastLimitCountedOutOfTurn . snd) pool)) []
  -- And the rejecting direction, against Rule of Law and Irencrag Feat
  -- misauthored on purpose.
  Spec.it s "the lint itself catches a cast limit counted from now out of turn, or baked" $ do
    rule <- S.printingOf s registry "Rule of Law"
    feat <- S.printingOf s registry "Irencrag Feat"
    let face = S.combinedFace rule
        fromNow effect = case effect of
          PlayerEffect.CantCastMoreThan f n _ -> PlayerEffect.CantCastMoreThan f n CastsCounted.FromNow
          other -> other
        doctored = face {Face.playerAbilities = fmap (\ability -> ability {PlayerStaticAbility.effect = fromNow (PlayerStaticAbility.effect ability)}) (Face.playerAbilities face)}
    Spec.assertBool s (not (cardCastLimitCountedOutOfTurn face)) "Rule of Law's each turn is accepted"
    Spec.assertBool s (not (cardCastLimitCountedOutOfTurn (S.combinedFace feat))) "Irencrag Feat's one more this turn is accepted"
    Spec.assertBool s (cardCastLimitCountedOutOfTurn doctored) "a printed limit counted from now is rejected"
    let featFace = S.combinedFace feat
        reshaped duration counted effect = case effect of
          Effect.AffectPlayers affect | PlayerEffect.CantCastMoreThan f n _ <- AffectPlayers.effect affect -> Effect.AffectPlayers affect {AffectPlayers.duration = duration, AffectPlayers.effect = PlayerEffect.CantCastMoreThan f n counted}
          other -> other
        doctorFeat duration counted = featFace {Face.spell = (Face.spell featFace) {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap (\clause -> clause {Clause.effects = fmap (reshaped duration counted) (Clause.effects clause)}) (Mode.clauses mode)}) (Modal.modes (Face.spell featFace))}}
    Spec.assertBool s (cardCastLimitCountedOutOfTurn (doctorFeat Duration.UntilEndOfTurn (CastsCounted.Since EventGroup.first))) "a limit card data bakes itself is rejected"
    Spec.assertBool s (cardCastLimitCountedOutOfTurn (doctorFeat Duration.Indefinite CastsCounted.FromNow)) "a limit counted from now past this turn is rejected"
  -- Unprinted: one ability named beside another clause of CR 606.3, and the
  -- rejecting direction against Comet, Stellar Pup misauthored on purpose.
  Spec.it s "CR 606.3 no card grants one ability another clause of CR 606.3" $ do
    Spec.assertEqWith s "no ability named beside another clause" (fmap (S.nameOf . Printing.card . fst) (filter (anySurveyedOrMinted cardNamesAbilityBesideOtherClause . snd) pool)) []
    comet <- S.printingOf s registry "Comet, Stellar Pup"
    let face = S.combinedFace comet
        reworded clause effect = case effect of
          Effect.AffectPlayers affect | PlayerEffect.LoyaltyGrant grant <- AffectPlayers.effect affect -> Effect.AffectPlayers affect {AffectPlayers.effect = PlayerEffect.LoyaltyGrant grant {LoyaltyGrant.relaxes = clause}}
          other -> other
        rewordedModal clause modal = modal {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap (\c -> c {Clause.effects = fmap (reworded clause) (Clause.effects c)}) (Mode.clauses mode)}) (Modal.modes modal)}
        doctored clause = face {Face.activatedAbilities = fmap (\ability -> ability {ActivatedAbility.modal = rewordedModal clause (ActivatedAbility.modal ability)}) (Face.activatedAbilities face)}
    Spec.assertBool s (not (cardNamesAbilityBesideOtherClause face)) "Comet's one more activation is accepted"
    Spec.assertBool s (cardNamesAbilityBesideOtherClause (doctored (LoyaltyClause.TimesEachTurn 2))) "a raised count of one ability is rejected"
    Spec.assertBool s (cardNamesAbilityBesideOtherClause (doctored LoyaltyClause.Window)) "a window for one ability is rejected"
  -- Unprinted: a combat declaration handed to the defending player
  -- (Parun.Engine.Combat.rowChooser).
  Spec.it s "CR 509.1a no card hands a combat declaration to the defending player" $ do
    Spec.assertEqWith s "no declaration handed to the defending player" (fmap (S.nameOf . Printing.card . fst) (filter (anySurveyedOrMinted cardHandsDeclarationToDefender . snd) pool)) []
  -- And the rejecting direction, against Invasion Plans misauthored on purpose.
  Spec.it s "the lint itself catches a declaration handed to the defending player" $ do
    plans <- S.printingOf s registry "Invasion Plans"
    let face = S.combinedFace plans
        toDefender effect = case effect of
          PlayerEffect.YouChoose _ declaration -> PlayerEffect.YouChoose (Just PlayerRole.Defending) declaration
          other -> other
        doctored = face {Face.playerAbilities = fmap (\ability -> ability {PlayerStaticAbility.effect = toDefender (PlayerStaticAbility.effect ability)}) (Face.playerAbilities face)}
    Spec.assertBool s (not (cardHandsDeclarationToDefender face)) "Invasion Plans' attacking player is accepted"
    Spec.assertBool s (cardHandsDeclarationToDefender doctored) "a declaration handed to the defending player is rejected"
  -- Unprinted: a second CR 602.2 grant to tap another player's permanents for
  -- mana whose CR 106.6 restriction differs (Parun.Engine.Mana's routeAccess):
  -- the corpus half.
  Spec.it s "CR 106.6 no card writes a second tap-for-mana restriction" $ do
    let faces = Foldable.concatMap (\c -> surveyedFace c : surveyedMinted c) (Foldable.concatMap snd pool)
    Spec.assertBool s (not (Foldable.all (Foldable.all (Foldable.null . surveyedMinted) . snd) pool)) "the pool mints faces"
    Spec.assertBool s (not (Foldable.all (Foldable.null . cardTapForManaRestrictions) faces)) "the pool has a tap-for-mana grant"
    Spec.assertBool s (not (tapForManaRestrictionsDiffer faces)) "the pool's grants carry one restriction"
  -- And the rejecting direction, against Piracy misauthored on purpose.
  Spec.it s "the lint itself catches a second tap-for-mana restriction" $ do
    piracy <- S.printingOf s registry "Piracy"
    let face = S.combinedFace piracy
        restricted r effect = case effect of
          Effect.AffectPlayers affect | PlayerEffect.MayTapForMana grant <- AffectPlayers.effect affect -> Effect.AffectPlayers affect {AffectPlayers.effect = PlayerEffect.MayTapForMana grant {TapForMana.restriction = Just r}}
          other -> other
        doctor r = face {Face.spell = (Face.spell face) {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap (\clause -> clause {Clause.effects = fmap (restricted r) (Clause.effects clause)}) (Mode.clauses mode)}) (Modal.modes (Face.spell face))}}
    Spec.assertBool s (not (tapForManaRestrictionsDiffer [face, face])) "Piracy is accepted twice over"
    Spec.assertBool s (tapForManaRestrictionsDiffer [face, doctor (ManaRestriction.onlyCasts (Filter.Type.HasCardType CardType.Artifact))]) "Piracy beside a grant whose mana only casts artifact spells is rejected"
  -- Parun.Engine.Cost.tapForManaWith adds a clause's shares as one, so an
  -- addition whose colour is chosen is its clause's only one: the corpus half.
  Spec.it s "CR 608.2c an addition choosing its source's colour is its clause's only addition" $ do
    ps <- S.allPrintings s corpus
    let chooses = Foldable.any (Foldable.any (Foldable.any (Foldable.any ManaAddition.choosesColor . clauseAdditions) . Mode.clauses) . Modal.modes) . faceModals
    Spec.assertBool s (Foldable.any (anyFace chooses . Printing.card) ps) "the pool has an addition choosing its source's colour"
    Spec.assertEqWith s "no such addition shares its clause" (fmap (S.nameOf . Printing.card) (filter (anyFace cardChoosingAdditionShares . Printing.card) ps)) []
  -- And the rejecting direction, against Foraging Wickermaw misauthored on purpose.
  Spec.it s "the lint itself catches a choosing addition beside another" $ do
    maw <- S.printingOf s registry "Foraging Wickermaw"
    let face = S.combinedFace maw
        doubled clause = clause {Clause.effects = Clause.effects clause <> Seq.filter (Maybe.isJust . ManaAbility.manaProduced) (Clause.effects clause)}
        overClauses f ability = ability {ActivatedAbility.modal = (ActivatedAbility.modal ability) {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap f (Mode.clauses mode)}) (Modal.modes (ActivatedAbility.modal ability))}}
    Spec.assertBool s (not (cardChoosingAdditionShares face)) "Foraging Wickermaw, whose clause adds once, is accepted"
    Spec.assertBool s (cardChoosingAdditionShares face {Face.activatedAbilities = fmap (overClauses doubled) (Face.activatedAbilities face)}) "the same clause adding twice is rejected"
  -- The filing convention, now that no lookup enforces it (#649): a file's stem
  -- must be the slug Registry.filedAs derives from the card inside it.
  --
  -- A stray file, a file whose card was renamed, and a file that no test
  -- happens to name all fail here. A hand-kept list is exactly what forgets
  -- the file nobody loads.
  Spec.it s "every file in data/cards is filed under its card's joined face names" $ do
    Spec.assertBool s (not (Foldable.null corpus)) "the corpus is not empty"
    let offends (path, result) = case result of
          Left reason -> Just (path <> ": " <> Text.unpack reason)
          Right card ->
            let belongs = Registry.filedAs card
             in if Registry.stemOf path == belongs
                  then Nothing
                  else Just (path <> ": belongs at " <> Text.unpack (Slug.unwrap belongs) <> ".json")
    Spec.assertEqWith s "every file is filed under its own name" (Maybe.mapMaybe offends corpus) []
  -- CR 702.102: every card that prints fuse can actually BE fused.
  --
  -- Parun.Engine.Card.fusedFace answers Nothing for a fuse card whose halves name
  -- a target slot alike, which would be a card quietly offering two halves where
  -- the printing offers three casts. Slot names are card DATA and never printed,
  -- so that is always the card file's to fix.
  --
  -- Unprinted: a fuse card whose modal half prints entwine or mode costs, or
  -- lets a targeted mode be chosen twice. fusedFace answers Nothing for it too,
  -- so this check keeps it out of the pool; the case below proves the refusals.
  Spec.it s "CR 702.102 every card with fuse has a fused face" $ do
    Spec.assertBool s (not (Foldable.null corpus)) "the corpus is not empty"
    let offends (path, result) = case result of
          Left reason -> Just (path <> ": " <> Text.unpack reason)
          Right card ->
            if Set.member Keyword.Fuse (Face.keywordSet (Card.combined card)) && Maybe.isNothing (Card.fusedFace card)
              then Just (path <> ": prints fuse and cannot be fused")
              else Nothing
    Spec.assertEqWith s "every card with fuse fuses" (Maybe.mapMaybe offends corpus) []
  Spec.it s "CR 702.102 a modal fuse half with entwine, a mode cost or a repeated targeted mode cannot be fused" $ do
    fork <- S.printingOf s registry "Synthetic Fork Choice"
    let card = Printing.card fork
        free = Cost.Type.MkCost Nothing []
        doctored change = card {Card.Type.faces = fmap change (Card.Type.faces card)}
        modal face = Modal.modeCount (Face.spell face) > 1
        entwined face = face {Face.keywords = Map.insert (Keyword.Entwine free) 1 (Face.keywords face)}
        priced face = if modal face then face {Face.modeCosts = Map.singleton (ModeIndex.MkModeIndex 0) free} else face
        repeated face = if modal face then face {Face.spell = (Face.spell face) {Modal.selection = ModeSelection.ChooseExactlyWithRepeats (Quantity.Type.Literal 2)}} else face
        fuses = Maybe.isJust . Card.fusedFace
    Spec.assertEqWith s "as printed, entwined, priced, repeated" (fmap fuses [card, doctored entwined, doctored priced, doctored repeated]) [True, False, False, False]
  -- CR 407.3: a card is ante-only exactly when it prints the ante reminder.
  -- The engine reads the flag and never the text; this pins the two together.
  Spec.it s "CR 407.3 a card is ante-only exactly when it prints the ante reminder" $ do
    Spec.assertBool s (not (Foldable.null corpus)) "the corpus is not empty"
    let reminder = Text.pack "playing for ante"
        offends (path, result) = case result of
          Left reason -> Just (path <> ": " <> Text.unpack reason)
          Right card ->
            let faces = Foldable.toList (Card.Type.faces card)
                prints = Foldable.any (maybe False (Text.isInfixOf reminder) . Face.oracleText) faces
                flagged = Foldable.any Face.anteOnly faces
             in if prints == flagged then Nothing else Just (path <> ": prints the ante reminder " <> show prints <> " but anteOnly is " <> show flagged)
    Spec.assertEqWith s "every ante card is flagged, and only those" (Maybe.mapMaybe offends corpus) []
  -- CR 207.5: a card circles two colours exactly when it prints the
  -- instruction; Parun.Legality reads the flag and never the text.
  Spec.it s "CR 207.5 a card circles two colours exactly when it prints the instruction" $ do
    Spec.assertBool s (not (Foldable.null corpus)) "the corpus is not empty"
    let line = Text.pack "circle two of the colors"
        offends (path, result) = case result of
          Left reason -> Just (path <> ": " <> Text.unpack reason)
          Right card ->
            let faces = Foldable.toList (Card.Type.faces card)
                prints = Foldable.any (maybe False (Text.isInfixOf line) . Face.oracleText) faces
                flagged = Foldable.any Face.circlesTwo faces
             in if prints == flagged then Nothing else Just (path <> ": prints the instruction " <> show prints <> " but circlesTwo is " <> show flagged)
    Spec.assertEqWith s "every card printing the instruction is flagged, and only those" (Maybe.mapMaybe offends corpus) []
  -- CR 100.2a: a card carries a deck limit exactly when it prints "A deck can
  -- have"; Parun.Legality reads the field and never the text.
  Spec.it s "CR 100.2a a card carries a deck limit exactly when it prints one" $ do
    Spec.assertBool s (not (Foldable.null corpus)) "the corpus is not empty"
    let line = Text.pack "A deck can have"
        offends (path, result) = case result of
          Left reason -> Just (path <> ": " <> Text.unpack reason)
          Right card ->
            let faces = Foldable.toList (Card.Type.faces card)
                prints = Foldable.any (maybe False (Text.isInfixOf line) . Face.oracleText) faces
                carries = Foldable.any (Maybe.isJust . Face.deckLimit) faces
             in if prints == carries then Nothing else Just (path <> ": prints a deck limit " <> show prints <> " but carries one " <> show carries)
    Spec.assertEqWith s "every card printing a deck limit carries one, and only those" (Maybe.mapMaybe offends corpus) []
  -- CR 701.16a: an ability flags Create.investigate exactly when its Oracle
  -- text investigates, so a card written as a bare Clue Create is caught.
  -- Thraben Inspector unflagged, Air Nomad Legacy flagged, a flagged non-Clue,
  -- Thraben Inspector's ability doubled with one copy unflagged or its second
  -- line a bare Clue, and Blink with only chapter I flagged prove the lint is
  -- not vacuous.
  Spec.it s "CR 701.16a each ability flags Create.investigate exactly when it investigates" $ do
    ps <- S.allPrintings s corpus
    inspector <- S.printingOf s registry "Thraben Inspector"
    legacy <- S.printingOf s registry "Air Nomad Legacy"
    blink <- S.printingOf s registry "Blink"
    let reshape f effect = case effect of
          Effect.Create c -> Effect.Create (f c)
          other -> other
        reflag f ability = ability {TriggeredAbility.modal = (TriggeredAbility.modal ability) {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap (\clause -> clause {Clause.effects = fmap (reshape f) (Clause.effects clause)}) (Mode.clauses mode)}) (Modal.modes (TriggeredAbility.modal ability))}}
        doctor f face = face {Face.triggeredAbilities = fmap (reflag f) (Face.triggeredAbilities face)}
        flag b c = c {Create.investigate = b}
        unClue c = c {Create.card = (Create.card c) {Card.Type.faces = fmap (\f -> f {Face.typeLine = (Face.typeLine f) {TypeLine.subtypes = []}}) (Card.Type.faces (Create.card c))}}
    Spec.assertBool s (not (investigateMisflagged (S.combinedFace inspector))) "Thraben Inspector's investigate is accepted"
    Spec.assertBool s (not (investigateMisflagged (S.combinedFace legacy))) "Air Nomad Legacy's bare Clue is accepted"
    Spec.assertBool s (investigateMisflagged (doctor (flag False) (S.combinedFace inspector))) "an unflagged investigate is rejected"
    Spec.assertBool s (investigateMisflagged (doctor (flag True) (S.combinedFace legacy))) "a flagged bare Clue is rejected"
    Spec.assertBool s (investigateMisflagged (doctor unClue (S.combinedFace inspector))) "a flagged non-Clue is rejected"
    let doubled second text face = face {Face.triggeredAbilities = Face.triggeredAbilities face <> Face.triggeredAbilities (second face), Face.oracleText = fmap (<> Text.pack ("\n" <> text)) (Face.oracleText face)}
        inspectorText = maybe "" Text.unpack (Face.oracleText (S.combinedFace inspector))
    Spec.assertBool s (not (investigateMisflagged (doubled id inspectorText (S.combinedFace inspector)))) "two flagged investigates are accepted"
    Spec.assertBool s (investigateMisflagged (doubled (doctor (flag False)) inspectorText (S.combinedFace inspector))) "an unflagged investigate beside a flagged one is rejected"
    Spec.assertBool s (investigateMisflagged (doubled id "Create a Clue token." (S.combinedFace inspector))) "a flagged bare Clue beside an investigate is rejected"
    let onlyChapterOne face = face {Face.triggeredAbilities = fmap (\ability -> if Saga.chapterOf ability == Just 1 then ability else reflag (flag False) ability) (Face.triggeredAbilities face)}
    Spec.assertBool s (not (investigateMisflagged (S.combinedFace blink))) "Blink's chapters I and III, one line, are accepted"
    Spec.assertBool s (investigateMisflagged (onlyChapterOne (S.combinedFace blink))) "Blink with only chapter I flagged is rejected"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) (filter (anyFace investigateMisflagged . Printing.card) ps)) []
  -- CR 608.2c / 701.34a: "proliferate X times" is X actions, and Infinite
  -- Diversity's copies are cast one after another (CR 707.12a, 601.2), so such a
  -- loop owes ForEachNumber.individually. Any other is one event, as Rottenmouth
  -- Viper's ruling of 2024-07-26 has it. Expansion Algorithm unmarked and
  -- Rottenmouth Viper marked prove the lint is not vacuous.
  Spec.it s "CR 608.2c a ForEachNumber is individually processed exactly where its body proliferates or casts" $ do
    algorithm <- S.printingOf s registry "Expansion Algorithm"
    viper <- S.printingOf s registry "Rottenmouth Viper"
    let inSequence effect = case effect of
          Effect.Proliferate {} -> True
          Effect.OfferCast {} -> True
          _ -> False
        loopsOf = Maybe.mapMaybe (\effect -> case effect of Effect.ForEachNumber loop -> Just loop; _ -> Nothing)
        offends loop = ForEachNumber.individually loop /= Foldable.any (Foldable.any inSequence . effectWithNested) (ForEachNumber.body loop)
        flipped loop = loop {ForEachNumber.individually = not (ForEachNumber.individually loop)}
        flippedLoops = fmap (offends . flipped) . loopsOf . cardResolutionEffects . S.combinedFace
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any (Foldable.any offends . loopsOf . surveyedResolutionEffects) . snd) pool)) []
    Spec.assertEqWith s "Expansion Algorithm unmarked is rejected" (flippedLoops algorithm) [True]
    Spec.assertEqWith s "Rottenmouth Viper marked is rejected" (flippedLoops viper) [True]
  -- CR 701.16a: investigating several times is a Create's quantity, made one at
  -- a time, and never a loop of numbers (docs/decisions/whether-a-token-keyword-action-performed-several-times-is-one-creation.md).
  -- Thraben Inspector's own investigate put in a loop proves the lint is not
  -- vacuous.
  Spec.it s "CR 701.16a no ForEachNumber investigates" $ do
    inspector <- S.printingOf s registry "Thraben Inspector"
    let investigates effect = case effect of
          Effect.Create c -> Create.investigate c
          _ -> False
        looped effect = case effect of
          Effect.ForEachNumber loop -> Foldable.any (Foldable.any investigates . effectWithNested) (ForEachNumber.body loop)
          _ -> False
        inLoop body = Effect.ForEachNumber ForEachNumber.MkForEachNumber {ForEachNumber.slot = SlotName.MkSlotName (Text.pack "number"), ForEachNumber.upTo = Quantity.Type.Literal 2, ForEachNumber.body = body, ForEachNumber.payGate = Nothing, ForEachNumber.individually = True}
        clue = filter investigates (cardResolutionEffects (S.combinedFace inspector))
    Spec.assertBool s (not (Foldable.null clue || Foldable.any looped clue)) "Thraben Inspector's investigate is accepted"
    Spec.assertBool s (looped (inLoop (Seq.fromList clue))) "and rejected in a loop"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any (Foldable.any looped . surveyedResolutionEffects) . snd) pool)) []
  -- CR 701.53a: "incubate N" makes one token, so a Create of several Incubators
  -- is the action performed several times, made one at a time
  -- (docs/decisions/whether-a-token-keyword-action-performed-several-times-is-one-creation.md).
  -- Glissa, Herald of Predation unmarked proves the lint is not vacuous.
  Spec.it s "CR 701.53a every Create of several Incubators makes them individually" $ do
    ps <- S.allPrintings s corpus
    glissa <- S.printingOf s registry "Glissa, Herald of Predation"
    let batched c =
          Foldable.any (Foldable.elem Subtype.Incubator . TypeLine.subtypes . Face.typeLine) (Card.Type.faces (Create.card c))
            && Create.quantity c /= Quantity.Type.Literal 1
            && not (Create.individually c)
        creates face = Maybe.mapMaybe (\effect -> case effect of Effect.Create c -> Just c; _ -> Nothing) (cardResolutionEffects face)
        unmarked = fmap (\c -> c {Create.individually = False}) (creates (S.combinedFace glissa))
    Spec.assertBool s (not (Foldable.any batched (creates (S.combinedFace glissa)))) "Glissa's incubate twice is accepted"
    Spec.assertBool s (Foldable.any batched unmarked) "and rejected unmarked"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) (filter (anyFace (Foldable.any batched . creates) . Printing.card) ps)) []
  -- CR 205.1a / 205.1b: a "becomes a Bird artifact creature" replaces creature
  -- types, a "still a land" keeps them, and a plain "becomes a Gargoyle
  -- creature" replaces card types too. Two cards' own rulings keep the creature
  -- types their wording would replace: Jade Statue's of 2013-09-20 and Kenku
  -- Artificer's of 2022-06-10. Three cards rewritten in the other mode prove
  -- the lint is not vacuous.
  Spec.it s "CR 205.1a/205.1b no card sets the types it becomes in the wrong mode" $ do
    ps <- S.allPrintings s corpus
    let ruled = Set.fromList (fmap Text.pack ["Jade Statue", "Kenku Artificer"])
        remode mode modification = case modification of
          Modification.CreatureSubtype _ subtype -> Modification.CreatureSubtype mode subtype
          Modification.CardType _ cardType -> Modification.CardType mode cardType
          other -> other
        reshape mode effect = case effect of
          Effect.ModifyTarget m -> Effect.ModifyTarget m {ModifyTarget.modification = remode mode (ModifyTarget.modification m)}
          other -> other
        clauses mode = fmap (\clause -> clause {Clause.effects = fmap (reshape mode) (Clause.effects clause)})
        modal mode m = m {Modal.modes = fmap (\x -> x {Mode.clauses = clauses mode (Mode.clauses x)}) (Modal.modes m)}
        doctor mode face =
          face
            { Face.activatedAbilities = fmap (\ability -> ability {ActivatedAbility.modal = modal mode (ActivatedAbility.modal ability)}) (Face.activatedAbilities face),
              Face.triggeredAbilities = fmap (\ability -> ability {TriggeredAbility.modal = modal mode (TriggeredAbility.modal ability)}) (Face.triggeredAbilities face)
            }
        caught name mode = do
          card <- S.printingOf s registry name
          Spec.assertBool s (not (typeChangeMisset (S.combinedFace card))) (name <> " is accepted")
          Spec.assertBool s (typeChangeMisset (doctor mode (S.combinedFace card))) (name <> " in the other mode is rejected")
    caught "Azorius Keyrune" ChangeMode.InAddition
    caught "Opal Guardian" ChangeMode.InAddition
    caught "Stalking Stones" ChangeMode.Replace
    Spec.assertEqWith s "only the ruled exceptions" (Set.fromList (fmap (CardName.unwrap . S.nameOf . Printing.card) (filter (anyFace typeChangeMisset . Printing.card) ps))) ruled
  -- CR 407.3: only an ante card adds a card to the ante or changes a card's
  -- owner, and CR 407.4 makes Effect.Ante the only road into the ante: a
  -- MoveToZone into the ante has no player to check ownership against.
  Spec.it s "CR 407.3/407.4 only an ante-only card antes or changes an owner, and antes only through Effect.Ante" $ do
    Spec.assertBool s (not (Foldable.null corpus)) "the corpus is not empty"
    let antes effect = case effect of
          Effect.Ante {} -> True
          Effect.SetOwner {} -> True
          Effect.ExchangeOwnership {} -> True
          _ -> False
        movesIntoAnte effect = case effect of
          Effect.MoveToZone m -> MoveToZone.zone m == Zone.Ante
          _ -> False
        offends (path, result) = case result of
          Left reason -> Just (path <> ": " <> Text.unpack reason)
          Right card ->
            let faces = Foldable.toList (Card.Type.faces card)
                effects = Foldable.concatMap cardResolutionEffects faces
             in if Foldable.any movesIntoAnte effects
                  then Just (path <> ": a MoveToZone into the ante skips CR 407.4's owner check")
                  else
                    if Foldable.any antes effects && not (Foldable.any Face.anteOnly faces)
                      then Just (path <> ": antes or changes an owner without printing the CR 407.3 reminder")
                      else Nothing
    Spec.assertEqWith s "every ante is an ante card's Effect.Ante" (Maybe.mapMaybe offends corpus) []
  -- CR 400.1: "your graveyard" in a card-leaves trigger is the pile the card
  -- left (LeavesZoneTrigger.whose), never a HeldBy Owner on the card -- an owner and
  -- the pile disagree between an ownership change and its move (CR 407.3).
  -- A HeldBy Owner beside `whose` is an arrival read ("into your hand").
  Spec.it s "CR 400.1 a card-leaves trigger names whose pile through whose, never HeldBy Owner alone" $ do
    Spec.assertBool s (not (Foldable.null corpus)) "the corpus is not empty"
    let piles = [Zone.Library, Zone.Hand, Zone.Graveyard]
        ownedByConjunct f = case f of
          Filter.Type.HeldBy Holder.Owner _ -> True
          Filter.Type.And fs -> Foldable.any ownedByConjunct fs
          _ -> False
        oldStyle t = case LeavesZoneTrigger.card t of
          ActingPermanent.Matching f -> Foldable.elem (LeavesZoneTrigger.from t) piles && Maybe.isNothing (LeavesZoneTrigger.whose t) && ownedByConjunct f
          ActingPermanent.Self -> False
        offendingCondition condition = case condition of
          TriggerCondition.LeavesZone t -> oldStyle t
          _ -> False
        offends (path, result) = case result of
          Left reason -> Just (path <> ": " <> Text.unpack reason)
          Right card ->
            let conditions = Foldable.concatMap (fmap TriggeredAbility.condition . Face.triggeredAbilities) (Card.Type.faces card)
             in if Foldable.any offendingCondition conditions then Just (path <> ": reads 'your' pile as HeldBy Owner; use whose") else Nothing
    Spec.assertEqWith s "every card-leaves 'your' is whose" (Maybe.mapMaybe offends corpus) []
  -- The other direction: the sweep above SLUGIFIES the stem before comparing
  -- it to Registry.filedAs, so a committed Wax-Wane.json would still pass it --
  -- Slug.fromText normalizes rather than validates, folding case away before
  -- the comparison ever runs. This case is the only thing pinning the RAW stem
  -- itself to already be a slug, i.e. that Slug.fromText is the identity on
  -- every stem -- read the listing directly, because Registry.loadRoot yields
  -- paths rather than the raw stems this needs.
  Spec.it s "every file name in data/cards is already a slug" $ do
    let root = Registry.rootIn dataRoot
    entries <- Directory.listDirectory root
    let stems = fmap (reverse . drop (Foldable.length (".json" :: String)) . reverse) (filter (List.isSuffixOf ".json") entries)
    Spec.assertBool s (not (Foldable.null stems)) "the corpus is not empty"
    Foldable.traverse_
      ( \stem ->
          Spec.assertEqWith
            s
            ("file name is its own slug: " <> stem)
            (Slug.unwrap (Slug.fromText (Text.pack stem)))
            (Text.pack stem)
      )
      stems
  -- The checks that read a card's NUMBERS each descend into an effect's
  -- ObjectRefs, and they do it in one place: Resolve.effectObjectRefs. Which
  -- positions that traversal owes is what this case pins, planted rather than
  -- read off a card because a nested Quantity lives only in a library walk's
  -- depth and a library walk under most of these opcodes is a card-data error
  -- rather than a printing.
  Spec.it s "every ObjectRef-taking opcode reports the refs it holds" $ do
    Spec.assertBool s (not (Foldable.null objectRefPositions)) "the planted positions are not empty"
    Spec.assertEqWith
      s
      "each planted position answers with its own ref"
      (fmap (\(label, effect, _) -> (label, Resolve.effectObjectRefs effect)) objectRefPositions)
      (fmap (\(label, _, refs) -> (label, refs)) objectRefPositions)
  -- The same pinning for the PLAYER half, whose readers are Resolve.slotsOf and
  -- Parun.CardSpec's plural-slot lint. Planted for objectRefPositions' reason: a
  -- second PlayerRef field on a payload that already has one compiles.
  Spec.it s "every PlayerRef-taking opcode reports the references it holds" $ do
    Spec.assertBool s (not (Foldable.null playerRefPositions)) "the planted positions are not empty"
    Spec.assertEqWith
      s
      "each planted position answers with its own reference"
      (fmap (\(label, effect, _) -> (label, Resolve.effectPlayerRefs effect)) playerRefPositions)
      (fmap (\(label, _, refs) -> (label, refs)) playerRefPositions)
    Spec.assertEqWith
      s
      "and each per-seat object reference answers with its own"
      (fmap (\(label, ref, _) -> (label, Resolve.objectRefPlayerRefs ref)) objectRefPlayerRefPositions)
      (fmap (\(label, _, refs) -> (label, refs)) objectRefPlayerRefPositions)
  -- And the three readers of a nested Quantity take their refs from there,
  -- shown at an opcode that routed none of its own: Destroy's ref reached
  -- slotsOf and nothing else, so all three answered a constant for it.
  Spec.it s "CR 107.3 a depth nested in an opcode's ref reaches all three checks" $ do
    let ghost = SlotName.MkSlotName (Text.pack "ghost")
        destroying q = Effect.Destroy (Destroy.MkDestroy (ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary (PlayerRef.Relative PlayerRelation.You) q Nothing LibraryPosition.Top)) Regenerability.Regenerable Nothing Nothing Nothing)
        tally = Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Hand (PlayerRef.Relative PlayerRelation.You))) (Filter.Type.And []) Aggregation.Members
    Spec.assertEqWith
      s
      "CR 603.3b a depth hiding a target slot is not exhaustively reported"
      (Resolve.slotsAreExhaustive (destroying (Quantity.Type.LifeTotal (PlayerRef.InSlot ghost))))
      False
    Spec.assertEqWith
      s
      "CR 107.3 a depth reading X makes the effect an X reader"
      (Resolve.hasRead StaticRead.ReadsX [destroying (Quantity.Type.InSlot Binding.variableX)])
      True
    Spec.assertEqWith
      s
      "a Count in the depth reaches the shared-zone-scope lint"
      (effectCounts (destroying (Quantity.Type.Count tally)))
      [tally]
    -- The negative, one thing changed: a literal depth holds no slot, no X and
    -- no Count, so each answer above is the depth's and not the arm's.
    Spec.assertEqWith
      s
      "and a literal depth fires none of the three"
      (Resolve.slotsAreExhaustive (destroying (Quantity.Type.Literal 3)), Resolve.hasRead StaticRead.ReadsX [destroying (Quantity.Type.Literal 3)], effectCounts (destroying (Quantity.Type.Literal 3)))
      (True, False, [])
  -- CR 107.3: a phase-in filter (Time and Tide's) is read as a ref's filter is,
  -- so one comparing against X makes the effect an X reader.
  Spec.it s "CR 107.3 a phase-in filter reading X makes the effect an X reader" $ do
    let phasing operand = Effect.PhaseOut (PhaseOut.MkPhaseOut (ObjectRef.EachMatching (Filter.Type.And [])) Nothing Nothing Nothing (Just (Filter.Type.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost operand))))
    Spec.assertEqWith s "an X comparison reads X" (Resolve.hasRead StaticRead.ReadsX [phasing (Operand.AmountInSlot Binding.variableX)]) True
    Spec.assertEqWith s "and a literal one does not" (Resolve.hasRead StaticRead.ReadsX [phasing (Operand.Literal 3)]) False
  Spec.it s "the lint itself catches a dangling reference" $
    let bad = Map.keysSet (Resolve.slotsOf (Effect.DealDamage (DealDamage.MkDealDamage (Seq.singleton (DamagePart.MkDamagePart (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "ghost"))) (Quantity.Type.Literal 3))) Nothing Nothing Nothing Nothing Nothing Nothing False)))
     in Spec.assertBool s (bad /= Map.keysSet (Map.empty :: Map.Map SlotName.SlotName TargetSlot.TargetSlot)) "misauthored card detected"
  -- CR 120.2b's dealer is a slot READ like any other, so the same lint has to
  -- reach it. The effect below references no other slot, so the answer is the
  -- dealer's alone.
  Spec.it s "the lint reaches a dangling DEALER reference" $
    let ghost = SlotName.MkSlotName (Text.pack "ghost")
     in Spec.assertEqWith
          s
          "the dealer slot is read"
          (Map.keysSet (Resolve.slotsOf (Effect.DealDamage (DealDamage.MkDealDamage (Seq.singleton (DamagePart.MkDamagePart (ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.AnyPlayer) Nothing Nothing)) (Quantity.Type.Literal 3))) (Just ghost) Nothing Nothing Nothing Nothing Nothing False))))
          (Set.singleton ghost)
  -- CR 608.2c: a group anchor's pool can range over a slot (Creeping Dread's
  -- "the card you discarded"), a read the same lint has to reach.
  Spec.it s "the lint reaches a group anchor's slot" $
    let ghost = SlotName.MkSlotName (Text.pack "ghost")
     in Spec.assertEqWith
          s
          "the pool's slot is read"
          (BoundSlots.boundSlots (Filter.Type.Shares (Trait.CardType Nothing) (Anchor.AnyObject GroupQuantifier.AnyMember (AnchorPool.BoundAt ghost) SelfInclusion.IncludesCandidate (Filter.Type.And []))))
          (Set.singleton ghost)
  -- CR 608.2h: a stored cost change's `perEach` is fixed as it is stored
  -- (Mutated Cultist's tallies), so what it counts with is read like any other
  -- quantity, by all three checks.
  Spec.it s "the lint reaches a stored cost change's per-each count" $ do
    let ghost = SlotName.MkSlotName (Text.pack "ghost")
        storing each = Effect.AffectPlayers (AffectPlayers.MkAffectPlayers (Duration.UntilUsed Nothing) (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You)) (PlayerEffect.ModifyCost (CostModifier.MkCostModifier CostSubject.Spells (Filter.Type.And []) Nothing 1 Nothing (Just each) CountedAgainst.ChangeSource Nothing (CostChange.Increase (ManaCost.MkManaCost [ManaSymbol.Generic 1])))))
    Spec.assertEqWith s "the counted slot is read" (Map.keysSet (Resolve.slotsOf (storing (Quantity.Type.InSlot ghost)))) (Set.singleton ghost)
    Spec.assertEqWith s "CR 603.3b a count hiding a target slot is not exhaustively reported" (Resolve.slotsAreExhaustive (storing (Quantity.Type.LifeTotal (PlayerRef.InSlot ghost)))) False
    Spec.assertEqWith s "CR 107.3 a count reading X makes the effect an X reader" (Resolve.hasRead StaticRead.ReadsX [storing (Quantity.Type.InSlot Binding.variableX)]) True
    Spec.assertEqWith
      s
      "and a literal count fires none of the three"
      (Map.keysSet (Resolve.slotsOf (storing (Quantity.Type.Literal 2))), Resolve.slotsAreExhaustive (storing (Quantity.Type.Literal 2)), Resolve.hasRead StaticRead.ReadsX [storing (Quantity.Type.Literal 2)])
      (Set.empty, True, False)
  -- CR 608.2h / 707.9b: the numbers a copy exception states are measured as the
  -- effect applies (Saw in Half's halves), so each copying effect reads them.
  Spec.it s "the lint reaches a copy exception's power and toughness" $ do
    let ghost = SlotName.MkSlotName (Text.pack "ghost")
        subject = ObjectRef.EachMatching Filter.Type.IsSource
        stated toughness = [CopyException.SetPowerToughness (CopyPowerToughness.Numbers (SetPowerToughness.MkSetPowerToughness (Quantity.Type.Literal 1) toughness))]
        copying toughness =
          [ Effect.CreateCopy (CreateCopy.MkCreateCopy (Quantity.Type.Literal 1) (CopyOriginal.OfObject subject) EntryRiders.defaultValue Nothing (stated toughness) (PlayerRef.Relative PlayerRelation.You) False Nothing),
            Effect.BecomeCopy (BecomeCopy.MkBecomeCopy (CopyOriginal.OfObject subject) subject Nothing (stated toughness) False),
            Effect.CopyStackObject (CopyStackObject.MkCopyStackObject subject CopyTargets.Copied CopyStackObject.defaultQuantity CopyStackObject.defaultCopier (stated toughness) Nothing Nothing)
          ]
        thrice = replicate 3
    Spec.assertEqWith s "the measured slot is read" (fmap (Map.keysSet . Resolve.slotsOf) (copying (Quantity.Type.InSlot ghost))) (thrice (Set.singleton ghost))
    Spec.assertEqWith s "CR 603.3b a number hiding a target slot is not exhaustively reported" (fmap Resolve.slotsAreExhaustive (copying (Quantity.Type.LifeTotal (PlayerRef.InSlot ghost)))) (thrice False)
    Spec.assertEqWith s "CR 107.3 a number reading X makes the effect an X reader" (fmap (Resolve.hasRead StaticRead.ReadsX . pure) (copying (Quantity.Type.InSlot Binding.variableX))) (thrice True)
    Spec.assertEqWith
      s
      "and a literal number fires none of the three"
      (fmap (\effect -> (Map.keysSet (Resolve.slotsOf effect), Resolve.slotsAreExhaustive effect, Resolve.hasRead StaticRead.ReadsX [effect])) (copying (Quantity.Type.Literal 2)))
      (thrice (Set.empty, True, False))
  -- The SPELL half of CR 601.2b's contract: what a card's own modes read is
  -- announced against the card's own cost -- mana cost, additional costs and
  -- alternative costs together (`spellCostsOf`), since CR 107.3a names all of them.
  --
  -- A PRINTED LOYALTY OF X reads X without any effect doing so: CR 306.5b's
  -- intrinsic replacement is the reader, and CR 107.3m values its X at the
  -- announcement the spell made. Nissa, Steward of Elements is the pool's
  -- producer, and without this disjunct the lint would call it an offender for
  -- declaring an {X} nothing reads.
  --
  -- A CR 118.12 COST reads X the same way and by the same rule, and it is not an
  -- effect, so Card.allEffects cannot see it: Clash of Wills' only reader of the
  -- X it announces is the "pays {X}" its clause offers at resolution
  -- (`payGateCostsOf`, substituted in by Parun.Engine.Resolve.Common.announcedXOn).
  --
  -- A TARGET SLOT counting the announced X is the fourth such reader, and a
  -- slot whose CR 202.3 computed bound names it the fifth (both
  -- modalReadsAnnouncedX): CR 601.2c's number of targets and the bound its filter
  -- compares a candidate against are alike named at the announcement rather than
  -- by anything the modes do.
  Spec.it s "every printing that reads X declares X, and vice versa" $ do
    ps <- S.allPrintings s corpus
    let -- CR 107.3m's other reader, one CR 614.1c row over from the printed
        -- loyalty above: "this creature enters with X +1/+1 counters on it"
        -- (Protean Hydra). The amount is a Quantity on an
        -- EntryRewrite.WithCounters row rather than an effect, so Card.allEffects
        -- cannot see this one either.
        -- Parametric in what the amount reads: X here, the total mana spent in
        -- spellReadsSpent below.
        entryCountersRead readsOff rows =
          Foldable.or $ do
            rewrite <- do
              ReplacementEffect.EntryR (EntryR.MkEntryR _ r) <- rows
              pure r
            -- CR 707.9e's additional counters are the same reader one rewrite
            -- over: Altered Ego's "except it enters with X additional +1/+1
            -- counters on it" announces X on the spell and reads it at the entry.
            wc <- case rewrite of
              EntryRewrite.WithCounters w -> [w]
              EntryRewrite.ChoiceOfCounters choice -> [ChoiceOfCounters.from choice]
              -- The counter half of a grant-bearing sentence takes the same
              -- funnel (Parun.Engine.Event's placeEntryCounters), so an X in it is
              -- read at the entry too.
              EntryRewrite.EntersWith e -> Maybe.maybeToList (EntersWith.counters e)
              EntryRewrite.OrTapped o -> Maybe.maybeToList (OrTapped.counters o)
              EntryRewrite.AsCopy asCopy -> Maybe.mapMaybe CopyClause.counters (AsCopy.clauses asCopy)
              _ -> []
            q <- Map.elems (WithCounters.counters wc)
            pure (readsOff q)
        entryCountersReadX = entryCountersRead (Set.member Binding.variableX . QuantitySlot.slots)
        -- The same rule's reader in a CR 614.1c row that RUNS effects rather than
        -- placing counters: Neverwinter Hydra's "roll X d6", which
        -- Parun.Engine.Resolve.Effect.runEntryEffect answers with the announcement.
        entryEffectsReadX rows =
          Foldable.or $ do
            effects <- do
              ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.RunEffects _ e)) <- rows
              pure e
            pure (Resolve.hasRead StaticRead.ReadsX (Foldable.toList effects))
        -- The same rule's reader in a CR 614.1c as-enters exile: Frankenstein's
        -- Monster's "exile X creature cards", through the count or the counters
        -- each card buys.
        entryExileReadsX rows =
          Foldable.or $ do
            exile <- do
              ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ExileFromGraveyard e)) <- rows
              pure e
            q <- Foldable.toList (HowMany.quantity (ExileFromGraveyard.count exile)) <> [ExileFromGraveyard.each exile]
            pure (Set.member Binding.variableX (QuantitySlot.slots q))
        -- CR 107.3m's third reader, the enters-the-battlefield TRIGGER beside the
        -- replacement effects above: Lost in the Maze's "tap X target creatures"
        -- names its count at the announcement made for the spell that became the
        -- enchantment, so the {X} that face declares is what makes the count
        -- answerable. Only this condition, CR 107.3m's own, through the slot or
        -- through an effect (Pin Collection's "ticket cost X or less", bound by
        -- Engine.placeBorne's enteredX).
        -- Parametric in what the modal reads: X here, the mana spent in
        -- spellReadsSpent below.
        entersTriggerReads readsOff c =
          Foldable.any
            (\ability -> TriggeredAbility.condition ability == TriggerCondition.Enters EntersTrigger.defaultValue && readsOff (TriggeredAbility.modal ability))
            (Face.triggeredAbilities c)
        entersTriggerReadsX = entersTriggerReads (\modal -> modalReadsAnnouncedX modal || Resolve.hasRead StaticRead.ReadsX (Modal.allEffects modal))
        -- CR 107.3i's reader: a "when you cast this spell" trigger (CR 113.6k)
        -- reading the X of the spell that is its source (Photon Blast Barrage's
        -- "copy it X times").
        castTriggerReadsX c =
          Foldable.any
            (\ability -> isSelfCast (TriggeredAbility.condition ability) && Resolve.hasRead StaticRead.ReadsX (Modal.allEffects (TriggeredAbility.modal ability)))
            (Face.triggeredAbilities c)
        isSelfCast condition = case condition of
          TriggerCondition.SpellCast cast -> SpellCast.spell cast == ActingPermanent.Self
          _ -> False
        -- CR 107.3m's reader that no card writes: a KEYWORD whose minted CR 614.1c
        -- row carries the announcement (ravenous, CR 702.156a, on Jacked Rabbit).
        -- Read off the mint rather than named here, so the next such keyword owes
        -- this lint no arm.
        mintedCountersReadX c = Foldable.any (entryCountersReadX . flip KeywordEngine.mintedReplacementsFor 1) (Map.keys (Face.keywords c))
        -- CR 702.153a's reader: the copy's loyalty is the X its casualty cost
        -- announced (Ob Nixilis, the Adversary's "Casualty X").
        casualtyCopyReadsX c =
          Foldable.or
            ( do
                Keyword.Casualty casualty <- Set.toList (Face.keywordSet c)
                pure (Casualty.copyLoyalty casualty == Just Loyalty.Variable)
            )
        readsX c =
          Resolve.hasRead StaticRead.ReadsX (Card.allEffects c)
            || Face.loyalty c == Just Loyalty.Variable
            || entryCountersReadX (Foldable.concatMap (entryMembers . PrintedReplacement.effect) (Face.replacementEffects c))
            || entryEffectsReadX (Foldable.concatMap (entryMembers . PrintedReplacement.effect) (Face.replacementEffects c))
            || entryExileReadsX (Foldable.concatMap (entryMembers . PrintedReplacement.effect) (Face.replacementEffects c))
            || asCopyAmountRead (Quantity.hasRead StaticRead.ReadsX) (Foldable.concatMap (entryMembers . PrintedReplacement.effect) (Face.replacementEffects c))
            || mintedCountersReadX c
            || casualtyCopyReadsX c
            || Foldable.any declaresVariable (announcedGateCostsOf (Face.spell c))
            || modalReadsAnnouncedX (Face.spell c)
            || entersTriggerReadsX c
            || castTriggerReadsX c
            || turnedUpReadsX c
            || selfReductionReadsX c
            || filterReadsX c
            || clauseGateReadsX c
            || costReadsDefinedX c
        -- CR 107.3c's reader: an additional cost whose X the face's own text
        -- defines (Face.definedX), which no effect need read: Tectonic Split's
        -- "sacrifice half the lands you control, rounded up".
        costReadsDefinedX c = Maybe.isJust (Face.definedX c) && Foldable.any CostAmount.Engine.componentHasVariable (CastingCosts.additionalCosts (Face.castingCosts c))
        -- A clause's own "if" reading X (Clause.condition), which Modal.allEffects
        -- drops: Multiple Choice's "If X is 1". The spell's own clauses only,
        -- filterReadsX's reason.
        clauseGateReadsX c = Foldable.any (Resolve.conditionHasRead StaticRead.ReadsX) (modalClauseConditions (Face.spell c))
        -- A Filter comparing against X itself (Operand.AmountInSlot), which no
        -- Quantity holds: Punishment's "with mana value X". The spell's own
        -- filters only: an activated ability's X is its own cost's (Citanul
        -- Flute), the CR 602.2b lint below.
        filterReadsX c = Foldable.any (Set.member Binding.variableX . BoundSlots.boundSlots . snd) (modalFilters (Face.spell c))
        -- CR 601.2f's reader: the spell's own reduction counting the X its
        -- additional cost announced (Torgaar, Famine Incarnate's "for each
        -- creature sacrificed this way").
        selfReductionReadsX c = Foldable.any (Quantity.hasRead StaticRead.ReadsX . CostReduction.perEach) (CastingCosts.costReductions (Face.castingCosts c))
        -- CR 702.37f / 702.168e's reader: a turned-face-up ability reading the X
        -- chosen for the morph or disguise cost, through its effects (Warbreak
        -- Trumpeter's X Goblins) or its target count (Aurelia's Vindicator). Its
        -- declarer is that cost rather than a spell cost, so the pair is also
        -- checked on its own below: a turn-up X declared and never read, or read
        -- and never declared, is an offender whatever the spell costs say.
        turnedUpReadsX c = Foldable.any (\t -> Resolve.hasRead StaticRead.ReadsX (Modal.allEffects (TriggeredAbility.modal t)) || modalReadsAnnouncedX (TriggeredAbility.modal t)) (turnedUpTriggers c)
        turnUpDeclaresX c = Foldable.any declaresVariable (turnUpCostsOf c)
        -- CR 601.2h's reader of a declared X: the spell's own "amount of mana
        -- spent to cast this spell", which X's mana is part of (Molten Note),
        -- or the CR 614.1c counters the permanent enters with read off that
        -- total (Dyadrine, Synthesis Amalgam), or the bound of the copy it
        -- may enter as (Mockingbird), or the permanent's entering trigger
        -- (Bladecoil Serpent's "for each {U}{U} spent to cast it"). A type's
        -- share of that total reads it too (Clay Champion), as do its colors
        -- (Chamber Sentry). It answers only
        -- for a spell declaring X, since the total is read whether or not
        -- there is one.
        spellReadsSpent c =
          Resolve.hasRead StaticRead.ReadsManaSpent (Modal.allEffects (Face.spell c))
            || Foldable.any (Foldable.any conditionReadsSpent . Foldable.concatMap (Maybe.maybeToList . Clause.condition) . Mode.clauses) (Modal.modes (Face.spell c))
            || entersTriggerReads (Resolve.hasRead StaticRead.ReadsManaSpent . Modal.allEffects) c
            || entryCountersRead (Quantity.hasRead StaticRead.ReadsManaSpent) (Foldable.concatMap (entryMembers . PrintedReplacement.effect) (Face.replacementEffects c))
            || asCopyAmountRead (Quantity.hasRead StaticRead.ReadsManaSpent) (Foldable.concatMap (entryMembers . PrintedReplacement.effect) (Face.replacementEffects c))
        -- "If its mana value is less than or equal to the number of colors of mana
        -- spent to cast this spell" (Prismatic Ending).
        conditionReadsSpent condition = case condition of
          Condition.Type.Compares (Compares.MkCompares q _ k) -> Foldable.any (Quantity.hasRead StaticRead.ReadsManaSpent) [q, k]
          _ -> False
        -- CR 702.44a's reader: sunburst counts the colours of the mana spent
        -- to cast the spell, X's among them (Engineered Explosives). Like
        -- spellReadsSpent, it answers only for a spell declaring X.
        sunburstReadsSpent c = Map.member Keyword.Sunburst (Face.keywords c)
        -- CR 707.5's offer bounded by an amount (Parun.Types.AsCopy's), read
        -- at the entry like entryCountersRead's counters.
        asCopyAmountRead readsOff rows =
          Foldable.or $ do
            asCopy <- do
              ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.AsCopy a)) <- rows
              pure a
            fmap readsOff (Maybe.maybeToList (AsCopy.amount asCopy))
        offends f =
          let spellDeclaresX = Foldable.any declaresVariable (spellCostsOf f)
           in ((readsX f || (spellDeclaresX && (spellReadsSpent f || sunburstReadsSpent f))) /= (spellDeclaresX || turnUpDeclaresX f))
                || (not spellDeclaresX && turnUpDeclaresX f /= turnedUpReadsX f)
        offenders = filter (anyFace offends . Printing.card) ps
    Spec.assertEqWith s "X read iff X declared" (fmap (S.nameOf . Printing.card) offenders) []
    -- The mana-spent readers are what keep these {X}s read: Bladecoil Serpent's
    -- entering triggers, Clay Champion's green share in its entry counters and
    -- its white share in its entering trigger, Chamber Sentry's colors in its
    -- entry counters, each stripped in turn.
    serpent <- S.combinedFace <$> S.printingOf s registry "Bladecoil Serpent"
    champion <- S.combinedFace <$> S.printingOf s registry "Clay Champion"
    sentry <- S.combinedFace <$> S.printingOf s registry "Chamber Sentry"
    let untriggered f = f {Face.triggeredAbilities = []}
        unreplaced f = f {Face.replacementEffects = []}
    Spec.assertEqWith
      s
      "the serpent, untriggered; the champion, untriggered, unreplaced, neither; the sentry, unreplaced"
      (fmap offends [serpent, untriggered serpent, champion, untriggered champion, unreplaced champion, untriggered (unreplaced champion), sentry, unreplaced sentry])
      [False, True, False, False, False, True, False, True]
    -- Tectonic Split's cost reads its X only while the face defines it.
    split <- S.combinedFace <$> S.printingOf s registry "Tectonic Split"
    Spec.assertEqWith s "CR 107.3c the split, then with its X undefined" (fmap offends [split, split {Face.definedX = Nothing}]) [False, True]
  -- CR 601.2b's count announced BESIDE X (Cost.announcedCounts), the lint above
  -- for a variable of its own name: a spell's cost declares every count the
  -- face's own CR 601.2f reduction reads, since nothing else binds the slot
  -- (Cast.castProposed's announcement). A count no reduction reads is the
  -- cost's own (CR 601.2b, 601.2h: Corpse Cobble's "sacrifice any number of
  -- creatures"), so a component's demand must grow with it: otherwise
  -- Cast.countValues asks it only at 0. An activation cost declaring one would
  -- never be asked for it, and so never be payable. A slot the spell's own
  -- modes target is CR 601.2c's, not a count: Fireball's "for each target
  -- beyond the first".
  Spec.it s "CR 601.2b a count announced beside X is read by the spell's own reduction or grows its own cost, and is declared nowhere else" $ do
    ps <- S.allPrintings s corpus
    let declared f = Set.fromList (Foldable.concatMap Cost.announcedCounts (spellCostsOf f))
        targeted f = foldMap (Map.keysSet . Mode.targetSlots) (Modal.modes (Face.spell f))
        read_ f = Set.difference (Set.delete Binding.variableX (foldMap (QuantitySlot.slots . CostReduction.perEach) (CastingCosts.costReductions (Face.castingCosts f)))) (targeted f)
        grows f slot = Foldable.any (Foldable.any (Cost.componentDemandGrowsWith slot) . Cost.Type.components) (spellCostsOf f)
        activated f = Foldable.concatMap (Foldable.concatMap Cost.announcedCounts . activationCostsOf) (Face.activatedAbilities f)
        offends f =
          not (Set.isSubsetOf (read_ f) (declared f))
            || not (Foldable.all (grows f) (Set.difference (declared f) (read_ f)))
            || not (Foldable.null (activated f))
        offenders = filter (anyFace offends . Printing.card) ps
    Spec.assertEqWith s "a count is read or grows its cost iff declared" (fmap (S.nameOf . Printing.card) offenders) []
    sorrow <- S.printingOf s registry "March of Wretched Sorrow"
    Spec.assertEqWith s "and March of Wretched Sorrow declares one" (declared (S.combinedFace sorrow)) (Set.singleton (SlotName.MkSlotName (Text.pack "exiledCount")))
    -- Corpse Cobble's count is read by no reduction; a blight of that many
    -- counters (CR 701.68b names no ceiling) would leave it asked only at 0.
    cobble <- S.combinedFace <$> S.printingOf s registry "Corpse Cobble"
    let count = SlotName.MkSlotName (Text.pack "sacrificeCount")
        blighted = cobble {Face.castingCosts = (Face.castingCosts cobble) {CastingCosts.additionalCosts = [CostComponent.Blight (BlightCost.MkBlightCost (CostAmount.Announced count) Nothing)]}}
    Spec.assertEqWith s "Corpse Cobble's unread count passes; blighted, it offends" (fmap offends [cobble, blighted]) [False, True]
  -- The ACTIVATED-ABILITY half, and it is a separate sweep because it is a
  -- separate cost: CR 602.2b makes "an activated ability's analog to a spell's
  -- mana cost (as referenced in rule 601.2f) ... its activation cost", so an
  -- ability's X is announced against the cost before its own colon and never
  -- against the card's. Cinder Elemental is the pool's producer -- "{X}{R}, {T},
  -- Sacrifice this creature: It deals X damage to any target" reads an X its
  -- CARD's {3}{R} does not declare, which the sweep above would have called an
  -- offender and this one calls correct (#544).
  --
  -- A CR 118.12 cost printing {X} reads the activation's announcement as the
  -- spell half's does (`announcedGateCostsOf`), unless the gate names its own X
  -- (PayGate.x); Martyr of Frost's "unless its controller pays {X}" would be
  -- the producer.
  -- CR 101.1's ceiling, as a TOTALITY guard on Parun.Engine.Cost.greatestPayableX:
  -- that ascending search stops either because the demand eventually outruns the
  -- board (Toxic Deluge's "pay X life", CR 119.4) or because the card states a
  -- maximum (Soul Immolation's blight X, whose payability CR 701.68b does not
  -- tie to the number). A printing with neither would climb forever, so it is a
  -- card-data error rather than an engine one, and this is where it is caught.
  --
  -- Over the SPELL costs and the ACTIVATION costs alike: CR 602.2b routes an
  -- activation through rule 601.2b, so an ability announcing an X the board
  -- cannot refuse needs the same ceiling, read off the ability rather than off
  -- the face (Parun.Types.ActivatedAbility.maximumX). The two halves are checked
  -- against two different fields for that reason, and neither can stand in for
  -- the other.
  Spec.it s "CR 101.1 every printing whose X the board cannot refuse states a maximum for it" $ do
    ps <- S.allPrintings s corpus
    let unrefusable c = declaresVariable c && not (Cost.demandGrowsWithX c)
        unrefusableX = Foldable.any unrefusable . spellCostsOf
        unrefusableAbility ab = Foldable.any unrefusable (activationCostsOf ab)
        unbounded f =
          (unrefusableX f && Foldable.null (Face.maximumX f))
            || Foldable.any (\ab -> unrefusableAbility ab && Foldable.null (ActivatedAbility.maximumX ab)) (Face.activatedAbilities f)
        offenders = filter (anyFace unbounded . Printing.card) ps
    -- Guards each half against passing vacuously: the pool must hold a spell and
    -- an ability whose X reaches a cost only through a component with no growing
    -- demand (Soul Immolation's blight X, Blighted Nightmare's).
    Spec.assertBool
      s
      (Foldable.any (anyFace unrefusableX . Printing.card) ps)
      "the pool has a printing whose X the board cannot refuse"
    Spec.assertBool
      s
      (Foldable.any (anyFace (Foldable.any unrefusableAbility . Face.activatedAbilities) . Printing.card) ps)
      "and an activated ability whose X the board cannot refuse"
    Spec.assertEqWith s "every one of them states a maximum" (fmap (S.nameOf . Printing.card) offenders) []
  -- The lint above, one rule over: Cost.payAction climbs the same ascending
  -- search for CR 107.3d's bound, and CR 702.62a's payload states no maximum for
  -- it to stop at, so a suspend cost whose X the board cannot refuse would climb
  -- forever. A card-data error rather than an engine one, caught here.
  --
  -- The pairing is the other half: a "Suspend X" line owes an X in its cost and
  -- an X in its cost owes a variable N, since rule 107.3i makes the two one
  -- number and Parun.Engine.Suspend reads the announcement into both.
  Spec.it s "CR 107.3d every suspend cost's X is one the board can refuse, and its N is the same X" $ do
    ps <- S.allPrintings s corpus
    let suspendsOf p = Maybe.maybeToList (KeywordEngine.suspend (Face.keywordSet (S.combinedFace p)))
        variableCounters ability = case Suspend.counters ability of
          SuspendCounters.Literal _ -> False
          SuspendCounters.Variable _ -> True
        offends ability =
          (declaresVariable (Suspend.cost ability) && not (Cost.demandGrowsWithX (Suspend.cost ability)))
            || variableCounters ability /= declaresVariable (Suspend.cost ability)
        offenders = filter (Foldable.any offends . suspendsOf) ps
    -- Guards the sweep against passing vacuously: the pool must hold a "Suspend
    -- X" line at all (Benalish Commander).
    Spec.assertBool
      s
      (Foldable.any (Foldable.any variableCounters . suspendsOf) ps)
      "the pool has a suspend whose N is CR 107.3d's chosen X"
    Spec.assertEqWith s "and every suspend cost agrees with its own N" (fmap (S.nameOf . Printing.card) offenders) []
  -- Parun.Engine.Resolve.Effect's die-roll and coin-flip windows resolve a
  -- DuringThrow ability at once and ask for it with Prompt.Rethrow, so it
  -- announces no mode, target or X and does nothing but throw again.
  Spec.it s "every ability activated inside a die roll or coin flip is one untargeted rethrow" $ do
    ps <- S.allPrintings s corpus
    let windowed = Foldable.concatMap (filter (Foldable.elem ActivationRestriction.DuringThrow . ActivatedAbility.restrictions . snd) . namedActivatedAbilities) ps
        offends (_, ab) =
          let modal = ActivatedAbility.modal ab
           in Foldable.length (Modal.modes modal) /= 1
                || not (Foldable.all (Foldable.null . Mode.targetSlots) (Modal.modes modal))
                || Foldable.any declaresVariable (activationCostsOf ab)
                || Modal.allEffects modal /= [Effect.Rethrow]
    Spec.assertBool s (not (Foldable.null windowed)) "the pool has such an ability"
    Spec.assertEqWith s "an untargeted rethrow alone" (fmap fst (filter offends windowed)) []
  -- ActivatedAbility.costChoices is offered by Parun.Engine.Activatable.costsFor
  -- alone: a mana ability's route (CR 605.3b), a die-roll window's payment, CR
  -- 302.6's sickness gate and CR 113.6m's zone (AbilityZone.costZones) all read
  -- ActivatedAbility.cost.
  Spec.it s "CR 602.2b a cost choice is printed only on a stack ability, and its {T} and zone stay in the shared cost" $ do
    ps <- S.allPrintings s corpus
    let choosing = Foldable.concatMap (filter (not . Foldable.null . ActivatedAbility.costChoices . snd) . namedActivatedAbilities) ps
        offends (_, ab) =
          ManaAbility.isManaAbility ab
            || Foldable.elem ActivationRestriction.DuringThrow (ActivatedAbility.restrictions ab)
            || Foldable.any (Foldable.any (\option -> Cost.requiresSicknessCheck option || not (Set.null (AbilityZone.costZones option))) . CostChoice.unwrap) (ActivatedAbility.costChoices ab)
    Spec.assertBool s (not (Foldable.null choosing)) "the pool has such an ability (Bullseye, Death Dealer)"
    Spec.assertEqWith s "none is a mana ability or a rethrow, or taps or names a zone in one option" (fmap fst (filter offends choosing)) []
  Spec.it s "CR 602.2b every activated ability that reads X declares {X} in its own cost" $ do
    ps <- S.allPrintings s corpus
    let abilities = Foldable.concatMap namedActivatedAbilities ps
        -- CR 607.2e's note reads what the {X} was PAID with rather than X
        -- itself, Ice Cauldron's ruling, so it declares an X no effect reads.
        -- Illusionary Mask's offer reads the same thing (CastOffer's
        -- payableFromSpent: "the mana you spent on {X}").
        readsSpent effect = case effect of
          Effect.Note NoteKind.ManaSpent -> True
          Effect.OfferCast offer -> CastOffer.payableFromSpent (OfferCast.offer offer)
          _ -> False
        notesSpent ab = Foldable.any readsSpent (Modal.allEffects (ActivatedAbility.modal ab))
        -- CR 107.3c's defined X (ActivatedAbility.definedX) is read by its
        -- definition, which Parun.Engine.Activate evaluates once to price the
        -- cost; an effect reading the stamped X would then miss a change the
        -- rule lets happen while the ability is on the stack, so none may.
        defined ab = Maybe.isJust (ActivatedAbility.definedX ab)
        -- CR 107.3a: a cost component stating X reads the X its mana cost
        -- declares -- Ludevic, Necrogenius's "Exile X creature cards from your
        -- graveyard", which no effect reads.
        costReadsIt ab = Foldable.any (Foldable.any CostAmount.Engine.componentHasVariable . Cost.Type.components) (activationCostsOf ab)
        offends (_, ab) =
          let effectsReadIt = Resolve.hasRead StaticRead.ReadsX (Modal.allEffects (ActivatedAbility.modal ab)) || modalReadsAnnouncedX (ActivatedAbility.modal ab) || Foldable.any declaresVariable (announcedGateCostsOf (ActivatedAbility.modal ab))
              readsIt = effectsReadIt || defined ab || costReadsIt ab
              declared = Foldable.any declaresVariable (activationCostsOf ab)
           in (readsIt /= declared && not (declared && notesSpent ab)) || (defined ab && effectsReadIt)
    -- Guards the sweep against passing vacuously, in both directions: an empty
    -- pool of abilities, and a pool in which no activation cost declares an X at
    -- all (where the lint would hold for every card by agreeing on False).
    Spec.assertBool s (not (Foldable.null abilities)) "the pool has activated abilities"
    Spec.assertBool s (Foldable.any (declaresVariable . ActivatedAbility.cost . snd) abilities) "and one of them declares an X"
    Spec.assertEqWith s "X read iff X declared" (fmap fst (filter offends abilities)) []
  -- CR 107.3f's triggered half: a trigger announces no X, so a CR 118.12 cost
  -- printing {X} on one must name the value it is chosen as during resolution
  -- (PayGate.x, Flameblast Dragon) -- unless CR 107.3m hands the trigger the
  -- X of the spell it came from, the sweep below's two conditions. Otherwise
  -- Parun.Engine.Resolve.Common.announcedXOn reads 0 there. And a gate naming
  -- an X its cost does not print is naming nothing.
  Spec.it s "CR 107.3f every triggered ability's resolution-time {X} is chosen, or inherited" $ do
    ps <- S.allPrintings s corpus
    let inheritsX ability = Foldable.elem (TriggeredAbility.condition ability) [TriggerCondition.Enters EntersTrigger.defaultValue, TriggerCondition.TurnedFaceUp TurnedFaceUpTrigger.defaultValue]
        triggers f = Face.triggeredAbilities f <> delayedDeclarations f <> grantedTriggeredAbilities f
        unchosen ability = not (inheritsX ability) && Foldable.any declaresVariable (announcedGateCostsOf (TriggeredAbility.modal ability))
        idle gate = Maybe.isJust (PayGate.x gate) && not (Foldable.any declaresVariable (gateCosts gate))
        abilityGates f = Foldable.concatMap (payGatesOf . TriggeredAbility.modal) (triggers f) <> Foldable.concatMap (payGatesOf . ActivatedAbility.modal) (Face.activatedAbilities f) <> payGatesOf (Face.spell f)
        offends f = Foldable.any unchosen (triggers f) || Foldable.any idle (abilityGates f)
        chooses f = Foldable.any (Foldable.any (Maybe.isJust . PayGate.x) . payGatesOf . TriggeredAbility.modal) (triggers f)
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) (filter (anyFaceOrMinted offends . Printing.card) ps)) []
    Spec.assertBool s (Foldable.any (anyFace chooses . Printing.card) ps) "the pool has a trigger choosing its gate's X"
  -- Unprinted: a chosen X (GateX.Chosen) another player pays, or on a CR
  -- 608.2f loop's per-member offer. Parun.Engine.Resolve.Common.chooseGateX
  -- asks one seat as a clause's offer is made, so neither would name the X its
  -- payer can pay. The doctored Flameblast Dragon proves the lint is not
  -- vacuous.
  Spec.it s "CR 107.3f no card writes a chosen X but on a clause's gate you pay" $ do
    ps <- S.allPrintings s corpus
    dragon <- S.printingOf s registry "Flameblast Dragon"
    let face = S.combinedFace dragon
        chosen gate = case PayGate.x gate of
          Just GateX.Chosen {} -> True
          _ -> False
        yours gate = Foldable.elem (PayGate.payer gate) [PlayerRef.InSlot Binding.you, PlayerRef.Relative PlayerRelation.You]
        clauseGates modal = Foldable.concatMap (Maybe.mapMaybe Clause.payGate . Foldable.toList . Mode.clauses) (Modal.modes modal)
        offendsIn modal = Foldable.any (\gate -> chosen gate && (not (yours gate) || Foldable.notElem gate (clauseGates modal))) (payGatesOf modal)
        offending f = Foldable.any offendsIn (faceModals f <> fmap TriggeredAbility.modal (grantedTriggeredAbilities f))
        theirs gate = gate {PayGate.payer = PlayerRef.Relative PlayerRelation.Opponent}
        doctorMode m = m {Mode.clauses = fmap (\c -> c {Clause.payGate = fmap theirs (Clause.payGate c)}) (Mode.clauses m)}
        doctorAbility a = a {TriggeredAbility.modal = (TriggeredAbility.modal a) {Modal.modes = fmap doctorMode (Modal.modes (TriggeredAbility.modal a))}}
        doctored = face {Face.triggeredAbilities = fmap doctorAbility (Face.triggeredAbilities face)}
        offenders = filter (anyFace offending . Printing.card) ps
    Spec.assertBool s (Foldable.any (Foldable.any chosen . payGatesOf) (faceModals face) && not (offending face)) "Flameblast Dragon's chosen X is accepted"
    Spec.assertBool s (offending doctored) "one an opponent pays is rejected"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 107.3m gives one triggered ability a value of X to read -- an
  -- object's enters-the-battlefield ability, whose X is the one announced for the
  -- spell that became that object -- and Parun.Engine.Engine.placeBorne inherits it
  -- on exactly that condition, as Parun.Engine.Condition.interveningAmounts does for the
  -- same ability's intervening "if" (CR 702.156a's "if X is 5 or more").
  -- Every trigger but the three named here is placed with X as zero, so a
  -- slot counted by X there would silently take no targets. CR 107.3n's delayed
  -- twin is the same shape one ability over and is NOT inherited: Scryfall
  -- `m:{X} o:"at the beginning of the next end step" (t:instant or t:sorcery)`,
  -- 2026-09-14, returns delayed clauses that name "them" and "those creatures"
  -- and none that states a target COUNT in X, so the refusal costs a card
  -- nothing. A delayed ability printing "return up to X target creature cards"
  -- would refute it; Disorder in the Court's returns the cards it already exiled,
  -- by name rather than by target, and is the closest the query found.
  --
  -- The exemption is keyed on the CONDITION and not on which channel printed the
  -- ability, which is what placeBorne cases on: a room's ability carries no
  -- condition of its own, so it stays refused with the rest.
  --
  -- CR 702.37f and CR 702.168e are the second inheritance, and placeBorne honours
  -- it too: a turned-face-up ability reads the X chosen for the morph or disguise
  -- cost (Aurelia's Vindicator's "up to X other target creatures"). CR 107.3e is
  -- the third: a "when you cycle this card" ability reads the X announced for the
  -- cycling cost (Rampaging War Mammoth). Any other discard announces none, so
  -- DiscardWay.AnyDiscard stays refused.
  Spec.it s "CR 603.3d only an enters-the-battlefield, turned-face-up or cycled triggered ability's target count reads an announced X" $ do
    ps <- S.allPrintings s corpus
    mammoth <- S.printingOf s registry "Rampaging War Mammoth"
    let discarded way = TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self way Batching.EachOccurrence TriggerFrequency.EveryTime)
        inheriting = [TriggerCondition.Enters EntersTrigger.defaultValue, TriggerCondition.TurnedFaceUp TurnedFaceUpTrigger.defaultValue, discarded DiscardWay.Cycled]
        inheritsX ability = Foldable.elem (TriggeredAbility.condition ability) inheriting
        triggers f = Face.triggeredAbilities f <> delayedDeclarations f <> grantedTriggeredAbilities f
        countsByX :: [Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Bool
        countsByX = Foldable.any (Foldable.any (countReadsX . TargetSlot.count) . Modal.allTargetSlots)
        offends f =
          countsByX
            ( fmap TriggeredAbility.modal (filter (not . inheritsX) (triggers f))
                <> fmap DungeonRoom.ability (Foldable.toList (Face.rooms f))
            )
        exercises condition f = countsByX (fmap TriggeredAbility.modal (filter ((== condition) . TriggeredAbility.condition) (triggers f)))
        face = S.combinedFace mammoth
        rewritten condition = face {Face.triggeredAbilities = fmap (\a -> a {TriggeredAbility.condition = condition}) (Face.triggeredAbilities face)}
    Spec.assertBool s (not (offends face)) "Rampaging War Mammoth's cycle trigger is accepted"
    Spec.assertBool s (offends (rewritten (discarded DiscardWay.AnyDiscard))) "the same count on any discard is rejected"
    Spec.assertBool s (offends (rewritten (TriggerCondition.Leaves LeavesTrigger.defaultValue))) "the same count on a leaves trigger is rejected"
    Spec.assertEqWith s "no offenders" (fmap (S.nameOf . Printing.card) (filter (anyFace offends . Printing.card) ps)) []
    -- Guards the sweep against passing vacuously: each exemption has a producer.
    Foldable.for_ inheriting $ \condition ->
      Spec.assertBool
        s
        (Foldable.any (anyFace (exercises condition) . Printing.card) ps)
        ("the pool has a trigger counting by the announced X on " <> show condition)
  -- CR 702: Parun.Types.ActivatedAbility.keyword is the stamp
  -- Parun.Engine.Keyword.mintedBy puts on an ability rule 702 STATES, and the wire
  -- carries the key only so an ability already on the stack round-trips through
  -- Parun.Codec.GameState. A card that wrote one of those would be claiming a
  -- provenance nothing minted, and Bureau Headmaster's "equip abilities you
  -- activate" would reach an ability the card printed.
  --
  -- The other half of rule 702 is where a card MUST write it: CR 702.177a's
  -- exhaust adds rules to the ability printed after it rather than stating one,
  -- so no minter ever sees that ability and Boom Scholar's "exhaust abilities of
  -- other permanents you control" has nothing to reach unless the card says so.
  -- Parun.Engine.Keyword.addsRulesToPrintedAbility is the line.
  --
  -- EVERY face a printing can put an object on the battlefield with, which is
  -- `withMinted card` and not the printing's own faces: an activated
  -- ability printed on a CR 111.1 token's face reaches Keyword.designates by
  -- the same road, and the pool prints several (Thraben Inspector's Clue, The
  -- Underworld Cookbook's Food). mintedFaces reaches an emblem and a
  -- conjured card too, and the granted abilities grantedActivatedAbilities
  -- collects are the third channel, a layer-6 grant carrying text printed on the
  -- granter.
  Spec.it s "CR 702 no card claims a keyword minted an ability it printed" $ do
    ps <- S.allPrintings s corpus
    let claimed f = filter (not . Foldable.all KeywordEngine.addsRulesToPrintedAbility . ActivatedAbility.keyword) (Face.activatedAbilities f <> grantedActivatedAbilities f)
        -- Parun.Types.TriggeredAbility.keyword's twin, which no keyword adds
        -- rules to a printed ability through, so any stamp is a claim.
        claimedTriggered f = filter (Maybe.isJust . TriggeredAbility.keyword) (Face.triggeredAbilities f <> grantedTriggeredAbilities f)
        claims f = not (Foldable.null (claimed f)) || not (Foldable.null (claimedTriggered f))
        printsAbilities f = not (Foldable.null (Face.activatedAbilities f))
        offenders = fmap fst (filter (anySurveyedOrMinted claims . snd) pool)
        stamp ability = ability {ActivatedAbility.keyword = Just Keyword.Station}
        liarAbility = stamp (oneEffectActivated (costOf []) (youDraw 1))
        -- CR 702.177a's side of the line, on the same ability: rule 702 states no
        -- exhaust ability, so this is the stamp a CARD writes and the sweep must
        -- let through.
        printedAbility = (oneEffectActivated (costOf []) (youDraw 1)) {ActivatedAbility.keyword = Just Keyword.Exhaust}
        -- A face reachable ONLY through Effect.Create, which is what lets the
        -- last two assertions below split: the minting face itself claims
        -- nothing, and the claim is found only once the walk descends.
        tokenLiar = oneFaced ((vanillaFace "Liar Token" instantLine) {Face.activatedAbilities = [liarAbility]})
        minter =
          (vanillaFace "Liar" instantLine)
            { Face.activatedAbilities =
                [ oneEffectActivated
                    (costOf [])
                    (Effect.Create (Create.MkCreate (Quantity.Type.Literal 1) tokenLiar EntryRiders.defaultValue Nothing (PlayerRef.Relative PlayerRelation.You) False False Nothing Nothing False []))
                ]
            }
    Spec.assertEqWith s "no printing writes the key" (fmap (S.nameOf . Printing.card) offenders) []
    -- The sweep is green on a corpus that simply has no activated abilities, so
    -- the pool is asserted non-empty, on both channels, and a face that DOES
    -- claim one is caught on each.
    Spec.assertBool s (Foldable.any (anyFace printsAbilities . Printing.card) ps) "the pool has printed activated abilities"
    Spec.assertBool s (Foldable.any (Foldable.any (Foldable.any printsAbilities . surveyedMinted) . snd) pool) "and minted faces that print them"
    Spec.assertBool
      s
      (claims ((vanillaFace "Liar" instantLine) {Face.activatedAbilities = [liarAbility]}))
      "and a face claiming one is caught"
    Spec.assertBool
      s
      (not (claims ((vanillaFace "Honest" instantLine) {Face.activatedAbilities = [printedAbility]})))
      "while CR 702.177a's printed stamp is not a claim"
    Spec.assertBool
      s
      (claims ((vanillaFace "Liar" instantLine) {Face.triggeredAbilities = [(Mint.trigger (TriggerCondition.Enters EntersTrigger.defaultValue) (Seq.singleton (youDraw 1))) {TriggeredAbility.keyword = Just Keyword.Flying}]}))
      "and a face claiming a triggered one is caught"
    Spec.assertBool s (Foldable.null (claimed minter)) "the minting face itself claims nothing"
    -- Through anySurveyedOrMinted, the sweep's own walk, so this reddens if that
    -- walk narrows back to the printing's own faces.
    Spec.assertBool s (anySurveyedOrMinted claims [survey minter]) "and a claim on a face only Effect.Create reaches is caught"
  Spec.it s "CR 111.4 every token a card creates is named its subtypes plus \"Token\"" $ do
    ps <- S.allPrintings s corpus
    -- Every FACE of every token, since CR 707.8a's double-faced token names two.
    let tokensOf face =
          Foldable.concatMap
            (NonEmpty.toList . Card.Type.faces)
            ( Foldable.concatMap
                (\effect -> case effect of Effect.Create create -> fmap CreatePart.card (NonEmpty.toList (Create.parts create)); _ -> [])
                (cardResolutionEffects face)
            )
        tokens = Foldable.concatMap (overFaces tokensOf . Printing.card) ps
    -- Guards the sweep against passing vacuously if Create ever moves out
    -- from under cardResolutionEffects.
    Spec.assertBool s (not (Foldable.null tokens)) "the pool creates tokens"
    Spec.assertEqWith s "no token is misnamed" (fmap Face.name (filter tokenNameOffends tokens)) []
  Spec.it s "the lint itself catches a token named without the suffix" $ do
    doomedTraveler <- S.printingOf s registry "Doomed Traveler"
    case Foldable.concatMap
      (NonEmpty.toList . Card.Type.faces)
      ( Maybe.mapMaybe
          (\effect -> case effect of Effect.Create (Create.MkCreate _ token _ _ _ _ _ _ _ _ _) -> Just token; _ -> Nothing)
          (cardResolutionEffects (S.combinedFace doomedTraveler))
      ) of
      [token] -> do
        Spec.assertBool s (not (tokenNameOffends token)) "the real token passes"
        -- The exact misauthoring CR 111.4 forbids: the bare subtype, with
        -- the suffix dropped.
        Spec.assertBool s (tokenNameOffends token {Face.name = CardName.MkCardName $ Text.pack "Spirit"}) "misnamed token detected"
      other -> Spec.assertFailure s ("expected exactly one Create, got " <> show (Foldable.length other))
  -- The same self-test one level down, and the proof that cardResolutionEffects
  -- is a CLOSURE rather than the carriers' flat concatenation: Inkshield's Create
  -- sits inside CR 615.5's rider on a spell's prevention, which no carrier limb
  -- reaches. Without effectNestedEffects the corpus sweep above saw no token here
  -- at all, so renaming this one to the bare "Inkling" CR 111.4 forbids left it
  -- green and only a gameplay assertion in Parun.ReplacementSpec objected.
  Spec.it s "CR 111.4 the sweep reaches a token nested in a prevention rider" $ do
    inkshield <- S.printingOf s registry "Inkshield"
    case Foldable.concatMap
      (NonEmpty.toList . Card.Type.faces)
      ( Maybe.mapMaybe
          (\effect -> case effect of Effect.Create (Create.MkCreate _ token _ _ _ _ _ _ _ _ _) -> Just token; _ -> Nothing)
          (cardResolutionEffects (S.combinedFace inkshield))
      ) of
      [token] -> do
        Spec.assertBool s (not (tokenNameOffends token)) "the real token passes"
        Spec.assertBool s (tokenNameOffends token {Face.name = CardName.MkCardName $ Text.pack "Inkling"}) "misnamed token detected"
      other -> Spec.assertFailure s ("expected exactly one Create, got " <> show (Foldable.length other))
  -- CR 111.9's exemption, and the proof it is not a hole: The Atropal is named by
  -- Tomb of Annihilation rather than by rule 111.4, and the SAME face stripped of
  -- its Legendary supertype is an offender -- so the exemption turns on rule
  -- 111.9's mark and nothing else.
  Spec.it s "CR 111.9 a legendary token is named by the card, not by CR 111.4" $ do
    tomb <- S.printingOf s registry "Tomb of Annihilation"
    case Foldable.concatMap
      (NonEmpty.toList . Card.Type.faces)
      ( Maybe.mapMaybe
          (\effect -> case effect of Effect.Create (Create.MkCreate _ token _ _ _ _ _ _ _ _ _) -> Just token; _ -> Nothing)
          (cardResolutionEffects (S.combinedFace tomb))
      ) of
      [token] -> do
        let typeLine = Face.typeLine token
            mundane = token {Face.typeLine = typeLine {TypeLine.supertypes = Set.delete Supertype.Legendary (TypeLine.supertypes typeLine)}}
        Spec.assertEqWith s "it is The Atropal" (Face.name token) (CardName.MkCardName (Text.pack "The Atropal"))
        Spec.assertBool s (not (tokenNameOffends token)) "the legendary token passes"
        Spec.assertBool s (tokenNameOffends mundane) "and the same face without Legendary does not"
      other -> Spec.assertFailure s ("expected exactly one Create, got " <> show (Foldable.length other))
  Spec.it s "CR 702.16h every protection from each domain names the whole domain" $ do
    let faces = Foldable.concatMap (Foldable.concatMap (\c -> surveyedFace c : surveyedMinted c) . snd) pool
        grouped =
          Set.fromList
            (fmap Face.name (filter (not . Foldable.all (Foldable.null . protectionDomains) . protectionGroups) faces))
    Spec.assertEqWith
      s
      "no protection group is misclassified"
      ( do
          face <- faces
          offence <- protectionOffences face
          pure (Face.name face, offence)
      )
      []
    Spec.assertEqWith s "no card is classified both ways" (Set.intersection protectionFromEach protectionListed) Set.empty
    Spec.assertEqWith s "every classified card prints such a group" (Set.difference (Set.union protectionFromEach protectionListed) grouped) Set.empty
  -- The rejecting direction, one limb of protectionGroups each: Iridescent
  -- Angel's face keywords, Spectra Ward's static grants, Sygg, Wanderbrine
  -- Shield's resolution grants, and Paladin en-Vec's listed pair once it is no
  -- longer listed.
  Spec.it s "CR 702.16h the lint catches a missing colour and an unclassified list" $ do
    angel <- S.combinedFace <$> S.printingOf s registry "Iridescent Angel"
    ward <- S.combinedFace <$> S.printingOf s registry "Spectra Ward"
    paladin <- S.combinedFace <$> S.printingOf s registry "Paladin en-Vec"
    let isGreen keyword = case keyword of
          Keyword.Protection protection -> Protection.quality protection == Filter.Type.Unwritten (Filter.Type.HasColor Color.Green)
          _ -> False
        keepModification modification = case modification of
          Modification.GainKeyword keyword -> not (isGreen keyword)
          _ -> True
        withoutGreen ability =
          let modifications = StaticAbility.modifications ability
           in ability {StaticAbility.modifications = Maybe.fromMaybe modifications (NonEmpty.nonEmpty (NonEmpty.filter keepModification modifications))}
    Spec.assertEqWith s "Iridescent Angel passes" (protectionOffences angel) []
    Spec.assertBool s (not (Foldable.null (protectionOffences angel {Face.keywords = Map.filterWithKey (\keyword _ -> not (isGreen keyword)) (Face.keywords angel)}))) "and without green does not"
    Spec.assertEqWith s "Spectra Ward passes" (protectionOffences ward) []
    Spec.assertBool s (not (Foldable.null (protectionOffences ward {Face.staticAbilities = fmap withoutGreen (Face.staticAbilities ward)}))) "and granting no green does not"
    Spec.assertEqWith s "Paladin en-Vec passes" (protectionOffences paladin) []
    Spec.assertBool s (not (Foldable.null (protectionOffences paladin {Face.name = CardName.MkCardName (Text.pack "Unlisted Paladin")}))) "and unlisted does not"
    sygg <- S.printingOf s registry "Sygg, Wanderwine Wisdom"
    let keepEffect effect = case effect of
          Effect.ModifyTarget modifyTarget -> keepModification (ModifyTarget.modification modifyTarget)
          _ -> True
        withoutGreenGrant ability =
          let modal = TriggeredAbility.modal ability
              shorn clause = clause {Clause.effects = Seq.filter keepEffect (Clause.effects clause)}
           in ability {TriggeredAbility.modal = modal {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap shorn (Mode.clauses mode)}) (Modal.modes modal)}}
    case Card.faceNamed (CardName.MkCardName (Text.pack "Sygg, Wanderbrine Shield")) (Printing.card sygg) of
      Nothing -> Spec.assertFailure s "Sygg, Wanderwine Wisdom has no Wanderbrine Shield face"
      Just shield -> do
        Spec.assertEqWith s "Sygg, Wanderbrine Shield passes" (protectionOffences shield) []
        Spec.assertBool s (not (Foldable.null (protectionOffences shield {Face.triggeredAbilities = fmap withoutGreenGrant (Face.triggeredAbilities shield)}))) "and granting no green does not"
  -- The card-type domain, in the third limb: no pool card grants it, so a
  -- hand-built instant granting two card-type protections until end of turn.
  Spec.it s "CR 702.16h the lint reads a resolution effect's grants of card-type protection" $ do
    let grant cardType = Effect.ModifyTarget (ModifyTarget.MkModifyTarget Duration.UntilEndOfTurn (Modification.GainKeyword (Keyword.Protection (Protection.MkProtection (Filter.Type.HasCardType cardType) Nothing))) (plantedRef "mt") Nothing)
        spell = (vanillaFace "Unlisted Ward" instantLine) {Face.spell = lintModal [grant CardType.Artifact, grant CardType.Creature] []}
    Spec.assertBool s (not (Foldable.null (protectionOffences spell))) "an unclassified pair of card-type grants is caught"
    Spec.assertEqWith s "while one alone is not a group" (protectionOffences spell {Face.spell = lintModal [grant CardType.Artifact] []}) []
  -- The countdown shield's rider, the same limb one opcode over: Test of Faith
  -- hangs CR 615.5's counters off a PreventNextDamage where Inkshield hangs its
  -- tokens off a PreventAllDamage. No lint fires on a PutCounters, so this is
  -- what observes that arm at all.
  Spec.it s "CR 615.5 the sweep reaches a rider on the countdown shield" $ do
    testOfFaith <- S.printingOf s registry "Test of Faith"
    Spec.assertEqWith
      s
      "the shield's rider is swept"
      (Foldable.length (filter (\effect -> case effect of Effect.PutCounters {} -> True; _ -> False) (cardResolutionEffects (S.combinedFace testOfFaith))))
      1
  -- The closure's OTHER limb with a producer in the pool: CR 608.2f's body.
  -- Soulfire Eruption's exile is nested in a ForEach, so the four MoveToZone
  -- sweeps below (CR 406.3's face-down exile, CR 708.3's face-down entry, CR
  -- 401.2's owner-chosen end, and the plural binding) saw nothing of it before
  -- this closure, and no corpus card offends any of them from a nested position
  -- to say so.
  Spec.it s "CR 608.2f the sweep reaches an effect nested in a ForEach body" $ do
    soulfireEruption <- S.printingOf s registry "Soulfire Eruption"
    Spec.assertEqWith
      s
      "the body's move is swept"
      ( Maybe.mapMaybe
          (\effect -> case effect of Effect.MoveToZone (MoveToZone.MkMoveToZone _ zone _ _ _ _ _ _) -> Just zone; _ -> Nothing)
          (cardResolutionEffects (S.combinedFace soulfireEruption))
      )
      [Zone.Exile]
  -- cardCarrierEffects' two grant limbs, one Aura each: neither prints an effect
  -- of its own, so the quoted ability's is all there is to find.
  Spec.it s "CR 613.1f the sweep reaches a granted triggered ability's effect" $ do
    sixthSense <- S.printingOf s registry "Sixth Sense"
    Spec.assertEqWith s "the granted trigger's draw is swept" (cardCarrierEffects (S.combinedFace sixthSense)) [youDraw 1]
  Spec.it s "CR 613.1f the sweep reaches a granted activated ability's effect" $ do
    hermeticStudy <- S.printingOf s registry "Hermetic Study"
    Spec.assertEqWith
      s
      "the granted activation's damage is swept"
      ( do
          Effect.DealDamage dealt <- cardCarrierEffects (S.combinedFace hermeticStudy)
          fmap DamagePart.quantity (Foldable.toList (DealDamage.parts dealt))
      )
      [Quantity.Type.Literal 1]
  -- ONE sweep over the whole reserved set, replacing the five per-name
  -- cases this grew out of. Those five each filtered on
  -- Card.allTargetSlots, so they saw a card's spell modes and enchant slot
  -- and nothing else; they also covered only five of the seven reserved
  -- names, leaving `copySource` and `thatPlayer` with no declaration case
  -- at all. See reservedDeclarations for why declaring one is a discarded
  -- prompt rather than a naming quibble.
  --
  -- SCOPE: every face the card PRINTS, and every face it MINTS -- the tokens and
  -- emblems its effects carry as a payload, which S.allPrintings never offers
  -- the sweep directly. See mintedFaces; the self-test below is what proves that
  -- half, since no card in the pool offends in either position.
  Spec.it s "no reserved binding slot is ever a declared target slot" $ do
    let offends = not . Set.null . Set.intersection reservedSlots . surveyedDeclaredTargetSlots
        offenders = fmap fst (filter (Foldable.any offends . snd) pool)
    Spec.assertEqWith s "no card declares a reserved slot" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 700.2d: Parun.Engine.Modal.instanceSlot derives the slot a REPEATED mode's
  -- later instances fill by suffixing '#' and the occurrence, which is only a
  -- fresh name while no card prints one. This is that condition, checked rather
  -- than asserted -- the two sweeps above cover the names the ENGINE reserves,
  -- and this covers the shape it derives.
  Spec.it s "no declared or bound slot name contains the instance separator" $ do
    let hash = Text.pack "#"
        offends face =
          Foldable.any (Text.isInfixOf hash . SlotName.unwrap) (Set.union (surveyedDeclaredTargetSlots face) (surveyedBoundSlots face))
        offenders = fmap fst (filter (Foldable.any offends . snd) pool)
    Spec.assertEqWith s "no card names a slot containing '#'" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: the pool declares slots at all, and the check really rejects.
    Spec.assertBool s (not (Foldable.all (Foldable.all (Set.null . surveyedDeclaredTargetSlots) . snd) pool)) "the pool declares slots"
    Spec.assertBool
      s
      (Text.isInfixOf hash (SlotName.unwrap (Modal.instanceSlot (ModeInstance.MkModeInstance 0 (ModeIndex.MkModeIndex 0) 1 False) (SlotName.MkSlotName (Text.pack "creature")))))
      "instanceSlot's second occurrence really uses the separator"
  -- The sweep above's other half: declaring a reserved slot as a target is not
  -- the only way a card names one. Four opcodes carry a SlotName they
  -- BIND, and a card is free to write a reserved name into any of them, which
  -- the declaration sweep cannot see because none of the four is a target slot.
  -- See reservedBindings for why that is the worse of the two failures.
  --
  -- SCOPE: the declaration sweep's, exactly -- every face the card prints, and
  -- every face it mints.
  Spec.it s "no reserved binding slot is ever bound by a card" $ do
    let offends = not . Set.null . Set.intersection reservedSlots . surveyedBoundSlots
        offenders = fmap fst (filter (Foldable.any offends . snd) pool)
    Spec.assertEqWith s "no card binds a reserved slot" (fmap (S.nameOf . Printing.card) offenders) []
    -- Guards the sweep against passing vacuously, in both the ways it could.
    -- The pool binds slots at all:
    let poolBinds = Set.unions (fmap surveyedBoundSlots (Foldable.concatMap snd pool))
    Spec.assertBool s (not (Set.null poolBinds)) "the pool binds slots"
    -- and the sweep reaches an ABILITY's binds, not just a spell mode's. Bane
    -- of Progress binds the count of what it destroyed from a triggered
    -- ability, so Card.allEffects -- the spell-modes view -- sees nothing.
    baneOfProgress <- S.printingOf s registry "Bane of Progress"
    let bane = S.combinedFace baneOfProgress
    Spec.assertEqWith
      s
      "Bane of Progress binds its destroyed count, which the spell-modes view misses"
      (boundSlots bane, Resolve.definedSlots (Card.allEffects bane))
      (Set.singleton (SlotName.MkSlotName (Text.pack "destroyed")), Set.empty)
  -- The sweep above passes VACUOUSLY over the committed pool, exactly as the
  -- declaration sweep does, so it is proven here against a hand-built offender
  -- instead -- never a card file, because a misauthored card must not be
  -- loadable. Bane of Progress already binds a Destroy's count, so renaming
  -- that one slot to a reserved name is the whole graft.
  --
  -- CR 615.13's `thatMuch` is the name chosen because it is the one with teeth:
  -- Resolve.bindAmountSlot writes a Destroy's count to the resolving ability,
  -- where the event's amount was stamped -- so this graft, under a prevention
  -- trigger, would answer "that much" with the card's own count.
  --
  -- Asserted TWICE, in the declaration self-test's posture: the new sweep sees
  -- the offender and reservedDeclarations does NOT. The second half is the hole
  -- this test exists to close, and it fails if the binding sweep is ever
  -- narrowed back into the declaration one.
  Spec.it s "the lint itself catches an effect that binds a reserved slot" $ do
    baneOfProgress <- S.printingOf s registry "Bane of Progress"
    let rebind slot effect = case effect of
          Effect.Destroy (Destroy.MkDestroy ref regenerability (Just _) mBuried mPermanents) -> Effect.Destroy (Destroy.MkDestroy ref regenerability (Just slot) mBuried mPermanents)
          other -> other
        overModal f modal =
          modal {Modal.modes = fmap (\m -> m {Mode.clauses = fmap (\c -> c {Clause.effects = fmap f (Clause.effects c)}) (Mode.clauses m)}) (Modal.modes modal)}
        withBind slot card =
          card
            { Face.triggeredAbilities =
                fmap (\t -> t {TriggeredAbility.modal = overModal (rebind slot) (TriggeredAbility.modal t)}) (Face.triggeredAbilities card)
            }
        offender = withBind Binding.eventAmount (S.combinedFace baneOfProgress)
        tapSlots = [Binding.manaSource, Binding.producedMana]
        manaOffenders = fmap (\slot -> withBind slot (S.combinedFace baneOfProgress)) tapSlots
    Spec.assertEqWith
      s
      "CR 615.13 thatMuch bound by a Destroy is caught, and the declaration sweep misses it"
      (reservedBindings offender, reservedDeclarations offender)
      (Set.singleton Binding.eventAmount, Set.empty)
    Spec.assertEqWith
      s
      "and the real card binds no reserved slot"
      (reservedBindings (S.combinedFace baneOfProgress))
      Set.empty
    -- Every Binding slot left out of reservedSlots until #13905 (thoseKinds, and
    -- the three Reserved-for-airbentObjects slots), each in NEITHER sweep before.
    Spec.assertEqWith
      s
      "a Destroy binding thoseKinds, or an assimilate or reassemble slot, is caught"
      (fmap (\slot -> reservedBindings (withBind slot (S.combinedFace baneOfProgress))) [Binding.thoseKinds, Binding.assimilatedPermanents, Binding.assimilatedCards, Binding.reassembledContraption])
      (fmap Set.singleton [Binding.thoseKinds, Binding.assimilatedPermanents, Binding.assimilatedCards, Binding.reassembledContraption])
    -- CR 106.12a's two slots, asserted for the same reason reservedSlots
    -- is Parun.Engine.Binding's whole list rather than a subset: a name missing
    -- from it is in NEITHER sweep, and nothing else in the tree would say so.
    Spec.assertEqWith
      s
      "CR 106.12a thatManaSource or thatProducedMana bound by a Destroy is caught"
      (fmap reservedBindings manaOffenders)
      (fmap Set.singleton tapSlots)
  -- A choice binds a slot too, so a misnamed one is the same defect: Siren's
  -- Call naming its chosen player `thatPlayer` would have its CR 603.7 end-step
  -- trigger read CR 102.1's active player instead. Built from the committed
  -- file, so the graft is the one renamed slot and nothing else.
  Spec.it s "the lint itself catches a choice that binds a reserved slot" $ do
    json <- S.committedJson dataRoot "sirens-call.json"
    let misnamed :: Text.Text
        misnamed = Text.Extra.replace ('"' :| "namedPlayer\"") (Text.pack "\"thatPlayer\"") json
        faceOf text = either (Left . Text.unpack) (Right . Card.combined) (Registry.parseCard (TextEncoding.encodeUtf8 text))
    Spec.assertEqWith
      s
      "a ChoosePlayer bound to thatPlayer is caught, and the real card binds no reserved slot"
      (fmap reservedBindings (faceOf misnamed), fmap reservedBindings (faceOf json))
      (Right (Set.singleton Binding.triggerPlayer), Right Set.empty)
  -- A slot TriggeredAbility.fixed binds as the ability triggers lands where
  -- Event.eventBindings writes, so naming it `thatMuch` would overwrite the
  -- event's amount outright. Imminent Doom's own slot, renamed.
  Spec.it s "the lint itself catches a fixed amount bound to a reserved slot" $ do
    json <- S.committedJson dataRoot "imminent-doom.json"
    let misnamed :: Text.Text
        misnamed = Text.Extra.replace ('"' :| "doomCounters\"") (Text.pack "\"thatMuch\"") json
        faceOf text = either (Left . Text.unpack) (Right . Card.combined) (Registry.parseCard (TextEncoding.encodeUtf8 text))
    Spec.assertEqWith
      s
      "a fixed amount bound to thatMuch is caught, and the real card binds no reserved slot"
      (fmap reservedBindings (faceOf misnamed), fmap reservedBindings (faceOf json))
      (Right (Set.singleton Binding.eventAmount), Right Set.empty)
  -- Both sweeps above range over a face's MINTED cards as well as the face
  -- itself, and this is what proves that half. CR 111.3 makes the abilities a
  -- token's creator defines "functionally equivalent to the characteristic
  -- values that are printed on a card", and CR 114.4 makes an emblem's function
  -- in the command zone -- so a reserved name on either is the same defect as
  -- one on the minting card, reached through an effect's payload rather than
  -- through a Printing.
  --
  -- Hand-built, in the two self-tests' posture above, because no card in the
  -- pool names a reserved slot anywhere -- and every card that prints a
  -- CreateEmblem mints an emblem that names none either; the corpus sweeps are
  -- a regression guard for this, never its proof. Each
  -- case is asserted TWICE: the sweep sees the grafted offender, and the
  -- minting face's OWN slots stay empty. The second half is what makes this a
  -- test of the RECURSION rather than of a widened base case.
  Spec.it s "the lint itself catches a reserved slot on a minted token's or emblem's face" $ do
    doomedTraveler <- S.printingOf s registry "Doomed Traveler"
    piker <- S.printingOf s registry "Goblin Piker"
    let -- One triggered ability that offends in BOTH positions at once: it
        -- declares CR 109.5's `you` as a target slot and binds CR 615.13's
        -- `thatMuch` from the count of what it destroyed.
        offending =
          Mint.triggerOf
            (TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self))
            Nothing
            (Mint.oneModeTargeting (Map.singleton Binding.you (TargetSlot.required Pool.AnyTarget Nothing)) (Seq.singleton (Effect.Destroy (Destroy.MkDestroy (ObjectRef.InSlot Binding.you) Regenerability.Regenerable (Just Binding.eventAmount) Nothing Nothing))))
        arm face = face {Face.triggeredAbilities = offending : Face.triggeredAbilities face}
        overModal f modal =
          modal {Modal.modes = fmap (\m -> m {Mode.clauses = fmap (\c -> c {Clause.effects = fmap f (Clause.effects c)}) (Mode.clauses m)}) (Modal.modes modal)}
        -- Doomed Traveler mints its Spirit from a TRIGGERED ability, so this
        -- rewrites the minting effect where the card actually prints it.
        overMint f card =
          card
            { Face.triggeredAbilities =
                fmap (\t -> t {TriggeredAbility.modal = overModal f (TriggeredAbility.modal t)}) (Face.triggeredAbilities card)
            }
        -- Both halves of each case at once: what the sweeps report, and what
        -- the minting face's own carriers report.
        caught face = ((reservedDeclarations face, reservedBindings face), (Set.intersection reservedSlots (ownDeclaredTargetSlots face), Set.intersection reservedSlots (ownBoundSlots face)))
        offended = ((Set.singleton Binding.you, Set.singleton Binding.eventAmount), (Set.empty, Set.empty))
        traveler = S.combinedFace doomedTraveler
        onEveryFace f card = card {Card.Type.faces = fmap f (Card.Type.faces card)}
        -- The graft on the minted TOKEN, on every face of it.
        armToken effect = case effect of
          Effect.Create (Create.MkCreate quantity token riders slot creator _ _ _ _ _ _) -> Effect.Create (Create.MkCreate quantity (onEveryFace arm token) riders slot creator False False Nothing Nothing False [])
          other -> other
        -- The same, on the BACK face of a two-faced token whose front is clean.
        armBackFace effect = case effect of
          Effect.Create (Create.MkCreate quantity token riders slot creator _ _ _ _ _ _) ->
            let front = NonEmpty.head (Card.Type.faces token)
             in Effect.Create (Create.MkCreate quantity (token {Card.Type.faces = front :| [arm front]}) riders slot creator False False Nothing Nothing False [])
          other -> other
        -- The same, on a minted EMBLEM in place of the token.
        armEmblem effect = case effect of
          Effect.Create {} -> Effect.CreateEmblem (CreateEmblem.MkCreateEmblem (onEveryFace arm (Printing.card piker)) (PlayerRef.Relative PlayerRelation.You))
          other -> other
    Spec.assertEqWith
      s
      "the real card offends in neither position"
      (caught traveler)
      ((Set.empty, Set.empty), (Set.empty, Set.empty))
    Spec.assertEqWith
      s
      "a reserved slot on the minted TOKEN's face is caught, and the minting face's own slots stay empty"
      (caught (overMint armToken traveler))
      offended
    -- CR 707.8a's double-faced token is why the recursion takes every face of
    -- the minted card rather than its first: here the offender is the SECOND.
    Spec.assertEqWith
      s
      "a reserved slot on a two-faced token's back face is caught"
      (caught (overMint armBackFace traveler))
      offended
    -- The emblem arm, which no printed CreateEmblem exercises -- their
    -- emblems name no reserved slot: the minting effect is swapped for a
    -- CreateEmblem carrying the same graft, over a card's faces.
    Spec.assertEqWith
      s
      "a reserved slot on a minted EMBLEM's face is caught"
      (caught (overMint armEmblem traveler))
      offended
  -- The read half of the same dataflow question, for the carrier that has no
  -- resolution to bind anything: CR 604.3's characteristic-defining P/T, a
  -- static ability, so there is no earlier effect of a resolution to mint its
  -- slot -- the only writer is the ENGINE, which is what a reserved name means.
  -- Wood Elemental's is Binding.sacrificedAsEntered. A static ability's
  -- condition and effects are Parun.AbilitySlotLintSpec's "every slot a static
  -- ability reads is one its frame seeds".
  --
  -- Not folded into the mode lint below: that one compares reads against a
  -- card's DECLARED slots, and a static ability declares none, so its whole
  -- available side is the reserved set. The printed boxes are swept alongside
  -- the CDA because a slot named there reaches the same evaluator
  -- (Parun.Engine.Projection.View.seedCharacteristicPT substitutes only into a
  -- Star).
  Spec.it s "a printed or characteristic-defining P/T reads only reserved slots" $ do
    ps <- S.allPrintings s corpus
    let offends card = not (Set.isSubsetOf (staticReadSlots card) reservedSlots)
        offenders = filter (anyFace offends . Printing.card) ps
    Spec.assertEqWith s "no card's static read names a slot nothing fills" (fmap (S.nameOf . Printing.card) offenders) []
    -- The sweep above would pass vacuously if staticReadSlots reported
    -- nothing at all, so Wood Elemental is named here, and Gutter Grime's Ooze
    -- for a read through a Count's Filter. The Ooze is a minted face, which the
    -- sweep leaves alone: a token's P/T may read the resolution creating it.
    woodElemental <- S.printingOf s registry "Wood Elemental"
    Spec.assertEqWith
      s
      "Wood Elemental's CDA reads the as-enters sacrifices"
      (staticReadSlots (S.combinedFace woodElemental))
      (Set.singleton Binding.sacrificedAsEntered)
    gutterGrime <- S.printingOf s registry "Gutter Grime"
    Spec.assertEqWith
      s
      "Gutter Grime's Ooze reads its granter in a Count's Filter"
      (foldMap staticReadSlots (mintedFaces (S.combinedFace gutterGrime)))
      (Set.singleton Binding.grantingPermanent)
  -- The sweep above passes VACUOUSLY: no committed card declares a reserved
  -- slot anywhere, so on its own it proves nothing about the lint. Proven
  -- here instead against hand-built offenders, in the posture the
  -- triggered-read self-test below uses -- never a card file, because a
  -- misauthored card must not be loadable -- one per ability carrier the
  -- sweep gained, each grafted onto a real card that has that kind of
  -- ability.
  --
  -- Each carrier is asserted TWICE: the sweep sees the offender, and
  -- Card.allTargetSlots -- the spell-modes-and-enchant view the five old
  -- cases filtered on -- does not. The second half is the regression guard:
  -- it is the hole itself, and it fails if the sweep is ever narrowed back.
  Spec.it s "the lint itself catches an ability that declares a reserved slot" $ do
    roaches <- S.printingOf s registry "Endless Cockroaches"
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    tidalWave <- S.printingOf s registry "Tidal Wave"
    let -- A one-mode, effectless modal declaring exactly one target slot.
        declaring slot =
          Mint.oneModeOf (Map.singleton slot (TargetSlot.required Pool.AnyTarget Nothing)) Seq.empty
        withTriggered slot card =
          card
            { Face.triggeredAbilities =
                [ Mint.triggerOf
                    (TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self))
                    Nothing
                    (declaring slot)
                ]
            }
        withActivated slot card =
          card {Face.activatedAbilities = fmap (\a -> a {ActivatedAbility.modal = declaring slot}) (Face.activatedAbilities card)}
        withDelayed slot card =
          card {Face.delayedAbilities = fmap (\t -> t {TriggeredAbility.modal = declaring slot}) (Face.delayedAbilities card)}
        catches slot graft printing =
          let face = graft slot (S.combinedFace printing)
           in (reservedDeclarations face, Map.member slot (Card.allTargetSlots face))
    Spec.assertEqWith
      s
      "CR 109.5 you declared on a triggered ability is caught, and the spell-modes view misses it"
      (catches Binding.you withTriggered roaches)
      (Set.singleton Binding.you, False)
    Spec.assertEqWith
      s
      "CR 113.7 self declared on an activated ability is caught, and the spell-modes view misses it"
      (catches Binding.triggerSource withActivated sorcerer)
      (Set.singleton Binding.triggerSource, False)
    Spec.assertEqWith
      s
      "CR 400.7e became declared on a delayed ability is caught, and the spell-modes view misses it"
      (catches Binding.became withDelayed tidalWave)
      (Set.singleton Binding.became, False)
    Spec.assertEqWith
      s
      "thoseKinds declared on a triggered ability is caught (#13905)"
      (catches Binding.thoseKinds withTriggered roaches)
      (Set.singleton Binding.thoseKinds, False)
    -- Not vacuous the other way either: the sweep reaches an ability's
    -- ORDINARY slots, which Card.allTargetSlots cannot see -- Prodigal
    -- Sorcerer's spell is a creature's empty mode, so its "target" is
    -- declared by its activated ability alone.
    let target = SlotName.MkSlotName (Text.pack "target")
    Spec.assertEqWith
      s
      "an activated ability's ordinary slot is in the sweep but not the spell-modes view"
      (Set.member target (declaredTargetSlots (S.combinedFace sorcerer)), Map.member target (Card.allTargetSlots (S.combinedFace sorcerer)))
      (True, False)
    Spec.assertEqWith
      s
      "and the three real cards declare no reserved slot"
      (fmap (reservedDeclarations . S.combinedFace) [roaches, sorcerer, tidalWave])
      [Set.empty, Set.empty, Set.empty]

basicLandSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
basicLandSpec s = Spec.describe s "BasicLand" $ do
  Spec.it s "CR 305.6 a Swamp's intrinsic ability is black mana" $
    Spec.assertEqWith
      s
      "black"
      (SubtypeEngine.subtypeMana Subtype.Swamp)
      (Just (ManaType.Colored Color.Black))
  Spec.it s "CR 305.6 a Forest's intrinsic ability is green mana" $
    Spec.assertEqWith
      s
      "green"
      (SubtypeEngine.subtypeMana Subtype.Forest)
      (Just (ManaType.Colored Color.Green))

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> DataRoot.DataRoot -> Registry.Registry IO -> [(FilePath, Either Text.Text Card.Type.Card)] -> [(Printing.Printing, [Surveyed])] -> n ()
spec s dataRoot registry corpus pool = Spec.describe s "Parun.Engine.Card" $ do
  cardSpec s
  basicLandSpec s
  splitBoxSpec s registry
  lintSpec dataRoot s registry corpus pool

-- CR 709.4 for the boxes CR 709.4b and CR 709.4c do not reach: power, toughness,
-- loyalty, defense, Alchemy's starting intensity, and the characteristic-defining
-- ability a printed star stands for. Every producer is synthetic, because no
-- printing carries any of them on a split half -- Scryfall `is:split (t:creature
-- or t:planeswalker or t:battle)` and `is:split pow=*`, 2026-09-02, and
-- `layout:split o:"intensity"`, 2026-10-19, no hit -- nor `is:split
-- is:permanent -t:room`, so the split printings that ARE permanents are Rooms,
-- which print no P/T box.
-- A printed split card with a creature half is what would refute that.
--
-- Every card but the twinned and rival pairs puts its box on the RIGHT half alone, which is
-- what makes those proofs rather than restatements: merge2 is a record UPDATE
-- over the left half, so a line that fell out of it -- or one written
-- `Face.power l` -- answers Nothing, and the permanent is a 0/0 (CR 208.5), a
-- planeswalker with no loyalty counters (CR 306.5b) or a battle with no defense
-- counters (CR 310.4b). Synthetic Twinned Colossus // Synthetic Twinned Titan
-- prints a P/T box on BOTH halves, each half defining one of the two boxes, which
-- is the pair CR 709.4c combines. Synthetic Rival Golem // Synthetic Rival Giant
-- has both halves print a toughness and both define power; the other rival pairs
-- print a loyalty, a defense and a starting intensity on both halves.
--
-- The precondition every case asserts on the board: the PERMANENT shows CR 709.4's
-- combined view and not CR 709.3b's single half. Naming the half is what casting
-- does (CR 709.3a), and the name is carried only while the spell is on the stack,
-- so a permanent that showed the cast half alone would read 3/4 here too and the
-- P/T assertion would prove nothing.
splitBoxSpec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> Registry.Registry IO -> n ()
splitBoxSpec s registry = Spec.describe s "SplitBox" $ do
  Spec.it s "CR 709.4 the combined view has the one half's printed power and toughness" $ do
    plains <- S.printingOf s registry "Plains"
    printing <- S.printingOf s registry "Synthetic Stone Sentinel"
    case castHalf plains printing "Synthetic Stone Sentinel" of
      (_, Nothing) -> Spec.assertFailure s "expected one nonland permanent"
      (after, Just oid) -> do
        Spec.assertEqWith s "the right half's 3/4" (S.powerToughnessOf oid after) (Just (3, 4))
        -- The precondition, after the behaviour: CR 709.4a's two names and CR
        -- 709.4c's two card types are what say this is the combined view.
        Spec.assertEqWith s "and it is the halves combined" (Set.toList (PC.cardTypes (Projection.project oid after))) [CardType.Creature, CardType.Instant]
        Spec.assertEqWith s "under both names" (Set.size (Projection.namesOf oid after)) 2
  Spec.it s "CR 709.4c the combined view keeps the one half's P/T-defining ability" $ do
    mountain <- S.printingOf s registry "Mountain"
    printing <- S.printingOf s registry "Synthetic Mirror Colossus"
    case castHalf mountain printing "Synthetic Mirror Colossus" of
      (_, Nothing) -> Spec.assertFailure s "expected one nonland permanent"
      (after, Just oid) -> do
        -- CR 604.3 / 208.2a: the star stands for "power and toughness are each
        -- equal to this object's mana value", and CR 709.4b makes that the
        -- COMBINED cost, {1}{U} plus {2}{R}. Five, so the CDA and the combined
        -- cost are both load bearing -- the right half alone reads three.
        Spec.assertEqWith s "the combined mana value, 2 + 3" (S.powerToughnessOf oid after) (Just (5, 5))
        Spec.assertEqWith s "and it is the halves combined" (Set.size (Projection.namesOf oid after)) 2
  Spec.it s "CR 709.4c the combined view keeps a P/T-defining ability from EACH half" $ do
    forest <- S.printingOf s registry "Forest"
    printing <- S.printingOf s registry "Synthetic Twinned Colossus"
    case castHalf forest printing "Synthetic Twinned Colossus" of
      (_, Nothing) -> Spec.assertFailure s "expected one nonland permanent"
      (after, Just oid) -> do
        -- CR 709.4c gives the combined card "each ability in the text box of each
        -- half", and these two define DISJOINT boxes: the left half's star is in
        -- its power box and counts the four Forests castHalf put out, the right
        -- half's is in its toughness box and counts the one creature on the
        -- battlefield -- itself. CR 604.3 lets each override the number the other
        -- half prints in that box, which is a 2 both times, so every one of the
        -- four readings is a different number. Keeping the left half's ability
        -- alone reads 4/2.
        Spec.assertEqWith s "the left half's power and the right half's toughness" (S.powerToughnessOf oid after) (Just (4, 1))
        Spec.assertEqWith s "and it is the halves combined" (Set.size (Projection.namesOf oid after)) 2
  -- docs/synthetic-readings/which-half-of-a-split-card-answers-for-a-box-both-halves-have.md:
  -- the halves print toughness 3 and 5, and define power by the four Forests
  -- and by the one creature. The left half answers each box, 4/3; summing the
  -- printed boxes reads 4/8, the right half's ability 1/3.
  Spec.it s "CR 709.4 the left half answers for a box both halves print or define" $ do
    forest <- S.printingOf s registry "Forest"
    printing <- S.printingOf s registry "Synthetic Rival Golem"
    case castHalf forest printing "Synthetic Rival Golem" of
      (_, Nothing) -> Spec.assertFailure s "expected one nonland permanent"
      (after, Just oid) -> do
        Spec.assertEqWith s "the left half's ability and printed toughness" (S.powerToughnessOf oid after) (Just (4, 3))
        Spec.assertEqWith s "and it is the halves combined" (Set.size (Projection.namesOf oid after)) 2
  -- The same entry for the boxes merge2 picks by firstJust. The RIGHT half is
  -- cast, so the half on the stack (CR 709.3b) is not the half that answers once
  -- the halves combine: loyalty 3 and 5 enter as 3, not 5 or 8.
  Spec.it s "CR 709.4 the left half answers for a loyalty both halves print" $ do
    forest <- S.printingOf s registry "Forest"
    printing <- S.printingOf s registry "Synthetic Rival Oath"
    case castHalf forest printing "Synthetic Rival Vow" of
      (_, Nothing) -> Spec.assertFailure s "expected one nonland permanent"
      (after, Just oid) -> do
        Spec.assertEqWith s "the left half's loyalty counters" (S.counterOf CounterKind.Loyalty oid after) 3
        Spec.assertEqWith s "and the projection carries the left half's number" (PC.loyalty (Projection.project oid after)) (Just (Loyalty.Literal 3))
        Spec.assertEqWith s "and it is the halves combined" (Set.size (Projection.namesOf oid after)) 2
  -- Defense 4 and 6, the right half cast: 4, not 6 or 10.
  Spec.it s "CR 709.4 the left half answers for a defense both halves print" $ do
    swamp <- S.printingOf s registry "Swamp"
    printing <- S.printingOf s registry "Synthetic Rival Front"
    case castHalf swamp printing "Synthetic Rival Line" of
      (_, Nothing) -> Spec.assertFailure s "expected one nonland permanent"
      (after, Just oid) -> do
        Spec.assertEqWith s "the left half's defense counters" (S.counterOf CounterKind.Defense oid after) 4
        Spec.assertEqWith s "and the projection carries the left half's number" (PC.defense (Projection.project oid after)) (Just (Defense.MkDefense 4))
        Spec.assertEqWith s "and it is the halves combined" (Set.size (Projection.namesOf oid after)) 2
  -- Starting intensity 1 and 2, read in hand: CR 709.4 combines the halves in
  -- every zone but the stack, where CR 709.3b leaves only the cast half's.
  Spec.it s "CR 709.4 the left half answers for a starting intensity both halves print" $ do
    mountain <- S.printingOf s registry "Mountain"
    printing <- S.printingOf s registry "Synthetic Rival Spark"
    let (gs, oid) = S.handOne printing (S.landsInPlay mountain 1)
    Spec.assertEqWith s "the left half's intensity" (PC.intensity (Projection.project oid gs)) (Just 1)
    Spec.assertEqWith s "and it is the halves combined" (Set.size (Projection.namesOf oid gs)) 2
  Spec.it s "CR 306.5b the combined view has the one half's printed loyalty" $ do
    forest <- S.printingOf s registry "Forest"
    printing <- S.printingOf s registry "Synthetic Warden Ascendant"
    case castHalf forest printing "Synthetic Warden Ascendant" of
      (_, Nothing) -> Spec.assertFailure s "expected one nonland permanent"
      (after, Just oid) -> do
        Spec.assertEqWith s "four loyalty counters" (S.counterOf CounterKind.Loyalty oid after) 4
        Spec.assertEqWith s "and the projection carries the printed number" (PC.loyalty (Projection.project oid after)) (Just (Loyalty.Literal 4))
        Spec.assertEqWith s "and it is the halves combined" (Set.size (Projection.namesOf oid after)) 2
  Spec.it s "CR 310.4b the combined view has the one half's printed defense" $ do
    swamp <- S.printingOf s registry "Swamp"
    printing <- S.printingOf s registry "Synthetic Border Skirmish"
    case castHalf swamp printing "Synthetic Border Skirmish" of
      (_, Nothing) -> Spec.assertFailure s "expected one nonland permanent"
      (after, Just oid) -> do
        Spec.assertEqWith s "five defense counters" (S.counterOf CounterKind.Defense oid after) 5
        Spec.assertEqWith s "and the projection carries the printed number" (PC.defense (Projection.project oid after)) (Just (Defense.MkDefense 5))
        Spec.assertEqWith s "and it is the halves combined" (Set.size (Projection.namesOf oid after)) 2

-- One named half of a split card cast from alice's hand and resolved, plus the
-- permanent that arrived -- a new object, since CR 400.7 mints one as the spell
-- moves. Four lands of one type, which pays every half these cases name.
--
-- Parun.Support.cast is not usable here: it goes through soleFaceName, which errors
-- on a card offering two castable halves precisely so a split card cannot silently
-- cast the wrong one.
castHalf :: Printing.Printing -> Printing.Printing -> String -> (GameState.GameState, Maybe ObjectId.ObjectId)
castHalf land printing half =
  let (gs, oid) = S.handOne printing (S.landsInPlay land 4)
      name = CardName.MkCardName (Text.pack half)
      cast = S.runPure S.identityAnswer gs (Cast.castSpell S.manaPerformer S.alice oid name Facing.FaceUp)
      after = S.runPure S.identityAnswer cast Stack.resolveTop
      nonLand o = not (Set.member CardType.Land (PC.cardTypes (Projection.project o after)))
   in ( after,
        case filter nonLand (Set.toList (GameState.battlefield after)) of
          [only] -> Just only
          _ -> Nothing
      )

-- The triggered ability an ArmDelayedTrigger carries (CR 603.7), as
-- Game.carriedDelayedAbility reads it.
carriedTrigger :: GrantedAbility.GrantedAbility Card.Type.Card -> [TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
carriedTrigger ability = case ability of
  GrantedAbility.Triggered triggered -> [triggered]
  _ -> []

-- Every Count a granted ability holds, whichever of CR 113.3's kinds it is.
grantedAbilityCounts :: GrantedAbility.GrantedAbility Card.Type.Card -> [Count.Type.Count Quantity.Type.Quantity]
grantedAbilityCounts = Const.getConst . Children.grantedAbilityChildren abilityCounts
