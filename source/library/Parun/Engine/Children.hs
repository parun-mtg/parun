{-# LANGUAGE Safe #-}

module Parun.Engine.Children where

import qualified Control.Monad as Monad
import qualified Data.Bitraversable as Bitraversable
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Binding as Binding.Engine
import qualified Parun.Types.AbilityAddsMana as AbilityAddsMana
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityWatch as AbilityWatch
import qualified Parun.Types.ActOnPermanents as ActOnPermanents
import qualified Parun.Types.ActedOn as ActedOn
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivateManaAbilities as ActivateManaAbilities
import qualified Parun.Types.ActivateWithoutPaying as ActivateWithoutPaying
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.ActivationProhibition as ActivationProhibition
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.ActivationScope as ActivationScope
import qualified Parun.Types.ActivationsThisTurn as ActivationsThisTurn
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.ActiveLaterPayment as ActiveLaterPayment
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.Actor as Actor
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.AfterObjectTurn as AfterObjectTurn
import qualified Parun.Types.Again as Again
import qualified Parun.Types.AgainstExiledPile as AgainstExiledPile
import qualified Parun.Types.AgainstLastCardExiledWith as AgainstLastCardExiledWith
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.AloneUnless as AloneUnless
import qualified Parun.Types.AlternativeCost as AlternativeCost
import qualified Parun.Types.AlternativeKeywordCost as AlternativeKeywordCost
import qualified Parun.Types.Amass as Amass
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AnchorPool as AnchorPool
import qualified Parun.Types.AnotherCounter as AnotherCounter
import qualified Parun.Types.Ante as Ante
import qualified Parun.Types.AnyNumberDiscard as AnyNumberDiscard
import qualified Parun.Types.AnyNumberMatching as AnyNumberMatching
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Arrange as Arrange
import qualified Parun.Types.ArrangedArrival as ArrangedArrival
import qualified Parun.Types.ArtistInitials as ArtistInitials
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.AttachAll as AttachAll
import qualified Parun.Types.AttachBound as AttachBound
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
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackedBy as AttackedBy
import qualified Parun.Types.AttackedSubject as AttackedSubject
import qualified Parun.Types.AttackedTrigger as AttackedTrigger
import qualified Parun.Types.AttackerTarget as AttackerTarget
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.Augment as Augment
import qualified Parun.Types.Backup as Backup
import qualified Parun.Types.BeamMeUp as BeamMeUp
import qualified Parun.Types.BearersTrigger as BearersTrigger
import qualified Parun.Types.BecomeCopy as BecomeCopy
import qualified Parun.Types.BecomesBlocked as BecomesBlocked
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.BecomesTargetedTrigger as BecomesTargetedTrigger
import qualified Parun.Types.Behold as Behold
import qualified Parun.Types.Bid as Bid
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.BindLeaders as BindLeaders
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BindPlayers as BindPlayers
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.Blight as Blight
import qualified Parun.Types.BlightCost as BlightCost
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.BlockPermission as BlockPermission
import qualified Parun.Types.BlockRequirement as BlockRequirement
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.Bolster as Bolster
import qualified Parun.Types.Boon as Boon
import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.CantAttackPlayer as CantAttackPlayer
import qualified Parun.Types.CantBeBlockedBy as CantBeBlockedBy
import qualified Parun.Types.CantBlockCreatures as CantBlockCreatures
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardAbilities as CardAbilities
import qualified Parun.Types.CardGuess as CardGuess
import qualified Parun.Types.CardTally as CardTally
import qualified Parun.Types.CardsFromHand as CardsFromHand
import qualified Parun.Types.CastFrom as CastFrom
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.CausingEntry as CausingEntry
import qualified Parun.Types.ChangeCommander as ChangeCommander
import qualified Parun.Types.ChangeTargets as ChangeTargets
import qualified Parun.Types.ChangeText as ChangeText
import qualified Parun.Types.CharacteristicGuess as CharacteristicGuess
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.ChoiceOfCounters as ChoiceOfCounters
import qualified Parun.Types.ChooseCardName as ChooseCardName
import qualified Parun.Types.ChooseCastSpell as ChooseCastSpell
import qualified Parun.Types.ChooseCounterKind as ChooseCounterKind
import qualified Parun.Types.ChooseDamageSource as ChooseDamageSource
import qualified Parun.Types.ChooseGroup as ChooseGroup
import qualified Parun.Types.ChooseInstead as ChooseInstead
import qualified Parun.Types.ChooseNewTargets as ChooseNewTargets
import qualified Parun.Types.ChooseNumber as ChooseNumber
import qualified Parun.Types.ChoosePawprints as ChoosePawprints
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.ChoosePlayerAtRandom as ChoosePlayerAtRandom
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.Chooser as Chooser
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.ChosenCounters as ChosenCounters
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Clash as Clash
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Cloak as Cloak
import qualified Parun.Types.CoinFlipTrigger as CoinFlipTrigger
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorAmong as ColorAmong
import qualified Parun.Types.ColorWording as ColorWording
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.Combine as Combine
import qualified Parun.Types.CommanderColors as CommanderColors
import qualified Parun.Types.CompanionCondition as CompanionCondition
import qualified Parun.Types.ComparedTo as ComparedTo
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.CompletedDungeon as CompletedDungeon
import qualified Parun.Types.ComputedLife as ComputedLife
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.ConjureEntry as ConjureEntry
import qualified Parun.Types.ConjurePart as ConjurePart
import qualified Parun.Types.Connive as Connive
import qualified Parun.Types.ControlPlayer as ControlPlayer
import qualified Parun.Types.ControlPlayerNext as ControlPlayerNext
import qualified Parun.Types.ControlSides as ControlSides
import qualified Parun.Types.ControlSlots as ControlSlots
import qualified Parun.Types.ControlSubject as ControlSubject
import qualified Parun.Types.ControlTrigger as ControlTrigger
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyChoice as CopyChoice
import qualified Parun.Types.CopyClause as CopyClause
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.CopyPowerToughness as CopyPowerToughness
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAddition as CostAddition
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostBasis as CostBasis
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostKeyword as CostKeyword
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.CostScale as CostScale
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.CouldProduce as CouldProduce
import qualified Parun.Types.Count as Count
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.CountedLoyalty as CountedLoyalty
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterDestination as CounterDestination
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterKindsFrom as CounterKindsFrom
import qualified Parun.Types.CounterLimit as CounterLimit
import qualified Parun.Types.CounterLinked as CounterLinked
import qualified Parun.Types.CounterLossR as CounterLossR
import qualified Parun.Types.CounterPattern as CounterPattern
import qualified Parun.Types.CounterProhibition as CounterProhibition
import qualified Parun.Types.CounterR as CounterR
import qualified Parun.Types.CounterRestriction as CounterRestriction
import qualified Parun.Types.CounterSubject as CounterSubject
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.CounteringR as CounteringR
import qualified Parun.Types.CounteringTrigger as CounteringTrigger
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.CountersInstead as CountersInstead
import qualified Parun.Types.CountersOnThis as CountersOnThis
import qualified Parun.Types.Craft as Craft
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.CreateEmblem as CreateEmblem
import qualified Parun.Types.CreatePart as CreatePart
import qualified Parun.Types.CrewRole as CrewRole
import qualified Parun.Types.CrewerTrigger as CrewerTrigger
import qualified Parun.Types.CrownHeld as CrownHeld
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.Cycling as Cycling
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.DamageSources as DamageSources
import qualified Parun.Types.DamageTally as DamageTally
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DamagedParty as DamagedParty
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DealtDamageTo as DealtDamageTo
import qualified Parun.Types.DeckChoice as DeckChoice
import qualified Parun.Types.DeckOption as DeckOption
import qualified Parun.Types.DeckOptions as DeckOptions
import qualified Parun.Types.DeckRule as DeckRule
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.DefinedX as DefinedX
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestroyedPermanents as DestroyedPermanents
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.Devotion as Devotion
import qualified Parun.Types.Devour as Devour
import qualified Parun.Types.DieRollR as DieRollR
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTally as DiscardTally
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.Discover as Discover
import qualified Parun.Types.Divide as Divide
import qualified Parun.Types.DoesNotUntapNext as DoesNotUntapNext
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.DrawCountR as DrawCountR
import qualified Parun.Types.DrawR as DrawR
import qualified Parun.Types.DrawRewrite as DrawRewrite
import qualified Parun.Types.DungeonRoom as DungeonRoom
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Earthbend as Earthbend
import qualified Parun.Types.Echo as Echo
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Emerge as Emerge
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntersWith as EntersWith
import qualified Parun.Types.EntriesTrigger as EntriesTrigger
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryBlock as EntryBlock
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryDivision as EntryDivision
import qualified Parun.Types.EntryFlip as EntryFlip
import qualified Parun.Types.EntryHost as EntryHost
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.EntryPrice as EntryPrice
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRestriction as EntryRestriction
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Equip as Equip
import qualified Parun.Types.EventExpiry as EventExpiry
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.ExchangeBlocks as ExchangeBlocks
import qualified Parun.Types.ExchangeCardZones as ExchangeCardZones
import qualified Parun.Types.ExchangeOwnership as ExchangeOwnership
import qualified Parun.Types.ExchangeSides as ExchangeSides
import qualified Parun.Types.ExchangeValues as ExchangeValues
import qualified Parun.Types.ExchangeZones as ExchangeZones
import qualified Parun.Types.ExchangedValue as ExchangedValue
import qualified Parun.Types.ExchangedZones as ExchangedZones
import qualified Parun.Types.Exert as Exert
import qualified Parun.Types.ExileCardsTotalling as ExileCardsTotalling
import qualified Parun.Types.ExileFromGraveyard as ExileFromGraveyard
import qualified Parun.Types.ExileHaunting as ExileHaunting
import qualified Parun.Types.ExileMaterials as ExileMaterials
import qualified Parun.Types.ExilePermanents as ExilePermanents
import qualified Parun.Types.ExileTopFromGraveyard as ExileTopFromGraveyard
import qualified Parun.Types.ExiledToGraveyard as ExiledToGraveyard
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ExploitTrigger as ExploitTrigger
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Fight as Fight
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FilterPerspective as FilterPerspective
import qualified Parun.Types.FlashPermission as FlashPermission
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
import qualified Parun.Types.FromAnywhere as FromAnywhere
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.FullText as FullText
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GameLossR as GameLossR
import qualified Parun.Types.GateX as GateX
import qualified Parun.Types.Gift as Gift
import qualified Parun.Types.GiveFromOutsideTheGame as GiveFromOutsideTheGame
import qualified Parun.Types.GrantCopyCast as GrantCopyCast
import qualified Parun.Types.GrantLookAtExiled as GrantLookAtExiled
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Grouping as Grouping
import qualified Parun.Types.Guess as Guess
import qualified Parun.Types.GuessSubject as GuessSubject
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.Held as Held
import qualified Parun.Types.HexproofExemption as HexproofExemption
import qualified Parun.Types.HistoryRead as HistoryRead
import qualified Parun.Types.HoldsBound as HoldsBound
import qualified Parun.Types.HostOfBound as HostOfBound
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Impending as Impending
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.InsteadCost as InsteadCost
import qualified Parun.Types.InstructionR as InstructionR
import qualified Parun.Types.InstructionRewrite as InstructionRewrite
import qualified Parun.Types.JoinAttack as JoinAttack
import qualified Parun.Types.JoinedAttack as JoinedAttack
import qualified Parun.Types.KeptNote as KeptNote
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.KeywordCostRestriction as KeywordCostRestriction
import qualified Parun.Types.KeywordCount as KeywordCount
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordRiderGrant as KeywordRiderGrant
import qualified Parun.Types.KeywordTally as KeywordTally
import qualified Parun.Types.KindsPut as KindsPut
import qualified Parun.Types.LandAllowance as LandAllowance
import qualified Parun.Types.LaterPayment as LaterPayment
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LentKeyword as LentKeyword
import qualified Parun.Types.LevelUp as LevelUp
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeExchange as LifeExchange
import qualified Parun.Types.LifeGainR as LifeGainR
import qualified Parun.Types.LifeGainRewrite as LifeGainRewrite
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossPattern as LifeLossPattern
import qualified Parun.Types.LifeLossR as LifeLossR
import qualified Parun.Types.LifeLossRewrite as LifeLossRewrite
import qualified Parun.Types.LifePerCounter as LifePerCounter
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.LimitUnless as LimitUnless
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.LoyaltyClause as LoyaltyClause
import qualified Parun.Types.LoyaltyGrant as LoyaltyGrant
import qualified Parun.Types.LoyaltyMeasure as LoyaltyMeasure
import qualified Parun.Types.MakeForetold as MakeForetold
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaCostOf as ManaCostOf
import qualified Parun.Types.ManaCostSource as ManaCostSource
import qualified Parun.Types.ManaCount as ManaCount
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaInstead as ManaInstead
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaR as ManaR
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaRider as ManaRider
import qualified Parun.Types.ManaRiderEffect as ManaRiderEffect
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaSubstitute as ManaSubstitute
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManifestDread as ManifestDread
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Meld as Meld
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.MillTally as MillTally
import qualified Parun.Types.MillTrigger as MillTrigger
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifiedRoll as ModifiedRoll
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MonarchTarget as MonarchTarget
import qualified Parun.Types.Morph as Morph
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.MoveCardsFromHand as MoveCardsFromHand
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.MoveMana as MoveMana
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.NameLikeness as NameLikeness
import qualified Parun.Types.NamedCopySource as NamedCopySource
import qualified Parun.Types.NewX as NewX
import qualified Parun.Types.NextDamageInstance as NextDamageInstance
import qualified Parun.Types.NextStepOf as NextStepOf
import qualified Parun.Types.NextWindowOf as NextWindowOf
import qualified Parun.Types.Ninjutsu as Ninjutsu
import qualified Parun.Types.NoteKind as NoteKind
import qualified Parun.Types.NoteReading as NoteReading
import qualified Parun.Types.NoteTally as NoteTally
import qualified Parun.Types.NumberGuess as NumberGuess
import qualified Parun.Types.ObjectCount as ObjectCount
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
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.OrElseLoop as OrElseLoop
import qualified Parun.Types.OrTapped as OrTapped
import qualified Parun.Types.OutsideOffer as OutsideOffer
import qualified Parun.Types.PaidCopies as PaidCopies
import qualified Parun.Types.PaidExpiry as PaidExpiry
import qualified Parun.Types.Pair as Pair
import qualified Parun.Types.PairedAction as PairedAction
import qualified Parun.Types.PayAny as PayAny
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayToEnter as PayToEnter
import qualified Parun.Types.PendingEntryEffect as PendingEntryEffect
import qualified Parun.Types.PendingReplacementEffect as PendingReplacementEffect
import qualified Parun.Types.PerCreature as PerCreature
import qualified Parun.Types.PerTarget as PerTarget
import qualified Parun.Types.Performance as Performance
import qualified Parun.Types.PerformerR as PerformerR
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermanentBecomesDesignated as PermanentBecomesDesignated
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.PermanentsDealDamageToPlayer as PermanentsDealDamageToPlayer
import qualified Parun.Types.PhaseOut as PhaseOut
import qualified Parun.Types.PhasePattern as PhasePattern
import qualified Parun.Types.PhaseR as PhaseR
import qualified Parun.Types.PhaseRewrite as PhaseRewrite
import qualified Parun.Types.PickedAct as PickedAct
import qualified Parun.Types.PlacesSticker as PlacesSticker
import qualified Parun.Types.Planeswalk as Planeswalk
import qualified Parun.Types.PlaneswalkR as PlaneswalkR
import qualified Parun.Types.PlaneswalkRewrite as PlaneswalkRewrite
import qualified Parun.Types.PlayAsCopy as PlayAsCopy
import qualified Parun.Types.PlaySubgame as PlaySubgame
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerCostAction as PlayerCostAction
import qualified Parun.Types.PlayerCounterTally as PlayerCounterTally
import qualified Parun.Types.PlayerCounters as PlayerCounters
import qualified Parun.Types.PlayerCountersPart as PlayerCountersPart
import qualified Parun.Types.PlayerDesignationTally as PlayerDesignationTally
import qualified Parun.Types.PlayerDrawsNthCard as PlayerDrawsNthCard
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerExpends as PlayerExpends
import qualified Parun.Types.PlayerIsDealtDamage as PlayerIsDealtDamage
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PlayersActCost as PlayersActCost
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.PlaysLand as PlaysLand
import qualified Parun.Types.PlotFromZone as PlotFromZone
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PregameExile as PregameExile
import qualified Parun.Types.PreventAllDamage as PreventAllDamage
import qualified Parun.Types.PreventNextDamage as PreventNextDamage
import qualified Parun.Types.Prevention as Prevention
import qualified Parun.Types.PreventionRider as PreventionRider
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.ProducedType as ProducedType
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.PutCounterOfEachKind as PutCounterOfEachKind
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersFrom as PutCountersFrom
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.PutSticker as PutSticker
import qualified Parun.Types.QualitiesHeld as QualitiesHeld
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.RandomCardInGraveyard as RandomCardInGraveyard
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RecipientRef as RecipientRef
import qualified Parun.Types.RedirectDamage as RedirectDamage
import qualified Parun.Types.Reinforce as Reinforce
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.RemoveCommanderDamage as RemoveCommanderDamage
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.RemoveFromCombat as RemoveFromCombat
import qualified Parun.Types.RemoveFromGame as RemoveFromGame
import qualified Parun.Types.RemovePlayerCounters as RemovePlayerCounters
import qualified Parun.Types.Repeat as Repeat
import qualified Parun.Types.RepeatIf as RepeatIf
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.RequireAttack as RequireAttack
import qualified Parun.Types.RequireBlock as RequireBlock
import qualified Parun.Types.ReselectAttack as ReselectAttack
import qualified Parun.Types.ReselectedAttack as ReselectedAttack
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.ReturnPermanents as ReturnPermanents
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.RevealAnyNumber as RevealAnyNumber
import qualified Parun.Types.RevealedThisWay as RevealedThisWay
import qualified Parun.Types.RollDie as RollDie
import qualified Parun.Types.RollExtreme as RollExtreme
import qualified Parun.Types.RollTotalsThisTurn as RollTotalsThisTurn
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.RulePermission as RulePermission
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.Scaling as Scaling
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchPortion as SearchPortion
import qualified Parun.Types.SecretNames as SecretNames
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
import qualified Parun.Types.SlotArity as SlotArity
import qualified Parun.Types.SlotChooser as SlotChooser
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SlotStep as SlotStep
import qualified Parun.Types.SourceAbilities as SourceAbilities
import qualified Parun.Types.SourceDealtDamage as SourceDealtDamage
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.SpecialAction as SpecialAction
import qualified Parun.Types.Specialize as Specialize
import qualified Parun.Types.SpecializeInto as SpecializeInto
import qualified Parun.Types.SpeedDecrease as SpeedDecrease
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.SpellTally as SpellTally
import qualified Parun.Types.SpendManaAsThough as SpendManaAsThough
import qualified Parun.Types.SpendScope as SpendScope
import qualified Parun.Types.Splice as Splice
import qualified Parun.Types.StartingHandSize as StartingHandSize
import qualified Parun.Types.StartingLifeTotal as StartingLifeTotal
import qualified Parun.Types.StateTrigger as StateTrigger
import qualified Parun.Types.StatedFlip as StatedFlip
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.StepOfControllerOf as StepOfControllerOf
import qualified Parun.Types.StepOrdinal as StepOrdinal
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeChoice as SubtypeChoice
import qualified Parun.Types.Surveil as Surveil
import qualified Parun.Types.Suspend as Suspend
import qualified Parun.Types.TakeExtraTurn as TakeExtraTurn
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TapForMana as TapForMana
import qualified Parun.Types.TapForTotalPower as TapForTotalPower
import qualified Parun.Types.TapPermanents as TapPermanents
import qualified Parun.Types.TappedForManaTrigger as TappedForManaTrigger
import qualified Parun.Types.TappedPermanent as TappedPermanent
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TargetedSubject as TargetedSubject
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.TokenPattern as TokenPattern
import qualified Parun.Types.TokenPlus as TokenPlus
import qualified Parun.Types.TokenR as TokenR
import qualified Parun.Types.TopOfGraveyard as TopOfGraveyard
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TopOfLibraryUntil as TopOfLibraryUntil
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.Transform as Transform
import qualified Parun.Types.TransformR as TransformR
import qualified Parun.Types.TransformRewrite as TransformRewrite
import qualified Parun.Types.TransformTrigger as TransformTrigger
import qualified Parun.Types.TriggerAbilityOf as TriggerAbilityOf
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnFaceDown as TurnFaceDown
import qualified Parun.Types.TurnOrdinal as TurnOrdinal
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.TurnUpR as TurnUpR
import qualified Parun.Types.TurnUpRewrite as TurnUpRewrite
import qualified Parun.Types.TurnedFaceUpTrigger as TurnedFaceUpTrigger
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger
import qualified Parun.Types.Undesignate as Undesignate
import qualified Parun.Types.Untap as Untap
import qualified Parun.Types.UntapHold as UntapHold
import qualified Parun.Types.UntapR as UntapR
import qualified Parun.Types.UntapRestriction as UntapRestriction
import qualified Parun.Types.UntapRewrite as UntapRewrite
import qualified Parun.Types.UntilPaid as UntilPaid
import qualified Parun.Types.UpToCasts as UpToCasts
import qualified Parun.Types.VanillaCreatureToken as VanillaCreatureToken
import qualified Parun.Types.Vote as Vote
import qualified Parun.Types.VoteChoices as VoteChoices
import qualified Parun.Types.VoteObjects as VoteObjects
import qualified Parun.Types.VotePlayers as VotePlayers
import qualified Parun.Types.VotesReceived as VotesReceived
import qualified Parun.Types.WaiveRule as WaiveRule
import qualified Parun.Types.Ward as Ward
import qualified Parun.Types.WatchedAbility as WatchedAbility
import qualified Parun.Types.WhenSpent as WhenSpent
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.While as While
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.XConfinement as XConfinement
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR
import qualified Parun.Types.ZonePermission as ZonePermission
import qualified Parun.Types.ZoneScope as ZoneScope

-- | One visitor per kind of child a DSL tree holds. The traversals below are
-- the ONE place that matches each constructor positionally, so a new
-- constructor or field is a build error there and nowhere else; a structural
-- walk is a traversal run with the visitors it has an opinion about, plus an
-- override arm for each constructor it answers itself.
data Children keyword f = MkChildren
  { -- | An operand of And, Or, Not or Unwritten, judged of the same candidate.
    connective :: Filter.Filter keyword -> f (Filter.Filter keyword),
    -- | A Filter a node nests, judged of some other object: a host, a target,
    -- a source, a counted permanent.
    nest :: Filter.Filter keyword -> f (Filter.Filter keyword),
    -- | A keyword a node holds, bare or inside a counter kind (CR 122.1b) or
    -- a designator.
    keyword :: keyword -> f keyword,
    -- | A slot name, with the arity its reader reads it at.
    slot :: SlotArity.SlotArity -> SlotName.SlotName -> f SlotName.SlotName,
    -- | An object named outright.
    object :: ObjectId.ObjectId -> f ObjectId.ObjectId,
    -- | A term of a calculation (CR 107.1), read against the same object.
    term :: Quantity.Quantity -> f Quantity.Quantity,
    -- | A count's per-member quantity, read against each member it reaches.
    member :: Quantity.Quantity -> f Quantity.Quantity,
    -- | A quantity read against some other object: a slot's, a linked card's.
    redirected :: Quantity.Quantity -> f Quantity.Quantity,
    -- | A count's scope, whole; scopeChildren visits a damage look-back's
    -- recipients through player and nest.
    scope :: Scope.Scope keyword -> f (Scope.Scope keyword),
    -- | A player reference, whole.
    player :: PlayerRef.PlayerRef -> f PlayerRef.PlayerRef,
    -- | A colour a node states as a colour word (CR 612.2): the mana symbols it
    -- looks for (CR 107.4), the mana spent it counts (CR 601.2h), the unspent
    -- mana it counts (CR 106.4).
    colorWord :: Color.Color -> f Color.Color,
    -- | A subtype a node states as a word (CR 612.2), outside any filter.
    subtypeWord :: Subtype.Subtype -> f Subtype.Subtype
  }

-- | Every child left as it is: the base a walk overrides.
leaves :: (Applicative f) => Children keyword f
leaves =
  MkChildren
    { connective = pure,
      nest = pure,
      keyword = pure,
      slot = const pure,
      object = pure,
      term = pure,
      member = pure,
      redirected = pure,
      scope = pure,
      player = pure,
      colorWord = pure,
      subtypeWord = pure
    }

-- | Every nested Filter, connective or nest alike, handed to one recursion.
descending :: (Applicative f) => (Filter.Filter keyword -> f (Filter.Filter keyword)) -> Children keyword f
descending recur = leaves {connective = recur, nest = recur}

-- | Every nested Quantity, term, member or redirected alike, handed to one
-- recursion.
descendingQuantities :: (Applicative f) => (Quantity.Quantity -> f Quantity.Quantity) -> Children keyword f
descendingQuantities recur = leaves {term = recur, member = recur, redirected = recur}

-- | A Filter's immediate children, each through its visitor.
filterChildren :: (Applicative f) => Children keyword f -> Filter.Filter keyword -> f (Filter.Filter keyword)
filterChildren children predicate = case predicate of
  Filter.HasCardType _ -> pure predicate
  Filter.HasSupertype _ -> pure predicate
  Filter.HasColor _ -> pure predicate
  Filter.Shares trait anchor -> fmap (Filter.Shares trait) (anchorChildren children anchor)
  Filter.HasSubtype _ -> pure predicate
  Filter.ProducesColorOf name -> fmap Filter.ProducesColorOf (slot children SlotArity.One name)
  Filter.CouldProduceTypeOf (ProducedType.OfType _) -> pure predicate
  Filter.CouldProduceTypeOf (ProducedType.OfSlot name) -> fmap (Filter.CouldProduceTypeOf . ProducedType.OfSlot) (slot children SlotArity.One name)
  Filter.HasName _ -> pure predicate
  Filter.HasNameOriginallyPrintedIn _ -> pure predicate
  Filter.NameContains _ _ -> pure predicate
  Filter.TextHasWord _ -> pure predicate
  Filter.NameAlliterates -> pure predicate
  Filter.NameHasChosenLetter _ -> pure predicate
  Filter.NameBeginsWithAny _ -> pure predicate
  Filter.HasKeyword k -> fmap Filter.HasKeyword (keyword children k)
  Filter.HasKeywordFamily _ -> pure predicate
  Filter.HasNamedAbility _ -> pure predicate
  Filter.HasEnchant _ -> pure predicate
  Filter.HasProtectionFrom _ -> pure predicate
  Filter.Measures measures -> fmap Filter.Measures (measuresChildren children measures)
  Filter.MeasureParity {} -> pure predicate
  Filter.ManaCostRepeatsSymbol -> pure predicate
  Filter.ManaCostHasSymbol kind -> fmap Filter.ManaCostHasSymbol (manaSymbolKindChildren (colorWord children) kind)
  Filter.HasNumeral _ -> pure predicate
  Filter.HasManaCost _ -> pure predicate
  -- ONE: a neighbor of the one player the slot binds.
  Filter.HeldBy holder (ControllerRelation.Neighbor neighbor (Just name)) -> fmap (Filter.HeldBy holder . ControllerRelation.Neighbor neighbor . Just) (slot children SlotArity.One name)
  Filter.HeldBy _ _ -> pure predicate
  Filter.ControllerIs _ -> pure predicate
  Filter.ControlledByRole _ -> pure predicate
  -- ONE: `matches` answers it off a slot naming exactly one player.
  Filter.HeldByBound holder name -> fmap (Filter.HeldByBound holder) (slot children SlotArity.One name)
  Filter.HeldByPlayer _ _ -> pure predicate
  Filter.HeldByRecipient _ -> pure predicate
  Filter.HeldByMatching holder f -> fmap (Filter.HeldByMatching holder) (nest children f)
  Filter.IsSource -> pure predicate
  Filter.BecameSource -> pure predicate
  Filter.PaidWithManaFromSource -> pure predicate
  Filter.IsObject oid -> fmap Filter.IsObject (object children oid)
  Filter.TargetsSource -> pure predicate
  Filter.TargetsOnlyOne f -> fmap Filter.TargetsOnlyOne (nest children f)
  Filter.TargetsMatching f -> fmap Filter.TargetsMatching (nest children f)
  Filter.TargetedBy f -> fmap Filter.TargetedBy (nest children f)
  Filter.WouldDestroy f -> fmap Filter.WouldDestroy (nest children f)
  Filter.TargetsPlayer _ -> pure predicate
  -- MANY: the whole bound set, so a group is every one of its members.
  Filter.IsBound name -> fmap Filter.IsBound (slot children SlotArity.Many name)
  Filter.AmountBound name -> fmap Filter.AmountBound (slot children SlotArity.Amount name)
  Filter.IsTarget -> pure predicate
  -- ONE: the slot holds the one spell or ability whose targets are asked of.
  Filter.CouldBeTargetedBy name -> fmap Filter.CouldBeTargetedBy (slot children SlotArity.One name)
  -- MANY: under a host hop, a group answers with every member's host's
  -- controller.
  Filter.ControllerRelatesToBound relation hop name -> fmap (Filter.ControllerRelatesToBound relation hop) (slot children SlotArity.Many name)
  Filter.HasChosenName _ -> pure predicate
  Filter.HasChosenColor anchor -> fmap Filter.HasChosenColor (traverse (anchorChildren children) anchor)
  Filter.Noted _ -> pure predicate
  Filter.HasChosenSubtype _ -> pure predicate
  Filter.HasChosenCardType _ -> pure predicate
  Filter.HasChosenPrinted _ -> pure predicate
  Filter.IsExiledWithSource _ -> pure predicate
  Filter.IsLastExiledWithSource -> pure predicate
  Filter.IsChosenObject -> pure predicate
  Filter.OfChosenPlayer -> pure predicate
  Filter.NameStartsLikeCarrierSticker -> pure predicate
  Filter.OfRelatedPlayer _ -> pure predicate
  Filter.OfSpecificPlayer _ -> pure predicate
  -- ONE: the one player the slot names, HeldByBound's reading.
  Filter.OfBoundPlayer name -> fmap Filter.OfBoundPlayer (slot children SlotArity.One name)
  -- ONE: HeldBy's neighbor above.
  Filter.IsPlayer (ControllerRelation.Neighbor neighbor (Just name)) -> fmap (Filter.IsPlayer . ControllerRelation.Neighbor neighbor . Just) (slot children SlotArity.One name)
  Filter.IsPlayer (ControllerRelation.InSlot name) -> fmap (Filter.IsPlayer . ControllerRelation.InSlot) (slot children SlotArity.One name)
  Filter.IsPlayer _ -> pure predicate
  Filter.IsPlayerInRole _ -> pure predicate
  -- ONE: the controller of the one object the slot names (CR 608.2h), read
  -- through Parun.Engine.Filter.soleInSlot.
  Filter.IsControllerOfBound name -> fmap Filter.IsControllerOfBound (slot children SlotArity.One name)
  Filter.Controls margin f -> fmap (Filter.Controls margin) (nest children f)
  Filter.CardsInZone zone margin f -> fmap (Filter.CardsInZone zone margin) (nest children f)
  Filter.HasLife _ -> pure predicate
  Filter.HasPlayerCounters {} -> pure predicate
  -- A nest rather than a connective: the same candidate, but under another "you".
  Filter.FromPerspective (FilterPerspective.OfBound name) f -> liftA2 (Filter.FromPerspective . FilterPerspective.OfBound) (slot children SlotArity.One name) (nest children f)
  Filter.FromPerspective whose@(FilterPerspective.OfHolder _) f -> fmap (Filter.FromPerspective whose) (nest children f)
  Filter.FromPerspective whose@(FilterPerspective.NamedBySource _) f -> fmap (Filter.FromPerspective whose) (nest children f)
  Filter.HoldsBoundAtLeast (HoldsBound.MkHoldsBound holder reading n name f) -> Filter.HoldsBoundAtLeast <$> liftA2 (HoldsBound.MkHoldsBound holder reading n) (slot children SlotArity.Many name) (nest children f)
  Filter.TappedForManaThisTurn f -> fmap Filter.TappedForManaThisTurn (nest children f)
  Filter.IsAttackedBy f -> fmap Filter.IsAttackedBy (nest children f)
  Filter.IsAttacking _ -> pure predicate
  -- ONE: an InSlot relation names the one player the slot binds.
  Filter.IsAttackingPlayer (ControllerRelation.InSlot name) -> fmap (Filter.IsAttackingPlayer . ControllerRelation.InSlot) (slot children SlotArity.One name)
  Filter.IsAttackingPlayer _ -> pure predicate
  Filter.IsAttackingPlaneswalker _ -> pure predicate
  Filter.IsAttackingBattle _ _ -> pure predicate
  -- MANY: `matches` asks whether any of the slot's players declared it.
  Filter.DeclaredAttackedThisCombat name -> fmap Filter.DeclaredAttackedThisCombat (traverse (slot children SlotArity.Many) name)
  Filter.IsBlocking f -> fmap Filter.IsBlocking (traverse (nest children) f)
  Filter.HasBlockStatus _ -> pure predicate
  Filter.DeclaredAttackerThisCombat -> pure predicate
  Filter.DeclaredBlockerThisCombat -> pure predicate
  Filter.HadToAttackThisCombat -> pure predicate
  Filter.IsGoaded -> pure predicate
  Filter.DeclaredThisTurn window role -> fmap (Filter.DeclaredThisTurn window) $ case role of
    DeclaredRole.Attacked kind defender attackingPlayer -> pure (DeclaredRole.Attacked kind defender attackingPlayer)
    DeclaredRole.Blocked partner -> fmap DeclaredRole.Blocked (traverse (nest children) partner)
    DeclaredRole.BlockedBy partner -> fmap DeclaredRole.BlockedBy (traverse (traverse (nest children)) partner)
    DeclaredRole.Enlisted -> pure DeclaredRole.Enlisted
  Filter.CouldAttackThisTurn -> pure predicate
  Filter.LeftLibraryThisTurn _ -> pure predicate
  Filter.CantPayKeywordCost _ -> pure predicate
  Filter.ActedOnThisTurn (ActedOn.MkActedOn action actor) -> fmap (Filter.ActedOnThisTurn . ActedOn.MkActedOn action) (actorChildren children actor)
  Filter.ConvokedSourceThisTurn -> pure predicate
  Filter.TappedToPaySourceThisTurn paying named -> Filter.TappedToPaySourceThisTurn paying <$> traverse (slot children SlotArity.Many) named
  Filter.DealtDamageThisTurn kind by excess n window -> fmap (\by' -> Filter.DealtDamageThisTurn kind by' excess n window) (traverse (nest children) by)
  Filter.LostLifeThisTurn -> pure predicate
  Filter.ActivatedThisTurn -> pure predicate
  Filter.ActedThisTurn _ -> pure predicate
  Filter.DealtDamageTo asked -> fmap Filter.DealtDamageTo (dealtDamageToChildren children asked)
  Filter.EnteredThisTurn _ -> pure predicate
  Filter.CountersMovedThisTurn motion kind -> fmap (Filter.CountersMovedThisTurn motion) (traverse (counterKindChildren children) kind)
  Filter.ControlledSinceTurnBegan -> pure predicate
  Filter.AttackedInControllersLastTurn -> pure predicate
  Filter.AttachedTo f -> fmap Filter.AttachedTo (nest children f)
  Filter.BeforeMove f -> fmap Filter.BeforeMove (nest children f)
  Filter.HasAttached f -> fmap Filter.HasAttached (nest children f)
  Filter.IsAttachedTo anchor -> fmap Filter.IsAttachedTo (anchorChildren children anchor)
  Filter.IsEvaluated -> pure predicate
  Filter.IsHostOfSource -> pure predicate
  Filter.LinkedToSource _ -> pure predicate
  Filter.CounterLinkedToSource moved -> fmap Filter.CounterLinkedToSource (counterLinkedChildren children moved)
  Filter.AttachedNoLaterThanSource -> pure predicate
  Filter.CanHostSubject -> pure predicate
  Filter.CanAttachToSubject -> pure predicate
  Filter.CanEnterBattlefield -> pure predicate
  Filter.HostOfSubjectHasCardType _ -> pure predicate
  Filter.IsToken -> pure predicate
  Filter.IsCard -> pure predicate
  Filter.IsCommander -> pure predicate
  Filter.IsUnCard -> pure predicate
  Filter.IsActivatedAbility criteria -> fmap Filter.IsActivatedAbility (activationCriteriaChildren children criteria)
  Filter.IsAbility -> pure predicate
  Filter.IsEmblem -> pure predicate
  Filter.FromSource f -> fmap Filter.FromSource (nest children f)
  Filter.IsTapped -> pure predicate
  Filter.IsFaceDown -> pure predicate
  Filter.RepresentedByCard side f -> fmap (Filter.RepresentedByCard side) (nest children f)
  Filter.IsExiledFaceDown -> pure predicate
  Filter.HasExileMark _ -> pure predicate
  Filter.Transformed -> pure predicate
  Filter.IsDoubleFaced -> pure predicate
  Filter.IsCombined -> pure predicate
  Filter.Printed _ -> pure predicate
  Filter.CreatesToken token -> fmap Filter.CreatesToken (traverse (nest children) token)
  Filter.IsRingBearer -> pure predicate
  Filter.IsPaired -> pure predicate
  Filter.IsHaunted -> pure predicate
  Filter.IsPairedWith anchor -> fmap Filter.IsPairedWith (anchorChildren children anchor)
  Filter.IsBlockPartnerOf anchor role -> fmap (\x -> Filter.IsBlockPartnerOf x role) (anchorChildren children anchor)
  Filter.BandmateOfSource -> pure predicate
  Filter.HasDesignation _ -> pure predicate
  Filter.OnSideOfSource _ -> pure predicate
  Filter.HasCounters comparison operand kind -> Filter.HasCounters comparison <$> operandChildren children operand <*> counterKindChildren children kind
  Filter.HasCountersOfAnyKind -> pure predicate
  Filter.HasSticker _ -> pure predicate
  Filter.Stickered -> pure predicate
  Filter.HasActivatedAbility _ _ -> pure predicate
  Filter.HasAbility _ -> pure predicate
  Filter.IsInZone _ -> pure predicate
  Filter.WasCastFrom _ -> pure predicate
  Filter.TagWasSpent _ -> pure predicate
  Filter.Paid designator -> fmap Filter.Paid (designatorChildren children designator)
  Filter.EnteredUsing designator -> fmap Filter.EnteredUsing (designatorChildren children designator)
  Filter.IsPrototyped -> pure predicate
  Filter.IsPreparedSpell -> pure predicate
  Filter.IsModal -> pure predicate
  Filter.WouldCounterSpell -> pure predicate
  Filter.HasInsetFrame _ -> pure predicate
  Filter.And fs -> fmap Filter.And (traverse (connective children) fs)
  Filter.Or fs -> fmap Filter.Or (traverse (connective children) fs)
  Filter.Not f -> fmap Filter.Not (connective children f)
  Filter.Unwritten f -> fmap Filter.Unwritten (connective children f)

-- | An anchor's children: its slot, read at MANY (the whole set it names), or
-- the Filter it nests and the slot its pool ranges over.
anchorChildren :: (Applicative f) => Children keyword f -> Anchor.Anchor (Filter.Filter keyword) -> f (Anchor.Anchor (Filter.Filter keyword))
anchorChildren children anchor = case anchor of
  Anchor.Bound held name -> fmap (Anchor.Bound held) (slot children SlotArity.Many name)
  Anchor.Evaluated -> pure anchor
  Anchor.Source -> pure anchor
  Anchor.AnyObject quantifier pool inclusion group -> Anchor.AnyObject quantifier <$> anchorPoolChildren children pool <*> pure inclusion <*> nest children group
  Anchor.YourCommander -> pure anchor
  Anchor.Host -> pure anchor
  Anchor.SpentMana -> pure anchor
  Anchor.Spliced name -> fmap Anchor.Spliced (slot children SlotArity.Many name)

-- | A group anchor's pool's children: the slot it ranges over, read at MANY.
anchorPoolChildren :: (Applicative f) => Children keyword f -> AnchorPool.AnchorPool -> f AnchorPool.AnchorPool
anchorPoolChildren children pool = case pool of
  AnchorPool.Permanents -> pure pool
  AnchorPool.ExiledCards -> pure pool
  AnchorPool.GraveyardCards -> pure pool
  AnchorPool.LibraryTops -> pure pool
  AnchorPool.LibraryCards -> pure pool
  AnchorPool.SpellsCastThisTurn -> pure pool
  AnchorPool.BoundAt name -> fmap AnchorPool.BoundAt (slot children SlotArity.Many name)

measuresChildren :: (Applicative f) => Children keyword f -> Measures.Measures -> f Measures.Measures
measuresChildren children measures = case measures of
  Measures.MkMeasures measure comparison operand -> fmap (Measures.MkMeasures measure comparison) (operandChildren children operand)

operandChildren :: (Applicative f) => Children keyword f -> Operand.Operand -> f Operand.Operand
operandChildren children operand = case operand of
  Operand.Literal _ -> pure operand
  Operand.OfSource _ -> pure operand
  Operand.OfSourceCounters _ -> pure operand
  Operand.Own _ -> pure operand
  -- ONE: CR 208.1's comparison wants one object's number, and
  -- Parun.Engine.Projection.framedBySlots declines a slot that names several.
  Operand.OfBound bound -> case bound of
    BoundMeasure.MkBoundMeasure name measure -> fmap (\renamed -> Operand.OfBound (BoundMeasure.MkBoundMeasure renamed measure)) (slot children SlotArity.One name)
  -- AMOUNT: the slot holds a number (Context's boundAmounts), never a recipient.
  Operand.AmountInSlot name -> fmap Operand.AmountInSlot (slot children SlotArity.Amount name)
  Operand.EnclosingAmount -> pure operand
  Operand.OfEachOtherCandidate _ -> pure operand
  Operand.Yours _ -> pure operand
  Operand.ChosenNumber -> pure operand
  Operand.ChosenYear -> pure operand

-- | A damage look-back's children: the slots its party and its dealer read,
-- at MANY (membership, IsBound's reading).
dealtDamageToChildren :: (Applicative f) => Children keyword f -> DealtDamageTo.DealtDamageTo -> f DealtDamageTo.DealtDamageTo
dealtDamageToChildren children asked = case asked of
  DealtDamageTo.MkDealtDamageTo party kind window dealer ->
    let partyChildren = case party of
          DamagedParty.InSlot name -> fmap DamagedParty.InSlot (slot children SlotArity.Many name)
          DamagedParty.Related _ -> pure party
          DamagedParty.Source -> pure party
          DamagedParty.Anyone -> pure party
          DamagedParty.HolderOfCandidate _ -> pure party
          DamagedParty.Another _ -> pure party
          DamagedParty.Candidate -> pure party
     in (\party' dealer' -> DealtDamageTo.MkDealtDamageTo party' kind window dealer') <$> partyChildren <*> actorChildren children dealer

-- | A relation atom's actor's children: the slot an InSlot actor reads, at MANY
-- (any object the slot binds).
actorChildren :: (Applicative f) => Children keyword f -> Actor.Actor -> f Actor.Actor
actorChildren children actor = case actor of
  Actor.InSlot name -> fmap Actor.InSlot (slot children SlotArity.Many name)
  Actor.Candidate -> pure actor
  Actor.Source -> pure actor

counterLinkedChildren :: (Applicative f) => Children keyword f -> CounterLinked.CounterLinked keyword -> f (CounterLinked.CounterLinked keyword)
counterLinkedChildren children moved = case moved of
  CounterLinked.PutWith kind -> fmap CounterLinked.PutWith (counterKindChildren children kind)
  CounterLinked.RemovedWith kind -> fmap CounterLinked.RemovedWith (counterKindChildren children kind)

-- | A counter kind's children: CR 122.1b's keyword.
counterKindChildren :: (Applicative f) => Children keyword f -> CounterKind.CounterKind keyword -> f (CounterKind.CounterKind keyword)
counterKindChildren children kind = case kind of
  CounterKind.Keyword k -> fmap CounterKind.Keyword (keyword children k)
  CounterKind.PlusOnePlusOne -> pure kind
  CounterKind.MinusOneMinusOne -> pure kind
  CounterKind.Loyalty -> pure kind
  CounterKind.Lore -> pure kind
  CounterKind.Defense -> pure kind
  CounterKind.Time -> pure kind
  CounterKind.Fade -> pure kind
  CounterKind.Age -> pure kind
  CounterKind.Shield -> pure kind
  CounterKind.Finality -> pure kind
  CounterKind.Stun -> pure kind
  CounterKind.Level -> pure kind
  CounterKind.Hone -> pure kind
  CounterKind.BasePowerToughness _ _ -> pure kind
  CounterKind.UnsafePowerToughness _ _ -> pure kind
  CounterKind.Named _ -> pure kind

designatorChildren :: (Applicative f) => Children keyword f -> KeywordDesignator.KeywordDesignator keyword -> f (KeywordDesignator.KeywordDesignator keyword)
designatorChildren children designator = case designator of
  KeywordDesignator.OfFamily _ -> pure designator
  KeywordDesignator.OfKeyword k -> fmap KeywordDesignator.OfKeyword (keyword children k)
  KeywordDesignator.Printed _ -> pure designator
  KeywordDesignator.OfInstance k n -> fmap (\renamed -> KeywordDesignator.OfInstance renamed n) (keyword children k)

-- | A mana type's colour, where it has one (CR 106.1b).
manaTypeChildren :: (Applicative f) => (Color.Color -> f Color.Color) -> ManaType.ManaType -> f ManaType.ManaType
manaTypeChildren onColorWord manaType = case manaType of
  ManaType.Colored color -> fmap ManaType.Colored (onColorWord color)
  ManaType.Colorless -> pure manaType

-- | The mana a clause speaks of, whose colour is always stated as a word
-- (Omnath, Locus of Mana's "green mana").
manaFilterChildren :: (Applicative f) => (Color.Color -> f Color.Color) -> ManaFilter.ManaFilter -> f ManaFilter.ManaFilter
manaFilterChildren onColorWord f = case f of
  ManaFilter.Any -> pure f
  ManaFilter.OfType manaType -> fmap ManaFilter.OfType (manaTypeChildren onColorWord manaType)
  ManaFilter.NotOfType manaType -> fmap ManaFilter.NotOfType (manaTypeChildren onColorWord manaType)
  -- A production tag is no colour word.
  ManaFilter.Produced _ -> pure f

-- | A mana type's colour, visited only where a word states it.
wordedManaTypeChildren :: (Applicative f) => (Color.Color -> f Color.Color) -> ColorWording.ColorWording -> ManaType.ManaType -> f ManaType.ManaType
wordedManaTypeChildren onColorWord wording manaType = case wording of
  ColorWording.Written -> manaTypeChildren onColorWord manaType
  ColorWording.Unwritten -> pure manaType

manaInsteadChildren :: (Applicative f) => (Color.Color -> f Color.Color) -> ManaInstead.ManaInstead -> f ManaInstead.ManaInstead
manaInsteadChildren onColorWord instead = case instead of
  ManaInstead.OfType manaType wording -> fmap (\visited -> ManaInstead.OfType visited wording) (wordedManaTypeChildren onColorWord wording manaType)
  ManaInstead.AnyColor -> pure instead
  ManaInstead.ChosenColor -> pure instead

manaSpentChildren :: (Applicative f) => (Color.Color -> f Color.Color) -> ManaSpent.ManaSpent -> f ManaSpent.ManaSpent
manaSpentChildren onColorWord spent = case spent of
  ManaSpent.Total -> pure spent
  ManaSpent.OfType manaType portion wording -> fmap (\visited -> ManaSpent.OfType visited portion wording) (wordedManaTypeChildren onColorWord wording manaType)
  ManaSpent.Colors -> pure spent
  ManaSpent.Tagged _ -> pure spent

-- | A kind of mana symbol, whose colour is stated as a word (Light from Within's
-- "each white mana symbol") unless the symbol itself is named, which is no word
-- (CR 612.2, Managorger Phoenix).
manaSymbolKindChildren :: (Applicative f) => (Color.Color -> f Color.Color) -> ManaSymbolKind.ManaSymbolKind -> f ManaSymbolKind.ManaSymbolKind
manaSymbolKindChildren onColorWord kind = case kind of
  ManaSymbolKind.VariableSymbol -> pure kind
  ManaSymbolKind.PlainSymbol _ -> pure kind
  ManaSymbolKind.PhyrexianSymbol -> pure kind
  ManaSymbolKind.HybridSymbol -> pure kind
  ManaSymbolKind.ColoredSymbol color -> fmap ManaSymbolKind.ColoredSymbol (traverse onColorWord color)

-- | A Quantity's immediate children, each through its visitor.
quantityChildren :: (Applicative f) => Children Keyword.Keyword f -> Quantity.Quantity -> f Quantity.Quantity
quantityChildren children quantity =
  let turnTallyChildren tally = case tally of
        TurnTally.CardsDiscarded (DiscardTally.MkDiscardTally way f which) -> fmap (\visited -> TurnTally.CardsDiscarded (DiscardTally.MkDiscardTally way visited which)) (nest children f)
        TurnTally.CardsDrawn _ -> pure tally
        TurnTally.ActionsDone _ -> pure tally
        TurnTally.DilemmasFaced -> pure tally
        TurnTally.CrimesCommitted -> pure tally
        TurnTally.PlanarDieRolls -> pure tally
        TurnTally.DiceRolled _ -> pure tally
        TurnTally.AttractionsVisited -> pure tally
        TurnTally.LandsPlayed _ -> pure tally
        TurnTally.CountersLost _ -> pure tally
        TurnTally.PermanentsTapped _ -> pure tally
        TurnTally.LifeGains -> pure tally
   in case quantity of
        Quantity.Literal _ -> pure quantity
        Quantity.Measure _ -> pure quantity
        Quantity.Intensity -> pure quantity
        Quantity.GenericMana -> pure quantity
        Quantity.ManaSymbolCount kind -> fmap Quantity.ManaSymbolCount (manaSymbolKindChildren (colorWord children) kind)
        -- AMOUNT, for each of the six: the slot's number (Binding.amountOf), its
        -- division (CR 601.2d), whether it is bound at all (CR 701.4b), or a tally,
        -- never one recipient, so none reaches Filter.soleInSlot.
        Quantity.InSlot name -> fmap Quantity.InSlot (slot children SlotArity.Amount name)
        Quantity.Share name -> fmap Quantity.Share (slot children SlotArity.Amount name)
        Quantity.WasBound name -> fmap Quantity.WasBound (slot children SlotArity.Amount name)
        Quantity.BoundCount name -> fmap Quantity.BoundCount (slot children SlotArity.Amount name)
        Quantity.UniqueVowelsOnSticker name -> fmap Quantity.UniqueVowelsOnSticker (slot children SlotArity.Amount name)
        Quantity.VotesReceived (VotesReceived.MkVotesReceived name ref) -> fmap Quantity.VotesReceived (VotesReceived.MkVotesReceived <$> slot children SlotArity.Amount name <*> player children ref)
        Quantity.LettersOnNameStickers _ -> pure quantity
        Quantity.LettersInName _ -> pure quantity
        Quantity.ComponentsNamed _ -> pure quantity
        Quantity.NameStickers _ -> pure quantity
        Quantity.PowerOfStickers -> pure quantity
        Quantity.ToughnessOfStickers -> pure quantity
        Quantity.Star -> pure quantity
        Quantity.Arithmetic arithmetic -> fmap Quantity.Arithmetic (traverse (term children) arithmetic)
        Quantity.AtMost atMost -> fmap Quantity.AtMost (traverse (term children) atMost)
        Quantity.Count c -> fmap Quantity.Count (countChildren children c)
        Quantity.ManaCount (ManaCount.MkManaCount ref manaFilter) -> fmap Quantity.ManaCount (ManaCount.MkManaCount <$> player children ref <*> manaFilterChildren (colorWord children) manaFilter)
        Quantity.LifeTotal ref -> fmap Quantity.LifeTotal (player children ref)
        Quantity.StartingLifeTotal (StartingLifeTotal.MkStartingLifeTotal ref start) -> fmap (\renamed -> Quantity.StartingLifeTotal (StartingLifeTotal.MkStartingLifeTotal renamed start)) (player children ref)
        Quantity.StartingDeckSize ref -> fmap Quantity.StartingDeckSize (player children ref)
        Quantity.MinimumDeckSize ref -> fmap Quantity.MinimumDeckSize (player children ref)
        Quantity.Speed ref -> fmap Quantity.Speed (player children ref)
        Quantity.IsMonarch (CrownHeld.MkCrownHeld crown ref moment) -> fmap (\renamed -> Quantity.IsMonarch (CrownHeld.MkCrownHeld crown renamed moment)) (player children ref)
        Quantity.Boons ref -> fmap Quantity.Boons (player children ref)
        Quantity.HasDaytime daytime -> pure (Quantity.HasDaytime daytime)
        Quantity.HasPlayerDesignation (PlayerDesignationTally.MkPlayerDesignationTally ref mark) -> fmap (\renamed -> Quantity.HasPlayerDesignation (PlayerDesignationTally.MkPlayerDesignationTally renamed mark)) (player children ref)
        Quantity.IsStartingPlayer ref -> fmap Quantity.IsStartingPlayer (player children ref)
        Quantity.PlayedWholePool ref -> fmap Quantity.PlayedWholePool (player children ref)
        Quantity.WasWayBehind ref -> fmap Quantity.WasWayBehind (player children ref)
        Quantity.NamedOutsideTheGame name ref -> fmap (Quantity.NamedOutsideTheGame name) (player children ref)
        Quantity.IsActivePlayer ref -> fmap Quantity.IsActivePlayer (player children ref)
        Quantity.TurnsBegun kind since ref -> fmap (Quantity.TurnsBegun kind since) (player children ref)
        Quantity.TurnIs _ -> pure quantity
        Quantity.Devotion (Devotion.MkDevotion ref colors) -> fmap (\renamed -> Quantity.Devotion (Devotion.MkDevotion renamed colors)) (player children ref)
        Quantity.PartySize ref -> fmap Quantity.PartySize (player children ref)
        Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally ref kind) -> fmap (\renamed -> Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally renamed kind)) (player children ref)
        Quantity.ObjectCounters kind -> fmap Quantity.ObjectCounters (counterKindChildren children kind)
        Quantity.ObjectCountersOfAnyKind -> pure quantity
        Quantity.CountersMovedThisTurn motion kind -> fmap (Quantity.CountersMovedThisTurn motion) (traverse (counterKindChildren children) kind)
        Quantity.HasDesignation _ -> pure quantity
        Quantity.DesignationValue _ -> pure quantity
        Quantity.StoredResultsOfSameValue -> pure quantity
        Quantity.ItsDieResult -> pure quantity
        Quantity.ClassLevel -> pure quantity
        Quantity.WasForetold -> pure quantity
        Quantity.TributeWasPaid -> pure quantity
        Quantity.TimesPaid designator -> fmap Quantity.TimesPaid (designatorChildren children designator)
        Quantity.CastUsing designator -> fmap Quantity.CastUsing (designatorChildren children designator)
        Quantity.TagWasSpent _ -> pure quantity
        Quantity.TagWasSpentOfOwnColor _ -> pure quantity
        Quantity.ChosenColorsItIs -> pure quantity
        Quantity.ChosenSubtypes -> pure quantity
        Quantity.ChosenNumber ordinal chooser -> fmap (Quantity.ChosenNumber ordinal) (traverse (player children) chooser)
        Quantity.NotedNumber reading -> case reading of
          NoteReading.Latest -> pure quantity
          NoteReading.TotalFor ref -> fmap (Quantity.NotedNumber . NoteReading.TotalFor) (player children ref)
          NoteReading.GreatestThisTurn -> pure quantity
        Quantity.Tracked place -> fmap Quantity.Tracked (Bitraversable.bitraverse (player children) (term children) place)
        Quantity.ManaSpent spent -> fmap Quantity.ManaSpent (manaSpentChildren (colorWord children) spent)
        Quantity.WasToken -> pure quantity
        Quantity.LaterPaymentsOffered -> pure quantity
        Quantity.WasAttacking _ -> pure quantity
        Quantity.WasBlocking _ -> pure quantity
        Quantity.WasBlockedThisTurn -> pure quantity
        Quantity.Convokers -> pure quantity
        Quantity.ControlGained window ref -> fmap (Quantity.ControlGained window) (player children ref)
        Quantity.PlayedBy ref -> fmap Quantity.PlayedBy (player children ref)
        Quantity.MotivatedBy ref -> fmap Quantity.MotivatedBy (player children ref)
        Quantity.OpponentsAttacked window ref -> fmap (Quantity.OpponentsAttacked window) (player children ref)
        Quantity.AttackersDeclaredThisTurn ref -> fmap Quantity.AttackersDeclaredThisTurn (player children ref)
        Quantity.AttackersDeclaredThisCombat -> pure quantity
        Quantity.DeclaredDuring during declarations ref -> fmap (Quantity.DeclaredDuring during declarations) (player children ref)
        Quantity.AttackersInTheirLastTurn attackers ref -> Quantity.AttackersInTheirLastTurn <$> player children attackers <*> player children ref
        -- CR 608.2i: a discard tally's filter is judged of each discarded card.
        Quantity.Tallied tally ref -> Quantity.Tallied <$> turnTallyChildren tally <*> player children ref
        Quantity.LifeChanged (LifeTally.MkLifeTally ref direction turn) -> fmap (\renamed -> Quantity.LifeChanged (LifeTally.MkLifeTally renamed direction turn)) (player children ref)
        Quantity.PlayersDealtDamage (DamageTally.MkDamageTally dealt turn) -> fmap (\renamed -> Quantity.PlayersDealtDamage (DamageTally.MkDamageTally renamed turn)) (dealtDamageChildren children dealt)
        Quantity.DamageDealtToPlayersThisTurn dealt -> fmap Quantity.DamageDealtToPlayersThisTurn (dealtDamageChildren children dealt)
        Quantity.DamageDealtThisTurn (ObjectDamage.MkObjectDamage direction by kind to extent excess) -> (\visited renamed -> Quantity.DamageDealtThisTurn (ObjectDamage.MkObjectDamage direction visited kind renamed extent excess)) <$> traverse (nest children) by <*> traverse (player children) to
        Quantity.SpellsCast (SpellTally.MkSpellTally ref turn) -> fmap (\renamed -> Quantity.SpellsCast (SpellTally.MkSpellTally renamed turn)) (player children ref)
        Quantity.TimesHappened _ -> pure quantity
        Quantity.ActivationsThisTurn (ActivationsThisTurn.MkActivationsThisTurn ref source criteria) -> fmap Quantity.ActivationsThisTurn (ActivationsThisTurn.MkActivationsThisTurn <$> player children ref <*> nest children source <*> activationCriteriaChildren children criteria)
        Quantity.RollTotalsThisTurn (RollTotalsThisTurn.MkRollTotalsThisTurn ref total) -> fmap Quantity.RollTotalsThisTurn (RollTotalsThisTurn.MkRollTotalsThisTurn <$> player children ref <*> term children total)
        Quantity.PermanentsDiedThisTurn -> pure quantity
        Quantity.MostSourcesOnStack -> pure quantity
        Quantity.DamagePreventedThisWay -> pure quantity
        Quantity.CardsExiledWithSource -> pure quantity
        Quantity.SpellsCastUsingThisTurn _ -> pure quantity
        Quantity.InstructedThisTurn _ -> pure quantity
        Quantity.PhasesBegunThisTurn _ -> pure quantity
        Quantity.SubgamesThisMatch -> pure quantity
        Quantity.Recorded record ref -> fmap (Quantity.Recorded record) (player children ref)
        Quantity.CommanderColors (CommanderColors.MkCommanderColors ref colors) -> fmap (\renamed -> Quantity.CommanderColors (CommanderColors.MkCommanderColors renamed colors)) (player children ref)
        Quantity.CompletedDungeon (CompletedDungeon.MkCompletedDungeon ref name) -> fmap (\renamed -> Quantity.CompletedDungeon (CompletedDungeon.MkCompletedDungeon renamed name)) (player children ref)
        Quantity.NoteTally (NoteTally.MkNoteTally ref list fold) -> fmap (\renamed -> Quantity.NoteTally (NoteTally.MkNoteTally renamed list fold)) (player children ref)
        Quantity.EnteredThisTurn -> pure quantity
        Quantity.PlaneswalkedTo ref -> fmap Quantity.PlaneswalkedTo (player children ref)
        Quantity.EnteredFrom from -> fmap Quantity.EnteredFrom (inZoneChildren children from)
        Quantity.WasCastFrom (CastFrom.MkCastFrom caster from ordinal) -> fmap Quantity.WasCastFrom (CastFrom.MkCastFrom <$> player children caster <*> traverse (inZoneChildren children) from <*> pure ordinal)
        Quantity.BlockersBeyond _ -> pure quantity
        -- ONE: the payload is read against the one object the slot names, through
        -- Filter.soleInSlot, which declines a slot naming several.
        Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot name inner) -> fmap Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot <$> slot children SlotArity.One name <*> redirected children inner)
        -- CR 607.2a's pile is a relation on the board, named by no slot.
        Quantity.AgainstExiledPile (AgainstExiledPile.MkAgainstExiledPile pile criterion inner) -> fmap Quantity.AgainstExiledPile (AgainstExiledPile.MkAgainstExiledPile pile <$> nest children criterion <*> redirected children inner)
        Quantity.AgainstLastCardExiledWith (AgainstLastCardExiledWith.MkAgainstLastCardExiledWith criterion inner) -> fmap Quantity.AgainstLastCardExiledWith (AgainstLastCardExiledWith.MkAgainstLastCardExiledWith <$> nest children criterion <*> redirected children inner)
        Quantity.StationMeasure -> pure quantity
        Quantity.ControllerGranted _ -> pure quantity
        Quantity.AsCast inner -> Quantity.AsCast <$> term children inner
        Quantity.AsLastIn zone inner -> Quantity.AsLastIn zone <$> redirected children inner

countChildren :: (Applicative f) => Children Keyword.Keyword f -> Count.Count Quantity.Quantity -> f (Count.Count Quantity.Quantity)
countChildren children c = case c of
  Count.MkCount over criterion aggregation -> Count.MkCount <$> scopeChildren (scope children) (player children) (nest children) over <*> nest children criterion <*> aggregationChildren children aggregation

-- | A scope, whole through visitScope, and a damage look-back's recipients
-- through visitPlayer and visitFilter, as a damage trigger's are;
-- visitScope's result keeps the recipients' visited values.
scopeChildren :: (Applicative f, Ord keyword) => (Scope.Scope keyword -> f (Scope.Scope keyword)) -> (PlayerRef.PlayerRef -> f PlayerRef.PlayerRef) -> (Filter.Filter keyword -> f (Filter.Filter keyword)) -> Scope.Scope keyword -> f (Scope.Scope keyword)
scopeChildren visitScope visitPlayer visitFilter over = case over of
  Scope.InHistory (EventShape.SourceDealtDamage dealt) ->
    let keep whole visited = case whole of
          Scope.InHistory (EventShape.SourceDealtDamage d) -> Scope.InHistory (EventShape.SourceDealtDamage d {SourceDealtDamage.recipients = visited})
          _ -> whole
     in keep <$> visitScope over <*> traverseSet (damageRecipientChildren visitPlayer visitFilter) (SourceDealtDamage.recipients dealt)
  _ -> visitScope over

aggregationChildren :: (Applicative f) => Children keyword f -> Aggregation.Aggregation Quantity.Quantity -> f (Aggregation.Aggregation Quantity.Quantity)
aggregationChildren children aggregation = case aggregation of
  Aggregation.Members -> pure aggregation
  Aggregation.Distinct _ -> pure aggregation
  Aggregation.MostSharing _ -> pure aggregation
  Aggregation.DistinctNames -> pure aggregation
  Aggregation.OneOfEach subtypes -> fmap Aggregation.OneOfEach (traverseSet (subtypeWord children) subtypes)
  Aggregation.Greatest q -> fmap Aggregation.Greatest (member children q)
  Aggregation.LongestRun q -> fmap Aggregation.LongestRun (member children q)
  Aggregation.Total q -> fmap Aggregation.Total (member children q)

dealtDamageChildren :: (Applicative f) => Children keyword f -> DealtDamage.DealtDamage PlayerRef.PlayerRef -> f (DealtDamage.DealtDamage PlayerRef.PlayerRef)
dealtDamageChildren children dealt = case dealt of
  DealtDamage.MkDealtDamage ref kind by -> fmap (\renamed -> DealtDamage.MkDealtDamage renamed kind by) (player children ref)

inZoneChildren :: (Applicative f) => Children keyword f -> InZone.InZone -> f InZone.InZone
inZoneChildren children from = case from of
  InZone.MkInZone zone ref -> fmap (InZone.MkInZone zone) (player children ref)

activationCriteriaChildren :: (Applicative f) => Children keyword f -> ActivationCriteria.ActivationCriteria keyword -> f (ActivationCriteria.ActivationCriteria keyword)
activationCriteriaChildren children criteria = case criteria of
  ActivationCriteria.MkActivationCriteria grantedBy whichKind whichLoyalty whichAbility whichCost thisAbility -> fmap (\renamed -> ActivationCriteria.MkActivationCriteria renamed whichKind whichLoyalty whichAbility whichCost thisAbility) (traverse (designatorChildren children) grantedBy)

-- | One visitor per kind of child an Effect holds. A payload is matched
-- positionally in effectChildren, or visited whole where its type has walks of
-- its own outside the effect.
data EffectChildren card ability f = MkEffectChildren
  { -- | A Filter a field holds, judged of the objects it describes.
    onFilter :: Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword),
    -- | A Quantity a field holds.
    onQuantity :: Quantity.Quantity -> f Quantity.Quantity,
    -- | A nested effect: a loop's body, a rider, a later payment's effects.
    onEffect :: Effect.Effect card ability -> f (Effect.Effect card ability),
    -- | An object reference, whole.
    onObjectRef :: ObjectRef.ObjectRef -> f ObjectRef.ObjectRef,
    -- | A player reference, whole.
    onPlayer :: PlayerRef.PlayerRef -> f PlayerRef.PlayerRef,
    -- | A slot name, defined or read.
    onSlot :: SlotName.SlotName -> f SlotName.SlotName,
    -- | A stated duration (CR 611.2a), whole.
    onDuration :: Duration.Duration -> f Duration.Duration,
    -- | A condition, whole.
    onCondition :: Condition.Condition -> f Condition.Condition,
    -- | A card this effect defines and prints: a token's, an emblem's.
    onCard :: card -> f card,
    -- | A card a conjure names by its Oracle reference (CR 108.1).
    onConjured :: card -> f card,
    -- | The combined back face a meld puts onto the battlefield (CR 713.1a).
    onMelded :: card -> f card,
    -- | An ability this effect quotes or grants.
    onAbility :: ability -> f ability,
    -- | A cost, whole.
    onCost :: Cost.Cost Keyword.Keyword -> f (Cost.Cost Keyword.Keyword),
    -- | A keyword named outright: the one an offered cast is offered by, or
    -- one whose counters are put.
    onKeyword :: Keyword.Keyword -> f Keyword.Keyword,
    -- | A counter kind (CR 122.1), whole.
    onCounterKind :: CounterKind.CounterKind Keyword.Keyword -> f (CounterKind.CounterKind Keyword.Keyword),
    -- | Which counters a removal takes, whole.
    onWhichCounters :: WhichCounters.WhichCounters Keyword.Keyword -> f (WhichCounters.WhichCounters Keyword.Keyword),
    -- | Which counters a move carries (CR 122.5), whole.
    onMovedKinds :: MovedKinds.MovedKinds -> f MovedKinds.MovedKinds,
    -- | How many counters a removal takes, whole.
    onRemovalCount :: RemovalCount.RemovalCount -> f RemovalCount.RemovalCount,
    -- | A continuous effect's modification (CR 611), whole.
    onModification :: Modification.Modification ability -> f (Modification.Modification ability),
    -- | A player- or rules-modifying effect, whole.
    onPlayerEffect :: PlayerEffect.PlayerEffect -> f PlayerEffect.PlayerEffect,
    -- | A floating replacement effect (CR 614), whole.
    onReplacement :: ReplacementEffect.ReplacementEffect card ability (Effect.Effect card ability) -> f (ReplacementEffect.ReplacementEffect card ability (Effect.Effect card ability)),
    -- | A loop member's payment gate, whole.
    onPayGate :: PayGate.PayGate -> f PayGate.PayGate,
    -- | What an entering permanent enters with (CR 614.1c), whole.
    onEntryRiders :: EntryRiders.EntryRiders Quantity.Quantity ability -> f (EntryRiders.EntryRiders Quantity.Quantity ability),
    -- | Where in a library a moved card goes (CR 401.4), whole.
    onPlacement :: LibraryPlacement.LibraryPlacement -> f LibraryPlacement.LibraryPlacement,
    -- | An exception to the copiable values (CR 707.9), whole, given
    -- `onQuantity` for the numbers it states.
    onCopyException :: (Quantity.Quantity -> f Quantity.Quantity) -> CopyException.CopyException Quantity.Quantity ability -> f (CopyException.CopyException Quantity.Quantity ability),
    -- | A face-down permanent's characteristics (CR 708.2), whole.
    onFaceDown :: FaceDownCharacteristics.FaceDownCharacteristics ability -> f (FaceDownCharacteristics.FaceDownCharacteristics ability),
    -- | A mana addition (CR 605), whole.
    onManaAddition :: ManaAddition.ManaAddition -> f ManaAddition.ManaAddition,
    -- | When a delayed trigger starts watching (CR 603.7a), whole.
    onOnset :: Onset.Onset -> f Onset.Onset,
    -- | How long a moved object stays moved, whole.
    onMoveDuration :: MoveDuration.MoveDuration -> f MoveDuration.MoveDuration,
    -- | Whose side of the board an attack restriction is aimed at, whole.
    onAimedPlayers :: AimedPlayers.AimedPlayers -> f AimedPlayers.AimedPlayers,
    -- | A choice of permanents (CR 608.2d), whole.
    onChosenPermanents :: ChosenPermanents.ChosenPermanents -> f ChosenPermanents.ChosenPermanents,
    -- | A subtype a choice of a quality lists (CR 205.3).
    onSubtype :: Subtype.Subtype -> f Subtype.Subtype,
    -- | A colour a choice of a quality lists (CR 105.1).
    onColor :: Color.Color -> f Color.Color,
    -- | The events the engine looks back over to apply the effect.
    onLooksBack :: HistoryRead.HistoryRead -> f ()
  }

affectedPlayersChildren :: (Applicative f) => (player -> f player') -> AffectedPlayers.AffectedPlayers player -> f (AffectedPlayers.AffectedPlayers player')
affectedPlayersChildren f affected = case affected of
  AffectedPlayers.Scoped playerScope -> pure (AffectedPlayers.Scoped playerScope)
  AffectedPlayers.Named named -> fmap AffectedPlayers.Named (f named)
  AffectedPlayers.AllBut named -> fmap AffectedPlayers.AllBut (f named)

effectLeaves :: (Applicative f) => EffectChildren card ability f
effectLeaves =
  MkEffectChildren
    { onFilter = pure,
      onQuantity = pure,
      onEffect = pure,
      onObjectRef = pure,
      onPlayer = pure,
      onSlot = pure,
      onDuration = pure,
      onCondition = pure,
      onCard = pure,
      onConjured = pure,
      onMelded = pure,
      onAbility = pure,
      onCost = pure,
      onKeyword = pure,
      onCounterKind = pure,
      onWhichCounters = pure,
      onMovedKinds = pure,
      onRemovalCount = pure,
      onModification = pure,
      onPlayerEffect = pure,
      onReplacement = pure,
      onPayGate = pure,
      onEntryRiders = pure,
      onPlacement = pure,
      onCopyException = \onCount -> copyExceptionChildren onCount copyLeaves,
      onFaceDown = pure,
      onManaAddition = pure,
      onOnset = pure,
      onMoveDuration = pure,
      onAimedPlayers = pure,
      onChosenPermanents = pure,
      onSubtype = pure,
      onColor = pure,
      onLooksBack = const (pure ())
    }

destroyedPermanentsChildren :: (Applicative f) => EffectChildren card ability f -> DestroyedPermanents.DestroyedPermanents -> f DestroyedPermanents.DestroyedPermanents
destroyedPermanentsChildren c permanents = case permanents of
  DestroyedPermanents.Destroyed named -> DestroyedPermanents.Destroyed <$> onSlot c named
  DestroyedPermanents.Died named -> DestroyedPermanents.Died <$> onSlot c named

-- | 'effectChildren' gathering a list, for 'listFaceChildren''s reason.
listEffectChildren :: EffectChildren card ability (Const.Const [a]) -> Effect.Effect card ability -> [a]
listEffectChildren c = Const.getConst . effectChildren c

effectDesignator :: (Applicative f) => EffectChildren card ability f -> KeywordDesignator.KeywordDesignator Keyword.Keyword -> f (KeywordDesignator.KeywordDesignator Keyword.Keyword)
effectDesignator c designator = case designator of
  KeywordDesignator.OfKeyword k -> KeywordDesignator.OfKeyword <$> onKeyword c k
  KeywordDesignator.OfInstance k n -> (\x -> KeywordDesignator.OfInstance x n) <$> onKeyword c k
  KeywordDesignator.OfFamily _ -> pure designator
  KeywordDesignator.Printed _ -> pure designator

-- | An Effect's immediate children, each through its visitor. A nested
-- effect is handed to onEffect and not descended here.
effectChildren :: (Applicative f) => EffectChildren card ability f -> Effect.Effect card ability -> f (Effect.Effect card ability)
{-# SPECIALIZE effectChildren :: EffectChildren card ability (Const.Const [a]) -> Effect.Effect card ability -> Const.Const [a] (Effect.Effect card ability) #-}
effectChildren c effect = case effect of
  Effect.DealDamage (DealDamage.MkDealDamage parts dealer dealers excess tally damaged excessTally unpreventable psychic) ->
    fmap Effect.DealDamage (DealDamage.MkDealDamage <$> traverse (damagePartChildren c) parts <*> traverse (onSlot c) dealer <*> traverse (onObjectRef c) dealers <*> pure excess <*> traverse (onSlot c) tally <*> traverse (onSlot c) damaged <*> traverse (onSlot c) excessTally <*> pure unpreventable <*> pure psychic)
  Effect.Fight (Fight.MkFight first second hop excessTally paired) -> fmap Effect.Fight (Fight.MkFight <$> onSlot c first <*> onSlot c second <*> pure hop <*> traverse (onSlot c) excessTally <*> pure paired)
  Effect.ModifyTarget (ModifyTarget.MkModifyTarget duration modification ref each) ->
    fmap Effect.ModifyTarget (ModifyTarget.MkModifyTarget <$> onDuration c duration <*> onModification c modification <*> onObjectRef c ref <*> traverse (onSlot c) each)
  Effect.ChangeText (ChangeText.MkChangeText families newWord named duration) -> fmap Effect.ChangeText (ChangeText.MkChangeText families newWord <$> onSlot c named <*> onDuration c duration)
  Effect.AddMana addition -> fmap Effect.AddMana (onManaAddition c addition)
  Effect.ActivateManaAbilities (ActivateManaAbilities.MkActivateManaAbilities who filter_ tapping) -> fmap Effect.ActivateManaAbilities (ActivateManaAbilities.MkActivateManaAbilities <$> onPlayer c who <*> onFilter c filter_ <*> pure tapping)
  Effect.ActivateWithoutPaying (ActivateWithoutPaying.MkActivateWithoutPaying cost filter_) -> fmap Effect.ActivateWithoutPaying (ActivateWithoutPaying.MkActivateWithoutPaying <$> onCost c cost <*> onFilter c filter_)
  Effect.MoveMana (MoveMana.MkMoveMana from to tally) -> fmap Effect.MoveMana (MoveMana.MkMoveMana <$> onPlayer c from <*> traverse (onPlayer c) to <*> traverse (onSlot c) tally)
  Effect.Search (Search.MkSearch searcher owner zones outside quantity filter_ descriptions upTo destination counters under subject named handSlot librarySlot differentIn exactly andOr portion selection total sharing) ->
    fmap
      Effect.Search
      ( Search.MkSearch
          <$> onPlayer c searcher
          <*> onPlayer c owner
          <*> pure zones
          <*> pure outside
          <*> traverse (onQuantity c) quantity
          <*> onFilter c filter_
          <*> traverse (onFilter c) descriptions
          <*> pure upTo
          <*> pure destination
          <*> fmap Map.fromList (traverse (\(kind, count) -> (,) <$> onCounterKind c kind <*> onQuantity c count) (Map.toList counters))
          <*> traverse (entryControllerChildren (onPlayer c) (onSlot c)) under
          <*> traverse (onSlot c) subject
          <*> traverse (onSlot c) named
          <*> traverse (onSlot c) handSlot
          <*> traverse (onSlot c) librarySlot
          <*> pure differentIn
          <*> pure exactly
          <*> pure andOr
          <*> traverse (searchPortionChildren c) portion
          <*> pure selection
          <*> traverse (\(TotalCap.MkTotalCap weight most) -> TotalCap.MkTotalCap <$> onQuantity c weight <*> onQuantity c most) total
          <*> pure sharing
      )
  Effect.ExileAllGraveyards -> pure effect
  Effect.RestartGame exempt -> fmap Effect.RestartGame (traverse (onObjectRef c) exempt)
  Effect.ControlPlayerNext (ControlPlayerNext.MkControlPlayerNext named during decider) -> fmap Effect.ControlPlayerNext (ControlPlayerNext.MkControlPlayerNext <$> onSlot c named <*> pure during <*> onPlayer c decider)
  Effect.ControlPlayerThisResolution (ControlPlayer.MkControlPlayer named landsOnly) -> fmap (\renamed -> Effect.ControlPlayerThisResolution (ControlPlayer.MkControlPlayer renamed landsOnly)) (onSlot c named)
  Effect.Destroy (Destroy.MkDestroy ref regenerability named buried permanents) ->
    fmap Effect.Destroy (Destroy.MkDestroy <$> onObjectRef c ref <*> pure regenerability <*> traverse (onSlot c) named <*> traverse (onSlot c) buried <*> traverse (destroyedPermanentsChildren c) permanents)
  Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect ref sacrificer sacrificed permanents) -> fmap Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect <$> onObjectRef c ref <*> pure sacrificer <*> traverse (onSlot c) sacrificed <*> traverse (onSlot c) permanents)
  Effect.Attach named -> fmap Effect.Attach (onSlot c named)
  Effect.AttachAsThoughCreature named -> fmap Effect.AttachAsThoughCreature (onSlot c named)
  Effect.AttachTarget attach -> fmap Effect.AttachTarget (attachTargetChildren c attach)
  Effect.AttachTargetToEach attach -> fmap Effect.AttachTargetToEach (attachTargetChildren c attach)
  Effect.AttachBound (AttachBound.MkAttachBound subject destination) -> fmap Effect.AttachBound (AttachBound.MkAttachBound <$> onSlot c subject <*> onSlot c destination)
  Effect.AttachAll (AttachAll.MkAttachAll subjects destination) -> fmap Effect.AttachAll (AttachAll.MkAttachAll <$> onObjectRef c subjects <*> onFilter c destination)
  Effect.Unattach ref -> fmap Effect.Unattach (onObjectRef c ref)
  Effect.Host ref -> fmap Effect.Host (onObjectRef c ref)
  Effect.MoveToZone (MoveToZone.MkMoveToZone ref zone riders named origin placement duration piling) ->
    fmap Effect.MoveToZone (MoveToZone.MkMoveToZone <$> onObjectRef c ref <*> pure zone <*> onEntryRiders c riders <*> traverse (onSlot c) named <*> pure origin <*> onPlacement c placement <*> traverse (onMoveDuration c) duration <*> pure piling)
  Effect.Draw (Draw.MkDraw who quantity named drawers counted among fromBottom) -> fmap Effect.Draw (Draw.MkDraw <$> onPlayer c who <*> onQuantity c quantity <*> traverse (onSlot c) named <*> traverse (onSlot c) drawers <*> traverse (onSlot c) counted <*> traverse (onSlot c) among <*> pure fromBottom)
  Effect.Mill (Mill.MkMill who quantity tally named) -> fmap Effect.Mill (Mill.MkMill <$> onPlayer c who <*> onQuantity c quantity <*> traverse (millTallyChildren c) tally <*> traverse (onSlot c) named)
  Effect.Reveal (Reveal.MkReveal ref named revealer) -> fmap Effect.Reveal (Reveal.MkReveal <$> onObjectRef c ref <*> traverse (onSlot c) named <*> traverse (onPlayer c) revealer)
  Effect.FromOutsideTheGame (FromOutsideTheGame.MkFromOutsideTheGame count upTo destination filter_ reveal differentIn pick sample exiledFaceDown selection sharing intoCommanderGames mSlot) ->
    (\rewritten named -> Effect.FromOutsideTheGame (FromOutsideTheGame.MkFromOutsideTheGame count upTo destination rewritten reveal differentIn pick sample exiledFaceDown selection sharing intoCommanderGames named)) <$> onFilter c filter_ <*> traverse (onSlot c) mSlot
  Effect.ExileThisSpell -> pure effect
  Effect.LookAt (LookAt.MkLookAt ref named looker) -> fmap Effect.LookAt (LookAt.MkLookAt <$> onObjectRef c ref <*> onSlot c named <*> onPlayer c looker)
  Effect.Arrange (Arrange.MkArrange ref chooser end named selection shuffler) -> fmap Effect.Arrange (Arrange.MkArrange <$> onObjectRef c ref <*> onPlayer c chooser <*> pure end <*> traverse (onSlot c) named <*> pure selection <*> traverse (onPlayer c) shuffler)
  Effect.Scry x -> fmap Effect.Scry (playerQuantityChildren c x)
  Effect.Surveil (Surveil.MkSurveil who quantity named) -> fmap Effect.Surveil (Surveil.MkSurveil <$> onPlayer c who <*> onQuantity c quantity <*> traverse (onSlot c) named)
  Effect.Fateseal x -> fmap Effect.Fateseal (playerQuantityChildren c x)
  Effect.Clash (Clash.MkClash named opponent winner card with) -> fmap Effect.Clash (Clash.MkClash <$> onSlot c named <*> traverse (onSlot c) opponent <*> traverse (onSlot c) winner <*> traverse (onSlot c) card <*> traverse (onPlayer c) with)
  Effect.AsYouCascade named -> fmap Effect.AsYouCascade (onSlot c named)
  Effect.Explore ref -> fmap Effect.Explore (onObjectRef c ref)
  Effect.Connive (Connive.MkConnive quantity ref) -> fmap Effect.Connive (Connive.MkConnive <$> onQuantity c quantity <*> onObjectRef c ref)
  Effect.SetX (SetX.MkSetX value ref) -> fmap Effect.SetX (SetX.MkSetX <$> newXChildren c value <*> onObjectRef c ref)
  Effect.Discard subject -> fmap Effect.Discard (discardChildren c subject)
  Effect.LoseLife (LifeLoss.MkLifeLoss who quantity cause tally) -> fmap Effect.LoseLife (LifeLoss.MkLifeLoss <$> onPlayer c who <*> onQuantity c quantity <*> pure cause <*> traverse (onSlot c) tally)
  Effect.GainLife x -> fmap Effect.GainLife (playerQuantityChildren c x)
  Effect.ExchangeLifeTotals (LifeExchange.MkLifeExchange sides tally) -> fmap Effect.ExchangeLifeTotals (LifeExchange.MkLifeExchange <$> exchangeSidesChildren c sides <*> traverse (onSlot c) tally)
  Effect.ExchangeValues (ExchangeValues.MkExchangeValues one other duration) ->
    fmap Effect.ExchangeValues (ExchangeValues.MkExchangeValues <$> exchangedValueChildren c one <*> exchangedValueChildren c other <*> onDuration c duration)
  Effect.ExchangeZones (ExchangeZones.MkExchangeZones who zones) -> fmap Effect.ExchangeZones (ExchangeZones.MkExchangeZones <$> onPlayer c who <*> exchangedZonesChildren c zones)
  Effect.ExchangeCardZones (ExchangeCardZones.MkExchangeCardZones one other inPlace) -> fmap Effect.ExchangeCardZones (ExchangeCardZones.MkExchangeCardZones <$> onObjectRef c one <*> onObjectRef c other <*> pure inPlace)
  Effect.SetOwner (SetOwner.MkSetOwner who ref) -> fmap Effect.SetOwner (SetOwner.MkSetOwner <$> onPlayer c who <*> onObjectRef c ref)
  Effect.ExchangeOwnership (ExchangeOwnership.MkExchangeOwnership one other) -> fmap Effect.ExchangeOwnership (ExchangeOwnership.MkExchangeOwnership <$> onObjectRef c one <*> onObjectRef c other)
  Effect.SetLifeTotal x -> fmap Effect.SetLifeTotal (playerQuantityChildren c x)
  Effect.LoseGame who -> fmap Effect.LoseGame (onPlayer c who)
  Effect.WinGame who -> fmap Effect.WinGame (onPlayer c who)
  Effect.ResetCommanderTax who -> fmap Effect.ResetCommanderTax (onPlayer c who)
  Effect.AddCompanions _ -> pure effect
  Effect.GiveFromOutsideTheGame (GiveFromOutsideTheGame.MkGiveFromOutsideTheGame filter_ recipient given) -> fmap Effect.GiveFromOutsideTheGame (GiveFromOutsideTheGame.MkGiveFromOutsideTheGame <$> onFilter c filter_ <*> onSlot c recipient <*> onSlot c given)
  Effect.BecomeStartingPlayer who -> fmap Effect.BecomeStartingPlayer (onPlayer c who)
  Effect.RemoveCommanderDamage (RemoveCommanderDamage.MkRemoveCommanderDamage commanders from) -> fmap Effect.RemoveCommanderDamage (RemoveCommanderDamage.MkRemoveCommanderDamage <$> onObjectRef c commanders <*> onPlayer c from)
  Effect.RemoveFromGame removal -> fmap Effect.RemoveFromGame $ case removal of
    RemoveFromGame.Objects ref -> fmap RemoveFromGame.Objects (onObjectRef c ref)
    RemoveFromGame.ChosenName -> pure removal
    RemoveFromGame.FromSideboard owner count -> fmap (\rewritten -> RemoveFromGame.FromSideboard rewritten count) (onPlayer c owner)
  Effect.DrawGame -> pure effect
  Effect.WinnerWinsMatch -> pure effect
  Effect.ReverseTurnOrder -> pure effect
  Effect.RedistributeLifeTotals -> pure effect
  Effect.IncreaseSpeed x -> fmap Effect.IncreaseSpeed (playerQuantityChildren c x)
  Effect.SetCoolness x -> fmap Effect.SetCoolness (playerQuantityChildren c x)
  Effect.DecreaseSpeed (SpeedDecrease.MkSpeedDecrease who quantity floor_) -> fmap Effect.DecreaseSpeed (SpeedDecrease.MkSpeedDecrease <$> onPlayer c who <*> onQuantity c quantity <*> pure floor_)
  Effect.Create (Create.MkCreate quantity card riders named creator linked investigate die lenders individually also madeUp commanding) ->
    fmap Effect.Create (Create.MkCreate <$> onQuantity c quantity <*> onCard c card <*> onEntryRiders c riders <*> traverse (onSlot c) named <*> onPlayer c creator <*> pure linked <*> pure investigate <*> traverse (\shown -> fmap (\r -> shown {ShownDie.result = r}) (onQuantity c (ShownDie.result shown))) die <*> traverse (onObjectRef c) lenders <*> pure individually <*> traverse (createPartChildren c) also <*> pure madeUp <*> pure commanding)
  Effect.Conjure (Conjure.MkConjure quantity cards selection drafted destination named conjurer owner also) ->
    fmap Effect.Conjure (Conjure.MkConjure <$> onQuantity c quantity <*> conjureCardsChildren c cards <*> pure selection <*> pure drafted <*> conjureDestinationChildren c destination <*> traverse (onSlot c) named <*> onPlayer c conjurer <*> traverse (onPlayer c) owner <*> traverse (\(ConjurePart.MkConjurePart n more) -> ConjurePart.MkConjurePart <$> onQuantity c n <*> conjureCardsChildren c more) also)
  Effect.CreateCopy (CreateCopy.MkCreateCopy quantity original riders named exceptions creator linked linkExiled zone) ->
    fmap Effect.CreateCopy (CreateCopy.MkCreateCopy <$> onQuantity c quantity <*> copyOriginalChildren c original <*> onEntryRiders c riders <*> traverse (onSlot c) named <*> traverse (onCopyException c (onQuantity c)) exceptions <*> onPlayer c creator <*> pure linked <*> traverse (onSlot c) linkExiled <*> pure zone)
  Effect.BecomeCopy (BecomeCopy.MkBecomeCopy original subject duration exceptions newTargets exchange) ->
    fmap Effect.BecomeCopy (BecomeCopy.MkBecomeCopy <$> copyOriginalChildren c original <*> onObjectRef c subject <*> traverse (onDuration c) duration <*> traverse (onCopyException c (onQuantity c)) exceptions <*> pure newTargets <*> pure exchange)
  Effect.CopyStackObject (CopyStackObject.MkCopyStackObject ref targets quantity copier exceptions named carrier chapter) ->
    fmap Effect.CopyStackObject (CopyStackObject.MkCopyStackObject <$> onObjectRef c ref <*> copyTargetsChildren c targets <*> onQuantity c quantity <*> onPlayer c copier <*> traverse (onCopyException c (onQuantity c)) exceptions <*> traverse (onSlot c) named <*> traverse (onObjectRef c) carrier <*> pure chapter)
  Effect.Replace (Replace.MkReplace duration uses origin condition replacement) ->
    fmap Effect.Replace (Replace.MkReplace <$> onDuration c duration <*> pure uses <*> pure origin <*> traverse (onCondition c) condition <*> onReplacement c replacement)
  Effect.SkipPhase (SkipPhase.MkSkipPhase who selector uses duration count) ->
    fmap Effect.SkipPhase (SkipPhase.MkSkipPhase <$> onPlayer c who <*> pure selector <*> pure uses <*> onDuration c duration <*> onQuantity c count)
  Effect.PreventNextDamage (PreventNextDamage.MkPreventNextDamage duration kind ref whatRecipient whoRecipient chosenSource whatSource quantity riders) ->
    fmap
      Effect.PreventNextDamage
      ( PreventNextDamage.MkPreventNextDamage
          <$> onDuration c duration
          <*> pure kind
          <*> traverse (onObjectRef c) ref
          <*> traverse (onFilter c) whatRecipient
          <*> pure whoRecipient
          <*> traverse (onFilter c) chosenSource
          <*> onFilter c whatSource
          <*> onQuantity c quantity
          <*> traverse (onEffect c) riders
      )
  Effect.LaterPayment (LaterPayment.MkLaterPayment duration cost payer effects uses) -> fmap Effect.LaterPayment (LaterPayment.MkLaterPayment <$> onDuration c duration <*> onCost c cost <*> onPlayer c payer <*> traverse (onEffect c) effects <*> pure uses)
  Effect.PreventAllDamage (PreventAllDamage.MkPreventAllDamage duration kind ref whatRecipient whoRecipient direction chosenSource whatSource riders riderObligation) ->
    fmap
      Effect.PreventAllDamage
      ( PreventAllDamage.MkPreventAllDamage
          <$> onDuration c duration
          <*> pure kind
          <*> traverse (onObjectRef c) ref
          <*> traverse (onFilter c) whatRecipient
          <*> pure whoRecipient
          <*> pure direction
          <*> traverse (onFilter c) chosenSource
          <*> onFilter c whatSource
          <*> traverse (onEffect c) riders
          <*> pure riderObligation
      )
  Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance duration kind ref whatRecipient whoRecipient direction chosenSource whatSource riders outcome) ->
    fmap
      Effect.NextDamageInstance
      ( NextDamageInstance.MkNextDamageInstance
          <$> onDuration c duration
          <*> pure kind
          <*> traverse (onObjectRef c) ref
          <*> traverse (onFilter c) whatRecipient
          <*> pure whoRecipient
          <*> pure direction
          <*> traverse (onFilter c) chosenSource
          <*> onFilter c whatSource
          <*> traverse (onEffect c) riders
          <*> pure outcome
      )
  Effect.RedirectDamage (RedirectDamage.MkRedirectDamage duration kind amount from whatRecipient whoRecipient to chosenSource uses whatSource direction optional) ->
    fmap
      Effect.RedirectDamage
      ( RedirectDamage.MkRedirectDamage
          <$> onDuration c duration
          <*> pure kind
          <*> traverse (onQuantity c) amount
          <*> traverse (onObjectRef c) from
          <*> traverse (onFilter c) whatRecipient
          <*> pure whoRecipient
          <*> traverse (onObjectRef c) to
          <*> traverse (onFilter c) chosenSource
          <*> pure uses
          <*> onFilter c whatSource
          <*> pure direction
          <*> pure optional
      )
  Effect.Counter (Counter.MkCounter ref named sources instead) ->
    fmap Effect.Counter (Counter.MkCounter <$> onObjectRef c ref <*> traverse (onSlot c) named <*> traverse (onSlot c) sources <*> traverse (counterDestinationChildren c) instead)
  Effect.PutCounters (PutCounters.MkPutCounters kind alternatives quantity ref totalAtMost placed putter also) ->
    fmap Effect.PutCounters (PutCounters.MkPutCounters <$> onCounterKind c kind <*> traverse (onCounterKind c) alternatives <*> onQuantity c quantity <*> onObjectRef c ref <*> pure totalAtMost <*> traverse (onSlot c) placed <*> traverse (onPlayer c) putter <*> traverse (putCountersPartChildren c) also)
  Effect.Divide (Divide.MkDivide quantity among chooser fewest named) -> fmap Effect.Divide (Divide.MkDivide <$> onQuantity c quantity <*> onObjectRef c among <*> onPlayer c chooser <*> onQuantity c fewest <*> onSlot c named)
  Effect.RemoveCounters (RemoveCounters.MkRemoveCounters kind quantity ref tally) ->
    fmap Effect.RemoveCounters (RemoveCounters.MkRemoveCounters <$> onCounterKind c kind <*> onQuantity c quantity <*> onObjectRef c ref <*> traverse (onSlot c) tally)
  Effect.RemoveCountersAmong (RemoveCountersAmong.MkRemoveCountersAmong count from kind tally removers) ->
    fmap Effect.RemoveCountersAmong (RemoveCountersAmong.MkRemoveCountersAmong <$> onRemovalCount c count <*> onObjectRef c from <*> onWhichCounters c kind <*> traverse (onSlot c) tally <*> traverse (onPlayer c) removers)
  Effect.MoveCounters (MoveCounters.MkMoveCounters from kinds named becoming to) ->
    fmap Effect.MoveCounters (MoveCounters.MkMoveCounters <$> onObjectRef c from <*> onMovedKinds c kinds <*> traverse (onSlot c) named <*> traverse (onCounterKind c) becoming <*> onObjectRef c to)
  Effect.PutCountersFrom (PutCountersFrom.MkPutCountersFrom from kind ref putter) ->
    fmap Effect.PutCountersFrom (PutCountersFrom.MkPutCountersFrom <$> onSlot c from <*> traverse (onCounterKind c) kind <*> onObjectRef c ref <*> traverse (onPlayer c) putter)
  Effect.PutCounterOfEachKind (PutCounterOfEachKind.MkPutCounterOfEachKind among kinds onlyLacking ref tally) ->
    let from = case among of
          CounterKindsFrom.KindsOn objects -> CounterKindsFrom.KindsOn <$> onObjectRef c objects
          CounterKindsFrom.KindsBound named -> CounterKindsFrom.KindsBound <$> onSlot c named
          CounterKindsFrom.KeywordsOn designator objects -> CounterKindsFrom.KeywordsOn <$> effectDesignator c designator <*> onObjectRef c objects
        put = case kinds of
          KindsPut.Every -> pure kinds
          KindsPut.MayEach alternatives -> KindsPut.MayEach <$> traverse (onCounterKind c) alternatives
          KindsPut.OneChosen -> pure kinds
     in fmap Effect.PutCounterOfEachKind (PutCounterOfEachKind.MkPutCounterOfEachKind <$> from <*> put <*> pure onlyLacking <*> onObjectRef c ref <*> traverse (onSlot c) tally)
  Effect.GainPlayerCounters (PlayerCounters.MkPlayerCounters who kind quantity also) ->
    fmap Effect.GainPlayerCounters (PlayerCounters.MkPlayerCounters <$> onPlayer c who <*> pure kind <*> onQuantity c quantity <*> traverse (playerCountersPartChildren c) also)
  Effect.RemovePlayerCounters (RemovePlayerCounters.MkRemovePlayerCounters who kind quantity tally) ->
    fmap Effect.RemovePlayerCounters (RemovePlayerCounters.MkRemovePlayerCounters <$> onPlayer c who <*> pure kind <*> onQuantity c quantity <*> traverse (onSlot c) tally)
  Effect.PayAny (PayAny.MkPayAny resource named linked payer upTo) -> fmap Effect.PayAny (PayAny.MkPayAny resource <$> onSlot c named <*> pure linked <*> onPlayer c payer <*> traverse (onQuantity c) upTo)
  Effect.ChooseNumber (ChooseNumber.MkChooseNumber named least upTo chooser selection) ->
    fmap Effect.ChooseNumber (ChooseNumber.MkChooseNumber <$> onSlot c named <*> pure least <*> traverse (onQuantity c) upTo <*> onPlayer c chooser <*> pure selection)
  Effect.ChooseCounterKind (ChooseCounterKind.MkChooseCounterKind named among chooser) ->
    fmap Effect.ChooseCounterKind (ChooseCounterKind.MkChooseCounterKind <$> onSlot c named <*> traverse (traverse (onCounterKind c)) among <*> onPlayer c chooser)
  Effect.BindAmount (BindAmount.MkBindAmount quantity named) -> fmap Effect.BindAmount (BindAmount.MkBindAmount <$> onQuantity c quantity <*> onSlot c named)
  Effect.BindPlayers (BindPlayers.MkBindPlayers who named) -> fmap Effect.BindPlayers (BindPlayers.MkBindPlayers <$> onPlayer c who <*> onSlot c named)
  Effect.BindObjects (BindObjects.MkBindObjects ref named act) -> fmap Effect.BindObjects (BindObjects.MkBindObjects <$> onObjectRef c ref <*> onSlot c named <*> traverse (pickedActChildren c) act)
  Effect.BindLeaders (BindLeaders.MkBindLeaders among measure named) -> fmap Effect.BindLeaders (BindLeaders.MkBindLeaders <$> onSlot c among <*> pure measure <*> onSlot c named)
  Effect.Tap (Tap.MkTap ref tapped tapper) -> fmap Effect.Tap (Tap.MkTap <$> onObjectRef c ref <*> traverse (onSlot c) tapped <*> traverse (onPlayer c) tapper)
  Effect.Untap (Untap.MkUntap ref untapper) -> fmap Effect.Untap (Untap.MkUntap <$> onObjectRef c ref <*> traverse (onPlayer c) untapper)
  Effect.Detain ref -> fmap Effect.Detain (onObjectRef c ref)
  Effect.Goad ref named -> Effect.Goad <$> onObjectRef c ref <*> traverse (onSlot c) named
  Effect.TriggerAbilityOf (TriggerAbilityOf.MkTriggerAbilityOf ref which) -> fmap (\named -> Effect.TriggerAbilityOf (TriggerAbilityOf.MkTriggerAbilityOf named which)) (onObjectRef c ref)
  Effect.ChooseSides ref -> fmap Effect.ChooseSides (onObjectRef c ref)
  Effect.Pair (Pair.MkPair ref partnerType) -> fmap Effect.Pair (Pair.MkPair <$> onObjectRef c ref <*> pure partnerType)
  Effect.DoesNotUntapNext (DoesNotUntapNext.MkDoesNotUntapNext ref steps) -> fmap (\rewritten -> Effect.DoesNotUntapNext (DoesNotUntapNext.MkDoesNotUntapNext rewritten steps)) (onObjectRef c ref)
  Effect.ReturnDuringNextUntap ref -> fmap Effect.ReturnDuringNextUntap (onObjectRef c ref)
  Effect.Transform (Transform.MkTransform ref into) -> fmap Effect.Transform (Transform.MkTransform <$> onObjectRef c ref <*> traverse (onCard c) into)
  Effect.Convert ref -> fmap Effect.Convert (onObjectRef c ref)
  Effect.Flip ref -> fmap Effect.Flip (onObjectRef c ref)
  Effect.Meld (Meld.MkMeld objects result riders) -> fmap Effect.Meld (Meld.MkMeld <$> onObjectRef c objects <*> traverse (onMelded c) result <*> onEntryRiders c riders)
  Effect.PhaseOut (PhaseOut.MkPhaseOut ref duration phased phasesIn phasingIn) -> fmap Effect.PhaseOut (PhaseOut.MkPhaseOut <$> onObjectRef c ref <*> traverse (onMoveDuration c) duration <*> traverse (onSlot c) phased <*> pure phasesIn <*> traverse (onFilter c) phasingIn)
  Effect.TurnFaceDown (TurnFaceDown.MkTurnFaceDown ref characteristics) -> fmap Effect.TurnFaceDown (TurnFaceDown.MkTurnFaceDown <$> onObjectRef c ref <*> onFaceDown c characteristics)
  Effect.TurnFaceUp ref -> fmap Effect.TurnFaceUp (onObjectRef c ref)
  Effect.RemoveFromCombat (RemoveFromCombat.MkRemoveFromCombat removed unblocking) -> fmap (\rewritten -> Effect.RemoveFromCombat (RemoveFromCombat.MkRemoveFromCombat rewritten unblocking)) (onObjectRef c removed)
  Effect.BecomesBlocked (BecomesBlocked.MkBecomesBlocked attackers by) -> fmap Effect.BecomesBlocked (BecomesBlocked.MkBecomesBlocked <$> onObjectRef c attackers <*> traverse (onSlot c) by)
  Effect.BlockAttacker ref -> fmap Effect.BlockAttacker (onObjectRef c ref)
  Effect.ReselectAttack (ReselectAttack.MkReselectAttack creature attacked) ->
    let onReselected reselected = case reselected of
          ReselectedAttack.Among kinds -> pure (ReselectedAttack.Among kinds)
          ReselectedAttack.ThatPlayer who -> ReselectedAttack.ThatPlayer <$> onPlayer c who
     in fmap Effect.ReselectAttack (ReselectAttack.MkReselectAttack <$> onObjectRef c creature <*> onReselected attacked)
  Effect.JoinAttack (JoinAttack.MkJoinAttack creature attacked) ->
    let onJoined joined = case joined of
          JoinedAttack.Alongside who -> JoinedAttack.Alongside <$> onPlayer c who
          JoinedAttack.ThatPlayer who -> JoinedAttack.ThatPlayer <$> onPlayer c who
     in fmap Effect.JoinAttack (JoinAttack.MkJoinAttack <$> onObjectRef c creature <*> onJoined attacked)
  Effect.SwitchBlockers named -> fmap Effect.SwitchBlockers (onSlot c named)
  Effect.ExchangeBlocks (ExchangeBlocks.MkExchangeBlocks first second) -> fmap Effect.ExchangeBlocks (ExchangeBlocks.MkExchangeBlocks <$> onSlot c first <*> onSlot c second)
  Effect.AddPhases _ -> pure effect
  Effect.AddStep _ -> pure effect
  Effect.EndTurn -> pure effect
  Effect.EndCombatPhase -> pure effect
  Effect.GainControl (GainControl.MkGainControl duration ref named to) -> fmap Effect.GainControl (GainControl.MkGainControl <$> onDuration c duration <*> onObjectRef c ref <*> traverse (onSlot c) named <*> onPlayer c to)
  Effect.ExchangeControl sides -> fmap Effect.ExchangeControl (controlSidesChildren c sides)
  Effect.ArmDelayedTrigger (ArmDelayedTrigger.MkArmDelayedTrigger name onset duration ability boon) ->
    fmap Effect.ArmDelayedTrigger (ArmDelayedTrigger.MkArmDelayedTrigger name <$> onOnset c onset <*> traverse (onDuration c) duration <*> traverse (onAbility c) ability <*> traverse (\b -> (\pid -> b {Boon.player = pid}) <$> onPlayer c (Boon.player b)) boon)
  Effect.AffectPlayers (AffectPlayers.MkAffectPlayers duration players playerEffect) ->
    fmap Effect.AffectPlayers (AffectPlayers.MkAffectPlayers <$> onDuration c duration <*> affectedPlayersChildren (onPlayer c) players <*> onPlayerEffect c playerEffect)
  Effect.RequireBlock (RequireBlock.MkRequireBlock duration blocker attacker arity) ->
    fmap Effect.RequireBlock (RequireBlock.MkRequireBlock <$> onDuration c duration <*> restrictedChildren c blocker <*> traverse (restrictedChildren c) attacker <*> pure arity)
  Effect.RequireAttack (RequireAttack.MkRequireAttack duration attacker defender) ->
    fmap Effect.RequireAttack (RequireAttack.MkRequireAttack <$> onDuration c duration <*> restrictedChildren c attacker <*> traverse (recipientRefChildren c) defender)
  Effect.Prohibit (Prohibit.MkProhibit what duration affected) -> fmap Effect.Prohibit (Prohibit.MkProhibit what <$> onDuration c duration <*> restrictedChildren c affected)
  Effect.ForbidAttack (ForbidAttack.MkForbidAttack duration affected aimedAt) ->
    fmap Effect.ForbidAttack (ForbidAttack.MkForbidAttack <$> onDuration c duration <*> restrictedChildren c affected <*> traverse (aimedAtChildren c) aimedAt)
  Effect.ForbidBeingBlocked (ForbidBeingBlocked.MkForbidBeingBlocked duration affected barred allowed) ->
    fmap Effect.ForbidBeingBlocked (ForbidBeingBlocked.MkForbidBeingBlocked <$> onDuration c duration <*> onFilter c affected <*> onFilter c barred <*> pure allowed)
  Effect.WaiveRule (WaiveRule.MkWaiveRule duration affected waives while) ->
    fmap Effect.WaiveRule (WaiveRule.MkWaiveRule <$> onDuration c duration <*> onFilter c affected <*> pure waives <*> traverse (onCondition c) while)
  Effect.CreateEmblem (CreateEmblem.MkCreateEmblem card who) -> fmap Effect.CreateEmblem (CreateEmblem.MkCreateEmblem <$> onCard c card <*> onPlayer c who)
  Effect.LoseEmblem ref -> fmap Effect.LoseEmblem (onObjectRef c ref)
  Effect.BecomeMonarch (Crowned.MkCrowned crown target) -> fmap (Effect.BecomeMonarch . Crowned.MkCrowned crown) (monarchTargetChildren c target)
  Effect.TakeTheInitiative _ -> pure effect
  Effect.BecomeProtector named -> fmap Effect.BecomeProtector (onSlot c named)
  Effect.Designate (Designate.MkDesignate designation named value) -> fmap Effect.Designate (Designate.MkDesignate designation <$> onSlot c named <*> traverse (onQuantity c) value)
  Effect.SetClassLevel (SetClassLevel.MkSetClassLevel level named) -> fmap (Effect.SetClassLevel . SetClassLevel.MkSetClassLevel level) (onSlot c named)
  Effect.Undesignate (Undesignate.MkUndesignate designation ref) -> fmap (Effect.Undesignate . Undesignate.MkUndesignate designation) (onObjectRef c ref)
  Effect.SetHalfLocked (SetHalfLocked.MkSetHalfLocked every locked named) -> fmap (Effect.SetHalfLocked . SetHalfLocked.MkSetHalfLocked every locked) (onObjectRef c named)
  Effect.CounterAndMark (PermanentActed.MkPermanentActed action permanent () () () ()) -> fmap (\p -> Effect.CounterAndMark (PermanentActed.MkPermanentActed action p () () () ())) (onSlot c permanent)
  Effect.Specialize (SpecializeInto.MkSpecializeInto ref form) -> fmap (\rewritten -> Effect.Specialize (SpecializeInto.MkSpecializeInto rewritten form)) (onObjectRef c ref)
  Effect.Combine (Combine.MkCombine card host origin as) -> fmap Effect.Combine (Combine.MkCombine <$> onObjectRef c card <*> onObjectRef c host <*> pure origin <*> pure as)
  Effect.Mentor named -> fmap Effect.Mentor (onSlot c named)
  Effect.Firebend addition -> fmap Effect.Firebend (onManaAddition c addition)
  Effect.Exploit -> pure effect
  Effect.GiveGift -> pure effect
  Effect.ItBecomes _ -> pure effect
  Effect.ExileHaunting (ExileHaunting.MkExileHaunting card host duration) -> fmap Effect.ExileHaunting (ExileHaunting.MkExileHaunting <$> onSlot c card <*> onSlot c host <*> traverse (onMoveDuration c) duration)
  Effect.PlaySubgame (PlaySubgame.MkPlaySubgame winner life onBattlefield) -> fmap (\named -> Effect.PlaySubgame (PlaySubgame.MkPlaySubgame named life onBattlefield)) (onSlot c winner)
  Effect.ChoosePlayer (ChoosePlayer.MkChoosePlayer pool who named excluding attaching linked secret chooser perspective) -> fmap Effect.ChoosePlayer (ChoosePlayer.MkChoosePlayer pool <$> traverse (onFilter c) who <*> onSlot c named <*> traverse (onSlot c) excluding <*> traverse (onSlot c) attaching <*> pure linked <*> pure secret <*> onPlayer c chooser <*> onPlayer c perspective)
  Effect.ChoosePlayerAtRandom (ChoosePlayerAtRandom.MkChoosePlayerAtRandom pool named excluding whose) -> fmap Effect.ChoosePlayerAtRandom (ChoosePlayerAtRandom.MkChoosePlayerAtRandom pool <$> onSlot c named <*> traverse (onPlayer c) excluding <*> traverse (onCondition c) whose)
  Effect.ChooseDamageSource (ChooseDamageSource.MkChooseDamageSource filter_ named) -> fmap Effect.ChooseDamageSource (ChooseDamageSource.MkChooseDamageSource <$> onFilter c filter_ <*> onSlot c named)
  Effect.ChooseCastSpell (ChooseCastSpell.MkChooseCastSpell filter_ caster cast) -> fmap Effect.ChooseCastSpell (ChooseCastSpell.MkChooseCastSpell <$> onFilter c filter_ <*> onSlot c caster <*> onSlot c cast) <* onLooksBack c HistoryRead.Casts
  Effect.ChoosePermanents (ChoosePermanents.MkChoosePermanents permanents named pileChooser rest linked act secret) ->
    fmap Effect.ChoosePermanents (ChoosePermanents.MkChoosePermanents <$> onChosenPermanents c permanents <*> onSlot c named <*> traverse (onPlayer c) pileChooser <*> traverse (onSlot c) rest <*> pure linked <*> traverse (pickedActChildren c) act <*> pure secret)
  Effect.ChooseGroup (ChooseGroup.MkChooseGroup among named about chooser selection) -> fmap Effect.ChooseGroup (ChooseGroup.MkChooseGroup <$> groupingChildren c among <*> onSlot c named <*> traverse (onObjectRef c) about <*> onPlayer c chooser <*> pure selection)
  Effect.RollDie (RollDie.MkRollDie sides count keep modifier reading named other roller extreme store emptying natural) ->
    fmap
      Effect.RollDie
      ( RollDie.MkRollDie sides
          <$> onQuantity c count
          <*> pure keep
          <*> traverse (onQuantity c) modifier
          <*> pure reading
          <*> onSlot c named
          <*> traverse (onSlot c) other
          <*> onPlayer c roller
          <*> traverse (\(RollExtreme.MkRollExtreme end players) -> RollExtreme.MkRollExtreme end <$> onSlot c players) extreme
          <*> traverse (onSlot c) store
          <*> pure emptying
          <*> traverse (onSlot c) natural
      )
  Effect.Rethrow -> pure effect
  Effect.RerollStoredResults named -> fmap Effect.RerollStoredResults (onSlot c named)
  Effect.FlipCoin (FlipCoin.MkFlipCoin count reading named misses flipper each) ->
    fmap Effect.FlipCoin (FlipCoin.MkFlipCoin <$> (case count of FlipCount.Coins coins -> FlipCount.Coins <$> onQuantity c coins; FlipCount.UntilLoss (FlipStop.AtLossOrCount coins) -> FlipCount.UntilLoss . FlipStop.AtLossOrCount <$> onQuantity c coins; FlipCount.UntilLoss stop -> pure (FlipCount.UntilLoss stop)) <*> pure reading <*> onSlot c named <*> traverse (onSlot c) misses <*> onPlayer c flipper <*> traverse (onObjectRef c) each)
  Effect.Guess (Guess.MkGuess subject guesser right) ->
    fmap
      Effect.Guess
      ( Guess.MkGuess
          <$> ( case subject of
                  GuessSubject.Cards (CardGuess.MkCardGuess cards over named proposition) ->
                    fmap GuessSubject.Cards (CardGuess.MkCardGuess <$> onObjectRef c cards <*> pure over <*> onSlot c named <*> onFilter c proposition)
                  GuessSubject.SecretNumber (NumberGuess.MkNumberGuess least most named) ->
                    fmap GuessSubject.SecretNumber (NumberGuess.MkNumberGuess least most <$> onSlot c named)
                  GuessSubject.Permanent among secret named -> GuessSubject.Permanent <$> onFilter c among <*> onSlot c secret <*> onSlot c named
                  GuessSubject.Names cards -> GuessSubject.Names <$> onObjectRef c cards
                  GuessSubject.Artist card -> GuessSubject.Artist <$> onObjectRef c card
                  GuessSubject.Characteristic (CharacteristicGuess.MkCharacteristicGuess card categories) -> fmap GuessSubject.Characteristic (CharacteristicGuess.MkCharacteristicGuess <$> onObjectRef c card <*> pure categories)
              )
          <*> onPlayer c guesser
          <*> onSlot c right
      )
  Effect.ExileHandThenDraw -> pure effect
  Effect.MarkTracker mark -> fmap Effect.MarkTracker (traverse (onQuantity c) mark)
  Effect.Note kind ->
    fmap
      Effect.Note
      ( case kind of
          NoteKind.ManaSpent -> pure kind
          NoteKind.Number quantity for -> NoteKind.Number <$> onQuantity c quantity <*> traverse (onPlayer c) for
          NoteKind.ArtistInitials (ArtistInitials.MkArtistInitials credited new) -> fmap NoteKind.ArtistInitials (ArtistInitials.MkArtistInitials <$> onSlot c credited <*> onSlot c new)
          NoteKind.InGame card note ->
            NoteKind.InGame card <$> case note of
              KeptNote.Number quantity -> KeptNote.Number <$> onQuantity c quantity
              KeptNote.ChosenName -> pure note
              KeptNote.CreatureTypeOf named -> KeptNote.CreatureTypeOf <$> onSlot c named
              KeptNote.TwoColors named -> KeptNote.TwoColors <$> traverse (onSlot c) named
              KeptNote.SecretNames (SecretNames.MkSecretNames count restriction) -> KeptNote.SecretNames . SecretNames.MkSecretNames count <$> onFilter c restriction
              KeptNote.RevealedNameOf named -> KeptNote.RevealedNameOf <$> onSlot c named
      )
  Effect.Proliferate targeted ->
    let onSlotStep (SlotStep.MkSlotStep named step) = (\y -> SlotStep.MkSlotStep y step) <$> onSlot c named
        anotherCounter x = case x of
          AnotherCounter.Proliferated bound -> AnotherCounter.Proliferated <$> onSlot c bound
          AnotherCounter.EachKind each -> AnotherCounter.EachKind <$> onSlotStep each
          AnotherCounter.ChosenKind chosen -> AnotherCounter.ChosenKind <$> onSlotStep chosen
     in fmap Effect.Proliferate (traverse anotherCounter targeted)
  Effect.ChooseCardName (ChooseCardName.MkChooseCardName who restriction among selection earlier likeness bound) ->
    let onLikeness x = case x of
          NameLikeness.SameManaCost ref -> NameLikeness.SameManaCost <$> onObjectRef c ref
          NameLikeness.SameManaValue ref -> NameLikeness.SameManaValue <$> onObjectRef c ref
     in fmap Effect.ChooseCardName (ChooseCardName.MkChooseCardName <$> onPlayer c who <*> onFilter c restriction <*> traverse (onSlot c) among <*> pure selection <*> pure earlier <*> traverse onLikeness likeness <*> traverse (onSlot c) bound)
  Effect.ChooseQuality (ChooseQuality.MkChooseQuality quality linked secret chooser among) -> fmap Effect.ChooseQuality (ChooseQuality.MkChooseQuality <$> chosenQualityChildren (onSubtype c) (onColor c) (onFilter c) quality <*> pure linked <*> pure secret <*> qualityChooserChildren (onPlayer c) chooser <*> traverse (\(QualitiesHeld.MkQualitiesHeld holding share) -> flip QualitiesHeld.MkQualitiesHeld share <$> onSlot c holding) among)
  Effect.Bolster (Bolster.MkBolster quantity named) -> fmap Effect.Bolster (Bolster.MkBolster <$> onQuantity c quantity <*> traverse (onSlot c) named)
  Effect.Adapt quantity -> fmap Effect.Adapt (onQuantity c quantity)
  Effect.Amass (Amass.MkAmass who quantity kind named) -> fmap Effect.Amass (Amass.MkAmass <$> onPlayer c who <*> onQuantity c quantity <*> pure kind <*> traverse (onSlot c) named)
  Effect.Blight (Blight.MkBlight who quantity named) -> fmap Effect.Blight (Blight.MkBlight <$> onPlayer c who <*> onQuantity c quantity <*> traverse (onSlot c) named)
  Effect.Earthbend (Earthbend.MkEarthbend quantity ref) -> fmap Effect.Earthbend (Earthbend.MkEarthbend <$> onQuantity c quantity <*> onObjectRef c ref)
  Effect.Airbend ref -> fmap Effect.Airbend (onObjectRef c ref)
  Effect.Assimilate ref -> fmap Effect.Assimilate (onObjectRef c ref)
  Effect.ResolveSpell ref -> fmap Effect.ResolveSpell (onObjectRef c ref)
  Effect.TemptWithTheRing -> pure effect
  Effect.OpenAttraction -> pure effect
  Effect.RollToVisit -> pure effect
  Effect.Assemble ref -> fmap Effect.Assemble (traverse (onObjectRef c) ref)
  Effect.Reassemble ref -> fmap Effect.Reassemble (onObjectRef c ref)
  Effect.Crank -> pure effect
  Effect.Planeswalk p -> fmap (\to -> Effect.Planeswalk p {Planeswalk.to = to}) (traverse (onObjectRef c) (Planeswalk.to p))
  Effect.ChaosEnsues ref -> fmap Effect.ChaosEnsues (traverse (onObjectRef c) ref)
  Effect.RollPlanarDie -> pure effect
  Effect.Abandon -> pure effect
  Effect.ResetModes -> pure effect
  Effect.SetInMotion ref -> fmap Effect.SetInMotion (onObjectRef c ref)
  Effect.ClaimPrize -> pure effect
  Effect.Forage -> pure effect
  Effect.Populate named -> fmap Effect.Populate (traverse (onSlot c) named)
  Effect.Learn -> pure effect
  Effect.TimeTravel -> pure effect
  Effect.HoldTurnEffect -> pure effect
  Effect.Recruit -> pure effect
  Effect.Discover (Discover.MkDiscover who quantity named) -> fmap Effect.Discover (Discover.MkDiscover <$> onPlayer c who <*> onQuantity c quantity <*> traverse (onSlot c) named)
  Effect.Cloak (Cloak.MkCloak who cards shuffled tapped named) -> fmap Effect.Cloak (Cloak.MkCloak <$> onPlayer c who <*> traverse (onObjectRef c) cards <*> pure shuffled <*> pure tapped <*> traverse (onSlot c) named)
  Effect.ManifestDread (ManifestDread.MkManifestDread who quantity named) -> fmap Effect.ManifestDread (ManifestDread.MkManifestDread <$> onPlayer c who <*> onQuantity c quantity <*> traverse (onSlot c) named)
  Effect.Venture _ -> pure effect
  Effect.PlayerSacrifices (PlayerSacrifices.MkPlayerSacrifices players who filter_ also quantity permanents buried selection) ->
    fmap Effect.PlayerSacrifices (PlayerSacrifices.MkPlayerSacrifices <$> onPlayer c players <*> traverse (onFilter c) who <*> onFilter c filter_ <*> traverse (onFilter c) also <*> onQuantity c quantity <*> traverse (onSlot c) permanents <*> traverse (onSlot c) buried <*> pure selection)
  Effect.Vote (Vote.MkVote starter choices secret upToOne) -> fmap Effect.Vote (Vote.MkVote <$> onPlayer c starter <*> voteChoicesChildren c choices <*> pure secret <*> pure upToOne)
  Effect.Bid (Bid.MkBid opening bidders highBid highBidder) -> fmap Effect.Bid (Bid.MkBid <$> onQuantity c opening <*> onPlayer c bidders <*> onSlot c highBid <*> onSlot c highBidder)
  Effect.TakeExtraTurn (TakeExtraTurn.MkTakeExtraTurn who skips count after) -> fmap Effect.TakeExtraTurn (TakeExtraTurn.MkTakeExtraTurn <$> onPlayer c who <*> pure skips <*> onQuantity c count <*> pure after)
  Effect.ShuffleIntoLibrary (ShuffleIntoLibrary.MkShuffleIntoLibrary library ref named) ->
    fmap Effect.ShuffleIntoLibrary (ShuffleIntoLibrary.MkShuffleIntoLibrary <$> traverse (onPlayer c) library <*> onObjectRef c ref <*> traverse (onSlot c) named)
  Effect.Ante (Ante.MkAnte who ref named) -> fmap Effect.Ante (Ante.MkAnte <$> onPlayer c who <*> onObjectRef c ref <*> traverse (onSlot c) named)
  Effect.PutSticker (PutSticker.MkPutSticker who ref kinds cap free bound optional from) ->
    fmap Effect.PutSticker (PutSticker.MkPutSticker <$> onPlayer c who <*> onObjectRef c ref <*> pure kinds <*> traverse (onQuantity c) cap <*> pure free <*> traverse (onSlot c) bound <*> pure optional <*> traverse (onObjectRef c) from)
  Effect.Shuffle who -> fmap Effect.Shuffle (onPlayer c who)
  Effect.OfferCast (OfferCast.MkOfferCast ref outside caster optionality verb offer repetition copied controlWhileResolving handingChoices targeting named) ->
    fmap
      Effect.OfferCast
      ( OfferCast.MkOfferCast
          <$> traverse (onObjectRef c) ref
          <*> traverse (outsideOfferChildren c) outside
          <*> onPlayer c caster
          <*> pure optionality
          <*> pure verb
          <*> castOfferChildren c offer
          <*> castRepetitionChildren c repetition
          <*> pure copied
          <*> pure controlWhileResolving
          <*> pure handingChoices
          <*> traverse (onObjectRef c) targeting
          <*> traverse (onSlot c) named
      )
  Effect.OfferNamedCopy (OfferNamedCopy.MkOfferNamedCopy names count offer payGate choice optionality) ->
    fmap Effect.OfferNamedCopy (OfferNamedCopy.MkOfferNamedCopy <$> namedCopySourceChildren c names <*> pure count <*> castOfferChildren c offer <*> traverse (onPayGate c) payGate <*> pure choice <*> pure optionality)
  Effect.OfferNotedCopy offer -> fmap Effect.OfferNotedCopy (castOfferChildren c offer)
  Effect.GrantCopyCast (GrantCopyCast.MkGrantCopyCast duration who spending recopy) ->
    fmap Effect.GrantCopyCast (GrantCopyCast.MkGrantCopyCast <$> onDuration c duration <*> onPlayer c who <*> pure spending <*> traverse (onCondition c) recopy)
  Effect.GrantPlayFromExile (GrantPlayFromExile.MkGrantPlayFromExile duration who ref spending alternativeCost condition verb increase increaseUnless landEnters spellEnters upTo keywords zone matching origin) ->
    fmap
      Effect.GrantPlayFromExile
      ( GrantPlayFromExile.MkGrantPlayFromExile
          <$> onDuration c duration
          <*> onPlayer c who
          <*> onObjectRef c ref
          <*> pure spending
          <*> pure alternativeCost
          <*> traverse (onCondition c) condition
          <*> pure verb
          <*> pure increase
          <*> traverse (onFilter c) increaseUnless
          <*> pure landEnters
          <*> pure spellEnters
          <*> pure upTo
          <*> traverse (onKeyword c) keywords
          <*> pure zone
          <*> onFilter c matching
          <*> pure origin
      )
  Effect.GrantLookAtExiled (GrantLookAtExiled.MkGrantLookAtExiled cards who followsExiler) ->
    fmap Effect.GrantLookAtExiled (GrantLookAtExiled.MkGrantLookAtExiled <$> onObjectRef c cards <*> onPlayer c who <*> pure followsExiler)
  Effect.MakePlotted ref -> fmap Effect.MakePlotted (onObjectRef c ref)
  Effect.ChangeCommander (ChangeCommander.MkChangeCommander objects change) -> fmap (\rewritten -> Effect.ChangeCommander (ChangeCommander.MkChangeCommander rewritten change)) (onObjectRef c objects)
  Effect.MakeForetold (MakeForetold.MkMakeForetold cards reducedBy) -> fmap (\rewritten -> Effect.MakeForetold (MakeForetold.MkMakeForetold rewritten reducedBy)) (onObjectRef c cards)
  Effect.MakeWarped ref -> fmap Effect.MakeWarped (onObjectRef c ref)
  Effect.ForEach (ForEach.MkForEach ref members named body individually payGate outcomes order) ->
    fmap Effect.ForEach (ForEach.MkForEach <$> onObjectRef c ref <*> pure members <*> onSlot c named <*> traverse (onEffect c) body <*> pure individually <*> traverse (onPayGate c) payGate <*> traverse (traverse (onEffect c)) outcomes <*> loopOrderChildren c order)
  Effect.ForEachNumber (ForEachNumber.MkForEachNumber upTo named body payGate individually) -> fmap Effect.ForEachNumber (ForEachNumber.MkForEachNumber <$> onQuantity c upTo <*> onSlot c named <*> traverse (onEffect c) body <*> traverse (onPayGate c) payGate <*> pure individually)
  Effect.Repeat (Repeat.MkRepeat again body ifDone gate otherChooser ifAgain payGate across) ->
    fmap Effect.Repeat (Repeat.MkRepeat <$> againChildren c again <*> traverse (onEffect c) body <*> traverse (onEffect c) ifDone <*> traverse (onCondition c) gate <*> traverse (onPlayer c) otherChooser <*> traverse (onEffect c) ifAgain <*> traverse (onPayGate c) payGate <*> traverseSet (onSlot c) across)
  Effect.RepeatIf (RepeatIf.MkRepeatIf process condition ifHolds across) -> fmap Effect.RepeatIf (RepeatIf.MkRepeatIf <$> traverse (onEffect c) process <*> onCondition c condition <*> traverse (onEffect c) ifHolds <*> traverseSet (onSlot c) across)
  Effect.Heal ref -> fmap Effect.Heal (onObjectRef c ref)
  Effect.ChooseNewTargets (ChooseNewTargets.MkChooseNewTargets objects chooser) -> fmap Effect.ChooseNewTargets (ChooseNewTargets.MkChooseNewTargets <$> onObjectRef c objects <*> onPlayer c chooser)
  Effect.ChangeTargets (ChangeTargets.MkChangeTargets objects count onto barred selection) -> fmap Effect.ChangeTargets (ChangeTargets.MkChangeTargets <$> onObjectRef c objects <*> pure count <*> traverse (recipientRefChildren c) onto <*> traverse (recipientRefChildren c) barred <*> pure selection)

-- | A damage clause's children: its recipients and its amount (CR 120.1).
damagePartChildren :: (Applicative f) => EffectChildren card ability f -> DamagePart.DamagePart -> f DamagePart.DamagePart
damagePartChildren c part = case part of
  DamagePart.MkDamagePart ref quantity -> DamagePart.MkDamagePart <$> onObjectRef c ref <*> onQuantity c quantity

createPartChildren :: (Applicative f) => EffectChildren card ability f -> CreatePart.CreatePart card -> f (CreatePart.CreatePart card)
createPartChildren c part = case part of
  CreatePart.MkCreatePart quantity card -> CreatePart.MkCreatePart <$> onQuantity c quantity <*> onCard c card

putCountersPartChildren :: (Applicative f) => EffectChildren card ability f -> PutCountersPart.PutCountersPart -> f PutCountersPart.PutCountersPart
putCountersPartChildren c part = case part of
  PutCountersPart.MkPutCountersPart kind alternatives quantity ref -> PutCountersPart.MkPutCountersPart <$> onCounterKind c kind <*> traverse (onCounterKind c) alternatives <*> onQuantity c quantity <*> onObjectRef c ref

playerCountersPartChildren :: (Applicative f) => EffectChildren card ability f -> PlayerCountersPart.PlayerCountersPart -> f PlayerCountersPart.PlayerCountersPart
playerCountersPartChildren c part = case part of
  PlayerCountersPart.MkPlayerCountersPart kind quantity -> fmap (PlayerCountersPart.MkPlayerCountersPart kind) (onQuantity c quantity)

attachTargetChildren :: (Applicative f) => EffectChildren card ability f -> AttachTarget.AttachTarget -> f AttachTarget.AttachTarget
attachTargetChildren c attach = case attach of
  AttachTarget.MkAttachTarget named filter_ -> AttachTarget.MkAttachTarget <$> onSlot c named <*> onFilter c filter_

millTallyChildren :: (Applicative f) => EffectChildren card ability f -> MillTally.MillTally -> f MillTally.MillTally
millTallyChildren c tally = case tally of
  MillTally.MkMillTally named filter_ -> MillTally.MkMillTally <$> onSlot c named <*> onFilter c filter_

againChildren :: (Applicative f) => EffectChildren card ability f -> Again.Again -> f Again.Again
againChildren c x = case x of
  Again.AskPlayer who -> Again.AskPlayer <$> onPlayer c who
  Again.MoreTimes quantity -> Again.MoreTimes <$> onQuantity c quantity

playerQuantityChildren :: (Applicative f) => EffectChildren card ability f -> PlayerQuantity.PlayerQuantity -> f PlayerQuantity.PlayerQuantity
playerQuantityChildren c x = case x of
  PlayerQuantity.MkPlayerQuantity who quantity -> PlayerQuantity.MkPlayerQuantity <$> onPlayer c who <*> onQuantity c quantity

-- | A discard's children (CR 701.9).
discardChildren :: (Applicative f) => EffectChildren card ability f -> Discard.Discard -> f Discard.Discard
discardChildren c subject = case subject of
  Discard.Counted (CountedDiscard.MkCountedDiscard who quantity discarded revealed) ->
    fmap Discard.Counted (CountedDiscard.MkCountedDiscard <$> onPlayer c who <*> onQuantity c quantity <*> traverse (onSlot c) discarded <*> pure revealed)
  Discard.These (TheseDiscard.MkTheseDiscard cards discarded) -> fmap Discard.These (TheseDiscard.MkTheseDiscard <$> onObjectRef c cards <*> traverse (onSlot c) discarded)
  Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard who (AnyNumberMatching.MkAnyNumberMatching filter_ atMost) discarded) ->
    fmap Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard <$> onPlayer c who <*> (AnyNumberMatching.MkAnyNumberMatching <$> onFilter c filter_ <*> traverse (onQuantity c) atMost) <*> traverse (onSlot c) discarded)

-- | A life exchange's sides: the slot naming them (CR 701.12c).
exchangeSidesChildren :: (Applicative f) => EffectChildren card ability f -> ExchangeSides.ExchangeSides -> f ExchangeSides.ExchangeSides
exchangeSidesChildren c sides = case sides of
  ExchangeSides.WithController named -> fmap ExchangeSides.WithController (onSlot c named)
  ExchangeSides.BetweenTargets named -> fmap ExchangeSides.BetweenTargets (onSlot c named)

-- | An exchanged value's children: the player or the creature it is read off
-- (CR 701.12g).
exchangedValueChildren :: (Applicative f) => EffectChildren card ability f -> ExchangedValue.ExchangedValue -> f ExchangedValue.ExchangedValue
exchangedValueChildren c value = case value of
  ExchangedValue.LifeTotal who -> fmap ExchangedValue.LifeTotal (onPlayer c who)
  ExchangedValue.Power ref -> fmap ExchangedValue.Power (onObjectRef c ref)
  ExchangedValue.BasePower ref -> fmap ExchangedValue.BasePower (onObjectRef c ref)
  ExchangedValue.Toughness ref -> fmap ExchangedValue.Toughness (onObjectRef c ref)

conjureCardsChildren :: (Applicative f) => EffectChildren card ability f -> ConjureCards.ConjureCards card -> f (ConjureCards.ConjureCards card)
conjureCardsChildren c cards = case cards of
  ConjureCards.Written written -> fmap ConjureCards.Written (traverse (onConjured c) written)
  ConjureCards.Duplicate ref -> fmap ConjureCards.Duplicate (onObjectRef c ref)
  ConjureCards.Reference from -> fmap ConjureCards.Reference (fromReferenceChildren c from)

-- | Where a conjure puts its card: the host it enters attached to (CR 303.4i),
-- by the slot visit, and the counters it enters with (CR 122.6a).
conjureDestinationChildren :: (Applicative f) => EffectChildren card ability f -> ConjureDestination.ConjureDestination -> f ConjureDestination.ConjureDestination
conjureDestinationChildren c destination = case destination of
  ConjureDestination.Hand -> pure destination
  ConjureDestination.Library _ -> pure destination
  ConjureDestination.Graveyard -> pure destination
  ConjureDestination.Exile _ -> pure destination
  ConjureDestination.Command -> pure destination
  ConjureDestination.Battlefield (ConjureEntry.MkConjureEntry tapped attacking host counters) ->
    ConjureDestination.Battlefield
      <$> ( ConjureEntry.MkConjureEntry tapped attacking
              <$> traverse (onSlot c) host
              <*> fmap Map.fromList (traverse (\(kind, count) -> (,) <$> onCounterKind c kind <*> onQuantity c count) (Map.toList counters))
          )

-- | A copy's original: the object it is read off, a name, a card the effect
-- defines, or a reference pick (CR 707.2).
copyOriginalChildren :: (Applicative f) => EffectChildren card ability f -> CopyOriginal.CopyOriginal card -> f (CopyOriginal.CopyOriginal card)
copyOriginalChildren c original = case original of
  CopyOriginal.OfObject ref -> fmap CopyOriginal.OfObject (onObjectRef c ref)
  CopyOriginal.Named name -> pure (CopyOriginal.Named name)
  CopyOriginal.ChosenName -> pure CopyOriginal.ChosenName
  CopyOriginal.Defined card -> fmap CopyOriginal.Defined (onCard c card)
  CopyOriginal.AtRandom part from -> fmap (CopyOriginal.AtRandom part) (fromReferenceChildren c from)
  CopyOriginal.Choosing from -> fmap CopyOriginal.Choosing (fromReferenceChildren c from)

namedCopySourceChildren :: (Applicative f) => EffectChildren card ability f -> NamedCopySource.NamedCopySource -> f NamedCopySource.NamedCopySource
namedCopySourceChildren c names = case names of
  NamedCopySource.Unchosen _ -> pure names
  NamedCopySource.Choosing from -> fmap NamedCopySource.Choosing (fromReferenceChildren c from)
  NamedCopySource.AtRandom from -> fmap NamedCopySource.AtRandom (fromReferenceChildren c from)
  NamedCopySource.SameManaCostAs ref from -> NamedCopySource.SameManaCostAs <$> onObjectRef c ref <*> fromReferenceChildren c from

-- | CR 108.1: a reference pick's filter and the bound it reads.
fromReferenceChildren :: (Applicative f) => EffectChildren card ability f -> FromReference.FromReference -> f FromReference.FromReference
fromReferenceChildren c (FromReference.MkFromReference predicate amount set pool) = FromReference.MkFromReference <$> onFilter c predicate <*> traverse (onQuantity c) amount <*> pure set <*> pure pool

-- | A stack copy's targets: CR 707.10d's candidates, where a ref names them.
copyTargetsChildren :: (Applicative f) => EffectChildren card ability f -> CopyTargets.CopyTargets -> f CopyTargets.CopyTargets
copyTargetsChildren c targets = case targets of
  CopyTargets.Copied -> pure targets
  CopyTargets.ChosenByController -> pure targets
  CopyTargets.ForEach ref -> fmap CopyTargets.ForEach (onObjectRef c ref)
  CopyTargets.Stated ref -> fmap CopyTargets.Stated (onObjectRef c ref)

newXChildren :: (Applicative f) => EffectChildren card ability f -> NewX.NewX -> f NewX.NewX
newXChildren c newX = case newX of
  NewX.Becomes quantity -> fmap NewX.Becomes (onQuantity c quantity)
  NewX.Multiplied _ -> pure newX

counterDestinationChildren :: (Applicative f) => EffectChildren card ability f -> CounterDestination.CounterDestination -> f CounterDestination.CounterDestination
counterDestinationChildren c destination = case destination of
  CounterDestination.MkCounterDestination zone position only named -> CounterDestination.MkCounterDestination zone position <$> traverse (onFilter c) only <*> traverse (onSlot c) named

-- | A zone exchange's zones: the player they may be exchanged with.
exchangedZonesChildren :: (Applicative f) => EffectChildren card ability f -> ExchangedZones.ExchangedZones -> f ExchangedZones.ExchangedZones
exchangedZonesChildren c zones = case zones of
  ExchangedZones.Own _ -> pure zones
  ExchangedZones.EachWith with -> fmap ExchangedZones.EachWith (onPlayer c with)

-- | A control exchange's sides: the slots naming them (CR 701.12b).
controlSidesChildren :: (Applicative f) => EffectChildren card ability f -> ControlSides.ControlSides -> f ControlSides.ControlSides
controlSidesChildren c sides = case sides of
  ControlSides.WithinSlot named -> fmap ControlSides.WithinSlot (onSlot c named)
  ControlSides.WithSource named -> fmap ControlSides.WithSource (onSlot c named)
  ControlSides.AllWithController named -> fmap ControlSides.AllWithController (onSlot c named)
  ControlSides.BetweenSlots (ControlSlots.MkControlSlots first second) -> fmap ControlSides.BetweenSlots (ControlSlots.MkControlSlots <$> onSlot c first <*> onSlot c second)

-- | A restriction's creatures: a ref naming them, or a class (CR 611.2c).
restrictedChildren :: (Applicative f) => EffectChildren card ability f -> RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef -> f (RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef)
restrictedChildren c restricted = case restricted of
  RestrictedCreatures.Named ref -> fmap RestrictedCreatures.Named (onObjectRef c ref)
  RestrictedCreatures.Matching filter_ -> fmap RestrictedCreatures.Matching (onFilter c filter_)

recipientRefChildren :: (Applicative f) => EffectChildren card ability f -> RecipientRef.RecipientRef -> f RecipientRef.RecipientRef
recipientRefChildren c defender = case defender of
  RecipientRef.Players who -> fmap RecipientRef.Players (onPlayer c who)
  RecipientRef.Permanents ref -> fmap RecipientRef.Permanents (onObjectRef c ref)

-- | Who becomes the monarch: a slot, where one names them (CR 726).
monarchTargetChildren :: (Applicative f) => EffectChildren card ability f -> MonarchTarget.MonarchTarget -> f MonarchTarget.MonarchTarget
monarchTargetChildren c target = case target of
  MonarchTarget.TheController -> pure target
  MonarchTarget.ControllerOfSource -> pure target
  MonarchTarget.InSlot named -> fmap MonarchTarget.InSlot (onSlot c named)
  MonarchTarget.Nobody -> pure target

-- | The groups a choice is among: the piles' slots (CR 700.3).
groupingChildren :: (Applicative f) => EffectChildren card ability f -> Grouping.Grouping -> f Grouping.Grouping
groupingChildren c grouping = case grouping of
  Grouping.Sectors -> pure grouping
  Grouping.Piles slots -> fmap Grouping.Piles (traverse (onSlot c) slots)

-- | A vote's choices (CR 701.38b): the objects' Filter and slot, the words'
-- slots, or the players' slot.
voteChoicesChildren :: (Applicative f) => EffectChildren card ability f -> VoteChoices.VoteChoices -> f VoteChoices.VoteChoices
voteChoicesChildren c choices = case choices of
  VoteChoices.Objects (VoteObjects.MkVoteObjects filter_ named anyVotes others graveyards) -> fmap VoteChoices.Objects (VoteObjects.MkVoteObjects <$> onFilter c filter_ <*> onSlot c named <*> pure anyVotes <*> traverse (onSlot c) others <*> pure graveyards)
  VoteChoices.Words slots -> fmap VoteChoices.Words (traverse (onSlot c) slots)
  VoteChoices.Players (VotePlayers.MkVotePlayers another named) -> fmap (VoteChoices.Players . VotePlayers.MkVotePlayers another) (onSlot c named)

-- | What an offer of cards outside the game names: whose, and the filter a
-- random reveal stops at.
outsideOfferChildren :: (Applicative f) => EffectChildren card ability f -> OutsideOffer.OutsideOffer -> f OutsideOffer.OutsideOffer
outsideOfferChildren c outside = case outside of
  OutsideOffer.Owned -> pure outside
  OutsideOffer.Sideboard owner until_ -> OutsideOffer.Sideboard <$> onPlayer c owner <*> traverse (onFilter c) until_

-- | An offered cast's children: its stated cost (CR 118.9), its restriction
-- and the keyword it is offered by.
castOfferChildren :: (Applicative f) => EffectChildren card ability f -> CastOffer.CastOffer -> f CastOffer.CastOffer
castOfferChildren c offer = case offer of
  CastOffer.MkCastOffer transformed withoutPaying payingInstead payingManaValue spending restriction offeredBy faceDown payableFromSpent reduction additionalMana x additionalModes withoutExtraTurns ->
    CastOffer.MkCastOffer transformed withoutPaying
      <$> traverse
        ( \instead -> case instead of
            InsteadCost.Stated cost -> InsteadCost.Stated <$> onCost c cost
            InsteadCost.ManaCostReducedBy _ -> pure instead
            InsteadCost.SuspendCost -> pure instead
        )
        payingInstead
      <*> pure payingManaValue
      <*> pure spending
      <*> traverse (onFilter c) restriction
      <*> traverse (onKeyword c) offeredBy
      <*> pure faceDown
      <*> pure payableFromSpent
      <*> pure reduction
      <*> pure additionalMana
      <*> pure x
      <*> pure additionalModes
      <*> pure withoutExtraTurns

loopOrderChildren :: (Applicative f) => EffectChildren card ability f -> LoopOrder.LoopOrder -> f LoopOrder.LoopOrder
loopOrderChildren c order = case order of
  LoopOrder.Apnap -> pure order
  LoopOrder.StartingWith who toward -> (\who' -> LoopOrder.StartingWith who' toward) <$> onPlayer c who
  LoopOrder.ByController -> pure order

castRepetitionChildren :: (Applicative f) => EffectChildren card ability f -> CastRepetition.CastRepetition -> f CastRepetition.CastRepetition
castRepetitionChildren c repetition = case repetition of
  CastRepetition.Once -> pure repetition
  CastRepetition.AnyNumber -> pure repetition
  CastRepetition.OnePer per -> CastRepetition.OnePer <$> onePerChildren (onFilter c) (onQuantity c) per
  CastRepetition.WithinTotal (TotalCap.MkTotalCap weight most) -> fmap CastRepetition.WithinTotal (TotalCap.MkTotalCap <$> onQuantity c weight <*> onQuantity c most)
  CastRepetition.UpTo (UpToCasts.MkUpToCasts casts total) -> fmap CastRepetition.UpTo (UpToCasts.MkUpToCasts <$> onQuantity c casts <*> traverse (\(TotalCap.MkTotalCap weight most) -> TotalCap.MkTotalCap <$> onQuantity c weight <*> onQuantity c most) total)

-- | One visitor per kind of child a trigger condition (CR 603.1) holds. Its
-- payloads are matched positionally in triggerConditionChildren; a type
-- visited whole has walks of its own outside the trigger.
data TriggerChildren f = MkTriggerChildren
  { -- | A Filter a field holds, judged of the objects it describes.
    triggerFilter :: Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword),
    -- | A nested trigger condition: AnyOf's (CR 603.1b), CausedBy's (CR 609.1).
    triggerNested :: TriggerCondition.TriggerCondition -> f TriggerCondition.TriggerCondition,
    -- | A state trigger's condition (CR 603.8), or an attack trigger's, whole.
    triggerState :: Condition.Condition -> f Condition.Condition,
    -- | A slot a bound subject reads (CR 603.7c).
    triggerSlot :: SlotName.SlotName -> f SlotName.SlotName,
    -- | The turn an event must fall in (CR 102.1), whole.
    triggerTurn :: TurnScope.TurnScope -> f TurnScope.TurnScope,
    -- | An "Nth time each turn" count, or a total for the turn (CR 700.14),
    -- with the events it counts.
    triggerOrdinal :: HistoryRead.HistoryRead -> Natural.Natural -> f Natural.Natural,
    -- | How often the event counts (CR 603.2c), with the events it counts.
    triggerFrequency :: HistoryRead.HistoryRead -> TriggerFrequency.TriggerFrequency -> f TriggerFrequency.TriggerFrequency,
    -- | Which counters a counter trigger watches (CR 122.6), whole.
    triggerCounters :: WhichCounters.WhichCounters Keyword.Keyword -> f (WhichCounters.WhichCounters Keyword.Keyword),
    -- | Which mana a mana trigger watches (CR 106.12a), whole.
    triggerMana :: ManaSpecification.ManaSpecification -> f ManaSpecification.ManaSpecification,
    -- | A player a damage recipient names (CR 120.1), whole.
    triggerPlayer :: PlayerRef.PlayerRef -> f PlayerRef.PlayerRef,
    -- | A rule-702 ability a field names (CR 702), whole.
    triggerDesignator :: KeywordDesignator.KeywordDesignator Keyword.Keyword -> f (KeywordDesignator.KeywordDesignator Keyword.Keyword)
  }

triggerLeaves :: (Applicative f) => TriggerChildren f
triggerLeaves =
  MkTriggerChildren
    { triggerFilter = pure,
      triggerNested = pure,
      triggerState = pure,
      triggerSlot = pure,
      triggerTurn = pure,
      triggerOrdinal = const pure,
      triggerFrequency = const pure,
      triggerCounters = pure,
      triggerMana = pure,
      triggerPlayer = pure,
      triggerDesignator = pure
    }

-- | A StepBegins' ordinal and turn, each through its visitor: the condition's
-- own and a draw trigger's step alike.
stepBeginsChildren :: (Applicative f) => TriggerChildren f -> StepBegins.StepBegins -> f StepBegins.StepBegins
stepBeginsChildren c (StepBegins.MkStepBegins phase ordinal turn) =
  let stepOrdinal nth = case nth of
        StepOrdinal.OfTurn n -> fmap StepOrdinal.OfTurn (triggerOrdinal c HistoryRead.StepBegins n)
        StepOrdinal.FirstOfGame -> StepOrdinal.FirstOfGame <$ triggerOrdinal c HistoryRead.StepBegins 1
   in StepBegins.MkStepBegins phase <$> traverse stepOrdinal ordinal <*> triggerTurn c turn

-- | A TriggerCondition's immediate children, each through its visitor. A
-- nested condition is handed to triggerNested and not descended here.
triggerConditionChildren :: (Applicative f) => TriggerChildren f -> TriggerCondition.TriggerCondition -> f TriggerCondition.TriggerCondition
triggerConditionChildren c condition = case condition of
  TriggerCondition.Enters (EntersTrigger.MkEntersTrigger permanent batching excluding created transformed) -> fmap TriggerCondition.Enters (EntersTrigger.MkEntersTrigger <$> actingChildren c permanent <*> pure batching <*> pure excluding <*> pure created <*> pure transformed)
  TriggerCondition.StepBegins step -> fmap TriggerCondition.StepBegins (stepBeginsChildren c step)
  TriggerCondition.StateIs (StateTrigger.MkStateTrigger subject state) -> fmap TriggerCondition.StateIs (StateTrigger.MkStateTrigger <$> actingChildren c subject <*> triggerState c state)
  TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger actor kind recipients comparison amount perRecipient frequency batching fightOrBite lethal) -> (\renamed qualified often -> TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger renamed kind qualified comparison amount perRecipient often batching fightOrBite lethal)) <$> actingChildren c actor <*> traverseSet (damageRecipientChildren (triggerPlayer c) (triggerFilter c)) recipients <*> triggerFrequency c HistoryRead.Damage frequency
  TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage recipient kind by) batching wholeBatch excess atLeast frequency) ->
    (\renamed often -> TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage renamed kind by) batching wholeBatch excess atLeast often)) <$> actingChildren c recipient <*> triggerFrequency c HistoryRead.Damage frequency
  TriggerCondition.PlayerIsDealtDamage (PlayerIsDealtDamage.MkPlayerIsDealtDamage dealt orTheirPlaneswalkers batching turn) -> fmap (TriggerCondition.PlayerIsDealtDamage . PlayerIsDealtDamage.MkPlayerIsDealtDamage dealt orTheirPlaneswalkers batching) (triggerTurn c turn)
  TriggerCondition.PermanentsDealDamageToPlayer (PermanentsDealDamageToPlayer.MkPermanentsDealDamageToPlayer filter_ kind recipient oneOrMore anyController orBattle while_) ->
    fmap TriggerCondition.PermanentsDealDamageToPlayer (PermanentsDealDamageToPlayer.MkPermanentsDealDamageToPlayer <$> triggerFilter c filter_ <*> pure kind <*> pure recipient <*> pure oneOrMore <*> pure anyController <*> pure orBattle <*> traverse (triggerState c) while_)
  TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> pure condition
  TriggerCondition.CreaturesDealtCombatDamageToInitiative -> pure condition
  TriggerCondition.PlayerTookInitiative -> pure condition
  TriggerCondition.SelfRevealedForMiracle -> pure condition
  TriggerCondition.RevealedThisWay (RevealedThisWay.MkRevealedThisWay card timing) -> fmap (\renamed -> TriggerCondition.RevealedThisWay (RevealedThisWay.MkRevealedThisWay renamed timing)) (triggerFilter c card)
  TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger subject way batching frequency) ->
    (\renamed frequency' -> TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger renamed way batching frequency'))
      <$> ( case subject of
              DiscardSubject.Self -> pure subject
              DiscardSubject.Discarder acts -> fmap DiscardSubject.Discarder (playerActsOnChildren c acts)
          )
      <*> triggerFrequency c HistoryRead.Discards frequency
  TriggerCondition.Mills (MillTrigger.MkMillTrigger miller filter_ batching) -> fmap (\renamed -> TriggerCondition.Mills (MillTrigger.MkMillTrigger miller renamed batching)) (triggerFilter c filter_)
  TriggerCondition.PlayerDrawsNthCard (PlayerDrawsNthCard.MkPlayerDrawsNthCard drawers nth within exceptTurnBased playerWho card) -> (\step who renamed -> TriggerCondition.PlayerDrawsNthCard (PlayerDrawsNthCard.MkPlayerDrawsNthCard drawers nth step exceptTurnBased who renamed)) <$> traverse (stepBeginsChildren c) within <*> traverse (triggerState c) playerWho <*> traverse (triggerFilter c) card
  TriggerCondition.Attacks trigger -> fmap TriggerCondition.Attacks (attackTriggerChildren c trigger)
  TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger role creature count frame batching while_) ->
    fmap
      TriggerCondition.Blocks
      ( BlockTrigger.MkBlockTrigger role
          <$> triggerFilter c creature
          <*> ( case count of
                  BlockCount.Once -> pure count
                  BlockCount.EachCreature others -> fmap BlockCount.EachCreature (triggerFilter c others)
                  BlockCount.AtLeast floor_ others -> fmap (BlockCount.AtLeast floor_) (triggerFilter c others)
              )
          <*> pure frame
          <*> pure batching
          <*> traverse (triggerState c) while_
      )
  TriggerCondition.Leaves (LeavesTrigger.MkLeavesTrigger permanent destinations excluded batching whileActivating removal) ->
    fmap
      TriggerCondition.Leaves
      ( LeavesTrigger.MkLeavesTrigger
          <$> ( case permanent of
                  LeavingPermanent.Self -> pure permanent
                  LeavingPermanent.Matching filter_ -> fmap LeavingPermanent.Matching (triggerFilter c filter_)
                  LeavingPermanent.Attached -> pure permanent
                  LeavingPermanent.Haunted -> pure permanent
                  LeavingPermanent.Bound slot_ -> fmap LeavingPermanent.Bound (triggerSlot c slot_)
                  LeavingPermanent.Chosen -> pure permanent
              )
          <*> pure destinations
          <*> pure excluded
          <*> pure batching
          <*> traverse (triggerDesignator c) whileActivating
          <*> pure removal
      )
  TriggerCondition.LeavesZone (LeavesZoneTrigger.MkLeavesZoneTrigger card from to whose turn batching) ->
    fmap TriggerCondition.LeavesZone (LeavesZoneTrigger.MkLeavesZoneTrigger <$> actingChildren c card <*> pure from <*> pure to <*> pure whose <*> triggerTurn c turn <*> pure batching)
  TriggerCondition.PutIntoZone (PutIntoZoneTrigger.MkPutIntoZoneTrigger card from orFromNothing to turn duringResolution batching frequency) ->
    fmap TriggerCondition.PutIntoZone (PutIntoZoneTrigger.MkPutIntoZoneTrigger <$> actingChildren c card <*> pure from <*> pure orFromNothing <*> pure to <*> triggerTurn c turn <*> pure duringResolution <*> pure batching <*> triggerFrequency c HistoryRead.Moves frequency)
  TriggerCondition.BecomesTapState (BecomesTapState.MkBecomesTapState status actor batching paying tapper cause while_) -> fmap TriggerCondition.BecomesTapState (BecomesTapState.MkBecomesTapState status <$> actingChildren c actor <*> pure batching <*> pure paying <*> pure tapper <*> pure cause <*> traverse (triggerState c) while_)
  TriggerCondition.TappedForMana (TappedForManaTrigger.MkTappedForManaTrigger permanent who mana) ->
    fmap
      TriggerCondition.TappedForMana
      ( TappedForManaTrigger.MkTappedForManaTrigger
          <$> ( case permanent of
                  TappedPermanent.Attached -> pure permanent
                  TappedPermanent.Matching filter_ -> fmap TappedPermanent.Matching (triggerFilter c filter_)
              )
          <*> pure who
          <*> triggerMana c mana
      )
  TriggerCondition.AbilityAddsMana (AbilityAddsMana.MkAbilityAddsMana who source mana) -> fmap TriggerCondition.AbilityAddsMana (AbilityAddsMana.MkAbilityAddsMana who <$> triggerFilter c source <*> triggerMana c mana)
  TriggerCondition.SelfManaAbilityResolves -> pure condition
  TriggerCondition.Countered (CounteringTrigger.MkCounteringTrigger {}) -> pure condition
  TriggerCondition.DamageToPlayerPrevented _ -> pure condition
  TriggerCondition.SelfPreventsDamage filter_ -> fmap TriggerCondition.SelfPreventsDamage (triggerFilter c filter_)
  TriggerCondition.SelfRegenerates -> pure condition
  TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger direction who turn batching frequency exactly whichCause playerWho) ->
    fmap
      TriggerCondition.LifeChanges
      ( LifeTrigger.MkLifeTrigger direction who
          <$> triggerTurn c turn
          <*> pure batching
          <*> triggerFrequency
            c
            ( case direction of
                LifeDirection.Gained -> HistoryRead.LifeGains
                LifeDirection.Lost -> HistoryRead.LifeLosses
            )
            frequency
          <*> pure exactly
          <*> pure whichCause
          <*> traverse (triggerState c) playerWho
      )
  TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger kind motion holder threshold grouping frequency turn) ->
    fmap
      TriggerCondition.CountersChange
      ( CounterTrigger.MkCounterTrigger
          <$> traverse (triggerCounters c) kind
          <*> pure motion
          <*> ( case holder of
                  CounterHolder.Self -> pure holder
                  CounterHolder.Permanent filter_ players -> fmap (\x -> CounterHolder.Permanent x players) (triggerFilter c filter_)
              )
          <*> pure threshold
          <*> pure grouping
          <*> triggerFrequency c HistoryRead.CounterMoves frequency
          <*> triggerTurn c turn
      )
  TriggerCondition.SelfBecomesClassLevel _ -> pure condition
  TriggerCondition.TrackerChanges _ -> pure condition
  TriggerCondition.SpellCast (SpellCast.MkSpellCast spell turn zone ordinal comparison phase copies while_ thisWay additionalCost) ->
    fmap TriggerCondition.SpellCast (SpellCast.MkSpellCast <$> actingChildren c spell <*> triggerTurn c turn <*> pure zone <*> traverse (triggerOrdinal c HistoryRead.Casts) ordinal <*> pure comparison <*> pure phase <*> pure copies <*> traverse (triggerState c) while_ <*> pure thisWay <*> pure additionalCost)
  TriggerCondition.AbilityActivated filter_ -> fmap TriggerCondition.AbilityActivated (triggerFilter c filter_)
  TriggerCondition.PutOntoStack filter_ -> fmap TriggerCondition.PutOntoStack (triggerFilter c filter_)
  TriggerCondition.BecomesTargeted (BecomesTargetedTrigger.MkBecomesTargetedTrigger subject relation kinds batching zones frequency sourceKeyword sourceFilter exceptChangedBy chosenOnly) ->
    fmap
      (\renamed frequency' sourceFilter' exceptChangedBy' -> TriggerCondition.BecomesTargeted (BecomesTargetedTrigger.MkBecomesTargetedTrigger renamed relation kinds batching zones frequency' sourceKeyword sourceFilter' exceptChangedBy' chosenOnly))
      ( case subject of
          TargetedSubject.Permanent permanent -> fmap TargetedSubject.Permanent (actingChildren c permanent)
          TargetedSubject.Player _ -> pure subject
          TargetedSubject.NamedBySource _ -> pure subject
          TargetedSubject.PlayerOrPermanent who permanent -> fmap (TargetedSubject.PlayerOrPermanent who) (actingChildren c permanent)
      )
      <*> triggerFrequency c HistoryRead.Targetings frequency
      <*> traverse (triggerFilter c) sourceFilter
      <*> traverse (triggerFilter c) exceptChangedBy
  TriggerCondition.SelfHalfUnlocked _ -> pure condition
  TriggerCondition.RoomFullyUnlocked _ -> pure condition
  TriggerCondition.AnyOf conditions -> fmap TriggerCondition.AnyOf (traverse (triggerNested c) conditions)
  TriggerCondition.CausedBy (CausedBy.MkCausedBy controller toController sourceKeyword sourceKind sourceFilter narrowed) ->
    fmap TriggerCondition.CausedBy (CausedBy.MkCausedBy controller toController sourceKeyword sourceKind <$> traverse (triggerFilter c) sourceFilter <*> triggerNested c narrowed)
  TriggerCondition.TurnedFaceUp (TurnedFaceUpTrigger.MkTurnedFaceUpTrigger permanent turner) -> fmap (\renamed -> TriggerCondition.TurnedFaceUp (TurnedFaceUpTrigger.MkTurnedFaceUpTrigger renamed turner)) (actingChildren c permanent)
  TriggerCondition.Transforms (TransformTrigger.MkTransformTrigger permanent intoItself) -> fmap (\renamed -> TriggerCondition.Transforms (TransformTrigger.MkTransformTrigger renamed intoItself)) (actingChildren c permanent)
  TriggerCondition.FaceDownPermanentLeavesRevealed -> pure condition
  TriggerCondition.PermanentBecomesDesignated (PermanentBecomesDesignated.MkPermanentBecomesDesignated designation filter_) ->
    fmap (TriggerCondition.PermanentBecomesDesignated . PermanentBecomesDesignated.MkPermanentBecomesDesignated designation) (triggerFilter c filter_)
  TriggerCondition.AttachedCreatureMentors -> pure condition
  TriggerCondition.Exploits (ExploitTrigger.MkExploitTrigger exploiter exploited) -> fmap TriggerCondition.Exploits (ExploitTrigger.MkExploitTrigger <$> actingChildren c exploiter <*> triggerFilter c exploited)
  TriggerCondition.Crews role -> case role of
    CrewRole.Vehicle frequency -> fmap (TriggerCondition.Crews . CrewRole.Vehicle) (triggerFrequency c (HistoryRead.PairedActs PairedAction.Crew) frequency)
    CrewRole.Crewer (CrewerTrigger.MkCrewerTrigger paid crewer crewed) -> TriggerCondition.Crews . CrewRole.Crewer <$> (CrewerTrigger.MkCrewerTrigger paid <$> actingChildren c crewer <*> triggerFilter c crewed)
    CrewRole.Enlister enlisted -> fmap (TriggerCondition.Crews . CrewRole.Enlister) (triggerFilter c enlisted)
  TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger acts batching cause whileCasting) -> fmap TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger <$> playerActsOnChildren c acts <*> pure batching <*> pure cause <*> traverse (triggerDesignator c) whileCasting)
  TriggerCondition.AbilityWatch (AbilityWatch.MkAbilityWatch watched relation) -> fmap (\renamed -> TriggerCondition.AbilityWatch (AbilityWatch.MkAbilityWatch renamed relation)) $ case watched of
    WatchedAbility.SagaFinalChapter _ -> pure watched
    WatchedAbility.CausedByOwnAttack -> pure watched
    WatchedAbility.CausedByEntry (CausingEntry.MkCausingEntry entrant bearer) -> fmap (\renamed -> WatchedAbility.CausedByEntry (CausingEntry.MkCausingEntry renamed bearer)) (triggerFilter c entrant)
    WatchedAbility.OfBearer frequency -> WatchedAbility.OfBearer <$> triggerFrequency c HistoryRead.AbilityUses frequency
  TriggerCondition.PlayerBecomesMonarch _ -> pure condition
  TriggerCondition.ControlChanges (ControlTrigger.MkControlTrigger direction subject) ->
    let rebuild = TriggerCondition.ControlChanges . ControlTrigger.MkControlTrigger direction
     in case subject of
          ControlSubject.Self -> pure condition
          ControlSubject.Bound slot_ -> fmap (rebuild . ControlSubject.Bound) (triggerSlot c slot_)
          ControlSubject.Matching acts -> fmap (rebuild . ControlSubject.Matching) (playerActsOnChildren c acts)
  TriggerCondition.RoomEntered _ -> pure condition
  TriggerCondition.PlayerLosesGame loser -> fmap TriggerCondition.PlayerLosesGame (triggerPlayer c loser)
  TriggerCondition.PlayerPlaysLand (PlaysLand.MkPlaysLand who from filter_ thisWay) -> fmap (\renamed -> TriggerCondition.PlayerPlaysLand (PlaysLand.MkPlaysLand who from renamed thisWay)) (triggerFilter c filter_)
  TriggerCondition.PlayerManifestsDread _ -> pure condition
  TriggerCondition.PlayerFacesDilemma _ -> pure condition
  TriggerCondition.PlayerCommitsCrime _ -> pure condition
  TriggerCondition.CostAnswered answered -> pure (TriggerCondition.CostAnswered answered)
  TriggerCondition.PlayerExpends (PlayerExpends.MkPlayerExpends who amount) -> fmap (TriggerCondition.PlayerExpends . PlayerExpends.MkPlayerExpends who) (triggerOrdinal c HistoryRead.Expenditures amount)
  TriggerCondition.ChaosEnsues -> pure condition
  TriggerCondition.DaytimeChanges _ -> pure condition
  TriggerCondition.PlayersFinishVoting -> pure condition
  TriggerCondition.GameBegins -> pure condition
  TriggerCondition.PlayerRollsPlanarDie _ -> pure condition
  TriggerCondition.TurnedUpOffDeck subject -> fmap TriggerCondition.TurnedUpOffDeck (actingChildren c subject)
  TriggerCondition.SelfPlaneswalkedAwayFrom -> pure condition
  TriggerCondition.PlayerRollsResult (RollTrigger.MkRollTrigger {}) -> pure condition
  TriggerCondition.Visit -> pure condition
  TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger _ _) -> pure condition
  TriggerCondition.SelfBecomesPlotted -> pure condition
  TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger end direction other) -> (\renamed qualified -> TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger renamed direction qualified)) <$> attachmentEndChildren c end <*> triggerFilter c other
  TriggerCondition.Reflexive -> pure condition
  TriggerCondition.PermanentActs (PermanentActsTrigger.MkPermanentActsTrigger (PermanentActed.MkPermanentActed action permanent revealed () payer linked) batching) -> (\p r -> TriggerCondition.PermanentActs (PermanentActsTrigger.MkPermanentActsTrigger (PermanentActed.MkPermanentActed action p r () payer linked) batching)) <$> actingChildren c permanent <*> traverse (triggerFilter c) revealed
  TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger acted@(PlayerActed.MkPlayerActed action _ ()) frequency cards) -> fmap (\often -> TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger acted often cards)) (triggerFrequency c (HistoryRead.Acts (Set.singleton action)) frequency)
  TriggerCondition.PlacesSticker (PlacesSticker.MkPlacesSticker placer kinds stickered) -> fmap (TriggerCondition.PlacesSticker . PlacesSticker.MkPlacesSticker placer kinds) (triggerFilter c stickered)

attackTriggerChildren :: (Applicative f) => TriggerChildren f -> AttackTrigger.AttackTrigger -> f AttackTrigger.AttackTrigger
attackTriggerChildren c trigger = case trigger of
  AttackTrigger.Attacker (AttackerTrigger.MkAttackerTrigger creature target company frequency while_) ->
    fmap
      AttackTrigger.Attacker
      ( AttackerTrigger.MkAttackerTrigger
          <$> triggerFilter c creature
          <*> ( case target of
                  AttackerTarget.AnyTarget -> pure target
                  AttackerTarget.Defending _ -> pure target
                  AttackerTarget.Permanent filter_ -> fmap AttackerTarget.Permanent (triggerFilter c filter_)
                  AttackerTarget.PlayerWho condition -> fmap AttackerTarget.PlayerWho (triggerState c condition)
              )
          <*> ( case company of
                  AttackCompany.AnyCompany -> pure company
                  AttackCompany.Alone _ -> pure company
                  AttackCompany.WithAnother filter_ -> fmap AttackCompany.WithAnother (triggerFilter c filter_)
              )
          <*> triggerFrequency c HistoryRead.Attacks frequency
          <*> traverse (triggerState c) while_
      )
  AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger who attacked attackers) ->
    fmap
      AttackTrigger.Attacked
      ( AttackedTrigger.MkAttackedTrigger who
          <$> ( case attacked of
                  AttackedSubject.Related _ _ -> pure attacked
                  AttackedSubject.NamedBySource _ _ -> pure attacked
                  AttackedSubject.Source -> pure attacked
                  AttackedSubject.PlayerWho condition -> fmap AttackedSubject.PlayerWho (triggerState c condition)
              )
          <*> traverse (attackCountChildren c) attackers
      )
  AttackTrigger.Declaration (DeclarationTrigger.MkDeclarationTrigger who attackers frequency while_ batching) ->
    fmap
      AttackTrigger.Declaration
      ( DeclarationTrigger.MkDeclarationTrigger who
          <$> traverse (attackCountChildren c) attackers
          <*> triggerFrequency c HistoryRead.Attacks frequency
          <*> traverse (triggerState c) while_
          <*> pure batching
      )
  AttackTrigger.Banded count -> fmap AttackTrigger.Banded (attackCountChildren c count)
  AttackTrigger.Unblocked (UnblockedTrigger.MkUnblockedTrigger creature batching) ->
    fmap AttackTrigger.Unblocked (UnblockedTrigger.MkUnblockedTrigger <$> triggerFilter c creature <*> pure batching)

-- CR 508.3: an attack trigger's count of declared creatures, its Filter the one
-- child.
attackCountChildren :: (Applicative f) => TriggerChildren f -> AttackCount.AttackCount -> f AttackCount.AttackCount
attackCountChildren c (AttackCount.MkAttackCount measure floor_ filter_) = AttackCount.MkAttackCount measure floor_ <$> triggerFilter c filter_

-- CR 120.1: a player recipient's reference, and a permanent recipient's
-- qualifier, each through its visitor.
damageRecipientChildren :: (Applicative f) => (PlayerRef.PlayerRef -> f PlayerRef.PlayerRef) -> (Filter.Filter keyword -> f (Filter.Filter keyword)) -> DamageRecipient.DamageRecipient keyword -> f (DamageRecipient.DamageRecipient keyword)
damageRecipientChildren visitPlayer visitFilter recipient = case recipient of
  DamageRecipient.Player ref -> DamageRecipient.Player <$> visitPlayer ref
  DamageRecipient.Permanent cardType qualifier -> DamageRecipient.Permanent cardType <$> visitFilter qualifier

actingChildren :: (Applicative f) => TriggerChildren f -> ActingPermanent.ActingPermanent -> f ActingPermanent.ActingPermanent
actingChildren c permanent = case permanent of
  ActingPermanent.Self -> pure permanent
  ActingPermanent.Matching filter_ -> fmap ActingPermanent.Matching (triggerFilter c filter_)

attachmentEndChildren :: (Applicative f) => TriggerChildren f -> AttachmentEnd.AttachmentEnd -> f AttachmentEnd.AttachmentEnd
attachmentEndChildren c end = case end of
  AttachmentEnd.Host -> pure end
  AttachmentEnd.Attachment -> pure end
  AttachmentEnd.Neither filter_ -> fmap AttachmentEnd.Neither (triggerFilter c filter_)

playerActsOnChildren :: (Applicative f) => TriggerChildren f -> PlayerActsOn.PlayerActsOn -> f PlayerActsOn.PlayerActsOn
playerActsOnChildren c (PlayerActsOn.MkPlayerActsOn who filter_) = fmap (PlayerActsOn.MkPlayerActsOn who) (triggerFilter c filter_)

-- | One visitor per kind of child a keyword (CR 702) holds. Its payloads are
-- matched positionally in keywordChildren; a type visited whole has walks of
-- its own outside the keyword.
data KeywordChildren f = MkKeywordChildren
  { -- | A Filter the keyword prints: a quality, a criterion, a [type].
    keywordFilter :: Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword),
    -- | A cost the keyword states (CR 118.1), whole.
    keywordCost :: Cost.Cost Keyword.Keyword -> f (Cost.Cost Keyword.Keyword),
    -- | A keyword named inside one: backup's printed abilities (CR 702.165a).
    keywordNested :: Keyword.Keyword -> f Keyword.Keyword,
    -- | The creature type a gift's token prints (CR 702.174f, 702.174i).
    keywordSubtype :: Subtype.Subtype -> f Subtype.Subtype,
    -- | Where a count's tally looks, whole; scopeChildren visits a damage
    -- look-back's recipients through keywordPlayer and keywordFilter.
    keywordScope :: Scope.Scope Keyword.Keyword -> f (Scope.Scope Keyword.Keyword),
    -- | The kind of counter a count reads off the keyword's object (CR 122.1), whole.
    keywordCounterKind :: CounterKind.CounterKind Keyword.Keyword -> f (CounterKind.CounterKind Keyword.Keyword),
    -- | The player whose counters a count reads (CR 122.1).
    keywordPlayer :: PlayerRef.PlayerRef -> f PlayerRef.PlayerRef,
    -- | The events the engine looks back over to expand or pay the keyword.
    keywordLooksBack :: HistoryRead.HistoryRead -> f ()
  }

keywordLeaves :: (Applicative f) => KeywordChildren f
keywordLeaves =
  MkKeywordChildren
    { keywordFilter = pure,
      keywordCost = pure,
      keywordNested = pure,
      keywordSubtype = pure,
      keywordScope = pure,
      keywordCounterKind = pure,
      keywordPlayer = pure,
      keywordLooksBack = const (pure ())
    }

-- | A Keyword's immediate children, each through its visitor. A nested
-- keyword is handed to keywordNested and not descended here.
keywordChildren :: (Applicative f) => KeywordChildren f -> Keyword.Keyword -> f Keyword.Keyword
keywordChildren c keyword_ = case keyword_ of
  Keyword.Deathtouch -> pure keyword_
  Keyword.Defender -> pure keyword_
  Keyword.DoubleStrike -> pure keyword_
  Keyword.Equip (Equip.MkEquip cost choices defined quality onto limit) -> fmap Keyword.Equip (Equip.MkEquip <$> keywordCost c cost <*> traverse (traverse (keywordCost c)) choices <*> pure defined <*> traverse (keywordFilter c) quality <*> pure onto <*> pure limit)
  Keyword.FirstStrike -> pure keyword_
  Keyword.LastStrike -> pure keyword_
  Keyword.TripleStrike -> pure keyword_
  Keyword.AlphaStrike -> pure keyword_
  Keyword.Flash -> pure keyword_
  Keyword.Flying -> pure keyword_
  Keyword.Haste -> pure keyword_
  Keyword.Hexproof quality -> fmap Keyword.Hexproof (traverse (keywordFilter c) quality)
  Keyword.Indestructible -> pure keyword_
  Keyword.Intimidate -> pure keyword_
  Keyword.Landwalk filter_ -> fmap Keyword.Landwalk (keywordFilter c filter_)
  Keyword.Lifelink -> pure keyword_
  Keyword.Tantrum -> pure keyword_
  Keyword.Deworded -> pure keyword_
  Keyword.Nimble -> pure keyword_
  Keyword.Thoughtweft -> pure keyword_
  Keyword.CommanderEnchantment -> pure keyword_
  Keyword.LivingMetal -> pure keyword_
  Keyword.MoreThanMeetsTheEye cost -> fmap Keyword.MoreThanMeetsTheEye (keywordCost c cost)
  Keyword.Protection (Protection.MkProtection quality spares) -> fmap Keyword.Protection (Protection.MkProtection <$> keywordFilter c quality <*> traverse (keywordFilter c) spares)
  Keyword.Reach -> pure keyword_
  Keyword.Shroud -> pure keyword_
  Keyword.Trample -> pure keyword_
  Keyword.TrampleOverPlaneswalkers -> pure keyword_
  Keyword.Vigilance -> pure keyword_
  Keyword.Ward (Ward.MkWard cost perEach) -> fmap Keyword.Ward (Ward.MkWard <$> traverse (keywordCost c) cost <*> traverse (keywordCountChildren c) perEach)
  Keyword.Aggressive -> pure keyword_
  Keyword.Banding -> pure keyword_
  Keyword.BandsWithOther quality -> fmap Keyword.BandsWithOther (keywordFilter c quality)
  Keyword.Rampage _natural -> pure keyword_
  Keyword.CumulativeUpkeep cost -> fmap Keyword.CumulativeUpkeep (keywordCost c cost)
  Keyword.Flanking -> pure keyword_
  Keyword.Phasing -> pure keyword_
  Keyword.Buyback cost -> fmap Keyword.Buyback (keywordCost c cost)
  Keyword.Shadow -> pure keyword_
  Keyword.Cycling (Cycling.MkCycling cost searchFor) -> fmap Keyword.Cycling (Cycling.MkCycling <$> keywordCost c cost <*> traverse (keywordFilter c) searchFor)
  Keyword.Echo (Echo.MkEcho cost definedX) -> fmap Keyword.Echo (Echo.MkEcho <$> keywordCost c cost <*> traverse (keywordCountChildren c) definedX)
  Keyword.Horsemanship -> pure keyword_
  Keyword.SuperHaste -> pure keyword_
  Keyword.Fading _natural -> pure keyword_
  Keyword.Kicker cost -> fmap Keyword.Kicker (keywordCost c cost)
  Keyword.Multikicker cost -> fmap Keyword.Multikicker (keywordCost c cost)
  Keyword.StickerKicker cost -> fmap Keyword.StickerKicker (keywordCost c cost)
  Keyword.Flashback cost -> fmap Keyword.Flashback (keywordCost c cost)
  Keyword.Flashforward cost -> fmap Keyword.Flashforward (keywordCost c cost)
  Keyword.Fear -> pure keyword_
  Keyword.Morph (Morph.MkMorph cost variant) -> fmap (\paid -> Keyword.Morph (Morph.MkMorph paid variant)) (keywordCost c cost)
  Keyword.Amplify _natural -> pure keyword_
  Keyword.Provoke -> pure keyword_
  Keyword.Storm -> keyword_ <$ keywordLooksBack c HistoryRead.Casts
  Keyword.Affinity filter_ -> fmap Keyword.Affinity (keywordFilter c filter_)
  Keyword.Entwine cost -> fmap Keyword.Entwine (keywordCost c cost)
  Keyword.Modular _natural -> pure keyword_
  Keyword.Sunburst -> pure keyword_
  Keyword.Bushido n -> fmap Keyword.Bushido (keywordCountChildren c n)
  Keyword.Soulshift n -> fmap Keyword.Soulshift (keywordCountChildren c n)
  Keyword.Splice (Splice.MkSplice onto cost) -> fmap Keyword.Splice (Splice.MkSplice <$> keywordFilter c onto <*> keywordCost c cost)
  Keyword.Offering filter_ -> fmap Keyword.Offering (keywordFilter c filter_)
  Keyword.Ninjutsu (Ninjutsu.MkNinjutsu cost variant) -> fmap (\paid -> Keyword.Ninjutsu (Ninjutsu.MkNinjutsu paid variant)) (keywordCost c cost)
  Keyword.Epic -> pure keyword_
  Keyword.Paradigm -> pure keyword_
  Keyword.Convoke _ -> pure keyword_
  Keyword.Dredge _natural -> pure keyword_
  Keyword.Bloodthirst _natural -> keyword_ <$ keywordLooksBack c HistoryRead.Damage
  Keyword.Haunt -> pure keyword_
  Keyword.Replicate cost -> fmap Keyword.Replicate (keywordCost c cost)
  Keyword.Graft _natural -> pure keyword_
  Keyword.Recover cost -> fmap Keyword.Recover (keywordCost c cost)
  Keyword.Ripple _natural -> pure keyword_
  Keyword.SplitSecond -> pure keyword_
  Keyword.Suspend suspend -> fmap Keyword.Suspend (traverse (\(Suspend.MkSuspend counters cost zones) -> fmap (\price -> Suspend.MkSuspend counters price zones) (keywordCost c cost)) suspend)
  Keyword.Vanishing _natural -> pure keyword_
  Keyword.Absorb _natural -> pure keyword_
  Keyword.AuraSwap cost -> fmap Keyword.AuraSwap (keywordCost c cost)
  Keyword.Delve -> pure keyword_
  Keyword.Fortify cost -> fmap Keyword.Fortify (keywordCost c cost)
  Keyword.Frenzy _natural -> pure keyword_
  Keyword.Gravestorm -> keyword_ <$ keywordLooksBack c HistoryRead.Deaths
  Keyword.Poisonous _natural -> pure keyword_
  Keyword.Champion filter_ -> fmap Keyword.Champion (keywordFilter c filter_)
  Keyword.Changeling -> pure keyword_
  Keyword.Evoke cost -> fmap Keyword.Evoke (keywordCost c cost)
  Keyword.Hideaway _natural -> pure keyword_
  Keyword.Prowl cost -> keywordLooksBack c HistoryRead.Damage *> fmap Keyword.Prowl (keywordCost c cost)
  Keyword.Reinforce (Reinforce.MkReinforce amount cost) -> fmap (Keyword.Reinforce . Reinforce.MkReinforce amount) (keywordCost c cost)
  Keyword.Conspire -> pure keyword_
  Keyword.Persist -> pure keyword_
  Keyword.Wither -> pure keyword_
  Keyword.Devour (Devour.MkDevour quality count) -> fmap (\narrowed -> Keyword.Devour (Devour.MkDevour narrowed count)) (traverse (keywordFilter c) quality)
  Keyword.Exalted -> pure keyword_
  Keyword.Unearth cost -> fmap Keyword.Unearth (keywordCost c cost)
  Keyword.Fossilize cost -> fmap Keyword.Fossilize (keywordCost c cost)
  Keyword.Cascade -> pure keyword_
  Keyword.Annihilator n -> fmap Keyword.Annihilator (keywordCountChildren c n)
  Keyword.LevelUp (LevelUp.MkLevelUp cost splitSecond) -> fmap (\x -> Keyword.LevelUp (LevelUp.MkLevelUp x splitSecond)) (keywordCost c cost)
  Keyword.Infect -> pure keyword_
  Keyword.Squirrellink -> pure keyword_
  Keyword.Proliferatelink -> pure keyword_
  Keyword.Onionfect -> pure keyword_
  Keyword.BattleCry -> pure keyword_
  Keyword.LivingWeapon -> pure keyword_
  Keyword.Undying -> pure keyword_
  Keyword.Miracle (KeywordCost.Stated cost) -> fmap (Keyword.Miracle . KeywordCost.Stated) (keywordCost c cost)
  Keyword.Miracle (KeywordCost.ManaCostReducedBy _) -> pure keyword_
  Keyword.Soulbond -> pure keyword_
  Keyword.Battlebond -> pure keyword_
  Keyword.Overload cost -> fmap Keyword.Overload (keywordCost c cost)
  Keyword.Unleash -> pure keyword_
  Keyword.Cipher -> pure keyword_
  Keyword.Evolve -> pure keyword_
  Keyword.Extort -> pure keyword_
  Keyword.Fuse -> pure keyword_
  Keyword.Tribute _natural -> pure keyword_
  Keyword.Dethrone -> pure keyword_
  Keyword.HiddenAgenda -> pure keyword_
  Keyword.DoubleAgenda -> pure keyword_
  Keyword.Outlast cost -> fmap Keyword.Outlast (keywordCost c cost)
  Keyword.Prowess -> pure keyword_
  Keyword.Dash cost -> fmap Keyword.Dash (keywordCost c cost)
  Keyword.Exploit -> pure keyword_
  Keyword.Menace -> pure keyword_
  Keyword.Renown _natural -> pure keyword_
  Keyword.Awaken cost -> fmap Keyword.Awaken (keywordCost c cost)
  Keyword.Devoid -> pure keyword_
  Keyword.Ingest -> pure keyword_
  Keyword.Myriad -> pure keyword_
  Keyword.Surge cost -> keywordLooksBack c HistoryRead.Casts *> fmap Keyword.Surge (keywordCost c cost)
  Keyword.Skulk -> pure keyword_
  Keyword.SpaceSculptor -> pure keyword_
  Keyword.Emerge (Emerge.MkEmerge cost quality) -> fmap Keyword.Emerge (Emerge.MkEmerge <$> keywordCost c cost <*> traverse (keywordFilter c) quality)
  Keyword.Escalate cost -> fmap Keyword.Escalate (keywordCost c cost)
  Keyword.Melee -> pure keyword_
  Keyword.Crew _crew -> pure keyword_
  Keyword.Fabricate _natural -> pure keyword_
  Keyword.Partner -> pure keyword_
  Keyword.PartnerText _partnerText -> pure keyword_
  Keyword.PartnerWith _cardName -> pure keyword_
  Keyword.ChooseABackground -> pure keyword_
  Keyword.DoctorsCompanion -> pure keyword_
  Keyword.Undaunted -> pure keyword_
  Keyword.Improvise -> pure keyword_
  Keyword.Aftermath -> pure keyword_
  Keyword.Embalm cost -> fmap Keyword.Embalm (keywordCost c cost)
  Keyword.Eternalize cost -> fmap Keyword.Eternalize (keywordCost c cost)
  Keyword.Afflict _natural -> pure keyword_
  Keyword.Ascend -> pure keyword_
  Keyword.Assist -> pure keyword_
  Keyword.JumpStart -> pure keyword_
  Keyword.Mentor -> pure keyword_
  Keyword.Afterlife _natural -> pure keyword_
  Keyword.Riot -> pure keyword_
  Keyword.Spectacle cost -> keywordLooksBack c HistoryRead.LifeLosses *> fmap Keyword.Spectacle (keywordCost c cost)
  Keyword.Escape cost -> fmap Keyword.Escape (keywordCost c cost)
  Keyword.Companion _ (CompanionCondition.CardsOverMinimum _) -> pure keyword_
  Keyword.Companion use (CompanionCondition.EachCard filter_) -> fmap (Keyword.Companion use . CompanionCondition.EachCard) (keywordFilter c filter_)
  Keyword.Companion use (CompanionCondition.DifferentNames filter_) -> fmap (Keyword.Companion use . CompanionCondition.DifferentNames) (keywordFilter c filter_)
  Keyword.Companion use (CompanionCondition.SharedCardType filter_) -> fmap (Keyword.Companion use . CompanionCondition.SharedCardType) (keywordFilter c filter_)
  Keyword.Foretell (KeywordCost.Stated cost) -> fmap (Keyword.Foretell . KeywordCost.Stated) (keywordCost c cost)
  Keyword.Foretell (KeywordCost.ManaCostReducedBy _) -> pure keyword_
  Keyword.Demonstrate -> pure keyword_
  Keyword.Daybound -> pure keyword_
  Keyword.Nightbound -> pure keyword_
  Keyword.Decayed -> pure keyword_
  Keyword.Cleave cost -> fmap Keyword.Cleave (keywordCost c cost)
  Keyword.Training -> pure keyword_
  Keyword.Compleated -> pure keyword_
  Keyword.Reconfigure costs -> fmap Keyword.Reconfigure (traverse (keywordCost c) costs)
  Keyword.Blitz cost -> fmap Keyword.Blitz (keywordCost c cost)
  Keyword.Casualty _casualty -> pure keyword_
  Keyword.ReadAhead -> keyword_ <$ keywordLooksBack c HistoryRead.Entries
  Keyword.BedtimeStory -> pure keyword_
  Keyword.FlipAhead -> pure keyword_
  Keyword.Ravenous -> pure keyword_
  Keyword.Squad (PaidCopies.MkPaidCopies cost nonlegendary) -> fmap (\paid -> Keyword.Squad (PaidCopies.MkPaidCopies paid nonlegendary)) (keywordCost c cost)
  Keyword.Prototype _prototype -> pure keyword_
  Keyword.ForMirrodin -> pure keyword_
  Keyword.Toxic _natural -> pure keyword_
  Keyword.Backup (Backup.MkBackup count kind printedAbove) -> (\kind' above -> Keyword.Backup (Backup.MkBackup count kind' (Set.fromList above))) <$> keywordCounterKind c kind <*> traverse (keywordNested c) (Set.toList printedAbove)
  Keyword.Bargain -> pure keyword_
  Keyword.Craft (Craft.MkCraft cost (ExileMaterials.MkExileMaterials count orMore whichObjects oneEach sharing)) -> fmap Keyword.Craft (Craft.MkCraft <$> keywordCost c cost <*> (ExileMaterials.MkExileMaterials count orMore <$> keywordFilter c whichObjects <*> traverse (keywordFilter c) oneEach <*> pure sharing))
  Keyword.Specialize (Specialize.MkSpecialize cost forms condition fromGraveyard) -> fmap (\cost' -> Keyword.Specialize (Specialize.MkSpecialize cost' forms condition fromGraveyard)) (keywordCost c cost)
  Keyword.Augment (Augment.MkAugment cost instantSpeed) -> fmap (\rewritten -> Keyword.Augment (Augment.MkAugment rewritten instantSpeed)) (keywordCost c cost)
  Keyword.Motivate cost -> fmap Keyword.Motivate (keywordCost c cost)
  Keyword.Ransom cost -> fmap Keyword.Ransom (keywordCost c cost)
  Keyword.Disguise cost -> fmap Keyword.Disguise (keywordCost c cost)
  Keyword.Plot cost -> fmap Keyword.Plot (keywordCost c cost)
  Keyword.ReverseMiracle cost -> fmap Keyword.ReverseMiracle (keywordCost c cost)
  Keyword.Scrycast cost -> fmap Keyword.Scrycast (keywordCost c cost)
  Keyword.Saddle _natural -> pure keyword_
  Keyword.Spree -> pure keyword_
  Keyword.Offspring (PaidCopies.MkPaidCopies cost nonlegendary) -> fmap (\paid -> Keyword.Offspring (PaidCopies.MkPaidCopies paid nonlegendary)) (keywordCost c cost)
  Keyword.Gift (Gift.TappedFish subtype) -> fmap (Keyword.Gift . Gift.TappedFish) (keywordSubtype c subtype)
  Keyword.Gift (Gift.Octopus subtype) -> fmap (Keyword.Gift . Gift.Octopus) (keywordSubtype c subtype)
  Keyword.Gift Gift.Card -> pure keyword_
  Keyword.Gift Gift.Food -> pure keyword_
  Keyword.Gift Gift.Treasure -> pure keyword_
  Keyword.Gift Gift.ExtraTurn -> pure keyword_
  Keyword.Gift (Gift.Conjured _name) -> pure keyword_
  Keyword.Freerunning cost -> keywordLooksBack c HistoryRead.Damage *> fmap Keyword.Freerunning (keywordCost c cost)
  Keyword.Impending (Impending.MkImpending counters cost) -> fmap (Keyword.Impending . Impending.MkImpending counters) (keywordCost c cost)
  Keyword.Exhaust -> pure keyword_
  Keyword.Spark -> keyword_ <$ keywordLooksBack c HistoryRead.Activations
  Keyword.Boast -> keyword_ <$ keywordLooksBack c HistoryRead.Attacks
  Keyword.PowerUp -> keyword_ <$ keywordLooksBack c HistoryRead.Entries
  Keyword.ClassLevel _classLevel -> pure keyword_
  Keyword.Forecast -> pure keyword_
  Keyword.StartYourEngines -> pure keyword_
  Keyword.JobSelect -> pure keyword_
  Keyword.Tiered -> pure keyword_
  Keyword.Exert (Exert.MkExert gate linked) -> fmap (\g -> Keyword.Exert (Exert.MkExert g linked)) (traverse (keywordFilter c) gate)
  Keyword.Enlist -> pure keyword_
  Keyword.Bestow cost -> fmap Keyword.Bestow (keywordCost c cost)
  Keyword.Station -> pure keyword_
  Keyword.Mutate cost -> fmap Keyword.Mutate (keywordCost c cost)
  Keyword.UmbraArmor -> pure keyword_
  Keyword.Retrace -> pure keyword_
  Keyword.Mayhem cost -> keywordLooksBack c HistoryRead.Discards *> fmap Keyword.Mayhem (traverse (keywordCost c) cost)
  Keyword.Madness (KeywordCost.Stated cost) -> fmap (Keyword.Madness . KeywordCost.Stated) (keywordCost c cost)
  Keyword.Madness (KeywordCost.ManaCostReducedBy _) -> pure keyword_
  Keyword.Rebound -> pure keyword_
  Keyword.Bank -> pure keyword_
  Keyword.Scavenge cost -> fmap Keyword.Scavenge (keywordCost c cost)
  Keyword.Encore cost -> fmap Keyword.Encore (keywordCost c cost)
  Keyword.Teamwork _natural -> pure keyword_
  Keyword.WebSlinging cost -> fmap Keyword.WebSlinging (keywordCost c cost)
  Keyword.Sneak cost -> fmap Keyword.Sneak (keywordCost c cost)
  Keyword.Increment -> pure keyword_
  Keyword.Storied -> pure keyword_
  Keyword.Mobilize n -> fmap Keyword.Mobilize (keywordCountChildren c n)
  Keyword.Firebending n -> fmap Keyword.Firebending (keywordCountChildren c n)
  Keyword.Transmute cost -> fmap Keyword.Transmute (keywordCost c cost)
  Keyword.Transfigure cost -> fmap Keyword.Transfigure (keywordCost c cost)
  Keyword.Ustujnin cost -> fmap Keyword.Ustujnin (keywordCost c cost)
  Keyword.Warp cost -> fmap Keyword.Warp (keywordCost c cost)
  Keyword.Disturb cost -> fmap Keyword.Disturb (keywordCost c cost)
  Keyword.Harmonize cost -> fmap Keyword.Harmonize (keywordCost c cost)
  Keyword.BeamMeUp (BeamMeUp.MkBeamMeUp cost unreturnable) -> fmap Keyword.BeamMeUp (BeamMeUp.MkBeamMeUp <$> keywordCost c cost <*> traverse (keywordFilter c) unreturnable)

-- | A keyword's N (CR 702.21b, 702.30a, 702.86a, 702.181a, 702.189a): only a
-- printed number and the object's own power hold no children.
keywordCountChildren :: (Applicative f) => KeywordChildren f -> KeywordCount.KeywordCount Keyword.Keyword -> f (KeywordCount.KeywordCount Keyword.Keyword)
keywordCountChildren c n = case n of
  KeywordCount.Fixed _ -> pure n
  KeywordCount.Power -> pure n
  KeywordCount.Tally (KeywordTally.MkKeywordTally within filter_) -> fmap KeywordCount.Tally (KeywordTally.MkKeywordTally <$> scopeChildren (keywordScope c) (keywordPlayer c) (keywordFilter c) within <*> keywordFilter c filter_)
  KeywordCount.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally whose kind) -> fmap (\counted -> KeywordCount.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally counted kind)) (keywordPlayer c whose)
  KeywordCount.LifeTotal whose -> fmap KeywordCount.LifeTotal (keywordPlayer c whose)
  KeywordCount.Devotion (Devotion.MkDevotion whose colors) -> fmap (\counted -> KeywordCount.Devotion (Devotion.MkDevotion counted colors)) (keywordPlayer c whose)
  KeywordCount.ObjectCounters kind -> fmap KeywordCount.ObjectCounters (keywordCounterKind c kind)

-- | One visitor per kind of child a Cost holds (CR 118.1). Its own record:
-- a cost is generic in its keyword, and its children (a counter kind, a
-- tally's colour) are not another record's.
data CostChildren keyword f = MkCostChildren
  { -- | A Filter a component holds, judged of the objects paid with.
    costFilter :: Filter.Filter keyword -> f (Filter.Filter keyword),
    -- | A counter kind a component adds or removes (CR 122.1), whole.
    costCounterKind :: CounterKind.CounterKind keyword -> f (CounterKind.CounterKind keyword),
    -- | The slot an unannounced amount is bound under (CR 107.3a, 601.2b), or
    -- that names the permanent a counter cost is on (CountersOnThis.holder).
    costSlot :: SlotName.SlotName -> f SlotName.SlotName,
    -- | The players a component has act (PlayersActCost.players).
    costPlayer :: PlayerRef.PlayerRef -> f PlayerRef.PlayerRef,
    -- | A colour word a component prints: a tally's mana symbols (CR 202.1),
    -- a token's colour (CR 111.3).
    costColor :: Color.Color -> f Color.Color,
    -- | A creature type a component prints: a token's (CR 111.4).
    costSubtype :: Subtype.Subtype -> f Subtype.Subtype,
    -- | The events the engine looks back over to pay the component.
    costLooksBack :: HistoryRead.HistoryRead -> f ()
  }

costLeaves :: (Applicative f) => CostChildren keyword f
costLeaves =
  MkCostChildren
    { costFilter = pure,
      costCounterKind = pure,
      costSlot = pure,
      costPlayer = pure,
      costColor = pure,
      costSubtype = pure,
      costLooksBack = const (pure ())
    }

-- | A Cost's children: its components', each through costComponentChildren.
-- The mana part holds no child.
costChildren :: (Applicative f) => CostChildren keyword f -> Cost.Cost keyword -> f (Cost.Cost keyword)
costChildren c (Cost.MkCost mana components) = Cost.MkCost mana <$> traverse (costComponentChildren c) components

-- | A CostComponent's children, its payload matched positionally.
costComponentChildren :: (Applicative f) => CostChildren keyword f -> CostComponent.CostComponent keyword -> f (CostComponent.CostComponent keyword)
costComponentChildren c component = case component of
  CostComponent.TapThis -> pure component
  CostComponent.UntapThis -> pure component
  CostComponent.ExertThis -> pure component
  CostComponent.SacrificeThis -> pure component
  CostComponent.ReturnThis -> pure component
  CostComponent.PayLife amount -> CostComponent.PayLife <$> costAmountChildren c amount
  CostComponent.PayComputedLife computed ->
    CostComponent.PayComputedLife <$> case computed of
      ComputedLife.PerCounterOnThis (LifePerCounter.MkLifePerCounter life kind) -> ComputedLife.PerCounterOnThis . LifePerCounter.MkLifePerCounter life <$> costCounterKind c kind
      ComputedLife.HalfLife _ -> pure computed
      ComputedLife.CommanderColorCount -> pure computed
      ComputedLife.CardsInHand -> pure computed
  CostComponent.Sacrifice (Sacrifice.MkSacrifice n criterion apart) -> fmap CostComponent.Sacrifice (Sacrifice.MkSacrifice <$> objectCountChildren c n <*> costFilter c criterion <*> pure apart)
  CostComponent.TapForTotalPower (TapForTotalPower.MkTapForTotalPower power criterion family act) -> fmap CostComponent.TapForTotalPower (TapForTotalPower.MkTapForTotalPower power <$> costFilter c criterion <*> pure family <*> pure act)
  CostComponent.TapPermanents (TapPermanents.MkTapPermanents n criterion sharing becoming) -> fmap CostComponent.TapPermanents (TapPermanents.MkTapPermanents <$> costAmountChildren c n <*> costFilter c criterion <*> pure sharing <*> pure becoming)
  CostComponent.ReturnPermanents (ReturnPermanents.MkReturnPermanents n criterion into) -> fmap CostComponent.ReturnPermanents (ReturnPermanents.MkReturnPermanents <$> costAmountChildren c n <*> costFilter c criterion <*> pure into)
  CostComponent.ExilePermanents (ExilePermanents.MkExilePermanents n criterion zone) -> fmap CostComponent.ExilePermanents ((\criterion' -> ExilePermanents.MkExilePermanents n criterion' zone) <$> costFilter c criterion)
  CostComponent.Unattach criterion -> CostComponent.Unattach <$> costFilter c criterion
  CostComponent.DiscardCards (DiscardCards.MkDiscardCards n criterion selection sharing apart) -> fmap CostComponent.DiscardCards (DiscardCards.MkDiscardCards <$> objectCountChildren c n <*> costFilter c criterion <*> pure selection <*> pure sharing <*> pure apart)
  CostComponent.DiscardThis _ -> pure component
  CostComponent.RevealThis -> pure component
  CostComponent.PutCardFromHandOntoBattlefield criterion -> CostComponent.PutCardFromHandOntoBattlefield <$> costFilter c criterion
  CostComponent.PayPlayerCounters kind amount -> CostComponent.PayPlayerCounters kind <$> costAmountChildren c amount
  -- CR 606.3: once per turn, so paying reads the turn's loyalty activations.
  CostComponent.AddLoyaltyToThis _ -> component <$ costLooksBack c HistoryRead.LoyaltyActivations
  CostComponent.RemoveLoyaltyFromThis amount -> CostComponent.RemoveLoyaltyFromThis <$ costLooksBack c HistoryRead.LoyaltyActivations <*> costAmountChildren c amount
  CostComponent.RemoveCountersFromThis counters -> CostComponent.RemoveCountersFromThis <$> countersOnThisChildren c counters
  CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents n which criterion spread partner) -> fmap CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents <$> objectCountChildren c n <*> whichCountersChildren c which <*> costFilter c criterion <*> pure spread <*> pure partner)
  CostComponent.PutCountersOnThis counters -> CostComponent.PutCountersOnThis <$> countersOnThisChildren c counters
  CostComponent.PutCountersOnPayer _ -> pure component
  CostComponent.Blight (BlightCost.MkBlightCost amount plain) -> fmap CostComponent.Blight (BlightCost.MkBlightCost <$> costAmountChildren c amount <*> traverse (chosenCountersChildren c) plain)
  CostComponent.Forage foods -> CostComponent.Forage <$> costFilter c foods
  CostComponent.RollDie _ -> pure component
  CostComponent.FlipCoin -> pure component
  CostComponent.PlayersAct acting -> (\action players -> CostComponent.PlayersAct acting {PlayersActCost.action = action, PlayersActCost.players = players}) <$> playerCostActionChildren c (PlayersActCost.action acting) <*> costPlayer c (PlayersActCost.players acting)
  CostComponent.AddMana _ -> pure component
  CostComponent.GainControl criterion -> CostComponent.GainControl <$> costFilter c criterion
  CostComponent.MoveThisFrom _ -> pure component
  CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard n criterion end players sharing) -> fmap CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard <$> objectCountChildren c n <*> costFilter c criterion <*> pure end <*> pure players <*> pure sharing)
  CostComponent.ExileMaterials (ExileMaterials.MkExileMaterials n orMore criterion oneEach sharing) -> fmap CostComponent.ExileMaterials (ExileMaterials.MkExileMaterials n orMore <$> costFilter c criterion <*> traverse (costFilter c) oneEach <*> pure sharing)
  CostComponent.ExileTopFromGraveyard (ExileTopFromGraveyard.MkExileTopFromGraveyard n criterion) -> CostComponent.ExileTopFromGraveyard . ExileTopFromGraveyard.MkExileTopFromGraveyard n <$> costFilter c criterion
  CostComponent.PutExiledIntoGraveyard criterion -> CostComponent.PutExiledIntoGraveyard <$> costFilter c criterion
  CostComponent.CollectEvidence role amount -> CostComponent.CollectEvidence role <$> costAmountChildren c amount
  CostComponent.CollectEvidenceOfTargets -> pure component
  CostComponent.ExileCardsTotalling (ExileCardsTotalling.MkExileCardsTotalling threshold comparison fewest tally criterion zone) -> fmap CostComponent.ExileCardsTotalling (ExileCardsTotalling.MkExileCardsTotalling <$> costAmountChildren c threshold <*> pure comparison <*> pure fewest <*> cardTallyChildren c tally <*> costFilter c criterion <*> pure zone)
  CostComponent.MoveCardsFromHand (MoveCardsFromHand.MkMoveCardsFromHand n criterion destination) -> fmap CostComponent.MoveCardsFromHand (MoveCardsFromHand.MkMoveCardsFromHand <$> costAmountChildren c n <*> costFilter c criterion <*> pure destination)
  CostComponent.RevealCardsFromHand (CardsFromHand.MkCardsFromHand n criterion sharing) -> fmap CostComponent.RevealCardsFromHand (CardsFromHand.MkCardsFromHand <$> objectCountChildren c n <*> costFilter c criterion <*> pure sharing)
  CostComponent.Behold (Behold.MkBehold n criterion chosen zone) -> fmap CostComponent.Behold ((\f -> Behold.MkBehold n f chosen zone) <$> costFilter c criterion)
  CostComponent.BeholdAndExile criterion -> CostComponent.BeholdAndExile <$> costFilter c criterion
  CostComponent.MoveTopOfLibrary _ -> pure component
  CostComponent.RevealTopOfLibrary _ -> pure component
  CostComponent.DrawCard -> pure component
  CostComponent.RevealSecretChoice -> pure component
  CostComponent.UnstoreResult _ -> pure component
  CostComponent.GiveUpLandPlay -> pure component
  CostComponent.GiveFromOutsideTheGame criterion -> CostComponent.GiveFromOutsideTheGame <$> costFilter c criterion
  CostComponent.FromOutsideTheGame payload -> (\criterion -> CostComponent.FromOutsideTheGame payload {FromOutsideTheGame.filter = criterion}) <$> costFilter c (FromOutsideTheGame.filter payload)
  CostComponent.ChooseOpponent _ -> pure component
  -- Unprinted: a listed subtype, left as written rather than through
  -- costSubtype. Parun.Codec.CostComponent refuses it.
  CostComponent.ChooseQuality quality -> CostComponent.ChooseQuality <$> chosenQualityChildren pure (costColor c) (costFilter c) quality
  CostComponent.Waterbend amount -> CostComponent.Waterbend <$> costAmountChildren c amount
  CostComponent.WaterbendInstead amounts -> CostComponent.WaterbendInstead <$> traverse (costAmountChildren c) amounts
  CostComponent.InsteadOfMana (ManaSubstitute.TapPermanent criterion) -> CostComponent.InsteadOfMana . ManaSubstitute.TapPermanent <$> costFilter c criterion
  CostComponent.InsteadOfMana (ManaSubstitute.SpendLoyalty criterion) -> CostComponent.InsteadOfMana . ManaSubstitute.SpendLoyalty <$> costFilter c criterion
  CostComponent.VariableAtLeast _ -> pure component
  CostComponent.VariableIs _ -> pure component
  CostComponent.OneInstruction _ -> pure component
  CostComponent.PayManaCostOf source ->
    CostComponent.PayManaCostOf <$> case source of
      ManaCostSource.PerCounterOnThis kind -> ManaCostSource.PerCounterOnThis <$> costCounterKind c kind
      ManaCostSource.OfObject _ -> pure source
      ManaCostSource.OfMovedCard -> pure source
      ManaCostSource.Amount amount -> ManaCostSource.Amount <$> costAmountChildren c amount

playerCostActionChildren :: (Applicative f) => CostChildren keyword f -> PlayerCostAction.PlayerCostAction -> f PlayerCostAction.PlayerCostAction
playerCostActionChildren c action = case action of
  PlayerCostAction.GainLife _ -> pure action
  PlayerCostAction.DrawCards _ -> pure action
  PlayerCostAction.CreateToken token ->
    (\colors subtypes -> PlayerCostAction.CreateToken token {VanillaCreatureToken.colors = Set.fromList colors, VanillaCreatureToken.subtypes = subtypes})
      <$> traverse (costColor c) (Set.toList (VanillaCreatureToken.colors token))
      <*> traverse (costSubtype c) (VanillaCreatureToken.subtypes token)

costAmountChildren :: (Applicative f) => CostChildren keyword f -> CostAmount.CostAmount -> f CostAmount.CostAmount
costAmountChildren c amount = case amount of
  CostAmount.Fixed _ -> pure amount
  CostAmount.Announced announced -> CostAmount.Announced <$> costSlot c announced
  CostAmount.PlayerCount _ -> pure amount

objectCountChildren :: (Applicative f) => CostChildren keyword f -> ObjectCount.ObjectCount -> f ObjectCount.ObjectCount
objectCountChildren c n = case n of
  ObjectCount.Exactly amount -> ObjectCount.Exactly <$> costAmountChildren c amount
  ObjectCount.Every -> pure n

whichCountersChildren :: (Applicative f) => CostChildren keyword f -> WhichCounters.WhichCounters keyword -> f (WhichCounters.WhichCounters keyword)
whichCountersChildren c which = case which of
  WhichCounters.OfKind kind -> WhichCounters.OfKind <$> costCounterKind c kind
  WhichCounters.OfAnyKind -> pure which

countersOnThisChildren :: (Applicative f) => CostChildren keyword f -> CountersOnThis.CountersOnThis keyword -> f (CountersOnThis.CountersOnThis keyword)
countersOnThisChildren c (CountersOnThis.MkCountersOnThis kind n holder) = CountersOnThis.MkCountersOnThis <$> costCounterKind c kind <*> costAmountChildren c n <*> traverse (costSlot c) holder

chosenCountersChildren :: (Applicative f) => CostChildren keyword f -> ChosenCounters.ChosenCounters keyword -> f (ChosenCounters.ChosenCounters keyword)
chosenCountersChildren c (ChosenCounters.MkChosenCounters kind criterion) = ChosenCounters.MkChosenCounters <$> costCounterKind c kind <*> costFilter c criterion

cardTallyChildren :: (Applicative f) => CostChildren keyword f -> CardTally.CardTally -> f CardTally.CardTally
cardTallyChildren c tally = case tally of
  CardTally.ManaValue -> pure tally
  CardTally.ManaSymbolsOf color -> CardTally.ManaSymbolsOf <$> costColor c color
  CardTally.CardTypes -> pure tally

-- | One visitor per kind of child a player effect (CR 611.1's third clause)
-- holds. Its payloads are matched positionally in playerEffectChildren; a type
-- visited whole has walks of its own outside the player effect.
data PlayerEffectChildren f = MkPlayerEffectChildren
  { -- | A Filter a field holds, judged of the objects it describes.
    playerFilter :: Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword),
    -- | A Quantity a field holds: a count a modifier repeats by, a free cast's
    -- mana value limit.
    playerQuantity :: Quantity.Quantity -> f Quantity.Quantity,
    -- | A die roll modifier's cost (CR 706.2a), whole.
    playerCost :: Cost.Cost Keyword.Keyword -> f (Cost.Cost Keyword.Keyword),
    -- | A cost component an effect adds to a cost (CR 118.8), whole.
    playerCostComponent :: CostComponent.CostComponent Keyword.Keyword -> f (CostComponent.CostComponent Keyword.Keyword),
    -- | The colour of mana symbols an addition is scaled by (CR 107.4).
    playerColor :: Color.Color -> f Color.Color,
    -- | A keyword an ability is designated by (CR 702), whole.
    playerDesignator :: KeywordDesignator.KeywordDesignator Keyword.Keyword -> f (KeywordDesignator.KeywordDesignator Keyword.Keyword),
    -- | What narrows a cost modifier's (CR 602.2b) or a prohibition's (CR 602.5)
    -- abilities, whole.
    playerActivations :: ActivationCriteria.ActivationCriteria Keyword.Keyword -> f (ActivationCriteria.ActivationCriteria Keyword.Keyword),
    -- | The zone a permission reaches into, whole.
    playerZone :: InZone.InZone -> f InZone.InZone,
    -- | A player an effect waits on (CR 104.2b).
    playerPlayer :: PlayerRef.PlayerRef -> f PlayerRef.PlayerRef,
    -- | The turn an "only the first" limit counts over (CR 500.1), whole.
    playerTurn :: TurnScope.TurnScope -> f TurnScope.TurnScope,
    -- | Which mana an effect keeps or spends (CR 106.4), whole.
    playerManaFilter :: ManaFilter.ManaFilter -> f ManaFilter.ManaFilter,
    -- | A spend-as-though clause (CR 609.4b), whole.
    playerSpending :: SpendManaAsThough.SpendManaAsThough -> f SpendManaAsThough.SpendManaAsThough,
    -- | What tapped-for mana may be spent on (CR 106.6), whole.
    playerManaRestriction :: ManaRestriction.ManaRestriction -> f ManaRestriction.ManaRestriction,
    -- | Which damage an effect matches (CR 120.1), whole.
    playerDamage :: DamagePattern.DamagePattern -> f DamagePattern.DamagePattern,
    -- | A keyword an effect gives a spell (CR 611.2f), whole.
    playerKeyword :: Keyword.Keyword -> f Keyword.Keyword,
    -- | A creature type an effect adds to a spell (CR 205.3m).
    playerCreatureSubtype :: Subtype.Subtype -> f Subtype.Subtype,
    -- | A cost to attack an effect installs (CR 508.1h), whole.
    playerAttackCost :: AttackCost.AttackCost -> f AttackCost.AttackCost,
    -- | A cost to block an effect installs (CR 509.1d), whole.
    playerBlockCost :: BlockCost.BlockCost -> f BlockCost.BlockCost,
    -- | The events the engine looks back over to apply the effect.
    playerLooksBack :: HistoryRead.HistoryRead -> f ()
  }

playerEffectLeaves :: (Applicative f) => PlayerEffectChildren f
playerEffectLeaves =
  MkPlayerEffectChildren
    { playerFilter = pure,
      playerQuantity = pure,
      playerCost = pure,
      playerCostComponent = pure,
      playerColor = pure,
      playerDesignator = pure,
      playerActivations = pure,
      playerZone = pure,
      playerPlayer = pure,
      playerTurn = pure,
      playerManaFilter = pure,
      playerSpending = pure,
      playerManaRestriction = pure,
      playerDamage = pure,
      playerKeyword = pure,
      playerCreatureSubtype = pure,
      playerAttackCost = pure,
      playerBlockCost = pure,
      playerLooksBack = const (pure ())
    }

playerEffectChildren :: (Applicative f) => PlayerEffectChildren f -> PlayerEffect.PlayerEffect -> f PlayerEffect.PlayerEffect
playerEffectChildren c effect = case effect of
  PlayerEffect.CantCastSpells -> pure effect
  PlayerEffect.CantActivateAbilities filter_ criteria -> PlayerEffect.CantActivateAbilities <$> playerFilter c filter_ <*> playerActivations c criteria
  -- CR 601.3's limit counts the turn's casts.
  PlayerEffect.CantCastMoreThan criterion limit counted -> PlayerEffect.CantCastMoreThan <$> playerFilter c criterion <*> pure limit <*> pure counted <* playerLooksBack c HistoryRead.Casts
  PlayerEffect.ModifyCost modifier -> PlayerEffect.ModifyCost <$> costModifierChildren c modifier
  PlayerEffect.AlternativeKeywordCost (AlternativeKeywordCost.MkAlternativeKeywordCost grantedBy criterion onlyFirst cost) ->
    fmap PlayerEffect.AlternativeKeywordCost (AlternativeKeywordCost.MkAlternativeKeywordCost <$> playerDesignator c grantedBy <*> playerFilter c criterion <*> traverse (onlyFirstChildren c HistoryRead.Activations) onlyFirst <*> playerCost c cost)
  PlayerEffect.PlayAdditionalLands allowance ->
    PlayerEffect.PlayAdditionalLands <$> case allowance of
      LandAllowance.Additional extra -> LandAllowance.Additional <$> playerQuantity c extra
      LandAllowance.AnyNumber -> pure allowance
  PlayerEffect.NoMaximumHandSize -> pure effect
  PlayerEffect.SetMaximumHandSize limit -> PlayerEffect.SetMaximumHandSize <$> playerQuantity c limit
  PlayerEffect.IncreaseMaximumHandSize _ -> pure effect
  PlayerEffect.IncreaseDevotion _ -> pure effect
  PlayerEffect.PoisonTolerance _ -> pure effect
  PlayerEffect.MultiplyCommanderDamage _ -> pure effect
  PlayerEffect.OneCommanderInCommandZone -> pure effect
  PlayerEffect.BargainsAnyPermanent -> pure effect
  PlayerEffect.KeepsJumpStartSpells -> pure effect
  PlayerEffect.MayChooseOneOrMoreModes -> pure effect
  PlayerEffect.SacrificesInterchangeably {} -> pure effect
  PlayerEffect.MaximumLifeTotal _ -> pure effect
  PlayerEffect.ReduceMaximumHandSize _ -> pure effect
  PlayerEffect.DontLoseUnspentMana which becomes -> PlayerEffect.DontLoseUnspentMana <$> playerManaFilter c which <*> traverse (manaTypeChildren (playerColor c)) becomes
  PlayerEffect.LoseLifeForUnspentMana -> pure effect
  PlayerEffect.MayPayLifeForMana _ _ -> pure effect
  PlayerEffect.MayPayLifeForSymbol _ -> pure effect
  PlayerEffect.SpendManaAsThough clause -> PlayerEffect.SpendManaAsThough <$> playerSpending c clause
  PlayerEffect.CantBeTargetedBy players quality kind -> (\q -> PlayerEffect.CantBeTargetedBy players q kind) <$> traverse (playerFilter c) quality
  PlayerEffect.HasProtectionFrom quality -> PlayerEffect.HasProtectionFrom <$> playerFilter c quality
  PlayerEffect.CastAsThoughItHadFlash filter_ onlyFirst -> PlayerEffect.CastAsThoughItHadFlash <$> playerFilter c filter_ <*> traverse (onlyFirstChildren c HistoryRead.Casts) onlyFirst
  PlayerEffect.MayPlayAsThoughItHadFlash filter_ -> PlayerEffect.MayPlayAsThoughItHadFlash <$> playerFilter c filter_
  PlayerEffect.KeywordRiderGrant (KeywordRiderGrant.MkKeywordRiderGrant abilities relaxes permanents) ->
    fmap PlayerEffect.KeywordRiderGrant (KeywordRiderGrant.MkKeywordRiderGrant <$> traverse (playerDesignator c) abilities <*> pure relaxes <*> playerFilter c permanents)
  PlayerEffect.LoyaltyGrant (LoyaltyGrant.MkLoyaltyGrant relaxes permanents ability) ->
    let -- CR 606.3: a once-per-turn grant is spent off the turn's activations.
        looksBack = case relaxes of
          LoyaltyClause.Window -> pure ()
          LoyaltyClause.OncePerTurn -> playerLooksBack c HistoryRead.Activations
          LoyaltyClause.TimesEachTurn _ -> playerLooksBack c HistoryRead.Activations
     in fmap PlayerEffect.LoyaltyGrant (LoyaltyGrant.MkLoyaltyGrant relaxes <$ looksBack <*> playerFilter c permanents <*> pure ability)
  PlayerEffect.MayActivateAsController permanents -> fmap PlayerEffect.MayActivateAsController (playerFilter c permanents)
  PlayerEffect.MayTapForMana (TapForMana.MkTapForMana permanents restriction) ->
    fmap PlayerEffect.MayTapForMana (TapForMana.MkTapForMana <$> playerFilter c permanents <*> traverse (playerManaRestriction c) restriction)
  PlayerEffect.CantBeCountered (CounterProhibition.MkCounterProhibition countered counterers) ->
    fmap PlayerEffect.CantBeCountered (CounterProhibition.MkCounterProhibition <$> playerFilter c countered <*> playerFilter c counterers)
  PlayerEffect.SpellsYouCast filter_ keywords -> PlayerEffect.SpellsYouCast <$> playerFilter c filter_ <*> traverse (playerKeyword c) keywords
  PlayerEffect.AdaptIgnoringCounters filter_ -> PlayerEffect.AdaptIgnoringCounters <$> playerFilter c filter_
  PlayerEffect.RestrictTargeting (TargetRestriction.MkTargetRestriction affected kind aimers only stance) ->
    fmap PlayerEffect.RestrictTargeting (TargetRestriction.MkTargetRestriction <$> playerFilter c affected <*> pure kind <*> playerFilter c aimers <*> traverse (playerFilter c) only <*> pure stance)
  PlayerEffect.TargetPastHexproof (HexproofExemption.MkHexproofExemption permanents players waives) ->
    fmap PlayerEffect.TargetPastHexproof (HexproofExemption.MkHexproofExemption <$> playerFilter c permanents <*> pure players <*> pure waives)
  PlayerEffect.DamageCantBePrevented damage -> PlayerEffect.DamageCantBePrevented <$> playerDamage c damage
  PlayerEffect.DamageCantBeRedirected damage -> PlayerEffect.DamageCantBeRedirected <$> playerDamage c damage
  PlayerEffect.DamageAsThoughSourceHad damage lent -> PlayerEffect.DamageAsThoughSourceHad <$> playerDamage c damage <*> playerKeyword c lent
  PlayerEffect.CantSearchLibraries _ -> pure effect
  PlayerEffect.SearchesTopOfLibraries _ -> pure effect
  PlayerEffect.StateBasedActionDoesntApply action exempted -> PlayerEffect.StateBasedActionDoesntApply action <$> playerFilter c exempted
  PlayerEffect.CantSetSchemesInMotion -> pure effect
  PlayerEffect.PhasesReversed -> pure effect
  PlayerEffect.TurnEffectsDontEnd -> pure effect
  PlayerEffect.StackReversed -> pure effect
  PlayerEffect.BlankPlanarDieRollsAreChaos -> pure effect
  PlayerEffect.DrawsFrom _ -> pure effect
  PlayerEffect.TurnOrderReversed -> pure effect
  PlayerEffect.LibraryTurnedOver -> pure effect
  PlayerEffect.DrawsDuringDrawSteps _ -> pure effect
  PlayerEffect.EntriesTrigger (EntriesTrigger.MkEntriesTrigger entrants bearers move triggering tapping) ->
    fmap PlayerEffect.EntriesTrigger (EntriesTrigger.MkEntriesTrigger <$> playerFilter c entrants <*> playerFilter c bearers <*> pure move <*> pure triggering <*> traverse (playerFilter c) tapping)
  PlayerEffect.BearersTrigger (BearersTrigger.MkBearersTrigger bearers abilities triggering) ->
    fmap PlayerEffect.BearersTrigger (BearersTrigger.MkBearersTrigger <$> playerFilter c bearers <*> traverse (playerDesignator c) abilities <*> pure triggering)
  PlayerEffect.ControlledWhileSearching -> pure effect
  PlayerEffect.YouChoose _ _ -> pure effect
  PlayerEffect.BlocksFromPiles -> pure effect
  PlayerEffect.TargetsAtRandom -> pure effect
  PlayerEffect.HasSubtype subtype -> fmap PlayerEffect.HasSubtype (playerCreatureSubtype c subtype)
  PlayerEffect.DeletesNameInitial -> pure effect
  PlayerEffect.ExilesFoundWhileSearching -> pure effect
  PlayerEffect.CantAttackWithCreatures _ -> pure effect
  PlayerEffect.CostToAttack cost -> PlayerEffect.CostToAttack <$> playerAttackCost c cost
  PlayerEffect.CostToBlock cost -> PlayerEffect.CostToBlock <$> playerBlockCost c cost
  PlayerEffect.CantCastMatching filter_ amount -> PlayerEffect.CantCastMatching <$> playerFilter c filter_ <*> traverse (playerQuantity c) amount
  PlayerEffect.CastOnlyAtSorcerySpeed -> pure effect
  PlayerEffect.MayForetellDuringAnyTurn -> pure effect
  PlayerEffect.CantPlayLands filter_ -> PlayerEffect.CantPlayLands <$> playerFilter c filter_
  PlayerEffect.PlayAsCopy (PlayAsCopy.MkPlayAsCopy cards original copiedFrom playedAs limit) -> fmap PlayerEffect.PlayAsCopy (PlayAsCopy.MkPlayAsCopy <$> playerFilter c cards <*> playerFilter c original <*> pure copiedFrom <*> pure playedAs <*> pure limit)
  PlayerEffect.CastFrom (CastFromZone.MkCastFromZone from matching limit verb pool additionalCosts reduction spending alternativeCost entersWith spellEnters exiledInstead amount creatureTypes outsideTheGame asThoughYours spendOnly intoCommanderGames) ->
    fmap PlayerEffect.CastFrom (CastFromZone.MkCastFromZone <$> traverse (playerZone c) from <*> playerFilter c matching <*> pure limit <*> pure verb <*> pure pool <*> traverse (playerCostComponent c) additionalCosts <*> pure reduction <*> pure spending <*> pure alternativeCost <*> traverse (\(WithCounters.MkWithCounters counters) -> WithCounters.MkWithCounters <$> traverse (playerQuantity c) counters) entersWith <*> pure spellEnters <*> pure exiledInstead <*> traverse (playerQuantity c) amount <*> traverseSet (playerCreatureSubtype c) creatureTypes <*> pure outsideTheGame <*> pure asThoughYours <*> pure spendOnly <*> pure intoCommanderGames)
  PlayerEffect.PlayLandsFrom from -> PlayerEffect.PlayLandsFrom <$> playerZone c from
  PlayerEffect.PlotFrom (PlotFromZone.MkPlotFromZone from matching) ->
    fmap PlayerEffect.PlotFrom (PlotFromZone.MkPlotFromZone <$> playerZone c from <*> playerFilter c matching)
  PlayerEffect.PayRatherThanManaCost (FreeCast.MkFreeCast spells price instead amount from onlyNth limit asThoughFlash) ->
    fmap PlayerEffect.PayRatherThanManaCost (FreeCast.MkFreeCast <$> playerFilter c spells <*> pure price <*> traverse (playerCostComponent c) instead <*> traverse (playerQuantity c) amount <*> pure from <*> traverse (onlyNthChildren c HistoryRead.Casts) onlyNth <*> pure limit <*> pure asThoughFlash)
  PlayerEffect.CantGetCounters _ -> pure effect
  -- CR 705.3: "the first coin you flip each turn" counts the turn's flips.
  PlayerEffect.StateCoinFlip (StatedFlip.MkStatedFlip _ _ firstEachTurn) -> effect <$ Monad.when firstEachTurn (playerLooksBack c HistoryRead.CoinFlips)
  PlayerEffect.ModifyDieRoll (ModifiedRoll.MkModifiedRoll sides natural modifier cost limit) ->
    fmap PlayerEffect.ModifyDieRoll (ModifiedRoll.MkModifiedRoll sides natural modifier <$> traverse (playerCost c) cost <*> pure limit)
  PlayerEffect.AdditionalVotes _ -> pure effect
  PlayerEffect.AdditionalSurveilCards _ -> pure effect
  PlayerEffect.PutTappedAsYouCascade filter_ -> PlayerEffect.PutTappedAsYouCascade <$> playerFilter c filter_
  PlayerEffect.Cant forbidden -> case forbidden of
    ForbiddenAct.PayToCastOrActivate (ForbiddenPayment.Sacrificing criterion) which ->
      (\f -> PlayerEffect.Cant (ForbiddenAct.PayToCastOrActivate (ForbiddenPayment.Sacrificing f) which)) <$> playerFilter c criterion
    ForbiddenAct.PayToCastOrActivate ForbiddenPayment.PayingLife _ -> pure effect
    ForbiddenAct.GainLife -> pure effect
    ForbiddenAct.LoseLife _ -> pure effect
    ForbiddenAct.MoreThanEachTurn {} -> pure effect
    ForbiddenAct.BecomeMonarch -> pure effect
    ForbiddenAct.RemovePlayerCounters _ -> pure effect
    ForbiddenAct.BecomeDaytime _ -> pure effect
    ForbiddenAct.CommitCrime -> pure effect
    ForbiddenAct.CastForAlternativeCost -> pure effect
    ForbiddenAct.BlockWithMoreThan _ -> pure effect
    ForbiddenAct.CausedTo (ForbiddenCausing.MkForbiddenCausing act cause kind matching) ->
      PlayerEffect.Cant . ForbiddenAct.CausedTo . ForbiddenCausing.MkForbiddenCausing act cause kind <$> playerFilter c matching
  PlayerEffect.Precluded _ -> pure effect
  PlayerEffect.WinsOnceGone gone -> fmap PlayerEffect.WinsOnceGone (traverse (playerPlayer c) gone)
  PlayerEffect.Shows grant -> (\matching -> PlayerEffect.Shows grant {Shows.matching = matching}) <$> traverse (playerFilter c) (Shows.matching grant)
  PlayerEffect.RevealsDraw _ -> pure effect

-- | An "only the first (or nth) each turn" limit's children: the turn it
-- counts over, and the events it counts.
onlyFirstChildren :: (Applicative f) => PlayerEffectChildren f -> HistoryRead.HistoryRead -> TurnScope.TurnScope -> f TurnScope.TurnScope
onlyFirstChildren c counted turn = playerLooksBack c counted *> playerTurn c turn

onlyNthChildren :: (Applicative f) => PlayerEffectChildren f -> HistoryRead.HistoryRead -> TurnOrdinal.TurnOrdinal -> f TurnOrdinal.TurnOrdinal
onlyNthChildren c counted (TurnOrdinal.MkTurnOrdinal turn n) = flip TurnOrdinal.MkTurnOrdinal n <$> onlyFirstChildren c counted turn

-- | A cost modifier's children (CR 601.2f, 602.2b).
costModifierChildren :: (Applicative f) => PlayerEffectChildren f -> CostModifier.CostModifier -> f CostModifier.CostModifier
costModifierChildren c (CostModifier.MkCostModifier subject matching whichTargets leastTargets perTarget perEach countedAgainst onlyNth change) =
  CostModifier.MkCostModifier
    <$> costSubjectChildren c subject
    <*> playerFilter c matching
    <*> traverse (playerFilter c) whichTargets
    <*> pure leastTargets
    <*> traverse (perTargetChildren c) perTarget
    <*> traverse (playerQuantity c) perEach
    <*> pure countedAgainst
    <*> traverse (\nth -> maybe (pure nth) (\counted -> onlyNthChildren c counted nth) (costSubjectHistory subject)) onlyNth
    <*> costChangeChildren c change

-- | The turn's history a cost modifier's "only the nth" reads: CR 601.2i's
-- casts for a spell, CR 602.2's activations for an ability. None for a
-- special action or a keyword's cost, which Parun.Codec.CostModifier refuses an
-- ordinal.
costSubjectHistory :: CostSubject.CostSubject -> Maybe HistoryRead.HistoryRead
costSubjectHistory subject = case subject of
  CostSubject.Spells -> Just HistoryRead.Casts
  CostSubject.Activations _ -> Just HistoryRead.Activations
  CostSubject.SpecialActions _ -> Nothing
  CostSubject.KeywordCosts _ -> Nothing

costSubjectChildren :: (Applicative f) => PlayerEffectChildren f -> CostSubject.CostSubject -> f CostSubject.CostSubject
costSubjectChildren c subject = case subject of
  CostSubject.Spells -> pure subject
  CostSubject.Activations criteria -> CostSubject.Activations <$> playerActivations c criteria
  CostSubject.SpecialActions _ -> pure subject
  CostSubject.KeywordCosts _ -> pure subject

-- | How a cost modifier counts targets (CR 601.2f).
perTargetChildren :: (Applicative f) => PlayerEffectChildren f -> PerTarget.PerTarget -> f PerTarget.PerTarget
perTargetChildren c (PerTarget.MkPerTarget matching each) = PerTarget.MkPerTarget <$> playerFilter c matching <*> traverse (playerQuantity c) each

costChangeChildren :: (Applicative f) => PlayerEffectChildren f -> CostChange.CostChange -> f CostChange.CostChange
costChangeChildren c change = case change of
  CostChange.Increase _ -> pure change
  CostChange.AtLeast _ -> pure change
  CostChange.Reduce reduction -> CostChange.Reduce <$> appliedReductionChildren c reduction
  CostChange.Add (CostAddition.MkCostAddition components scale optional entersWith arms) -> fmap CostChange.Add (CostAddition.MkCostAddition <$> traverse (playerCostComponent c) components <*> costScaleChildren c scale <*> traverse (appliedReductionChildren c) optional <*> traverse (\(WithCounters.MkWithCounters counters) -> WithCounters.MkWithCounters <$> traverse (playerQuantity c) counters) entersWith <*> pure arms)

-- | A reduction's confinement names mana; its amount is symbols, which no text
-- change reaches (CR 612.2).
appliedReductionChildren :: (Applicative f) => PlayerEffectChildren f -> AppliedReduction.AppliedReduction -> f AppliedReduction.AppliedReduction
appliedReductionChildren c (AppliedReduction.MkAppliedReduction amount atLeast reducesOnly orElse) =
  (\confined -> AppliedReduction.MkAppliedReduction amount atLeast confined orElse) <$> traverse (playerManaFilter c) reducesOnly

costScaleChildren :: (Applicative f) => PlayerEffectChildren f -> CostScale.CostScale -> f CostScale.CostScale
costScaleChildren c scale = case scale of
  CostScale.Once -> pure scale
  CostScale.PerColoredSymbol color -> CostScale.PerColoredSymbol <$> playerColor c color

-- | One visitor per kind of child a replacement effect (CR 614.1) holds. Its
-- event classes' payloads are matched positionally in
-- replacementEffectChildren; a type visited whole has walks of its own
-- outside the replacement effect.
data ReplacementChildren card ability effect f = MkReplacementChildren
  { -- | A Filter a field holds, judged of the objects it describes.
    replacementFilter :: Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword),
    -- | A Quantity a field holds: a scaling's addend, a ceiling, a count.
    replacementQuantity :: Quantity.Quantity -> f Quantity.Quantity,
    -- | An effect the replacement runs: instead, as a rider, or when you do.
    replacementEffect :: effect -> f effect,
    -- | An ability an entering permanent gains (CR 614.1c).
    replacementAbility :: ability -> f ability,
    -- | A token a token replacement adds (CR 614.1a).
    replacementCard :: card -> f card,
    -- | A keyword an entering permanent gains (CR 614.1c).
    replacementKeyword :: Keyword.Keyword -> f Keyword.Keyword,
    -- | A subtype an entry option adds (CR 208.2b) or a choice of a quality lists (CR 205.3).
    replacementSubtype :: Subtype.Subtype -> f Subtype.Subtype,
    -- | A colour a choice of a quality lists (CR 105.1), or a mana replacement
    -- states as a word (CR 106.12b).
    replacementColor :: Color.Color -> f Color.Color,
    -- | A counter kind (CR 122.1), whole.
    replacementCounterKind :: CounterKind.CounterKind Keyword.Keyword -> f (CounterKind.CounterKind Keyword.Keyword),
    -- | The cost a turn-up procedure must have paid (CR 702.37b), whole: engine-baked.
    replacementProcedureCost :: Cost.Cost Keyword.Keyword -> f (Cost.Cost Keyword.Keyword),
    -- | Whose object, event or turn the replacement watches (CR 109.5), whole.
    replacementWhose :: ControllerRelation.ControllerRelation -> f ControllerRelation.ControllerRelation,
    -- | Where redirected damage goes (CR 614.9), whole.
    replacementRecipient :: Recipient.Recipient -> f Recipient.Recipient,
    -- | Which damage the replacement watches (CR 120.1), whole.
    replacementDamage :: DamagePattern.DamagePattern -> f DamagePattern.DamagePattern,
    -- | Counters an object enters or turns up with (CR 614.1c), whole.
    replacementCounters :: WithCounters.WithCounters -> f WithCounters.WithCounters,
    -- | An "as a copy" rewrite (CR 707.5), whole.
    replacementCopy :: AsCopy.AsCopy ability effect -> f (AsCopy.AsCopy ability effect),
    -- | The events the engine looks back over to apply the replacement.
    replacementLooksBack :: HistoryRead.HistoryRead -> f (),
    -- | A Condition a rewrite asks as it applies (CR 614.1c), whole.
    replacementCondition :: Condition.Condition -> f Condition.Condition
  }

replacementLeaves :: (Applicative f) => ReplacementChildren card ability effect f
replacementLeaves =
  MkReplacementChildren
    { replacementFilter = pure,
      replacementQuantity = pure,
      replacementEffect = pure,
      replacementAbility = pure,
      replacementCard = pure,
      replacementKeyword = pure,
      replacementSubtype = pure,
      replacementColor = pure,
      replacementCounterKind = pure,
      replacementProcedureCost = pure,
      replacementWhose = pure,
      replacementRecipient = pure,
      replacementDamage = pure,
      replacementCounters = pure,
      replacementCopy = pure,
      replacementLooksBack = const (pure ()),
      replacementCondition = pure
    }

replacementEffectChildren :: (Applicative f) => ReplacementChildren card ability effect f -> ReplacementEffect.ReplacementEffect card ability effect -> f (ReplacementEffect.ReplacementEffect card ability effect)
replacementEffectChildren c replacement = case replacement of
  ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR (ZoneChangePattern.MkZoneChangePattern whenDestination whose what discarded causedBy resolving) destination revealing shuffling position optional counters riders) ->
    fmap ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR <$> (ZoneChangePattern.MkZoneChangePattern whenDestination <$> replacementWhose c whose <*> replacementFilter c what <*> pure discarded <*> pure causedBy <*> pure resolving) <*> pure destination <*> pure revealing <*> pure shuffling <*> pure position <*> pure optional <*> traverse (replacementCounters c) counters <*> traverse (replacementEffect c) riders)
  ReplacementEffect.EntryR (EntryR.MkEntryR matching rewrite) -> fmap ReplacementEffect.EntryR (EntryR.MkEntryR <$> replacementFilter c matching <*> entryRewriteChildren c rewrite)
  ReplacementEffect.DamageR (DamageR.MkDamageR matching rewrite riders optional eachSource) ->
    fmap ReplacementEffect.DamageR (DamageR.MkDamageR <$> replacementDamage c matching <*> damageRewriteChildren c rewrite <*> traverse (replacementEffect c) riders <*> pure optional <*> pure eachSource)
  ReplacementEffect.DestructionR (DestructionR.MkDestructionR matching rewrite) -> fmap ReplacementEffect.DestructionR (DestructionR.MkDestructionR <$> traverse (replacementFilter c) matching <*> destructionRewriteChildren c rewrite)
  ReplacementEffect.CounterR (CounterR.MkCounterR (CounterPattern.MkCounterPattern kind subject whose onWhat onWho playerKind) scaling barsAdditional perCoin) ->
    fmap ReplacementEffect.CounterR (CounterR.MkCounterR <$> (CounterPattern.MkCounterPattern <$> traverse (replacementCounterKind c) kind <*> counterSubjectChildren c subject <*> replacementWhose c whose <*> replacementFilter c onWhat <*> traverse (replacementWhose c) onWho <*> pure playerKind) <*> scalingChildren c scaling <*> pure barsAdditional <*> pure perCoin)
  ReplacementEffect.TokenR (TokenR.MkTokenR (TokenPattern.MkTokenPattern creator whose whatToken effectsOnly firstEachTurn) scaling plus underYourControl optional) ->
    fmap ReplacementEffect.TokenR (TokenR.MkTokenR <$> (TokenPattern.MkTokenPattern <$> replacementWhose c creator <*> replacementWhose c whose <*> replacementFilter c whatToken <*> pure effectsOnly <*> pure firstEachTurn) <*> traverse (scalingChildren c) scaling <*> traverse (tokenPlusChildren c) plus <*> pure underYourControl <*> pure optional)
  ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR matching requiring paying rewrite) ->
    fmap ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR <$> replacementFilter c matching <*> pure requiring <*> traverse (replacementProcedureCost c) paying <*> turnUpRewriteChildren c rewrite)
  ReplacementEffect.AttachR (AttachR.MkAttachR matching rewrite) -> fmap ReplacementEffect.AttachR (AttachR.MkAttachR <$> replacementFilter c matching <*> attachRewriteChildren c rewrite)
  ReplacementEffect.TransformR (TransformR.MkTransformR matching rewrite) -> fmap ReplacementEffect.TransformR (TransformR.MkTransformR <$> replacementFilter c matching <*> transformRewriteChildren c rewrite)
  ReplacementEffect.SetInMotionR relation -> pure (ReplacementEffect.SetInMotionR relation)
  ReplacementEffect.UntapR (UntapR.MkUntapR matching during rewrite) -> fmap ReplacementEffect.UntapR (UntapR.MkUntapR <$> traverse (replacementFilter c) matching <*> pure during <*> untapRewriteChildren c rewrite)
  ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR (LifeLossPattern.MkLifeLossPattern whose cause) rewrite) ->
    fmap ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR <$> (LifeLossPattern.MkLifeLossPattern <$> replacementWhose c whose <*> pure cause) <*> lifeLossRewriteChildren c rewrite)
  ReplacementEffect.LifeGainR (LifeGainR.MkLifeGainR whose whichCause rewrite) -> fmap ReplacementEffect.LifeGainR (LifeGainR.MkLifeGainR <$> replacementWhose c whose <*> pure whichCause <*> lifeGainRewriteChildren c rewrite)
  ReplacementEffect.CounterLossR (CounterLossR.MkCounterLossR onWhat kind floor_) ->
    fmap ReplacementEffect.CounterLossR (CounterLossR.MkCounterLossR <$> replacementFilter c onWhat <*> replacementCounterKind c kind <*> pure floor_)
  -- CR 504.1: "except the first in your draw step" reads the turn's log back to the step's beginning.
  ReplacementEffect.DrawR (DrawR.MkDrawR whose exceptFirst firstEachTurn exceptFirstEachTurn sourceKeyword sourceFilter rewrite) ->
    fmap ReplacementEffect.DrawR (DrawR.MkDrawR <$> replacementWhose c whose <*> (exceptFirst <$ Monad.when exceptFirst (replacementLooksBack c HistoryRead.StepBegins)) <*> pure firstEachTurn <*> pure exceptFirstEachTurn <*> pure sourceKeyword <*> traverse (replacementFilter c) sourceFilter <*> drawRewriteChildren c rewrite)
  ReplacementEffect.DrawCountR (DrawCountR.MkDrawCountR whose atLeast rewrite) -> fmap ReplacementEffect.DrawCountR (DrawCountR.MkDrawCountR <$> replacementWhose c whose <*> pure atLeast <*> pure rewrite)
  ReplacementEffect.InstructionR (InstructionR.MkInstructionR instruction whose spellFilter rewrite) ->
    fmap ReplacementEffect.InstructionR (InstructionR.MkInstructionR instruction <$> replacementWhose c whose <*> traverse (replacementFilter c) spellFilter <*> instructionRewriteChildren c rewrite)
  ReplacementEffect.DieRollR (DieRollR.MkDieRollR whose rewrite) -> fmap ReplacementEffect.DieRollR (DieRollR.MkDieRollR <$> replacementWhose c whose <*> pure rewrite)
  ReplacementEffect.PerformerR (PerformerR.MkPerformerR instruction performer rewrite) ->
    fmap ReplacementEffect.PerformerR (PerformerR.MkPerformerR instruction <$> replacementFilter c performer <*> instructionRewriteChildren c rewrite)
  ReplacementEffect.GameLossR (GameLossR.MkGameLossR whose instead) -> fmap ReplacementEffect.GameLossR (GameLossR.MkGameLossR <$> replacementWhose c whose <*> traverse (replacementEffect c) instead)
  ReplacementEffect.CounteringR (CounteringR.MkCounteringR whose instead) -> fmap ReplacementEffect.CounteringR (CounteringR.MkCounteringR <$> replacementWhose c whose <*> traverse (replacementEffect c) instead)
  ReplacementEffect.PlaneswalkR (PlaneswalkR.MkPlaneswalkR whose cause rewrite) ->
    fmap ReplacementEffect.PlaneswalkR (PlaneswalkR.MkPlaneswalkR <$> replacementWhose c whose <*> pure cause <*> planeswalkRewriteChildren c rewrite)
  ReplacementEffect.ManaR (ManaR.MkManaR matching produces amount atLeast producer whose which everyone) -> fmap ReplacementEffect.ManaR (ManaR.MkManaR <$> replacementFilter c matching <*> traverse (manaInsteadChildren (replacementColor c)) produces <*> pure amount <*> pure atLeast <*> pure producer <*> pure whose <*> manaFilterChildren (replacementColor c) which <*> pure everyone)
  ReplacementEffect.BonusR f -> ReplacementEffect.BonusR <$> replacementFilter c f
  ReplacementEffect.PhaseR (PhaseR.MkPhaseR (PhasePattern.MkPhasePattern which whose) rewrite) ->
    fmap ReplacementEffect.PhaseR (PhaseR.MkPhaseR . PhasePattern.MkPhasePattern which <$> replacementWhose c whose <*> phaseRewriteChildren c rewrite)

-- | What an entry replacement does (CR 614.1c, 614.1d).
entryRewriteChildren :: (Applicative f) => ReplacementChildren card ability effect f -> EntryRewrite.EntryRewrite ability effect -> f (EntryRewrite.EntryRewrite ability effect)
entryRewriteChildren c rewrite = case rewrite of
  EntryRewrite.AsCopy copy -> EntryRewrite.AsCopy <$> replacementCopy c copy
  EntryRewrite.ChoiceOf options -> EntryRewrite.ChoiceOf <$> traverse (entryOptionChildren c) options
  EntryRewrite.ChoiceByCoinFlip (EntryFlip.MkEntryFlip heads tails) -> fmap EntryRewrite.ChoiceByCoinFlip (EntryFlip.MkEntryFlip <$> entryOptionChildren c heads <*> entryOptionChildren c tails)
  EntryRewrite.ChooseQuality chooser quality -> EntryRewrite.ChooseQuality chooser <$> chosenQualityChildren (replacementSubtype c) (replacementColor c) (replacementFilter c) quality
  EntryRewrite.ChoosePlayer {} -> pure rewrite
  EntryRewrite.ChooseCardNames names -> EntryRewrite.ChooseCardNames <$> replacementFilter c names
  EntryRewrite.WithCounters counters -> EntryRewrite.WithCounters <$> replacementCounters c counters
  EntryRewrite.ChoiceOfCounters (ChoiceOfCounters.MkChoiceOfCounters pool count) -> EntryRewrite.ChoiceOfCounters <$> (ChoiceOfCounters.MkChoiceOfCounters <$> replacementCounters c pool <*> pure count)
  EntryRewrite.EntersWith (EntersWith.MkEntersWith counters keywords abilities creatureTypes) ->
    fmap EntryRewrite.EntersWith (EntersWith.MkEntersWith <$> traverse (replacementCounters c) counters <*> traverseSet (replacementKeyword c) keywords <*> traverse (replacementAbility c) abilities <*> traverseSet (replacementSubtype c) creatureTypes)
  EntryRewrite.UnderControlOf _ -> pure rewrite
  EntryRewrite.ActOnPermanents (ActOnPermanents.MkActOnPermanents filter_ kind each act extent size) ->
    fmap EntryRewrite.ActOnPermanents (ActOnPermanents.MkActOnPermanents <$> replacementFilter c filter_ <*> traverse (replacementCounterKind c) kind <*> replacementQuantity c each <*> pure act <*> pure extent <*> traverse (characteristicPTChildren (replacementQuantity c)) size)
  EntryRewrite.PayToEnter (PayToEnter.MkPayToEnter count filter_ by) -> fmap EntryRewrite.PayToEnter (PayToEnter.MkPayToEnter count <$> replacementFilter c filter_ <*> pure by)
  EntryRewrite.ExileFromGraveyard (ExileFromGraveyard.MkExileFromGraveyard filter_ players count orGraveyard kinds each) ->
    fmap EntryRewrite.ExileFromGraveyard (ExileFromGraveyard.MkExileFromGraveyard <$> replacementFilter c filter_ <*> pure players <*> howManyChildren (replacementQuantity c) count <*> pure orGraveyard <*> traverse (replacementCounterKind c) kinds <*> replacementQuantity c each)
  EntryRewrite.WithCounterOfEachKind filter_ -> EntryRewrite.WithCounterOfEachKind <$> replacementFilter c filter_
  EntryRewrite.EntersAttachedTo filter_ -> EntryRewrite.EntersAttachedTo <$> replacementFilter c filter_
  EntryRewrite.MergeInto filter_ -> EntryRewrite.MergeInto <$> replacementFilter c filter_
  EntryRewrite.NameIt _ -> pure rewrite
  EntryRewrite.Riot -> pure rewrite
  EntryRewrite.ReadAhead -> pure rewrite
  EntryRewrite.Unleash -> pure rewrite
  EntryRewrite.ChooseSide -> pure rewrite
  EntryRewrite.Sunburst -> pure rewrite
  EntryRewrite.ModularSunburst -> pure rewrite
  -- CR 702.54a: bloodthirst reads whether an opponent was dealt damage this turn.
  EntryRewrite.Bloodthirst _ -> rewrite <$ replacementLooksBack c HistoryRead.Damage
  EntryRewrite.RevealAnyNumber (RevealAnyNumber.MkRevealAnyNumber filter_ each coEntering) -> fmap EntryRewrite.RevealAnyNumber (RevealAnyNumber.MkRevealAnyNumber <$> replacementFilter c filter_ <*> pure each <*> pure coEntering)
  EntryRewrite.Tribute _ -> pure rewrite
  EntryRewrite.Compleated _ -> pure rewrite
  EntryRewrite.EntersTapState _ -> pure rewrite
  EntryRewrite.Prepared -> pure rewrite
  EntryRewrite.EntersAttacking -> pure rewrite
  EntryRewrite.OrTapped (OrTapped.MkOrTapped price unless_ counters) -> fmap EntryRewrite.OrTapped (OrTapped.MkOrTapped <$> entryPriceChildren c price <*> traverse (replacementCondition c) unless_ <*> traverse (replacementCounters c) counters)
  EntryRewrite.PayAnyLife cap -> EntryRewrite.PayAnyLife <$> traverse (replacementQuantity c) cap
  EntryRewrite.EntersTransformed -> pure rewrite
  EntryRewrite.RunEffects run effects -> EntryRewrite.RunEffects run <$> traverse (replacementEffect c) effects
  EntryRewrite.InOrder optional rewrites -> EntryRewrite.InOrder optional <$> traverse (entryRewriteChildren c) rewrites

qualityChooserChildren :: (Applicative f) => (PlayerRef.PlayerRef -> f PlayerRef.PlayerRef) -> QualityChooser.QualityChooser -> f QualityChooser.QualityChooser
qualityChooserChildren onSeat chooser = case chooser of
  QualityChooser.Player ref -> QualityChooser.Player <$> onSeat ref
  QualityChooser.EachPlayer ref distinct -> (\seats -> QualityChooser.EachPlayer seats distinct) <$> onSeat ref

-- | The subtypes a choice of a quality lists or excludes (CR 205.3), the colours
-- it lists (CR 105.1) and the Filter a choice of an exiled card or a card name states: its
-- children, as a card type, a number and a CR 614.12c anchor word hold none.
chosenQualityChildren :: (Applicative f) => (Subtype.Subtype -> f Subtype.Subtype) -> (Color.Color -> f Color.Color) -> (Filter.Filter keyword -> f (Filter.Filter keyword)) -> ChosenQuality.ChosenQuality keyword -> f (ChosenQuality.ChosenQuality keyword)
chosenQualityChildren onListed onListedColor onCards quality = case quality of
  ChosenQuality.Colors range colorless among selection -> (\x -> ChosenQuality.Colors range colorless x selection) <$> traverse (traverse onListedColor) among
  ChosenQuality.Subtype (SubtypeChoice.MkSubtypeChoice ordinal distinct family except among selection) -> fmap ChosenQuality.Subtype $ SubtypeChoice.MkSubtypeChoice ordinal distinct family <$> traverse onListed except <*> traverse (traverse onListed) among <*> pure selection
  ChosenQuality.CardType {} -> pure quality
  ChosenQuality.Number {} -> pure quality
  ChosenQuality.Parity -> pure quality
  ChosenQuality.Word _ -> pure quality
  ChosenQuality.Letter {} -> pure quality
  ChosenQuality.ExiledCard pile cards -> ChosenQuality.ExiledCard pile <$> onCards cards
  ChosenQuality.CardName names -> ChosenQuality.CardName <$> onCards names
  ChosenQuality.Keyword holders -> ChosenQuality.Keyword <$> onCards holders
  ChosenQuality.Printed {} -> pure quality
  ChosenQuality.RandomCard cards -> ChosenQuality.RandomCard <$> onCards cards

-- | One option an entering permanent may be (CR 208.2b).
entryOptionChildren :: (Applicative f) => ReplacementChildren card ability effect f -> EntryOption.EntryOption ability -> f (EntryOption.EntryOption ability)
entryOptionChildren c (EntryOption.MkEntryOption size keywords abilities subtypes cardTypes) =
  EntryOption.MkEntryOption size <$> traverseSet (replacementKeyword c) keywords <*> traverse (replacementAbility c) abilities <*> traverseSet (replacementSubtype c) subtypes <*> pure cardTypes

-- | The price an entering permanent's controller may pay to avoid entering tapped (CR 614.1c).
entryPriceChildren :: (Applicative f) => ReplacementChildren card ability effect f -> EntryPrice.EntryPrice -> f EntryPrice.EntryPrice
entryPriceChildren c price = case price of
  EntryPrice.PayLife _ -> pure price
  EntryPrice.Reveal filter_ -> EntryPrice.Reveal <$> replacementFilter c filter_
  EntryPrice.Behold filter_ -> EntryPrice.Behold <$> replacementFilter c filter_
  EntryPrice.ReturnToHand filter_ -> EntryPrice.ReturnToHand <$> replacementFilter c filter_
  EntryPrice.PutExiledIntoGraveyard (ExiledToGraveyard.MkExiledToGraveyard count filter_) -> EntryPrice.PutExiledIntoGraveyard . ExiledToGraveyard.MkExiledToGraveyard count <$> replacementFilter c filter_

-- | What a damage replacement or prevention does (CR 614.1a, 615.1a).
damageRewriteChildren :: (Applicative f) => ReplacementChildren card ability effect f -> DamageRewrite.DamageRewrite effect -> f (DamageRewrite.DamageRewrite effect)
damageRewriteChildren c rewrite = case rewrite of
  DamageRewrite.PreventAll -> pure rewrite
  DamageRewrite.PreventRemovingShieldCounter -> pure rewrite
  DamageRewrite.PreventRemovingCounters kind -> DamageRewrite.PreventRemovingCounters <$> replacementCounterKind c kind
  DamageRewrite.PreventNext _ -> pure rewrite
  DamageRewrite.PreventAllBut _ -> pure rewrite
  DamageRewrite.PreventHalf _ -> pure rewrite
  DamageRewrite.PreventUpTo span_ least most -> DamageRewrite.PreventUpTo span_ least <$> replacementQuantity c most
  DamageRewrite.Scale scaling -> DamageRewrite.Scale <$> scalingChildren c scaling
  DamageRewrite.Redirect destination -> DamageRewrite.Redirect <$> traverse (replacementRecipient c) destination
  DamageRewrite.RedirectNext amount destination -> DamageRewrite.RedirectNext amount <$> traverse (replacementRecipient c) destination
  DamageRewrite.RedirectMatching filter_ -> DamageRewrite.RedirectMatching <$> replacementFilter c filter_
  DamageRewrite.RunEffects effects ifCant -> DamageRewrite.RunEffects <$> traverse (replacementEffect c) effects <*> traverse (replacementEffect c) ifCant
  DamageRewrite.TurnFaceUp -> pure rewrite
  DamageRewrite.AlsoToSourceController -> pure rewrite
  DamageRewrite.AddDieRoll _ -> pure rewrite
  DamageRewrite.HealSourceFirst -> pure rewrite

-- | What a draw replacement does (CR 614.1a).
drawRewriteChildren :: (Applicative f) => ReplacementChildren card ability effect f -> DrawRewrite.DrawRewrite effect -> f (DrawRewrite.DrawRewrite effect)
drawRewriteChildren c rewrite = case rewrite of
  DrawRewrite.GainLife _ -> pure rewrite
  DrawRewrite.FromOutsideTheGame (FromOutsideTheGame.MkFromOutsideTheGame count upTo destination filter_ reveal differentIn pick sample exiledFaceDown selection sharing intoCommanderGames mSlot) ->
    fmap (\rewritten -> DrawRewrite.FromOutsideTheGame (FromOutsideTheGame.MkFromOutsideTheGame count upTo destination rewritten reveal differentIn pick sample exiledFaceDown selection sharing intoCommanderGames mSlot)) (replacementFilter c filter_)
  DrawRewrite.Dredge _ -> pure rewrite
  DrawRewrite.YouDraw -> pure rewrite
  DrawRewrite.OthersMayPayLife _ -> pure rewrite
  DrawRewrite.UnlessPays _ -> pure rewrite
  DrawRewrite.FromGraveyardOrLose filter_ destination -> fmap (\rewritten -> DrawRewrite.FromGraveyardOrLose rewritten destination) (replacementFilter c filter_)
  DrawRewrite.RevealUntilChosenKind _ -> pure rewrite
  DrawRewrite.DrawInstead _ -> pure rewrite
  DrawRewrite.DiscardThenDrawOrMill -> pure rewrite
  DrawRewrite.KeepOneOfTopThenDraw keep -> DrawRewrite.KeepOneOfTopThenDraw <$> traverse (replacementQuantity c) keep
  DrawRewrite.RunEffects optional effects -> DrawRewrite.RunEffects optional <$> traverse (replacementEffect c) effects

-- | What a turn-up replacement does (CR 614.1e).
turnUpRewriteChildren :: (Applicative f) => ReplacementChildren card ability effect f -> TurnUpRewrite.TurnUpRewrite ability effect -> f (TurnUpRewrite.TurnUpRewrite ability effect)
turnUpRewriteChildren c rewrite = case rewrite of
  TurnUpRewrite.WithCounters counters -> TurnUpRewrite.WithCounters <$> replacementCounters c counters
  TurnUpRewrite.MayAttachTo filter_ -> TurnUpRewrite.MayAttachTo <$> replacementFilter c filter_
  TurnUpRewrite.AsCopy copy -> TurnUpRewrite.AsCopy <$> replacementCopy c copy
  TurnUpRewrite.ChoiceOf options -> TurnUpRewrite.ChoiceOf <$> traverse (entryOptionChildren c) options
  TurnUpRewrite.Becomes becoming -> pure (TurnUpRewrite.Becomes becoming)

-- | What an attachment replacement does (CR 701.3a).
attachRewriteChildren :: (Applicative f) => ReplacementChildren card ability effect f -> AttachRewrite.AttachRewrite ability effect -> f (AttachRewrite.AttachRewrite ability effect)
attachRewriteChildren c rewrite = case rewrite of
  AttachRewrite.AsCopy copy -> AttachRewrite.AsCopy <$> replacementCopy c copy
  AttachRewrite.ChooseQuality quality -> AttachRewrite.ChooseQuality <$> chosenQualityChildren (replacementSubtype c) (replacementColor c) (replacementFilter c) quality

-- | What an as-transforms ability does (CR 701.27i).
transformRewriteChildren :: (Applicative f) => ReplacementChildren card ability effect f -> TransformRewrite.TransformRewrite effect -> f (TransformRewrite.TransformRewrite effect)
transformRewriteChildren c rewrite = case rewrite of
  TransformRewrite.RunEffects effects -> TransformRewrite.RunEffects <$> traverse (replacementEffect c) effects
  TransformRewrite.ChoosePlayer _ -> pure rewrite

-- | What a destruction replacement does (CR 614.1a).
destructionRewriteChildren :: (Applicative f) => ReplacementChildren card ability effect f -> DestructionRewrite.DestructionRewrite effect -> f (DestructionRewrite.DestructionRewrite effect)
destructionRewriteChildren c rewrite = case rewrite of
  DestructionRewrite.Regenerate rider -> DestructionRewrite.Regenerate <$> traverse (replacementEffect c) rider
  DestructionRewrite.RemoveShieldCounter -> pure rewrite
  DestructionRewrite.UmbraArmor -> pure rewrite
  DestructionRewrite.Heal kind -> DestructionRewrite.Heal <$> traverse (replacementCounterKind c) kind
  DestructionRewrite.RunEffects effects -> DestructionRewrite.RunEffects <$> traverse (replacementEffect c) effects

-- | What an untap replacement does (CR 614.1a).
untapRewriteChildren :: (Applicative f) => ReplacementChildren card ability effect f -> UntapRewrite.UntapRewrite effect -> f (UntapRewrite.UntapRewrite effect)
untapRewriteChildren c rewrite = case rewrite of
  UntapRewrite.RemoveStunCounter -> pure rewrite
  UntapRewrite.RemoveCounterToUntap kind -> UntapRewrite.RemoveCounterToUntap <$> replacementCounterKind c kind
  UntapRewrite.RunEffects effects -> UntapRewrite.RunEffects <$> traverse (replacementEffect c) effects

-- | What a life loss replacement does (CR 614.1a).
lifeLossRewriteChildren :: (Applicative f) => ReplacementChildren card ability effect f -> LifeLossRewrite.LifeLossRewrite effect -> f (LifeLossRewrite.LifeLossRewrite effect)
lifeLossRewriteChildren c rewrite = case rewrite of
  LifeLossRewrite.LeaveAtLeast _ -> pure rewrite
  LifeLossRewrite.Scaled scaling -> LifeLossRewrite.Scaled <$> scalingChildren c scaling
  LifeLossRewrite.ExileFromTopOfYourLibrary -> pure rewrite
  LifeLossRewrite.GainInstead -> pure rewrite
  LifeLossRewrite.RunEffects effects ifCant -> LifeLossRewrite.RunEffects <$> traverse (replacementEffect c) effects <*> traverse (replacementEffect c) ifCant
  LifeLossRewrite.TransformSourceOrLose _ -> pure rewrite

-- | What a life gain replacement does (CR 614.1a).
lifeGainRewriteChildren :: (Applicative f) => ReplacementChildren card ability effect f -> LifeGainRewrite.LifeGainRewrite -> f LifeGainRewrite.LifeGainRewrite
lifeGainRewriteChildren c rewrite = case rewrite of
  LifeGainRewrite.Scaled scaling -> LifeGainRewrite.Scaled <$> scalingChildren c scaling
  LifeGainRewrite.DrawInstead -> pure rewrite
  LifeGainRewrite.LoseInstead -> pure rewrite

-- | What an instruction replacement does (CR 614.1a).
instructionRewriteChildren :: (Applicative f) => ReplacementChildren card ability effect f -> InstructionRewrite.InstructionRewrite -> f InstructionRewrite.InstructionRewrite
instructionRewriteChildren c rewrite = case rewrite of
  InstructionRewrite.Scaled scaling -> InstructionRewrite.Scaled <$> scalingChildren c scaling
  InstructionRewrite.DrawInstead -> pure rewrite
  InstructionRewrite.RollD20Instead -> pure rewrite
  InstructionRewrite.PerformFirst _ -> pure rewrite
  InstructionRewrite.ReturnSourceInstead -> pure rewrite
  InstructionRewrite.SetTo _ -> pure rewrite
  InstructionRewrite.PutCountersInstead (CountersInstead.MkCountersInstead kind filter_) -> fmap InstructionRewrite.PutCountersInstead (CountersInstead.MkCountersInstead <$> replacementCounterKind c kind <*> replacementFilter c filter_)

-- | What a planeswalk replacement does (CR 701.31).
planeswalkRewriteChildren :: (Applicative f) => ReplacementChildren card ability effect f -> PlaneswalkRewrite.PlaneswalkRewrite effect -> f (PlaneswalkRewrite.PlaneswalkRewrite effect)
planeswalkRewriteChildren c rewrite = case rewrite of
  PlaneswalkRewrite.ArrangeTopTwo -> pure rewrite
  PlaneswalkRewrite.RunEffects effects -> PlaneswalkRewrite.RunEffects <$> traverse (replacementEffect c) effects

-- | What a step or phase replacement does (CR 614.1b, 614.10b).
phaseRewriteChildren :: (Applicative f) => ReplacementChildren card ability effect f -> PhaseRewrite.PhaseRewrite effect -> f (PhaseRewrite.PhaseRewrite effect)
phaseRewriteChildren c rewrite = case rewrite of
  PhaseRewrite.Skip -> pure rewrite
  PhaseRewrite.MaySkipFor effects -> PhaseRewrite.MaySkipFor <$> traverse (replacementEffect c) effects

-- | What a token replacement adds or does instead (CR 614.1a).
tokenPlusChildren :: (Applicative f) => ReplacementChildren card ability effect f -> TokenPlus.TokenPlus card effect -> f (TokenPlus.TokenPlus card effect)
tokenPlusChildren c plus = case plus of
  TokenPlus.One card -> TokenPlus.One <$> replacementCard c card
  TokenPlus.ThatMany card -> TokenPlus.ThatMany <$> replacementCard c card
  TokenPlus.Instead kinds -> TokenPlus.Instead <$> traverse (replacementCard c) kinds
  TokenPlus.InsteadCopies copied -> TokenPlus.InsteadCopies <$> replacementFilter c copied
  TokenPlus.RunEffects beyond effects -> TokenPlus.RunEffects <$> (beyond <$ Monad.when (beyond > 0) (replacementLooksBack c HistoryRead.Moves)) <*> traverse (replacementEffect c) effects

-- | How a replacement resizes an event (CR 614.1a): only a quantity holds a child.
scalingChildren :: (Applicative f) => ReplacementChildren card ability effect f -> Scaling.Scaling -> f Scaling.Scaling
scalingChildren c scaling = case scaling of
  Scaling.Multiply _ -> pure scaling
  Scaling.AddMore addend -> Scaling.AddMore <$> replacementQuantity c addend
  Scaling.Subtract _ -> pure scaling
  Scaling.Halve -> pure scaling
  Scaling.Exactly quantity -> Scaling.Exactly <$> replacementQuantity c quantity

-- | Who puts the counters a counter replacement watches: only a player relation is a child.
counterSubjectChildren :: (Applicative f) => ReplacementChildren card ability effect f -> CounterSubject.CounterSubject -> f CounterSubject.CounterSubject
counterSubjectChildren c subject = case subject of
  CounterSubject.ByEffect _ -> pure subject
  CounterSubject.ByPlayer whose -> CounterSubject.ByPlayer <$> replacementWhose c whose
  CounterSubject.ByAnything -> pure subject

-- | How many cards a choice takes (CR 608.2d), its count through the visitor.
howManyChildren :: (Applicative f) => (Quantity.Quantity -> f Quantity.Quantity) -> HowMany.HowMany -> f HowMany.HowMany
howManyChildren onCount count = case count of
  HowMany.Exactly n -> HowMany.Exactly <$> onCount n
  HowMany.UpTo n -> HowMany.UpTo <$> traverse onCount n

-- | One visitor per kind of child a condition holds: a CR 611.2b "for as long
-- as", a CR 603.8 state trigger's, a CR 603.4 intervening "if".
data ConditionChildren f = MkConditionChildren
  { -- | A Quantity a comparison measures or compares against.
    conditionQuantity :: Quantity.Quantity -> f Quantity.Quantity,
    -- | A nested condition: Any's or All's.
    conditionNested :: Condition.Condition -> f Condition.Condition,
    -- | The turns a phase window looks at (CR 102.1), whole.
    conditionTurn :: TurnScope.TurnScope -> f TurnScope.TurnScope
  }

conditionLeaves :: (Applicative f) => ConditionChildren f
conditionLeaves =
  MkConditionChildren
    { conditionQuantity = pure,
      conditionNested = pure,
      conditionTurn = pure
    }

-- | A Condition's immediate children, each through its visitor. A nested
-- condition is handed to conditionNested and not descended here.
conditionChildren :: (Applicative f) => ConditionChildren f -> Condition.Condition -> f Condition.Condition
conditionChildren c condition = case condition of
  Condition.Compares (Compares.MkCompares measured comparison threshold) -> fmap Condition.Compares (Compares.MkCompares <$> conditionQuantity c measured <*> pure comparison <*> conditionQuantity c threshold)
  Condition.Any conditions -> Condition.Any <$> traverse (conditionNested c) conditions
  Condition.All conditions -> Condition.All <$> traverse (conditionNested c) conditions
  Condition.During (DuringPhase.MkDuringPhase window turns) -> fmap Condition.During (DuringPhase.MkDuringPhase window <$> conditionTurn c turns)
  Condition.IsNumber kind measured -> Condition.IsNumber kind <$> conditionQuantity c measured

-- | One visitor per kind of child a duration (CR 611.2) holds.
data DurationChildren f = MkDurationChildren
  { -- | The player whose turn or step ends the duration, or who may pay to end it.
    durationPlayer :: PlayerRef.PlayerRef -> f PlayerRef.PlayerRef,
    -- | A "for as long as" condition (CR 611.2b), whole.
    durationCondition :: Condition.Condition -> f Condition.Condition,
    -- | The price that ends the duration (CR 116.2c), whole.
    durationCost :: Cost.Cost Keyword.Keyword -> f (Cost.Cost Keyword.Keyword),
    -- | A slot the duration reads: the effect it lasts until used, the card it lasts until cast.
    durationSlot :: SlotName.SlotName -> f SlotName.SlotName,
    -- | The spells whose casting ends the duration (CR 601.2i).
    durationFilter :: Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword),
    -- | The card whose casting ends the duration, baked (CR 400.7).
    durationObject :: ObjectId.ObjectId -> f ObjectId.ObjectId
  }

durationLeaves :: (Applicative f) => DurationChildren f
durationLeaves =
  MkDurationChildren
    { durationPlayer = pure,
      durationCondition = pure,
      durationCost = pure,
      durationSlot = pure,
      durationFilter = pure,
      durationObject = pure
    }

durationChildren :: (Applicative f) => DurationChildren f -> Duration.Duration -> f Duration.Duration
durationChildren c duration = case duration of
  Duration.UntilEndOfTurn -> pure duration
  Duration.Indefinite -> pure duration
  Duration.Perpetual -> pure duration
  Duration.UntilNextTurnOf whose -> Duration.UntilNextTurnOf <$> durationPlayer c whose
  Duration.UntilNextStepOf (NextStepOf.MkNextStepOf step whose edge) -> fmap Duration.UntilNextStepOf ((\x -> NextStepOf.MkNextStepOf step x edge) <$> durationPlayer c whose)
  Duration.UntilEndOfYourNextTurn -> pure duration
  Duration.UntilEndOfNextTurn -> pure duration
  Duration.UntilEndOfNextTurnOf whose -> Duration.UntilEndOfNextTurnOf <$> durationPlayer c whose
  Duration.DuringNextOf (NextWindowOf.MkNextWindowOf window whose) -> fmap Duration.DuringNextOf (NextWindowOf.MkNextWindowOf window <$> durationPlayer c whose)
  Duration.DuringYourNextTurn -> pure duration
  Duration.DuringThatExtraTurn -> pure duration
  Duration.DuringThatCombatPhase _ -> pure duration
  Duration.ForAsLongAs condition limit -> (\x -> Duration.ForAsLongAs x limit) <$> durationCondition c condition
  Duration.UntilEndOfCombat -> pure duration
  Duration.UntilEndOfCombatOnYourNextTurn -> pure duration
  Duration.UntilPaid (UntilPaid.MkUntilPaid payer cost orEvent) -> fmap Duration.UntilPaid (UntilPaid.MkUntilPaid <$> durationPlayer c payer <*> traverse (durationCost c) cost <*> traverse (durationEventChildren c) orEvent)
  Duration.UntilUsed used limit -> flip Duration.UntilUsed limit <$> traverse (durationSlot c) used
  Duration.UntilEvent event limit -> flip Duration.UntilEvent limit <$> durationEventChildren c event

-- | The event that ends a duration (CR 611.2a): a filter, a slot or a baked card.
durationEventChildren :: (Applicative f) => DurationChildren f -> DurationEvent.DurationEvent -> f DurationEvent.DurationEvent
durationEventChildren c event = case event of
  DurationEvent.SourceTurnedFaceDown -> pure event
  DurationEvent.SpellCast criterion -> DurationEvent.SpellCast <$> durationFilter c criterion
  DurationEvent.Planeswalked _ -> pure event
  DurationEvent.SourceExiledCard -> pure event
  DurationEvent.SourceLeftBattlefield -> pure event
  DurationEvent.BoundCardCast bound -> DurationEvent.BoundCardCast <$> durationSlot c bound
  DurationEvent.CardCast card -> DurationEvent.CardCast <$> durationObject c card
  DurationEvent.DieRolled _ -> pure event

-- | One visitor per kind of child an ability record holds: an activated (CR
-- 602), triggered (CR 603) or static (CR 604) ability, a printed replacement
-- (CR 614), a player static ability, a self cost reduction (CR 601.2f) or an
-- alternative cost (CR 118.9).
data AbilityChildren card ability effect f = MkAbilityChildren
  { -- | A cost: an activation cost (CR 602.1a), a choice inside one, an alternative cost.
    abilityCost :: Cost.Cost Keyword.Keyword -> f (Cost.Cost Keyword.Keyword),
    -- | A Quantity: a ceiling on X or a defined X (CR 101.1, 107.3c), a reduction's multiplier.
    abilityQuantity :: Quantity.Quantity -> f Quantity.Quantity,
    -- | The modes an activated or triggered ability chooses among (CR 700.2), whole.
    abilityModal :: Modal.Modal card ability -> f (Modal.Modal card ability),
    -- | A clause of an "activate only" rider (CR 602.5b), whole.
    abilityRestriction :: ActivationRestriction.ActivationRestriction -> f ActivationRestriction.ActivationRestriction,
    -- | An "as long as" gate (CR 611.3a) or an intervening "if" (CR 603.4), whole.
    abilityCondition :: Condition.Condition -> f Condition.Condition,
    -- | The keyword an activated ability is under (CR 702), whole.
    abilityKeyword :: Keyword.Keyword -> f Keyword.Keyword,
    -- | A triggered ability's trigger condition (CR 603.1), whole.
    abilityTrigger :: TriggerCondition.TriggerCondition -> f TriggerCondition.TriggerCondition,
    -- | A triggered ability's "only once" rider (CR 603.2h).
    abilityLimit :: TriggerLimit.TriggerLimit -> f TriggerLimit.TriggerLimit,
    -- | The objects a static ability affects (CR 611.3a), whole.
    abilityAffected :: Affected.Affected -> f Affected.Affected,
    -- | How long a static ability's effect lingers after its source leaves (CR 611.2).
    abilityDuration :: Duration.Duration -> f Duration.Duration,
    -- | A static ability's continuous effect (CR 613.1), whole.
    abilityModification :: Modification.Modification ability -> f (Modification.Modification ability),
    -- | A player static ability's effect (CR 613.10), whole.
    abilityPlayerEffect :: PlayerEffect.PlayerEffect -> f PlayerEffect.PlayerEffect,
    -- | A printed replacement's effect (CR 614.1), whole.
    abilityReplacement :: ReplacementEffect.ReplacementEffect card ability effect -> f (ReplacementEffect.ReplacementEffect card ability effect),
    -- | The targets a self cost reduction asks for (CR 601.2c).
    abilityFilter :: Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword),
    -- | A granted rule-affecting static ability (CR 613.11), whole.
    abilityRules :: RuleAbilities.RuleAbilities -> f RuleAbilities.RuleAbilities,
    -- | A granted permission about the mana spent to cast its object (CR 609.4b), whole.
    abilitySpendMana :: SpendManaAsThough.SpendManaAsThough -> f SpendManaAsThough.SpendManaAsThough,
    -- | The slot an activated ability binds its announced player under (CR 115.10a).
    abilitySlot :: SlotName.SlotName -> f SlotName.SlotName,
    -- | The player an activated ability's activation instructions name (CR 602.1b).
    abilityPlayer :: PlayerRef.PlayerRef -> f PlayerRef.PlayerRef
  }

abilityLeaves :: (Applicative f) => AbilityChildren card ability effect f
abilityLeaves =
  MkAbilityChildren
    { abilityCost = pure,
      abilityQuantity = pure,
      abilityModal = pure,
      abilityRestriction = pure,
      abilityCondition = pure,
      abilityKeyword = pure,
      abilityTrigger = pure,
      abilityLimit = pure,
      abilityAffected = pure,
      abilityDuration = pure,
      abilityModification = pure,
      abilityPlayerEffect = pure,
      abilityReplacement = pure,
      abilityFilter = pure,
      abilityRules = pure,
      abilitySpendMana = pure,
      abilitySlot = pure,
      abilityPlayer = pure
    }

-- | An activated ability's children. Each choice's costs go to abilityCost.
activatedAbilityChildren :: (Applicative f) => AbilityChildren card ability effect f -> ActivatedAbility.ActivatedAbility card ability -> f (ActivatedAbility.ActivatedAbility card ability)
activatedAbilityChildren c (ActivatedAbility.MkActivatedAbility cost costChoices maximumX definedX modal restrictions activator condition name stamp copyability chosenPlayer) =
  ActivatedAbility.MkActivatedAbility
    <$> abilityCost c cost
    <*> traverse (fmap CostChoice.MkCostChoice . traverse (abilityCost c) . CostChoice.unwrap) costChoices
    <*> traverse (abilityQuantity c) maximumX
    -- CR 607.2a's pile is a relation on the board, named by no slot.
    <*> traverse (\(DefinedX.MkDefinedX quantity choice) -> fmap (\x -> DefinedX.MkDefinedX x choice) (abilityQuantity c quantity)) definedX
    <*> abilityModal c modal
    <*> traverse (abilityRestriction c) restrictions
    <*> ( case activator of
            Activator.Player ref -> Activator.Player <$> abilityPlayer c ref
            Activator.Related _ -> pure activator
            Activator.Owner -> pure activator
        )
    <*> traverse (abilityCondition c) condition
    <*> pure name
    <*> traverse (abilityKeyword c) stamp
    <*> pure copyability
    <*> traverse (\(PlayerSlot.MkPlayerSlot players named) -> PlayerSlot.MkPlayerSlot players <$> abilitySlot c named) chosenPlayer

triggeredAbilityChildren :: (Applicative f) => AbilityChildren card ability effect f -> TriggeredAbility.TriggeredAbility card ability -> f (TriggeredAbility.TriggeredAbility card ability)
triggeredAbilityChildren c (TriggeredAbility.MkTriggeredAbility condition modal intervening checked name limit functionsFrom stamp fixed) =
  TriggeredAbility.MkTriggeredAbility
    <$> abilityTrigger c condition
    <*> abilityModal c modal
    <*> traverse (abilityCondition c) intervening
    <*> pure checked
    <*> pure name
    <*> abilityLimit c limit
    <*> pure functionsFrom
    <*> traverse (abilityKeyword c) stamp
    <*> traverse (\(BindAmount.MkBindAmount amount named) -> BindAmount.MkBindAmount <$> abilityQuantity c amount <*> abilitySlot c named) fixed

staticAbilityChildren :: (Applicative f) => AbilityChildren card ability effect f -> StaticAbility.StaticAbility ability -> f (StaticAbility.StaticAbility ability)
staticAbilityChildren c (StaticAbility.MkStaticAbility affected condition functionsFrom lingers name characteristicDefining modifications) =
  StaticAbility.MkStaticAbility
    <$> abilityAffected c affected
    <*> traverse (abilityCondition c) condition
    <*> pure functionsFrom
    <*> traverse (abilityDuration c) lingers
    <*> pure name
    <*> pure characteristicDefining
    <*> traverse (abilityModification c) modifications

playerStaticAbilityChildren :: (Applicative f) => AbilityChildren card ability effect f -> PlayerStaticAbility.PlayerStaticAbility -> f PlayerStaticAbility.PlayerStaticAbility
playerStaticAbilityChildren c (PlayerStaticAbility.MkPlayerStaticAbility players condition functionsFrom name effect) =
  PlayerStaticAbility.MkPlayerStaticAbility players
    <$> traverse (abilityCondition c) condition
    <*> pure functionsFrom
    <*> pure name
    <*> abilityPlayerEffect c effect

printedReplacementChildren :: (Applicative f) => AbilityChildren card ability effect f -> PrintedReplacement.PrintedReplacement card ability effect -> f (PrintedReplacement.PrintedReplacement card ability effect)
printedReplacementChildren c (PrintedReplacement.MkPrintedReplacement condition effect functionsFrom name) =
  PrintedReplacement.MkPrintedReplacement
    <$> traverse (abilityCondition c) condition
    <*> abilityReplacement c effect
    <*> pure functionsFrom
    <*> pure name

costReductionChildren :: (Applicative f) => AbilityChildren card ability effect f -> CostReduction.CostReduction -> f CostReduction.CostReduction
costReductionChildren c (CostReduction.MkCostReduction amount components perEach condition whichTargets noneTargeted direction) =
  CostReduction.MkCostReduction amount
    -- Its added components walked as the cost they join, mana-free.
    <$> fmap Cost.components (abilityCost c Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost []), Cost.components = components})
    <*> abilityQuantity c perEach
    <*> traverse (abilityCondition c) condition
    <*> traverse (abilityFilter c) whichTargets
    <*> pure noneTargeted
    <*> pure direction

alternativeCostChildren :: (Applicative f) => AbilityChildren card ability effect f -> AlternativeCost.AlternativeCost -> f AlternativeCost.AlternativeCost
alternativeCostChildren c (AlternativeCost.MkAlternativeCost condition cost payingManaValue spendOnly) =
  AlternativeCost.MkAlternativeCost
    <$> traverse (abilityCondition c) condition
    <*> abilityCost c cost
    <*> pure payingManaValue
    <*> pure spendOnly

-- | A granted ability (CR 113.3), its record descended with the same visitors.
-- An ability nested inside it (a mode's grant, a modification's) is reached
-- through abilityModal or abilityModification and not descended here.
grantedAbilityChildren :: (Applicative f) => AbilityChildren card (GrantedAbility.GrantedAbility card) (Effect.Effect card (GrantedAbility.GrantedAbility card)) f -> GrantedAbility.GrantedAbility card -> f (GrantedAbility.GrantedAbility card)
grantedAbilityChildren c granted = case granted of
  GrantedAbility.Activated activated -> GrantedAbility.Activated <$> activatedAbilityChildren c activated
  GrantedAbility.Triggered triggered -> GrantedAbility.Triggered <$> triggeredAbilityChildren c triggered
  GrantedAbility.Static static -> GrantedAbility.Static <$> staticAbilityChildren c static
  GrantedAbility.Rules rules -> GrantedAbility.Rules <$> abilityRules c rules
  GrantedAbility.Replacement printed -> GrantedAbility.Replacement <$> printedReplacementChildren c printed
  GrantedAbility.Player playerStatic -> GrantedAbility.Player <$> playerStaticAbilityChildren c playerStatic
  GrantedAbility.SelfCostReduction reduction -> GrantedAbility.SelfCostReduction <$> costReductionChildren c reduction
  GrantedAbility.SelfAlternativeCost alternative -> GrantedAbility.SelfAlternativeCost <$> alternativeCostChildren c alternative
  GrantedAbility.SelfSpendManaAsThough clause -> GrantedAbility.SelfSpendManaAsThough <$> abilitySpendMana c clause

-- | One visitor per kind of child a modal payload holds (CR 700.2): its modes,
-- their clauses (CR 608.2c) and target slots (CR 115.1), and the instruction
-- the chosen modes share.
data ModalChildren card ability f = MkModalChildren
  { -- | A mode selection's "instead" gate (CR 700.2), whole.
    modalInstead :: Condition.Condition -> f Condition.Condition,
    -- | A "choose up to" count (CR 700.2), whole.
    modalQuantity :: Quantity.Quantity -> f Quantity.Quantity,
    -- | A clause's own "if" gate (CR 608.2c), whole.
    modalCondition :: Condition.Condition -> f Condition.Condition,
    -- | Who announces an "or" (CR 608.2d) or answers a "may" (CR 603.5).
    modalPlayer :: PlayerRef.PlayerRef -> f PlayerRef.PlayerRef,
    -- | A cost paid on resolution (CR 118.12), whole.
    modalPayGate :: PayGate.PayGate -> f PayGate.PayGate,
    -- | One of a clause's instructions, whole.
    modalEffect :: Effect.Effect card ability -> f (Effect.Effect card ability),
    -- | A mode's target slot's name (CR 601.2c).
    modalSlot :: SlotName.SlotName -> f SlotName.SlotName,
    -- | A slot an "or" made per member (CR 608.2f) reads or binds.
    modalLoopSlot :: SlotName.SlotName -> f SlotName.SlotName,
    -- | A mode's target slot (CR 601.2c), whole.
    modalTargetSlot :: TargetSlot.TargetSlot -> f TargetSlot.TargetSlot
  }

modalLeaves :: (Applicative f) => ModalChildren card ability f
modalLeaves =
  MkModalChildren
    { modalInstead = pure,
      modalQuantity = pure,
      modalCondition = pure,
      modalPlayer = pure,
      modalPayGate = pure,
      modalEffect = pure,
      modalSlot = pure,
      modalLoopSlot = pure,
      modalTargetSlot = pure
    }

modalChildren :: (Applicative f) => ModalChildren card ability f -> Modal.Modal card ability -> f (Modal.Modal card ability)
modalChildren c (Modal.MkModal modes selection memory listing shared) =
  Modal.MkModal
    <$> traverse (modeChildren c) modes
    <*> modeSelectionChildren c selection
    <*> pure memory
    <*> pure listing
    <*> traverse (clauseChildren c) shared

modeSelectionChildren :: (Applicative f) => ModalChildren card ability f -> ModeSelection.ModeSelection -> f ModeSelection.ModeSelection
modeSelectionChildren c selection = case selection of
  ModeSelection.ChooseExactly _ -> pure selection
  ModeSelection.ChooseExactlyWithRepeats quantity -> ModeSelection.ChooseExactlyWithRepeats <$> modalQuantity c quantity
  ModeSelection.ChooseBetween _ -> pure selection
  ModeSelection.ChooseBetweenWithRepeats _ -> pure selection
  ModeSelection.ChooseInstead (ChooseInstead.MkChooseInstead condition ordinary instead) -> fmap ModeSelection.ChooseInstead (ChooseInstead.MkChooseInstead <$> traverse (modalInstead c) condition <*> modeSelectionChildren c ordinary <*> modeSelectionChildren c instead)
  ModeSelection.ChooseUpTo quantity -> ModeSelection.ChooseUpTo <$> modalQuantity c quantity
  ModeSelection.ChooseOptionally inner -> ModeSelection.ChooseOptionally <$> modeSelectionChildren c inner
  ModeSelection.ChooseExactlyAtRandom _ -> pure selection
  ModeSelection.ChoosePawprints (ChoosePawprints.MkChoosePawprints most pawprints repeats exact uncounted) -> fmap (\counted -> ModeSelection.ChoosePawprints (ChoosePawprints.MkChoosePawprints counted pawprints repeats exact uncounted)) (modalQuantity c most)

-- | A mode's children. Slots a visitor renames together merge.
modeChildren :: (Applicative f) => ModalChildren card ability f -> Mode.Mode card ability -> f (Mode.Mode card ability)
modeChildren c (Mode.MkMode clauses targetSlots) =
  Mode.MkMode
    <$> traverse (clauseChildren c) clauses
    <*> fmap Map.fromList (traverse (\(name, target) -> (,) <$> modalSlot c name <*> modalTargetSlot c target) (Map.toList targetSlots))

clauseChildren :: (Applicative f) => ModalChildren card ability f -> Clause.Clause card ability -> f (Clause.Clause card ability)
clauseChildren c (Clause.MkClause ifTaken condition orElse optionality payGate simultaneous effects) =
  Clause.MkClause ifTaken
    <$> traverse (modalCondition c) condition
    <*> traverse (\(OrElse.MkOrElse siblings chooser villainous selection count drafted loop) -> (\who -> OrElse.MkOrElse siblings who villainous selection count drafted) <$> modalPlayer c chooser <*> traverse (\(OrElseLoop.MkOrElseLoop members named) -> OrElseLoop.MkOrElseLoop <$> modalLoopSlot c members <*> modalLoopSlot c named) loop) orElse
    <*> optionalityChildren c optionality
    <*> traverse (modalPayGate c) payGate
    <*> pure simultaneous
    <*> traverse (modalEffect c) effects

-- | Whether a clause is optional, and who answers its "may" (CR 603.5).
optionalityChildren :: (Applicative f) => ModalChildren card ability f -> Optionality.Optionality -> f Optionality.Optionality
optionalityChildren c optionality = case optionality of
  Optionality.Mandatory -> pure optionality
  Optionality.Optional who pass -> (\x -> Optionality.Optional x pass) <$> modalPlayer c who

-- | One visitor per kind of child a face holds (CR 712.6): its keywords (CR
-- 702), its abilities (CR 113.1), its spell (CR 700.2), its costs (CR 118.8, 118.9) and
-- the rule-affecting rows it prints. Its name and type line are leaves, since
-- CR 612.2a changes them together.
data FaceChildren card f = MkFaceChildren
  { -- | A printed power (CR 208.1), whole.
    facePower :: Power.Power -> f Power.Power,
    -- | A printed toughness (CR 208.1), whole.
    faceToughness :: Toughness.Toughness -> f Toughness.Toughness,
    -- | A deck-construction rule a commander prints (CR 903.5), whole.
    faceDeckRule :: DeckRule.DeckRule -> f DeckRule.DeckRule,
    -- | A printed exile before the game (CR 607.2n), whole.
    facePregameExile :: PregameExile.PregameExile -> f PregameExile.PregameExile,
    -- | A starting hand size (CR 103.5), whole.
    faceStartingHandSize :: StartingHandSize.StartingHandSize -> f StartingHandSize.StartingHandSize,
    -- | A keyword (CR 702), whole. Keywords a visitor maps together merge, their counts summed.
    faceKeyword :: Keyword.Keyword -> f Keyword.Keyword,
    -- | A colour of the color indicator (CR 204), whole.
    faceColor :: Color.Color -> f Color.Color,
    -- | A characteristic-defining power and toughness (CR 208.2a), whole.
    faceCharacteristicPT :: CharacteristicPT.CharacteristicPT -> f CharacteristicPT.CharacteristicPT,
    -- | A static ability (CR 604), whole.
    faceStatic :: StaticAbility.StaticAbility (GrantedAbility.GrantedAbility card) -> f (StaticAbility.StaticAbility (GrantedAbility.GrantedAbility card)),
    -- | The spell's modes (CR 700.2), whole.
    faceModal :: Modal.Modal card (GrantedAbility.GrantedAbility card) -> f (Modal.Modal card (GrantedAbility.GrantedAbility card)),
    -- | An activated ability (CR 602), whole.
    faceActivated :: ActivatedAbility.ActivatedAbility card (GrantedAbility.GrantedAbility card) -> f (ActivatedAbility.ActivatedAbility card (GrantedAbility.GrantedAbility card)),
    -- | A printed replacement (CR 614.1), whole.
    faceReplacement :: PrintedReplacement.PrintedReplacement card (GrantedAbility.GrantedAbility card) (Effect.Effect card (GrantedAbility.GrantedAbility card)) -> f (PrintedReplacement.PrintedReplacement card (GrantedAbility.GrantedAbility card) (Effect.Effect card (GrantedAbility.GrantedAbility card))),
    -- | A triggered ability (CR 603), printed or delayed (CR 603.7), whole.
    faceTriggered :: TriggeredAbility.TriggeredAbility card (GrantedAbility.GrantedAbility card) -> f (TriggeredAbility.TriggeredAbility card (GrantedAbility.GrantedAbility card)),
    -- | A keyword it has through its triggered abilities alone (CR 702.1d), whole.
    faceLentKeyword :: LentKeyword.LentKeyword -> f LentKeyword.LentKeyword,
    -- | A dungeon's room (CR 309.4), whole.
    faceRoom :: DungeonRoom.DungeonRoom card -> f (DungeonRoom.DungeonRoom card),
    -- | A permission to cast (CR 601.3), whole.
    faceCastingPermission :: CastingPermission.CastingPermission -> f CastingPermission.CastingPermission,
    -- | A restriction on casting (CR 601.3), whole.
    faceCastingRestriction :: CastingRestriction.CastingRestriction -> f CastingRestriction.CastingRestriction,
    -- | An Aura's enchant slot (CR 303.4a), whole.
    faceTargetSlot :: TargetSlot.TargetSlot -> f TargetSlot.TargetSlot,
    -- | Whether the spell can be countered (CR 113.6g), whole.
    faceCounterability :: Counterability.Counterability -> f Counterability.Counterability,
    -- | An additional cost (CR 118.8), whole.
    faceCostComponent :: CostComponent.CostComponent Keyword.Keyword -> f (CostComponent.CostComponent Keyword.Keyword),
    -- | A choice among additional costs (CR 118.8), whole.
    faceCostChoice :: CostChoice.CostChoice -> f CostChoice.CostChoice,
    -- | A mode's own cost (CR 700.2h) or an optional cost's (CR 118.8b), whole.
    faceCost :: Cost.Cost Keyword.Keyword -> f (Cost.Cost Keyword.Keyword),
    -- | A ceiling on X (CR 107.3), whole.
    faceQuantity :: Quantity.Quantity -> f Quantity.Quantity,
    -- | An alternative cost (CR 118.9), whole.
    faceAlternativeCost :: AlternativeCost.AlternativeCost -> f AlternativeCost.AlternativeCost,
    -- | A self cost reduction (CR 601.2f), whole.
    faceCostReduction :: CostReduction.CostReduction -> f CostReduction.CostReduction,
    -- | A player static ability (CR 613.10), whole.
    facePlayerStatic :: PlayerStaticAbility.PlayerStaticAbility -> f PlayerStaticAbility.PlayerStaticAbility,
    -- | A blocking requirement (CR 509.1c), whole.
    faceBlockRequirement :: BlockRequirement.BlockRequirement -> f BlockRequirement.BlockRequirement,
    -- | A blocking permission (CR 509.1b), whole.
    faceBlockPermission :: BlockPermission.BlockPermission -> f BlockPermission.BlockPermission,
    -- | An attacking requirement (CR 508.1d), whole.
    faceAttackRequirement :: AttackRequirement.AttackRequirement -> f AttackRequirement.AttackRequirement,
    -- | A combat restriction (CR 508.1c, 509.1b), whole.
    faceCombatRestriction :: CombatRestriction.CombatRestriction -> f CombatRestriction.CombatRestriction,
    -- | A restriction on sacrificing (CR 701.21a), whole.
    faceObjectRestriction :: ObjectRestriction.ObjectRestriction -> f ObjectRestriction.ObjectRestriction,
    -- | A restriction on untapping (CR 502.3), whole.
    faceUntapRestriction :: UntapRestriction.UntapRestriction -> f UntapRestriction.UntapRestriction,
    -- | A restriction on crewing (CR 702.122a), whole.
    faceKeywordCostRestriction :: KeywordCostRestriction.KeywordCostRestriction -> f KeywordCostRestriction.KeywordCostRestriction,
    -- | A restriction on targeting (CR 613.11), whole.
    faceTargetRestriction :: TargetRestriction.TargetRestriction Affected.Affected -> f (TargetRestriction.TargetRestriction Affected.Affected),
    -- | A rule-changing permission (CR 613.11), whole.
    faceRulePermission :: RulePermission.RulePermission -> f RulePermission.RulePermission,
    -- | A restriction on attaching (CR 701.3a), whole.
    faceAttachRestriction :: AttachRestriction.AttachRestriction -> f AttachRestriction.AttachRestriction,
    -- | A restriction on entering the battlefield (CR 613.11), whole.
    faceEntryRestriction :: EntryRestriction.EntryRestriction -> f EntryRestriction.EntryRestriction,
    -- | A restriction on placing counters (CR 122.1), whole.
    faceCounterRestriction :: CounterRestriction.CounterRestriction -> f CounterRestriction.CounterRestriction,
    -- | A prohibition on activating abilities (CR 602.5), whole.
    faceActivationProhibition :: ActivationProhibition.ActivationProhibition -> f ActivationProhibition.ActivationProhibition,
    -- | A cost to attack (CR 508.1h), whole.
    faceAttackCost :: AttackCost.AttackCost -> f AttackCost.AttackCost,
    -- | A cost to block (CR 509.1d), whole.
    faceBlockCost :: BlockCost.BlockCost -> f BlockCost.BlockCost,
    -- | A limit on how many counters of a kind a permanent keeps (CR 122.4), whole.
    faceCounterLimit :: CounterLimit.CounterLimit -> f CounterLimit.CounterLimit,
    -- | An action taken from a hand at the mulligan or the game's start (CR 103.6), whole.
    faceHandAction :: HandAction.HandAction card -> f (HandAction.HandAction card),
    -- | A special action (CR 116.2), whole.
    faceSpecialAction :: SpecialAction.SpecialAction (Effect.Effect card (GrantedAbility.GrantedAbility card)) -> f (SpecialAction.SpecialAction (Effect.Effect card (GrantedAbility.GrantedAbility card)))
  }

faceLeaves :: (Applicative f) => FaceChildren card f
faceLeaves =
  MkFaceChildren
    { facePower = pure,
      faceToughness = pure,
      faceDeckRule = pure,
      facePregameExile = pure,
      faceStartingHandSize = pure,
      faceKeyword = pure,
      faceColor = pure,
      faceCharacteristicPT = pure,
      faceStatic = pure,
      faceModal = pure,
      faceActivated = pure,
      faceReplacement = pure,
      faceTriggered = pure,
      faceLentKeyword = pure,
      faceRoom = pure,
      faceCastingPermission = pure,
      faceCastingRestriction = pure,
      faceTargetSlot = pure,
      faceCounterability = pure,
      faceCostComponent = pure,
      faceCostChoice = pure,
      faceCost = pure,
      faceQuantity = pure,
      faceAlternativeCost = pure,
      faceCostReduction = pure,
      facePlayerStatic = pure,
      faceBlockRequirement = pure,
      faceBlockPermission = pure,
      faceAttackRequirement = pure,
      faceCombatRestriction = pure,
      faceObjectRestriction = pure,
      faceUntapRestriction = pure,
      faceKeywordCostRestriction = pure,
      faceTargetRestriction = pure,
      faceRulePermission = pure,
      faceAttachRestriction = pure,
      faceEntryRestriction = pure,
      faceCounterRestriction = pure,
      faceActivationProhibition = pure,
      faceAttackCost = pure,
      faceBlockCost = pure,
      faceCounterLimit = pure,
      faceHandAction = pure,
      faceSpecialAction = pure
    }

-- | A face's children. A delayed ability's name and a mode cost's index are keys, left as they are.
faceChildren :: (Applicative f) => FaceChildren card f -> Face.Face card -> f (Face.Face card)
{-# SPECIALIZE faceChildren :: FaceChildren card (Const.Const [a]) -> Face.Face card -> Const.Const [a] (Face.Face card) #-}
faceChildren c (Face.MkFace name oracleText manaCost typeLine power toughness loyalty defense startingIntensity vanguard canBeYourCommander commanderLife claimsStartingPlayer hidesCommanders additionalHand startingHandSize anteOnly circles deckOptions deckLimit banned deckRules pregameExile draftAbilities countsAsNamedFor countsAsCreatures keywords colorIndicator characteristicPT characteristicColors staticAbilities spell activatedAbilities replacementEffects triggeredAbilities delayedAbilities lentKeywords rooms dungeonEntryQuality castingPermissions castingRestrictions enchant counterability copyability (CastingCosts.MkCastingCosts additionalCosts additionalCostChoices becomesAsPaid optionalCosts alternativeCosts costReductions) modeCosts modeChooser maximumX minimumX definedX chosenPlayer playerAbilities blockRequirements blockPermissions attackRequirements combatRestrictions objectRestrictions untapRestrictions keywordCostRestrictions targetRestrictions rulePermissions attachRestrictions entryRestrictions counterRestrictions activationProhibitions attackCosts blockCosts counterLimits mulliganActions openingHandActions gameStartActions specialActions) =
  Face.MkFace name oracleText manaCost typeLine
    <$> traverse (facePower c) power
    <*> traverse (faceToughness c) toughness
    <*> pure loyalty
    <*> pure defense
    <*> pure startingIntensity
    <*> pure vanguard
    <*> pure canBeYourCommander
    <*> pure commanderLife
    <*> pure claimsStartingPlayer
    <*> pure hidesCommanders
    <*> pure additionalHand
    <*> traverse (faceStartingHandSize c) startingHandSize
    <*> pure anteOnly
    <*> pure circles
    <*> traverse (deckOptionsChildren c) deckOptions
    <*> pure deckLimit
    <*> pure banned
    <*> traverseSet (faceDeckRule c) deckRules
    <*> traverse (facePregameExile c) pregameExile
    <*> pure draftAbilities
    <*> pure countsAsNamedFor
    <*> pure countsAsCreatures
    <*> fmap (Map.fromListWith (+)) (traverse (\(printed, count) -> (\k -> (k, count)) <$> faceKeyword c printed) (Map.toList keywords))
    <*> traverseSet (faceColor c) colorIndicator
    <*> traverse (faceCharacteristicPT c) characteristicPT
    <*> pure characteristicColors
    <*> traverse (faceStatic c) staticAbilities
    <*> faceModal c spell
    <*> traverse (faceActivated c) activatedAbilities
    <*> traverse (faceReplacement c) replacementEffects
    <*> traverse (faceTriggered c) triggeredAbilities
    <*> traverse (faceTriggered c) delayedAbilities
    <*> traverse (faceLentKeyword c) lentKeywords
    <*> traverse (faceRoom c) rooms
    <*> pure dungeonEntryQuality
    <*> traverse (faceCastingPermission c) castingPermissions
    <*> traverse (faceCastingRestriction c) castingRestrictions
    <*> traverse (faceTargetSlot c) enchant
    <*> faceCounterability c counterability
    <*> pure copyability
    <*> ( CastingCosts.MkCastingCosts
            <$> traverse (faceCostComponent c) additionalCosts
            <*> traverse (faceCostChoice c) additionalCostChoices
            <*> pure becomesAsPaid
            <*> traverse (\optional -> (\cost -> optional {OptionalCost.cost = cost}) <$> faceCost c (OptionalCost.cost optional)) optionalCosts
            <*> traverse (faceAlternativeCost c) alternativeCosts
            <*> traverse (faceCostReduction c) costReductions
        )
    <*> traverse (faceCost c) modeCosts
    <*> pure modeChooser
    <*> traverse (faceQuantity c) maximumX
    <*> pure minimumX
    <*> traverse (faceQuantity c) definedX
    <*> pure chosenPlayer
    <*> traverse (facePlayerStatic c) playerAbilities
    <*> traverse (faceBlockRequirement c) blockRequirements
    <*> traverse (faceBlockPermission c) blockPermissions
    <*> traverse (faceAttackRequirement c) attackRequirements
    <*> traverse (faceCombatRestriction c) combatRestrictions
    <*> traverse (faceObjectRestriction c) objectRestrictions
    <*> traverse (faceUntapRestriction c) untapRestrictions
    <*> traverse (faceKeywordCostRestriction c) keywordCostRestrictions
    <*> traverse (faceTargetRestriction c) targetRestrictions
    <*> traverse (faceRulePermission c) rulePermissions
    <*> traverse (faceAttachRestriction c) attachRestrictions
    <*> traverse (faceEntryRestriction c) entryRestrictions
    <*> traverse (faceCounterRestriction c) counterRestrictions
    <*> traverse (faceActivationProhibition c) activationProhibitions
    <*> traverse (faceAttackCost c) attackCosts
    <*> traverse (faceBlockCost c) blockCosts
    <*> traverse (faceCounterLimit c) counterLimits
    <*> traverse (faceHandAction c) mulliganActions
    <*> traverse (faceHandAction c) openingHandActions
    <*> traverse (faceHandAction c) gameStartActions
    <*> traverse (faceSpecialAction c) specialActions

-- | What the options a face offers as its deck is built add to it, each a child
-- of the face as the abilities it prints are. Not its filters, as no filter of
-- a face is a child, nor the card it may become, which the pool has as a card
-- of its own.
deckOptionsChildren :: (Applicative f) => FaceChildren card f -> DeckOptions.DeckOptions card -> f (DeckOptions.DeckOptions card)
deckOptionsChildren c (DeckOptions.MkDeckOptions newName commanderOnly choices) =
  let option (DeckOption.MkDeckOption name points mana power toughness colorIndicator identityColors subtypes keywords activatedAbilities playerAbilities triggeredAbilities fills becomes) =
        DeckOption.MkDeckOption name points mana power toughness
          <$> fmap Set.fromList (traverse (faceColor c) (Set.toList colorIndicator))
          <*> pure identityColors
          <*> pure subtypes
          <*> fmap (Map.fromListWith (+)) (traverse (\(printed, count) -> (\k -> (k, count)) <$> faceKeyword c printed) (Map.toList keywords))
          <*> traverse (faceActivated c) activatedAbilities
          <*> traverse (facePlayerStatic c) playerAbilities
          <*> traverse (faceTriggered c) triggeredAbilities
          <*> pure fills
          <*> pure becomes
      choice (DeckChoice.MkDeckChoice fewest atMost every options) =
        DeckChoice.MkDeckChoice fewest atMost every <$> traverse option options
   in DeckOptions.MkDeckOptions newName commanderOnly <$> traverse choice choices

-- | What each of a face's children answers, in order: 'faceChildren' gathering
-- a list. Monomorphic so the unoptimized test layer calls the specialized walk.
listFaceChildren :: FaceChildren card (Const.Const [a]) -> Face.Face card -> [a]
listFaceChildren c = Const.getConst . faceChildren c

-- | A card's children: each of its faces (CR 712.6), whole.
cardChildren :: (Applicative f) => (Face.Face Card.Card -> f (Face.Face Card.Card)) -> Card.Card -> f Card.Card
cardChildren onFace (Card.MkCard layout faces synthetic unCard variant) = (\walked -> Card.MkCard layout walked synthetic unCard variant) <$> traverse onFace faces

-- | One visitor per kind of child a stored row holds: a replacement or
-- prevention effect in force (CR 614.1a, 615.1a), a delayed triggered ability
-- (CR 603.7a), a later payment's offer (CR 116.2c), a pending effect, and the
-- expiry each carries (CR 611.2a).
data StoredChildren f = MkStoredChildren
  { -- | A replacement or prevention effect in force (CR 614.1a, 615.1a), whole.
    storedReplacement :: ReplacementEffect.ReplacementEffect Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> f (ReplacementEffect.ReplacementEffect Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card))),
    -- | A delayed triggered ability (CR 603.7a), whole.
    storedTriggered :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> f (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | An effect a rider or a pending row runs (CR 608.2c), whole.
    storedEffect :: Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card) -> f (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | The price a later payment asks (CR 116.2c), whole.
    storedCost :: Cost.Cost Keyword.Keyword -> f (Cost.Cost Keyword.Keyword),
    -- | A "for as long as" condition (CR 611.2b) or a replacement's gate, whole.
    storedCondition :: Condition.Condition -> f Condition.Condition,
    -- | The event that ends an expiry (CR 611.2a), whole.
    storedDurationEvent :: DurationEvent.DurationEvent -> f DurationEvent.DurationEvent,
    -- | A delayed trigger's slot binding (CR 603.7c), whole.
    storedBinding :: Binding.Binding -> f Binding.Binding,
    -- | A chosen target or a shield's recipient (CR 601.2c), whole.
    storedRecipient :: Recipient.Recipient -> f Recipient.Recipient,
    -- | The shield a prevention row was spent from (CR 615.1a), whole.
    storedCandidate :: CandidateId.CandidateId -> f CandidateId.CandidateId,
    -- | A slot name: a row's environment, or the effect an expiry lasts until used.
    storedSlot :: SlotName.SlotName -> f SlotName.SlotName,
    -- | An object id held outright: a source, a bound object (CR 400.7).
    storedObject :: ObjectId.ObjectId -> f ObjectId.ObjectId
  }

storedLeaves :: (Applicative f) => StoredChildren f
storedLeaves =
  MkStoredChildren
    { storedReplacement = pure,
      storedTriggered = pure,
      storedEffect = pure,
      storedCost = pure,
      storedCondition = pure,
      storedDurationEvent = pure,
      storedBinding = pure,
      storedRecipient = pure,
      storedCandidate = pure,
      storedSlot = pure,
      storedObject = pure
    }

-- | A replacement or prevention effect in force's children (CR 614.1a, 615.1a).
activeReplacementChildren :: (Applicative f) => StoredChildren f -> ActiveReplacement.ActiveReplacement -> f ActiveReplacement.ActiveReplacement
activeReplacementChildren c (ActiveReplacement.MkActiveReplacement effect source controller timestamp expiry uses origin spellExile condition rider slots choices) =
  ActiveReplacement.MkActiveReplacement
    <$> storedReplacement c effect
    <*> storedObject c source
    <*> pure controller
    <*> pure timestamp
    <*> expiryChildren c expiry
    <*> pure uses
    <*> pure origin
    <*> pure spellExile
    <*> traverse (storedCondition c) condition
    <*> traverse (preventionRiderChildren c) rider
    <*> traverseSlots c (traverseSet (storedRecipient c)) slots
    <*> pure choices

-- | A delayed triggered ability's children (CR 603.7a).
delayedTriggerChildren :: (Applicative f) => StoredChildren f -> DelayedTrigger.DelayedTrigger -> f DelayedTrigger.DelayedTrigger
delayedTriggerChildren c (DelayedTrigger.MkDelayedTrigger ability source controller bindings choices delayed window expiry createdAt armedIn kind) =
  DelayedTrigger.MkDelayedTrigger
    <$> storedTriggered c ability
    <*> storedObject c source
    <*> pure controller
    <*> traverseSlots c (storedBinding c) bindings
    <*> pure choices
    <*> traverse (storedTriggered c) delayed
    <*> pure window
    <*> traverse (expiryChildren c) expiry
    <*> pure createdAt
    <*> pure armedIn
    <*> pure kind

-- | A later payment's children (CR 116.2c): its price, its payoff and its expiry.
activeLaterPaymentChildren :: (Applicative f) => StoredChildren f -> ActiveLaterPayment.ActiveLaterPayment -> f ActiveLaterPayment.ActiveLaterPayment
activeLaterPaymentChildren c (ActiveLaterPayment.MkActiveLaterPayment cost payoff createdAt expiry uses) =
  ActiveLaterPayment.MkActiveLaterPayment
    <$> storedCost c cost
    <*> preventionRiderChildren c payoff
    <*> pure createdAt
    <*> expiryChildren c expiry
    <*> pure uses

-- | A prevention row's children (CR 615.1a): its shield, the damage it stopped
-- and the damage it met per source and recipient, and its rider. Sources or
-- recipients the visitors map together merge, their amounts summed.
preventionChildren :: (Applicative f) => StoredChildren f -> Prevention.Prevention -> f Prevention.Prevention
preventionChildren c (Prevention.MkPrevention by amounts offered rider) =
  let tally shares = fmap (Map.fromListWith (Map.unionWith (+))) (traverse (\(source, share) -> (,) <$> storedObject c source <*> fmap (Map.fromListWith (+)) (traverse (\(recipient, amount) -> (\r -> (r, amount)) <$> storedRecipient c recipient) (Map.toList share))) (Map.toList shares))
   in Prevention.MkPrevention
        <$> storedCandidate c by
        <*> tally amounts
        <*> tally offered
        <*> traverse (preventionRiderChildren c) rider

-- | A prevention rider's children: what it runs, in its environment (CR 608.2c).
preventionRiderChildren :: (Applicative f) => StoredChildren f -> PreventionRider.PreventionRider -> f PreventionRider.PreventionRider
preventionRiderChildren c (PreventionRider.MkPreventionRider effects targets controller source kind obligation eachSource) =
  PreventionRider.MkPreventionRider
    <$> traverse (storedEffect c) effects
    <*> traverseSlots c (traverseSet (storedRecipient c)) targets
    <*> pure controller
    <*> storedObject c source
    <*> pure kind
    <*> pure obligation
    <*> pure eachSource

pendingEntryEffectChildren :: (Applicative f) => StoredChildren f -> PendingEntryEffect.PendingEntryEffect -> f PendingEntryEffect.PendingEntryEffect
pendingEntryEffectChildren c (PendingEntryEffect.MkPendingEntryEffect entering controller effects run attacking) =
  PendingEntryEffect.MkPendingEntryEffect
    <$> storedObject c entering
    <*> pure controller
    <*> traverse (storedEffect c) effects
    <*> pure run
    <*> pure attacking

-- | A pending replacement effect's children: what it runs, in its environment (CR 608.2c).
pendingReplacementEffectChildren :: (Applicative f) => StoredChildren f -> PendingReplacementEffect.PendingReplacementEffect -> f PendingReplacementEffect.PendingReplacementEffect
pendingReplacementEffectChildren c (PendingReplacementEffect.MkPendingReplacementEffect effects ifCant targets controller source origin replaced amount spent) =
  PendingReplacementEffect.MkPendingReplacementEffect
    <$> traverse (storedEffect c) effects
    <*> traverse (storedEffect c) ifCant
    <*> traverseSlots c (traverseSet (storedRecipient c)) targets
    <*> pure controller
    <*> storedObject c source
    <*> pure origin
    <*> traverse (\cause -> (\s -> cause {Cause.source = s}) <$> storedObject c (Cause.source cause)) replaced
    <*> pure amount
    <*> traverseSet (storedCandidate c) spent

-- | An expiry's children (CR 611.2a), its payload matched positionally.
expiryChildren :: (Applicative f) => StoredChildren f -> Expiry.Expiry -> f Expiry.Expiry
expiryChildren c expiry = case expiry of
  Expiry.AtCleanup -> pure expiry
  Expiry.Never -> pure expiry
  Expiry.Perpetual _began -> pure expiry
  Expiry.While (While.MkWhile you condition unbegun limit) -> fmap Expiry.While (While.MkWhile you <$> storedCondition c condition <*> traverse (storedObject c) unbegun <*> pure limit)
  Expiry.AtTurnOf _whose -> pure expiry
  Expiry.AtStepOf _stepOfSeats -> pure expiry
  Expiry.AtStepOfControllerOf (StepOfControllerOf.MkStepOfControllerOf phase whose) -> fmap Expiry.AtStepOfControllerOf (StepOfControllerOf.MkStepOfControllerOf phase <$> storedObject c whose)
  Expiry.AtEndOfTurnOf _afterTurn -> pure expiry
  Expiry.DuringTurnOf _afterTurn -> pure expiry
  Expiry.DuringUntapStepOf _whose -> pure expiry
  Expiry.DuringTurnOfControllerOf (AfterObjectTurn.MkAfterObjectTurn whose turn) -> fmap Expiry.DuringTurnOfControllerOf (AfterObjectTurn.MkAfterObjectTurn <$> storedObject c whose <*> pure turn)
  Expiry.DuringExtraTurn _timestamp -> pure expiry
  Expiry.DuringCombatPhaseOfControllerOf whose -> Expiry.DuringCombatPhaseOfControllerOf <$> storedObject c whose
  Expiry.DuringAddedCombatPhase _behind -> pure expiry
  Expiry.AtEndOf _phaseSelector -> pure expiry
  Expiry.AtEndOfCombatOn _afterTurn -> pure expiry
  Expiry.WhenPaid (PaidExpiry.MkPaidExpiry payer cost resolution orEvent) -> fmap Expiry.WhenPaid (PaidExpiry.MkPaidExpiry payer <$> traverse (storedCost c) cost <*> storedObject c resolution <*> traverse (storedEventExpiry c) orEvent)
  Expiry.WhenUsed used limit -> flip Expiry.WhenUsed limit <$> traverse (storedSlot c) used
  Expiry.OnEvent ending -> Expiry.OnEvent <$> storedEventExpiry c ending
  Expiry.Held (Held.MkHeld by due kept) -> fmap Expiry.Held (Held.MkHeld <$> traverseSet (storedObject c) by <*> pure due <*> expiryChildren c kept)

-- | The event that ends a stored effect (CR 611.2a).
storedEventExpiry :: (Applicative f) => StoredChildren f -> EventExpiry.EventExpiry -> f EventExpiry.EventExpiry
storedEventExpiry c (EventExpiry.MkEventExpiry controller event limit) = (\x -> EventExpiry.MkEventExpiry controller x limit) <$> storedDurationEvent c event

traverseSlots :: (Applicative f) => StoredChildren f -> (a -> f a) -> Map.Map SlotName.SlotName a -> f (Map.Map SlotName.SlotName a)
traverseSlots c onValue = fmap Map.fromList . traverse (\(name, value) -> (,) <$> storedSlot c name <*> onValue value) . Map.toList

-- | A set's members, each through a visitor; members the visitor maps together merge.
traverseSet :: (Applicative f, Ord a) => (a -> f a) -> Set.Set a -> f (Set.Set a)
traverseSet f = fmap Set.fromList . traverse f . Set.toList

-- | One visitor per kind of child an object reference holds: the objects an
-- instruction acts on (CR 608.2c).
data ObjectRefChildren f = MkObjectRefChildren
  { -- | A Filter a field holds, judged of the objects it describes.
    refFilter :: Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword),
    -- | A Quantity a field holds: a count of cards, a walk's weight.
    refQuantity :: Quantity.Quantity -> f Quantity.Quantity,
    -- | A Condition a field holds: the one a group of players is narrowed by, whole.
    refCondition :: Condition.Condition -> f Condition.Condition,
    -- | A slot the reference reads: a bound group, an attached-to object.
    refSlot :: SlotName.SlotName -> f SlotName.SlotName,
    -- | A player a field names: whose library, who chooses.
    refPlayer :: PlayerRef.PlayerRef -> f PlayerRef.PlayerRef,
    -- | Whose zones a walk reaches, whole.
    refZones :: ZoneScope.ZoneScope -> f ZoneScope.ZoneScope,
    -- | Who chooses a card out of a graveyard (CR 608.2d), whole.
    refChooser :: Chooser.Chooser -> f Chooser.Chooser,
    -- | A nested reference: OneAmong's, AllOf's.
    refNested :: ObjectRef.ObjectRef -> f ObjectRef.ObjectRef,
    -- | The events the engine looks back over to resolve the reference.
    refLooksBack :: HistoryRead.HistoryRead -> f ()
  }

objectRefLeaves :: (Applicative f) => ObjectRefChildren f
objectRefLeaves =
  MkObjectRefChildren
    { refFilter = pure,
      refQuantity = pure,
      refCondition = pure,
      refSlot = pure,
      refPlayer = pure,
      refZones = pure,
      refChooser = pure,
      refNested = pure,
      refLooksBack = const (pure ())
    }

-- | An ObjectRef's immediate children, its payload matched positionally. A
-- nested reference is handed to refNested and not descended here.
objectRefChildren :: (Applicative f) => ObjectRefChildren f -> ObjectRef.ObjectRef -> f ObjectRef.ObjectRef
objectRefChildren c ref = case ref of
  ObjectRef.InSlot bound -> ObjectRef.InSlot <$> refSlot c bound
  ObjectRef.EachMatching filter_ -> ObjectRef.EachMatching <$> refFilter c filter_
  ObjectRef.EachCardInGraveyard (EachCardInGraveyard.MkEachCardInGraveyard graveyards filter_) -> fmap ObjectRef.EachCardInGraveyard (EachCardInGraveyard.MkEachCardInGraveyard <$> refZones c graveyards <*> refFilter c filter_)
  ObjectRef.EachCardInYourHand -> pure ref
  ObjectRef.EachCardInHiddenZone (EachCardInHiddenZone.MkEachCardInHiddenZone hidden zoneScope filter_) -> fmap ObjectRef.EachCardInHiddenZone (EachCardInHiddenZone.MkEachCardInHiddenZone hidden <$> refZones c zoneScope <*> traverse (refFilter c) filter_)
  ObjectRef.EachCard filter_ -> ObjectRef.EachCard <$> refFilter c filter_
  ObjectRef.EachCommander whose -> ObjectRef.EachCommander <$> refPlayer c whose
  ObjectRef.EachAnywhere filter_ -> ObjectRef.EachAnywhere <$> refFilter c filter_
  ObjectRef.EachCardInExiledPile (EachCardInExiledPile.MkEachCardInExiledPile pile filter_ top departed) -> fmap ObjectRef.EachCardInExiledPile (EachCardInExiledPile.MkEachCardInExiledPile pile <$> traverse (refFilter c) filter_ <*> pure top <*> pure departed)
  ObjectRef.EachCardEncodedOnSource filter_ -> ObjectRef.EachCardEncodedOnSource <$> traverse (refFilter c) filter_
  ObjectRef.EachSpell filter_ -> ObjectRef.EachSpell <$> refFilter c filter_
  ObjectRef.EachAbility filter_ -> ObjectRef.EachAbility <$> refFilter c filter_
  ObjectRef.EachOnStack filter_ -> ObjectRef.EachOnStack <$> refFilter c filter_
  ObjectRef.Players (PlayersWho.MkPlayersWho players who whose) -> fmap ObjectRef.Players (PlayersWho.MkPlayersWho <$> refPlayer c players <*> traverse (refFilter c) who <*> traverse (refCondition c) whose)
  ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary seat count deck end filter_) -> fmap ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary <$> refPlayer c seat <*> refQuantity c count <*> pure deck <*> pure end <*> refFilter c filter_)
  ObjectRef.TopOfLibraryUntil (TopOfLibraryUntil.MkTopOfLibraryUntil seat filter_ weight count cap deck end) -> fmap ObjectRef.TopOfLibraryUntil (TopOfLibraryUntil.MkTopOfLibraryUntil <$> refPlayer c seat <*> refFilter c filter_ <*> refQuantity c weight <*> refQuantity c count <*> traverse (refQuantity c) cap <*> pure deck <*> pure end)
  ObjectRef.TopOfGraveyard (TopOfGraveyard.MkTopOfGraveyard seat count filter_ end) -> fmap ObjectRef.TopOfGraveyard (TopOfGraveyard.MkTopOfGraveyard <$> refPlayer c seat <*> refQuantity c count <*> refFilter c filter_ <*> pure end)
  ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard chooser players filter_ count total differentIn) ->
    fmap ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard <$> refChooser c chooser <*> refZones c players <*> refFilter c filter_ <*> howManyChildren (refQuantity c) count <*> traverse (\(TotalCap.MkTotalCap weight most) -> TotalCap.MkTotalCap <$> refQuantity c weight <*> refQuantity c most) total <*> pure differentIn)
  ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand seat filter_ count onePer) -> fmap ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand <$> refPlayer c seat <*> refFilter c filter_ <*> howManyChildren (refQuantity c) count <*> traverse (onePerChildren (refFilter c) (refQuantity c)) onePer)
  ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong bound filter_ count total onePer differentIn chooser pileChooser faceUpPile selection rest) ->
    fmap
      ObjectRef.ChosenCardFromAmong
      ( ChosenCardFromAmong.MkChosenCardFromAmong
          <$> refSlot c bound
          <*> refFilter c filter_
          <*> howManyChildren (refQuantity c) count
          <*> traverse (\(TotalCap.MkTotalCap weight most) -> TotalCap.MkTotalCap <$> refQuantity c weight <*> refQuantity c most) total
          <*> traverse (onePerChildren (refFilter c) (refQuantity c)) onePer
          <*> pure differentIn
          <*> refPlayer c chooser
          <*> traverse (refPlayer c) pileChooser
          <*> pure faceUpPile
          <*> pure selection
          <*> pure rest
      )
  ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong bound filter_ first) -> fmap ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong <$> refSlot c bound <*> refFilter c filter_ <*> pure first)
  ObjectRef.RandomCard (RandomCard.MkRandomCard zone seat filter_ count) -> fmap ObjectRef.RandomCard (RandomCard.MkRandomCard zone <$> refPlayer c seat <*> refFilter c filter_ <*> refQuantity c count)
  ObjectRef.RandomCardInGraveyard (RandomCardInGraveyard.MkRandomCardInGraveyard players filter_ count) -> fmap ObjectRef.RandomCardInGraveyard (RandomCardInGraveyard.MkRandomCardInGraveyard <$> refZones c players <*> refFilter c filter_ <*> refQuantity c count)
  ObjectRef.OneAmong selection inner -> ObjectRef.OneAmong selection <$> refNested c inner
  ObjectRef.ChosenPermanents choice -> ObjectRef.ChosenPermanents <$> chosenPermanentsChildren c choice
  ObjectRef.AttachedToBound (AttachedToBound.MkAttachedToBound bound filter_ zone) -> fmap ObjectRef.AttachedToBound (AttachedToBound.MkAttachedToBound <$> refSlot c bound <*> refFilter c filter_ <*> pure zone)
  ObjectRef.AttackedBy (AttackedBy.MkAttackedBy bound battles) -> (\attacker -> ObjectRef.AttackedBy (AttackedBy.MkAttackedBy attacker battles)) <$> refSlot c bound
  -- CR 608.2h: whether the host left before the bound object is read off the
  -- zone moves (Game.hostAsLastExisted). A fence: no test observes it.
  ObjectRef.HostOfBound (HostOfBound.MkHostOfBound bound filter_ leftFirst) -> refLooksBack c HistoryRead.Moves *> fmap ObjectRef.HostOfBound (HostOfBound.MkHostOfBound <$> refSlot c bound <*> traverse (refFilter c) filter_ <*> pure leftFirst)
  -- CR 120.1: which source dealt the damage is read off the turn's damage.
  ObjectRef.LastDamagerController by -> refLooksBack c HistoryRead.Damage *> fmap ObjectRef.LastDamagerController (refFilter c by)
  ObjectRef.DamageSources (DamageSources.MkDamageSources (SourceDealtDamage.MkSourceDealtDamage kind recipients) by which) ->
    refLooksBack c HistoryRead.Damage
      *> fmap
        ObjectRef.DamageSources
        (DamageSources.MkDamageSources <$> fmap (SourceDealtDamage.MkSourceDealtDamage kind) (traverseSet (damageRecipientChildren (refPlayer c) (refFilter c)) recipients) <*> refFilter c by <*> pure which)
  -- CR 400.7j: which object the slot's card became is read off the zone moves.
  ObjectRef.FromAnywhere (FromAnywhere.MkFromAnywhere bound among reach) -> refLooksBack c HistoryRead.Moves *> fmap ObjectRef.FromAnywhere (FromAnywhere.MkFromAnywhere <$> refSlot c bound <*> traverse (refSlot c) among <*> pure reach)
  ObjectRef.AtGrant inner -> ObjectRef.AtGrant <$> refNested c inner
  ObjectRef.Specific _ -> pure ref
  ObjectRef.AllOf refs -> ObjectRef.AllOf <$> traverse (refNested c) refs

-- | A per-quality bound's children: the Filter whose permanents give the
-- colors, or the tally whose members give the card types, visited as the
-- members Count it reads as.
onePerChildren :: (Applicative f) => (Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword)) -> (Quantity.Quantity -> f Quantity.Quantity) -> OnePer.OnePer -> f OnePer.OnePer
onePerChildren visitFilter visitQuantity per = case per of
  OnePer.ColorAmong among -> OnePer.ColorAmong <$> visitFilter among
  OnePer.Owner -> pure per
  OnePer.CardType Nothing -> pure per
  OnePer.CardType (Just (KeywordTally.MkKeywordTally within filter_)) ->
    let back whole = case whole of
          Quantity.Count (Count.MkCount within' filter' _) -> OnePer.CardType (Just (KeywordTally.MkKeywordTally within' filter'))
          _ -> per
     in back <$> visitQuantity (Quantity.Count (Count.MkCount within filter_ Aggregation.Members))

pickedActChildren :: (Applicative f) => EffectChildren card ability f -> PickedAct.PickedAct -> f PickedAct.PickedAct
pickedActChildren c act = case act of
  PickedAct.Caused _ -> pure act
  PickedAct.AttachTo named -> PickedAct.AttachTo <$> onSlot c named
  PickedAct.AttachSource -> pure act
  PickedAct.PutCounter kind -> PickedAct.PutCounter <$> onCounterKind c kind
  PickedAct.PutOntoBattlefield -> pure act

-- | A battlefield choice's children (CR 608.2d): what it picks among, who
-- picks, how many and within what total.
chosenPermanentsChildren :: (Applicative f) => ObjectRefChildren f -> ChosenPermanents.ChosenPermanents -> f ChosenPermanents.ChosenPermanents
chosenPermanentsChildren c (ChosenPermanents.MkChosenPermanents filter_ chooser count total zone own selection apart) =
  ChosenPermanents.MkChosenPermanents
    <$> refFilter c filter_
    <*> refPlayer c chooser
    <*> howManyChildren (refQuantity c) count
    <*> traverse (\(TotalCap.MkTotalCap weight most) -> TotalCap.MkTotalCap <$> refQuantity c weight <*> refQuantity c most) total
    <*> pure zone
    <*> pure own
    <*> pure selection
    <*> pure apart

-- | One visitor per kind of child a rule-affecting row holds (CR 613.11): a
-- restriction on declaring attackers or blockers (CR 508.1c, 509.1b), a cost to
-- attack or block (CR 508.1h, 509.1d), and the other rows of a RuleAbilities.
data RuleChildren f = MkRuleChildren
  { -- | The objects a rule applies to.
    ruleAffected :: Affected.Affected -> f Affected.Affected,
    -- | A Filter a field holds: the creatures on the other side, the company,
    -- the attachers, the aimers.
    ruleFilter :: Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword),
    -- | The gate a rule applies under, whole.
    ruleCondition :: Condition.Condition -> f Condition.Condition,
    -- | A Quantity a field holds: a counted share, a block amount.
    ruleQuantity :: Quantity.Quantity -> f Quantity.Quantity,
    -- | A taxed creature's fixed share, whole.
    ruleCost :: Cost.Cost Keyword.Keyword -> f (Cost.Cost Keyword.Keyword),
    -- | The kind of counter a counter restriction or limit names (CR 122.1), whole.
    ruleCounterKind :: CounterKind.CounterKind Keyword.Keyword -> f (CounterKind.CounterKind Keyword.Keyword),
    -- | Which activated abilities an activation prohibition reaches, whole.
    ruleActivations :: ActivationCriteria.ActivationCriteria Keyword.Keyword -> f (ActivationCriteria.ActivationCriteria Keyword.Keyword),
    -- | The turn's history a rule's own player scope reads (playerScopeReads).
    ruleLooksBack :: HistoryRead.HistoryRead -> f ()
  }

ruleLeaves :: (Applicative f) => RuleChildren f
ruleLeaves =
  MkRuleChildren
    { ruleAffected = pure,
      ruleFilter = pure,
      ruleCondition = pure,
      ruleQuantity = pure,
      ruleCost = pure,
      ruleCounterKind = pure,
      ruleActivations = pure,
      ruleLooksBack = const (pure ())
    }

-- | CR 608.2i: the part of the turn's history deciding who is in this scope.
playerScopeReads :: PlayerScope.PlayerScope -> Maybe HistoryRead.HistoryRead
playerScopeReads players = case players of
  PlayerScope.Related _ -> Nothing
  PlayerScope.Superlative _ -> Nothing
  PlayerScope.InRole _ -> Nothing
  PlayerScope.NamedBySource which -> sourcePlayerReads which
  PlayerScope.AttackedYou _ _ -> Just HistoryRead.Attacks

sourcePlayerReads :: SourcePlayer.SourcePlayer -> Maybe HistoryRead.HistoryRead
sourcePlayerReads which = case which of
  SourcePlayer.Enchanted -> Nothing
  SourcePlayer.HostController -> Nothing
  SourcePlayer.Chosen -> Nothing
  SourcePlayer.LastChoseWord _ -> Nothing
  SourcePlayer.Defending -> Nothing
  SourcePlayer.Attacking -> Nothing
  SourcePlayer.AttackedThisTurn -> Just HistoryRead.Attacks
  SourcePlayer.Owner -> Nothing
  SourcePlayer.Controller -> Nothing

-- | A RuleAbilities' children (CR 613.11), row by row.
ruleAbilitiesChildren :: (Applicative f) => RuleChildren f -> RuleAbilities.RuleAbilities -> f RuleAbilities.RuleAbilities
ruleAbilitiesChildren c (RuleAbilities.MkRuleAbilities activationProhibitions attachRestrictions attackCosts rulePermissions attackRequirements blockCosts blockPermissions blockRequirements combatRestrictions counterRestrictions keywordCostRestrictions entryRestrictions objectRestrictions targetRestrictions untapRestrictions counterLimits) =
  RuleAbilities.MkRuleAbilities
    <$> traverse (activationProhibitionChildren c) activationProhibitions
    <*> traverse (attachRestrictionChildren c) attachRestrictions
    <*> traverse (attackCostChildren c) attackCosts
    <*> traverse (rulePermissionChildren c) rulePermissions
    <*> traverse (attackRequirementChildren c) attackRequirements
    <*> traverse (blockCostChildren c) blockCosts
    <*> traverse (blockPermissionChildren c) blockPermissions
    <*> traverse (blockRequirementChildren c) blockRequirements
    <*> traverse (combatRestrictionChildren c) combatRestrictions
    <*> traverse (counterRestrictionChildren c) counterRestrictions
    <*> traverse (keywordCostRestrictionChildren c) keywordCostRestrictions
    <*> traverse (entryRestrictionChildren c) entryRestrictions
    <*> traverse (objectRestrictionChildren c) objectRestrictions
    <*> traverse (targetRestrictionChildren c) targetRestrictions
    <*> traverse (untapRestrictionChildren c) untapRestrictions
    <*> traverse (counterLimitChildren c) counterLimits

-- | An activation prohibition's children (CR 602.5). Its ability name is left
-- as it is.
activationProhibitionChildren :: (Applicative f) => RuleChildren f -> ActivationProhibition.ActivationProhibition -> f ActivationProhibition.ActivationProhibition
activationProhibitionChildren c (ActivationProhibition.MkActivationProhibition affected criteria name) =
  ActivationProhibition.MkActivationProhibition <$> ruleAffected c affected <*> ruleActivations c criteria <*> pure name

attachRestrictionChildren :: (Applicative f) => RuleChildren f -> AttachRestriction.AttachRestriction -> f AttachRestriction.AttachRestriction
attachRestrictionChildren c (AttachRestriction.MkAttachRestriction affected attachers while spares) =
  AttachRestriction.MkAttachRestriction <$> ruleAffected c affected <*> ruleFilter c attachers <*> traverse (ruleCondition c) while <*> traverse (ruleFilter c) spares

-- | A rule permission's children. The rule it waives and what the attack may be
-- aimed at are left as they are, CantAttackPlayer's defenders and kinds.
rulePermissionChildren :: (Applicative f) => RuleChildren f -> RulePermission.RulePermission -> f RulePermission.RulePermission
rulePermissionChildren c (RulePermission.MkRulePermission affected while waives against attackers) =
  RulePermission.MkRulePermission <$> ruleAffected c affected <*> traverse (ruleCondition c) while <*> pure waives <*> pure against <*> traverse (ruleFilter c) attackers

-- | An attack requirement's children (CR 508.1d). The defender it names, the
-- trigger's scope and its arity are left as they are.
attackRequirementChildren :: (Applicative f) => RuleChildren f -> AttackRequirement.AttackRequirement -> f AttackRequirement.AttackRequirement
attackRequirementChildren c (AttackRequirement.MkAttackRequirement subject object_ while ifAttacking among arity) =
  AttackRequirement.MkAttackRequirement <$> ruleAffected c subject <*> pure object_ <*> traverse (ruleCondition c) while <*> traverse (ruleAffected c) ifAttacking <*> pure among <*> pure arity

blockPermissionChildren :: (Applicative f) => RuleChildren f -> BlockPermission.BlockPermission -> f BlockPermission.BlockPermission
blockPermissionChildren c (BlockPermission.MkBlockPermission affected additional while) =
  BlockPermission.MkBlockPermission <$> ruleAffected c affected <*> traverse (ruleQuantity c) additional <*> traverse (ruleCondition c) while

-- | A block requirement's children (CR 509.1c). Its arity and blocker count are
-- left as they are.
blockRequirementChildren :: (Applicative f) => RuleChildren f -> BlockRequirement.BlockRequirement -> f BlockRequirement.BlockRequirement
blockRequirementChildren c (BlockRequirement.MkBlockRequirement subject attacker while arity blockers) =
  BlockRequirement.MkBlockRequirement <$> traverse (ruleAffected c) subject <*> traverse (ruleAffected c) attacker <*> traverse (ruleCondition c) while <*> pure arity <*> pure blockers

-- | A counter restriction's children (CR 122.1).
counterRestrictionChildren :: (Applicative f) => RuleChildren f -> CounterRestriction.CounterRestriction -> f CounterRestriction.CounterRestriction
counterRestrictionChildren c (CounterRestriction.MkCounterRestriction act affected kind) =
  CounterRestriction.MkCounterRestriction act <$> ruleAffected c affected <*> traverse (ruleCounterKind c) kind

-- | A counter limit's children (CR 122.4). Its N is left as it is.
counterLimitChildren :: (Applicative f) => RuleChildren f -> CounterLimit.CounterLimit -> f CounterLimit.CounterLimit
counterLimitChildren c (CounterLimit.MkCounterLimit kind atMost) =
  CounterLimit.MkCounterLimit <$> ruleCounterKind c kind <*> pure atMost

-- | A special action's effects (CR 116.2, 307.5), each through `visit`; a
-- CR 116.2d ignore is left whole.
specialActionChildren :: (Applicative f) => (effect -> f effect) -> SpecialAction.SpecialAction effect -> f (SpecialAction.SpecialAction effect)
specialActionChildren visit x = case x of
  SpecialAction.DiscardThisAnyTime -> pure x
  SpecialAction.IgnoreThisUntilEndOfTurn {} -> pure x
  SpecialAction.Perform (Performance.MkPerformance restrictions cost effects) -> SpecialAction.Perform . Performance.MkPerformance restrictions cost <$> traverse visit effects

-- | A keyword cost restriction's children (CR 702.122d, 702.196b).
keywordCostRestrictionChildren :: (Applicative f) => RuleChildren f -> KeywordCostRestriction.KeywordCostRestriction -> f KeywordCostRestriction.KeywordCostRestriction
keywordCostRestrictionChildren c (KeywordCostRestriction.MkKeywordCostRestriction part affected) =
  KeywordCostRestriction.MkKeywordCostRestriction part <$> ruleAffected c affected

-- | An entry restriction's children. Its origin zones are left as they are.
entryRestrictionChildren :: (Applicative f) => RuleChildren f -> EntryRestriction.EntryRestriction -> f EntryRestriction.EntryRestriction
entryRestrictionChildren c (EntryRestriction.MkEntryRestriction affected origins) =
  EntryRestriction.MkEntryRestriction <$> ruleAffected c affected <*> pure origins

-- | A sacrifice restriction's children (CR 701.21).
objectRestrictionChildren :: (Applicative f) => RuleChildren f -> ObjectRestriction.ObjectRestriction -> f ObjectRestriction.ObjectRestriction
objectRestrictionChildren c (ObjectRestriction.MkObjectRestriction action affected while) =
  ObjectRestriction.MkObjectRestriction action <$> ruleAffected c affected <*> traverse (ruleCondition c) while

-- | A target restriction's children. Its stack object kind and stance are left
-- as they are.
targetRestrictionChildren :: (Applicative f) => RuleChildren f -> TargetRestriction.TargetRestriction Affected.Affected -> f (TargetRestriction.TargetRestriction Affected.Affected)
targetRestrictionChildren c (TargetRestriction.MkTargetRestriction affected kind aimers only stance) =
  TargetRestriction.MkTargetRestriction <$> ruleAffected c affected <*> pure kind <*> ruleFilter c aimers <*> traverse (ruleFilter c) only <*> pure stance

-- | An untap restriction's children (CR 502.3). What it holds back is left as
-- it is.
untapRestrictionChildren :: (Applicative f) => RuleChildren f -> UntapRestriction.UntapRestriction -> f UntapRestriction.UntapRestriction
untapRestrictionChildren c (UntapRestriction.MkUntapRestriction affected hold while) =
  let held = case hold of
        UntapHold.Forbidden -> pure hold
        UntapHold.Elective kind -> UntapHold.Elective <$> traverse (ruleCounterKind c) kind
        UntapHold.AtMost _ -> pure hold
        UntapHold.DuringOthersSteps _ -> pure hold
        UntapHold.OfChosenType _ -> pure hold
        UntapHold.Never -> pure hold
   in UntapRestriction.MkUntapRestriction <$> ruleAffected c affected <*> held <*> traverse (ruleCondition c) while

-- | One visitor per kind of child an Affected holds.
data AffectedChildren f = MkAffectedChildren
  { -- | A frozen id set (CR 611.2c), whole.
    affectedObjects :: Set.Set ObjectId.ObjectId -> f (Set.Set ObjectId.ObjectId),
    -- | The Filter a matching arm holds.
    affectedFilter :: Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword),
    -- | How long a permission's card stays covered (CR 611.3d), whole.
    affectedDuration :: Duration.Duration -> f Duration.Duration,
    -- | A matching arm's cast ordinal, whole; it reads the turn's casts.
    affectedOrdinal :: TurnOrdinal.TurnOrdinal -> f TurnOrdinal.TurnOrdinal,
    -- | The number a matching arm's Filter compares against.
    affectedAmount :: Quantity.Quantity -> f Quantity.Quantity
  }

affectedChildren :: (Applicative f) => AffectedChildren f -> Affected.Affected -> f Affected.Affected
affectedChildren c affected = case affected of
  Affected.TheseObjects objects -> Affected.TheseObjects <$> affectedObjects c objects
  Affected.Matching filter_ -> Affected.Matching <$> affectedFilter c filter_
  Affected.MatchingAnywhere filter_ -> Affected.MatchingAnywhere <$> affectedFilter c filter_
  Affected.MatchingOffBattlefield filter_ onlyNth amount -> Affected.MatchingOffBattlefield <$> affectedFilter c filter_ <*> traverse (affectedOrdinal c) onlyNth <*> traverse (affectedAmount c) amount
  Affected.Attached -> pure affected
  Affected.AttachedPlayerControls filter_ -> Affected.AttachedPlayerControls <$> affectedFilter c filter_
  Affected.PlayedThisWay duration -> Affected.PlayedThisWay <$> affectedDuration c duration
  Affected.SharedByHost attachment host others -> Affected.SharedByHost <$> affectedFilter c attachment <*> affectedFilter c host <*> affectedFilter c others

-- | One visitor per kind of child a Modification holds (CR 613.1).
data ModificationChildren ability f = MkModificationChildren
  { -- | A keyword gained or lost (CR 613.1f), whole.
    modificationKeyword :: Keyword.Keyword -> f Keyword.Keyword,
    -- | A keyword a backup grant carries, stamped from its source as the
    -- ability was put on the stack (CR 702.165d), whole.
    modificationStampedKeyword :: Keyword.Keyword -> f Keyword.Keyword,
    -- | An enchant ability's target slot, gained or lost (CR 702.5a), whole.
    modificationTargetSlot :: TargetSlot.TargetSlot -> f TargetSlot.TargetSlot,
    -- | A permission to be cast (CR 601.3), whole.
    modificationCastingPermission :: CastingPermission.CastingPermission -> f CastingPermission.CastingPermission,
    -- | A quoted ability granted, alone or with a full text (CR 612.6).
    modificationAbility :: ability -> f ability,
    -- | A Filter a grant or a name change holds.
    modificationFilter :: Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword),
    -- | A restriction on activating a lent card's abilities, whole.
    modificationRestriction :: ActivationRestriction.ActivationRestriction -> f ActivationRestriction.ActivationRestriction,
    -- | The name of the abilities an object loses.
    modificationAbilityName :: AbilityName.AbilityName -> f AbilityName.AbilityName,
    -- | A Quantity a power, toughness or intensity change holds.
    modificationQuantity :: Quantity.Quantity -> f Quantity.Quantity,
    -- | The player whose graveyard a full text is read from (CR 612.6).
    modificationPlayer :: PlayerRef.PlayerRef -> f PlayerRef.PlayerRef,
    -- | The slot whose ability's grant a gain repeats (CR 702.165a).
    modificationSlot :: SlotName.SlotName -> f SlotName.SlotName,
    -- | The land type an object becomes or gains (CR 305.7).
    modificationLandSubtype :: Subtype.Subtype -> f Subtype.Subtype,
    -- | The creature type an object becomes or gains (CR 205.1a, 205.1b).
    modificationCreatureSubtype :: Subtype.Subtype -> f Subtype.Subtype,
    -- | The colours an object becomes or gains (CR 105.3), whole.
    modificationColors :: Set.Set Color.Color -> f (Set.Set Color.Color)
  }

modificationLeaves :: (Applicative f) => ModificationChildren ability f
modificationLeaves =
  MkModificationChildren
    { modificationKeyword = pure,
      modificationStampedKeyword = pure,
      modificationTargetSlot = pure,
      modificationCastingPermission = pure,
      modificationAbility = pure,
      modificationFilter = pure,
      modificationRestriction = pure,
      modificationAbilityName = pure,
      modificationQuantity = pure,
      modificationPlayer = pure,
      modificationSlot = pure,
      modificationLandSubtype = pure,
      modificationCreatureSubtype = pure,
      modificationColors = pure
    }

modificationDesignator :: (Applicative f) => ModificationChildren ability f -> KeywordDesignator.KeywordDesignator Keyword.Keyword -> f (KeywordDesignator.KeywordDesignator Keyword.Keyword)
modificationDesignator c designator = case designator of
  KeywordDesignator.OfKeyword k -> KeywordDesignator.OfKeyword <$> modificationKeyword c k
  KeywordDesignator.OfInstance k n -> (\x -> KeywordDesignator.OfInstance x n) <$> modificationKeyword c k
  KeywordDesignator.OfFamily _ -> pure designator
  KeywordDesignator.Printed _ -> pure designator

-- | A cost keyword's only child, a beam me up's unreturnable Filter.
costKeywordChildren :: (Applicative f) => (Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword)) -> CostKeyword.CostKeyword -> f CostKeyword.CostKeyword
costKeywordChildren visit costKeyword = case costKeyword of
  CostKeyword.Flashback -> pure costKeyword
  CostKeyword.Scavenge -> pure costKeyword
  CostKeyword.Unearth -> pure costKeyword
  CostKeyword.Fossilize _ -> pure costKeyword
  CostKeyword.Embalm -> pure costKeyword
  CostKeyword.Encore _ -> pure costKeyword
  CostKeyword.Equip -> pure costKeyword
  CostKeyword.Disguise -> pure costKeyword
  CostKeyword.Blitz -> pure costKeyword
  CostKeyword.Evoke _ -> pure costKeyword
  CostKeyword.Spectacle _ -> pure costKeyword
  CostKeyword.Harmonize -> pure costKeyword
  CostKeyword.Mayhem -> pure costKeyword
  CostKeyword.Replicate -> pure costKeyword
  CostKeyword.Emerge -> pure costKeyword
  CostKeyword.Escape _ -> pure costKeyword
  CostKeyword.BeamMeUp unreturnable -> CostKeyword.BeamMeUp <$> traverse visit unreturnable

-- | A Modification's children (CR 613.1). Its change modes, card types,
-- supertypes, unfamilied subtypes, stored word change, names, controllers,
-- keyword families and combat damage markers are left as they are; a cost
-- keyword's only child is a beam me up's unreturnable Filter.
modificationChildren :: (Applicative f) => ModificationChildren ability f -> Modification.Modification ability -> f (Modification.Modification ability)
modificationChildren c modification = case modification of
  Modification.GainKeyword gained -> Modification.GainKeyword <$> modificationKeyword c gained
  Modification.GainKeywordAtManaCost costKeyword ->
    Modification.GainKeywordAtManaCost <$> costKeywordChildren (modificationFilter c) costKeyword
  Modification.GainEnchant targetSlot -> Modification.GainEnchant <$> modificationTargetSlot c targetSlot
  Modification.LoseEnchant targetSlot -> Modification.LoseEnchant <$> modificationTargetSlot c targetSlot
  Modification.GainCastingPermission permission -> Modification.GainCastingPermission <$> modificationCastingPermission c permission
  Modification.GainAbility ability -> Modification.GainAbility <$> modificationAbility c ability
  Modification.GainAbilitiesOfSource shared -> case shared of
    SourceAbilities.Below keywords -> Modification.GainAbilitiesOfSource . SourceAbilities.Below . Set.fromList <$> traverse (modificationStampedKeyword c) (Set.toList keywords)
    SourceAbilities.SharedBy sharing -> Modification.GainAbilitiesOfSource . SourceAbilities.SharedBy <$> modificationSlot c sharing
  Modification.GainThisAbility -> pure Modification.GainThisAbility
  Modification.GainChosenKeyword -> pure Modification.GainChosenKeyword
  Modification.GainAbilitiesOfChosenCard -> pure Modification.GainAbilitiesOfChosenCard
  Modification.GainKeywordsAmong designator from among ->
    (\d -> Modification.GainKeywordsAmong d from) <$> modificationDesignator c designator <*> modificationFilter c among
  Modification.GainCardAbilities (CardAbilities.MkCardAbilities from cards triggered only loyalty restrictions) ->
    fmap Modification.GainCardAbilities (CardAbilities.MkCardAbilities from <$> modificationFilter c cards <*> pure triggered <*> pure only <*> pure loyalty <*> traverse (modificationRestriction c) restrictions)
  -- The lender is a reserved name (Binding.acquiredFrom), never a card's.
  Modification.GainLentKeyword (LentKeyword.MkLentKeyword held instances lender triggered restrictions) ->
    fmap Modification.GainLentKeyword ((\k -> LentKeyword.MkLentKeyword k instances lender triggered) <$> modificationKeyword c held <*> traverse (modificationRestriction c) restrictions)
  Modification.GainAbilitiesOfStickers stickered -> Modification.GainAbilitiesOfStickers <$> modificationFilter c stickered
  Modification.LoseAllAbilities _ -> pure modification
  Modification.CantHaveAbilities _ -> pure modification
  Modification.LoseNamedAbility name -> Modification.LoseNamedAbility <$> modificationAbilityName c name
  Modification.LoseKeyword lost -> Modification.LoseKeyword <$> modificationKeyword c lost
  Modification.LoseKeywordFamily _ -> pure modification
  Modification.CantHaveKeyword designator -> Modification.CantHaveKeyword <$> modificationDesignator c designator
  Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness power toughness) ->
    fmap Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness <$> traverse (modificationQuantity c) power <*> traverse (modificationQuantity c) toughness)
  Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness power toughness) ->
    fmap Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness <$> modificationQuantity c power <*> modificationQuantity c toughness)
  Modification.LandSubtype mode subtype -> Modification.LandSubtype mode <$> modificationLandSubtype c subtype
  Modification.ChosenSubtype {} -> pure modification
  Modification.CreatureSubtype mode subtype -> Modification.CreatureSubtype mode <$> modificationCreatureSubtype c subtype
  Modification.AddEverySubtype _ -> pure modification
  Modification.LoseEverySubtype _ -> pure modification
  Modification.SetCreatureSubtypesOfLastCardExiledWith filter_ -> Modification.SetCreatureSubtypesOfLastCardExiledWith <$> modificationFilter c filter_
  Modification.Subtype {} -> pure modification
  Modification.RemoveSubtype _ -> pure modification
  Modification.CardType {} -> pure modification
  Modification.LoseCardType _ -> pure modification
  Modification.AddSupertype _ -> pure modification
  Modification.RemoveSupertype _ -> pure modification
  Modification.ChangeWord _ -> pure modification
  Modification.ChosenColorWord -> pure modification
  Modification.MoveTextBoxes _ -> pure modification
  Modification.HasExiledTextBoxes -> pure modification
  Modification.AddNamesMatching filter_ -> Modification.AddNamesMatching <$> modificationFilter c filter_
  Modification.HasFullText (FullText.MkFullText graveyard alsoHas) ->
    fmap Modification.HasFullText (FullText.MkFullText <$> modificationPlayer c graveyard <*> traverse (modificationAbility c) alsoHas)
  Modification.SetName {} -> pure modification
  Modification.InsertNameWords _ -> pure modification
  Modification.DeleteNameInitial -> pure modification
  Modification.SetController _ -> pure modification
  Modification.SetControllerToSource _ -> pure modification
  Modification.Colors reach mode colors -> Modification.Colors reach mode <$> modificationColors c colors
  Modification.ChosenColor _ -> pure modification
  Modification.SwitchPowerToughness -> pure modification
  Modification.FixPowerToughness {} -> pure modification
  Modification.AssignCombatDamage _ -> pure modification
  Modification.AssignCombatDamageAs {} -> pure modification
  Modification.GrantsController _ -> pure modification
  Modification.TapsCounting keywords count -> (\x -> Modification.TapsCounting x count) <$> traverse (modificationFilter c) keywords
  Modification.IncreaseCost _ -> pure modification
  Modification.SetManaCost _ -> pure modification
  Modification.SetManaValue _ -> pure modification
  Modification.LoyaltyIs measure -> case measure of
    LoyaltyMeasure.Toughness -> pure modification
    LoyaltyMeasure.Permanents (CountedLoyalty.MkCountedLoyalty permanents token) ->
      (\x colors subtypes -> Modification.LoyaltyIs (LoyaltyMeasure.Permanents (CountedLoyalty.MkCountedLoyalty x token {VanillaCreatureToken.colors = colors, VanillaCreatureToken.subtypes = subtypes})))
        <$> modificationFilter c permanents
        <*> modificationColors c (VanillaCreatureToken.colors token)
        <*> traverse (modificationCreatureSubtype c) (VanillaCreatureToken.subtypes token)
  Modification.ExchangeCounterBonuses -> pure modification
  Modification.NotesExiled -> pure modification
  Modification.SetPrinted {} -> pure modification
  Modification.CantBeGoaded -> pure modification
  Modification.SharesBonuses filter_ -> Modification.SharesBonuses <$> modificationFilter c filter_
  Modification.LethalDamage _ -> pure modification
  Modification.Goaded _ -> pure modification
  Modification.Intensify quantity -> Modification.Intensify <$> modificationQuantity c quantity

-- | A combat restriction's children (CR 508.1c, 509.1b). Its name, attack
-- limit, comparison, company count and defenders are left as they are.
combatRestrictionChildren :: (Applicative f) => RuleChildren f -> CombatRestriction.CombatRestriction -> f CombatRestriction.CombatRestriction
combatRestrictionChildren c restriction =
  let affectedUnlessChildren (AffectedUnless.MkAffectedUnless affected unless name amount) =
        AffectedUnless.MkAffectedUnless <$> ruleAffected c affected <*> traverse (ruleCondition c) unless <*> pure name <*> traverse (ruleQuantity c) amount
      aloneUnlessChildren (AloneUnless.MkAloneUnless affected alongside others unless name) =
        AloneUnless.MkAloneUnless <$> ruleAffected c affected <*> traverse (ruleFilter c) alongside <*> pure others <*> traverse (ruleCondition c) unless <*> pure name
   in case restriction of
        CombatRestriction.CantAttack x -> CombatRestriction.CantAttack <$> affectedUnlessChildren x
        CombatRestriction.CantBlock x -> CombatRestriction.CantBlock <$> affectedUnlessChildren x
        CombatRestriction.CantBeAttacked x -> CombatRestriction.CantBeAttacked <$> affectedUnlessChildren x
        CombatRestriction.CantBeBlockedBy (CantBeBlockedBy.MkCantBeBlockedBy affected blockers frame unless name amount) ->
          fmap CombatRestriction.CantBeBlockedBy (CantBeBlockedBy.MkCantBeBlockedBy <$> ruleAffected c affected <*> ruleFilter c blockers <*> pure frame <*> traverse (ruleCondition c) unless <*> pure name <*> traverse (ruleQuantity c) amount)
        CombatRestriction.CantBlockCreatures (CantBlockCreatures.MkCantBlockCreatures affected attackers unless name) ->
          fmap CombatRestriction.CantBlockCreatures (CantBlockCreatures.MkCantBlockCreatures <$> ruleAffected c affected <*> ruleFilter c attackers <*> traverse (ruleCondition c) unless <*> pure name)
        CombatRestriction.CantAttackPlayer (CantAttackPlayer.MkCantAttackPlayer affected defenders kinds unless name) ->
          fmap CombatRestriction.CantAttackPlayer (CantAttackPlayer.MkCantAttackPlayer <$> ruleAffected c affected <*> (defenders <$ Foldable.traverse_ (ruleLooksBack c) (playerScopeReads defenders)) <*> pure kinds <*> traverse (ruleCondition c) unless <*> pure name)
        CombatRestriction.CantAttackAlone x -> CombatRestriction.CantAttackAlone <$> aloneUnlessChildren x
        CombatRestriction.CantAttackMoreThan (AttackLimitUnless.MkAttackLimitUnless limit defenders unless) ->
          fmap CombatRestriction.CantAttackMoreThan (AttackLimitUnless.MkAttackLimitUnless limit defenders <$> traverse (ruleCondition c) unless)
        CombatRestriction.CantAttackOddly players -> CombatRestriction.CantAttackOddly players <$ Foldable.traverse_ (ruleLooksBack c) (playerScopeReads players)
        CombatRestriction.CantBlockAlone x -> CombatRestriction.CantBlockAlone <$> aloneUnlessChildren x
        CombatRestriction.CantBlockMoreThan (LimitUnless.MkLimitUnless limit comparison attackers counting unless) ->
          fmap CombatRestriction.CantBlockMoreThan (LimitUnless.MkLimitUnless <$> ruleQuantity c limit <*> pure comparison <*> traverse (ruleAffected c) attackers <*> traverse (ruleAffected c) counting <*> traverse (ruleCondition c) unless)

-- | A cost to attack's children (CR 508.1h). Its scope is left as it is.
attackCostChildren :: (Applicative f) => RuleChildren f -> AttackCost.AttackCost -> f AttackCost.AttackCost
attackCostChildren c (AttackCost.MkAttackCost subject perAttacker scope_ while) =
  AttackCost.MkAttackCost <$> ruleAffected c subject <*> perCreatureChildren c perAttacker <*> pure scope_ <*> traverse (ruleCondition c) while

-- | A cost to block's children (CR 509.1d).
blockCostChildren :: (Applicative f) => RuleChildren f -> BlockCost.BlockCost -> f BlockCost.BlockCost
blockCostChildren c (BlockCost.MkBlockCost subject perBlocker attackers frame while) =
  BlockCost.MkBlockCost <$> ruleAffected c subject <*> perCreatureChildren c perBlocker <*> traverse (ruleFilter c) attackers <*> pure frame <*> traverse (ruleCondition c) while

-- | One taxed creature's share of a cost to attack or block (CR 508.1h, 509.1d).
perCreatureChildren :: (Applicative f) => RuleChildren f -> PerCreature.PerCreature -> f PerCreature.PerCreature
perCreatureChildren c share = case share of
  PerCreature.Fixed cost -> PerCreature.Fixed <$> ruleCost c cost
  PerCreature.Counted quantity -> PerCreature.Counted <$> ruleQuantity c quantity

-- | One visitor per kind of child a mana payload holds: an addition (CR
-- 106.1), its spending restriction and rider (CR 106.6), and a clause spending
-- mana as though it were another type (CR 609.4b).
data ManaChildren f = MkManaChildren
  { -- | A Filter a field holds: a restriction's spells, a rider's objects, the
    -- permanents a type could come from (CR 106.7).
    manaCriterion :: Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword),
    -- | How much mana an addition adds.
    manaQuantity :: Quantity.Quantity -> f Quantity.Quantity,
    -- | A player a field names: who adds the mana, whose pool is counted.
    manaPlayer :: PlayerRef.PlayerRef -> f PlayerRef.PlayerRef,
    -- | The slot a production reads: the permanent tapped for mana (CR 106.12a).
    manaSlot :: SlotName.SlotName -> f SlotName.SlotName,
    -- | The keyword whose activations a restriction admits, whole.
    manaDesignator :: KeywordDesignator.KeywordDesignator Keyword.Keyword -> f (KeywordDesignator.KeywordDesignator Keyword.Keyword),
    -- | The mana a spend-as-though clause speaks about (CR 609.4b), whole.
    manaSpent :: ManaFilter.ManaFilter -> f ManaFilter.ManaFilter,
    -- | The types a spend-as-though clause lets that mana pay as (CR 609.4b), whole.
    manaAsThough :: Set.Set ManaType.ManaType -> f (Set.Set ManaType.ManaType),
    -- | The keyword a rider grants the spell its mana paid for (CR 106.6).
    manaKeyword :: Keyword.Keyword -> f Keyword.Keyword,
    -- | How long a rider's grant lasts (CR 611.2).
    manaDuration :: Duration.Duration -> f Duration.Duration,
    -- | A read of the game's history an nth-spell restriction makes (CR 601.2i).
    manaLooksBack :: HistoryRead.HistoryRead -> f ()
  }

manaLeaves :: (Applicative f) => ManaChildren f
manaLeaves =
  MkManaChildren
    { manaCriterion = pure,
      manaQuantity = pure,
      manaPlayer = pure,
      manaSlot = pure,
      manaDesignator = pure,
      manaSpent = pure,
      manaAsThough = pure,
      manaKeyword = pure,
      manaDuration = pure,
      manaLooksBack = const (pure ())
    }

-- | A mana addition's children (CR 106.1). Its retention is left as it is.
manaAdditionChildren :: (Applicative f) => ManaChildren f -> ManaAddition.ManaAddition -> f ManaAddition.ManaAddition
manaAdditionChildren c (ManaAddition.MkManaAddition adder production count retention restriction rider whenSpent choosesColor) =
  ManaAddition.MkManaAddition
    <$> manaPlayer c adder
    <*> manaProductionChildren c production
    <*> manaQuantity c count
    <*> pure retention
    <*> traverse (manaRestrictionChildren c) restriction
    <*> traverse (manaRiderChildren c) rider
    <*> traverse (\(WhenSpent.MkWhenSpent casts activations spender ability duration) -> WhenSpent.MkWhenSpent <$> manaCriterion c casts <*> pure activations <*> pure spender <*> pure ability <*> traverse (manaDuration c) duration) whenSpent
    <*> pure choosesColor

-- | A mana production's children. The types a permanent could produce (CR
-- 106.7) and the counted pool's types (CR 701.10f) are left as they are.
manaProductionChildren :: (Applicative f) => ManaChildren f -> ManaProduction.ManaProduction -> f ManaProduction.ManaProduction
manaProductionChildren c production = case production of
  ManaProduction.OfType _ -> pure production
  ManaProduction.OneOf _ -> pure production
  ManaProduction.AnyColor _ -> pure production
  ManaProduction.Chosen -> pure production
  ManaProduction.SnowSymbol -> pure production
  ManaProduction.Noted _ -> pure production
  ManaProduction.CouldProduce (CouldProduce.MkCouldProduce among types) -> fmap ManaProduction.CouldProduce (CouldProduce.MkCouldProduce <$> manaCriterion c among <*> pure types)
  ManaProduction.Pooled (ManaCount.MkManaCount whose filter_) -> fmap ManaProduction.Pooled (ManaCount.MkManaCount <$> manaPlayer c whose <*> pure filter_)
  ManaProduction.ProducedByTapped -> production <$ manaSlot c Binding.Engine.manaSource
  ManaProduction.InCommanderIdentity -> pure production
  ManaProduction.Circled -> pure production
  ManaProduction.NotedColors _ _ -> pure production
  ManaProduction.ColorAmong (ColorAmong.MkColorAmong among spread) -> fmap ManaProduction.ColorAmong (ColorAmong.MkColorAmong <$> manaCriterion c among <*> pure spread)
  ManaProduction.ManaCostOf (ManaCostOf.MkManaCostOf among symbols) -> fmap ManaProduction.ManaCostOf (ManaCostOf.MkManaCostOf <$> manaCriterion c among <*> pure symbols)

-- | A spending restriction's children (CR 106.6). Its flags and the symbols it
-- names are left as they are.
manaRestrictionChildren :: (Applicative f) => ManaChildren f -> ManaRestriction.ManaRestriction -> f ManaRestriction.ManaRestriction
manaRestrictionChildren c (ManaRestriction.MkManaRestriction casts activations keywordAbilities unlocks turnsFaceUp turnUpProcedures foretells prohibits paysGeneric paysCostsContaining nthCast makesTokens resolutions) =
  ManaRestriction.MkManaRestriction
    <$> traverse (manaCriterion c) casts
    <*> traverse (manaCriterion c) activations
    <*> traverse (manaDesignator c) keywordAbilities
    <*> traverse (manaCriterion c) unlocks
    <*> traverse (manaCriterion c) turnsFaceUp
    <*> pure turnUpProcedures
    <*> traverse (manaCriterion c) foretells
    <*> pure prohibits
    <*> pure paysGeneric
    <*> pure paysCostsContaining
    <*> traverse (\n -> n <$ manaLooksBack c HistoryRead.Casts) nthCast
    <*> pure makesTokens
    <*> traverse (manaCriterion c) resolutions

-- | A mana rider's children (CR 106.6).
manaRiderChildren :: (Applicative f) => ManaChildren f -> ManaRider.ManaRider -> f ManaRider.ManaRider
manaRiderChildren c (ManaRider.MkManaRider condition effect) =
  ManaRider.MkManaRider <$> manaCriterion c condition <*> manaRiderEffectChildren c effect

-- | A mana rider's payload's children (CR 106.6).
manaRiderEffectChildren :: (Applicative f) => ManaChildren f -> ManaRiderEffect.ManaRiderEffect -> f ManaRiderEffect.ManaRiderEffect
manaRiderEffectChildren c effect = case effect of
  ManaRiderEffect.CantBeCountered -> pure effect
  ManaRiderEffect.GainsKeyword granted lasting -> ManaRiderEffect.GainsKeyword <$> manaKeyword c granted <*> manaDuration c lasting
  ManaRiderEffect.SetsBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness power toughness) lasting -> (\p t -> ManaRiderEffect.SetsBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness p t)) <$> traverse (manaQuantity c) power <*> traverse (manaQuantity c) toughness <*> manaDuration c lasting
  ManaRiderEffect.EntersWithCounters (WithCounters.MkWithCounters counters) -> ManaRiderEffect.EntersWithCounters . WithCounters.MkWithCounters <$> traverse (manaQuantity c) counters

-- | A spend-as-though clause's children (CR 609.4b). Whether it is the only
-- way that mana pays, and whether it speaks only about a mana cost, are left
-- as they are.
spendManaAsThoughChildren :: (Applicative f) => ManaChildren f -> SpendManaAsThough.SpendManaAsThough -> f SpendManaAsThough.SpendManaAsThough
spendManaAsThoughChildren c (SpendManaAsThough.MkSpendManaAsThough which asThough only payments manaCost) =
  SpendManaAsThough.MkSpendManaAsThough
    <$> manaSpent c which
    <*> manaAsThough c asThough
    <*> pure only
    <*> spendScopeChildren c payments
    <*> pure manaCost

-- | A spend-as-though clause's scope's children (CR 609.4b).
spendScopeChildren :: (Applicative f) => ManaChildren f -> SpendScope.SpendScope -> f SpendScope.SpendScope
spendScopeChildren c payments = case payments of
  SpendScope.EveryPayment -> pure payments
  SpendScope.Casting spell -> SpendScope.Casting <$> manaCriterion c spell
  SpendScope.Activating (ActivationScope.MkActivationScope source lentBy) -> fmap SpendScope.Activating (ActivationScope.MkActivationScope <$> manaCriterion c source <*> traverse (manaCriterion c) lentBy)

-- | One visitor per kind of child a damage pattern holds: the damage a
-- prevention or replacement effect matches (CR 614.1a, 615.1a).
data DamagePatternChildren f = MkDamagePatternChildren
  { -- | A Filter a field holds: the source's, the recipient's.
    damageFilter :: Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword),
    -- | The one recipient the damage is dealt to, whole.
    damageRecipient :: Recipient.Recipient -> f Recipient.Recipient,
    -- | The one source the damage is dealt by (CR 400.7).
    damageObject :: ObjectId.ObjectId -> f ObjectId.ObjectId,
    -- | The slot the recipient is bound to.
    damageSlot :: SlotName.SlotName -> f SlotName.SlotName,
    -- | The player recipient's relation (CR 109.5, 608.2h), whole.
    damageWhose :: ControllerRelation.ControllerRelation -> f ControllerRelation.ControllerRelation,
    -- | The threshold the damage's amount is compared with (CR 614.1a).
    damageQuantity :: Quantity.Quantity -> f Quantity.Quantity
  }

-- | A damage pattern's children. Its damage kind is left as it is.
damagePatternChildren :: (Applicative f) => DamagePatternChildren f -> DamagePattern.DamagePattern -> f DamagePattern.DamagePattern
damagePatternChildren c (DamagePattern.MkDamagePattern whichKind whatSource whatRecipient whoRecipient whichRecipient whichSource boundRecipient whatAmount) =
  DamagePattern.MkDamagePattern whichKind
    <$> damageFilter c whatSource
    <*> traverse (damageFilter c) whatRecipient
    <*> traverse (damageWhose c) whoRecipient
    <*> traverse (damageRecipient c) whichRecipient
    <*> traverse (damageObject c) whichSource
    <*> traverse (damageSlot c) boundRecipient
    <*> traverse (\(ComparedTo.MkComparedTo comparison threshold) -> ComparedTo.MkComparedTo comparison <$> damageQuantity c threshold) whatAmount

-- | One visitor per kind of child a copy or entry payload holds: a copy's
-- "enter as a copy" rewrite (CR 707.5, 614.1c), its CR 707.9 exceptions, an
-- entry's riders (CR 614.1c) and a face-down listing (CR 708.2).
data CopyChildren ability effect f = MkCopyChildren
  { -- | A Filter a field holds: the objects a copy may copy, a chosen host
    -- (CR 303.4f).
    copyFilter :: Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword),
    -- | A Quantity a field holds: a counter amount (CR 614.1c), a defined
    -- power or toughness (CR 707.9a).
    copyQuantity :: Quantity.Quantity -> f Quantity.Quantity,
    -- | The kind of counter a row places (CR 122.1).
    copyCounterKind :: CounterKind.CounterKind Keyword.Keyword -> f (CounterKind.CounterKind Keyword.Keyword),
    -- | A keyword a copy gains (CR 707.9a).
    copyKeyword :: Keyword.Keyword -> f Keyword.Keyword,
    -- | A subtype a copy exception names (CR 707.9b).
    copySubtype :: Subtype.Subtype -> f Subtype.Subtype,
    -- | A colour a copy exception names (CR 707.9b).
    copyColor :: Color.Color -> f Color.Color,
    -- | A quoted ability a copy gains (CR 707.9a) or a listing grants.
    copyAbility :: ability -> f ability,
    -- | An effect a copy's "when you do" holds (CR 707.9g).
    copyEffect :: effect -> f effect,
    -- | A copy clause's condition (CR 707.9f).
    copyCondition :: Condition.Condition -> f Condition.Condition,
    -- | How long a copy lasts.
    copyDuration :: Duration.Duration -> f Duration.Duration,
    -- | A slot an entry reads: what it attacks or blocks, its host.
    copySlot :: SlotName.SlotName -> f SlotName.SlotName,
    -- | The player an entry puts it under (CR 110.2a).
    copyPlayer :: PlayerRef.PlayerRef -> f PlayerRef.PlayerRef,
    -- | A characteristic an entry sets (CR 611.2e), whole.
    copyModification :: Modification.Modification ability -> f (Modification.Modification ability),
    -- | A face-down listing's type line (CR 708.2), whole.
    copyTypeLine :: TypeLine.TypeLine -> f TypeLine.TypeLine,
    -- | A face-down listing's power.
    copyPower :: Power.Power -> f Power.Power,
    -- | A face-down listing's toughness.
    copyToughness :: Toughness.Toughness -> f Toughness.Toughness,
    -- | A keyword a face-down listing grants.
    copyListedKeyword :: Keyword.Keyword -> f Keyword.Keyword
  }

copyLeaves :: (Applicative f) => CopyChildren ability effect f
copyLeaves =
  MkCopyChildren
    { copyFilter = pure,
      copyQuantity = pure,
      copyCounterKind = pure,
      copyKeyword = pure,
      copySubtype = pure,
      copyColor = pure,
      copyAbility = pure,
      copyEffect = pure,
      copyCondition = pure,
      copyDuration = pure,
      copySlot = pure,
      copyPlayer = pure,
      copyModification = pure,
      copyTypeLine = pure,
      copyPower = pure,
      copyToughness = pure,
      copyListedKeyword = pure
    }

-- | A copy rewrite's children (CR 707.5), the slot its domain reads among
-- them. Whether it enters tapped, the zone, pile or reference cards it copies among, who
-- receives it and whether it is optional are left as they are.
asCopyChildren :: (Applicative f) => CopyChildren ability effect f -> AsCopy.AsCopy ability effect -> f (AsCopy.AsCopy ability effect)
asCopyChildren c (AsCopy.MkAsCopy eligible count amount clauses tapped whenYouDo among duration recipient optional) =
  let copyDomainChildren domain = case domain of
        CopyDomain.InZone _ -> pure domain
        CopyDomain.InPile _ -> pure domain
        CopyDomain.FlipHalf -> pure domain
        CopyDomain.Named _ -> pure domain
        CopyDomain.AtRandom _ -> pure domain
        CopyDomain.InSlot name -> CopyDomain.InSlot <$> copySlot c name
   in AsCopy.MkAsCopy
        <$> copyFilter c eligible
        <*> copyQuantity c count
        <*> traverse (copyQuantity c) amount
        <*> traverse (copyClauseChildren c) clauses
        <*> pure tapped
        <*> traverse (copyEffect c) whenYouDo
        <*> copyDomainChildren among
        <*> traverse (copyDuration c) duration
        <*> pure recipient
        <*> pure optional

-- | One clause of a copy's exceptions: its condition (CR 707.9f), its
-- exceptions and its counters (CR 707.9e).
copyClauseChildren :: (Applicative f) => CopyChildren ability effect f -> CopyClause.CopyClause ability -> f (CopyClause.CopyClause ability)
copyClauseChildren c (CopyClause.MkCopyClause condition exceptions counters copied) =
  CopyClause.MkCopyClause
    <$> traverse (copyCondition c) condition
    <*> traverse (copyExceptionChildren pure c) exceptions
    <*> traverse (withCountersChildren c) counters
    <*> pure copied

-- | A CR 707.9 exception's children, the numbers it states among them. Card
-- types, supertypes and a name are left as they are.
copyExceptionChildren :: (Applicative f) => (count -> f settled) -> CopyChildren ability effect f -> CopyException.CopyException count ability -> f (CopyException.CopyException settled ability)
copyExceptionChildren onCount c exception = case exception of
  CopyException.SetPowerToughness (CopyPowerToughness.Numbers (SetPowerToughness.MkSetPowerToughness power toughness)) ->
    CopyException.SetPowerToughness . CopyPowerToughness.Numbers <$> (SetPowerToughness.MkSetPowerToughness <$> onCount power <*> onCount toughness)
  CopyException.SetPowerToughness CopyPowerToughness.Own -> pure (CopyException.SetPowerToughness CopyPowerToughness.Own)
  CopyException.SetPowerToughness (CopyPowerToughness.Defined defined) -> CopyException.SetPowerToughness . CopyPowerToughness.Defined <$> characteristicPTChildren (copyQuantity c) defined
  CopyException.GainKeywords keywords -> CopyException.GainKeywords <$> traverseSet (copyKeyword c) keywords
  CopyException.LoseKeywords keywords -> CopyException.LoseKeywords <$> traverseSet (copyKeyword c) keywords
  CopyException.GainKeywordAtManaCost costKeyword -> CopyException.GainKeywordAtManaCost <$> costKeywordChildren (copyFilter c) costKeyword
  CopyException.GainThisAbility -> pure CopyException.GainThisAbility
  CopyException.LoseThisAbility -> pure CopyException.LoseThisAbility
  CopyException.CardTypes mode types -> pure (CopyException.CardTypes mode types)
  CopyException.AddSubtypes subtypes -> CopyException.AddSubtypes <$> traverseSet (copySubtype c) subtypes
  CopyException.AddSupertypes supertypes -> pure (CopyException.AddSupertypes supertypes)
  CopyException.SetSubtypes subtypes -> CopyException.SetSubtypes <$> traverseSet (copySubtype c) subtypes
  CopyException.RemoveSupertypes supertypes -> pure (CopyException.RemoveSupertypes supertypes)
  CopyException.SetName name -> pure (CopyException.SetName name)
  CopyException.SetInitial letter -> pure (CopyException.SetInitial letter)
  CopyException.SetLoyalty loyalty -> pure (CopyException.SetLoyalty loyalty)
  CopyException.SetColors mode colors -> CopyException.SetColors mode <$> traverseSet (copyColor c) colors
  CopyException.ChooseColors mode -> pure (CopyException.ChooseColors mode)
  CopyException.NoManaCost -> pure CopyException.NoManaCost
  CopyException.GainAbility ability -> CopyException.GainAbility <$> copyAbility c ability
  CopyException.DontCopy retained -> pure (CopyException.DontCopy retained)

-- | A counter row's children (CR 614.1c): each kind and its amount.
withCountersChildren :: (Applicative f) => CopyChildren ability effect f -> WithCounters.WithCounters -> f WithCounters.WithCounters
withCountersChildren c (WithCounters.MkWithCounters counters) = WithCounters.MkWithCounters <$> traverseCounters c counters

-- | Each kind of counter in a row and its amount. Two kinds a walk maps onto
-- one merge into one amount, their sum, rather than keeping an arbitrary
-- survivor: counters with the same name are interchangeable (CR 122.1). The sum
-- stays unevaluated, so a Count in it is still read against the board the entry
-- happens on.
traverseCounters :: (Applicative f) => CopyChildren ability effect f -> Map.Map (CounterKind.CounterKind Keyword.Keyword) Quantity.Quantity -> f (Map.Map (CounterKind.CounterKind Keyword.Keyword) Quantity.Quantity)
traverseCounters c =
  fmap (Map.fromListWith (\greater lesser -> Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus lesser greater))))
    . traverse (\(kind, amount) -> (,) <$> copyCounterKind c kind <*> copyQuantity c amount)
    . Map.toList

-- | An entry's riders (CR 614.1c). Whether it enters tapped, transformed or
-- flipped, exiled face down, noted or admitting an instant or sorcery, and its
-- stickers, are left as they are.
entryRidersChildren :: (Applicative f) => CopyChildren ability effect f -> EntryRiders.EntryRiders Quantity.Quantity ability -> f (EntryRiders.EntryRiders Quantity.Quantity ability)
entryRidersChildren c (EntryRiders.MkEntryRiders tapped attacking blocking transformed counters under exiledFaceDown attachedTo faceDown flipped noted characteristics admitsInstantOrSorcery countersOf tappedIf stickers) =
  let -- Kind and gate (CR 614.12) alike; traverseCounters' merge on collision.
      traverseEntryCounters =
        fmap (Map.fromListWith (\greater lesser -> Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus lesser greater))))
          . traverse (\(EntryCounter.MkEntryCounter kind gate, amount) -> (,) <$> (EntryCounter.MkEntryCounter <$> copyCounterKind c kind <*> traverse (copyFilter c) gate) <*> copyQuantity c amount)
          . Map.toList
      attack a = case a of
        EntryAttack.Chosen -> pure a
        EntryAttack.SameAs name -> EntryAttack.SameAs <$> copySlot c name
        EntryAttack.UnderPlayer name -> EntryAttack.UnderPlayer <$> copySlot c name
        EntryAttack.ThatPlayer name -> EntryAttack.ThatPlayer <$> copySlot c name
      block b = case b of
        EntryBlock.Chosen -> pure b
        EntryBlock.Specified name -> EntryBlock.Specified <$> copySlot c name
        EntryBlock.SameAs name -> EntryBlock.SameAs <$> copySlot c name
      host h = case h of
        EntryHost.Specified regardless name -> EntryHost.Specified regardless <$> copySlot c name
        EntryHost.Chosen selection chooser filter_ -> EntryHost.Chosen selection <$> traverse (copyPlayer c) chooser <*> copyFilter c filter_
   in EntryRiders.MkEntryRiders tapped
        <$> traverse attack attacking
        <*> traverse block blocking
        <*> pure transformed
        <*> traverseEntryCounters counters
        <*> entryControllerChildren (copyPlayer c) (copySlot c) under
        <*> pure exiledFaceDown
        <*> traverse host attachedTo
        <*> traverse (faceDownStateChildren c) faceDown
        <*> pure flipped
        <*> pure noted
        <*> traverse (copyModification c) characteristics
        <*> pure admitsInstantOrSorcery
        <*> traverse (copySlot c) countersOf
        <*> traverse (copyFilter c) tappedIf
        <*> pure stickers

searchPortionChildren :: (Applicative f) => EffectChildren card ability f -> SearchPortion.SearchPortion -> f SearchPortion.SearchPortion
searchPortionChildren c portion = case portion of
  SearchPortion.Top count -> SearchPortion.Top <$> onQuantity c count
  SearchPortion.Among named -> SearchPortion.Among <$> onSlot c named

-- | Who puts an entry there and whose control it is under (CR 110.2a): the
-- named players and slot, by the walk's visits. An owner is left as it is.
entryControllerChildren :: (Applicative f) => (PlayerRef.PlayerRef -> f PlayerRef.PlayerRef) -> (SlotName.SlotName -> f SlotName.SlotName) -> EntryController.EntryController -> f EntryController.EntryController
entryControllerChildren onWho onNamed u = case u of
  EntryController.Instructed who -> EntryController.Instructed <$> onWho who
  EntryController.EachOwner -> pure u
  EntryController.Stated who -> EntryController.Stated <$> traverse onWho who
  EntryController.Divided (EntryDivision.MkEntryDivision putter named under) -> fmap EntryController.Divided (EntryDivision.MkEntryDivision <$> onWho putter <*> onNamed named <*> onWho under)

-- | A face-down state's listing (CR 708.2). Why it is face down and the events
-- turning it up are left as they are.
faceDownStateChildren :: (Applicative f) => CopyChildren ability effect f -> FaceDownState.FaceDownState ability -> f (FaceDownState.FaceDownState ability)
faceDownStateChildren c (FaceDownState.MkFaceDownState reason listed turnsUpBefore) =
  FaceDownState.MkFaceDownState reason <$> faceDownChildren c listed <*> pure turnsUpBefore

-- | A face-down listing's children (CR 708.2).
faceDownChildren :: (Applicative f) => CopyChildren ability effect f -> FaceDownCharacteristics.FaceDownCharacteristics ability -> f (FaceDownCharacteristics.FaceDownCharacteristics ability)
faceDownChildren c (FaceDownCharacteristics.MkFaceDownCharacteristics typeLine power toughness keywords abilities) =
  FaceDownCharacteristics.MkFaceDownCharacteristics
    <$> copyTypeLine c typeLine
    <*> traverse (copyPower c) power
    <*> traverse (copyToughness c) toughness
    <*> traverseSet (copyListedKeyword c) keywords
    <*> traverse (copyAbility c) abilities

-- | A characteristic-defining power and toughness's two Quantities (CR 208.2a).
characteristicPTChildren :: (Applicative f) => (Quantity.Quantity -> f Quantity.Quantity) -> CharacteristicPT.CharacteristicPT -> f CharacteristicPT.CharacteristicPT
characteristicPTChildren visit (CharacteristicPT.MkCharacteristicPT power toughness) =
  CharacteristicPT.MkCharacteristicPT <$> visit power <*> visit toughness

-- | One visitor per kind of child a target slot (CR 115.1, 601.2c), a casting
-- permission (CR 601.3) or an activation restriction (CR 602.5) holds.
data PermissionChildren f = MkPermissionChildren
  { -- | A Filter a slot holds: its targets', a spell's "as cast" one.
    permissionFilter :: Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword),
    -- | A Quantity a slot holds: a computed count (CR 601.2c), an amount, a
    -- division (CR 601.2d).
    permissionQuantity :: Quantity.Quantity -> f Quantity.Quantity,
    -- | The player who chooses a slot's targets.
    permissionPlayer :: PlayerRef.PlayerRef -> f PlayerRef.PlayerRef,
    -- | Whose graveyard a slot's pool reaches, whole.
    permissionZones :: ZoneScope.ZoneScope -> f ZoneScope.ZoneScope,
    -- | The slot naming each player a per-player slot is announced for.
    permissionSlot :: SlotName.SlotName -> f SlotName.SlotName,
    -- | A permission's or a restriction's condition, whole.
    permissionCondition :: Condition.Condition -> f Condition.Condition,
    -- | A cost a graveyard cast pays on top (CR 118.8), whole.
    permissionCost :: CostComponent.CostComponent Keyword.Keyword -> f (CostComponent.CostComponent Keyword.Keyword),
    -- | The turns a restriction admits (CR 102.1), whole.
    permissionTurn :: TurnScope.TurnScope -> f TurnScope.TurnScope,
    -- | The mana a restriction lets pay for the activation (CR 602.2b), whole.
    permissionMana :: ManaSpecification.ManaSpecification -> f ManaSpecification.ManaSpecification,
    -- | The mana a restriction lets pay for the activation's X (CR 601.2h), whole.
    permissionConfinement :: XConfinement.XConfinement -> f XConfinement.XConfinement,
    -- | The events the engine looks back over to judge a restriction.
    permissionLooksBack :: HistoryRead.HistoryRead -> f ()
  }

permissionLeaves :: (Applicative f) => PermissionChildren f
permissionLeaves =
  MkPermissionChildren
    { permissionFilter = pure,
      permissionQuantity = pure,
      permissionPlayer = pure,
      permissionZones = pure,
      permissionSlot = pure,
      permissionCondition = pure,
      permissionCost = pure,
      permissionTurn = pure,
      permissionMana = pure,
      permissionConfinement = pure,
      permissionLooksBack = const (pure ())
    }

-- | A target slot's children (CR 115.1, 601.2c). A printed count, the players
-- a per-player slot is announced for, its division's bound, its "together"
-- rider, its selection and its CR 608.2b rider are left as they are; its
-- total's weight and ceiling are quantities.
targetSlotChildren :: (Applicative f) => PermissionChildren f -> TargetSlot.TargetSlot -> f TargetSlot.TargetSlot
targetSlotChildren c (TargetSlot.MkTargetSlot pool filter_ count amount chooser perPlayer divided dividedBound together total asCast selection illegal) =
  let poolChildren p = case p of
        Pool.Creatures -> pure p
        Pool.Players -> pure p
        Pool.AnyTarget -> pure p
        Pool.Permanents -> pure p
        Pool.Spells -> pure p
        Pool.Abilities -> pure p
        Pool.SpellsAndPermanents -> pure p
        Pool.SpellsAndAbilities -> pure p
        Pool.PlayersAndPlaneswalkers -> pure p
        Pool.PermanentsAnd _ -> pure p
        Pool.CardsInGraveyard zones -> Pool.CardsInGraveyard <$> permissionZones c zones
        Pool.CardsInExile -> pure p
        Pool.CardsInAnte -> pure p
        Pool.CardsInHand -> pure p
        Pool.CardsInGraveyardAnd partner zones -> Pool.CardsInGraveyardAnd partner <$> permissionZones c zones
      slotCountChildren n = case n of
        SlotCount.Printed _ -> pure n
        SlotCount.AnnouncedX -> pure n
        SlotCount.UpToAnnouncedX -> pure n
        SlotCount.Computed bound -> SlotCount.Computed <$> howManyChildren (permissionQuantity c) bound
      perPlayerChildren (PlayerSlot.MkPlayerSlot players thatPlayer) =
        PlayerSlot.MkPlayerSlot players <$> permissionSlot c thatPlayer
   in TargetSlot.MkTargetSlot
        <$> poolChildren pool
        <*> traverse (permissionFilter c) filter_
        <*> slotCountChildren count
        <*> traverse (permissionQuantity c) amount
        <*> traverse (\(SlotChooser.MkSlotChooser who bound) -> SlotChooser.MkSlotChooser <$> permissionPlayer c who <*> traverse (permissionSlot c) bound) chooser
        <*> traverse perPlayerChildren perPlayer
        <*> traverse (permissionQuantity c) divided
        <*> pure dividedBound
        <*> pure together
        <*> traverse (\(TotalCap.MkTotalCap weight most) -> TotalCap.MkTotalCap <$> permissionQuantity c weight <*> permissionQuantity c most) total
        <*> traverse (permissionFilter c) asCast
        <*> pure selection
        <*> pure illegal

-- | A casting permission's children (CR 601.3). A keyword family, an
-- alternative cost and a flash cast's additional mana cost are left as they are.
castingPermissionChildren :: (Applicative f) => PermissionChildren f -> CastingPermission.CastingPermission -> f CastingPermission.CastingPermission
castingPermissionChildren c permission = case permission of
  CastingPermission.CastFromLibraryWhileSearching -> pure permission
  CastingPermission.CastFrom (ZonePermission.MkZonePermission zone condition family additional entersWith alternative exiled) -> fmap CastingPermission.CastFrom $ ZonePermission.MkZonePermission zone <$> traverse (permissionCondition c) condition <*> pure family <*> traverse (permissionCost c) additional <*> traverse (\(WithCounters.MkWithCounters counters) -> WithCounters.MkWithCounters <$> traverse (permissionQuantity c) counters) entersWith <*> pure alternative <*> pure exiled
  CastingPermission.PlayFromGraveyard -> pure permission
  CastingPermission.CastAsThoughItHadFlash (FlashPermission.MkFlashPermission condition additional components arms alternative) -> fmap CastingPermission.CastAsThoughItHadFlash $ FlashPermission.MkFlashPermission <$> traverse (permissionCondition c) condition <*> pure additional <*> traverse (permissionCost c) components <*> pure arms <*> pure alternative

-- | An activation restriction's children (CR 602.5). A phase window, a combat
-- step and a count of activations are left as they are; "before this step"
-- reads when steps began (CR 506.8a).
activationRestrictionChildren :: (Applicative f) => PermissionChildren f -> ActivationRestriction.ActivationRestriction -> f ActivationRestriction.ActivationRestriction
activationRestrictionChildren c restriction = case restriction of
  ActivationRestriction.SorcerySpeed -> pure restriction
  ActivationRestriction.DuringPhase (DuringPhase.MkDuringPhase window scope_) -> fmap ActivationRestriction.DuringPhase (DuringPhase.MkDuringPhase window <$> permissionTurn c scope_)
  ActivationRestriction.DuringTurn scope_ -> ActivationRestriction.DuringTurn <$> permissionTurn c scope_
  ActivationRestriction.AttackedThisStep -> pure restriction
  ActivationRestriction.AfterBlockersDeclared -> pure restriction
  ActivationRestriction.DuringCombatBefore _ -> pure restriction
  ActivationRestriction.BeforeStep _ -> restriction <$ permissionLooksBack c HistoryRead.StepBegins
  ActivationRestriction.OnlyIf condition -> ActivationRestriction.OnlyIf <$> permissionCondition c condition
  ActivationRestriction.TimesEver _ -> pure restriction
  ActivationRestriction.TimesEachTurn _ -> pure restriction
  ActivationRestriction.DuringThrow -> pure restriction
  ActivationRestriction.InstantSpeed -> pure restriction
  ActivationRestriction.SpendOnly specified -> ActivationRestriction.SpendOnly <$> permissionMana c specified
  ActivationRestriction.SpendOnlyOnX confinement -> ActivationRestriction.SpendOnlyOnX <$> permissionConfinement c confinement

-- | One visitor per kind of child a pay gate (CR 118.12), a counter move's
-- kinds (CR 122.5), a counter removal's count or a library placement (CR
-- 401.7) holds.
data CountChildren f = MkCountChildren
  { -- | A Quantity: a count of counters, a depth in a library, a gate's "for
    -- each" scale or announced X.
    countQuantity :: Quantity.Quantity -> f Quantity.Quantity,
    -- | A player: the one a gate offers its cost to, the one who orders an
    -- arrival in a library.
    countPlayer :: PlayerRef.PlayerRef -> f PlayerRef.PlayerRef,
    -- | The kind of counter a move names (CR 122.1).
    countKind :: CounterKind.CounterKind Keyword.Keyword -> f (CounterKind.CounterKind Keyword.Keyword),
    -- | One of the costs a gate offers.
    countCost :: Cost.Cost Keyword.Keyword -> f (Cost.Cost Keyword.Keyword),
    -- | The described cost a gate offers (CR 118.6), whole.
    countBasis :: CostBasis.CostBasis -> f CostBasis.CostBasis
  }

countLeaves :: (Applicative f) => CountChildren f
countLeaves =
  MkCountChildren
    { countQuantity = pure,
      countPlayer = pure,
      countKind = pure,
      countCost = pure,
      countBasis = pure
    }

-- | A pay gate's children (CR 118.12). Its grouping, branch, obligation, the
-- clause it is offered at and the act it marks are left as they are.
payGateChildren :: (Applicative f) => CountChildren f -> PayGate.PayGate -> f PayGate.PayGate
payGateChildren c (PayGate.MkPayGate payer grouping (CostChoice.MkCostChoice costs) basis branch obligation perEach x offeredAt marks) =
  PayGate.MkPayGate
    <$> countPlayer c payer
    <*> pure grouping
    <*> fmap CostChoice.MkCostChoice (traverse (countCost c) costs)
    <*> traverse (countBasis c) basis
    <*> pure branch
    <*> pure obligation
    <*> traverse (countQuantity c) perEach
    <*> traverse (gateXChildren c) x
    <*> pure offeredAt
    <*> pure marks

-- | Every instruction a CR 608.2f loop can run: its body, then each of its
-- gate's other outcomes (Parun.Types.ForEach.outcomes).
loopBodies :: ForEach.ForEach effect -> Seq.Seq effect
loopBodies loop = ForEach.body loop <> Foldable.fold (ForEach.outcomes loop)

gateXQuantities :: GateX.GateX -> [Quantity.Quantity]
gateXQuantities gx = case gx of
  GateX.Defined quantity -> [quantity]
  GateX.Chosen _ upTo -> Maybe.maybeToList upTo

-- | A gate's X's quantities; a chosen X's slot is a bind and is left as it is.
gateXChildren :: (Applicative f) => CountChildren f -> GateX.GateX -> f GateX.GateX
gateXChildren c gx = case gx of
  GateX.Defined quantity -> GateX.Defined <$> countQuantity c quantity
  GateX.Chosen named upTo -> GateX.Chosen named <$> traverse (countQuantity c) upTo

-- | The children of the counters a move carries (CR 122.5).
movedKindsChildren :: (Applicative f) => CountChildren f -> MovedKinds.MovedKinds -> f MovedKinds.MovedKinds
movedKindsChildren c kinds = case kinds of
  MovedKinds.Every -> pure kinds
  MovedKinds.Named kind quantity -> MovedKinds.Named <$> countKind c kind <*> countQuantity c quantity
  MovedKinds.EveryOfKind kind -> MovedKinds.EveryOfKind <$> countKind c kind
  MovedKinds.Chosen quantity -> MovedKinds.Chosen <$> countQuantity c quantity
  MovedKinds.AnyNumber -> pure kinds
  MovedKinds.AtLeastOne -> pure kinds
  MovedKinds.AnyNumberOfKind kind -> MovedKinds.AnyNumberOfKind <$> countKind c kind
  MovedKinds.EachAbsentKind -> pure kinds
  MovedKinds.UpToOneChosen -> pure kinds

removalCountChildren :: (Applicative f) => CountChildren f -> RemovalCount.RemovalCount -> f RemovalCount.RemovalCount
removalCountChildren c count = case count of
  RemovalCount.Exactly quantity -> RemovalCount.Exactly <$> countQuantity c quantity
  RemovalCount.UpTo quantity -> RemovalCount.UpTo <$> countQuantity c quantity
  RemovalCount.AnyNumber -> pure count
  RemovalCount.All -> pure count

-- | A library placement's children (CR 401.7). A stated end is left as it is.
libraryPlacementChildren :: (Applicative f) => CountChildren f -> LibraryPlacement.LibraryPlacement -> f LibraryPlacement.LibraryPlacement
libraryPlacementChildren c placement = case placement of
  LibraryPlacement.Stated _ -> pure placement
  LibraryPlacement.EndChosenBy chooser -> LibraryPlacement.EndChosenBy <$> traverse (countPlayer c) chooser
  LibraryPlacement.RandomOrder _ -> pure placement
  LibraryPlacement.ArrangedBy (ArrangedArrival.MkArrangedArrival position chooser) -> LibraryPlacement.ArrangedBy . ArrangedArrival.MkArrangedArrival position <$> countPlayer c chooser
  LibraryPlacement.Beneath quantity -> LibraryPlacement.Beneath <$> countQuantity c quantity
  LibraryPlacement.BeneathOrBottom quantity -> LibraryPlacement.BeneathOrBottom <$> countQuantity c quantity

aimedAtChildren :: (Applicative f) => EffectChildren card ability f -> AimedAt.AimedAt -> f AimedAt.AimedAt
aimedAtChildren c (AimedAt.MkAimedAt defenders kinds permanents) =
  AimedAt.MkAimedAt <$> onAimedPlayers c defenders <*> pure kinds <*> traverse (onFilter c) permanents

-- CR 608.2d: a choice bound for the NEXT instruction to act on, which is how
-- parun writes the choosing half of one printed instruction.
choiceAhead :: Effect.Effect card ability -> Bool
choiceAhead effect = case effect of
  Effect.ChoosePermanents {} -> True
  Effect.Divide {} -> True
  _ -> False

-- CR 608.2g: an instruction that offers a cast or a play, which is carried out
-- by the spell cast or the land played and nothing else.
offersPlay :: Effect.Effect card ability -> Bool
offersPlay effect = case effect of
  Effect.OfferCast {} -> True
  Effect.OfferNamedCopy named -> OfferNamedCopy.choice named == CopyChoice.CastOne
  Effect.OfferNotedCopy {} -> True
  _ -> False

-- CR 701.24c: an instruction that shuffles objects into a library, which is
-- shuffled whether or not any of them was there to move.
shufflesIn :: Effect.Effect card ability -> Bool
shufflesIn effect = case effect of
  Effect.ShuffleIntoLibrary {} -> True
  _ -> False

-- CR 608.2d: an instruction that makes a choice and takes no action: a choice
-- bound for a later instruction (`choiceAhead`), or a loop of them. Tariff's
-- inner loop is the second, its offer and its pick of what goes unpaid.
choosesOnly :: Effect.Effect card ability -> Bool
choosesOnly effect = case effect of
  Effect.ForEach loop -> Foldable.all choosesOnly (loopBodies loop)
  _ -> choiceAhead effect
