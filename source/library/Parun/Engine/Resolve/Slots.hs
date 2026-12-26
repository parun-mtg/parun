{-# LANGUAGE Safe #-}

-- The static reading of an effect: which slots it defines and reads, which
-- object and player references it carries, whether its slots are exhaustive
-- and whether it reads X or the mana spent on it. Pure over the effect's
-- shape; Parun.CardSpec's lints and Parun.Engine.Resolve.Effect both ask it.
-- Split out of Parun.Engine.Resolve for size; nothing here resolves anything.
module Parun.Engine.Resolve.Slots where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Functor
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.BoundSlots as BoundSlots
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Engine.Modal as Modal.Engine
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.QuantitySlot as QuantitySlot
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.Target as Target
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActOnPermanents as ActOnPermanents
import qualified Parun.Types.ActivateManaAbilities as ActivateManaAbilities
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.Again as Again
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.Amass as Amass.Type
import qualified Parun.Types.AnotherCounter as AnotherCounter
import qualified Parun.Types.Ante as Ante
import qualified Parun.Types.AnyNumberDiscard as AnyNumberDiscard
import qualified Parun.Types.AnyNumberMatching as AnyNumberMatching
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Arrange as Arrange
import qualified Parun.Types.ArrangedArrival as ArrangedArrival
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.AttachAll as AttachAll
import qualified Parun.Types.AttachBound as AttachBound
import qualified Parun.Types.AttachR as AttachR
import qualified Parun.Types.AttachRewrite as AttachRewrite
import qualified Parun.Types.AttachTarget as AttachTarget
import qualified Parun.Types.AttachedToBound as AttachedToBound
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackingPlayers as AttackingPlayers
import qualified Parun.Types.BecomeCopy as BecomeCopy
import qualified Parun.Types.Bid as Bid
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.BindLeaders as BindLeaders
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BindPlayers as BindPlayers
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Blight as Blight.Type
import qualified Parun.Types.Bolster as Bolster
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardAbilities as CardAbilities
import qualified Parun.Types.CardGuess as CardGuess
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.ChangeTargets as ChangeTargets
import qualified Parun.Types.ChangeText as ChangeText
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.ChoiceOfCounters as ChoiceOfCounters
import qualified Parun.Types.ChooseCardName as ChooseCardName
import qualified Parun.Types.ChooseCastSpell as ChooseCastSpell
import qualified Parun.Types.ChooseDamageSource as ChooseDamageSource
import qualified Parun.Types.ChooseGroup as ChooseGroup
import qualified Parun.Types.ChooseNewTargets as ChooseNewTargets
import qualified Parun.Types.ChooseNumber as ChooseNumber
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.ChoosePlayerAtRandom as ChoosePlayerAtRandom
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.Chooser as Chooser
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Clash as Clash
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Cloak as Cloak
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorAmong as ColorAmong
import qualified Parun.Types.ComparedTo as ComparedTo
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.ConjureEntry as ConjureEntry
import qualified Parun.Types.Connive as Connive
import qualified Parun.Types.ControlPlayer as ControlPlayer
import qualified Parun.Types.ControlPlayerNext as ControlPlayerNext
import qualified Parun.Types.ControlSides as ControlSides
import qualified Parun.Types.ControlSlots as ControlSlots
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyClause as CopyClause
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CostBasis as CostBasis
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CouldProduce as CouldProduce
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterDestination as CounterDestination
import qualified Parun.Types.CounterKindsFrom as CounterKindsFrom
import qualified Parun.Types.CounterLossR as CounterLossR
import qualified Parun.Types.CounterPattern as CounterPattern
import qualified Parun.Types.CounterR as CounterR
import qualified Parun.Types.CounterSubject as CounterSubject
import qualified Parun.Types.CounteringR as CounteringR
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.CreateEmblem as CreateEmblem
import qualified Parun.Types.CreatePart as CreatePart
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.DamageSources as DamageSources
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestroyedPermanents as DestroyedPermanents
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.DieRollR as DieRollR
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Discover as Discover
import qualified Parun.Types.Divide as Divide
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.DrawCountR as DrawCountR
import qualified Parun.Types.DrawR as DrawR
import qualified Parun.Types.DrawRewrite as DrawRewrite
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Earthbend as Earthbend
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntersWith as EntersWith
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryBlock as EntryBlock
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryDivision as EntryDivision
import qualified Parun.Types.EntryHost as EntryHost
import qualified Parun.Types.EntryPrice as EntryPrice
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.ExchangeBlocks as ExchangeBlocks
import qualified Parun.Types.ExchangeSides as ExchangeSides
import qualified Parun.Types.ExchangeValues as ExchangeValues
import qualified Parun.Types.ExchangeZones as ExchangeZones
import qualified Parun.Types.ExchangedValue as ExchangedValue
import qualified Parun.Types.ExileFromGraveyard as ExileFromGraveyard
import qualified Parun.Types.ExileHaunting as ExileHaunting
import qualified Parun.Types.ExiledToGraveyard as ExiledToGraveyard
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Fight as Fight
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FlipCoin as FlipCoin
import qualified Parun.Types.FlipCount as FlipCount
import qualified Parun.Types.FlipStop as FlipStop
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.ForbidAttack as ForbidAttack
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.Foreseen as Foreseen
import qualified Parun.Types.FromAnywhere as FromAnywhere
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GameLossR as GameLossR
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantCopyCast as GrantCopyCast
import qualified Parun.Types.GrantLookAtExiled as GrantLookAtExiled
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Grouping as Grouping
import qualified Parun.Types.Guess as Guess
import qualified Parun.Types.GuessSubject as GuessSubject
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.HostOfBound as HostOfBound
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.InherentTriggerSource as InherentTriggerSource
import qualified Parun.Types.InitiativeTarget as InitiativeTarget
import qualified Parun.Types.InstructionR as InstructionR
import qualified Parun.Types.JoinAttack as JoinAttack
import qualified Parun.Types.JoinedAttack as JoinedAttack
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordTally as KeywordTally
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LaterPayment as LaterPayment
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeExchange as LifeExchange
import qualified Parun.Types.LifeGainR as LifeGainR
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossPattern as LifeLossPattern
import qualified Parun.Types.LifeLossR as LifeLossR
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCostOf as ManaCostOf
import qualified Parun.Types.ManaCount as ManaCount
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaR as ManaR
import qualified Parun.Types.ManifestDread as ManifestDread.Type
import qualified Parun.Types.Meld as Meld
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.MillTally as MillTally
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeInstance as ModeInstance
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MonarchTarget as MonarchTarget
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.MoveMana as MoveMana
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.NamedCopySource as NamedCopySource
import qualified Parun.Types.NewX as NewX
import qualified Parun.Types.NextDamageInstance as NextDamageInstance
import qualified Parun.Types.NextStepOf as NextStepOf
import qualified Parun.Types.NextWindowOf as NextWindowOf
import qualified Parun.Types.NoteKind as NoteKind
import qualified Parun.Types.NumberGuess as NumberGuess
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.OfferNamedCopy as OfferNamedCopy
import qualified Parun.Types.OnePer as OnePer
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.OrElseLoop as OrElseLoop
import qualified Parun.Types.OrTapped as OrTapped
import qualified Parun.Types.PayAny as PayAny
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayToEnter as PayToEnter
import qualified Parun.Types.PerformerR as PerformerR
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PhaseOut as PhaseOut
import qualified Parun.Types.PhasePattern as PhasePattern
import qualified Parun.Types.PhaseR as PhaseR
import qualified Parun.Types.PhaseRewrite as PhaseRewrite
import qualified Parun.Types.PickedAct as PickedAct
import qualified Parun.Types.PlaneswalkR as PlaneswalkR
import qualified Parun.Types.PlaneswalkRewrite as PlaneswalkRewrite
import qualified Parun.Types.PlayerCounters as PlayerCounters
import qualified Parun.Types.PlayerCountersPart as PlayerCountersPart
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PreventAllDamage as PreventAllDamage
import qualified Parun.Types.PreventNextDamage as PreventNextDamage
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.PutCounterOfEachKind as PutCounterOfEachKind
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersFrom as PutCountersFrom
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.PutSticker as PutSticker
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.RandomCardInGraveyard as RandomCardInGraveyard
import qualified Parun.Types.Reach as Reach
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RecipientRef as RecipientRef
import qualified Parun.Types.RedirectDamage as RedirectDamage
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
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
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.RevealAnyNumber as RevealAnyNumber
import qualified Parun.Types.RollDie as RollDie
import qualified Parun.Types.RollExtreme as RollExtreme
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Scaling as Scaling
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchPortion as SearchPortion
import qualified Parun.Types.SetClassLevel as SetClassLevel
import qualified Parun.Types.SetHalfLocked as SetHalfLocked
import qualified Parun.Types.SetOwner as SetOwner
import qualified Parun.Types.SetX as SetX
import qualified Parun.Types.ShownDie as ShownDie
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.SkipPhase as SkipPhase
import qualified Parun.Types.SlotArity as SlotArity
import qualified Parun.Types.SlotChooser as SlotChooser
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SourceDealtDamage as SourceDealtDamage
import qualified Parun.Types.SpeedDecrease as SpeedDecrease
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StaticRead as StaticRead
import qualified Parun.Types.Surveil as Surveil
import qualified Parun.Types.TakeExtraTurn as TakeExtraTurn
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.TokenPattern as TokenPattern
import qualified Parun.Types.TokenPlus as TokenPlus
import qualified Parun.Types.TokenR as TokenR
import qualified Parun.Types.TopOfGraveyard as TopOfGraveyard
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TopOfLibraryUntil as TopOfLibraryUntil
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TransformR as TransformR
import qualified Parun.Types.TransformRewrite as TransformRewrite
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnUpR as TurnUpR
import qualified Parun.Types.TurnUpRewrite as TurnUpRewrite
import qualified Parun.Types.UntapR as UntapR
import qualified Parun.Types.UntapRewrite as UntapRewrite
import qualified Parun.Types.UntilPaid as UntilPaid
import qualified Parun.Types.UpToCasts as UpToCasts
import qualified Parun.Types.Vote as Vote
import qualified Parun.Types.VoteChoices as VoteChoices
import qualified Parun.Types.VoteObjects as VoteObjects
import qualified Parun.Types.VotePlayers as VotePlayers
import qualified Parun.Types.WaiveRule as WaiveRule
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR
import qualified Parun.Types.ZoneScope as ZoneScope

-- The read side of the D4 dataflow lint: WHICH slots, and HOW MANY recipients
-- apiece (a slot read through an ObjectRef can hold CR 601.2c's "up to two").
-- These combinators join, taking the conservative arity wherever two reads
-- disagree; written out rather than left to Map's left-biased Monoid.
joinTwo :: Map.Map SlotName.SlotName SlotArity.SlotArity -> Map.Map SlotName.SlotName SlotArity.SlotArity -> Map.Map SlotName.SlotName SlotArity.SlotArity
joinTwo = Map.unionWith min

joinSlots :: [Map.Map SlotName.SlotName SlotArity.SlotArity] -> Map.Map SlotName.SlotName SlotArity.SlotArity
joinSlots = Foldable.foldr joinTwo Map.empty

oneSlot :: SlotName.SlotName -> Map.Map SlotName.SlotName SlotArity.SlotArity
oneSlot slot = Map.singleton slot SlotArity.One

insertOne :: SlotName.SlotName -> Map.Map SlotName.SlotName SlotArity.SlotArity -> Map.Map SlotName.SlotName SlotArity.SlotArity
insertOne slot = joinTwo (oneSlot slot)

-- | The count a Repeat reads before its first run, if it runs a counted
-- number of times.
moreTimes :: Again.Again -> Maybe Quantity.Type.Quantity
moreTimes again = case again of
  Again.AskPlayer _ -> Nothing
  Again.MoreTimes quantity -> Just quantity

-- The slots a Quantity reads, on both halves of Parun.Types.SlotName's one flat
-- namespace. Quantity.objectSlots names an OBJECT and evaluates against it, so a
-- slot naming several leaves Parun.Engine.Filter.soleInSlot with nothing to
-- pick and the whole number unanswered -- SlotArity.One. Every other slot
-- QuantitySlot.slots reports is a Quantity.InSlot, which reads the slot's AMOUNT
-- instead (Parun.Engine.Binding.amountOf) and cannot be damaged by a plural slot
-- at all -- SlotArity.Amount, an entry stating a read without claiming an arity.
--
-- Both halves are reported so that the KEYS stay QuantitySlot.slots' whole answer:
-- an InSlot read is a read, and the D4 dataflow lint counts it; see #2774.
-- Map.union is left-biased, so a slot read both ways is One.
--
-- Two further halves neither of those two functions reports, and a number that
-- names a slot only through one of them is a read nobody else recovers --
-- Resolve.slotsOf inspects a player reference only on an effect's OWN field:
--
--   * QuantitySlot.nestedRefs' -- a PlayerRef buried in the number ("cards equal
--     to the number of cards target opponent discarded this turn", Dream
--     Salvage), and CR 400.7j's Scope.OverBound, which names a slot outright
--     (Psychic Miasma's "if a land card is discarded this way"). The arities are
--     playerRefSlots' rather than One across the board, for targetSlotSlots'
--     reason: EachInSlot takes every player a slot names and CR 400.7j's fold
--     every object, so neither is damaged by a plural slot.
--   * Every nested Count's FILTER (QuantitySlot.nestedCounts). A Filter.IsBound
--     under a fold is judged against the resolving object's bindings --
--     Filter.matches' IsBound arm, against the Context's slotObjects -- exactly as
--     one on an effect's own field is, and the pool writes the shape (Caldera
--     Breaker, Into the Wilds, Wild Evocation). Classified by filterSlotsOf, as
--     an effect's own Filter is: that arm reads the whole GROUP a slot names,
--     and the atoms that read one thing are BoundSlots.singularSlots'.
quantitySlots :: Quantity.Type.Quantity -> Map.Map SlotName.SlotName SlotArity.SlotArity
quantitySlots quantity =
  joinSlots
    ( Map.union
        (Map.fromSet (const SlotArity.One) (Quantity.objectSlots quantity))
        (Map.fromSet (const SlotArity.Amount) (QuantitySlot.slots quantity))
        : fmap (filterSlotsOf . Count.Type.filter) (QuantitySlot.nestedCounts quantity)
          <> fmap (either playerRefSlots (\x -> Map.singleton x SlotArity.Many)) (Set.toList (QuantitySlot.nestedRefs quantity))
    )

-- The slots a CR 608.2g repetition's budget or per-quality bound reads, Rod of
-- Absorption's X.
repetitionSlots :: CastRepetition.CastRepetition -> Map.Map SlotName.SlotName SlotArity.SlotArity
repetitionSlots = joinSlots . fmap quantitySlots . repetitionQuantities

-- The Quantities a CR 608.2g repetition carries: Rod of Absorption's weight
-- and budget, or what a per-quality bound counts among.
repetitionQuantities :: CastRepetition.CastRepetition -> [Quantity.Type.Quantity]
repetitionQuantities repetition =
  let membersOf within filter_ = Quantity.Type.Count (Count.Type.MkCount within filter_ Aggregation.Members)
   in case repetition of
        CastRepetition.Once -> []
        CastRepetition.AnyNumber -> []
        CastRepetition.OnePer per -> case per of
          OnePer.ColorAmong among -> [membersOf (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) among]
          OnePer.CardType among -> foldMap (\(KeywordTally.MkKeywordTally within filter_) -> [membersOf within filter_]) among
          OnePer.Owner -> []
        CastRepetition.WithinTotal total -> totalCapQuantities (Just total)
        CastRepetition.UpTo (UpToCasts.MkUpToCasts casts total) -> casts : totalCapQuantities total

-- The Quantities an entry rider carries: CR 122.6's count per counter kind, which
-- a card may write as anything a Quantity spells. A position the three walkers
-- below would otherwise pass over -- every arm that reads a rider matches it as
-- `_` -- so the reads are spelled out here and each walker goes through this.
-- CR 611.2e's effects carry theirs through Projection.quantitiesOf, as
-- ModifyTarget's modification does.
riderQuantities :: EntryRiders.EntryRiders Quantity.Type.Quantity ability -> [Quantity.Type.Quantity]
riderQuantities riders = Map.elems (EntryRiders.counters riders) <> foldMap Projection.quantitiesOf (EntryRiders.characteristics riders)

-- The Quantity a MoveToZone's placement carries, CR 401.7's depth: Unexpectedly
-- Absent's X. The walkers read it beside riderQuantities.
placementQuantities :: LibraryPlacement.LibraryPlacement -> [Quantity.Type.Quantity]
placementQuantities placement = case placement of
  LibraryPlacement.Stated _ -> []
  LibraryPlacement.EndChosenBy _ -> []
  LibraryPlacement.RandomOrder _ -> []
  LibraryPlacement.ArrangedBy _ -> []
  LibraryPlacement.Beneath quantity -> [quantity]
  LibraryPlacement.BeneathOrBottom quantity -> [quantity]

-- The Quantities an Effect.Create's TOKEN CARD carries that the CREATING effect
-- evaluates rather than the token: the printed power and toughness of every
-- face, and nothing else. CR 111.3 makes the value the effect defines part of
-- the token's text, and Parun.Engine.Resolve.Common.bakeTokenCharacteristics is
-- where that happens -- against the RESOLUTION's own object, context and slots,
-- so a box naming a slot is this effect speaking and all three walkers below
-- (slotsOf, ownSlotsAreExhaustive, hasRead) have to report it -- Phyrexian
-- Rebirth's "where X is the number of creatures destroyed this way".
--
-- P/T is the whole of it because it is the whole of what bakeTokenCharacteristics
-- evaluates; every other Quantity on the token's card is literal text, read at
-- the TOKEN's own resolution in its own (empty) bindings. So this function and
-- that one have to widen together: a box baked here but not reported would be a
-- slot read the CR 603.3b dataflow lint cannot see.
tokenBoxQuantities :: Card.Type.Card -> [Quantity.Type.Quantity]
tokenBoxQuantities card =
  foldMap
    (\face -> foldMap (pure . Power.unwrap) (Face.power face) <> foldMap (pure . Toughness.unwrap) (Face.toughness face))
    (Card.Type.faces card)

-- Every Quantity an Effect.Create evaluates: each kind's count and its card's
-- box (tokenBoxQuantities), the die's result and the riders'.
createQuantities :: Create.Create Card.Type.Card ability -> [Quantity.Type.Quantity]
createQuantities create =
  foldMap (\part -> CreatePart.quantity part : tokenBoxQuantities (CreatePart.card part)) (Create.parts create)
    <> fmap ShownDie.result (Maybe.maybeToList (Create.die create))
    <> riderQuantities (Create.riders create)

-- The slots an entry rider READS: CR 509.4's specified block
-- (EntryBlock.Specified), CR 303.4i's
-- attachment, CR 508.4's
-- specified attack (EntryAttack.SameAs, EntryAttack.ThatPlayer), CR
-- 702.116a's narrowed one (EntryAttack.UnderPlayer) and CR 110.2a's division
-- (EntryController.Divided); every other rider is a flag or a Quantity
-- (riderQuantities above). Each but the division read singly -- CR 509.4 names one attacking
-- creature, CR 303.4i one host, CR 702.49c one returned creature, CR 702.116a
-- one player. The attachment at arity One even though its printing writes "up to
-- one target" (Preston Garvey, Minuteman): the arity is how MANY the effect may
-- read, and an empty answer is CR 303.4i's undefined object rather than a second
-- reading.
--
-- ALL THREE opcodes reach it, and all three apply it: a Create hands its tokens
-- to Parun.Engine.Combat.putOntoBattlefieldBlocking from the minting loop (Flash
-- Foliage), a CreateCopy its copies (Mirror Match), and a MoveToZone the card it
-- moved, from moveOne (Aetherplasm). What stays inert is the rider on a
-- destination other than the battlefield, which Parun.CardSpec lints.
-- CR 110.2a's instructed player and CR 303.4f's host chooser, the references
-- an entry rider holds.
riderPlayerRefs :: EntryRiders.EntryRiders count ability -> [PlayerRef.PlayerRef]
riderPlayerRefs riders =
  let instructed = entryControllerRefs (EntryRiders.under riders)
      chooser = case EntryRiders.attachedTo riders of
        Just (EntryHost.Chosen _ who _) -> Maybe.maybeToList who
        Just (EntryHost.Specified _) -> []
        Nothing -> []
   in instructed <> chooser

-- CR 110.2a's named players, the references an entry's putter and control
-- hold. An owner is none.
entryControllerRefs :: EntryController.EntryController -> [PlayerRef.PlayerRef]
entryControllerRefs under = case under of
  EntryController.Instructed who -> [who]
  EntryController.EachOwner -> []
  EntryController.Stated who -> Maybe.maybeToList who
  EntryController.Divided (EntryDivision.MkEntryDivision putter _ other) -> [putter, other]

riderSlots :: EntryRiders.EntryRiders count ability -> Map.Map SlotName.SlotName SlotArity.SlotArity
riderSlots riders =
  let attacked = case EntryRiders.attacking riders of
        Just (EntryAttack.SameAs slot) -> oneSlot slot
        -- CR 702.116a's slot, read singly too: the rule names ONE player, whom
        -- the token attacks or whose planeswalker it does.
        Just (EntryAttack.UnderPlayer slot) -> oneSlot slot
        -- CR 508.4's specified player, read singly for the same reason.
        Just (EntryAttack.ThatPlayer slot) -> oneSlot slot
        Just EntryAttack.Chosen -> Map.empty
        Nothing -> Map.empty
      blocked = case EntryRiders.blocking riders of
        Just (EntryBlock.Specified slot) -> oneSlot slot
        Just EntryBlock.Chosen -> Map.empty
        Nothing -> Map.empty
      hosted = case EntryRiders.attachedTo riders of
        Just (EntryHost.Specified slot) -> oneSlot slot
        Just (EntryHost.Chosen _ _ filter_) -> filterSlotsOf filter_
        Nothing -> Map.empty
      -- CR 110.2a's objects handed to another player.
      divided = case EntryRiders.under riders of
        EntryController.Instructed _ -> Map.empty
        EntryController.EachOwner -> Map.empty
        EntryController.Stated _ -> Map.empty
        EntryController.Divided division -> Map.singleton (EntryDivision.slot division) SlotArity.Many
   in joinSlots [attacked, blocked, hosted, divided, foldMap oneSlot (EntryRiders.countersOf riders)]

-- The slots a PlayerRef reads. InSlot, HolderOfBound, OwnersOfExiledBy,
-- ChosenPlayerOfBound, RelativeToBound and Attacking name one at arity One, EachInSlot,
-- EachPlayerExcept and EachOpponentExcept one at arity Many, and HoldersOfBound
-- each of its slots at arity Many; the rest name
-- none, and the arms below carry the reason for each arity that is not
-- self-evident.
playerRefSlots :: PlayerRef.PlayerRef -> Map.Map SlotName.SlotName SlotArity.SlotArity
playerRefSlots ref = case ref of
  -- Every player the slot names is excluded -- CR 104.2c's winning team is
  -- several.
  PlayerRef.EachPlayerExcept slot -> Map.singleton slot SlotArity.Many
  -- CR 702.116a's excluded seat, read the same way.
  PlayerRef.EachOpponentExcept slot -> Map.singleton slot SlotArity.Many
  -- Read at arity one: a slot naming several players is no one perspective.
  PlayerRef.RelativeToBound _ slot -> Map.singleton slot SlotArity.One
  PlayerRef.Relative _ -> Map.empty
  PlayerRef.InSlot slot -> Map.singleton slot SlotArity.One
  -- Read at arity MANY, which is the whole of what parts it from the arm above.
  PlayerRef.EachInSlot slot -> Map.singleton slot SlotArity.Many
  PlayerRef.Specific _ -> Map.empty
  -- Specific's answer: the baked object is named outright.
  PlayerRef.HolderOfObject _ _ -> Map.empty
  -- The granting resolution's slots, read as the grant applies.
  PlayerRef.AtGrant inner -> playerRefSlots inner
  PlayerRef.Candidate -> Map.empty
  -- Read at arity one: a slot naming several objects names no one controller,
  -- owner or host.
  PlayerRef.HolderOfBound _ _ slot -> Map.singleton slot SlotArity.One
  -- Read at arity MANY: the plural of the arm above.
  PlayerRef.HoldersOfBound _ _ slots -> Map.fromList (fmap (\slot -> (slot, SlotArity.Many)) (NonEmpty.toList slots))
  -- Read at arity one for that arm's reason: a slot naming several objects
  -- names no one source a pile is linked to.
  PlayerRef.OwnersOfExiledBy _ slot -> Map.singleton slot SlotArity.One
  -- Read at arity one for that arm's reason.
  PlayerRef.PlayerHostOfBound slot -> Map.singleton slot SlotArity.One
  -- Read at arity one for that arm's reason.
  PlayerRef.AttackedByBound _ slot -> Map.singleton slot SlotArity.One
  -- Read at arity one: CR 508.5a determines it for one attacking creature.
  PlayerRef.DefendingPlayerOfBound slot -> Map.singleton slot SlotArity.One
  -- Read at arity one for that arm's reason: a slot naming several objects names
  -- no one chooser. So is the player OtherChosenPlayers leaves out.
  PlayerRef.ChosenPlayerOfBound slot choice -> joinSlots [Map.singleton slot SlotArity.One, Functor.getConst (QuantitySlot.overPlayerChoiceSlots (\x -> Functor.Const (Map.singleton x SlotArity.One)) choice)]
  -- Read at arity one for that arm's reason: a slot naming several players names
  -- no one player to have been attacked.
  PlayerRef.Attacking (AttackingPlayers.MkAttackingPlayers _ slot) -> Map.singleton slot SlotArity.One
  PlayerRef.Superlative _ -> Map.empty
  PlayerRef.InRole _ -> Map.empty
  PlayerRef.Neighbor _ -> Map.empty
  PlayerRef.LostTheGame -> Map.empty
  -- Each part's reads, joined.
  PlayerRef.Together refs -> joinSlots (fmap playerRefSlots (NonEmpty.toList refs))

-- The slots a Chooser reads: only BoundInSlot, and only ever one player.
chooserSlots :: Chooser.Chooser -> Map.Map SlotName.SlotName SlotArity.SlotArity
chooserSlots chooser = case chooser of
  Chooser.TheController -> Map.empty
  Chooser.EachInScope -> Map.empty
  Chooser.TheControllerInEach -> Map.empty
  Chooser.BoundInSlot slot -> Map.singleton slot SlotArity.One

-- The slots a ZoneScope reads. Only InSlot names one, and at arity Many: the
-- reader takes the whole recipient set, so "each of up to two target players'
-- graveyards" would be seen whole.
zoneScopeSlots :: ZoneScope.ZoneScope -> Map.Map SlotName.SlotName SlotArity.SlotArity
zoneScopeSlots scope = case scope of
  ZoneScope.Scoped _ -> Map.empty
  ZoneScope.InSlot slot -> Map.singleton slot SlotArity.Many
  -- Arity ONE, where the arm above is Many: Hour of Glory's "its controller"
  -- names the controller of the ONE object the slot holds, so a plural slot
  -- aimed here would have no singular answer -- PlayerRef.HolderOfBound's
  -- reading, one type over. A blocker slot names one object too.
  ZoneScope.ControllerOfBound slot blocker -> joinSlots (fmap oneSlot (slot : Foldable.toList blocker))
  -- Already resolved: names no slot.
  ZoneScope.BoundPlayer _ -> Map.empty

-- The slots an ObjectRef reads. InSlot names one directly,
-- EachCardInGraveyard and EachCardInHiddenZone name one through
-- their scope, and every arm holding a Filter through that Filter. Reporting
-- a scope's slot does not make the SWEPT CARDS targets -- CR 115.10a needs the
-- word "target" against them, and a graveyard scope says it against the
-- PLAYER, so what CR 608.2b judges is still the card's own target slot, holding
-- that player, and not this read.
--
-- The PlayerRefs the four per-player arms hold are taken from
-- objectRefPlayerRefs below rather than arm by arm, so no arm of the case names
-- one.
objectRefSlots :: ObjectRef.ObjectRef -> Map.Map SlotName.SlotName SlotArity.SlotArity
objectRefSlots ref = joinTwo (joinSlots (fmap playerRefSlots (objectRefPlayerRefs ref))) $ case ref of
  ObjectRef.InSlot slot -> Map.singleton slot SlotArity.Many
  -- InSlot's read of the slot, never a target (CR 115.10a).
  ObjectRef.FromAnywhere (FromAnywhere.MkFromAnywhere slot among _) -> Map.fromList (fmap (\named -> (named, SlotArity.Many)) (slot : Foldable.toList among))
  -- Rain of Daggers' "all creatures target opponent controls": the sweep's
  -- HeldByBound is the only read of its target slot.
  ObjectRef.EachMatching filter_ -> filterSlotsOf filter_
  -- The per-player sweeps that name a slot are this one and
  -- EachCardInHiddenZone below:
  -- CR 400.1's per-player zones leave "whose" to be said, and Angel of Finality
  -- says it by pointing at the player another slot of the same announcement
  -- targets. Reported, not dropped, because the D4 dataflow lint reads this: a
  -- card whose ONLY use of that slot is the scope would otherwise declare a
  -- target nothing reads.
  --
  -- Joined with the Filter's own reads, EachMatching's answer over a per-player
  -- zone: Rat King, Verminister's sweep names its target slot only there.
  -- Proved by Parun.AbilitySlotLintSpec's "every slot an activated ability reads
  -- is bound for its activation, and every slot it declares is read". The Filter
  -- reads of the hand, library, owned, exiled, encoded, stack, library-walk,
  -- chosen-card and random arms below are REGRESSION FENCES: no card in
  -- data/cards/ reads a slot only through one, so dropping any leaves the suite
  -- green.
  ObjectRef.EachCardInGraveyard (EachCardInGraveyard.MkEachCardInGraveyard scope filter_) -> joinTwo (zoneScopeSlots scope) (filterSlotsOf filter_)
  ObjectRef.EachCardInYourHand -> Map.empty
  -- The arm above's scope over the hidden per-player zones, reported for its
  -- reason: Amnesia's ONLY use of its target slot is this scope, so dropping the
  -- read would have the D4 dataflow lint call that target unread. The optional
  -- Filter's reads are joined as the arm above joins its own.
  ObjectRef.EachCardInHiddenZone (EachCardInHiddenZone.MkEachCardInHiddenZone _ scope filter_) -> joinTwo (zoneScopeSlots scope) (maybeFilterSlots filter_)
  ObjectRef.EachCard filter_ -> filterSlotsOf filter_
  ObjectRef.EachCardInExiledPile pile -> maybeFilterSlots (EachCardInExiledPile.filter pile)
  ObjectRef.EachCardEncodedOnSource filter_ -> maybeFilterSlots filter_
  ObjectRef.EachSpell filter_ -> filterSlotsOf filter_
  ObjectRef.EachAbility filter_ -> filterSlotsOf filter_
  ObjectRef.EachOnStack filter_ -> filterSlotsOf filter_
  -- The seat is objectRefPlayerRefs' half, joined at the head (Deflecting
  -- Palm's HolderOfBound); the narrowing Filter and Condition are reads like a
  -- sweep's.
  ObjectRef.Players (PlayersWho.MkPlayersWho _ who whose) -> joinSlots (foldMap filterSlotsOf who : fmap quantitySlots (foldMap conditionQuantities whose))
  ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary _ count _ _) -> quantitySlots count
  -- The arm above's count, each match's weight and the card cap: the SEAT is
  -- objectRefPlayerRefs' half. What a MATCH is is a Filter, whose reads are
  -- joined as a sweep's are.
  ObjectRef.TopOfLibraryUntil (TopOfLibraryUntil.MkTopOfLibraryUntil _ filter_ weight count cap _) -> joinSlots (filterSlotsOf filter_ : fmap quantitySlots (weight : count : Maybe.maybeToList cap))
  -- TopOfLibrary's read over the other ordered pile: the count and the Filter,
  -- the SEAT being objectRefPlayerRefs' half.
  ObjectRef.TopOfGraveyard (TopOfGraveyard.MkTopOfGraveyard _ count filter_ _) -> joinSlots [filterSlotsOf filter_, quantitySlots count]
  -- Both halves name a slot: WHO CHOOSES through the Chooser, and WHOSE
  -- graveyards through the scope -- reported for EachCardInGraveyard's reason,
  -- since Grasping Tentacles' scope is a read of the slot its own mill targets.
  --
  -- Joined with the COUNT's own slots, TopOfLibrary's arm above and for its
  -- reason, and with the Filter's, EachCardInGraveyard's.
  ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard chooser scope filter_ count total _) -> joinSlots ([chooserSlots chooser, zoneScopeSlots scope, filterSlotsOf filter_] <> fmap quantitySlots (Foldable.toList (HowMany.quantity count) <> totalCapQuantities total))
  -- CR 402.3: the choosers own the hands, so the PlayerRef is reported by
  -- objectRefPlayerRefs rather than here; the COUNT's slots, the Filter's and
  -- the onePer's are this arm's.
  ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand _ filter_ count onePer) -> joinSlots (filterSlotsOf filter_ : foldMap onePerSlotsOf onePer : fmap quantitySlots (Foldable.toList (HowMany.quantity count)))
  -- The first of the two arms whose CANDIDATES come from a slot -- the plural is
  -- below -- where the two chosen arms above name a slot only through their
  -- chooser. Reported for EachCardInGraveyard's
  -- reason -- the D4 dataflow lint reads this, and a group one clause binds and a
  -- later one reads is exactly the dataflow that lint checks. Many, not One,
  -- which is the arity InSlot reports of the same binding: the ref reads every
  -- member of the group to offer them.
  --
  -- Joined with the COUNT's own slots, TopOfLibrary's arm above and for its
  -- reason; the CHOOSER's are the generic playerRefSlots fold this case is joined
  -- into, which is what makes Intuition's target opponent a read. The Filter
  -- narrowing the candidates is a read like a sweep's.
  ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong slot filter_ count total onePer _ _ _ _ _ _) -> joinSlots (Map.singleton slot SlotArity.Many : filterSlotsOf filter_ : foldMap onePerSlotsOf onePer : fmap quantitySlots (Foldable.toList (HowMany.quantity count) <> totalCapQuantities total))
  -- The arm above's read, for its reasons: the candidates come from a slot, and
  -- the ref reads every member of the group to match them.
  ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong slot filter_) -> joinTwo (Map.singleton slot SlotArity.Many) (filterSlotsOf filter_)
  -- The seats whose hand or library randomness reads are ChosenCardInHand's,
  -- and reported where that arm's are; the COUNT is TopOfLibrary's read, for its
  -- reason, and the Filter's are a sweep's.
  ObjectRef.RandomCard (RandomCard.MkRandomCard _ _ filter_ count) -> joinTwo (filterSlotsOf filter_) (quantitySlots count)
  -- ChosenCardInGraveyard's read with the chooser struck out: the graveyards
  -- come through the scope, and the COUNT is TopOfLibrary's read.
  ObjectRef.RandomCardInGraveyard (RandomCardInGraveyard.MkRandomCardInGraveyard scope filter_ count) -> joinSlots [zoneScopeSlots scope, filterSlotsOf filter_, quantitySlots count]
  -- The pool's own reads.
  ObjectRef.OneAmong _ inner -> objectRefSlots inner
  -- EachMatching's answer: the candidates come off the battlefield, so only the
  -- Filter reads a slot of its own. The CHOOSER's slots are the generic
  -- playerRefSlots fold this case is joined into, ChosenCardFromAmong's route
  -- above, which is what makes a chooser's slot a read. The CEILING is TopOfLibrary's read.
  -- The Filter's read is a REGRESSION FENCE: no card in data/cards/ reads a slot
  -- only through this Filter, so dropping it leaves the suite green.
  ObjectRef.ChosenPermanents choice -> joinSlots (filterSlotsOf (ChosenPermanents.filter choice) : fmap quantitySlots (chosenPermanentsQuantities choice))
  -- The host is read out of the slot, and the Filter over what is attached to
  -- it may name slots of its own.
  ObjectRef.AttachedToBound (AttachedToBound.MkAttachedToBound slot filter_ _) -> joinTwo (Map.singleton slot SlotArity.Many) (filterSlotsOf filter_)
  -- The attacker is read out of the slot.
  ObjectRef.AttackedBy slot -> Map.singleton slot SlotArity.Many
  -- The attached object is read out of the slot, and the Filter over its host
  -- may name slots of its own.
  ObjectRef.HostOfBound (HostOfBound.MkHostOfBound slot filter_ _) -> joinTwo (Map.singleton slot SlotArity.Many) (foldMap filterSlotsOf filter_)
  -- The Filter over the damage source may name slots of its own.
  ObjectRef.LastDamagerController filter_ -> filterSlotsOf filter_
  -- The Filters over the source and over a permanent dealt the damage, the
  -- arm above's reason.
  ObjectRef.DamageSourcesThisTurn (DamageSources.MkDamageSources (SourceDealtDamage.MkSourceDealtDamage _ recipients) by) ->
    joinSlots
      ( filterSlotsOf by : do
          DamageRecipient.Permanent _ qualifier <- Set.toList recipients
          pure (filterSlotsOf qualifier)
      )
  -- Every ref's own reads; the PlayerRefs are objectRefPlayerRefs', which recurses.
  ObjectRef.AllOf refs -> joinSlots (fmap objectRefSlots (NonEmpty.toList refs))
  -- The granting resolution's slots, read as the grant applies.
  ObjectRef.AtGrant inner -> objectRefSlots inner
  ObjectRef.Specific _ -> Map.empty

-- The Quantities an ObjectRef carries: the two library walks' counts.
-- Exhaustive, no wildcard, and every payload destructured positionally rather
-- than as `{}`: slotsAreExhaustive, hasRead and Parun.CardSpec's Count traversal
-- all reach a nested Quantity through this, over effectObjectRefs below rather
-- than arm by arm, so this is the one place a payload gaining a Quantity field
-- has to be revisited -- a `{}` here would keep compiling, which is the shape
-- that let a widened field go unread (#2729).
-- A total's weight and bound, the Quantities a ChosenCardFromAmong reads
-- beside its count.
-- The Quantities a battlefield choice reads: its count and its total.
chosenPermanentsQuantities :: ChosenPermanents.ChosenPermanents -> [Quantity.Type.Quantity]
chosenPermanentsQuantities choice = Foldable.toList (HowMany.quantity (ChosenPermanents.count choice)) <> totalCapQuantities (ChosenPermanents.total choice)

-- The slot a picked act attaches the pick to.
pickedActSlots :: PickedAct.PickedAct -> Map.Map SlotName.SlotName SlotArity.SlotArity
pickedActSlots act = case act of
  PickedAct.Caused _ -> Map.empty
  PickedAct.AttachTo slot -> oneSlot slot
  PickedAct.AttachSource -> Map.empty
  PickedAct.PutCounter _ -> Map.empty
  PickedAct.PutOntoBattlefield -> Map.empty

-- The Quantity a search's printed portion reads: its top count.
searchPortionQuantities :: Maybe SearchPortion.SearchPortion -> [Quantity.Type.Quantity]
searchPortionQuantities portion = case portion of
  Just (SearchPortion.Top count) -> [count]
  Just (SearchPortion.Among _) -> []
  Nothing -> []

totalCapQuantities :: Maybe TotalCap.TotalCap -> [Quantity.Type.Quantity]
totalCapQuantities = foldMap (\(TotalCap.MkTotalCap weight most) -> [weight, most])

objectRefQuantities :: ObjectRef.ObjectRef -> [Quantity.Type.Quantity]
objectRefQuantities ref = case ref of
  ObjectRef.InSlot _ -> []
  ObjectRef.EachMatching _ -> []
  ObjectRef.EachCardInGraveyard (EachCardInGraveyard.MkEachCardInGraveyard _ _) -> []
  ObjectRef.EachCardInYourHand -> []
  ObjectRef.EachCardInHiddenZone (EachCardInHiddenZone.MkEachCardInHiddenZone _ _ _) -> []
  ObjectRef.EachCard _ -> []
  ObjectRef.EachCardInExiledPile _ -> []
  ObjectRef.EachCardEncodedOnSource _ -> []
  ObjectRef.EachSpell _ -> []
  ObjectRef.EachAbility _ -> []
  ObjectRef.EachOnStack _ -> []
  -- The narrowing Condition's, both sides of each comparison.
  ObjectRef.Players (PlayersWho.MkPlayersWho _ _ whose) -> foldMap conditionQuantities whose
  ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary _ count _ _) -> [count]
  -- The arm above's count, measured in MATCHES rather than in cards, what each
  -- match weighs, and the cap in cards.
  ObjectRef.TopOfLibraryUntil (TopOfLibraryUntil.MkTopOfLibraryUntil _ _ weight count cap _) -> weight : count : Maybe.maybeToList cap
  -- The library arm's depth over CR 404.1's ordered pile.
  ObjectRef.TopOfGraveyard (TopOfGraveyard.MkTopOfGraveyard _ count _ _) -> [count]
  -- How many cards each chooser picks out of a graveyard or a hand -- Fall of
  -- the Thran's and Aquatic Subtlety's printed two. A REGRESSION FENCE for the
  -- ChosenCardFromAmong arm below's reason: every count in the pool is a
  -- Literal, which reads no slot.
  ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard _ _ _ count total _) -> Foldable.toList (HowMany.quantity count) <> totalCapQuantities total
  ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand _ _ count _) -> Foldable.toList (HowMany.quantity count)
  -- How many cards are picked out of the group -- Ancestral Memories' printed
  -- two, the library walks' counts above being the only other ObjectRef numbers.
  -- A REGRESSION FENCE rather than proven behaviour: every count in the pool is a
  -- Literal, which reads no slot, so dropping this leaves the suite green. The
  -- total's two Quantities are fenced likewise.
  ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong _ _ count total _ _ _ _ _ _ _) -> Foldable.toList (HowMany.quantity count) <> totalCapQuantities total
  ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong _ _) -> []
  -- How many cards randomness names out of each hand or library -- Fall's
  -- printed two, the Gates' one. A REGRESSION FENCE for the arm above's reason:
  -- every count in the pool is a Literal, which reads no slot.
  ObjectRef.RandomCard (RandomCard.MkRandomCard _ _ _ count) -> [count]
  -- How many cards randomness names out of each graveyard -- Make a Wish's
  -- printed two. The arm above's regression fence, for its reason.
  ObjectRef.RandomCardInGraveyard (RandomCardInGraveyard.MkRandomCardInGraveyard _ _ count) -> [count]
  ObjectRef.OneAmong _ inner -> objectRefQuantities inner
  -- At most how many permanents are chosen -- Teferi, Hero of Dominaria's
  -- printed two.
  ObjectRef.ChosenPermanents choice -> chosenPermanentsQuantities choice
  ObjectRef.AttachedToBound _ -> []
  ObjectRef.AttackedBy _ -> []
  ObjectRef.HostOfBound _ -> []
  ObjectRef.LastDamagerController _ -> []
  ObjectRef.DamageSourcesThisTurn (DamageSources.MkDamageSources _ _) -> []
  ObjectRef.FromAnywhere _ -> []
  ObjectRef.AtGrant inner -> objectRefQuantities inner
  ObjectRef.Specific _ -> []
  ObjectRef.AllOf refs -> Foldable.concatMap objectRefQuantities refs

-- Every PlayerRef nested in one ObjectRef -- effectPlayerRefs' other half, and
-- the seat a per-player walk counts against. objectRefSlots takes its player
-- reads from here, so a reference dropped here stops being reported there.
--
-- No wildcard, objectRefQuantities' discipline above.
objectRefPlayerRefs :: ObjectRef.ObjectRef -> [PlayerRef.PlayerRef]
objectRefPlayerRefs ref = case ref of
  ObjectRef.InSlot _ -> []
  ObjectRef.EachMatching _ -> []
  ObjectRef.EachCardInGraveyard (EachCardInGraveyard.MkEachCardInGraveyard _ _) -> []
  ObjectRef.EachCardInYourHand -> []
  ObjectRef.EachCardInHiddenZone (EachCardInHiddenZone.MkEachCardInHiddenZone _ _ _) -> []
  ObjectRef.EachCard _ -> []
  ObjectRef.EachCardInExiledPile _ -> []
  ObjectRef.EachCardEncodedOnSource _ -> []
  ObjectRef.EachSpell _ -> []
  ObjectRef.EachAbility _ -> []
  ObjectRef.EachOnStack _ -> []
  -- The reference IS a seat, so it is its own whole answer here.
  ObjectRef.Players (PlayersWho.MkPlayersWho player _ _) -> [player]
  ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary player _ _ _) -> [player]
  ObjectRef.TopOfLibraryUntil (TopOfLibraryUntil.MkTopOfLibraryUntil player _ _ _ _ _) -> [player]
  -- Whose graveyard, the two library walks' own read over CR 400.1's other
  -- per-player zone.
  ObjectRef.TopOfGraveyard (TopOfGraveyard.MkTopOfGraveyard player _ _ _) -> [player]
  ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard _ _ _ _ _ _) -> []
  ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand player _ _ _) -> [player]
  -- The seat that picks out of the group -- Animal Magnetism's opponent, and by
  -- default CR 608.2c's resolving controller -- and the one that takes a pile
  -- (CR 700.3).
  --
  -- No card observes this report: the D4 dataflow lint subtracts a slot the
  -- mode's own ChoosePlayer DEFINES from both sides of its equality, and that is
  -- the only kind of slot a printed chooser names. Parun.CardSpec's planted
  -- objectRefPlayerRefPositions pins it, and this arm's sibling below.
  ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong _ _ _ _ _ _ chooser pileChooser _ _ _) -> chooser : Foldable.toList pileChooser
  ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong _ _) -> []
  -- The one seat whose hand or library is reached.
  ObjectRef.RandomCard (RandomCard.MkRandomCard _ player _ _) -> [player]
  -- ChosenCardInGraveyard's answer: the graveyards are named by a ZoneScope,
  -- which is not a PlayerRef, and randomness names no seat at all.
  ObjectRef.RandomCardInGraveyard (RandomCardInGraveyard.MkRandomCardInGraveyard _ _ _) -> []
  ObjectRef.OneAmong _ inner -> objectRefPlayerRefs inner
  -- The seat that picks off the battlefield -- Wormfang Crab's opponent, and
  -- by default CR 608.2c's resolving controller. Pinned as the arm above is.
  ObjectRef.ChosenPermanents choice -> [ChosenPermanents.chooser choice]
  ObjectRef.AttachedToBound _ -> []
  ObjectRef.AttackedBy _ -> []
  ObjectRef.HostOfBound _ -> []
  ObjectRef.LastDamagerController _ -> []
  -- The players a recipient names, the damage's own read.
  ObjectRef.DamageSourcesThisTurn (DamageSources.MkDamageSources (SourceDealtDamage.MkSourceDealtDamage _ recipients) _) -> do
    DamageRecipient.Player player <- Set.toList recipients
    pure player
  ObjectRef.FromAnywhere _ -> []
  ObjectRef.AtGrant inner -> objectRefPlayerRefs inner
  ObjectRef.Specific _ -> []
  ObjectRef.AllOf refs -> Foldable.concatMap objectRefPlayerRefs refs

-- The refs a group to choose among names: a pile's slot, and no ref for the
-- sectors, which are designations.
groupingRefs :: Grouping.Grouping -> [ObjectRef.ObjectRef]
groupingRefs grouping = case grouping of
  Grouping.Sectors -> []
  Grouping.Piles slots -> fmap ObjectRef.InSlot (NonEmpty.toList slots)

-- Every ObjectRef this ONE effect holds, its own only: Parun.Engine.Children's
-- traversal at Const, so a nested effect's refs are its own answer here,
-- reached by whichever caller recurses, and a ref inside a child visited whole
-- (a Duration, a replacement) is that child's.
--
-- The single enumeration of where an ObjectRef sits in an opcode. Its readers
-- -- slotsOf here, and slotsAreExhaustive, hasRead and Parun.CardSpec's Count
-- traversal below -- call this rather than naming the opcodes themselves, so
-- they cannot come to disagree about which opcodes hold a ref. A field
-- WIDENED to an ObjectRef is what nothing forces (#2729); slotsOf's corpus
-- lints and Parun.CardSpec's planted objectRefPositions pay for that.
effectObjectRefs :: Effect.Effect card ability -> [ObjectRef.ObjectRef]
effectObjectRefs effect = case effect of
  -- The batch CR 702.85b's actions choose from.
  Effect.AsYouCascade slot -> [ObjectRef.InSlot slot]
  -- CR 700.3: the piles an earlier instruction bound, and what the choice is for.
  Effect.ChooseGroup choice -> groupingRefs (ChooseGroup.among choice) <> Foldable.toList (ChooseGroup.about choice)
  -- CR 116.2c's effects, which no caller's recursion reaches.
  Effect.LaterPayment x -> foldMap effectObjectRefs (LaterPayment.effects x)
  _ -> Functor.getConst (Children.effectChildren Children.effectLeaves {Children.onObjectRef = \ref -> Functor.Const [ref]} effect)

-- Every PlayerRef this ONE effect holds in a field of its own: not the ones
-- nested in an ObjectRef it carries (objectRefPlayerRefs), not the ones nested
-- in a Quantity (Parun.Engine.Quantity's readers), and not a nested effect's,
-- which are its own answer here.
--
-- The single enumeration of where a PlayerRef sits in an opcode, and
-- effectObjectRefs' twin one type over. Its readers -- slotsOf here, and
-- Parun.CardSpec's plural-slot lint -- call this rather than naming the opcodes
-- themselves, so they cannot come to disagree about which opcodes hold one. The
-- test a reader can apply: no arm of either names a PlayerRef field.
--
-- No wildcard: a new opcode the compiler forces. The arms that hold a reference
-- in a field of their own read it through the payload's ACCESSOR, so a new field
-- beside it cannot be absorbed in argument order. What neither the compiler nor
-- this shape catches is an existing field WIDENED to a PlayerRef; slotsOf's
-- corpus lints pay for that, since a reference dropped here stops being reported
-- there, and so does Parun.CardSpec's planted playerRefPositions.
--
-- A reference nested in a DURATION is the third half, beside the one nested in
-- an ObjectRef: the arms carrying a Duration join durationPlayerRefs in exactly
-- where slotsOf joins durationSlots. The arms that do NOT are the ones with
-- nothing to join -- ownSlotsAreExhaustive already refuses a slot-naming
-- duration on eight of them, and what ArmDelayedTrigger captures (CR
-- 603.7c) is the ability it arms' to say -- save the player its
-- onset names, which the arming itself reads.
-- Exhaustive, not over Parun.Engine.Children: a classification, each arm choosing which nested references (a duration's, a rider's, an onset's) it joins.
effectPlayerRefs :: Effect.Effect card ability -> [PlayerRef.PlayerRef]
effectPlayerRefs effect = case effect of
  Effect.DealDamage {} -> []
  Effect.Fight {} -> []
  Effect.ModifyTarget x -> durationPlayerRefs (ModifyTarget.duration x)
  Effect.ChangeText x -> durationPlayerRefs (ChangeText.duration x)
  Effect.AddMana (ManaAddition.MkManaAddition ref production _ _ _ _ _ _) -> ref : productionPlayerRefs production
  Effect.Firebend (ManaAddition.MkManaAddition ref production _ _ _ _ _ _) -> ref : productionPlayerRefs production
  Effect.ActivateManaAbilities (ActivateManaAbilities.MkActivateManaAbilities ref _) -> [ref]
  Effect.MoveMana (MoveMana.MkMoveMana from to _) -> from : Maybe.maybeToList to
  Effect.Search (Search.MkSearch searcher owner _ _ _ _ _ _ _ _ under _ _ _ _ _ _ _ _ _ _ _) -> searcher : owner : foldMap entryControllerRefs under
  Effect.ExileAllGraveyards -> []
  Effect.RestartGame {} -> []
  Effect.ControlPlayerNext next -> [ControlPlayerNext.decider next]
  Effect.ControlPlayerThisResolution {} -> []
  Effect.Destroy {} -> []
  Effect.Sacrifice {} -> []
  Effect.Attach {} -> []
  Effect.AttachAsThoughCreature {} -> []
  Effect.AttachTarget {} -> []
  Effect.AttachTargetToEach {} -> []
  Effect.AttachBound {} -> []
  Effect.AttachAll {} -> []
  Effect.MoveToZone move ->
    riderPlayerRefs (MoveToZone.riders move) <> case MoveToZone.placement move of
      LibraryPlacement.ArrangedBy arrival -> [ArrangedArrival.chooser arrival]
      LibraryPlacement.EndChosenBy chooser -> Maybe.maybeToList chooser
      _ -> []
  Effect.Draw (Draw.MkDraw ref _ _ _ _ _) -> [ref]
  Effect.Mill (Mill.MkMill ref _ _ _) -> [ref]
  Effect.Reveal (Reveal.MkReveal _ _ revealer) -> Maybe.maybeToList revealer
  Effect.FromOutsideTheGame {} -> []
  Effect.ExileThisSpell -> []
  Effect.LookAt (LookAt.MkLookAt _ _ looker) -> [looker]
  Effect.Guess guess -> [Guess.guesser guess]
  Effect.Scry (PlayerQuantity.MkPlayerQuantity ref _) -> [ref]
  Effect.Surveil (Surveil.MkSurveil ref _ _) -> [ref]
  Effect.Fateseal (PlayerQuantity.MkPlayerQuantity ref _) -> [ref]
  Effect.Clash clash -> Maybe.maybeToList (Clash.with clash)
  Effect.AsYouCascade {} -> []
  Effect.Explore {} -> []
  Effect.Assemble {} -> []
  Effect.Reassemble {} -> []
  Effect.Crank -> []
  Effect.Arrange (Arrange.MkArrange _ chooser _ _ _ shuffler) -> chooser : Maybe.maybeToList shuffler
  Effect.Connive {} -> []
  Effect.Discard subject -> case subject of
    Discard.Counted (CountedDiscard.MkCountedDiscard ref _ _ _) -> [ref]
    Discard.These {} -> []
    Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard ref _ _) -> [ref]
  Effect.LoseLife (LifeLoss.MkLifeLoss ref _ _ _) -> [ref]
  Effect.GainLife (PlayerQuantity.MkPlayerQuantity ref _) -> [ref]
  Effect.ExchangeLifeTotals {} -> []
  Effect.ExchangeValues (ExchangeValues.MkExchangeValues one other duration) -> foldMap exchangedPlayerRefs [one, other] <> durationPlayerRefs duration
  Effect.ExchangeZones x -> [ExchangeZones.player x]
  -- Each side's players are its ref's, objectRefPlayerRefs' half.
  Effect.ExchangeCardZones {} -> []
  Effect.SetLifeTotal (PlayerQuantity.MkPlayerQuantity ref _) -> [ref]
  Effect.LoseGame ref -> [ref]
  Effect.WinGame ref -> [ref]
  Effect.DrawGame -> []
  Effect.ReverseTurnOrder -> []
  Effect.RedistributeLifeTotals -> []
  Effect.IncreaseSpeed (PlayerQuantity.MkPlayerQuantity ref _) -> [ref]
  Effect.DecreaseSpeed (SpeedDecrease.MkSpeedDecrease ref _ _) -> [ref]
  Effect.Create (Create.MkCreate _ _ _ _ creator _ _ _ _ _ _) -> [creator]
  Effect.Conjure x -> [Conjure.conjurer x]
  Effect.CreateCopy x -> [CreateCopy.creator x]
  Effect.BecomeCopy x -> foldMap durationPlayerRefs (BecomeCopy.duration x)
  Effect.CopyStackObject (CopyStackObject.MkCopyStackObject _ _ _ copier _ _ _) -> [copier]
  Effect.SetX {} -> []
  Effect.Replace x -> durationPlayerRefs (Replace.duration x)
  Effect.SkipPhase (SkipPhase.MkSkipPhase ref _ _ duration _) -> ref : durationPlayerRefs duration
  Effect.PreventNextDamage x -> durationPlayerRefs (PreventNextDamage.duration x)
  Effect.LaterPayment x -> durationPlayerRefs (LaterPayment.duration x) <> foldMap effectPlayerRefs (LaterPayment.effects x)
  Effect.PreventAllDamage x -> durationPlayerRefs (PreventAllDamage.duration x)
  Effect.NextDamageInstance x -> durationPlayerRefs (NextDamageInstance.duration x)
  Effect.RedirectDamage x -> durationPlayerRefs (RedirectDamage.duration x)
  Effect.Counter {} -> []
  Effect.PutCounters x -> Maybe.maybeToList (PutCounters.putter x)
  Effect.Divide divide -> [Divide.chooser divide]
  Effect.RemoveCounters {} -> []
  Effect.RemoveCountersAmong {} -> []
  Effect.MoveCounters {} -> []
  Effect.PutCountersFrom x -> Maybe.maybeToList (PutCountersFrom.putter x)
  Effect.PutCounterOfEachKind {} -> []
  Effect.GainPlayerCounters gain -> [PlayerCounters.player gain]
  Effect.RemovePlayerCounters removal -> [RemovePlayerCounters.player removal]
  Effect.PayAny payload -> [PayAny.payer payload]
  Effect.ChooseNumber number -> [ChooseNumber.chooser number]
  Effect.BindAmount {} -> []
  Effect.BindPlayers payload -> [BindPlayers.players payload]
  Effect.BindObjects {} -> []
  Effect.BindLeaders {} -> []
  Effect.Tap tap -> Maybe.maybeToList (Tap.tapper tap)
  Effect.Untap {} -> []
  Effect.Unattach {} -> []
  Effect.Detain {} -> []
  Effect.Goad {} -> []
  Effect.Pair {} -> []
  Effect.DoesNotUntapNext {} -> []
  Effect.ReturnDuringNextUntap {} -> []
  Effect.Transform {} -> []
  Effect.Convert {} -> []
  Effect.Flip {} -> []
  Effect.Meld {} -> []
  -- The phase-in filter's references are slotsOf's, as an EachMatching ref's are.
  Effect.PhaseOut {} -> []
  Effect.TurnFaceDown {} -> []
  Effect.TurnFaceUp {} -> []
  Effect.RemoveFromCombat {} -> []
  Effect.BlockAttacker {} -> []
  Effect.ReselectAttack payload -> case ReselectAttack.attacked payload of
    ReselectedAttack.Among _ -> []
    ReselectedAttack.ThatPlayer player -> [player]
  Effect.JoinAttack payload -> case JoinAttack.attacked payload of
    JoinedAttack.Alongside player -> [player]
    JoinedAttack.ThatPlayer player -> [player]
  Effect.BecomesBlocked {} -> []
  Effect.SwitchBlockers {} -> []
  Effect.ExchangeBlocks {} -> []
  Effect.AddPhases {} -> []
  Effect.AddStep {} -> []
  Effect.EndTurn -> []
  Effect.EndCombatPhase -> []
  Effect.GainControl (GainControl.MkGainControl _ _ _ to) -> [to]
  Effect.ExchangeControl {} -> []
  Effect.ArmDelayedTrigger arm ->
    foldMap durationPlayerRefs (ArmDelayedTrigger.duration arm) <> Maybe.maybeToList (ArmDelayedTrigger.boon arm) <> case ArmDelayedTrigger.onset arm of
      Onset.FromNextTurnOf ref -> Maybe.maybeToList ref
      Onset.Immediately -> []
      Onset.FromThatExtraTurn -> []
      Onset.FromThatCombatPhase _ -> []
  -- CR 400.1's zone reference, which lives inside the permission payloads rather
  -- than in a field of the opcode -- so the walk is
  -- Parun.Engine.PlayerEffect.playerRefsIn's and this arm joins it in, which is
  -- what puts Sen Triplets' "that player's hand" slot into slotsOf's answer.
  -- The players the effect covers too: Reflector Mage's "that creature's owner".
  Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ affected playerEffect) -> Functor.getConst (Children.affectedPlayersChildren (Functor.Const . pure) affected) <> PlayerEffect.playerRefsIn playerEffect
  Effect.RequireBlock {} -> []
  Effect.Prohibit {} -> []
  Effect.RequireAttack (RequireAttack.MkRequireAttack duration _ defender) -> case defender of
    Just (RecipientRef.Players ref) -> ref : durationPlayerRefs duration
    Just (RecipientRef.Permanents _) -> durationPlayerRefs duration
    Nothing -> durationPlayerRefs duration
  -- The players a slot names, where the restriction is aimed at them (Chaos
  -- Dragon's "those players").
  Effect.ForbidAttack (ForbidAttack.MkForbidAttack _ _ aimedAt) -> case fmap AimedAt.defenders aimedAt of
    Just (AimedPlayers.EachInSlot slot) -> [PlayerRef.EachInSlot slot]
    _ -> []
  Effect.ForbidBeingBlocked {} -> []
  Effect.WaiveRule {} -> []
  Effect.CreateEmblem (CreateEmblem.MkCreateEmblem _ player) -> [player]
  Effect.BecomeMonarch {} -> []
  Effect.TakeTheInitiative {} -> []
  Effect.Designate {} -> []
  Effect.SetClassLevel {} -> []
  Effect.Undesignate {} -> []
  Effect.SetHalfLocked {} -> []
  Effect.CounterAndMark {} -> []
  Effect.BecomeProtector {} -> []
  Effect.Mentor {} -> []
  Effect.Exploit -> []
  Effect.GiveGift -> []
  Effect.ItBecomes {} -> []
  Effect.ExileHaunting {} -> []
  Effect.PlaySubgame {} -> []
  -- The seat that picks -- Choose Your Champion's target opponent -- and the
  -- one whose opponents are offered (Shared Fate's drawing player).
  Effect.ChoosePlayer choice -> [ChoosePlayer.chooser choice, ChoosePlayer.perspective choice]
  -- The players left out -- Territorial Hellkite's, by the creature it attacked with.
  Effect.ChoosePlayerAtRandom choice -> Maybe.maybeToList (ChoosePlayerAtRandom.excluding choice)
  Effect.ChooseDamageSource {} -> []
  Effect.ChooseCastSpell {} -> []
  -- The seat that picks -- Archfiend of Depravity's "that player" -- and the
  -- one that picks a pile (CR 700.3).
  Effect.ChoosePermanents choice -> ChosenPermanents.chooser (ChoosePermanents.permanents choice) : Foldable.toList (ChoosePermanents.pileChooser choice)
  -- The seat that picks a group -- Hostile Negotiations' opponent.
  Effect.ChooseGroup choice -> [ChooseGroup.chooser choice]
  Effect.RollDie rollDie -> [RollDie.roller rollDie]
  -- The seats that flip -- Mana Clash's target opponent among them (CR 705.2).
  Effect.FlipCoin flipCoin -> [FlipCoin.flipper flipCoin]
  Effect.ExileHandThenDraw -> []
  Effect.Note (NoteKind.Number _ for) -> Foldable.toList for
  Effect.Note NoteKind.ManaSpent -> []
  Effect.Proliferate _ -> []
  Effect.Rethrow -> []
  Effect.RerollStoredResults _ -> []
  Effect.ChooseCardName (ChooseCardName.MkChooseCardName ref _ _ _ _) -> [ref]
  -- The seat that picks -- Pale Wayfarer's "its controller" -- or the seats
  -- that each do, Expert-Level Safe's "you and target opponent".
  Effect.ChooseQuality choice -> case ChooseQuality.chooser choice of
    QualityChooser.Player ref -> [ref]
    QualityChooser.EachPlayer ref _ -> [ref]
  Effect.Bolster {} -> []
  Effect.Adapt {} -> []
  Effect.Amass (Amass.Type.MkAmass ref _ _ _) -> [ref]
  Effect.Blight (Blight.Type.MkBlight ref _ _) -> [ref]
  -- Rule 701.66a reaches no player the card did not target.
  Effect.Earthbend {} -> []
  -- Rule 701.65a names the owner of each exiled card, whom no slot can hold.
  Effect.Airbend {} -> []
  Effect.Assimilate {} -> []
  Effect.TemptWithTheRing -> []
  Effect.OpenAttraction -> []
  Effect.RollToVisit -> []
  Effect.Planeswalk {} -> []
  Effect.ChaosEnsues {} -> []
  Effect.RollPlanarDie -> []
  Effect.Abandon -> []
  Effect.SetInMotion _ -> []
  Effect.ClaimPrize -> []
  Effect.Forage -> []
  Effect.Populate _ -> []
  Effect.TimeTravel -> []
  Effect.Recruit -> []
  Effect.Discover (Discover.MkDiscover ref _ _) -> [ref]
  Effect.Learn -> []
  -- The printing's own references: who cloaks, and whose library the top
  -- card comes off where it is not their own.
  Effect.Cloak (Cloak.MkCloak who _ _ _ _) -> [who]
  -- CR 701.62a's: whose library the two cards come off.
  Effect.ManifestDread (ManifestDread.Type.MkManifestDread ref _ _) -> [ref]
  Effect.Venture {} -> []
  Effect.PlayerSacrifices (PlayerSacrifices.MkPlayerSacrifices players _ _ _ _ _ _ _) -> [players]
  -- CR 701.38a's specified player, the seat the vote starts with.
  Effect.Vote (Vote.MkVote starter _ _ _) -> [starter]
  -- Who bids beside CR 109.5's "you".
  Effect.Bid bid -> [Bid.bidders bid]
  Effect.TakeExtraTurn takeExtraTurn -> [TakeExtraTurn.player takeExtraTurn]
  Effect.ShuffleIntoLibrary (ShuffleIntoLibrary.MkShuffleIntoLibrary named _ _) -> Maybe.maybeToList named
  Effect.Ante (Ante.MkAnte player _ _) -> [player]
  Effect.PutSticker (PutSticker.MkPutSticker player _ _ _ _ _ _) -> [player]
  Effect.SetOwner (SetOwner.MkSetOwner player _) -> [player]
  Effect.ExchangeOwnership {} -> []
  Effect.Shuffle ref -> [ref]
  Effect.OfferCast (OfferCast.MkOfferCast _ _ caster _ _ _ _ _ _ _) -> [caster]
  Effect.OfferNamedCopy {} -> []
  Effect.OfferNotedCopy {} -> []
  -- CR 601.3's "that player", the seat the permission is written for.
  Effect.GrantPlayFromExile x -> durationPlayerRefs (GrantPlayFromExile.duration x) <> [GrantPlayFromExile.player x]
  Effect.GrantCopyCast x -> durationPlayerRefs (GrantCopyCast.duration x) <> [GrantCopyCast.player x]
  -- CR 406.3's looker.
  Effect.GrantLookAtExiled x -> [GrantLookAtExiled.player x]
  Effect.MakePlotted {} -> []
  Effect.MakeForetold {} -> []
  Effect.MakeWarped {} -> []
  Effect.ForEach loop -> case ForEach.order loop of
    LoopOrder.Apnap -> []
    LoopOrder.StartingWith player _ -> [player]
    LoopOrder.ByController -> []
  Effect.ForEachNumber {} -> []
  Effect.Repeat (Repeat.MkRepeat again _ _ _ otherChooser _ _ _) -> case again of
    Again.AskPlayer chooser -> chooser : Maybe.maybeToList otherChooser
    Again.MoreTimes _ -> Maybe.maybeToList otherChooser
  Effect.RepeatIf {} -> []
  Effect.Heal {} -> []
  -- CR 115.7d's chooser (Psychic Battle's revealer of the greatest mana value).
  Effect.ChooseNewTargets x -> [ChooseNewTargets.chooser x]
  -- CR 115.7's players the targets change to (Ricochet) or may not (Chef's
  -- Kiss).
  Effect.ChangeTargets change -> flip foldMap (ChangeTargets.newTargetRefs change) $ \recipients -> case recipients of
    RecipientRef.Players ref -> [ref]
    RecipientRef.Permanents _ -> []

-- CR 701.10f: whose pool a production doubles (ManaProduction.Pooled).
productionPlayerRefs :: ManaProduction.ManaProduction -> [PlayerRef.PlayerRef]
productionPlayerRefs production = case production of
  ManaProduction.OfType _ -> []
  ManaProduction.OneOf _ -> []
  ManaProduction.AnyColor _ -> []
  ManaProduction.Chosen -> []
  ManaProduction.SnowSymbol -> []
  ManaProduction.Noted _ -> []
  ManaProduction.CouldProduce _ -> []
  ManaProduction.Pooled counted -> [ManaCount.player counted]
  ManaProduction.ProducedByTapped -> []
  ManaProduction.InCommanderIdentity -> []
  ManaProduction.Circled -> []
  ManaProduction.DraftNoted _ -> []
  ManaProduction.ColorAmong _ -> []
  ManaProduction.ManaCostOf _ -> []

-- The slots a production reads: the tapped permanent's types, the objects a
-- "could produce" filter names (Squandered Resources' sacrificed land, CR
-- 106.7), and those a colour-among filter names (Omnath, Locus of All's
-- looked-at card) or a mana-cost filter does (Charmed Pendant's milled card).
productionSlots :: ManaProduction.ManaProduction -> Map.Map SlotName.SlotName SlotArity.SlotArity
productionSlots production = case production of
  ManaProduction.OfType _ -> Map.empty
  ManaProduction.OneOf _ -> Map.empty
  ManaProduction.AnyColor _ -> Map.empty
  ManaProduction.Chosen -> Map.empty
  ManaProduction.SnowSymbol -> Map.empty
  ManaProduction.Noted _ -> Map.empty
  ManaProduction.CouldProduce could -> filterSlotsOf (CouldProduce.among could)
  ManaProduction.Pooled _ -> Map.empty
  ManaProduction.ProducedByTapped -> oneSlot Binding.manaSource
  ManaProduction.InCommanderIdentity -> Map.empty
  ManaProduction.Circled -> Map.empty
  ManaProduction.DraftNoted _ -> Map.empty
  ManaProduction.ColorAmong among -> filterSlotsOf (ColorAmong.among among)
  ManaProduction.ManaCostOf manaCostOf -> filterSlotsOf (ManaCostOf.among manaCostOf)

-- The slots a MonarchTarget reads: only the targeted arm names one.
monarchTargetSlots :: MonarchTarget.MonarchTarget -> Map.Map SlotName.SlotName SlotArity.SlotArity
monarchTargetSlots target = case target of
  MonarchTarget.TheController -> Map.empty
  MonarchTarget.ControllerOfSource -> Map.empty
  MonarchTarget.InSlot slot -> Map.singleton slot SlotArity.One

-- WithController reads one target; BetweenTargets takes both sides out of one
-- slot (CR 601.2c) and so must see the whole set.
exchangeSidesSlots :: ExchangeSides.ExchangeSides -> Map.Map SlotName.SlotName SlotArity.SlotArity
exchangeSidesSlots sides = case sides of
  ExchangeSides.WithController slot -> Map.singleton slot SlotArity.One
  ExchangeSides.BetweenTargets slot -> Map.singleton slot SlotArity.Many

-- The ObjectRef one side of a CR 701.12g exchange holds: a power or a
-- toughness names its creature, a life total names none.
exchangedObjectRefs :: ExchangedValue.ExchangedValue -> [ObjectRef.ObjectRef]
exchangedObjectRefs value = case value of
  ExchangedValue.LifeTotal _ -> []
  ExchangedValue.Power ref -> [ref]
  ExchangedValue.Toughness ref -> [ref]

-- exchangedObjectRefs' twin one type over: a life total names its player.
exchangedPlayerRefs :: ExchangedValue.ExchangedValue -> [PlayerRef.PlayerRef]
exchangedPlayerRefs value = case value of
  ExchangedValue.LifeTotal ref -> [ref]
  ExchangedValue.Power _ -> []
  ExchangedValue.Toughness _ -> []

-- exchangeSidesSlots one type over: WithinSlot takes both permanents out of
-- one slot -- CR 601.2c's target or CR 608.2d's choices -- and BetweenSlots
-- each slot's group, so both must see the whole set, where WithSource reads
-- the one permanent or spell beside CR 113.7's source object.
controlSidesSlots :: ControlSides.ControlSides -> Map.Map SlotName.SlotName SlotArity.SlotArity
controlSidesSlots sides = case sides of
  ControlSides.WithinSlot slot -> Map.singleton slot SlotArity.Many
  ControlSides.WithSource slot -> Map.singleton slot SlotArity.One
  ControlSides.BetweenSlots (ControlSlots.MkControlSlots one two) -> Map.fromList [(one, SlotArity.Many), (two, SlotArity.Many)]

-- The one legitimate home of `case effect of`: this module is the VM's opcode
-- semantics (design.md section 1). slotsOf is the read half of the dataflow lint;
-- X is not one of its reads, hasRead below being X's own half.
--
-- The ObjectRefs and the PlayerRefs this effect holds are taken from
-- effectObjectRefs and effectPlayerRefs at the head rather than arm by arm, so
-- no arm of the case names either.
-- slotsOf over an instruction sequence that runs with `defined` already bound:
-- each instruction's reads, less `defined` and what the instructions ahead of
-- it bind (CR 608.2c).
sequenceSlots :: Set.Set SlotName.SlotName -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Map.Map SlotName.SlotName SlotArity.SlotArity
sequenceSlots defined = joinSlots . snd . Traversable.mapAccumL (\seen effect -> (seen <> boundSlots effect, Map.withoutKeys (slotsOf effect) seen)) defined

-- Exhaustive, not over Parun.Engine.Children: a classification, every slot judged a read or a definition, at its reader's arity.
slotsOf :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Map.Map SlotName.SlotName SlotArity.SlotArity
slotsOf effect = joinTwo (joinTwo (joinSlots (fmap objectRefSlots (effectObjectRefs effect))) (joinSlots (fmap playerRefSlots (effectPlayerRefs effect)))) $ case effect of
  -- The dealer is a read like any other (CR 120.2b), and of every object the
  -- slot names: each deals (CR 608.2f), and an amount reading that slot reads
  -- it one dealer at a time, so its singular read is no claim on the slot. A
  -- sweep of dealers is effectObjectRefs' half, and the slot is no read at
  -- all: the arm itself binds each dealer there, ModifyTarget's `each`.
  --
  -- Unprinted: several dealers under an instruction that states or tallies
  -- excess damage (CR 120.4a, 120.10). Its dealer stays one object, so
  -- Parun.AbilitySlotLintSpec's "every slot that may take more than one target
  -- is read where a set fits" refuses a plural dealer slot there.
  Effect.DealDamage (DealDamage.MkDealDamage parts dealer sweep excess _ _ excessTally _) ->
    let amounts = joinSlots (fmap (quantitySlots . DamagePart.quantity) (Foldable.toList parts))
     in case dealer of
          Just slot | Maybe.isJust sweep -> Map.delete slot amounts
          Just slot | Maybe.isNothing excess && Maybe.isNothing excessTally -> Map.insert slot SlotArity.Many amounts
          _ -> joinTwo amounts (maybe Map.empty oneSlot dealer)
  -- BOTH fighters: CR 701.14a reads each one's power against the other, so a
  -- slot named by only one half would still look dangling. A paired fight
  -- reads each slot's whole group, and one slot named as both its pair.
  Effect.Fight (Fight.MkFight first second _ _ paired) ->
    let arity = if paired || first == second then SlotArity.Many else SlotArity.One
     in joinTwo (Map.singleton first arity) (Map.singleton second arity)
  -- The modification's own quantities read slots too, through
  -- Projection.quantitiesOf. The per-object name is subtracted: the arm itself
  -- binds it while it freezes, and nowhere else. A frozen lend's Filter is
  -- matched as the effect begins (Common.expandGrant), so its slots are read
  -- here too: Quicksilver Elemental's "target creature", Havengul Lich's "that
  -- card". A granted keyword's quality baked from a slot is read the same way
  -- (Keyword.slotBakedQuality): Samite Elder's "that permanent's colors".
  Effect.ModifyTarget (ModifyTarget.MkModifyTarget duration modification _ each) ->
    let grants = case modification of
          Modification.GainCardAbilities lend | Projection.freezesLend (CardAbilities.from lend) -> filterSlotsOf (CardAbilities.cards lend)
          Modification.GainKeyword k -> foldMap filterSlotsOf (Keyword.slotBakedQuality k)
          _ -> Map.empty
     in joinTwo (joinTwo (maybe id Map.delete each (joinSlots (fmap quantitySlots (Projection.quantitiesOf modification)))) (durationSlots duration)) grants
  Effect.ChangeText (ChangeText.MkChangeText _ _ slot duration) -> joinTwo (oneSlot slot) (durationSlots duration)
  -- The count is a read too: The Last Agni Kai's "add that much {R}" names
  -- the slot its fight bound.
  Effect.AddMana (ManaAddition.MkManaAddition _ production count _ _ _ _ _) -> joinTwo (productionSlots production) (quantitySlots count)
  Effect.Firebend (ManaAddition.MkManaAddition _ production count _ _ _ _ _) -> joinTwo (productionSlots production) (quantitySlots count)
  -- The actor is effectPlayerRefs' half, joined at the head; the FILTER is a
  -- read like Search's, a card naming a slot in it being read here.
  Effect.ActivateManaAbilities (ActivateManaAbilities.MkActivateManaAbilities _ filter_) -> filterSlotsOf filter_
  -- Both refs are effectPlayerRefs' half.
  Effect.MoveMana {} -> Map.empty
  -- The count and the FILTER: both references are effectPlayerRefs' half, and a
  -- search filter naming a slot is a read like any other now that the arm
  -- matches it in the resolution's own context -- Bifurcate's "with the same
  -- name as target nontoken creature" is the whole of what its target slot is
  -- for, so without this the D4 dataflow lint would call that slot unread.
  Effect.Search (Search.MkSearch _ _ _ _ quantity filter_ descriptions _ _ counters _ subject _ _ _ _ _ _ portion _ total _) ->
    joinTwo
      (joinTwo (joinSlots (fmap quantitySlots (Maybe.maybeToList quantity <> searchPortionQuantities portion <> Map.elems counters <> totalCapQuantities total))) (joinSlots (fmap filterSlotsOf (filter_ : Foldable.toList descriptions))))
      -- CR 701.3a's fixed host, read at arity ONE: a slot naming several objects
      -- names no one host for "an Aura card that could enchant that creature" to
      -- be about, which is what Parun.Engine.Filter.soleInSlot already reports.
      -- A portion's slot is read whole: Phyrexian Portal's pile.
      (joinTwo (maybe Map.empty oneSlot subject) (case portion of Just (SearchPortion.Among slot) -> Map.singleton slot SlotArity.Many; Just (SearchPortion.Top _) -> Map.empty; Nothing -> Map.empty))
  Effect.ExileAllGraveyards -> Map.empty
  -- The whole set: the arm gives every recipient in the slot its counters.
  Effect.Proliferate targeted -> foldMap (\slot -> Map.singleton slot SlotArity.Many) (targeted >>= AnotherCounter.slotOf)
  Effect.Rethrow -> Map.empty
  -- A READ: the slot names the permanent whose stored results are rerolled.
  Effect.RerollStoredResults slot -> oneSlot slot
  -- CR 201.4's name is not an object, so the choice binds no slot of its own and
  -- the restriction Filter names none either -- a Filter reads a slot only
  -- through BoundSlots.boundSlots, and no card writes one of those atoms here. The
  -- CHOOSER's slot is effectPlayerRefs' half, joined at the head above (Petra
  -- Sphinx's "target player").
  -- The group the names are drawn from, ChosenCardFromAmong's read.
  Effect.ChooseCardName (ChooseCardName.MkChooseCardName _ _ among _ _) -> foldMap (\y -> Map.singleton y SlotArity.Many) among
  -- The objects whose subtypes are offered, the arm above's read.
  Effect.ChooseQuality choice -> foldMap (\y -> Map.singleton y SlotArity.Many) (ChooseQuality.among choice)
  -- No slot: the card comes from outside the game, where CR 400.11c lets nothing
  -- target and so nothing was announced (CR 601.2c).
  Effect.FromOutsideTheGame _ -> Map.empty
  Effect.ExileThisSpell -> Map.empty
  -- The count only: the slot is a DEFINITION, Amass's reason below.
  Effect.Bolster (Bolster.MkBolster quantity _) -> quantitySlots quantity
  Effect.Adapt quantity -> quantitySlots quantity
  -- The COUNT only: the amass slot is a DEFINITION, not a read, Create's reason.
  Effect.Amass (Amass.Type.MkAmass _ quantity _ _) -> quantitySlots quantity
  -- The count and the blighters; the slot is a DEFINITION, Amass's reason above.
  Effect.Blight (Blight.Type.MkBlight _ quantity _) -> quantitySlots quantity
  Effect.Earthbend (Earthbend.MkEarthbend quantity _) -> quantitySlots quantity
  Effect.Airbend {} -> Map.empty
  Effect.Assimilate {} -> Map.empty
  Effect.TemptWithTheRing -> Map.empty
  Effect.OpenAttraction -> Map.empty
  Effect.RollToVisit -> Map.empty
  Effect.Planeswalk {} -> Map.empty
  Effect.ChaosEnsues {} -> Map.empty
  Effect.RollPlanarDie -> Map.empty
  Effect.Abandon -> Map.empty
  Effect.SetInMotion _ -> Map.empty
  Effect.ClaimPrize -> Map.empty
  Effect.Forage -> Map.empty
  Effect.Populate _ -> Map.empty
  Effect.TimeTravel -> Map.empty
  Effect.Recruit -> Map.empty
  Effect.Discover (Discover.MkDiscover _ quantity _) -> quantitySlots quantity
  Effect.Learn -> Map.empty
  Effect.Cloak {} -> Map.empty
  Effect.ManifestDread (ManifestDread.Type.MkManifestDread _ quantity _) -> quantitySlots quantity
  Effect.Venture {} -> Map.empty
  Effect.ExileHandThenDraw -> Map.empty
  Effect.Note (NoteKind.Number quantity _) -> quantitySlots quantity
  Effect.Note NoteKind.ManaSpent -> Map.empty
  -- The players are effectPlayerRefs' half, joined at the head above.
  Effect.PlayerSacrifices (PlayerSacrifices.MkPlayerSacrifices _ _ _ _ quantity _ _ _) -> quantitySlots quantity
  -- The object vote's listed choices are a Filter and nothing else: the starter
  -- is effectPlayerRefs' half, joined at the head above, and the slot this
  -- WRITES is boundSlots' half. A word vote reads no slot at all -- its words
  -- are the slots it writes -- and neither does a player vote.
  Effect.Vote (Vote.MkVote _ choices _ _) -> case choices of
    VoteChoices.Objects objects -> filterSlotsOf (VoteObjects.filter objects)
    VoteChoices.Words _ -> Map.empty
    VoteChoices.Players _ -> Map.empty
  -- The opening bid is the read; the two slots are boundSlots' half.
  Effect.Bid bid -> quantitySlots (Bid.opening bid)
  Effect.RestartGame _ -> Map.empty
  Effect.ControlPlayerNext next -> oneSlot (ControlPlayerNext.slot next)
  Effect.ControlPlayerThisResolution (ControlPlayer.MkControlPlayer slot _) -> oneSlot slot
  -- The three slot fields are DEFINITIONS, not reads; they belong to boundSlots
  -- below.
  Effect.Destroy {} -> Map.empty
  -- The ref is the whole read, and the head above already took it.
  Effect.Sacrifice {} -> Map.empty
  Effect.TurnFaceDown {} -> Map.empty
  Effect.TurnFaceUp {} -> Map.empty
  Effect.RemoveFromCombat _ -> Map.empty
  Effect.BlockAttacker _ -> Map.empty
  Effect.ReselectAttack _ -> Map.empty
  Effect.JoinAttack _ -> Map.empty
  Effect.BecomesBlocked slot -> oneSlot slot
  -- SlotArity.Many, unlike the arm above: CR 601.2c gives this one instance of
  -- the word "target" exactly two recipients and resolution reads both.
  Effect.SwitchBlockers slot -> Map.singleton slot SlotArity.Many
  Effect.ExchangeBlocks (ExchangeBlocks.MkExchangeBlocks firstSlot secondSlot) -> insertOne firstSlot (oneSlot secondSlot)
  Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ placement duration _) -> joinTwo (joinTwo (joinSlots (fmap quantitySlots (riderQuantities riders <> placementQuantities placement))) (riderSlots riders)) (foldMap moveDurationSlots duration)
  -- CR 121.1's bound slot is a DEFINITION, not a read: see boundSlots below.
  Effect.Draw (Draw.MkDraw _ quantity _ _ _ _) -> quantitySlots quantity
  -- The tally's slot and CR 701.17c's are DEFINITIONS, not reads: see boundSlots
  -- below.
  Effect.Mill (Mill.MkMill _ quantity _ _) -> quantitySlots quantity
  -- The bound slot is a DEFINITION, not a read.
  Effect.Reveal {} -> Map.empty
  -- The bound slot is a DEFINITION, not a read.
  Effect.LookAt {} -> Map.empty
  -- The two slots are DEFINITIONS (boundSlots below); the reads are the
  -- proposition's.
  Effect.Guess guess -> case Guess.subject guess of
    GuessSubject.Cards cards -> filterSlotsOf (CardGuess.proposition cards)
    GuessSubject.SecretNumber _ -> Map.empty
  Effect.Scry (PlayerQuantity.MkPlayerQuantity _ quantity) -> quantitySlots quantity
  Effect.Surveil (Surveil.MkSurveil _ quantity _) -> quantitySlots quantity
  Effect.Fateseal (PlayerQuantity.MkPlayerQuantity _ quantity) -> quantitySlots quantity
  Effect.Clash {} -> Map.empty
  Effect.AsYouCascade {} -> Map.empty
  Effect.Explore _ -> Map.empty
  Effect.Assemble _ -> Map.empty
  Effect.Reassemble _ -> Map.empty
  Effect.Crank -> Map.empty
  Effect.Arrange _ -> Map.empty
  Effect.Connive (Connive.MkConnive quantity _) -> quantitySlots quantity
  Effect.Discard subject -> case subject of
    -- The bound slot is a DEFINITION, not a read, so it is not joined in here.
    -- The discarders are a PlayerRef, reported at the head with every other one.
    Discard.Counted (CountedDiscard.MkCountedDiscard _ quantity _ _) -> quantitySlots quantity
    Discard.These {} -> Map.empty
    -- The ceiling's read joined with what the card filter reads. The discarders
    -- are a PlayerRef, reported at the head with every other one.
    Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard _ (AnyNumberMatching.MkAnyNumberMatching filter_ atMost) _) ->
      joinTwo (maybe Map.empty quantitySlots atMost) (filterSlotsOf filter_)
  Effect.LoseLife (LifeLoss.MkLifeLoss _ quantity _ _) -> quantitySlots quantity
  Effect.GainLife (PlayerQuantity.MkPlayerQuantity _ quantity) -> quantitySlots quantity
  Effect.ExchangeLifeTotals x -> exchangeSidesSlots (LifeExchange.sides x)
  -- Both sides' references are effectObjectRefs' and effectPlayerRefs' halves.
  Effect.ExchangeValues x -> durationSlots (ExchangeValues.duration x)
  Effect.ExchangeZones {} -> Map.empty
  Effect.ExchangeCardZones {} -> Map.empty
  Effect.SetLifeTotal (PlayerQuantity.MkPlayerQuantity _ quantity) -> quantitySlots quantity
  Effect.LoseGame {} -> Map.empty
  Effect.WinGame {} -> Map.empty
  Effect.DrawGame {} -> Map.empty
  Effect.ReverseTurnOrder {} -> Map.empty
  Effect.RedistributeLifeTotals -> Map.empty
  Effect.IncreaseSpeed (PlayerQuantity.MkPlayerQuantity _ quantity) -> quantitySlots quantity
  Effect.DecreaseSpeed d -> quantitySlots (SpeedDecrease.quantity d)
  -- Create's slot is a DEFINITION, not a read, so the lint must not see it here.
  -- CR 111.2's creator is a READ -- Rampage of the Clans names the controller of
  -- the permanent the loop around it bound -- reported at the head with every
  -- other PlayerRef. So is CR 509.4's blocking rider, which names the attacker
  -- the token enters blocking (Flash Foliage's target), and that one is here.
  -- The token's own printed P/T is a read too, and for the same reason the
  -- riders' counts are: CR 111.3 has the CREATING effect define it, in this
  -- resolution's slots (tokenBoxQuantities).
  Effect.Create create -> joinSlots [joinSlots (fmap quantitySlots (createQuantities create)), riderSlots (Create.riders create)]
  -- The COUNT, a reference pick's bound and the host it enters attached to: the
  -- conjure's other candidates are literal card data, and the conjurer is
  -- reported at the head with every other PlayerRef.
  Effect.Conjure conjure -> joinSlots (foldMap (pure . oneSlot) (conjureHost conjure) <> fmap quantitySlots (conjureQuantities conjure))
  -- CR 607.1d: the exiled cards whose links move to the token, a read of
  -- every card the slot holds (CR 607.3).
  Effect.CreateCopy (CreateCopy.MkCreateCopy quantity original riders _ exceptions _ _ linkExiled) -> joinSlots [quantitySlots quantity, joinSlots (fmap quantitySlots (riderQuantities riders <> originalQuantities original <> copyExceptionQuantities exceptions)), riderSlots riders, foldMap (\y -> Map.singleton y SlotArity.Many) linkExiled]
  -- The DURATION reads slots, ModifyTarget's arm above; the two refs are
  -- effectObjectRefs' half.
  Effect.BecomeCopy (BecomeCopy.MkBecomeCopy original _ duration exceptions _) -> joinSlots (foldMap durationSlots duration : fmap quantitySlots (originalQuantities original <> copyExceptionQuantities exceptions))
  Effect.CopyStackObject (CopyStackObject.MkCopyStackObject _ _ quantity _ exceptions _ _) -> joinSlots (fmap quantitySlots (quantity : copyExceptionQuantities exceptions))
  Effect.SetX (SetX.MkSetX value _) -> joinSlots (fmap quantitySlots (NewX.quantities value))
  -- The Duration and Condition each carry Quantities; a Quantity.InSlot is a read.
  -- The ROW's own Filters and Quantities are READS too (replacementRowReads):
  -- Filter.IsBound in one names an object an earlier effect of this same
  -- resolution defined (Dire Fleet Daredevil's "that spell"), which is what the
  -- row's captured environment answers at CR 616.1.
  Effect.Replace (Replace.MkReplace duration _ _ condition re) ->
    joinSlots [durationSlots duration, joinSlots (fmap conditionSlots (Maybe.maybeToList condition)), replacementRowSlots re]
  Effect.SkipPhase x -> joinSlots [durationSlots (SkipPhase.duration x), quantitySlots (SkipPhase.count x)]
  -- CR 615.5's rider reads slots of its own, so its reads join this effect's,
  -- LESS the reserved amount and source slots: the prevention binds those
  -- itself, and Resolve.runPreventionRider is the writer.
  --
  -- The card-authored FILTERS are reads too, replacementRowSlots' answer for
  -- the same DamageR row one carrier over: the recipient description rides the
  -- installed row and is re-asked at each damage event, and CR 609.7a's
  -- chosen-source predicate is asked once as this effect resolves, and CR
  -- 609.7b's printed source properties ride the row. A Filter.IsBound in any
  -- names a slot of this resolution.
  Effect.LaterPayment (LaterPayment.MkLaterPayment duration _ effects) -> joinSlots [durationSlots duration, riderSlotsOf effects]
  Effect.PreventNextDamage (PreventNextDamage.MkPreventNextDamage duration _ _ whatRecipient _ chosenSource whatSource quantity rider) ->
    joinSlots
      [ durationSlots duration,
        quantitySlots quantity,
        joinSlots (damageRecipientSlotsOf whatRecipient : fmap filterSlotsOf (Maybe.maybeToList chosenSource <> [whatSource])),
        riderSlotsOf rider
      ]
  -- The same reads, minus the shield size this opcode does not carry; the
  -- printed source properties are rechecked at the damage event (CR 615.9).
  Effect.PreventAllDamage (PreventAllDamage.MkPreventAllDamage duration _ _ whatRecipient _ _ chosenSource whatSource rider _) ->
    joinSlots
      [ durationSlots duration,
        joinSlots (damageRecipientSlotsOf whatRecipient : fmap filterSlotsOf (Maybe.maybeToList chosenSource <> [whatSource])),
        riderSlotsOf rider
      ]
  -- The arm above's reads: a duration, the recipient description, CR
  -- 609.7a's chosen-source predicate, CR 609.7b's printed one, and the rider.
  Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance duration _ _ whatRecipient _ _ chosenSource whatSource rider _) ->
    joinSlots [durationSlots duration, joinSlots (damageRecipientSlotsOf whatRecipient : fmap filterSlotsOf (Maybe.maybeToList chosenSource <> [whatSource])), riderSlotsOf rider]
  -- CR 614.9's redirection reads what PreventNextDamage reads, minus a rider it
  -- cannot carry: the recipient and source descriptions ride the row, CR
  -- 609.7a's chosen-source predicate is asked once here, and the counted amount
  -- is evaluated once here too.
  Effect.RedirectDamage (RedirectDamage.MkRedirectDamage duration _ amount _ whatRecipient _ _ chosenSource _ whatSource _ _) ->
    joinSlots
      [ durationSlots duration,
        joinSlots (fmap quantitySlots (Maybe.maybeToList amount)),
        joinSlots (damageRecipientSlotsOf whatRecipient : fmap filterSlotsOf (Maybe.maybeToList chosenSource <> [whatSource]))
      ]
  -- The bound slot is a DEFINITION, not a read: see boundSlots below.
  Effect.Counter {} -> Map.empty
  Effect.PutCounters put -> joinSlots (fmap (quantitySlots . PutCountersPart.quantity) (Foldable.toList (PutCounters.parts put)))
  Effect.Divide divide -> joinSlots (fmap quantitySlots [Divide.quantity divide, Divide.fewest divide])
  -- CR 122.8 reads its tally off ONE object (or one event's, under
  -- Binding.thoseKinds), so `from` is read singly, where the
  -- destination is an ObjectRef and may sweep.
  Effect.PutCountersFrom (PutCountersFrom.MkPutCountersFrom from _ _ _) -> oneSlot from
  Effect.PutCounterOfEachKind (PutCounterOfEachKind.MkPutCounterOfEachKind among _ _ _ _) -> case among of
    CounterKindsFrom.KindsOn _ -> Map.empty
    CounterKindsFrom.KindsBound slot -> oneSlot slot
    CounterKindsFrom.KeywordsOn _ _ -> Map.empty
  Effect.RemoveCounters (RemoveCounters.MkRemoveCounters _ quantity _ _) -> quantitySlots quantity
  Effect.RemoveCountersAmong (RemoveCountersAmong.MkRemoveCountersAmong count _ _ _) -> foldMap quantitySlots (RemovalCount.quantityOf count)
  -- CR 122.5's pair: BOTH sides are ObjectRefs, joined at slotsOf's head with
  -- every other ref, so neither is read here. The count reads
  -- slots of its own -- Black Panther, Wakandan King's "all +1/+1 counters" is a
  -- Quantity.AgainstSlot aimed at the slot its `from` names -- so it joins in
  -- here rather than being left to look dangling. The bound slot is a
  -- DEFINITION, not a read: see boundSlots below.
  --
  -- Both sides report SlotArity.Many, every ObjectRef.InSlot being a whole-set
  -- read. A slot the COUNT names as an OBJECT still comes out One:
  -- joinTwo is Map.unionWith min and a Quantity.AgainstSlot reads its object
  -- singly, so Black Panther's `land` -- named by both halves -- keeps the arity
  -- that says "up to two target creatures" cannot fill it. A count reading that
  -- same name's AMOUNT would not narrow it, reading no object at all
  -- (quantitySlots above).
  Effect.MoveCounters (MoveCounters.MkMoveCounters _ kinds _ _) -> foldMap quantitySlots (MovedKinds.quantityOf kinds)
  Effect.GainPlayerCounters gain -> joinSlots (fmap (quantitySlots . PlayerCountersPart.quantity) (Foldable.toList (PlayerCounters.parts gain)))
  Effect.RemovePlayerCounters removal -> quantitySlots (RemovePlayerCounters.quantity removal)
  -- The SlotName is a DEFINITION, not a read; it belongs to boundSlots below.
  Effect.PayAny payload -> foldMap quantitySlots (PayAny.upTo payload)
  Effect.ChooseNumber number -> foldMap quantitySlots (ChooseNumber.upTo number)
  Effect.BindAmount payload -> quantitySlots (BindAmount.quantity payload)
  Effect.BindPlayers {} -> Map.empty
  Effect.BindObjects payload -> foldMap pickedActSlots (BindObjects.act payload)
  Effect.BindLeaders payload -> Map.singleton (BindLeaders.among payload) SlotArity.Many
  Effect.Tap _ -> Map.empty
  Effect.Untap _ -> Map.empty
  Effect.Unattach _ -> Map.empty
  Effect.Detain _ -> Map.empty
  Effect.Goad _ -> Map.empty
  Effect.Pair _ -> Map.empty
  Effect.GrantLookAtExiled _ -> Map.empty
  Effect.MakePlotted _ -> Map.empty
  Effect.MakeForetold _ -> Map.empty
  Effect.MakeWarped _ -> Map.empty
  Effect.DoesNotUntapNext _ -> Map.empty
  Effect.ReturnDuringNextUntap _ -> Map.empty
  Effect.Transform _ -> Map.empty
  Effect.Convert _ -> Map.empty
  Effect.Flip _ -> Map.empty
  -- The combined back face is literal card data and names no slot; the riders
  -- can (CR 508.4's specified attack), Create's arm's reading.
  Effect.Meld (Meld.MkMeld _ _ riders) -> riderSlots riders
  Effect.PhaseOut (PhaseOut.MkPhaseOut _ duration _ _ phasingIn) -> joinTwo (foldMap moveDurationSlots duration) (foldMap filterSlotsOf phasingIn)
  Effect.AddPhases _ -> Map.empty
  Effect.AddStep _ -> Map.empty
  Effect.EndTurn -> Map.empty
  Effect.EndCombatPhase -> Map.empty
  -- Both refs are the generic folds' half, joined at the head.
  Effect.GainControl {} -> Map.empty
  Effect.ExchangeControl sides -> controlSidesSlots sides
  Effect.ArmDelayedTrigger {} -> Map.empty
  -- The seat AffectedPlayers.Named names is effectPlayerRefs' half, joined at
  -- the head. Beside it, CR 601.2c's RECIPIENT a stored damage-pattern effect names
  -- (Whippoorwill's "that creature"), at arity Many for
  -- ObjectRef.InSlot's reason: Resolve.bakeDamagePatternRecipient reads the
  -- whole set and stores one effect per recipient, so a slot holding two is not
  -- silently narrowed to one. Then the numbers the effect fixes as it is
  -- stored (Mutated Cultist's tallies), and the slots its Filters name,
  -- captured into the row (Vexing Shusher's "target spell").
  Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ playerEffect) ->
    joinSlots
      [ joinSlots (fmap (\slot -> Map.singleton slot SlotArity.Many) (PlayerEffect.boundRecipientSlots playerEffect)),
        joinSlots (fmap quantitySlots (PlayerEffect.resolutionQuantitiesIn playerEffect)),
        playerEffectFilterSlots playerEffect
      ]
  -- RequireAttack's reading below, for a Matching blocker or class.
  Effect.RequireBlock (RequireBlock.MkRequireBlock duration blocker attacker _) -> joinTwo (durationSlots duration) (joinTwo (matchingSlots blocker) (foldMap matchingSlots attacker))
  Effect.Prohibit (Prohibit.MkProhibit _ duration affected) -> joinTwo (durationSlots duration) (matchingSlots affected)
  -- RequireAttack's reading below; a slot naming the defenders is reported at
  -- the head.
  Effect.ForbidAttack (ForbidAttack.MkForbidAttack duration affected aimedAt) -> joinTwo (durationSlots duration) (joinTwo (matchingSlots affected) (foldMap filterSlotsOf (aimedAt >>= AimedAt.permanents)))
  -- The class is a FILTER read, RequireAttack's Matching arm below.
  Effect.ForbidBeingBlocked (ForbidBeingBlocked.MkForbidBeingBlocked duration f barred _) -> joinTwo (durationSlots duration) (joinTwo (filterSlotsOf f) (filterSlotsOf barred))
  Effect.WaiveRule (WaiveRule.MkWaiveRule duration f _ while) -> joinTwo (durationSlots duration) (joinTwo (filterSlotsOf f) (foldMap conditionSlots while))
  -- CR 508.1b's two sides are reported at the head when a ref names the
  -- creatures; a Matching class is a FILTER read, Search's, and the Duration is
  -- ModifyTarget's -- Taunt's "target player" is read by both and nothing else.
  Effect.RequireAttack (RequireAttack.MkRequireAttack duration attacker _) ->
    joinTwo (durationSlots duration) (matchingSlots attacker)
  Effect.CreateEmblem {} -> Map.empty
  -- CR 726.1's crown names a target slot only in the InSlot arm.
  Effect.BecomeMonarch target -> monarchTargetSlots (Crowned.player target)
  -- CR 727.1 names no target slot at all: neither InitiativeTarget arm reads one.
  Effect.TakeTheInitiative _ -> Map.empty
  -- A READ: the slot names the permanent gaining the designation. CR 701.37c's
  -- X is an AMOUNT the same resolution may have bound, Effect.Create's count
  -- posture, so its own slots are joined in.
  Effect.Designate (Designate.MkDesignate _ slot value) -> joinTwo (oneSlot slot) (joinSlots (fmap quantitySlots (Foldable.toList value)))
  Effect.SetClassLevel (SetClassLevel.MkSetClassLevel _ slot) -> oneSlot slot
  Effect.Undesignate _ -> Map.empty
  -- The permanents are the effect's ObjectRef, read at the head through
  -- effectObjectRefs. WHICH half is chosen at resolution and is no slot of any
  -- kind.
  Effect.SetHalfLocked _ -> Map.empty
  -- A READ, Designate's: the slot names where the counter goes.
  Effect.CounterAndMark (PermanentActed.MkPermanentActed _ slot () () () ()) -> oneSlot slot
  Effect.BecomeProtector slot -> oneSlot slot
  Effect.Mentor slot -> oneSlot slot
  Effect.Exploit -> Map.empty
  Effect.GiveGift -> Map.empty
  Effect.ItBecomes _ -> Map.empty
  Effect.ExileHaunting (ExileHaunting.MkExileHaunting card slot) -> joinSlots [oneSlot card, oneSlot slot]
  Effect.Attach slot -> oneSlot slot
  Effect.AttachAsThoughCreature slot -> oneSlot slot
  Effect.AttachTarget (AttachTarget.MkAttachTarget slot _) -> oneSlot slot
  Effect.AttachTargetToEach (AttachTarget.MkAttachTarget slot _) -> oneSlot slot
  -- Two READS: the binding the entrant sits in and the slot the card targeted.
  -- Both are read rather than bound, so both belong here; CardSpec's
  -- declared-equals-read lint subtracts the reserved `became` from this side.
  Effect.AttachBound (AttachBound.MkAttachBound subject destination) -> joinSlots [oneSlot subject, oneSlot destination]
  -- The movers are effectObjectRefs' half; the destination FILTER is a read like
  -- Search's (Glamer Spinners' "with the same controller" as its target).
  Effect.AttachAll (AttachAll.MkAttachAll _ destination) -> filterSlotsOf destination
  -- CR 730.1/730.1b: the slot is a DEFINITION (the subgame's winner), not a read.
  Effect.PlaySubgame _ -> Map.empty
  -- The slot is a DEFINITION, chosen as this effect is applied (CR 608.2d); the
  -- excluded players are a READ at arity MANY, as EachPlayerExcept's are, and
  -- the narrowing Filter's reads are joined as a sweep's.
  Effect.ChoosePlayer choice -> joinTwo (maybeFilterSlots (ChoosePlayer.who choice)) (maybe Map.empty (\slot -> Map.singleton slot SlotArity.Many) (ChoosePlayer.excluding choice))
  -- A DEFINITION only, for ChoosePlayer's reason.
  Effect.ChooseGroup _ -> Map.empty
  -- The slot is a DEFINITION; the excluded players are effectPlayerRefs' half.
  Effect.ChoosePlayerAtRandom _ -> Map.empty
  -- The slot is a DEFINITION; the reads are the Filter's.
  Effect.ChooseDamageSource choice -> filterSlotsOf (ChooseDamageSource.filter choice)
  Effect.ChooseCastSpell choice -> filterSlotsOf (ChooseCastSpell.filter choice)
  -- The slot is a DEFINITION; the reads are the act's, the ceiling's and the
  -- Filter's, and the chooser is a PlayerRef, reported at the head with every
  -- other one.
  Effect.ChoosePermanents (ChoosePermanents.MkChoosePermanents choice _ _ _ _ act _) ->
    joinSlots (maybe Map.empty pickedActSlots act : filterSlotsOf (ChosenPermanents.filter choice) : fmap quantitySlots (chosenPermanentsQuantities choice))
  -- A DEFINITION for the result slot (boundSlots below), but CR 706.2's modifier
  -- is a READ: the instruction's own Quantity may name a slot an earlier effect
  -- of this same resolution bound, CR 608.2c following the list in written order.
  --
  -- A SHAPE CORRECTION, not a tested behaviour: Neverwinter Hydra's count reads X
  -- and Gale's Redirection's modifier the exiled spell, but leaving this
  -- Map.empty leaves those cards' scenarios green. The same holds of the two arms
  -- below.
  Effect.RollDie rollDie -> quantitySlots (RollDie.count rollDie) <> maybe Map.empty quantitySlots (RollDie.modifier rollDie)
  -- And a DEFINITION too, on top of the slots the coin count reads.
  Effect.FlipCoin flipCoin -> case FlipCoin.count flipCoin of
    FlipCount.Coins coins -> quantitySlots coins
    FlipCount.UntilLoss (FlipStop.AtLossOrCount coins) -> quantitySlots coins
    FlipCount.UntilLoss {} -> Map.empty
  -- The slots the turn count reads (Ral Zarek's tally of heads).
  Effect.TakeExtraTurn takeExtraTurn -> quantitySlots (TakeExtraTurn.count takeExtraTurn)
  Effect.ShuffleIntoLibrary {} -> Map.empty
  Effect.Ante {} -> Map.empty
  -- The slots the ticket-cost cap reads (Pin Collection's X).
  Effect.PutSticker putSticker -> foldMap quantitySlots (PutSticker.ticketCap putSticker)
  Effect.SetOwner {} -> Map.empty
  Effect.ExchangeOwnership {} -> Map.empty
  -- The arm above's library read, reported at the head; nothing is shuffled into
  -- it, so there is no ref beside it either.
  Effect.Shuffle {} -> Map.empty
  -- The REFERENCE alone: the caster is a PlayerRef and is reported at the head.
  -- This one is a read, bound by an earlier effect of the list (CR 400.7) where
  -- it names a slot at all.
  -- And the slots Rod of Absorption's total reads (its X), and those CR
  -- 702.85a's restriction reads (Electrodominance's X).
  Effect.OfferCast (OfferCast.MkOfferCast ref _ _ _ _ offer repetition _ _ _) -> joinSlots [maybe Map.empty objectRefSlots ref, repetitionSlots repetition, foldMap filterSlotsOf (CastOffer.restriction offer)]
  -- A reference pick's bound, CreateCopy's originalQuantities.
  Effect.OfferNamedCopy x -> joinSlots (fmap quantitySlots (namedCopyQuantities x))
  Effect.OfferNotedCopy {} -> Map.empty
  Effect.GrantPlayFromExile grant -> joinTwo (durationSlots (GrantPlayFromExile.duration grant)) (maybe Map.empty conditionSlots (GrantPlayFromExile.condition grant))
  Effect.GrantCopyCast grant -> joinTwo (durationSlots (GrantCopyCast.duration grant)) (maybe Map.empty conditionSlots (GrantCopyCast.recopy grant))
  -- What the BODY reads from outside the loop, and what its per-member gate
  -- reads (modeSlots' payer, multiplier and basis). The loop's own member slot
  -- and what an earlier body instruction bound are the loop's own definitions
  -- (boundSlots below), so they are no read: an optional clause holding only
  -- such reads would otherwise be judged inert before the loop has run
  -- (Parun.Engine.Resolve.clauseIsInert, Bruna, Light of Alabaster's "you may
  -- attach to it any number of Auras").
  --
  -- Binding.chosenForOthers is the loop's definition as its member is, and so
  -- is the "they" a loop over numbers' gate selects (Binding.gatePlayers).
  Effect.ForEach loop@(ForEach.MkForEach _ _ slot _ _ gate _ _) -> joinTwo (maybe Map.empty payGateSlots gate) (sequenceSlots (Set.fromList [slot, Binding.chosenForOthers]) (Foldable.toList (Children.loopBodies loop)))
  Effect.ForEachNumber (ForEachNumber.MkForEachNumber upTo slot body gate _) -> joinTwo (joinTwo (quantitySlots upTo) (maybe Map.empty payGateSlots gate)) (sequenceSlots (Set.insert slot (foldMap (const (Set.singleton Binding.gatePlayers)) gate)) (Foldable.toList body))
  Effect.Repeat (Repeat.MkRepeat again body ifDone gate _ ifAgain payGate _) -> joinSlots (foldMap quantitySlots (moreTimes again) : maybe Map.empty conditionSlots gate : maybe Map.empty payGateSlots payGate : fmap slotsOf (Foldable.toList (body <> ifDone <> ifAgain)))
  -- What the process and the "if" read, and the condition itself: a read of
  -- what the process bound, which boundSlots below defines.
  Effect.RepeatIf (RepeatIf.MkRepeatIf process condition ifHolds _) -> joinSlots (conditionSlots condition : fmap slotsOf (Foldable.toList (process <> ifHolds)))
  Effect.Heal _ -> Map.empty
  Effect.ChooseNewTargets _ -> Map.empty
  Effect.ChangeTargets _ -> Map.empty

-- Every PlayerRef nested in a Duration: the seat CR 611.2a's window is counted
-- against. durationSlots' twin one type over, and read by effectPlayerRefs
-- rather than here, so the slot it names reaches Parun.EffectLintSpec's singly-read classification the way every other
-- reference does.
durationPlayerRefs :: Duration.Duration -> [PlayerRef.PlayerRef]
durationPlayerRefs duration = case duration of
  Duration.UntilEndOfNextTurnOf ref -> [ref]
  Duration.UntilNextTurnOf ref -> [ref]
  -- The seat the WINDOW is counted against, read exactly as the arm above's is.
  Duration.DuringNextOf next -> [NextWindowOf.player next]
  -- CR 109.5's "you" is no reference at all.
  Duration.DuringYourNextTurn -> []
  Duration.DuringThatExtraTurn -> []
  Duration.DuringThatCombatPhase _ -> []
  Duration.UntilEndOfTurn -> []
  Duration.Indefinite -> []
  Duration.Perpetual -> []
  Duration.UntilNextStepOf next -> [NextStepOf.player next]
  Duration.UntilEndOfYourNextTurn -> []
  Duration.UntilEndOfNextTurn -> []
  -- A Condition's own references are Quantity.bakePlayerRef's half, reached
  -- through conditionSlots rather than through a list of references.
  Duration.ForAsLongAs _ _ -> []
  Duration.UntilPaid untilPaid -> [UntilPaid.payer untilPaid]
  Duration.UntilEndOfCombat -> []
  Duration.UntilEndOfCombatOnYourNextTurn -> []
  Duration.UntilUsed _ -> []
  -- A criterion's seats are Filter atoms, reached through durationSlots.
  Duration.UntilEvent _ -> []

-- CR 610.3: the one object whose leaving ends the move
-- (Parun.Engine.MoveDuration.watchedObject).
moveDurationSlots :: MoveDuration.MoveDuration -> Map.Map SlotName.SlotName SlotArity.SlotArity
moveDurationSlots duration = case duration of
  MoveDuration.UntilLeavesTheBattlefield watched -> foldMap oneSlot watched
  MoveDuration.UntilAnOpponentBecomesTheMonarch -> Map.empty
  MoveDuration.UntilAPlayerPlaneswalks -> Map.empty

-- CR 611.2b: only ForAsLongAs carries a Quantity, through its Condition.
durationSlots :: Duration.Duration -> Map.Map SlotName.SlotName SlotArity.SlotArity
durationSlots duration = case duration of
  Duration.UntilEndOfTurn -> Map.empty
  Duration.Indefinite -> Map.empty
  Duration.Perpetual -> Map.empty
  Duration.UntilNextStepOf next -> playerRefSlots (NextStepOf.player next)
  Duration.UntilEndOfYourNextTurn -> Map.empty
  Duration.UntilEndOfNextTurn -> Map.empty
  -- The seat the window is counted against, read exactly as every other
  -- PlayerRef position is (CR 601.2c).
  Duration.UntilEndOfNextTurnOf ref -> playerRefSlots ref
  Duration.UntilNextTurnOf ref -> playerRefSlots ref
  Duration.DuringNextOf next -> playerRefSlots (NextWindowOf.player next)
  Duration.DuringYourNextTurn -> Map.empty
  Duration.DuringThatExtraTurn -> Map.empty
  Duration.DuringThatCombatPhase _ -> Map.empty
  Duration.ForAsLongAs condition _ -> conditionSlots condition
  -- A Cost reads no slot: the activation cost of an ability is not walked by
  -- modeSlots either, and CR 116.2c's price is paid outside any resolution, so
  -- there is no binding environment for it to name. The payer is a reference,
  -- durationPlayerRefs' half.
  Duration.UntilPaid _ -> Map.empty
  Duration.UntilEndOfCombat -> Map.empty
  Duration.UntilEndOfCombatOnYourNextTurn -> Map.empty
  -- No slot either: Expiry.WhenUsed reads the effect's own Filter, which is
  -- walked wherever that effect's payload is (Parun.Engine.PlayerEffect), not
  -- here. The slot it may name is WRITTEN, after the resolution (boundSlots).
  Duration.UntilUsed _ -> Map.empty
  -- CR 611.2a: a cast's criterion may name a seat by slot, which
  -- Parun.Engine.Expiry.arm bakes.
  Duration.UntilEvent DurationEvent.SourceTurnedFaceDown -> Map.empty
  Duration.UntilEvent DurationEvent.Planeswalked {} -> Map.empty
  Duration.UntilEvent DurationEvent.SourceExiledCard -> Map.empty
  Duration.UntilEvent DurationEvent.SourceLeftBattlefield -> Map.empty
  Duration.UntilEvent (DurationEvent.SpellCast criterion) -> filterSlotsOf criterion
  -- CR 601.2i / 400.7: the card the slot bound, baked the same way.
  Duration.UntilEvent (DurationEvent.BoundCardCast slot) -> oneSlot slot
  Duration.UntilEvent (DurationEvent.CardCast _) -> Map.empty

-- Both sides of a comparison are a Quantity, and either may read a slot.
conditionSlots :: Condition.Type.Condition -> Map.Map SlotName.SlotName SlotArity.SlotArity
conditionSlots condition = case condition of
  Condition.Type.Compares c ->
    joinTwo (quantitySlots (Compares.measured c)) (quantitySlots (Compares.threshold c))
  Condition.Type.Any conditions -> joinSlots (fmap conditionSlots conditions)
  Condition.Type.All conditions -> joinSlots (fmap conditionSlots conditions)
  Condition.Type.During _ -> Map.empty
  Condition.Type.IsNumber _ measured -> quantitySlots measured

-- Everything one waiting ROW can name a slot with: the Filters its pattern and its
-- rewrite describe things with, and the Quantities its rewrite counts with. A
-- Filter.IsBound in any of them, and a Quantity.InSlot in any of them, is a read
-- of the installing resolution's binding environment
-- (Parun.Types.ActiveReplacement).
--
-- ONE declaration for THREE consumers, which is why the rewrite is not left to a
-- second function: replacementRowSlots below reports it as what the effect reads
-- (CR 603.3b, through slotsOf's Replace arm); installDamageRow and the
-- Effect.Replace resolution arm restrict what the installed row CAPTURES to it;
-- and referredToSources reads that captured map back out as CR 609.7a's "any
-- object referred to by ... a replacement or prevention effect that's waiting to
-- apply". A read missing here is one the row cannot answer at the event, with no
-- -Werror to catch it and no help from the card dataflow lint, whose read side is
-- this same function.
--
-- The two halves are returned TOGETHER rather than by two traversals, so that
-- ownSlotsAreExhaustive's Replace arm and the slot walk cannot come apart about
-- what an arm holds.
--
-- SYNTACTIC rather than per-reader: a slot NAME anywhere in the row's own data is
-- an object the row refers to, whether or not the arm reading it happens to build
-- a slot-aware Filter.Context today. That is what CR 609.7a asks for, and it is
-- the safe direction for the capture.
--
-- CR 614.9's printed DESTINATION is walked with the damage pattern beside it and
-- is not a pattern: it is read in the same
-- Parun.Engine.Replacement.candidateContext the pattern is, so IsBound means the
-- same thing in both and a slot declared for one is declared for the other.
--
-- No wildcard: an arm added to Parun.Types.ReplacementEffect must answer here, and
-- the ones carrying neither Filter nor Quantity say so rather than falling
-- through. The nested EFFECTS a rewrite or a CR 615.5 rider carries are NOT here
-- and are not missing: what one of those reads is a whole effect's worth of
-- reads rather than a Filter or a Quantity, so replacementRowEffects below
-- declares them and replacementRowSlots joins slotsOf over the answer.
replacementRowReads :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> ([Filter.Type.Filter Keyword.Type.Keyword], [Quantity.Type.Quantity])
replacementRowReads re = case re of
  -- The rewrite is a Zone, a LibraryPosition and Bools (Parun.Types.ZoneChangeR),
  -- plus a linked trigger's effects replacementRowEffects answers for; only
  -- the arrival counters' amounts can name a slot beside the pattern.
  ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR pat _ _ _ _ _ counters _) -> ([ZoneChangePattern.whatObject pat], foldMap (Map.elems . WithCounters.counters) counters)
  ReplacementEffect.EntryR (EntryR.MkEntryR pat rewrite) -> addFilter pat (entryRewriteReads rewrite)
  ReplacementEffect.DamageR (DamageR.MkDamageR pat rewrite _ _ _) ->
    let (filters, quantities) = damageRewriteReads rewrite
     in (DamagePattern.whatSource pat : (Maybe.maybeToList (DamagePattern.whatRecipient pat) <> filters), foldMap (pure . ComparedTo.threshold) (DamagePattern.whatAmount pat) <> quantities)
  -- CR 614.1a's printed subject (Pyramids' "target land"); the rewrite's
  -- instead-effects are replacementRowEffects' answer.
  ReplacementEffect.DestructionR (DestructionR.MkDestructionR matching _) -> (Maybe.maybeToList matching, [])
  -- The rewrite is one Scaling, which is a constructor and a Natural.
  ReplacementEffect.CounterR (CounterR.MkCounterR pat _ _) -> ([CounterPattern.onWhat pat], [])
  -- The pattern's Filter over what the token is; the scaling is a number and
  -- the appended token is card data of its own, so neither reads a slot.
  -- CR 707.2: so does the permanent a copying row names.
  ReplacementEffect.TokenR (TokenR.MkTokenR pat _ plus _ _) -> (TokenPattern.whatToken pat : foldMap tokenPlusReads plus, [])
  ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR pat _ _ rewrite) -> addFilter pat (turnUpRewriteReads rewrite)
  ReplacementEffect.AttachR (AttachR.MkAttachR pat (AttachRewrite.AsCopy asCopy)) -> addFilter pat (asCopyReads asCopy)
  ReplacementEffect.AttachR (AttachR.MkAttachR pat (AttachRewrite.ChooseQuality quality)) -> (pat : chosenQualityReads quality, [])
  -- The effects are replacementRowEffects' answer.
  ReplacementEffect.TransformR (TransformR.MkTransformR pat _) -> ([pat], [])
  ReplacementEffect.SetInMotionR _ -> ([], [])
  -- CR 614.1a's printed subject; the instead-effects are replacementRowEffects'
  -- answer.
  ReplacementEffect.UntapR (UntapR.MkUntapR matching _ _) -> (Maybe.maybeToList matching, [])
  -- A LifeLossPattern is one ControllerRelation and one LifeLossCause, and no arm
  -- of LifeLossRewrite carries a Filter or a Quantity: no read at all.
  ReplacementEffect.LifeLossR {} -> ([], [])
  -- One ControllerRelation and one Scaling: no read at all, LifeLossR's answer.
  ReplacementEffect.LifeGainR {} -> ([], [])
  -- The Filter over the permanent; the kind and the floor read no slot.
  ReplacementEffect.CounterLossR r -> ([CounterLossR.onWhat r], [])
  -- The cause's source Filter, plus what the REWRITE carries, which
  -- drawRewriteReads below reports.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ sourceFilter rewrite) -> maybe id addFilter sourceFilter (drawRewriteReads rewrite)
  -- A DrawCountR is one ControllerRelation, one threshold and one nullary rewrite.
  -- DrawR's answer, and for its reason.
  ReplacementEffect.DrawCountR {} -> ([], [])
  -- An InstructionR is one instruction, one ControllerRelation and one scaling
  -- or DrawInstead. DrawCountR's answer, and for its reason.
  ReplacementEffect.InstructionR {} -> ([], [])
  -- One ControllerRelation and one nullary rewrite: no read at all, DrawCountR's
  -- answer and for its reason.
  ReplacementEffect.DieRollR {} -> ([], [])
  ReplacementEffect.PerformerR row -> ([PerformerR.performer row], [])
  ReplacementEffect.ManaR r -> ([ManaR.matching r], [])
  -- One ControllerRelation; the effects run instead are replacementRowEffects'.
  ReplacementEffect.GameLossR {} -> ([], [])
  ReplacementEffect.CounteringR {} -> ([], [])
  ReplacementEffect.PlaneswalkR {} -> ([], [])
  ReplacementEffect.PhaseR _ -> ([], [])

-- A row's pattern Filter joined onto what its rewrite reads.
addFilter :: Filter.Type.Filter Keyword.Type.Keyword -> ([Filter.Type.Filter Keyword.Type.Keyword], [Quantity.Type.Quantity]) -> ([Filter.Type.Filter Keyword.Type.Keyword], [Quantity.Type.Quantity])
addFilter filter_ (filters, quantities) = (filter_ : filters, quantities)

-- What an ENTRY rewrite reads, beside its row's pattern. Total over
-- Parun.Types.EntryRewrite and no wildcard, replacementRowReads' discipline: an arm
-- gaining a Filter or a Quantity must answer here rather than have its reads go
-- undeclared. The arms answering nothing carry Naturals, constructors and literal
-- card data, none of which can name a slot.
--
-- Every arm here is a REGRESSION FENCE rather than a proven behaviour: the
-- Effect.Replace rows in data/cards/ carry Tapped, UnderControlOf (Gather
-- Specimens) and WithCounters (Zameck Guildmage), and none of the three names a
-- slot -- Zameck's count is a Quantity.Literal -- so neutralizing any arm leaves
-- the whole suite green. They are written because the narrowing one caller over
-- is only sound if this list is complete -- a rewrite read left out is a slot the
-- installed row does not carry, and the Filter or Quantity that wanted it then
-- answers vacuously at the event.
entryRewriteReads :: EntryRewrite.EntryRewrite (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> ([Filter.Type.Filter Keyword.Type.Keyword], [Quantity.Type.Quantity])
entryRewriteReads rewrite = case rewrite of
  -- CR 707.9e's additional counters are Quantities beside the eligible filter,
  -- and read at the entry exactly as the CR 614.1c row's below are.
  EntryRewrite.AsCopy asCopy -> asCopyReads asCopy
  EntryRewrite.ChoiceOf _ -> ([], [])
  EntryRewrite.ChoiceByCoinFlip _ -> ([], [])
  EntryRewrite.ChooseQuality _ quality -> (chosenQualityReads quality, [])
  EntryRewrite.ChoosePlayer {} -> ([], [])
  EntryRewrite.ChooseCardNames restriction -> ([restriction], [])
  -- CR 614.1c's count per kind, evaluated as the row applies and against the ROW's
  -- Context (Parun.Engine.Event's WithCounters arm), so a Quantity.InSlot in one
  -- reads the captured map. The KINDS beside them cannot name a slot.
  EntryRewrite.WithCounters counters -> ([], Map.elems (WithCounters.counters counters))
  EntryRewrite.ChoiceOfCounters choice -> ([], Map.elems (WithCounters.counters (ChoiceOfCounters.from choice)))
  -- The permanents the kinds are read off, judged in the ROW's Context too.
  EntryRewrite.WithCounterOfEachKind filter_ -> ([filter_], [])
  -- The counter half is WithCounters' answer, and CR 614.1c's granted keywords
  -- name no slot: a keyword may CARRY a Filter (CR 702.14c's landwalk), and that
  -- Filter is judged against the board rather than against a resolution's
  -- bindings -- the answer AsCopy's exceptions get above, whose CR 707.9a
  -- keywords are not reported either. A quoted ability's slots are its own,
  -- bound when IT resolves, CopyException.GainAbility's answer.
  EntryRewrite.EntersWith entersWith -> ([], foldMap (Map.elems . WithCounters.counters) (EntersWith.counters entersWith))
  EntryRewrite.UnderControlOf _ -> ([], [])
  -- The permanents the sacrifice may take, and beside them CR 702.82a's
  -- per-sacrifice multiplier and CR 613.2a's size, Quantities that may name a
  -- slot exactly as the WithCounters arm above is.
  EntryRewrite.ActOnPermanents sacrifice -> ([ActOnPermanents.filter sacrifice], ActOnPermanents.each sacrifice : foldMap (\pt -> [CharacteristicPT.power pt, CharacteristicPT.toughness pt]) (ActOnPermanents.size sacrifice))
  EntryRewrite.PayToEnter payment -> ([PayToEnter.filter payment], [])
  -- The cards the reveal may show, the sacrifice's shape one zone over.
  EntryRewrite.RevealAnyNumber reveal -> ([RevealAnyNumber.filter reveal], [])
  -- The cards the exile may take, and the count beside them, a Quantity read at
  -- the entry exactly as the WithCounters arm's above is.
  EntryRewrite.ExileFromGraveyard exile -> ([ExileFromGraveyard.filter exile], Foldable.toList (HowMany.quantity (ExileFromGraveyard.count exile)) <> [ExileFromGraveyard.each exile])
  -- The destinations the entering permanent may arrive attached to, the arm
  -- above's shape one zone over: a Filter over battlefield permanents, reported
  -- here although an entry replacement has no resolution whose slots it could
  -- name (Parun.Engine.Event.Core evaluates it under a bare Filter.contextFor).
  EntryRewrite.EntersAttachedTo filter_ -> ([filter_], [])
  EntryRewrite.Riot -> ([], [])
  EntryRewrite.ReadAhead -> ([], [])
  EntryRewrite.Unleash -> ([], [])
  EntryRewrite.Sunburst -> ([], [])
  EntryRewrite.ModularSunburst -> ([], [])
  EntryRewrite.Bloodthirst _ -> ([], [])
  EntryRewrite.Tribute _ -> ([], [])
  EntryRewrite.Compleated _ -> ([], [])
  EntryRewrite.EntersTapState _ -> ([], [])
  EntryRewrite.Prepared -> ([], [])
  EntryRewrite.EntersAttacking -> ([], [])
  -- The price's Filter, and the waiver's Quantities, asked at the entry as the
  -- WithCounters arm's are.
  EntryRewrite.OrTapped (OrTapped.MkOrTapped price unless_ counters) ->
    let waived = foldMap conditionQuantities unless_ <> foldMap (Map.elems . WithCounters.counters) counters
     in case price of
          EntryPrice.PayLife _ -> ([], waived)
          EntryPrice.Reveal filter_ -> ([filter_], waived)
          EntryPrice.Behold filter_ -> ([filter_], waived)
          EntryPrice.ReturnToHand filter_ -> ([filter_], waived)
          EntryPrice.PutExiledIntoGraveyard exiled -> ([ExiledToGraveyard.filter exiled], waived)
  -- The cap, a Quantity read at the entry as the WithCounters arm's is.
  EntryRewrite.PayAnyLife cap -> ([], Foldable.toList cap)
  EntryRewrite.EntersTransformed -> ([], [])
  -- The nested effects' reads are replacementRowEffects' answer rather than this
  -- one's, for the reason replacementRowReads' header gives.
  EntryRewrite.RunEffects _ _ -> ([], [])
  EntryRewrite.InOrder _ rewrites -> foldMap entryRewriteReads rewrites

-- What a TURN-UP rewrite reads. entryRewriteReads' two shapes and its discipline:
-- CR 702.37b's count is evaluated against the row's Context, and CR 303.4k's host
-- description is a Filter.
turnUpRewriteReads :: TurnUpRewrite.TurnUpRewrite ability effect -> ([Filter.Type.Filter Keyword.Type.Keyword], [Quantity.Type.Quantity])
turnUpRewriteReads rewrite = case rewrite of
  TurnUpRewrite.WithCounters counters -> ([], Map.elems (WithCounters.counters counters))
  TurnUpRewrite.MayAttachTo filter_ -> ([filter_], [])
  TurnUpRewrite.AsCopy asCopy -> asCopyReads asCopy
  TurnUpRewrite.ChoiceOf _ -> ([], [])

-- What a copy rewrite reads, on either event class: the eligible filter, its
-- amount, each clause's CR 707.9f condition and CR 707.9e counters, and a
-- domain's slot (CR 608.2h), as the IsBound atom reading the same slot. The
-- duration names no slot -- every arm an AsCopy states is one durationSlots
-- answers empty for.
asCopyReads :: AsCopy.AsCopy ability effect -> ([Filter.Type.Filter Keyword.Type.Keyword], [Quantity.Type.Quantity])
asCopyReads asCopy =
  let clause part = foldMap conditionQuantities (CopyClause.condition part) <> foldMap (Map.elems . WithCounters.counters) (CopyClause.counters part)
      domain = case AsCopy.among asCopy of
        CopyDomain.InSlot slot -> [Filter.Type.IsBound slot]
        CopyDomain.InZone _ -> []
        CopyDomain.InPile _ -> []
   in (AsCopy.eligible asCopy : domain, Maybe.maybeToList (AsCopy.amount asCopy) <> foldMap clause (AsCopy.clauses asCopy))

-- Every Quantity a Condition holds: both sides of a comparison, plus whatever a
-- disjunction or a conjunction nests (Parun.Types.Condition).
--
-- ONE enumeration, which Parun.CardSpec's conditionCounts and conditionFilters
-- both take from too. A Quantity carries card text on two axes -- the Filter of
-- every Count under it, and the Filter a CR 122.1b keyword counter hides under
-- its CounterKind -- so a traversal that reaches a Condition's Counts directly
-- reaches only the first (#2740).
conditionQuantities :: Condition.Type.Condition -> [Quantity.Type.Quantity]
conditionQuantities condition = case condition of
  Condition.Type.Compares c -> [Compares.measured c, Compares.threshold c]
  Condition.Type.Any conditions -> foldMap conditionQuantities conditions
  Condition.Type.All conditions -> foldMap conditionQuantities conditions
  Condition.Type.During _ -> []
  Condition.Type.IsNumber _ measured -> [measured]

-- What a DRAW rewrite reads. entryRewriteReads' discipline again, and the answer
-- is SYNTACTIC rather than per-reader: CR 400.11c keeps a spell or ability from
-- affecting a card outside the game, so no slot of any resolution can name one and
-- Event.eligible's own comment says Filter.IsBound answers nothing there -- but a
-- slot NAME in the row's own data is still an object the row refers to (CR
-- 609.7a), and declaring it is the safe direction for the capture.
drawRewriteReads :: DrawRewrite.DrawRewrite effect -> ([Filter.Type.Filter Keyword.Type.Keyword], [Quantity.Type.Quantity])
drawRewriteReads rewrite = case rewrite of
  DrawRewrite.GainLife _ -> ([], [])
  DrawRewrite.FromOutsideTheGame payload -> ([FromOutsideTheGame.filter payload], [])
  -- CR 702.52a's dredge carries a bare count: no Filter, and the N is the
  -- keyword's own rather than a Quantity a slot could name.
  DrawRewrite.Dredge _ -> ([], [])
  DrawRewrite.YouDraw -> ([], [])
  DrawRewrite.OthersMayPayLife _ -> ([], [])
  DrawRewrite.FromGraveyardOrLose filter_ _ -> ([filter_], [])
  DrawRewrite.RevealUntilChosenKind _ -> ([], [])
  DrawRewrite.DrawInstead _ -> ([], [])
  DrawRewrite.DiscardThenDrawOrMill -> ([], [])
  DrawRewrite.KeepOneOfTopThenDraw keep -> ([], Foldable.toList keep)
  DrawRewrite.RunEffects _ _ -> ([], [])

-- The slots a player effect's own Filters read (a Filter.IsBound), through
-- Parun.Engine.Children's walk: what slotsOf reports for Effect.AffectPlayers and
-- what Parun.Engine.Resolve.Arms.Objects.affectPlayers captures into the stored
-- row, replacementRowSlots' posture (Vexing Shusher's "target spell"). A
-- spend-as-though clause's Filters too, which the player walk passes whole: Grell
-- Philosopher's "those abilities" is IsBound Binding.thisAbility.
playerEffectFilterSlots :: PlayerEffect.Type.PlayerEffect -> Map.Map SlotName.SlotName SlotArity.SlotArity
playerEffectFilterSlots =
  let filters :: Filter.Type.Filter Keyword.Type.Keyword -> Functor.Const [Map.Map SlotName.SlotName SlotArity.SlotArity] (Filter.Type.Filter Keyword.Type.Keyword)
      filters = Functor.Const . pure . filterSlotsOf
      spending = Children.spendManaAsThoughChildren Children.manaLeaves {Children.manaCriterion = filters}
   in joinSlots . Functor.getConst . Children.playerEffectChildren Children.playerEffectLeaves {Children.playerFilter = filters, Children.playerSpending = spending}

-- replacementRowReads as a slot map. Arity One for every FILTER read, a
-- Filter.IsBound being a membership test rather than a target slot; the QUANTITY
-- half is quantitySlots' answer, so a Quantity.InSlot reports SlotArity.Amount --
-- CR 614.1c's WithCounters, CR 702.37b's and DrawRewrite.KeepOneOfTopThenDraw's
-- count can carry one, as can a damage Scale's AddMore. The two capture sites take Map.keysSet, so the arity reaches only slotsOf's
-- Replace arm.
replacementRowSlots :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Map.Map SlotName.SlotName SlotArity.SlotArity
replacementRowSlots re =
  let (filters, quantities) = replacementRowReads re
      nested = Map.withoutKeys (joinSlots (fmap slotsOf (replacementRowEffects re))) (replacedEventSlots re)
   in joinSlots (fmap filterSlotsOf filters <> fmap quantitySlots quantities <> [nested] <> fmap relationSlots (relationsOf re))

-- The reserved slots the REPLACED event binds for a row's nested effects,
-- riderSlotsOf's exemption one carrier over: they are no read of the installing
-- resolution. Parun.Engine.Resolve.Effect.runDamageRewriteEffect publishes a
-- damage row's amount under Binding.eventAmount, Soul Echo's "for each 1 damage
-- ... remove an echo counter"; Parun.AbilitySlotLintSpec's "no dangling
-- triggered-ability slot" fails without it. Every other row exempts nothing, so
-- its reads stay declared.
replacedEventSlots :: ReplacementEffect.ReplacementEffect card ability effect -> Set.Set SlotName.SlotName
replacedEventSlots re = case re of
  ReplacementEffect.DamageR _ -> Set.singleton Binding.eventAmount
  _ -> Set.empty

-- The slot a ControllerRelation.InSlot names, at arity Many: the install bakes
-- every player the slot holds (Parun.Engine.Resolve.Arms.Objects's Effect.Replace arm).
relationSlots :: ControllerRelation.ControllerRelation -> Map.Map SlotName.SlotName SlotArity.SlotArity
relationSlots rel = case rel of
  ControllerRelation.InSlot slot -> Map.singleton slot SlotArity.Many
  ControllerRelation.Related _ -> Map.empty
  ControllerRelation.NamedBySource _ -> Map.empty
  ControllerRelation.Among _ -> Map.empty
  ControllerRelation.Neighbor _ _ -> Map.empty

-- Every ControllerRelation one row's pattern carries.
relationsOf :: ReplacementEffect.ReplacementEffect card ability effect -> [ControllerRelation.ControllerRelation]
relationsOf = Functor.getConst . overRelations (Functor.Const . pure)

-- CR 614.1: every ControllerRelation one row's pattern carries, as a traversal,
-- so the read above and the install's bake cannot disagree about where they sit.
--
-- No wildcard, replacementRowReads' discipline: an arm whose pattern comes to
-- carry a relation must answer here, or an InSlot in it is never baked and admits
-- nobody.
overRelations :: (Applicative f) => (ControllerRelation.ControllerRelation -> f ControllerRelation.ControllerRelation) -> ReplacementEffect.ReplacementEffect card ability effect -> f (ReplacementEffect.ReplacementEffect card ability effect)
overRelations f re =
  let overSubject subject = case subject of
        CounterSubject.ByPlayer rel -> CounterSubject.ByPlayer <$> f rel
        CounterSubject.ByEffect _ -> pure subject
        CounterSubject.ByAnything -> pure subject
   in case re of
        ReplacementEffect.ZoneChangeR r ->
          let pat = ZoneChangeR.matching r
           in (\w -> ReplacementEffect.ZoneChangeR r {ZoneChangeR.matching = pat {ZoneChangePattern.whoseObject = w}}) <$> f (ZoneChangePattern.whoseObject pat)
        ReplacementEffect.CounterR r ->
          let pat = CounterR.matching r
           in (\subject whose onWho -> ReplacementEffect.CounterR r {CounterR.matching = pat {CounterPattern.subject = subject, CounterPattern.whose = whose, CounterPattern.onWho = onWho}})
                <$> overSubject (CounterPattern.subject pat)
                <*> f (CounterPattern.whose pat)
                <*> traverse f (CounterPattern.onWho pat)
        ReplacementEffect.TokenR r ->
          let pat = TokenR.matching r
           in (\by w -> ReplacementEffect.TokenR r {TokenR.matching = pat {TokenPattern.creator = by, TokenPattern.whose = w}}) <$> f (TokenPattern.creator pat) <*> f (TokenPattern.whose pat)
        ReplacementEffect.LifeLossR r ->
          let pat = LifeLossR.matching r
           in (\w -> ReplacementEffect.LifeLossR r {LifeLossR.matching = pat {LifeLossPattern.whose = w}}) <$> f (LifeLossPattern.whose pat)
        ReplacementEffect.LifeGainR r -> (\w -> ReplacementEffect.LifeGainR r {LifeGainR.whose = w}) <$> f (LifeGainR.whose r)
        -- CR 109.5's relation rides the Filter (Filter.HeldBy Holder.Controller), EntryR's answer.
        ReplacementEffect.CounterLossR _ -> pure re
        ReplacementEffect.DrawR r -> (\w -> ReplacementEffect.DrawR r {DrawR.whose = w}) <$> f (DrawR.whose r)
        ReplacementEffect.DrawCountR r -> (\w -> ReplacementEffect.DrawCountR r {DrawCountR.whose = w}) <$> f (DrawCountR.whose r)
        ReplacementEffect.InstructionR r -> (\w -> ReplacementEffect.InstructionR r {InstructionR.whose = w}) <$> f (InstructionR.whose r)
        ReplacementEffect.DieRollR r -> (\w -> ReplacementEffect.DieRollR r {DieRollR.whose = w}) <$> f (DieRollR.whose r)
        ReplacementEffect.PerformerR _ -> pure re
        ReplacementEffect.ManaR _ -> pure re
        ReplacementEffect.GameLossR r -> (\w -> ReplacementEffect.GameLossR r {GameLossR.whose = w}) <$> f (GameLossR.whose r)
        ReplacementEffect.CounteringR r -> (\w -> ReplacementEffect.CounteringR r {CounteringR.whose = w}) <$> f (CounteringR.whose r)
        ReplacementEffect.PlaneswalkR r -> (\w -> ReplacementEffect.PlaneswalkR r {PlaneswalkR.whose = w}) <$> f (PlaneswalkR.whose r)
        ReplacementEffect.PhaseR r -> (\w -> ReplacementEffect.PhaseR r {PhaseR.phases = (PhaseR.phases r) {PhasePattern.whosePhase = w}}) <$> f (PhasePattern.whosePhase (PhaseR.phases r))
        -- The player half of the recipient (CR 120.3a); the object half rides a Filter.
        ReplacementEffect.DamageR r ->
          let pat = DamageR.matching r
           in (\w -> ReplacementEffect.DamageR r {DamageR.matching = pat {DamagePattern.whoRecipient = w}}) <$> traverse f (DamagePattern.whoRecipient pat)
        -- CR 109.5's relation rides EntryR's Filter (Filter.HeldBy Holder.Controller); the
        -- other four name no player at all.
        ReplacementEffect.EntryR _ -> pure re
        ReplacementEffect.DestructionR _ -> pure re
        ReplacementEffect.TurnUpR _ -> pure re
        ReplacementEffect.AttachR _ -> pure re
        ReplacementEffect.TransformR _ -> pure re
        ReplacementEffect.SetInMotionR _ -> pure re
        ReplacementEffect.UntapR _ -> pure re

-- The card-authored EFFECT PROGRAMS one waiting row carries: CR 614.1c's "as
-- [this permanent] enters, [do something]", CR 614.1a's "instead [do something]"
-- (Kill-Suit Cultist), and CR 615.5's additional effect on a DamageR.
--
-- Declared apart from replacementRowReads beside it because what a nested effect
-- reads is not a Filter or a Quantity but a whole effect's worth of reads --
-- slotsOf's answer -- and the three consumers that ask what a row reads
-- (replacementRowSlots above, slotsAreExhaustive and hasRead below) each want it
-- through their own recursion rather than flattened.
--
-- No wildcard, replacementRowReads' discipline: an arm that comes to nest a
-- program must answer here rather than have its reads go undeclared. The two
-- rewrite types are asked through exhaustive helpers below for the same reason.
--
-- Proved by Synthetic Proxy Strike's scenario under data/scenarios/
-- damage-replacement/, whose nested Destroy reads a slot its DamageR pattern
-- does not name: dropping this answer leaves that slot unannounced at cast (CR
-- 601.2c) and uncaptured at install (CR 609.7a).
replacementRowEffects :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
replacementRowEffects re = case re of
  ReplacementEffect.EntryR (EntryR.MkEntryR _ rewrite) -> entryRewriteEffects rewrite
  -- CR 615.5's rider and CR 614.1a's instead-effects both, and in that order:
  -- the rider is the card's own field beside the rewrite.
  ReplacementEffect.DamageR (DamageR.MkDamageR _ rewrite riders _ _) -> Foldable.toList riders <> damageRewriteEffects rewrite
  -- CR 603.11's linked trigger resolves as its own ability, entryRewriteEffects'
  -- reason for AsCopy's. A redirect's riders (CR 614.6) are printed only on
  -- static abilities in data/cards/, which no resolution installs.
  ReplacementEffect.ZoneChangeR _ -> []
  -- CR 614.1a's instead-effects (Crackling Emergence).
  ReplacementEffect.DestructionR (DestructionR.MkDestructionR _ rewrite) -> case rewrite of
    DestructionRewrite.RunEffects effects -> Foldable.toList effects
    DestructionRewrite.Regenerate rider -> Foldable.toList rider
    DestructionRewrite.RemoveShieldCounter -> []
    DestructionRewrite.UmbraArmor -> []
    DestructionRewrite.Heal _ -> []
  ReplacementEffect.CounterR _ -> []
  ReplacementEffect.TokenR _ -> []
  ReplacementEffect.TurnUpR _ -> []
  ReplacementEffect.AttachR _ -> []
  -- CR 701.27i's "as [this permanent] transforms, [do something]".
  ReplacementEffect.TransformR (TransformR.MkTransformR _ (TransformRewrite.RunEffects effects)) -> Foldable.toList effects
  ReplacementEffect.TransformR (TransformR.MkTransformR _ (TransformRewrite.ChoosePlayer _)) -> []
  ReplacementEffect.SetInMotionR _ -> []
  -- CR 614.1a's instead-effects (Edge of Malacol).
  ReplacementEffect.UntapR (UntapR.MkUntapR _ _ rewrite) -> case rewrite of
    UntapRewrite.RunEffects effects -> Foldable.toList effects
    UntapRewrite.RemoveStunCounter -> []
    UntapRewrite.RemoveCounterToUntap _ -> []
  ReplacementEffect.LifeLossR _ -> []
  ReplacementEffect.LifeGainR _ -> []
  ReplacementEffect.CounterLossR _ -> []
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.RunEffects _ effects)) -> Foldable.toList effects
  ReplacementEffect.DrawR _ -> []
  ReplacementEffect.DrawCountR _ -> []
  ReplacementEffect.InstructionR _ -> []
  ReplacementEffect.DieRollR _ -> []
  ReplacementEffect.PerformerR _ -> []
  ReplacementEffect.ManaR _ -> []
  -- CR 614.1a's "instead [do something]" for a loss of the game (Lich's Mirror).
  ReplacementEffect.GameLossR (GameLossR.MkGameLossR _ effects) -> Foldable.toList effects
  -- CR 614.1a's "instead [do something]" for a countering (Guile).
  ReplacementEffect.CounteringR (CounteringR.MkCounteringR _ effects) -> Foldable.toList effects
  ReplacementEffect.PlaneswalkR r -> (case PlaneswalkR.rewrite r of PlaneswalkRewrite.ArrangeTopTwo -> []; PlaneswalkRewrite.RunEffects effects -> Foldable.toList effects)
  -- CR 614.10b's action after a skip (Time Vault).
  ReplacementEffect.PhaseR r -> (case PhaseR.rewrite r of PhaseRewrite.Skip -> []; PhaseRewrite.MaySkipFor effects -> Foldable.toList effects)

-- The filters a choice of a quality reads (Children.chosenQualityChildren).
chosenQualityReads :: ChosenQuality.ChosenQuality Keyword.Type.Keyword -> [Filter.Type.Filter Keyword.Type.Keyword]
chosenQualityReads = Functor.getConst . Children.chosenQualityChildren (const (Functor.Const [])) (const (Functor.Const [])) (\filter_ -> Functor.Const [filter_])

-- The program an ENTRY rewrite runs. entryRewriteReads' discipline: no wildcard,
-- so a second arm that nests one is asked here rather than losing its reads.
entryRewriteEffects :: EntryRewrite.EntryRewrite (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
entryRewriteEffects rewrite = case rewrite of
  EntryRewrite.RunEffects _ effects -> Foldable.toList effects
  -- CR 707.9g's linked trigger is not run by the rewrite: it resolves as its own
  -- ability, under the bindings Parun.Engine.Event.Copy.becomeCopyAs stamps on it, so
  -- nothing it reads is the row's to capture.
  EntryRewrite.AsCopy _ -> []
  EntryRewrite.ChoiceOf _ -> []
  EntryRewrite.ChoiceByCoinFlip _ -> []
  EntryRewrite.ChooseQuality {} -> []
  EntryRewrite.ChoosePlayer {} -> []
  EntryRewrite.ChooseCardNames _ -> []
  EntryRewrite.WithCounters _ -> []
  EntryRewrite.ChoiceOfCounters _ -> []
  EntryRewrite.WithCounterOfEachKind _ -> []
  EntryRewrite.EntersWith _ -> []
  EntryRewrite.UnderControlOf _ -> []
  EntryRewrite.ActOnPermanents _ -> []
  EntryRewrite.PayToEnter _ -> []
  EntryRewrite.RevealAnyNumber _ -> []
  EntryRewrite.ExileFromGraveyard _ -> []
  EntryRewrite.EntersAttachedTo _ -> []
  EntryRewrite.Riot -> []
  EntryRewrite.ReadAhead -> []
  EntryRewrite.Unleash -> []
  EntryRewrite.Sunburst -> []
  EntryRewrite.ModularSunburst -> []
  EntryRewrite.Bloodthirst _ -> []
  EntryRewrite.Tribute _ -> []
  EntryRewrite.Compleated _ -> []
  EntryRewrite.EntersTapState _ -> []
  EntryRewrite.Prepared -> []
  EntryRewrite.EntersAttacking -> []
  EntryRewrite.OrTapped _ -> []
  EntryRewrite.PayAnyLife _ -> []
  EntryRewrite.EntersTransformed -> []
  EntryRewrite.InOrder _ rewrites -> foldMap entryRewriteEffects rewrites

-- The program a DAMAGE rewrite runs. entryRewriteEffects' twin, and its
-- discipline: no wildcard.
damageRewriteEffects :: DamageRewrite.DamageRewrite (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
damageRewriteEffects rewrite = case rewrite of
  DamageRewrite.RunEffects effects ifCant -> Foldable.toList (effects <> ifCant)
  DamageRewrite.PreventAll -> []
  DamageRewrite.PreventRemovingShieldCounter -> []
  DamageRewrite.PreventRemovingCounters _ -> []
  DamageRewrite.PreventNext _ -> []
  DamageRewrite.PreventAllBut _ -> []
  DamageRewrite.PreventUpTo _ _ -> []
  DamageRewrite.PreventHalf _ -> []
  DamageRewrite.Scale _ -> []
  DamageRewrite.Redirect _ -> []
  DamageRewrite.RedirectNext _ _ -> []
  DamageRewrite.RedirectMatching _ -> []
  DamageRewrite.TurnFaceUp -> []
  DamageRewrite.AlsoToSourceController -> []
  DamageRewrite.HealSourceFirst -> []

-- What a damage REWRITE reads, entryRewriteReads' twin: CR 614.9's printed
-- destination, a Filter, and CR 702.64a's ceiling, a Quantity read against the
-- row's Context as each event applies (Parun.Engine.Event's PreventUpTo arm).
-- No wildcard, replacementRowSlots' discipline: a later rewrite describing
-- something must answer here rather than have its slot reads go undeclared.
tokenPlusReads :: TokenPlus.TokenPlus card -> [Filter.Type.Filter Keyword.Type.Keyword]
tokenPlusReads plus = case plus of
  TokenPlus.One _ -> []
  TokenPlus.ThatMany _ -> []
  TokenPlus.Instead _ -> []
  TokenPlus.InsteadCopies copied -> [copied]

damageRewriteReads :: DamageRewrite.DamageRewrite (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> ([Filter.Type.Filter Keyword.Type.Keyword], [Quantity.Type.Quantity])
damageRewriteReads rewrite = case rewrite of
  DamageRewrite.RedirectMatching f -> ([f], [])
  DamageRewrite.Redirect _ -> ([], [])
  DamageRewrite.RedirectNext _ _ -> ([], [])
  DamageRewrite.PreventAll -> ([], [])
  DamageRewrite.PreventRemovingShieldCounter -> ([], [])
  DamageRewrite.PreventRemovingCounters _ -> ([], [])
  DamageRewrite.PreventNext _ -> ([], [])
  DamageRewrite.PreventAllBut _ -> ([], [])
  DamageRewrite.PreventUpTo _ quantity -> ([], [quantity])
  DamageRewrite.PreventHalf _ -> ([], [])
  -- Taii Wakeen, Perfect Shot's "plus X".
  DamageRewrite.Scale (Scaling.AddMore quantity) -> ([], [quantity])
  DamageRewrite.Scale (Scaling.Multiply _) -> ([], [])
  DamageRewrite.Scale (Scaling.Subtract _) -> ([], [])
  DamageRewrite.Scale Scaling.Halve -> ([], [])
  DamageRewrite.Scale (Scaling.Exactly quantity) -> ([], [quantity])
  -- The nested effects are replacementRowEffects' answer above, not a read of
  -- the rewrite's own.
  DamageRewrite.RunEffects _ _ -> ([], [])
  DamageRewrite.TurnFaceUp -> ([], [])
  DamageRewrite.AlsoToSourceController -> ([], [])
  DamageRewrite.HealSourceFirst -> ([], [])

-- One Filter's slot reads, each at the arity its atom reads it with
-- (BoundSlots.slotArities): Many for an atom taking the whole set, which since
-- Binding.objectsBySlot is every target of a multi-target slot at resolution too.
filterSlotsOf :: Filter.Type.Filter Keyword.Type.Keyword -> Map.Map SlotName.SlotName SlotArity.SlotArity
filterSlotsOf = BoundSlots.slotArities

-- filterSlotsOf over a damage shield's described recipient, less IsTarget's
-- Binding.announcedTargets: the damage event frames that one with the targets
-- of the spell or ability causing it (DamageEvent.causeTargets), not this
-- resolution.
damageRecipientSlotsOf :: Maybe (Filter.Type.Filter Keyword.Type.Keyword) -> Map.Map SlotName.SlotName SlotArity.SlotArity
damageRecipientSlotsOf = foldMap (Map.delete Binding.announcedTargets . filterSlotsOf)

-- filterSlotsOf over a per-quality bound's Filter, and quantitySlots over its
-- tally's members Count: every card type names no slot.
onePerSlotsOf :: OnePer.OnePer -> Map.Map SlotName.SlotName SlotArity.SlotArity
onePerSlotsOf per = case per of
  OnePer.ColorAmong among -> filterSlotsOf among
  OnePer.Owner -> Map.empty
  OnePer.CardType among -> foldMap (\(KeywordTally.MkKeywordTally within filter_) -> quantitySlots (Quantity.Type.Count (Count.Type.MkCount within filter_ Aggregation.Members))) among

-- filterSlotsOf over a sweep's optional Filter: none names no slot.
maybeFilterSlots :: Maybe (Filter.Type.Filter Keyword.Type.Keyword) -> Map.Map SlotName.SlotName SlotArity.SlotArity
maybeFilterSlots = maybe Map.empty filterSlotsOf

-- A CR 615.5 rider's slot reads, less the reserved amount and source slots that
-- Parun.Engine.Resolve.Effect.runPreventionRider binds as the rider runs.
riderSlotsOf :: Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Map.Map SlotName.SlotName SlotArity.SlotArity
riderSlotsOf rider =
  Map.withoutKeys
    (joinSlots (fmap slotsOf (Foldable.toList rider)))
    (Set.fromList [Binding.eventAmount, Binding.offeredDamage, Binding.preventedDamageSource])

-- CR 603.3b: is slotsOf's answer the WHOLE of what applying this effect reads off
-- the resolving object's bindings? A classification of effect SHAPE, never of
-- which effect it is; Engine.orderInert may elide CR 603.3b's ordering prompt
-- only for an ability that reads nothing.
--
-- Four ways this and slotsOf come apart, one per False or guard below:
-- ArmDelayedTrigger captures what the ability it arms reads (CR 603.7c); a Duration
-- slotsOf's arm drops can still name a slot (CR 611.2b); a PlayerRef nested in a
-- Quantity is Quantity.slotsAreExhaustive's half; CR 726.2's ControllerOfSource
-- reads the trigger-source slot, which is not a target.
--
-- The Quantities nested in this effect's ObjectRefs are taken from
-- effectObjectRefs here rather than arm by arm, so no arm of the case below
-- names a ref.
slotsAreExhaustive :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
slotsAreExhaustive effect = Foldable.all (Foldable.all Quantity.slotsAreExhaustive . objectRefQuantities) (effectObjectRefs effect) && ownSlotsAreExhaustive effect

-- CR 603.7c: the slots an effect reads past slotsOf's answer, or Nothing where
-- they cannot be told. An ArmDelayedTrigger's are the whole of what the ability it
-- arms reads -- its condition, its effects and how long it waits -- given
-- `delayed`, the declarations its name means (Binding.delayedAsRead). ONE LEVEL,
-- EffectZone's reason: an ability that arms another in turn is Nothing.
-- The condition's and the wait's reads are a FENCE: no pool ability armed by a
-- dies trigger names the card in either.
deferredSlots :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Maybe (Set.Set SlotName.SlotName)
deferredSlots delayed effect = case effect of
  Effect.ArmDelayedTrigger arm -> do
    armed <- Foldable.asum [Game.carriedDelayedAbility arm, Map.lookup (ArmDelayedTrigger.name arm) delayed]
    Monad.guard (Foldable.all slotsAreExhaustive (Modal.Engine.allEffects (TriggeredAbility.modal armed)))
    Monad.guard (Foldable.all durationSlotsAreExhaustive (ArmDelayedTrigger.duration arm))
    pure . Set.unions $
      [ Map.keysSet (triggeredAbilitySlots armed),
        triggerConditionSlots (TriggeredAbility.condition armed),
        foldMap (Map.keysSet . durationSlots) (ArmDelayedTrigger.duration arm)
      ]
  _ -> if slotsAreExhaustive effect then Just Set.empty else Nothing

-- Every slot a trigger condition reads: outright, through a Filter, a state
-- trigger's Condition or a player reference, nested conditions' included.
-- Parun.CardSpec's walk of this name is the outright, singular half alone.
triggerConditionSlots :: TriggerCondition.TriggerCondition -> Set.Set SlotName.SlotName
triggerConditionSlots =
  Functor.getConst
    . Children.triggerConditionChildren
      Children.triggerLeaves
        { Children.triggerFilter = Functor.Const . Map.keysSet . filterSlotsOf,
          Children.triggerNested = Functor.Const . triggerConditionSlots,
          Children.triggerState = Functor.Const . Map.keysSet . conditionSlots,
          Children.triggerSlot = Functor.Const . Set.singleton,
          Children.triggerPlayer = Functor.Const . Map.keysSet . playerRefSlots,
          Children.triggerTurn = \turn -> Functor.Const $ case turn of
            TurnScope.PlayersTurn ref -> Map.keysSet (playerRefSlots ref)
            TurnScope.FirstTurnOfGame -> Set.empty
        }

-- slotsAreExhaustive's half that is not an ObjectRef's: this opcode's own
-- fields, and its nested effects through the recursion back into it.
--
-- No wildcard: a new opcode must answer here as well as in slotsOf. The `{}`
-- arms answer a constant, so a new FIELD on one is not forced.
-- Exhaustive, not over Parun.Engine.Children: a classification, every arm judged by someone reading it.
ownSlotsAreExhaustive :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
ownSlotsAreExhaustive effect = case effect of
  Effect.DealDamage (DealDamage.MkDealDamage parts _ _ _ _ _ _ _) -> Foldable.all (Quantity.slotsAreExhaustive . DamagePart.quantity) parts
  Effect.Fight {} -> True
  Effect.ModifyTarget (ModifyTarget.MkModifyTarget duration modification _ _) ->
    durationSlotsAreExhaustive duration
      && Foldable.all Quantity.slotsAreExhaustive (Projection.quantitiesOf modification)
  Effect.ChangeText x -> durationSlotsAreExhaustive (ChangeText.duration x)
  Effect.AddMana _ -> True
  Effect.Firebend _ -> True
  Effect.ActivateManaAbilities _ -> True
  Effect.MoveMana _ -> True
  -- The COUNT's own nested reads. The filter's are exhaustive by construction:
  -- slotsOf reports them through BoundSlots.boundSlots, the one walk that enumerates
  -- what a Filter reads, and no Filter atom carries a Quantity for
  -- Quantity.slotsAreExhaustive to be about.
  Effect.Search (Search.MkSearch _ _ _ _ quantity _ _ _ _ counters _ _ _ _ _ _ _ _ portion _ total _) -> Foldable.all Quantity.slotsAreExhaustive (Maybe.maybeToList quantity <> searchPortionQuantities portion <> Map.elems counters <> totalCapQuantities total)
  Effect.ExileAllGraveyards -> True
  Effect.Proliferate _ -> True
  Effect.Rethrow -> True
  Effect.RerollStoredResults _ -> True
  Effect.ChooseCardName _ -> True
  Effect.ChooseQuality _ -> True
  Effect.FromOutsideTheGame _ -> True
  Effect.ExileThisSpell -> True
  Effect.Bolster (Bolster.MkBolster quantity _) -> Quantity.slotsAreExhaustive quantity
  Effect.Adapt quantity -> Quantity.slotsAreExhaustive quantity
  Effect.Amass (Amass.Type.MkAmass _ quantity _ _) -> Quantity.slotsAreExhaustive quantity
  Effect.Blight (Blight.Type.MkBlight _ quantity _) -> Quantity.slotsAreExhaustive quantity
  Effect.Earthbend (Earthbend.MkEarthbend quantity _) -> Quantity.slotsAreExhaustive quantity
  Effect.Airbend {} -> True
  Effect.Assimilate {} -> True
  Effect.TemptWithTheRing -> True
  Effect.OpenAttraction -> True
  Effect.RollToVisit -> True
  Effect.Planeswalk {} -> True
  Effect.ChaosEnsues {} -> True
  Effect.RollPlanarDie -> True
  Effect.Abandon -> True
  Effect.SetInMotion _ -> True
  Effect.ClaimPrize -> True
  Effect.Forage -> True
  Effect.Populate _ -> True
  Effect.TimeTravel -> True
  Effect.Recruit -> True
  Effect.Discover (Discover.MkDiscover _ quantity _) -> Quantity.slotsAreExhaustive quantity
  Effect.Learn -> True
  Effect.Cloak {} -> True
  Effect.ManifestDread (ManifestDread.Type.MkManifestDread _ quantity _) -> Quantity.slotsAreExhaustive quantity
  Effect.Venture {} -> True
  Effect.ExileHandThenDraw -> True
  Effect.Note (NoteKind.Number quantity _) -> Quantity.slotsAreExhaustive quantity
  Effect.Note NoteKind.ManaSpent -> True
  Effect.PlayerSacrifices (PlayerSacrifices.MkPlayerSacrifices _ _ _ _ quantity _ _ _) -> Quantity.slotsAreExhaustive quantity
  Effect.Vote {} -> True
  Effect.Bid bid -> Quantity.slotsAreExhaustive (Bid.opening bid)
  Effect.RestartGame _ -> True
  Effect.ControlPlayerNext _ -> True
  Effect.ControlPlayerThisResolution _ -> True
  Effect.Destroy {} -> True
  Effect.Sacrifice _ -> True
  Effect.TurnFaceDown _ -> True
  Effect.TurnFaceUp _ -> True
  Effect.RemoveFromCombat _ -> True
  Effect.BlockAttacker _ -> True
  Effect.ReselectAttack _ -> True
  Effect.JoinAttack _ -> True
  Effect.BecomesBlocked _ -> True
  Effect.SwitchBlockers _ -> True
  Effect.ExchangeBlocks _ -> True
  -- The entry rider nests a Quantity of its own, CR 122.6's count per kind; the
  -- ref's is effectObjectRefs' above.
  Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ placement _ _) -> Foldable.all Quantity.slotsAreExhaustive (riderQuantities riders <> placementQuantities placement)
  Effect.Draw (Draw.MkDraw _ quantity _ _ _ _) -> Quantity.slotsAreExhaustive quantity
  Effect.Mill (Mill.MkMill _ quantity _ _) -> Quantity.slotsAreExhaustive quantity
  Effect.Reveal {} -> True
  Effect.LookAt {} -> True
  Effect.Guess {} -> True
  Effect.Scry (PlayerQuantity.MkPlayerQuantity _ quantity) -> Quantity.slotsAreExhaustive quantity
  Effect.Surveil (Surveil.MkSurveil _ quantity _) -> Quantity.slotsAreExhaustive quantity
  Effect.Fateseal (PlayerQuantity.MkPlayerQuantity _ quantity) -> Quantity.slotsAreExhaustive quantity
  Effect.Clash {} -> True
  Effect.AsYouCascade {} -> True
  Effect.Explore {} -> True
  Effect.Assemble {} -> True
  Effect.Reassemble {} -> True
  Effect.Crank -> True
  Effect.Arrange {} -> True
  Effect.Connive (Connive.MkConnive quantity _) -> Quantity.slotsAreExhaustive quantity
  Effect.Discard subject -> case subject of
    Discard.Counted (CountedDiscard.MkCountedDiscard _ quantity _ _) -> Quantity.slotsAreExhaustive quantity
    Discard.These {} -> True
    Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard _ (AnyNumberMatching.MkAnyNumberMatching _ atMost) _) -> Foldable.all Quantity.slotsAreExhaustive atMost
  Effect.LoseLife (LifeLoss.MkLifeLoss _ quantity _ _) -> Quantity.slotsAreExhaustive quantity
  Effect.GainLife (PlayerQuantity.MkPlayerQuantity _ quantity) -> Quantity.slotsAreExhaustive quantity
  Effect.ExchangeLifeTotals _ -> True
  Effect.ExchangeValues x -> durationSlotsAreExhaustive (ExchangeValues.duration x)
  Effect.ExchangeZones {} -> True
  Effect.ExchangeCardZones {} -> True
  Effect.SetLifeTotal (PlayerQuantity.MkPlayerQuantity _ quantity) -> Quantity.slotsAreExhaustive quantity
  Effect.LoseGame {} -> True
  Effect.WinGame {} -> True
  Effect.DrawGame {} -> True
  Effect.ReverseTurnOrder {} -> True
  Effect.RedistributeLifeTotals -> True
  Effect.IncreaseSpeed (PlayerQuantity.MkPlayerQuantity _ quantity) -> Quantity.slotsAreExhaustive quantity
  Effect.DecreaseSpeed d -> Quantity.slotsAreExhaustive (SpeedDecrease.quantity d)
  -- CR 111.1's token is minted with empty bindings, so its card is literal text
  -- but for the printed P/T box, which CR 111.3 has the creating effect define.
  -- Its entry riders are not either: CR 122.6's count per kind is the effect
  -- speaking, read in the resolution's own slots.
  Effect.Create create -> Foldable.all Quantity.slotsAreExhaustive (createQuantities create)
  -- Every WRITTEN candidate is literal text THROUGHOUT, unlike Create's token
  -- above: nothing bakes a conjured card's printed box, so
  -- Parun.Engine.Resolve.Effect hands the one it picks to Event.conjure exactly
  -- as written, and a DUPLICATE reads its card off the board rather than out of
  -- the opcode. The COUNT is the effect speaking, read in the resolution's own
  -- slots -- CreateCopy's arm below reads its own ref the same way, which is to
  -- say not at all.
  Effect.Conjure conjure -> Foldable.all Quantity.slotsAreExhaustive (conjureQuantities conjure)
  Effect.CreateCopy (CreateCopy.MkCreateCopy quantity original riders _ exceptions _ _ _) -> Foldable.all Quantity.slotsAreExhaustive (quantity : riderQuantities riders <> originalQuantities original <> copyExceptionQuantities exceptions)
  Effect.BecomeCopy (BecomeCopy.MkBecomeCopy original _ duration exceptions _) -> Foldable.all durationSlotsAreExhaustive duration && Foldable.all Quantity.slotsAreExhaustive (originalQuantities original <> copyExceptionQuantities exceptions)
  Effect.CopyStackObject (CopyStackObject.MkCopyStackObject _ _ quantity _ exceptions _ _) -> Foldable.all Quantity.slotsAreExhaustive (quantity : copyExceptionQuantities exceptions)
  Effect.SetX (SetX.MkSetX value _) -> Foldable.all Quantity.slotsAreExhaustive (NewX.quantities value)
  -- The ReplacementEffect's own reads are replacementRowReads', and slotsOf
  -- reports them through replacementRowSlots: its Filters name no target slot, and
  -- the Quantities a counter rewrite counts with are asked here. The effects a
  -- rewrite or a CR 615.5 rider nests are asked through their own recursion, the
  -- posture the three prevention opcodes below take with their riders.
  Effect.Replace (Replace.MkReplace duration _ _ condition re) ->
    durationSlotsAreExhaustive duration
      && Foldable.all conditionSlotsAreExhaustive condition
      && Foldable.all Quantity.slotsAreExhaustive (snd (replacementRowReads re))
      && Foldable.all slotsAreExhaustive (replacementRowEffects re)
  Effect.SkipPhase (SkipPhase.MkSkipPhase _ _ _ duration count) -> durationSlotsAreExhaustive duration && Quantity.slotsAreExhaustive count
  Effect.LaterPayment (LaterPayment.MkLaterPayment duration _ effects) -> durationSlotsAreExhaustive duration && Foldable.all slotsAreExhaustive effects
  Effect.PreventNextDamage (PreventNextDamage.MkPreventNextDamage duration _ _ _ _ _ _ quantity rider) ->
    durationSlotsAreExhaustive duration && Quantity.slotsAreExhaustive quantity && Foldable.all slotsAreExhaustive rider
  Effect.PreventAllDamage (PreventAllDamage.MkPreventAllDamage duration _ _ _ _ _ _ _ rider _) ->
    durationSlotsAreExhaustive duration && Foldable.all slotsAreExhaustive rider
  Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance duration _ _ _ _ _ _ _ rider _) ->
    durationSlotsAreExhaustive duration && Foldable.all slotsAreExhaustive rider
  Effect.RedirectDamage (RedirectDamage.MkRedirectDamage duration _ amount _ _ _ _ _ _ _ _ _) -> durationSlotsAreExhaustive duration && Foldable.all Quantity.slotsAreExhaustive amount
  Effect.Counter {} -> True
  Effect.PutCounters put -> Foldable.all (Quantity.slotsAreExhaustive . PutCountersPart.quantity) (PutCounters.parts put)
  Effect.Divide divide -> Foldable.all Quantity.slotsAreExhaustive [Divide.quantity divide, Divide.fewest divide]
  -- No Quantity at all: CR 122.8 names neither a kind nor a count.
  Effect.PutCountersFrom {} -> True
  Effect.PutCounterOfEachKind {} -> True
  Effect.RemoveCounters (RemoveCounters.MkRemoveCounters _ quantity _ _) -> Quantity.slotsAreExhaustive quantity
  Effect.RemoveCountersAmong (RemoveCountersAmong.MkRemoveCountersAmong count _ _ _) -> Foldable.all Quantity.slotsAreExhaustive (RemovalCount.quantityOf count)
  -- The count the moved kinds may write. CR 122.5's GIVER carries the other one,
  -- through the ObjectRef it became when the first side was widened to a group,
  -- and it is effectObjectRefs' above -- an arm reading the kinds alone kept
  -- compiling (#2729).
  Effect.MoveCounters (MoveCounters.MkMoveCounters _ kinds _ _) -> Foldable.all Quantity.slotsAreExhaustive (MovedKinds.quantityOf kinds)
  Effect.GainPlayerCounters gain -> Foldable.all (Quantity.slotsAreExhaustive . PlayerCountersPart.quantity) (PlayerCounters.parts gain)
  Effect.RemovePlayerCounters removal -> Quantity.slotsAreExhaustive (RemovePlayerCounters.quantity removal)
  Effect.PayAny payload -> Foldable.all Quantity.slotsAreExhaustive (PayAny.upTo payload)
  Effect.ChooseNumber number -> Foldable.all Quantity.slotsAreExhaustive (ChooseNumber.upTo number)
  Effect.BindAmount payload -> Quantity.slotsAreExhaustive (BindAmount.quantity payload)
  Effect.BindPlayers {} -> True
  Effect.BindObjects {} -> True
  Effect.BindLeaders {} -> True
  Effect.Tap _ -> True
  Effect.Untap _ -> True
  Effect.Unattach _ -> True
  Effect.Detain _ -> True
  Effect.Goad _ -> True
  Effect.Pair _ -> True
  Effect.GrantLookAtExiled _ -> True
  Effect.MakePlotted _ -> True
  Effect.MakeForetold _ -> True
  Effect.MakeWarped _ -> True
  Effect.DoesNotUntapNext _ -> True
  Effect.ReturnDuringNextUntap _ -> True
  Effect.Transform _ -> True
  Effect.Convert _ -> True
  Effect.Flip _ -> True
  -- The combined face is interned with EMPTY bindings, CreateEmblem's reason, so
  -- its text is literal.
  Effect.Meld _ -> True
  Effect.PhaseOut _ -> True
  Effect.AddPhases _ -> True
  Effect.AddStep _ -> True
  Effect.EndTurn -> True
  Effect.EndCombatPhase -> True
  -- slotsOf's arm drops this Duration, so the slotless test is made here.
  Effect.GainControl (GainControl.MkGainControl duration _ _ _) ->
    Map.null (durationSlots duration) && durationSlotsAreExhaustive duration
  Effect.ExchangeControl _ -> True
  -- CR 603.7c: the armed ability inherits what it reads of this object's
  -- environment.
  Effect.ArmDelayedTrigger {} -> False
  -- GainControl's reason for the Duration.
  Effect.AffectPlayers (AffectPlayers.MkAffectPlayers duration _ playerEffect) ->
    Map.null (durationSlots duration) && durationSlotsAreExhaustive duration && Foldable.all Quantity.slotsAreExhaustive (PlayerEffect.resolutionQuantitiesIn playerEffect)
  -- slotsOf reports the Duration and a Matching class's Filter, RequireAttack's
  -- reading below.
  Effect.RequireBlock (RequireBlock.MkRequireBlock duration _ _ _) -> durationSlotsAreExhaustive duration
  Effect.Prohibit (Prohibit.MkProhibit _ duration _) -> durationSlotsAreExhaustive duration
  Effect.ForbidAttack (ForbidAttack.MkForbidAttack duration _ _) ->
    Map.null (durationSlots duration) && durationSlotsAreExhaustive duration
  -- slotsOf reports the Duration and the class's Filter, ModifyTarget's and
  -- Search's readings.
  Effect.RequireAttack (RequireAttack.MkRequireAttack duration _ _) -> durationSlotsAreExhaustive duration
  Effect.ForbidBeingBlocked (ForbidBeingBlocked.MkForbidBeingBlocked duration _ _ _) -> durationSlotsAreExhaustive duration
  Effect.WaiveRule (WaiveRule.MkWaiveRule duration _ _ while) -> durationSlotsAreExhaustive duration && Foldable.all conditionSlotsAreExhaustive while
  -- CR 114.2's emblem is minted with EMPTY bindings, so its card is literal text.
  Effect.CreateEmblem _ -> True
  Effect.BecomeMonarch (Crowned.MkCrowned _ MonarchTarget.TheController) -> True
  -- The one arm answering NO: CR 726.2 reads Binding.triggerSource.
  Effect.BecomeMonarch (Crowned.MkCrowned _ MonarchTarget.ControllerOfSource) -> False
  Effect.BecomeMonarch (Crowned.MkCrowned _ (MonarchTarget.InSlot _)) -> True
  Effect.TakeTheInitiative InitiativeTarget.TheController -> True
  -- CR 727.2 reads Binding.triggerSource, Effect.BecomeMonarch ControllerOfSource's answer.
  Effect.TakeTheInitiative InitiativeTarget.ControllerOfSource -> False
  Effect.Designate (Designate.MkDesignate _ _ value) -> Foldable.all Quantity.slotsAreExhaustive value
  Effect.SetClassLevel (SetClassLevel.MkSetClassLevel _ _) -> True
  Effect.Undesignate _ -> True
  Effect.SetHalfLocked (SetHalfLocked.MkSetHalfLocked {}) -> True
  Effect.CounterAndMark _ -> True
  Effect.BecomeProtector _ -> True
  Effect.Mentor _ -> True
  Effect.Exploit -> True
  Effect.GiveGift -> True
  Effect.ItBecomes _ -> True
  Effect.ExileHaunting (ExileHaunting.MkExileHaunting _ _) -> True
  Effect.Attach _ -> True
  Effect.AttachAsThoughCreature _ -> True
  Effect.AttachTarget (AttachTarget.MkAttachTarget _ _) -> True
  Effect.AttachTargetToEach (AttachTarget.MkAttachTarget _ _) -> True
  Effect.AttachBound (AttachBound.MkAttachBound _ _) -> True
  Effect.AttachAll (AttachAll.MkAttachAll _ _) -> True
  -- CR 730.1b: a DEFINITION, and the subgame reads no binding of the outer game.
  Effect.PlaySubgame _ -> True
  -- slotsOf reports the excluded players' slot and the narrowing Filter's.
  Effect.ChoosePlayer _ -> True
  -- PlaySubgame's answer: a definition reads no slot.
  Effect.ChooseGroup _ -> True
  Effect.ChoosePlayerAtRandom _ -> True
  Effect.ChooseDamageSource _ -> True
  Effect.ChooseCastSpell _ -> True
  Effect.ChoosePermanents choice -> Foldable.all Quantity.slotsAreExhaustive (chosenPermanentsQuantities (ChoosePermanents.permanents choice))
  Effect.RollDie rollDie -> Quantity.slotsAreExhaustive (RollDie.count rollDie) && Foldable.all Quantity.slotsAreExhaustive (RollDie.modifier rollDie)
  Effect.FlipCoin flipCoin -> case FlipCoin.count flipCoin of
    FlipCount.Coins coins -> Quantity.slotsAreExhaustive coins
    FlipCount.UntilLoss (FlipStop.AtLossOrCount coins) -> Quantity.slotsAreExhaustive coins
    FlipCount.UntilLoss {} -> True
  Effect.TakeExtraTurn takeExtraTurn -> Quantity.slotsAreExhaustive (TakeExtraTurn.count takeExtraTurn)
  Effect.ShuffleIntoLibrary {} -> True
  Effect.Ante {} -> True
  Effect.PutSticker putSticker -> Foldable.all Quantity.slotsAreExhaustive (PutSticker.ticketCap putSticker)
  Effect.SetOwner {} -> True
  Effect.ExchangeOwnership {} -> True
  Effect.Shuffle {} -> True
  Effect.OfferCast {} -> True
  Effect.OfferNamedCopy x -> Foldable.all Quantity.slotsAreExhaustive (namedCopyQuantities x)
  Effect.OfferNotedCopy {} -> True
  Effect.GrantPlayFromExile grant -> durationSlotsAreExhaustive (GrantPlayFromExile.duration grant) && Foldable.all conditionSlotsAreExhaustive (GrantPlayFromExile.condition grant)
  Effect.GrantCopyCast grant -> durationSlotsAreExhaustive (GrantCopyCast.duration grant) && Foldable.all conditionSlotsAreExhaustive (GrantCopyCast.recopy grant)
  -- PreventNextDamage's answer for the body, plus its own ref's: a PlayerRef
  -- nested in the DEPTH is one slotsOf cannot see.
  Effect.ForEach loop@(ForEach.MkForEach _ _ _ _ _ gate _ _) -> Foldable.all slotsAreExhaustive (Children.loopBodies loop) && Foldable.all (\g -> Foldable.all Quantity.slotsAreExhaustive (PayGate.perEach g) && Foldable.all Quantity.slotsAreExhaustive (foldMap Children.gateXQuantities (PayGate.x g))) gate
  Effect.ForEachNumber (ForEachNumber.MkForEachNumber upTo _ body gate _) -> Quantity.slotsAreExhaustive upTo && Foldable.all slotsAreExhaustive body && Foldable.all (\g -> Foldable.all Quantity.slotsAreExhaustive (PayGate.perEach g) && Foldable.all Quantity.slotsAreExhaustive (foldMap Children.gateXQuantities (PayGate.x g))) gate
  Effect.Repeat (Repeat.MkRepeat again body ifDone gate _ ifAgain payGate _) -> Foldable.all Quantity.slotsAreExhaustive (moreTimes again) && Foldable.all conditionSlotsAreExhaustive gate && Foldable.all slotsAreExhaustive (body <> ifDone <> ifAgain) && Foldable.all (\g -> Foldable.all Quantity.slotsAreExhaustive (PayGate.perEach g) && Foldable.all Quantity.slotsAreExhaustive (foldMap Children.gateXQuantities (PayGate.x g))) payGate
  Effect.RepeatIf (RepeatIf.MkRepeatIf process condition ifHolds _) -> conditionSlotsAreExhaustive condition && Foldable.all slotsAreExhaustive (process <> ifHolds)
  Effect.Heal _ -> True
  Effect.ChooseNewTargets _ -> True
  Effect.ChangeTargets _ -> True

-- CR 611.2b: only ForAsLongAs reads anything, through its Condition.
durationSlotsAreExhaustive :: Duration.Duration -> Bool
durationSlotsAreExhaustive duration = case duration of
  Duration.UntilEndOfTurn -> True
  Duration.Indefinite -> True
  Duration.Perpetual -> True
  Duration.UntilNextStepOf _ -> True
  Duration.UntilEndOfYourNextTurn -> True
  Duration.UntilEndOfNextTurn -> True
  -- playerRefSlots' answer is complete for every arm: a PlayerRef names at
  -- most one slot and nothing nested inside it names another.
  Duration.UntilEndOfNextTurnOf _ -> True
  Duration.UntilNextTurnOf _ -> True
  Duration.DuringNextOf _ -> True
  Duration.DuringYourNextTurn -> True
  Duration.DuringThatExtraTurn -> True
  Duration.DuringThatCombatPhase _ -> True
  Duration.ForAsLongAs condition _ -> conditionSlotsAreExhaustive condition
  -- durationSlots' answer: a Cost reads no slot, and its payer names at most one,
  -- so the enumeration is complete.
  Duration.UntilPaid _ -> True
  Duration.UntilEndOfCombat -> True
  Duration.UntilEndOfCombatOnYourNextTurn -> True
  Duration.UntilUsed _ -> True
  Duration.UntilEvent _ -> True

-- conditionSlots' mirror: both sides are a Quantity.
conditionSlotsAreExhaustive :: Condition.Type.Condition -> Bool
conditionSlotsAreExhaustive condition = case condition of
  Condition.Type.Compares c ->
    Quantity.slotsAreExhaustive (Compares.measured c) && Quantity.slotsAreExhaustive (Compares.threshold c)
  Condition.Type.Any conditions -> Foldable.all conditionSlotsAreExhaustive conditions
  Condition.Type.All conditions -> Foldable.all conditionSlotsAreExhaustive conditions
  Condition.Type.During _ -> True
  Condition.Type.IsNumber _ measured -> Quantity.slotsAreExhaustive measured

-- conditionSlots' mirror for a static read: does either side of any
-- comparison make it?
conditionHasRead :: StaticRead.StaticRead -> Condition.Type.Condition -> Bool
conditionHasRead wanted condition = case condition of
  Condition.Type.Compares c -> Quantity.hasRead wanted (Compares.measured c) || Quantity.hasRead wanted (Compares.threshold c)
  Condition.Type.Any conditions -> Foldable.any (conditionHasRead wanted) conditions
  Condition.Type.All conditions -> Foldable.any (conditionHasRead wanted) conditions
  Condition.Type.During _ -> False
  Condition.Type.IsNumber _ measured -> Quantity.hasRead wanted measured

-- Does any of these effects make the read `wanted` names? A card that reads X
-- must declare it in its cost (CR 107.3, CR 107.3a, CR 118.4), the same
-- reads-equal-declares contract slotsOf draws for target slots; one that reads
-- the mana spent on X has its payer asked which mana that was (CR 601.2h,
-- Parun.Engine.Cost.recordXShares).
--
-- NOTE: when an opcode gains a Quantity FIELD, add its arm here by hand. A new
-- OPCODE the compiler forces, this case being exhaustive; widening an existing
-- one it does not, since an arm written `{} -> False` keeps compiling. That is
-- how a Quantity nested in an ObjectRef went unread once (#2729), so those are
-- taken from effectObjectRefs ahead of the case and no arm below names one.
-- Exhaustive, not over Parun.Engine.Children: a classification, each arm choosing which of its positions can make the read.
hasRead :: StaticRead.StaticRead -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Bool
hasRead wanted =
  let isX = wanted == StaticRead.ReadsX
      -- A ref's filter too: Ugin, the Spirit Dragon's "mana value X or less".
      refHasRead ref = Foldable.any (Quantity.hasRead wanted) (objectRefQuantities ref) || (isX && Map.member Binding.variableX (objectRefSlots ref))
      effectHasRead effect = Foldable.any refHasRead (effectObjectRefs effect) || effectOwnHasRead effect
      filterHasRead f = isX && Map.member Binding.variableX (filterSlotsOf f)
      classHasRead restricted = isX && Map.member Binding.variableX (matchingSlots restricted)
      -- effectHasRead's half that is not an ObjectRef's: this opcode's own fields,
      -- and its nested effects through the recursion back into hasRead.
      effectOwnHasRead effect = case effect of
        Effect.DealDamage (DealDamage.MkDealDamage parts _ _ _ _ _ _ _) -> Foldable.any (Quantity.hasRead wanted . DamagePart.quantity) parts
        Effect.Fight {} -> False
        -- Untamed Might's "+X/+X" sits inside the Modification, not on the effect.
        Effect.ModifyTarget (ModifyTarget.MkModifyTarget _ modification _ _) -> Foldable.any (Quantity.hasRead wanted) (Projection.quantitiesOf modification)
        Effect.ChangeText {} -> False
        -- Wizard's Rockets' "Add X mana".
        Effect.AddMana addition -> Quantity.hasRead wanted (ManaAddition.count addition)
        Effect.Firebend addition -> Quantity.hasRead wanted (ManaAddition.count addition)
        Effect.ActivateManaAbilities _ -> False
        Effect.MoveMana _ -> False
        -- The filter too: Citanul Flute's "mana value X or less" compares against
        -- X itself (Operand.AmountInSlot), which no Quantity holds.
        Effect.Search (Search.MkSearch _ _ _ _ quantity filter_ descriptions _ _ counters _ _ _ _ _ _ _ _ portion _ total _) -> Foldable.any (Quantity.hasRead wanted) (Maybe.maybeToList quantity <> searchPortionQuantities portion <> Map.elems counters <> totalCapQuantities total) || (isX && Foldable.any (Set.member Binding.variableX . BoundSlots.boundSlots) (filter_ : Foldable.toList descriptions))
        Effect.ExileAllGraveyards -> False
        Effect.Proliferate _ -> False
        Effect.Rethrow -> False
        Effect.RerollStoredResults _ -> False
        -- No Quantity: rule 201.4 chooses one name and states no count.
        Effect.ChooseCardName _ -> False
        Effect.ChooseQuality _ -> False
        Effect.FromOutsideTheGame _ -> False
        Effect.ExileThisSpell -> False
        Effect.Bolster (Bolster.MkBolster quantity _) -> Quantity.hasRead wanted quantity
        Effect.Adapt quantity -> Quantity.hasRead wanted quantity
        Effect.Amass (Amass.Type.MkAmass _ quantity _ _) -> Quantity.hasRead wanted quantity
        Effect.Blight (Blight.Type.MkBlight _ quantity _) -> Quantity.hasRead wanted quantity
        Effect.Earthbend (Earthbend.MkEarthbend quantity _) -> Quantity.hasRead wanted quantity
        Effect.Airbend {} -> False
        Effect.Assimilate {} -> False
        Effect.TemptWithTheRing -> False
        Effect.OpenAttraction -> False
        Effect.RollToVisit -> False
        Effect.Planeswalk {} -> False
        Effect.ChaosEnsues {} -> False
        Effect.RollPlanarDie -> False
        Effect.Abandon -> False
        Effect.SetInMotion _ -> False
        Effect.ClaimPrize -> False
        Effect.Forage -> False
        Effect.Populate _ -> False
        Effect.TimeTravel -> False
        Effect.Recruit -> False
        Effect.Discover (Discover.MkDiscover _ quantity _) -> Quantity.hasRead wanted quantity
        Effect.Learn -> False
        Effect.Cloak {} -> False
        Effect.ManifestDread (ManifestDread.Type.MkManifestDread _ quantity _) -> Quantity.hasRead wanted quantity
        Effect.Venture {} -> False
        Effect.ExileHandThenDraw -> False
        Effect.Note (NoteKind.Number quantity _) -> Quantity.hasRead wanted quantity
        Effect.Note NoteKind.ManaSpent -> False
        Effect.PlayerSacrifices (PlayerSacrifices.MkPlayerSacrifices _ _ _ _ quantity _ _ _) -> Quantity.hasRead wanted quantity
        Effect.Vote {} -> False
        Effect.Bid bid -> Quantity.hasRead wanted (Bid.opening bid)
        Effect.RestartGame _ -> False
        Effect.ControlPlayerNext _ -> False
        Effect.ControlPlayerThisResolution _ -> False
        Effect.Destroy {} -> False
        Effect.Sacrifice _ -> False
        Effect.TurnFaceDown _ -> False
        Effect.TurnFaceUp _ -> False
        Effect.RemoveFromCombat _ -> False
        Effect.BlockAttacker _ -> False
        Effect.ReselectAttack _ -> False
        Effect.JoinAttack _ -> False
        Effect.BecomesBlocked _ -> False
        Effect.SwitchBlockers _ -> False
        Effect.ExchangeBlocks _ -> False
        -- The entry rider is a nested position of its own, CR 122.6's count per
        -- kind, and no ObjectRef holds it.
        Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ placement _ _) -> Foldable.any (Quantity.hasRead wanted) (riderQuantities riders <> placementQuantities placement)
        Effect.Draw (Draw.MkDraw _ quantity _ _ _ _) -> Quantity.hasRead wanted quantity
        Effect.Mill (Mill.MkMill _ quantity _ _) -> Quantity.hasRead wanted quantity
        Effect.Reveal {} -> False
        Effect.LookAt {} -> False
        Effect.Guess {} -> False
        Effect.Scry (PlayerQuantity.MkPlayerQuantity _ quantity) -> Quantity.hasRead wanted quantity
        Effect.Surveil (Surveil.MkSurveil _ quantity _) -> Quantity.hasRead wanted quantity
        Effect.Fateseal (PlayerQuantity.MkPlayerQuantity _ quantity) -> Quantity.hasRead wanted quantity
        Effect.Clash {} -> False
        Effect.AsYouCascade {} -> False
        Effect.Explore {} -> False
        Effect.Assemble {} -> False
        Effect.Reassemble {} -> False
        Effect.Crank -> False
        Effect.Arrange {} -> False
        Effect.Connive (Connive.MkConnive quantity _) -> Quantity.hasRead wanted quantity
        Effect.Discard subject -> case subject of
          Discard.Counted (CountedDiscard.MkCountedDiscard _ quantity _ _) -> Quantity.hasRead wanted quantity
          Discard.These {} -> False
          Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard _ (AnyNumberMatching.MkAnyNumberMatching _ atMost) _) -> Foldable.any (Quantity.hasRead wanted) atMost
        Effect.LoseLife (LifeLoss.MkLifeLoss _ quantity _ _) -> Quantity.hasRead wanted quantity
        Effect.GainLife (PlayerQuantity.MkPlayerQuantity _ quantity) -> Quantity.hasRead wanted quantity
        Effect.ExchangeLifeTotals _ -> False
        Effect.ExchangeValues _ -> False
        Effect.ExchangeZones _ -> False
        Effect.ExchangeCardZones _ -> False
        Effect.SetLifeTotal (PlayerQuantity.MkPlayerQuantity _ quantity) -> Quantity.hasRead wanted quantity
        Effect.LoseGame {} -> False
        Effect.WinGame {} -> False
        Effect.DrawGame {} -> False
        Effect.ReverseTurnOrder {} -> False
        Effect.RedistributeLifeTotals -> False
        Effect.IncreaseSpeed (PlayerQuantity.MkPlayerQuantity _ quantity) -> Quantity.hasRead wanted quantity
        Effect.DecreaseSpeed d -> Quantity.hasRead wanted (SpeedDecrease.quantity d)
        -- The token's printed P/T box reaches CR 601.2b's X too: it is the
        -- creating effect's number (tokenBoxQuantities).
        Effect.Create create -> Foldable.any (Quantity.hasRead wanted) (createQuantities create)
        Effect.Conjure conjure -> Foldable.any (Quantity.hasRead wanted) (conjureQuantities conjure)
        Effect.CopyStackObject (CopyStackObject.MkCopyStackObject _ _ quantity _ exceptions _ _) -> Foldable.any (Quantity.hasRead wanted) (quantity : copyExceptionQuantities exceptions)
        Effect.SetX (SetX.MkSetX value _) -> Foldable.any (Quantity.hasRead wanted) (NewX.quantities value)
        Effect.CreateCopy (CreateCopy.MkCreateCopy quantity original riders _ exceptions _ _ _) -> Foldable.any (Quantity.hasRead wanted) (quantity : riderQuantities riders <> originalQuantities original <> copyExceptionQuantities exceptions)
        Effect.BecomeCopy x -> Foldable.any (Quantity.hasRead wanted) (originalQuantities (BecomeCopy.original x) <> copyExceptionQuantities (BecomeCopy.exceptions x))
        -- CR 601.2b's X reaches the effects a rewrite or a CR 615.5 rider nests,
        -- the three prevention opcodes' posture with their own riders.
        -- Aladdin's Lamp's count sits on the row, not on an effect it holds.
        Effect.Replace (Replace.MkReplace _ _ _ _ re) -> hasRead wanted (replacementRowEffects re) || Foldable.any (Quantity.hasRead wanted) (snd (replacementRowReads re))
        Effect.SkipPhase skipPhase -> Quantity.hasRead wanted (SkipPhase.count skipPhase)
        -- CR 601.2b's X reaches the rider too.
        Effect.PreventNextDamage (PreventNextDamage.MkPreventNextDamage _ _ _ _ _ _ _ quantity rider) -> Quantity.hasRead wanted quantity || hasRead wanted (Foldable.toList rider)
        Effect.LaterPayment (LaterPayment.MkLaterPayment _ _ effects) -> hasRead wanted (Foldable.toList effects)
        Effect.PreventAllDamage (PreventAllDamage.MkPreventAllDamage _ _ _ _ _ _ _ _ rider _) -> hasRead wanted (Foldable.toList rider)
        Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance _ _ _ _ _ _ _ _ rider _) -> hasRead wanted (Foldable.toList rider)
        Effect.RedirectDamage (RedirectDamage.MkRedirectDamage _ _ amount _ _ _ _ _ _ _ _ _) -> Foldable.any (Quantity.hasRead wanted) amount
        Effect.Counter {} -> False
        Effect.PutCounters put -> Foldable.any (Quantity.hasRead wanted . PutCountersPart.quantity) (PutCounters.parts put)
        Effect.Divide divide -> Foldable.any (Quantity.hasRead wanted) [Divide.quantity divide, Divide.fewest divide]
        Effect.PutCountersFrom {} -> False
        Effect.PutCounterOfEachKind {} -> False
        Effect.RemoveCounters (RemoveCounters.MkRemoveCounters _ quantity _ _) -> Quantity.hasRead wanted quantity
        Effect.RemoveCountersAmong (RemoveCountersAmong.MkRemoveCountersAmong count _ _ _) -> Foldable.any (Quantity.hasRead wanted) (RemovalCount.quantityOf count)
        Effect.MoveCounters (MoveCounters.MkMoveCounters _ kinds _ _) -> Foldable.any (Quantity.hasRead wanted) (MovedKinds.quantityOf kinds)
        Effect.GainPlayerCounters gain -> Foldable.any (Quantity.hasRead wanted . PlayerCountersPart.quantity) (PlayerCounters.parts gain)
        Effect.RemovePlayerCounters removal -> Quantity.hasRead wanted (RemovePlayerCounters.quantity removal)
        -- CR 107.14 / 119.4's amount is asked for as the spell resolves, never CR
        -- 601.2b's announced X.
        Effect.PayAny payload -> Foldable.any (Quantity.hasRead wanted) (PayAny.upTo payload)
        Effect.ChooseNumber number -> Foldable.any (Quantity.hasRead wanted) (ChooseNumber.upTo number)
        Effect.BindAmount payload -> Quantity.hasRead wanted (BindAmount.quantity payload)
        Effect.BindPlayers {} -> False
        Effect.BindObjects {} -> False
        Effect.BindLeaders {} -> False
        Effect.Tap _ -> False
        Effect.Untap _ -> False
        Effect.Unattach _ -> False
        Effect.Detain _ -> False
        Effect.Goad _ -> False
        Effect.Pair _ -> False
        Effect.GrantLookAtExiled _ -> False
        Effect.MakePlotted _ -> False
        Effect.MakeForetold _ -> False
        Effect.MakeWarped _ -> False
        Effect.DoesNotUntapNext _ -> False
        Effect.ReturnDuringNextUntap _ -> False
        Effect.Transform _ -> False
        Effect.Convert _ -> False
        Effect.Flip _ -> False
        Effect.Meld _ -> False
        -- Time and Tide's phase-in filter, read as refHasRead reads a ref's.
        Effect.PhaseOut payload -> Foldable.any filterHasRead (PhaseOut.phasingIn payload)
        Effect.AddPhases _ -> False
        Effect.AddStep _ -> False
        Effect.EndTurn -> False
        Effect.EndCombatPhase -> False
        Effect.GainControl (GainControl.MkGainControl {}) -> False
        Effect.ExchangeControl _ -> False
        Effect.ArmDelayedTrigger {} -> False
        Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ playerEffect) -> Foldable.any (Quantity.hasRead wanted) (PlayerEffect.resolutionQuantitiesIn playerEffect)
        -- The stored classes, read as refHasRead reads a ref's filter: Droning
        -- Bureaucrats' "mana value X".
        Effect.RequireBlock (RequireBlock.MkRequireBlock _ blocker attacker _) -> classHasRead blocker || Foldable.any classHasRead attacker
        Effect.Prohibit (Prohibit.MkProhibit _ _ affected) -> classHasRead affected
        Effect.ForbidAttack (ForbidAttack.MkForbidAttack _ affected aimedAt) -> classHasRead affected || Foldable.any filterHasRead (aimedAt >>= AimedAt.permanents)
        Effect.ForbidBeingBlocked (ForbidBeingBlocked.MkForbidBeingBlocked _ f barred _) -> filterHasRead f || filterHasRead barred
        Effect.WaiveRule (WaiveRule.MkWaiveRule _ f _ while) -> filterHasRead f || Foldable.any (conditionHasRead wanted) while
        Effect.RequireAttack (RequireAttack.MkRequireAttack _ attacker _) -> classHasRead attacker
        Effect.CreateEmblem {} -> False
        Effect.BecomeMonarch {} -> False
        Effect.TakeTheInitiative {} -> False
        Effect.Designate (Designate.MkDesignate _ _ value) -> Foldable.any (Quantity.hasRead wanted) value
        Effect.SetClassLevel (SetClassLevel.MkSetClassLevel _ _) -> False
        Effect.Undesignate _ -> False
        Effect.SetHalfLocked (SetHalfLocked.MkSetHalfLocked {}) -> False
        Effect.CounterAndMark _ -> False
        Effect.BecomeProtector _ -> False
        Effect.Mentor _ -> False
        Effect.Exploit -> False
        Effect.GiveGift -> False
        Effect.ItBecomes _ -> False
        Effect.ExileHaunting {} -> False
        Effect.Attach _ -> False
        Effect.AttachAsThoughCreature _ -> False
        Effect.AttachTarget {} -> False
        Effect.AttachTargetToEach {} -> False
        Effect.AttachBound {} -> False
        Effect.AttachAll {} -> False
        Effect.PlaySubgame _ -> False
        Effect.ChoosePlayer _ -> False
        Effect.ChooseGroup _ -> False
        Effect.ChoosePlayerAtRandom _ -> False
        Effect.ChooseDamageSource _ -> False
        Effect.ChooseCastSpell _ -> False
        Effect.ChoosePermanents choice -> Foldable.any (Quantity.hasRead wanted) (chosenPermanentsQuantities (ChoosePermanents.permanents choice))
        -- CR 706.2's modifier and CR 706.1's count are ordinary Quantities, so
        -- either may be the X the caster announced (CR 601.2b; Neverwinter
        -- Hydra's "roll X dice").
        Effect.RollDie rollDie -> Quantity.hasRead wanted (RollDie.count rollDie) || Foldable.any (Quantity.hasRead wanted) (RollDie.modifier rollDie)
        -- The number of coins is an ordinary Quantity, so it may be the X the
        -- caster announced (Flock of Rabid Sheep's "flip X coins"), as may the
        -- most an until-loss flip makes.
        Effect.FlipCoin flipCoin -> case FlipCoin.count flipCoin of
          FlipCount.Coins coins -> Quantity.hasRead wanted coins
          FlipCount.UntilLoss (FlipStop.AtLossOrCount coins) -> Quantity.hasRead wanted coins
          FlipCount.UntilLoss {} -> False
        -- The number of turns is an ordinary Quantity too.
        Effect.TakeExtraTurn takeExtraTurn -> Quantity.hasRead wanted (TakeExtraTurn.count takeExtraTurn)
        Effect.ShuffleIntoLibrary {} -> False
        Effect.Ante {} -> False
        -- The ticket-cost cap may be the X announced for the spell that became
        -- the source (Pin Collection, CR 107.3m).
        Effect.PutSticker putSticker -> Foldable.any (Quantity.hasRead wanted) (PutSticker.ticketCap putSticker)
        Effect.SetOwner {} -> False
        Effect.ExchangeOwnership {} -> False
        Effect.Shuffle {} -> False
        -- Illusionary Mask's "whose mana cost could be paid by ... the mana you
        -- spent on {X}" reads that mana.
        -- The restriction too: Kaho, Minamo Historian's "mana value X".
        Effect.OfferCast offer -> Foldable.any (Quantity.hasRead wanted) (repetitionQuantities (OfferCast.repetition offer)) || (wanted == StaticRead.ReadsManaSpentOnX && CastOffer.payableFromSpent (OfferCast.offer offer)) || (isX && Foldable.any (Set.member Binding.variableX . BoundSlots.boundSlots) (CastOffer.restriction (OfferCast.offer offer)))
        Effect.OfferNamedCopy x -> Foldable.any (Quantity.hasRead wanted) (namedCopyQuantities x)
        Effect.OfferNotedCopy {} -> False
        Effect.GrantPlayFromExile {} -> False
        Effect.GrantCopyCast {} -> False
        -- CR 608.2f's body is an effect list like any other, so an X inside it counts.
        Effect.ForEach loop -> hasRead wanted (Foldable.toList (Children.loopBodies loop))
        Effect.ForEachNumber (ForEachNumber.MkForEachNumber upTo _ body _ _) -> Quantity.hasRead wanted upTo || hasRead wanted (Foldable.toList body)
        Effect.Repeat (Repeat.MkRepeat again body ifDone gate _ ifAgain _ _) -> Foldable.any (Quantity.hasRead wanted) (moreTimes again) || Foldable.any (conditionHasRead wanted) gate || hasRead wanted (Foldable.toList (body <> ifDone <> ifAgain))
        Effect.RepeatIf (RepeatIf.MkRepeatIf process condition ifHolds _) -> conditionHasRead wanted condition || hasRead wanted (Foldable.toList (process <> ifHolds))
        Effect.Heal _ -> False
        Effect.ChooseNewTargets _ -> False
        Effect.ChangeTargets _ -> False
   in Foldable.any effectHasRead

-- | The slot a Destroy's `permanents` writes, whichever reading it keeps.
destroyedPermanentsSlot :: DestroyedPermanents.DestroyedPermanents -> SlotName.SlotName
destroyedPermanentsSlot permanents = case permanents of
  DestroyedPermanents.Destroyed slot -> slot
  DestroyedPermanents.Died slot -> slot

-- slotsOf's mirror for ONE effect: the slots it BINDS rather than reads, which
-- is also the set Parun.CardSpec's reserved-name sweep ranges over. Exhaustive
-- deliberately: a wildcard would file a new bind position under "binds nothing"
-- in both the dataflow lint and that sweep, with no diagnostic.
-- Exhaustive, not over Parun.Engine.Children: a classification, every arm judged by someone reading it.
boundSlots :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set SlotName.SlotName
boundSlots effect = case effect of
  -- CR 400.7: the incarnation minted at the destination.
  Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ _ mSlot _ _ _ _) -> foldMap Set.singleton mSlot
  -- MoveToZone's reason: the anted incarnations (CR 400.7).
  Effect.Ante (Ante.MkAnte _ _ mSlot) -> foldMap Set.singleton mSlot
  -- MoveToZone's reason: the shuffled-in incarnations (CR 400.7).
  Effect.ShuffleIntoLibrary shuffleIntoLibrary -> foldMap Set.singleton (ShuffleIntoLibrary.slot shuffleIntoLibrary)
  -- CR 123.6e: the placed sticker.
  Effect.PutSticker putSticker -> foldMap Set.singleton (PutSticker.bound putSticker)
  Effect.SetOwner {} -> Set.empty
  Effect.ExchangeOwnership {} -> Set.empty
  -- The tokens this Create minted, for CR 603.7c's delayed trigger to name.
  Effect.Create (Create.MkCreate _ _ _ mSlot _ _ _ _ _ _ _) -> foldMap Set.singleton mSlot
  -- Create's reason: the conjured cards, for CR 603.7c.
  Effect.Conjure (Conjure.MkConjure _ _ _ _ _ mSlot _) -> foldMap Set.singleton mSlot
  -- Create's reason: the copy tokens minted, for CR 603.7c.
  Effect.CreateCopy (CreateCopy.MkCreateCopy _ _ _ mSlot _ _ _ _) -> foldMap Set.singleton mSlot
  -- CR 400.7h: the spell the offered cast put on the stack.
  Effect.OfferCast offer -> foldMap Set.singleton (OfferCast.slot offer)
  -- Binds nothing: no new object comes into existence.
  Effect.BecomeCopy {} -> Set.empty
  -- CR 707.10: the copies put onto the stack.
  Effect.CopyStackObject (CopyStackObject.MkCopyStackObject _ _ _ _ _ mSlot _) -> foldMap Set.singleton mSlot
  Effect.SetX {} -> Set.empty
  -- CR 730.1b: the subgame's winner, reported rather than chosen.
  Effect.PlaySubgame slot -> Set.singleton slot
  -- CR 608.2d: the player this effect chose.
  Effect.ChoosePlayer choice -> Set.singleton (ChoosePlayer.slot choice)
  Effect.ChoosePlayerAtRandom choice -> Set.singleton (ChoosePlayerAtRandom.slot choice)
  Effect.ChooseDamageSource choice -> Set.singleton (ChooseDamageSource.slot choice)
  Effect.ChooseCastSpell choice -> Set.fromList [ChooseCastSpell.player choice, ChooseCastSpell.spell choice]
  -- CR 608.2d: the permanents this effect's chooser picked.
  Effect.ChoosePermanents choice -> Set.singleton (ChoosePermanents.slot choice) <> foldMap Set.singleton (ChoosePermanents.rest choice)
  Effect.ChooseGroup choice -> Set.singleton (ChooseGroup.slot choice)
  -- CR 706.4: the result the roller used, and, where the card reads it, the
  -- other result of the same instruction, for a later effect of this resolution
  -- to read as Quantity.InSlot.
  -- The players at one end of the results, where several rolled.
  Effect.RollDie rollDie -> Set.singleton (RollDie.slot rollDie) <> foldMap Set.singleton (RollDie.other rollDie) <> foldMap (Set.singleton . RollExtreme.slot) (RollDie.extreme rollDie)
  -- CR 705.2: how many of the instruction's flips the flipping player won (or
  -- how many coins came up heads), and, where the card reads it, how many they
  -- lost, for a later effect of this resolution to read as Quantity.InSlot --
  -- or, where the coins belong to objects or players, those on either side.
  Effect.FlipCoin flipCoin -> Set.singleton (FlipCoin.slot flipCoin) <> foldMap Set.singleton (FlipCoin.misses flipCoin)
  -- Three slots CR 701.8's destruction may define: how many permanents it
  -- ACTUALLY destroyed, for a later "for each ... destroyed this way"; the cards
  -- it put into a graveyard, for a later clause that NAMES them (CR 400.7's
  -- incarnations); and the PERMANENTS it destroyed, for a later clause that
  -- walks them one at a time.
  Effect.Destroy (Destroy.MkDestroy _ _ mSlot mBuried mPermanents) -> foldMap Set.singleton mSlot <> foldMap Set.singleton mBuried <> foldMap (Set.singleton . destroyedPermanentsSlot) mPermanents
  -- How many permanents CR 701.21a actually sacrificed, Destroy's `slot`, and
  -- WHICH, Destroy's `permanents`.
  Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect _ _ mSacrificed mPermanents) -> foldMap Set.singleton mSacrificed <> foldMap Set.singleton mPermanents
  -- The PERMANENTS an edict sacrificed, Destroy's `permanents`, and the cards it
  -- put into a graveyard, Destroy's `buried`.
  Effect.PlayerSacrifices playerSacrifices -> foldMap Set.singleton (PlayerSacrifices.permanents playerSacrifices) <> foldMap Set.singleton (PlayerSacrifices.buried playerSacrifices)
  -- How many milled cards matched the tally's filter (CR 729.1), and WHICH cards
  -- the mill put in the graveyard, for a later clause that names them (CR
  -- 701.17c). Two slots and not one: a card may write either without the other.
  Effect.Mill (Mill.MkMill _ _ mTally mSlot) -> foldMap (Set.singleton . MillTally.slot) mTally <> foldMap Set.singleton mSlot
  -- The cards CR 701.20a's reveal showed, where the card named a slot. Optional,
  -- where LookAt's is not: the GameEvent.Revealed in the log is a record already.
  Effect.Reveal (Reveal.MkReveal _ mSlot _) -> foldMap Set.singleton mSlot
  -- The cards CR 701.20e's look showed, for a later clause to name.
  Effect.LookAt (LookAt.MkLookAt _ slot _) -> Set.singleton slot
  Effect.Guess guess -> Set.insert (Guess.right guess) $ case Guess.subject guess of
    GuessSubject.Cards cards -> Set.singleton (CardGuess.slot cards)
    GuessSubject.SecretNumber number -> Set.singleton (NumberGuess.slot number)
  Effect.Scry {} -> Set.empty
  -- Mill's reason: the incarnations the graveyard moves minted (CR 400.7).
  Effect.Surveil (Surveil.MkSurveil _ _ mSlot) -> foldMap Set.singleton mSlot
  Effect.Fateseal {} -> Set.empty
  -- CR 701.30b / 701.30d: whether the controller won, and, where the card
  -- reads it, the opponent they clashed with.
  Effect.Clash clash -> Set.singleton (Clash.slot clash) <> foldMap Set.singleton (Clash.opponent clash)
  Effect.AsYouCascade {} -> Set.empty
  Effect.Explore {} -> Set.empty
  Effect.Assemble {} -> Set.empty
  Effect.Reassemble {} -> Set.empty
  Effect.Crank -> Set.empty
  -- CR 608.2c: the cards arranged, for a later "the rest" to exclude.
  Effect.Arrange payload -> foldMap Set.singleton (Arrange.slot payload)
  Effect.Connive {} -> Set.empty
  -- CR 120.4b's damage actually dealt, summed over every recipient, for Syphon
  -- Soul's "the damage dealt this way" (Parun.Types.DealDamage.tally), and the
  -- objects it reached, for Incinerate's "a creature dealt damage this way", and
  -- CR 120.10's excess, for Goblin Negotiation's "excess damage dealt this way".
  Effect.DealDamage (DealDamage.MkDealDamage _ _ _ _ mTally mDamaged mExcessTally _) -> foldMap Set.singleton mTally <> foldMap Set.singleton mDamaged <> foldMap Set.singleton mExcessTally
  -- CR 120.10's excess again, The Last Agni Kai's "is dealt excess damage this
  -- way".
  Effect.Fight (Fight.MkFight _ _ _ mExcessTally _) -> foldMap Set.singleton mExcessTally
  Effect.ModifyTarget {} -> Set.empty
  Effect.ChangeText {} -> Set.empty
  Effect.AddMana _ -> Set.empty
  Effect.Firebend _ -> Set.empty
  Effect.ActivateManaAbilities _ -> Set.empty
  Effect.MoveMana move -> foldMap Set.singleton (MoveMana.tally move)
  -- CR 400.7: the incarnations the destination minted, and the players whose
  -- library it read.
  Effect.Search search -> foldMap Set.singleton (Search.slot search) <> foldMap Set.singleton (Search.handSlot search) <> foldMap Set.singleton (Search.librarySlot search)
  Effect.ExileAllGraveyards -> Set.empty
  -- The permanents this proliferate ACTUALLY put a counter on, PutCounters' `slot`.
  Effect.Proliferate targeted -> foldMap Set.singleton (targeted >>= AnotherCounter.boundOf)
  Effect.Rethrow -> Set.empty
  Effect.RerollStoredResults _ -> Set.empty
  -- Binds nothing: the name goes on the SOURCE (ObjectChoices.names) and is read
  -- back off it by Filter.HasChosenName, so no slot carries it.
  Effect.ChooseCardName _ -> Set.empty
  Effect.ChooseQuality _ -> Set.empty
  Effect.FromOutsideTheGame _ -> Set.empty
  Effect.ExileThisSpell -> Set.empty
  -- CR 701.39a's creature, the one the bolstering player chose.
  Effect.Bolster (Bolster.MkBolster _ mSlot) -> foldMap Set.singleton mSlot
  Effect.Adapt _ -> Set.empty
  -- CR 701.47c's "the amassed Army": the creature the amasser chose.
  Effect.Amass (Amass.Type.MkAmass _ _ _ mSlot) -> foldMap Set.singleton mSlot
  -- CR 701.68c's "blighted creature", the rule one over and the same shape.
  Effect.Blight (Blight.Type.MkBlight _ _ mSlot) -> foldMap Set.singleton mSlot
  -- Binding.earthbentLand is stamped by Parun.Engine.Resolve.Effect, not defined
  -- here: it is a reserved slot the engine writes for its own delayed ability,
  -- and reporting it would make every earthbending card fail Parun.CardSpec's
  -- reserved-binding sweep.
  Effect.Earthbend _ -> Set.empty
  -- Binding.airbentObjects is stamped by the MoveToZone Parun.Engine.Airbend
  -- mints, and is reserved for the same reason Binding.earthbentLand is.
  Effect.Airbend _ -> Set.empty
  -- The reserved slots Parun.Engine.Assimilate's instructions name live in the
  -- arm's own `legal` and are never stored.
  Effect.Assimilate _ -> Set.empty
  Effect.TemptWithTheRing -> Set.empty
  Effect.OpenAttraction -> Set.empty
  Effect.RollToVisit -> Set.empty
  Effect.Planeswalk {} -> Set.empty
  Effect.ChaosEnsues {} -> Set.empty
  Effect.RollPlanarDie -> Set.empty
  Effect.Abandon -> Set.empty
  Effect.SetInMotion _ -> Set.empty
  Effect.ClaimPrize -> Set.empty
  Effect.Forage -> Set.empty
  Effect.Populate mSlot -> foldMap Set.singleton mSlot
  Effect.TimeTravel -> Set.empty
  Effect.Recruit -> Set.empty
  -- CR 701.57c's discovered card, as it was in exile, for a later clause.
  Effect.Discover (Discover.MkDiscover _ _ mSlot) -> foldMap Set.singleton mSlot
  Effect.Learn -> Set.empty
  -- The permanents the cloaks put onto the battlefield (CR 701.58a), for
  -- Cryptic Coat's "attach this Equipment to it".
  Effect.Cloak (Cloak.MkCloak _ _ _ _ mSlot) -> foldMap Set.singleton mSlot
  -- The permanents the manifests put onto the battlefield (CR 701.62a), for
  -- Valgavoth's Onslaught's "those creatures".
  Effect.ManifestDread (ManifestDread.Type.MkManifestDread _ _ mSlot) -> foldMap Set.singleton mSlot
  Effect.Venture {} -> Set.empty
  Effect.ExileHandThenDraw -> Set.empty
  Effect.Note {} -> Set.empty
  -- CR 701.38a: the objects tied for most votes, for the later effect that
  -- acts on them (Council's Judgment's exile). For a word vote it is one slot
  -- per word, each holding that word's tally for the clause connected to it
  -- (CR 701.38b, Plea for Power). For a player vote it is the one slot holding
  -- every player's tally (Mob Verdict).
  Effect.Vote (Vote.MkVote _ choices _ _) -> case choices of
    VoteChoices.Objects objects -> Set.singleton (VoteObjects.slot objects)
    VoteChoices.Words voteWords -> Set.fromList (NonEmpty.toList voteWords)
    VoteChoices.Players players -> Set.singleton (VotePlayers.slot players)
  -- The high bid and the high bidder, for the instructions that act on them.
  Effect.Bid (Bid.MkBid _ _ highBid highBidder) -> Set.fromList [highBid, highBidder]
  Effect.RestartGame _ -> Set.empty
  Effect.ControlPlayerNext _ -> Set.empty
  Effect.ControlPlayerThisResolution _ -> Set.empty
  Effect.TurnFaceDown _ -> Set.empty
  Effect.TurnFaceUp _ -> Set.empty
  Effect.RemoveFromCombat _ -> Set.empty
  Effect.BlockAttacker _ -> Set.empty
  Effect.ReselectAttack _ -> Set.empty
  Effect.JoinAttack _ -> Set.empty
  Effect.BecomesBlocked _ -> Set.empty
  Effect.SwitchBlockers _ -> Set.empty
  Effect.ExchangeBlocks _ -> Set.empty
  -- CR 121.1's cards "drawn this way", as CR 400.7's incarnations in the hand
  -- they arrived in, the players who drew them, those a replacement drew, and
  -- those of a resized instruction.
  Effect.Draw (Draw.MkDraw _ _ mSlot mDrawers mCounted mAmong) -> foldMap (foldMap Set.singleton) [mSlot, mDrawers, mCounted, mAmong]
  -- CR 701.9a's cards "discarded this way", as CR 400.7's incarnations.
  --
  -- PROVEN rather than fenced: Psychic Miasma's second clause counts over CR
  -- 400.7j's fold of this slot, Resolve.modeSlots folds a clause's condition and
  -- quantitySlots above reports that scope, so emptying this arm reddens
  -- Parun.CardSpec's "no dangling or unused slots".
  Effect.Discard subject -> case subject of
    Discard.Counted (CountedDiscard.MkCountedDiscard _ _ mDiscarded _) -> foldMap Set.singleton mDiscarded
    Discard.These (TheseDiscard.MkTheseDiscard _ mDiscarded) -> foldMap Set.singleton mDiscarded
    Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard _ _ mDiscarded) -> foldMap Set.singleton mDiscarded
  -- How much life was ACTUALLY lost, summed over the players the instruction
  -- named, for rule 702.101a's "the total life lost this way"
  -- (Parun.Types.LifeLoss.tally).
  Effect.LoseLife (LifeLoss.MkLifeLoss _ _ _ mTally) -> foldMap Set.singleton mTally
  Effect.GainLife {} -> Set.empty
  -- How much life the controller lost in the exchange, for Mister Negative's
  -- "draw that many cards" (Parun.Types.LifeExchange.tally).
  Effect.ExchangeLifeTotals x -> foldMap Set.singleton (LifeExchange.tally x)
  Effect.ExchangeValues _ -> Set.empty
  Effect.ExchangeZones _ -> Set.empty
  Effect.ExchangeCardZones _ -> Set.empty
  Effect.SetLifeTotal {} -> Set.empty
  Effect.LoseGame {} -> Set.empty
  Effect.WinGame {} -> Set.empty
  Effect.DrawGame {} -> Set.empty
  Effect.ReverseTurnOrder {} -> Set.empty
  Effect.RedistributeLifeTotals -> Set.empty
  Effect.IncreaseSpeed {} -> Set.empty
  Effect.DecreaseSpeed {} -> Set.empty
  -- A name the nested effects author, the three prevention opcodes' posture with
  -- their own riders.
  Effect.Replace (Replace.MkReplace _ _ _ _ re) -> foldMap boundSlots (replacementRowEffects re)
  Effect.SkipPhase {} -> Set.empty
  -- The shield itself binds nothing; CR 615.5's rider is an effect list, so a
  -- name IT authors is a name this card authors. All three shields.
  Effect.PreventNextDamage (PreventNextDamage.MkPreventNextDamage _ _ _ _ _ _ _ _ rider) -> foldMap boundSlots rider
  Effect.LaterPayment (LaterPayment.MkLaterPayment _ _ effects) -> foldMap boundSlots effects
  Effect.PreventAllDamage (PreventAllDamage.MkPreventAllDamage _ _ _ _ _ _ _ _ rider _) -> foldMap boundSlots rider
  Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance _ _ _ _ _ _ _ _ rider _) -> foldMap boundSlots rider
  Effect.RedirectDamage {} -> Set.empty
  -- How many spells this countering ACTUALLY countered, for a "for each spell
  -- countered this way", and which (Psychic Rebuttal's "copy the spell countered
  -- this way"), and the permanents whose abilities were (CR 113.7).
  Effect.Counter (Counter.MkCounter _ mSlot mSources mInstead) -> foldMap Set.singleton mSlot <> foldMap Set.singleton mSources <> foldMap (foldMap Set.singleton . CounterDestination.slot) mInstead
  -- The permanents this placement ACTUALLY put a counter on, Destroy's `slot`.
  Effect.PutCounters putCounters -> foldMap Set.singleton (PutCounters.slot putCounters)
  Effect.Divide divide -> Set.singleton (Divide.slot divide)
  Effect.PutCountersFrom {} -> Set.empty
  Effect.PutCounterOfEachKind payload -> foldMap Set.singleton (PutCounterOfEachKind.tally payload)
  -- CR 122.1: how many counters the removal actually took off, where the card
  -- reads it back -- Destroy's count slot one opcode over.
  Effect.RemoveCounters removeCounters -> foldMap Set.singleton (RemoveCounters.tally removeCounters)
  Effect.RemoveCountersAmong removeCounters -> foldMap Set.singleton (RemoveCountersAmong.tally removeCounters)
  -- How many counters CR 122.5 ACTUALLY moved, for a "that much life".
  Effect.MoveCounters (MoveCounters.MkMoveCounters _ _ mSlot _) -> foldMap Set.singleton mSlot
  Effect.GainPlayerCounters {} -> Set.empty
  Effect.RemovePlayerCounters removal -> foldMap Set.singleton (RemovePlayerCounters.tally removal)
  -- CR 107.14 / 119.4: how much the payer paid, for a later effect of the
  -- same resolution to read as Quantity.InSlot.
  Effect.PayAny payload -> Set.singleton (PayAny.slot payload)
  Effect.ChooseNumber (ChooseNumber.MkChooseNumber slot _ _ _ _) -> Set.singleton slot
  Effect.BindAmount payload -> Set.singleton (BindAmount.slot payload)
  Effect.BindPlayers payload -> Set.singleton (BindPlayers.slot payload)
  Effect.BindObjects payload -> Set.singleton (BindObjects.slot payload)
  Effect.BindLeaders payload -> Set.singleton (BindLeaders.slot payload)
  Effect.Tap tap -> foldMap Set.singleton (Tap.tapped tap)
  Effect.Untap _ -> Set.empty
  Effect.Unattach _ -> Set.empty
  Effect.Detain _ -> Set.empty
  Effect.Goad _ -> Set.empty
  Effect.Pair _ -> Set.empty
  Effect.GrantLookAtExiled _ -> Set.empty
  Effect.MakePlotted _ -> Set.empty
  Effect.MakeForetold _ -> Set.empty
  Effect.MakeWarped _ -> Set.empty
  Effect.DoesNotUntapNext _ -> Set.empty
  Effect.ReturnDuringNextUntap _ -> Set.empty
  Effect.Transform _ -> Set.empty
  Effect.Convert _ -> Set.empty
  Effect.Flip _ -> Set.empty
  -- CR 701.42a's melded permanent is bound to nothing: no printing names it later
  -- in its own instruction list.
  Effect.Meld _ -> Set.empty
  -- How many named permanents actually phased out, Destroy's `slot`.
  Effect.PhaseOut phaseOut -> foldMap Set.singleton (PhaseOut.slot phaseOut)
  Effect.AddPhases _ -> Set.empty
  Effect.AddStep _ -> Set.empty
  Effect.EndTurn -> Set.empty
  Effect.EndCombatPhase -> Set.empty
  -- CR 608.2c: the objects whose control this instruction set.
  Effect.GainControl (GainControl.MkGainControl _ _ mSlot _) -> foldMap Set.singleton mSlot
  Effect.ExchangeControl _ -> Set.empty
  Effect.ArmDelayedTrigger {} -> Set.empty
  -- CR 611.2a: Savage Summoning's "that spell", the spell whose cast uses the
  -- grant up, bound after this resolution by Parun.Engine.Cast.bindUser.
  Effect.AffectPlayers (AffectPlayers.MkAffectPlayers (Duration.UntilUsed slot) _ _) -> foldMap Set.singleton slot
  Effect.AffectPlayers {} -> Set.empty
  Effect.RequireBlock {} -> Set.empty
  Effect.Prohibit {} -> Set.empty
  Effect.ForbidAttack {} -> Set.empty
  Effect.ForbidBeingBlocked {} -> Set.empty
  Effect.WaiveRule {} -> Set.empty
  Effect.RequireAttack {} -> Set.empty
  Effect.CreateEmblem {} -> Set.empty
  Effect.BecomeMonarch {} -> Set.empty
  Effect.TakeTheInitiative {} -> Set.empty
  Effect.Designate (Designate.MkDesignate {}) -> Set.empty
  Effect.SetClassLevel (SetClassLevel.MkSetClassLevel _ _) -> Set.empty
  Effect.Undesignate _ -> Set.empty
  Effect.SetHalfLocked (SetHalfLocked.MkSetHalfLocked {}) -> Set.empty
  Effect.CounterAndMark _ -> Set.empty
  Effect.BecomeProtector _ -> Set.empty
  Effect.Mentor _ -> Set.empty
  Effect.Exploit -> Set.empty
  Effect.GiveGift -> Set.empty
  Effect.ItBecomes _ -> Set.empty
  Effect.ExileHaunting {} -> Set.empty
  Effect.Attach _ -> Set.empty
  Effect.AttachAsThoughCreature _ -> Set.empty
  Effect.AttachTarget {} -> Set.empty
  Effect.AttachTargetToEach {} -> Set.empty
  Effect.AttachBound {} -> Set.empty
  Effect.AttachAll {} -> Set.empty
  Effect.TakeExtraTurn {} -> Set.empty
  Effect.Shuffle {} -> Set.empty
  Effect.OfferNamedCopy {} -> Set.empty
  Effect.OfferNotedCopy {} -> Set.empty
  Effect.GrantPlayFromExile {} -> Set.empty
  Effect.GrantCopyCast {} -> Set.empty
  -- The loop's member slot, plus every name the BODY authors -- which the loop
  -- really does leave bound once it is over, to the union across its members
  -- (Parun.Engine.Resolve.Arms.Zones's arm).
  Effect.ForEach loop -> Set.insert (ForEach.slot loop) (foldMap boundSlots (Children.loopBodies loop))
  Effect.ForEachNumber (ForEachNumber.MkForEachNumber _ slot body _ _) -> Set.insert slot (foldMap boundSlots body)
  Effect.Repeat (Repeat.MkRepeat _ body ifDone _ _ ifAgain _ _) -> foldMap boundSlots (body <> ifDone <> ifAgain)
  Effect.RepeatIf (RepeatIf.MkRepeatIf process _ ifHolds _) -> foldMap boundSlots (process <> ifHolds)
  Effect.Heal _ -> Set.empty
  Effect.ChooseNewTargets _ -> Set.empty
  Effect.ChangeTargets _ -> Set.empty

-- CR 608.2b: the ONE recipient still legal in `slot`, for a reader that can take
-- only one -- nothing when the slot named none, its target became illegal, or it
-- names SEVERAL (Binding.oneBySlot). Parun.AbilitySlotLintSpec's "no
-- multi-target slot is read one at a time" keeps a card from aiming one of those
-- at such a reader.
legalOne :: SlotName.SlotName -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe Recipient.Recipient
legalOne slot legal = Map.lookup slot (Binding.oneBySlot legal)

-- The same read for a reader that takes them ALL, CR 608.2b's illegal ones
-- already dropped.
legalMany :: SlotName.SlotName -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> [Recipient.Recipient]
legalMany slot legal = Set.toList (Map.findWithDefault Set.empty slot legal)

-- The players a PlayerRef names DURING a resolution, read from the slots this
-- resolution filled rather than the source's bindings -- Parun.Engine.Players'
-- one reading of every arm, with CR 608.2h's last known information answering
-- who controlled or owned an object the clause has already moved. Nobody where
-- that reading is unanswerable: an unfilled or illegal slot is a no-op (CR
-- 608.2b). In PlayerId order; a caller with an ordering rule imposes it.
playerRefPlayers :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> PlayerRef.PlayerRef -> [PlayerId.PlayerId]
playerRefPlayers legal resolving source controller gs =
  Maybe.fromMaybe [] . Players.named (resolutionReads legal resolving source controller gs) gs

-- What a resolution of `resolving`, an ability of @source@, reads
-- (Players.resolution), off CR 608.2h's last known controller and owner and
-- the choices of the abilities it came with (Game.readingAcquisition), cut to
-- the range Plane.rangePerspective gives it. A plural object read also sees
-- the groups this resolution bound (Binding.objectsBySlot), Destroy's
-- `permanents` among them; the singular one keeps to `legal`.
resolutionReads :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Players.Reads
resolutionReads legal resolving source controller gs =
  let groups = Binding.objectsBySlot legal (slotBindings resolving gs)
   in (Players.resolution (\x -> Projection.controllerAsMoved source x gs) (\x -> Game.ownerWithLastKnown x gs) (\x -> Just (Projection.viewOfObject x gs)) (Game.readingAcquisition resolving source gs) legal (Plane.rangePerspective source controller gs) controller gs)
        { Players.slotObjects = \slot -> fmap Set.toList (Map.lookup slot groups),
          Players.sourceObject = Just source
        }

-- CR 608.2d: the CANDIDATES an ObjectRef.ChosenPermanents offers, out of its
-- zone. The battlefield's are battlefieldMatching's below; any other zone's are
-- its cards (Game.cardsIn) the Filter matches, in APNAP order of owner and then
-- ascending ObjectId, matched in this effect's context with its player slots
-- baked as battlefieldMatching bakes them -- Mirror of Fate's "face-up exiled
-- cards you own", CR 109.5's "you" being the resolving controller.
--
-- After them, the same read over the chooser's ownZones, where the chooser ref
-- names one seat; Parun.Codec.ChosenPermanents refuses the ref that can name
-- several beside ownZones.
chosenCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ChosenPermanents.ChosenPermanents -> [ObjectId.ObjectId]
chosenCandidates legal resolving controller source gs choice =
  let -- CR 614.12a: an as-enters choice is made before the permanent enters, so
      -- it can't name the entering subject (Scratch.enteringSubjects; Scheming
      -- Fence's scenario).
      shared = case ChosenPermanents.zone choice of
        Zone.Battlefield -> filter (\x -> Map.notMember x (Scratch.enteringSubjects (GameState.scratch gs))) (battlefieldMatching legal resolving controller source gs (ChosenPermanents.filter choice))
        zone -> Foldable.concatMap (inZoneOf zone) (Game.apnapOrder gs)
      context = effectContext gs resolving controller source legal (slotBindings resolving gs)
      viewOf = Projection.viewsOf gs
      baked = Filter.bakeBound (Binding.playerSlots (slotBindings resolving gs)) Map.empty Map.empty (const Nothing) (ChosenPermanents.filter choice)
      inZoneOf zone pid = List.sort (filter (\oid -> Filter.matches context (viewOf oid) baked) (Game.cardsIn zone pid gs))
   in shared <> case playerRefPlayers legal resolving source controller gs (ChosenPermanents.chooser choice) of
        [pid] -> Foldable.concatMap (\x -> inZoneOf x pid) (Set.toList (ChosenPermanents.ownZones choice))
        _ -> []

-- CR 800.4i: the permanents a departed player the Filter names controlled just
-- before leaving, matched as they were then, for an instruction that only reads
-- them -- Miss Highwater's "each artifact and creature they controlled". By the
-- ids they had: one its controller only borrowed may be live under its owner,
-- the rest are last known information (CR 608.2h).
-- docs/decisions/what-a-count-reads-of-a-player-who-has-left-the-game.md.
departedMatching :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
departedMatching legal resolving controller source gs filter_ =
  let context = effectContext gs resolving controller source legal (slotBindings resolving gs)
      held = Count.departedHoldings (effectViewOf resolving source legal gs) context gs Zone.Battlefield
   in Map.keys (Map.filter (\view -> Filter.matches context view filter_) (Map.unions (Maybe.mapMaybe held (Set.toList (Filter.namedHolders context filter_)))))

-- CR 109.2's battlefield, narrowed by an effect-borne Filter and sorted into CR
-- 608.2f's APNAP order. ObjectRef.EachMatching's whole answer, and the
-- battlefield CANDIDATES chosenCandidates offers -- shared so a card cannot find
-- the sweep and the offer disagreeing about what matches.
--
-- CR 303.4b's host is supplied here and for EachCardInGraveyard below. Read
-- live, so an Aura moved between the trigger and its resolution acts on the host
-- it has now.
--
-- Through effectContext, so the resolution's own slot bindings ride along and a
-- sweep can exclude what another slot already named: Showstopping Surprise's
-- "each OTHER creature" is `Not (IsBound "target")`. Filter.IsBound answers False
-- for every candidate against an empty slot map, so a bare contextFor here would
-- leave such a card silently sweeping in its own target. It is also what answers
-- a CONTROLLER-relative conjunct -- Tovolar's "Human Werewolves you control" is
-- `HeldBy Controller You`, read against CR 109.5's perspective.
battlefieldMatching :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
battlefieldMatching legal resolving controller source gs filter_ =
  let context = effectContext gs resolving controller source legal (slotBindings resolving gs)
      viewOf = Projection.viewsOf gs
      -- CR 603.2's player slots baked in, exactly as Parun.Engine.Target.bakeSlots
      -- does it for a MODE's target filter and off the same map: Filter.matches
      -- answers Filter.HeldByBound False wherever the Context binds its
      -- slot to no one player, so an unbaked "that player controls" sweeps nobody rather than sweeping wrong.
      -- Total War's "destroy all untapped non-Wall creatures that player
      -- controls" is the phrase, and Total War's scenarios under
      -- data/scenarios/card-trigger/ are what prove it.
      baked = Filter.bakeBound (Binding.playerSlots (slotBindings resolving gs)) Map.empty Map.empty (const Nothing) filter_
      grants = Projection.controlGrants gs
      -- CR 801.10 / 801.5a: only permanents in the controller's range, so the
      -- sweep and the ChosenPermanents offer agree -- every one for CR 801.18's
      -- planar source (Plane.rangePerspective).
      reach = Plane.rangePerspective source controller gs
      -- CR 608.2d: the OfEachOtherCandidate operand compares against the rest
      -- of what matches (Filter.amongCandidates) -- Juxtapose's "the creature
      -- you each control with the greatest mana value".
      matching =
        Filter.amongCandidates context viewOf baked $
          filter
            (\oid -> Foldable.all (\you -> Projection.objectInRangeGiven grants you oid gs) reach)
            -- CR 614.12: less a batch an entry loop or its as-enters effects hold
            -- off the battlefield (Scratch.enteringBeside) -- Ixidron's sweep
            -- misses a creature entering beside it -- and, for an entering
            -- permanent's own as-enters effect, less that permanent
            -- (Scratch.enteringSubjects), which is not there yet to be
            -- sacrificed (CR 614.12, 701.21a), unless the filter names it:
            -- Neverwinter Hydra's counters go on it. The scenario
            -- cr-614-12-overlaid-terrain-entering-as-a-land-does-not-sacrifice-itself
            -- proves the second.
            (Set.toList (Set.difference (GameState.battlefield gs) (Set.union (Scratch.enteringBeside scratch) subjects)))
      scratch = GameState.scratch gs
      subjects
        | Map.member resolving (Scratch.enteringSubjects scratch) && not (Filter.confinedToSource filter_) = Map.keysSet (Scratch.enteringSubjects scratch)
        | otherwise = Set.empty
      order = Game.apnapOrder gs
      last_ = Foldable.length order
      seat oid = case Projection.controllerOfGiven grants oid gs of
        Nothing -> last_
        Just pid -> Maybe.fromMaybe last_ (List.elemIndex pid order)
   in List.sortOn (\oid -> (seat oid, oid)) matching

-- CR 508.1b / 608.2h: the player or planeswalker each creature the slot holds
-- is attacking, read live, or off CR 608.2h's record for one that has left
-- (Game.attackTargetWithLastKnown). A creature attacking a battle, or nothing
-- (CR 506.4c), names nothing: Raid Bombardment's ruling (2023-09-01). A
-- permanent answers by its card types now, not by the announcement, since CR
-- 506.4e keeps one that is or was both a planeswalker and a battle attacked;
-- proved by the scenario
-- planeswalker-combat/cr-506-4e-raid-bombardment-damages-a-planeswalker-attacked-as-a-battle.
attackedBy :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> SlotName.SlotName -> [Recipient.Recipient]
attackedBy legal resolving controller source gs slot =
  let planeswalker oid = if Projection.isPlaneswalkerOf oid gs then Just (Recipient.ToPlaneswalker oid) else Nothing
      attacked target = case target of
        AttackTarget.OfPlayer pid -> Just (Recipient.ToPlayer pid)
        AttackTarget.OfPlaneswalker oid -> planeswalker oid
        AttackTarget.OfBattle oid -> planeswalker oid
   in ListUtils.nubOrd (Maybe.mapMaybe (\x -> attacked =<< Game.attackTargetWithLastKnown x gs) (objectRefObjects legal resolving controller source gs (ObjectRef.InSlot slot)))

-- The objects an ObjectRef names DURING a resolution, for every arm whose answer
-- is a READ. The arms that are a CR 608.2d QUESTION answer [] here and are
-- carried out by the opcode arms that reach the Game monad. InSlot takes every
-- recipient CR 608.2b left legal
-- (CR 601.2c); a slot bound to a GROUP is answered before that question, a group
-- being a definition rather than a target (CR 115.10a).
--
-- EachMatching folds the battlefield (CR 109.2) against the projection, so a
-- permanent that is a creature only by a layer-4 effect is in the set -- through
-- battlefieldMatching above, which is that fold and is shared with the
-- ChosenPermanents offer. The filter context is this effect's own -- CR 109.5's
-- "you" is the ability's controller -- because the filter IS the ability's card
-- text. EachCardInGraveyard is the same
-- fold over CR 400.1's per-player graveyards (CR 109.2a).
--
-- WHEN: at the moment the caller runs (CR 608.2h), and the list is then FIXED --
-- one half of CR 608.2f's simultaneous processing. The other half is the
-- caller's: it hands the whole list to its funnel as one batch rather than
-- calling it per element (Event.destroy's haddock).
--
-- The two callers that store a CONTINUOUS effect -- ModifyTarget and GainControl
-- -- owe CR 611.2c: the set is determined when the effect begins, so those arms
-- freeze this answer as Affected.TheseObjects, less what CR 702.26e leaves out
-- (Resolve.Effect.frozenAffected). Nothing enforces it; a third storing caller
-- must not reach for Affected.Matching, a STATIC ability's set.
--
-- ORDER, for the arms folding over CR 400.1's per-player zones: APNAP (CR
-- 608.2f), then ascending ObjectId. The arms over a SHARED zone keep that zone's
-- own order. `forEachOrder` is where CR 608.2f's secondary sentence
-- and CR 701.44d's per-seat choice open, and both ask rather than reading this
-- order.
objectRefObjects :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ObjectRef.ObjectRef -> [ObjectId.ObjectId]
objectRefObjects legal resolving controller source gs ref = case ref of
  ObjectRef.InSlot slot -> case slotGroup slot resolving gs of
    -- The slot names every object bound there as a group, all at once. Ahead of
    -- the target read and not subject to `legal`: a group binding is a definition,
    -- never a target (CR 115.10a). slotGroup says why being ahead is safe.
    Just group -> Foldable.toList group
    Nothing -> Maybe.mapMaybe Recipient.objectOf (legalMany slot legal)
  ObjectRef.EachMatching filter_ -> battlefieldMatching legal resolving controller source gs filter_
  -- A CR 608.2d question, so this pure sweep answers nothing for it: the
  -- candidates are battlefieldMatching's, but WHICH of them the instruction names
  -- is the chooser's, and Resolve.Effect.askingObjects is where it is asked. Under
  -- an opcode that never reaches that function this empty answer is an inert
  -- card-data error, which Parun.EffectLintSpec's inertChoosers rejects at load
  -- time.
  ObjectRef.ChosenPermanents _ -> []
  -- CR 303.4b read off each object the slot holds: what is attached to it now,
  -- or -- once it has left -- CR 608.2h's record of what was attached as it left,
  -- still on the battlefield. CR 704.5n has unattached an Equipment from a
  -- creature that died before its dies trigger resolves (Rhuk, Hexgold Nabber),
  -- and Fumble asks in the same resolution that bounced the host. Through
  -- battlefieldMatching, so the Filter and the APNAP order are EachMatching's.
  --
  -- In the graveyard instead, CR 400.7f's finding: what each id attached to a
  -- DEPARTED host became where its one logged move put it into a graveyard,
  -- which CR 400.3 makes its owner's; a host still here has buried nothing. One
  -- move and no further, as Game.publicIncarnations reads CR 400.7j. Proved by
  -- the Cass, Hand of Vengeance scenarios.
  ObjectRef.AttachedToBound (AttachedToBound.MkAttachedToBound slot filter_ zone) ->
    let hosts = objectRefObjects legal resolving controller source gs (ObjectRef.InSlot slot)
        departedWith host
          | Set.member host (GameState.battlefield gs) = Set.empty
          | otherwise = maybe Set.empty (Map.keysSet . LastKnown.attached) (Game.lastKnownOf host gs)
        attachedTo host
          | Set.member host (GameState.battlefield gs) = Game.attachments host gs
          | otherwise = departedWith host
        attached = foldMap attachedTo hosts
     in case zone of
          Zone.Graveyard ->
            let context = effectContext gs resolving controller source legal (slotBindings resolving gs)
                viewOf = Projection.viewsOf gs
                buried arrival = Game.zoneOf arrival gs == Just Zone.Graveyard && Filter.matches context (viewOf arrival) filter_
             in Foldable.concatMap (\oid -> filter buried (Game.arrivalsOf WhichTurn.ThisTurn oid gs)) (Set.toList (foldMap departedWith hosts))
          _ -> filter (\x -> Set.member x attached) (battlefieldMatching legal resolving controller source gs filter_)
  -- The attacked planeswalkers; an attacked player is no object, so only
  -- objectRefRecipients names one.
  ObjectRef.AttackedBy slot -> Maybe.mapMaybe Recipient.objectOf (attackedBy legal resolving controller source gs slot)
  -- CR 608.2h: the host each object the slot holds has now, or had as it last
  -- existed (Game.hostAsLastExisted), by the id it had then. A host that has
  -- since moved is a new object (CR 400.7), so an opcode over that id acts on
  -- nothing but a copy, which Common.castableCopy makes from its last known
  -- information (CR 707.12). The scenario
  -- spellweaver-volute-copies-its-card-by-last-known-information-after-both-have-moved
  -- proves it. "Enchanted creature" asks no Filter of a host that is no
  -- creature any more:
  -- docs/decisions/the-creature-captured-by-the-consulate-redirects-to-after-it-leaves.md.
  -- A Filter reads the host as it is now (matchingFromAmong), so a departed one
  -- matches nothing.
  -- `leftFirst` keeps a host that left before the slot's object did:
  -- docs/decisions/whether-a-creature-that-left-before-its-aura-still-deals-the-damage-the-aura-gives-it.md.
  ObjectRef.HostOfBound (HostOfBound.MkHostOfBound slot filter_ leftFirst) ->
    let hostOf = if leftFirst then Game.hostWithLastKnown else Game.hostAsLastExisted
        hosts = ListUtils.nubOrd (Maybe.mapMaybe (\x -> hostOf x gs) (objectRefObjects legal resolving controller source gs (ObjectRef.InSlot slot)))
     in maybe hosts (\f -> matchingFromAmong legal resolving controller source gs f hosts) filter_
  -- Names a player and so no object; objectRefRecipients names them.
  ObjectRef.LastDamagerController _ -> []
  -- CR 120.1 / 608.2h: the sources of this turn's damage the payload admits, the
  -- source judged as it dealt the damage (Filter.dealtByView) in the resolving
  -- controller's context, so "you controlled at the time" reads the deal-time
  -- controller. Once each, in the order each first dealt such damage, by the id
  -- it dealt it under: one that has since left is last known information (CR
  -- 608.2h), never the object it became (CR 400.7).
  ObjectRef.DamageSourcesThisTurn (DamageSources.MkDamageSources dealt by) ->
    let context = effectContext gs resolving controller source legal (slotBindings resolving gs)
        views = Count.historyViews (effectViewOf resolving source legal gs) context gs (EventShape.SourceDealtDamage dealt) (fmap LoggedEvent.event (Foldable.toList (Game.turnLog WhichTurn.ThisTurn Nothing gs)))
     in ListUtils.nubOrd (Maybe.mapMaybe Filter.identity (filter (\view -> Filter.matches context view by) views))
  -- CR 400.7j's finding, read back: each object the slot holds, followed through
  -- the whole game's logged zone changes to the objects it is now -- and, given an
  -- `among`, kept only where that slot holds the incarnation too (CR 400.7j).
  -- The scenario ante-bronze-tablet-destroyed-in-response-trades-only-the-target
  -- proves the `among` half, and
  -- heart-shaped-herb-cannot-return-a-darksteel-colossus-from-its-library the
  -- public-zone `reach`.
  ObjectRef.FromAnywhere (FromAnywhere.MkFromAnywhere slot among reach) ->
    let held named = objectRefObjects legal resolving controller source gs (ObjectRef.InSlot named)
        follow = case reach of
          Reach.PublicZone -> Game.publicIncarnations
          Reach.AnyZone -> Game.currentIncarnations
        followed = Foldable.concatMap (\x -> follow x gs) (held slot)
     in maybe followed (\named -> filter (\x -> Foldable.elem x (held named)) followed) among
  -- Each ref's objects in the order written, an object two refs name once.
  ObjectRef.AllOf refs -> ListUtils.nubOrd (Foldable.concatMap (objectRefObjects legal resolving controller source gs) refs)
  -- EachMatching's sweep with CR 109.2's battlefield default switched off by the
  -- card's own words (CR 109.2a), over CR 400.1's per-player zone. Whose
  -- graveyards is Target.zoneScopePlayers -- either the perspective's own
  -- reading of CR 109.5 or the players another slot of this announcement targets
  -- -- and what matches within each is graveyardCardsOf.
  ObjectRef.EachCardInGraveyard (EachCardInGraveyard.MkEachCardInGraveyard scope filter_) ->
    -- With CR 303.4b's host filled for Animate Dead's "return enchanted
    -- creature card".
    let context = effectContext gs resolving controller source legal (slotBindings resolving gs)
     in Foldable.concatMap (\pid -> graveyardCardsOf context gs pid filter_) (Target.zoneScopePlayers (Plane.rangePerspective source controller gs) (Just controller) legal scope gs)
  -- CR 400.1's per-player zone again, but only the RESOLVING CONTROLLER's, so no
  -- scope to fold over and no APNAP order to impose. In the zone's own order,
  -- which no rule reads: CR 402.3 leaves a hand's arrangement to its owner.
  -- CR 901.12c: each member's, for a planar source in Two-Headed Giant
  -- (Plane.planarYous), Academy at Tolaria West's "discard your hand" --
  -- data/scenarios/planechase/cr-901-12c-academy-at-tolaria-west-s-chaos-discards-each-member-s-hand.json.
  -- A move reads the controller's own hand instead (CR 810.5,
  -- Resolve.Arms.Zones.moveToZone).
  ObjectRef.EachCardInYourHand -> Foldable.concatMap (\you -> Game.cardsIn Zone.Hand you gs) (Plane.planarYous source controller gs)
  -- The arm above's zones under EachCardInGraveyard's scope and filter: CR
  -- 109.2a's reading again, over the hands or libraries Target.zoneScopePlayers
  -- names rather than the resolving controller's hand alone. In APNAP order (CR
  -- 608.2f) across seats, and within a seat in the zone's own order: a hand's,
  -- which no rule reads (CR 402.3), or a library's, top card first, which CR
  -- 401.2 keeps players from looking at or changing. The narrowing does not
  -- reorder, and the cards that did not match stay where they were. CR 400.12
  -- is what makes "from your library" name every card in it, and CR 108.2
  -- keeps a token out (Game.cardsIn).
  --
  -- NOT a search (CR 701.23a) and so no shuffle (CR 701.24): no producer's
  -- text says "search" or "find", so CR 701.23b's "isn't required to find" and
  -- CR 701.23f's search triggers have nothing to reach.
  --
  -- effectContext and NOT Filter.contextFor, so the resolution's own slot
  -- bindings and their CR 201.2a names ride along and a filter reading a slot is
  -- not vacuously False here. PROVED by Parun.ResolveSpec's Hour of Glory cases:
  -- its sweep is Filter.Shares Name Bound over the target the FIRST clause exiled,
  -- so swapping in a bare Filter.contextFor exiles nothing. The sibling sweeps
  -- are written the same way for the reason spelled out at EachMatching above.
  ObjectRef.EachCardInHiddenZone (EachCardInHiddenZone.MkEachCardInHiddenZone hidden scope mFilter) ->
    let context = effectContext gs resolving controller source legal (slotBindings resolving gs)
        inZone = case hidden of
          HiddenZone.Hand -> Zone.Hand
          HiddenZone.Library -> Zone.Library
        held pid =
          let cards = Game.cardsIn inZone pid gs
           in maybe cards (\filter_ -> Filter.amongCandidates context (Projection.viewsOf gs) filter_ cards) mFilter
     in Foldable.concatMap held (Target.zoneScopePlayers (Plane.rangePerspective source controller gs) (Just controller) legal scope gs)
  -- Every zone at once, so no APNAP order to impose: ascending id, the objects
  -- map's own order. CR 108.2 keeps a token and a copy out of "card";
  -- Game.isCardObject is that classification, a regression fence rather than a
  -- proved line: the only copy a board here offers the Filter is a spell copy
  -- under Glimmervoid Basin, whose "spell" names it anyway.
  -- data/scenarios/static-discharge-intensifies.json proves the owner test (the
  -- Filter's HeldBy Owner) and the reach into a hand.
  --
  -- Less a phased-out permanent (CR 702.26b), which stays in the objects map:
  -- data/scenarios/archenemy/i-am-never-alone-copies-no-phased-out-commander.json.
  ObjectRef.EachCard filter_ ->
    let context = effectContext gs resolving controller source legal (slotBindings resolving gs)
        viewOf = Projection.viewsOf gs
        admitted oid _ = Map.notMember oid (GameState.phasedOut gs) && Game.isCardObject oid gs && Filter.matches context (viewOf oid) filter_
     in Map.keys (Map.filterWithKey admitted (GameState.objects gs))
  -- CR 607.2a's linked set: the cards Game.linkedPile files against this
  -- effect's SOURCE, which a stated Filter then narrows. `source` and not
  -- `resolving`, since rule 607.2a links two abilities of one OBJECT and for a
  -- dies trigger the two ids differ. CR 400.1 makes exile one SHARED zone -- no
  -- player to ask, and no APNAP sort, so ascending id and thus arrival order.
  --
  -- Only what the exiling abilities paired with the RESOLVING one exiled
  -- (Binding.isLinkedExile): a printed reader skips what an ability acquired
  -- from an exiled card exiled, and an acquired one reads only its own pair's
  -- (CR 607.5). data/scenarios/wormfang-crab-returns-only-what-its-own-trigger-exiled.json
  -- is the proof.
  --
  -- Rule 607.2a's wording ALONE: an ability referring back to what its own
  -- earlier instruction exiled is CR 400.7j in CR 608.2c's written order, and
  -- names the slot that instruction bound instead -- Hanweir Battlements' "exile
  -- them, then meld them into Hanweir, the Writhing Township" is that printing,
  -- and its Meld reads an InSlot.
  --
  -- A NAMED pile is the cards that one ability exiled: CR 607.2a links the
  -- reference to it, so another exiling ability of the same object is not
  -- read. Parun.ResolveSpec's "CR 607.2a Synthetic Split Reliquary returns only
  -- what its warden ability exiled" is what proves it.
  --
  -- The TOP card is the pile's first, linkedPile answering in arrival order,
  -- which a shuffled move takes from Prompt.Shuffle (CR 701.24a).
  -- data/scenarios/parallel-thoughts-replaces-a-draw-with-the-top-card-of-its-pile.json
  -- proves it.
  ObjectRef.EachCardInExiledPile (EachCardInExiledPile.MkEachCardInExiledPile pile mFilter top departed) ->
    let context = effectContext gs resolving controller source legal (slotBindings resolving gs)
        viewOf = Count.orLastKnown (Just . Projection.viewsOf gs) gs
        stated oid = case mFilter of
          Nothing -> True
          Just filter_ -> maybe False (\view -> Filter.matches context view filter_) (viewOf oid)
        reader = resolvingAbilityName resolving gs
        acquisition = Game.readingAcquisition resolving source gs source
        held
          | departed = Set.toAscList (Game.everExiled reader acquisition pile source gs)
          | otherwise = Game.linkedPile (Just controller) reader acquisition pile source gs
     in (if top then take 1 else id) (filter stated held)
  -- CR 702.99b's relation, the arm above's shape over GameState.encoded. Keyed
  -- on the source's id alone, so a trigger whose creature has since left still
  -- finds the card it last had encoded (CR 608.2h).
  ObjectRef.EachCardEncodedOnSource mFilter ->
    let context = effectContext gs resolving controller source legal (slotBindings resolving gs)
        viewOf = Projection.viewsOf gs
        stated oid = case mFilter of
          Nothing -> True
          Just filter_ -> Filter.matches context (viewOf oid) filter_
     in filter
          (\oid -> Map.lookup oid (GameState.encoded gs) == Just source && stated oid)
          (Set.toList (GameState.exile gs))
  -- CR 109.2b's reading of a description carrying the word "spell" -- the
  -- stack, not the battlefield. Game.isSpell keeps the abilities sharing the
  -- zone out (CR 112.1), a classification of the object's kind and not of its
  -- identity. In the STACK's own order, top first (CR 405.2), not APNAP: one
  -- shared zone has an order the rules already read. Read LIVE (CR 608.2h). In
  -- Grand Melee, the resolving object's own marker's stack
  -- (docs/decisions/which-stack-and-turn-a-resolving-grand-melee-object-names.md).
  ObjectRef.EachSpell filter_ ->
    let context = effectContext gs resolving controller source legal (slotBindings resolving gs)
        viewOf = Projection.viewsOf gs
     in filter
          (\oid -> Game.isSpell oid gs && Filter.matches context (viewOf oid) filter_)
          (TurnRegisters.stack (GameState.turn gs))
  -- CR 113.9's second sentence, "effects that specifically counter abilities":
  -- the arm above with Game.isAbility in place of Game.isSpell, the SIBLING
  -- classification and never its complement. A mana ability is never here to be
  -- swept (CR 605.3b), and a static ability never uses the stack at all (CR
  -- 113.9). Same order, top first (CR 405.2), and read LIVE (CR 608.2h).
  ObjectRef.EachAbility filter_ ->
    let context = effectContext gs resolving controller source legal (slotBindings resolving gs)
        viewOf = Projection.viewsOf gs
     in filter
          (\oid -> Game.isAbility oid gs && Filter.matches context (viewOf oid) filter_)
          (TurnRegisters.stack (GameState.turn gs))
  -- CR 405.1's whole zone: the two arms above without their classification, since
  -- a sentence naming spells AND abilities names everything the stack holds. Same
  -- order, top first (CR 405.2), and read LIVE (CR 608.2h).
  ObjectRef.EachOnStack filter_ ->
    let context = effectContext gs resolving controller source legal (slotBindings resolving gs)
        viewOf = Projection.viewsOf gs
     in filter
          (\oid -> Filter.matches context (viewOf oid) filter_)
          (TurnRegisters.stack (GameState.turn gs))
  -- Names players and so no objects at all.
  ObjectRef.Players _ -> []
  -- CR 401.2's ordered pile, whose head is the top (CR 121.1). The depth is taken
  -- from EACH named library, top first, and a shorter library gives what it has
  -- (CR 609.3). Restricted to the players still in the turn order and delivered in
  -- it (CR 608.2f, CR 101.4), which also drops a player CR 800.4 removed.
  --
  -- The depth is a Quantity evaluated HERE (CR 608.2h), off the announcement CR
  -- 601.2b left on the resolving object -- which is why `resolving` rather than
  -- `source` is the announcedOn id -- and once PER LIBRARY, with that library's
  -- player as the recipient: Warp World's "each player ... reveals that many
  -- cards" is each player's own count. A depth that will not evaluate, or
  -- evaluates negative, is ZERO cards (CR 107.2, 107.1b): a REGRESSION FENCE, since
  -- making the fallback 5 leaves the suite green.
  --
  -- CARDS, so a token waiting in the library for CR 704.5d (CR 111.7) is passed
  -- over rather than counted towards the depth -- Warp World's 2009-10-01 ruling.
  -- Proved by data/scenarios/warp-world-counts-a-token-but-reveals-only-cards.json.
  --
  -- The Bottom end counts the same way from the pile's other end (The Temporal
  -- Anchor), the cards named top first all the same.
  ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary player count deck end) ->
    let named = playerRefPlayers legal resolving source controller gs player
        viewOf = effectViewOf resolving source legal gs
        context = effectContext gs resolving controller source legal (slotBindings resolving gs)
        depth pid = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf (context {Filter.recipient = Just pid}) gs resolving source (Quantity.forCandidate pid count))
        fromEnd pid = case end of
          LibraryPosition.Top -> List.genericTake (depth pid)
          LibraryPosition.Bottom -> List.reverse . List.genericTake (depth pid) . List.reverse
     in Foldable.concatMap
          (\pid -> fromEnd pid (deckCards deck pid gs))
          (filter (\x -> Foldable.elem x named) (Game.apnapOrder gs))
  -- The arm above's walk with its Quantity counting MATCHES rather than cards:
  -- the same prefix of CR 401.2's ordered pile taken from its head (CR 121.1),
  -- ended by the card whose match brings the tally up to the count instead of by
  -- a counted depth. That card is IN the prefix, which is what Treasure Hunt's
  -- "until you reveal a nonland card" and Open the Way's "until you reveal X land
  -- cards" both say -- the walk stops having reached it, not before it.
  --
  -- Each match adds its weight, read against that card's projection: 1 for a
  -- tally of matches, the card's mana value (CR 202.3) for Improvisation
  -- Capstone's total, where a land adds 0 and the walk goes on past it. An
  -- unevaluable or negative weight adds nothing (CR 107.2, 107.1b). Proved by
  -- data/scenarios/improvisation-capstone-exiles-until-total-mana-value-4.json.
  --
  -- A library whose matches fall short of the count is given up whole (CR 609.3),
  -- which `walkDown` does by running out of cards; the rest of the instruction is
  -- then performed on all of it (CR 101.3). An empty library names nothing, for
  -- the same reason, and so does a count of zero -- an unevaluable or negative
  -- one being clamped to zero here (CR 107.2, 107.1b), the arm above's clamp.
  --
  -- Per named library and in APNAP order, the arm above's fold, so "each
  -- player's" walks each pile separately rather than one across the table. The
  -- Filter is matched against each card's own projection as the walk reaches it
  -- (CR 608.2c) -- the context is this resolution's, so a filter reading a slot
  -- this resolution bound sees it. Cards only, the arm above's reason.
  --
  -- A cap ends the walk after that many cards whether or not the count is
  -- reached, whichever comes first (Thought Dissector); it is clamped like the
  -- count. Proved by data/scenarios/thought-dissector-stops-after-x-cards.json.
  ObjectRef.TopOfLibraryUntil (TopOfLibraryUntil.MkTopOfLibraryUntil player filter_ weight count cap deck) ->
    let named = playerRefPlayers legal resolving source controller gs player
        viewOf = effectViewOf resolving source legal gs
        context = effectContext gs resolving controller source legal (slotBindings resolving gs)
        clamped q = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs resolving source q)
        wanted = clamped count
        viewOfCard = Projection.viewsOf gs
        matches oid = Filter.matches context (viewOfCard oid) filter_
        weighs oid = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs resolving oid weight)
        walkDown remaining oids =
          if remaining <= (0 :: Natural.Natural)
            then []
            else case oids of
              [] -> []
              oid : rest -> oid : walkDown (if matches oid then remaining - min remaining (weighs oid) else remaining) rest
        walk pid = walkDown wanted (maybe id (List.genericTake . clamped) cap (deckCards deck pid gs))
     in Foldable.concatMap walk (filter (\x -> Foldable.elem x named) (Game.apnapOrder gs))
  -- CR 404.1's ordered pile, whose top is the NEWEST arrival -- the LAST member,
  -- the opposite end from the two library walks above, because
  -- Game.insertIntoZone appends a graveyard arrival where it prepends a library
  -- one; Game.topDown reads it from that end. TopOfLibrary's depth and clamp,
  -- per named graveyard in APNAP order over the players still in the turn order
  -- (CR 608.2f, CR 101.4); a graveyard shallower than the depth is given up whole
  -- (CR 609.3, Phyrexian Grimoire's 2004-10-04 ruling). No prompt: CR 404.2 keeps
  -- a graveyard's order out of the players' hands, so a depth names exactly those
  -- cards. The depth counts only the cards matching the Filter, each against its
  -- own projection (CR 608.2h), so Corpse Dance's "top creature card" passes over
  -- the noncreature cards above it. Proved by
  -- data/scenarios/corpse-dance-returns-the-top-creature-card-past-a-newer-noncreature.json.
  -- The Bottom end counts the same way from the oldest arrival (Phyrexian
  -- Furnace), proved by
  -- data/scenarios/phyrexian-furnace-exiles-the-bottom-card-not-the-top.json.
  ObjectRef.TopOfGraveyard (TopOfGraveyard.MkTopOfGraveyard player count filter_ end) ->
    let named = playerRefPlayers legal resolving source controller gs player
        viewOf = effectViewOf resolving source legal gs
        context = effectContext gs resolving controller source legal (slotBindings resolving gs)
        depth pid = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf (context {Filter.recipient = Just pid}) gs resolving source (Quantity.forCandidate pid count))
        matches oid = Filter.matches context (Projection.viewsOf gs oid) filter_
        fromEnd pid = case end of
          LibraryPosition.Top -> List.genericTake (depth pid)
          LibraryPosition.Bottom -> List.reverse . List.genericTake (depth pid) . List.reverse
     in Foldable.concatMap
          (\pid -> fromEnd pid (filter matches (Game.topDown Zone.Graveyard pid gs)))
          (filter (\x -> Foldable.elem x named) (Game.apnapOrder gs))
  -- A card somebody CHOOSES is a QUESTION, and this function cannot ask one;
  -- Resolve.Effect.askingObjects does, ChosenPermanents' note above.
  ObjectRef.ChosenCardInGraveyard {} -> []
  ObjectRef.ChosenCardInHand {} -> []
  ObjectRef.ChosenCardFromAmong {} -> []
  -- The arm above's plural, and answered HERE rather than deferred, which is the
  -- whole difference between them: "all land cards revealed this way" asks
  -- nobody anything, so every opcode reading this function gets the set. The
  -- members are InSlot's own read of the slot -- the arm at the head of this
  -- case, so the sentence naming the matches and a later one naming the rest
  -- cannot see different groups -- narrowed by the ref's Filter against each
  -- member's CR 613 projection, matched when the effect executes (CR 608.2h) in
  -- this effect's own context (CR 109.5). The group's mint order survives, which
  -- CR 608.2f leaves standing.
  ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong slot filter_) ->
    matchingFromAmong legal resolving controller source gs filter_ $
      objectRefObjects legal resolving controller source gs (ObjectRef.InSlot slot)
  -- LEFT STANDING it names nothing: baked as its grant applies
  -- (Resolve.Common.bakeAtGrant).
  ObjectRef.AtGrant _ -> []
  -- CR 607.2a: only the cards still in the exile zone, one that left being a
  -- new object (CR 400.7), so its last known information is never read:
  -- data/scenarios/massimo-the-magician-s-creature-copies-nothing-once-the-exiled-card-is-gone.json
  -- proves it.
  ObjectRef.Specific oids -> filter (\oid -> Maybe.isJust (Game.lookupObject oid gs)) (Set.toList oids)
  -- Randomness, answered for real by Resolve.Effect.askingObjects.
  ObjectRef.RandomCard _ -> []
  ObjectRef.RandomCardInGraveyard _ -> []
  ObjectRef.OneAmong _ _ -> []

-- The CARDS in one player's library, top first (CR 401.2): a token shuffled in
-- is there until CR 704.5d removes it (CR 111.7), and is not a card.
libraryCards :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
libraryCards = Game.cardsIn Zone.Library

-- The cards in one player's library, or in their side deck of this kind, top
-- first (CR 401.2 / 901.3).
deckCards :: Maybe SideDeck.SideDeck -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
deckCards deck pid gs = case deck of
  Nothing -> libraryCards pid gs
  Just kind -> Game.sideDeckOf kind (Plane.deckHolder kind pid gs) gs

-- The cards in ONE player's graveyard matching the filter, in ascending
-- ObjectId. The filter is matched in THIS EFFECT's context -- the caller's, so
-- CR 109.5's "you" is the resolving controller rather than whoever is choosing,
-- and the resolution's own slots ride along: Deadly Brew's "another permanent
-- card" reads `IsBound` over the slot its own sacrifice defined, which a bare
-- contextFor would answer False for on every candidate.
graveyardCardsOf :: Filter.Context -> GameState.GameState -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
graveyardCardsOf context gs pid filter_ =
  let viewOf = Projection.viewsOf gs
   in List.sort
        ( filter
            (\oid -> Filter.matches context (viewOf oid) filter_)
            (Game.cardsIn Zone.Graveyard pid gs)
        )

-- The cards in ONE player's hand matching the filter: graveyardCardsOf one zone
-- over. The filter is matched in THIS EFFECT's context, so `controller` is CR
-- 109.5's "you" rather than whoever is choosing. An OfEachOtherCandidate operand
-- compares within this one hand (CR 608.2d, Filter.amongCandidates): Draconic
-- Fealty's "a card with the greatest mana value among cards in their hand".
--
-- NOT sorted, where the graveyard sibling sorts: the candidates keep the zone's
-- own order, which no rule reads (CR 402.3). Narrowing must not reorder.
handCardsOf :: Filter.Context -> GameState.GameState -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
handCardsOf context gs pid filter_ =
  let viewOf = Projection.viewsOf gs
   in Filter.amongCandidates context viewOf filter_ (Game.cardsIn Zone.Hand pid gs)

-- The cards in ONE player's library matching the filter: handCardsOf one
-- hidden zone over, and SORTED, graveyardCardsOf's order: CR 401.2 keeps the
-- library's order from everyone, so the candidates must not carry it.
libraryCardsOf :: Filter.Context -> GameState.GameState -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
libraryCardsOf context gs pid filter_ =
  let viewOf = Projection.viewsOf gs
   in List.sort
        ( filter
            (\oid -> Filter.matches context (viewOf oid) filter_)
            (Game.cardsIn Zone.Library pid gs)
        )

-- The cards in ONE player's hidden zone matching the filter: handCardsOf or
-- libraryCardsOf, each keeping its own order.
hiddenCardsOf :: HiddenZone.HiddenZone -> Filter.Context -> GameState.GameState -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
hiddenCardsOf zone = case zone of
  HiddenZone.Hand -> handCardsOf
  HiddenZone.Library -> libraryCardsOf

-- The objects a Create bound into `slot` as a GROUP, read off the RESOLVING
-- stack object's live bindings rather than out of `chosen`, which projects CR
-- 601.2c's targets only. Live is what lets a later effect of the same resolution
-- name what an earlier Create minted.
--
-- A Just here wins over the slot's target, which would skip a CR 608.2b
-- re-validation. A payment of several objects carries both fields, naming the
-- same objects, and is never a declared target; otherwise a Parun.CardSpec lint
-- ("no delayed ability declares a target slot under a name its card defines")
-- rules the case out, so this arm never actually chooses.
--
-- Less a phased-out member (CR 702.26b), which every reader of a group owes:
-- thatcher-revolt-phased-out-token-outlives-the-sacrifice is the board.
slotGroup :: SlotName.SlotName -> ObjectId.ObjectId -> GameState.GameState -> Maybe (Seq.Seq ObjectId.ObjectId)
slotGroup slot resolving gs = Seq.filter (\x -> Map.notMember x (GameState.phasedOut gs)) <$> Binding.objectsOf slot (resolvingBindings resolving gs)

-- What an attach to a slot may move to: every object of a group binding, a
-- definition and so never a target (CR 115.10a), or else the one legal
-- recipient. Shared by the attaching arms and CR 608.2d's offer.
attachDestinations :: SlotName.SlotName -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> [Recipient.Recipient]
attachDestinations slot resolving legal gs = case fmap Foldable.toList (slotGroup slot resolving gs) of
  Just group@(_ : _) -> fmap Recipient.ToObject group
  _ -> Maybe.maybeToList (legalOne slot legal)

-- The bindings of the object whose own resolution this is, live while it is still
-- on the stack and CR 608.2h's last known information once it is not.
--
-- A spell that MOVES ITSELF is the whole reason for the second half: CR 201.5 lets
-- Chronomantic Escape's "exile Chronomantic Escape with three time counters on it"
-- name the resolving spell, and CR 400.7 then deletes the id the clause after it
-- would read its slots off -- including the slot the move itself just defined.
-- Snapshots.stackArchive is the reading the funnel filed as the object left the
-- stack, which is that object's bindings as of the move.
--
-- Map.adjust over BOTH maps is the writer's side of the same fact
-- (Parun.Engine.Resolve.Common's overHolderBindings), so the two cannot drift; the
-- READ prefers the live board, since rule 702.50a's epic files its archive entry
-- while the spell is still on the stack and that entry must not answer for it.
resolvingBindings :: ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding
resolvingBindings resolving gs = case Game.lookupObject resolving gs of
  Just obj -> Object.bindings obj
  Nothing -> maybe Map.empty Object.bindings (Map.lookup resolving (Snapshots.stackArchive (GameState.snapshots gs)))

-- The context every effect of a resolution evaluates its quantities and its
-- ref-borne filters in: CR 109.5's "you" is the resolving controller, the source
-- frames CR 113.7, and the resolution's slots ride along through
-- Projection.framedBySlots, the filler a target slot's own filter is matched
-- through too (Parun.Engine.Target.slotContext).
--
-- Of the TARGET half, only the recipients CR 608.2b left LEGAL: an illegal
-- target is one "it fails to determine any such information" about, so it
-- drops out of every slot-derived field. A slot naming several legal objects
-- names all of them (Binding.objectsBySlot): Command the Dreadhorde's "the total
-- mana value of those cards" reads both its targets, which the scenario
-- "CR 601.2c Command the Dreadhorde deals damage equal to the total mana value
-- of both its targets" in data/scenarios/target proves.
--
-- The GROUP half comes in beside `legal` rather than through it: CR 115.10a makes
-- a group a definition and never a target, so it owes CR 608.2b nothing and is
-- read live off the resolving object (slotBindings) instead, as CR 608.2c's
-- clauses in order want -- a slot an earlier clause defined is visible to a
-- later one. The AMOUNTS ride the same live read, which is why the parameter is
-- the whole binding map rather than the groups alone: a number an earlier
-- clause stamped (bindAmountSlot) is on the resolving object exactly as a group
-- is.
--
-- CR 607.2d's CHOSEN values -- CR 201.4's names, CR 105.2's colour and CR 205.3's
-- creature type -- come from Parun.Engine.Projection.framedWith, with the
-- source's projected characteristics (CR 702.85a's cascade, CR 702.60a's
-- ripple), and this is their only filler on the resolution side -- the search filter's and the mill tally's
-- alike, which each overlaid the names for themselves until Petra Sphinx wanted
-- them at an ObjectRef's own filter too, see #2992. What holds a CARD to the
-- positions this fills is Parun.FilterPositionLintSpec, not this function.
effectContext :: GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName Binding.Type.Binding -> Filter.Context
effectContext gs resolving controller source legal bindings =
  -- CR 115.1's "could target", for Beamsplitter Mage's "choose one of those
  -- creatures" (framedByRetargets).
  framedByRetargets gs bindings . framedByMana bindings $
    Projection.framedBySlots
      gs
      (Binding.recipientsBySlot legal bindings)
      -- CR 607.2d: the SOURCE's choices (CR 113.7), read LIVE for the group
      -- half's reason: CR 608.2c has the clauses carried out in order, so the
      -- name an earlier clause chose is part of the state a later one is read
      -- against -- Petra Sphinx's "if that card has the chosen name" over the
      -- card its own reveal bound. CR 608.2h's last-known reader is inside
      -- choicesOf, for the source that has already left (Conjurer's Ban).
      -- Brass Herald's "creature cards of the chosen type revealed this way" is
      -- the chosen subtype's proof (Parun.ResolveSpec). CR 607.5: only the choices
      -- of the abilities the resolving one came with (Game.readingAcquisition).
      (Projection.framedWith (SourceContext.choicesOf (Game.readingAcquisition resolving source gs source) source gs) source gs (Filter.contextIn gs (Just controller) (Just source)))
        { -- CR 608.2c: the numbers earlier clauses of THIS resolution stamped on
          -- slots, for the Filter.Measures operand that compares a candidate
          -- against one (AmountInSlot) -- Localized Destruction's "power equal to
          -- the amount of {E} paid this way". Live off the resolving object, the
          -- group half's own read, so a clause reads what the clause before it bound.
          Filter.boundAmounts = Map.mapMaybe Binding.Type.amount bindings,
          Filter.slotStickers = Map.mapMaybe Binding.Type.sticker bindings,
          Filter.slotVotes = Map.mapMaybe Binding.Type.votes bindings,
          -- CR 607.5: the resolving ability's own name, so what it means by
          -- "exiled with" its source is its own pair's. A REGRESSION FENCE: no
          -- ability in data/cards/ an object can acquire reads a quantity or a
          -- filter of its pile as it resolves; its EachCardInExiledPile is
          -- objectRefObjects' own resolvingAbilityName read.
          Filter.reader = resolvingAbilityName resolving gs,
          -- CR 107.2 / 208.3: an amount over a noncreature's missing power or
          -- toughness reads 0 for that operand (Drizzt Do'Urden made an
          -- enchantment by One with the Stars).
          Filter.zeroMissingPowerToughness = True,
          Filter.recallsDeparted = True,
          -- CR 601.2h / 602.2b: what paid for the resolving object itself, an
          -- activation's record being on the ability and not its source
          -- (Object.manaSpent).
          Filter.spentColors = spentColorsOf resolving gs,
          -- CR 106.7, read as the instruction is followed (CR 608.2c): Mana
          -- Web's scenarios prove it.
          Filter.couldProduce = Production.couldProduce gs
        }

-- CR 106.1a / 106.12a: a slot holding mana has that mana's colours, for Shares
-- Color Bound -- C.A.M.P.'s "shares a color with the mana that land produced".
--
-- Unprinted: a slot's mana compared outside a clause's own "if";
-- Parun.FilterPositionLintSpec's "CR 106.12a no card compares colors with a
-- slot's mana outside a clause's condition" keeps it out of card data.
framedByMana :: Map.Map SlotName.SlotName Binding.Type.Binding -> Filter.Context -> Filter.Context
framedByMana bindings context =
  context {Filter.slotColors = Map.unionWith Set.union (Filter.slotColors context) (Map.mapMaybe (fmap ManaSymbolText.colorsOf . Binding.Type.mana) bindings)}

-- CR 106.1a: the colours of the mana spent to cast or activate the resolving
-- spell or ability, none for an object nothing paid for.
spentColorsOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set Color.Color
spentColorsOf resolving = maybe Set.empty (ManaSymbolText.colorsOf . Object.manaSpent) . Game.lookupObject resolving

-- effectContext with `slot` naming `oid` alone, for an effect applied once per
-- object -- CR 701.10b's "that creature" under ModifyTarget's `each`. Re-framed
-- through Projection.framedBySlots with the narrowed map rather than by
-- overriding slotObjects, so every slot-derived field (names, controllers,
-- toughness) reads that one object too.
effectContextNaming :: SlotName.SlotName -> ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName Binding.Type.Binding -> Filter.Context
effectContextNaming slot oid gs resolving controller source legal bindings =
  Projection.framedBySlots
    gs
    (Map.insert slot (Set.singleton (Recipient.ToObject oid)) (Binding.recipientsBySlot legal bindings))
    (effectContext gs resolving controller source legal bindings)

-- Every object a resolution's TARGET slots name, CR 608.2b's legal ones only:
-- what effectViewOf below answers through CR 608.2h's last-known reader.
effectTargetObjects :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set ObjectId.ObjectId
effectTargetObjects = foldMap (Set.fromList . Maybe.mapMaybe Recipient.objectOf . Set.toList)

-- The GROUP bindings a resolution has made so far, read LIVE off the resolving
-- object (CR 608.2c): a slot an earlier clause of this same resolution defined is
-- part of the state a later one is read against, which is exactly what "from
-- among them" needs. By the name the effect wrote, as slotGroup above reads it.
slotBindings :: ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding
slotBindings = resolvingBindings

-- CR 608.2h's reader for one resolution: Projection.viewWithLastKnown, which
-- answers the SOURCE off its last known information, widened to every object a
-- slot of this resolution names.
--
-- A TARGET is one: `legal` already omits a target CR 608.2b found illegal as
-- resolution began, so a slot's object that is gone now was moved by an earlier
-- instruction of this same resolution, and CR 608.2h answers it off its last
-- known information. Swords to Plowshares' "its power" is read after its own
-- exile; the scenario "CR 608.2h Swords to Plowshares gains its controller the
-- exiled creature's power" in data/scenarios/resolve proves it.
--
-- Binding.sacrificedPermanent is another -- CR 601.2h paid the cost as the
-- ability was activated, before it resolved, and CR 701.21a put the permanent
-- in a graveyard as a new object (CR 400.7) -- which is Jarad, Golgari Lich
-- Lord's "the sacrificed creature's power".
--
-- Binding.departedPermanent is a third, and CR 603.10a is why: what a
-- leaves-the-battlefield trigger says "it" about is the permanent as it last
-- existed on the battlefield, which CR 400.7 has already deleted by the time the
-- ability resolves. Resourceful Defense's "put those counters" reads its whole CR
-- 122.8 tally through here.
--
-- A member of a GROUP the resolution has bound so far is one too, read live off
-- `resolving`: a group names no target (CR 115.10a), so CR 608.2b never drops
-- it, and CR 608.2h answers a member that has left off its last known
-- information -- Consume's "its power", read off the permanent its edict
-- sacrificed (PlayerSacrifices.permanents).
--
-- Any other id keeps viewWithLastKnown's blank for a gone object.
effectViewOf :: ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> ObjectId.ObjectId -> Maybe Filter.View
effectViewOf resolving source legal gs =
  let named = effectTargetObjects (Binding.recipientsBySlot legal (slotBindings resolving gs))
   in \oid ->
        if Set.member oid named
          then Projection.viewWithLastKnownAnywhere gs oid
          else Projection.viewWithLastKnown source gs oid

-- The members of a group that a ref's own Filter matches: the shared half of "a
-- card from among them" and "all cards from among them", so the choice one makes
-- and the sweep the other takes cannot come apart.
--
-- Matched in THIS EFFECT's context -- CR 109.5's "you" is the resolving
-- controller and not whoever is choosing, and the resolution's own slot bindings
-- ride along -- against the CR 613 projection, so a card a continuous effect
-- made a creature is a creature card here. The caller's order survives, which
-- for a group is mint order (CR 608.2f).
--
-- Through effectViewOf, so a member that no longer exists answers from CR
-- 608.2h's last known information and one with none filed matches nothing:
-- Comeuppance's "damage from a creature source" asks it of a source that may
-- have left before its CR 615.5 rider runs, and
-- data/scenarios/damage-replacement/cr-608-2h-a-creature-source-that-has-left-is-still-a-creature-source-so-its-cont.json
-- proves it.
--
-- Through Filter.amongCandidates, so an Operand.OfEachOtherCandidate compares
-- each member against the other members the rest of the Filter admits (CR
-- 608.2c): Stronghold Gambit's "each creature card revealed this way with the
-- lowest mana value", proved by data/scenarios/stronghold-gambit/.
matchingFromAmong :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
matchingFromAmong = matchingFromAmongWith (const id)

-- matchingFromAmong with each member's view amended before the Filter reads it.
matchingFromAmongWith :: (ObjectId.ObjectId -> Filter.View -> Filter.View) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
matchingFromAmongWith amend legal resolving controller source gs filter_ members =
  let context = effectContext gs resolving controller source legal (slotBindings resolving gs)
      viewOf = effectViewOf resolving source legal gs
   in fmap fst (Filter.amongCandidates context snd filter_ (Maybe.mapMaybe (\oid -> fmap ((,) oid . amend oid) (viewOf oid)) members))

-- Every slot ONE target slot reads: its pool's, its filter's, and its CR 202.3
-- computed bound's. Its own name is not among them -- this is what the slot
-- READS, and CR 601.2c binds it only once it has been answered.
--
-- Its own function because a card declares a target slot in THREE places, and
-- each needs its own reader. Enumerated off the three types that hold one:
--
--   * Mode.targetSlots -- CR 601.2c's ordinary target, declared inside a mode.
--     modeSlots below folds this one, and the corpus lint that pairs a mode's
--     reads with its declarations is what consumes it.
--   * Face.enchant -- CR 303.4a's enchant slot, declared on the face BESIDE the
--     modes (Card.enchantSlotMap), so it is in no mode's declared set.
--   * Modification.GainEnchant -- the same slot GRANTED by a CR 613.1f layer 6
--     effect (Cloudform, the Licids, CR 702.103b's bestow). What answers it is
--     never the granting mode: the grant is a CR 611.2 continuous effect that
--     outlives the resolution that made it, so by the time CR 601.2c chooses for
--     a bestowed spell (Card.modesTargetSlotsGiven) or CR 303.4c's state-based
--     action re-reads CR 702.5a against a permanent, the announcement the grant
--     was written in is gone. Declaring the name would not rescue it.
--
-- The last two are one claim, and Parun.CardSpec's "an enchant slot reads no slot,
-- printed or granted" sweep is what states it: neither may read anything.
targetSlotSlots :: TargetSlot.TargetSlot -> Map.Map SlotName.SlotName SlotArity.SlotArity
targetSlotSlots slot =
  -- CR 601.2c's "that player" of a "for each opponent" slot is bound by the
  -- slot itself (Target.announcedSlots), so it is not a read of anything else;
  -- nor is the seat announcing it (SlotChooser.slot, Target.stampChoosers).
  maybe id (Map.delete . PlayerSlot.slot) (TargetSlot.perPlayer slot)
    . maybe id Map.delete (SlotChooser.slot =<< TargetSlot.chooser slot)
    $ joinSlots
      [ poolSlot (TargetSlot.pool slot),
        -- Every slot the slot's own FILTER names -- CR 603.2's "target artifact or
        -- enchantment that player controls" -- at the arity its atom reads it,
        -- so Graceful Takedown's "other target creature", Not (IsBound
        -- "enchanted"), reads its any-number sibling whole.
        maybeFilterSlots (TargetSlot.filter slot),
        maybeFilterSlots (TargetSlot.asCast slot),
        -- And every slot its CR 202.3 computed bound names -- Venerable Warsinger's
        -- "mana value X or less ... where X is the amount of damage this creature
        -- dealt to that player", whose X is the trigger's own event amount
        -- (Parun.Engine.Binding.eventAmount). Target.slotContext is what answers it,
        -- off the announcement the caller hands over.
        --
        -- What it buys is the pairing -- a card whose bound names an amount its
        -- CONDITION does not supply (Parun.Engine.Event.Binding.eventBindingSlots) is caught
        -- only because the read is reported here. No card in data/cards/ misauthors
        -- that pairing, so the proof is a planted one.
        --
        -- quantitySlots' WHOLE answer, which is what makes a bound naming a slot
        -- only through a PlayerRef buried inside the number ("mana value X or less,
        -- where X is the amount of life THAT PLAYER gained this turn") or through CR
        -- 400.7j's Scope.OverBound visible to the equality above.
        -- Parun.AbilitySlotLintSpec's "the lint itself catches a computed bound
        -- naming a slot through a player" is the case that proves it.
        maybe Map.empty quantitySlots (TargetSlot.amount slot),
        -- CR 601.2c's computed COUNT is a Quantity too, and names slots the same
        -- way its bound does, so it is reported beside it or a slot named only
        -- there would dangle.
        maybe Map.empty quantitySlots (SlotCount.quantity (TargetSlot.count slot)),
        -- CR 601.2d's divided total names slots the same way (Rolling Thunder's X).
        maybe Map.empty quantitySlots (TargetSlot.divided slot),
        -- CR 601.2c's total cap names slots the same way (Fire Lord Sozin's X).
        joinSlots (fmap quantitySlots (totalCapQuantities (TargetSlot.total slot))),
        -- And the seat a CR 115.1 chooser names through a binding -- Curse of
        -- Inertia's "that attacking player", Necrotic Plague's "its controller"
        -- -- which its condition must supply.
        maybe Map.empty (playerRefSlots . SlotChooser.player) (TargetSlot.chooser slot)
      ]

-- Every slot a whole MODE reads: every clause's (clauseSlots), and every slot
-- a target slot's own pool, filter or bound names.
modeSlots :: Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Map.Map SlotName.SlotName SlotArity.SlotArity
modeSlots mode =
  joinSlots
    [ joinSlots (fmap clauseSlots (Foldable.toList (Mode.clauses mode))),
      joinSlots (fmap targetSlotSlots (Map.elems (Mode.targetSlots mode)))
    ]

-- Every slot one CLAUSE reads: its effects', the payer CR 118.12a's "unless [a
-- player] pays" names, every slot that gate's own "for each" counts over, every
-- slot a gate's described cost reads a mana cost off, and every slot a CR
-- 701.46a "if" tests. A payer, multiplier, gate or asker slot no effect also
-- reads would otherwise dangle, and CR 702.33g's "that part of the ability"
-- (Parun.Engine.Cast.clauseTargetSlotNames) is the clause whole: Risk Factor's
-- target opponent is named only by its asker.
clauseSlots :: Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Map.Map SlotName.SlotName SlotArity.SlotArity
clauseSlots clause =
  joinSlots
    [ joinSlots (fmap slotsOf (Foldable.toList (Clause.effects clause))),
      -- The gate: CR 118.12 scopes a resolution cost to its clause.
      maybe Map.empty payGateSlots (Clause.payGate clause),
      -- The ASKER, for its reason: CR 603.5's "may" is scoped to a clause too,
      -- and Jungle Wayfinder's names the table rather than a slot -- but Risk
      -- Factor's names its target.
      case Clause.optionality clause of
        Optionality.Mandatory -> Map.empty
        Optionality.Optional ref _ -> playerRefSlots ref,
      -- The branch CHOOSER, for the same reason one rider over: CR 608.2d's
      -- announcement is scoped to a clause pair and its reference may name a
      -- slot.
      maybe Map.empty (playerRefSlots . OrElse.chooser) (Clause.orElse clause),
      -- The slot a per-member either-or walks (CR 608.2f).
      maybe Map.empty (\loop -> Map.singleton (OrElseLoop.members loop) SlotArity.Many) (OrElse.forEach =<< Clause.orElse clause),
      -- The CR 701.46a "if", which CR 608.2c lets read what an earlier clause of
      -- the same resolution bound: Psychic Miasma's "if a land card is discarded
      -- this way" counts over CR 400.7j's fold of the slot its first clause
      -- binds. A gate is the ONLY place a card may read a slot and perform
      -- nothing, so a read reported nowhere else dangles here.
      maybe Map.empty conditionSlots (Clause.condition clause)
    ]

-- Every slot a mode reads but those holding a number an earlier instruction of
-- the same clause worked out (workedOutSlots): what it is told. A clause's
-- instructions are followed together or not at all, in order (CR 608.2c), so
-- the earlier one has run.
outsideSlots :: Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set SlotName.SlotName
outsideSlots mode =
  let instruction (inside, outside) effect = (Set.union inside (workedOutSlots effect), Set.union outside (Set.difference (Map.keysSet (slotsOf effect)) inside))
      ofClause clause = Set.union (Map.keysSet (clauseSlots clause {Clause.effects = mempty})) (snd (Foldable.foldl' instruction (Set.empty, Set.empty) (Clause.effects clause)))
   in Set.union
        (Foldable.foldMap ofClause (Mode.clauses mode))
        (Foldable.foldMap (Map.keysSet . targetSlotSlots) (Mode.targetSlots mode))

-- The slots an instruction binds that hold a number worked out off the board
-- and nothing it did. Every other effect answers none, the safe direction: a
-- batch reading what it binds is still asked about (Engine.orderInert).
workedOutSlots :: Effect.Effect card ability -> Set.Set SlotName.SlotName
workedOutSlots effect = case effect of
  Effect.BindAmount payload -> Set.singleton (BindAmount.slot payload)
  _ -> Set.empty

-- Every slot a CR 118.12 gate reads, wherever it rides (a clause, or a CR
-- 608.2f loop's ForEach.payGate). Its payer; its "for each" multiplier
-- (Parun.Types.PayGate.perEach) and its chosen X (PayGate.x), which payGatePaidBy
-- evaluates against the resolution's own context, reported whole for targetSlotSlots' computed
-- bound's reason; and the slot a DESCRIBED cost reads its mana part off
-- (Parun.Types.CostBasis, Flash's "its mana cost reduced by {2}"), at arity ONE
-- since a slot naming several names no one mana cost and `describedCosts`
-- answers Nothing there rather than picking. Every slot a component of the cost
-- names, at arity ONE for the same reason: Warden of the Grove's endure puts its
-- counters on one creature (Parun.Engine.Cost.counterHolder). Not CR 107.3's X,
-- which the gate substitutes before any component reads it
-- (Parun.Engine.Resolve.Common.gateCostOf), so Warden's "endures X" reads no
-- slot.
payGateSlots :: PayGate.PayGate -> Map.Map SlotName.SlotName SlotArity.SlotArity
payGateSlots gate =
  let costSlots = Functor.getConst . Children.costChildren Children.costLeaves {Children.costSlot = \slot -> Functor.Const [slot]}
      costPlayers = Functor.getConst . Children.costChildren Children.costLeaves {Children.costPlayer = \ref -> Functor.Const [ref]}
      costFilters = Functor.getConst . Children.costChildren Children.costLeaves {Children.costFilter = \criterion -> Functor.Const [criterion]}
   in joinSlots
        [ playerRefSlots (PayGate.payer gate),
          maybe Map.empty quantitySlots (PayGate.perEach gate),
          joinSlots (fmap quantitySlots (foldMap Children.gateXQuantities (PayGate.x gate))),
          maybe Map.empty (oneSlot . CostBasis.slot) (PayGate.basis gate),
          joinSlots (fmap oneSlot (filter (/= Binding.variableX) (foldMap costSlots (CostChoice.unwrap (PayGate.cost gate))))),
          -- Tresserhorn's Lord, Returned's "have target opponent draw".
          joinSlots (fmap playerRefSlots (foldMap costPlayers (CostChoice.unwrap (PayGate.cost gate)))),
          -- A cost's Filters read too: Lamplight Phoenix's "exile it" is a
          -- Filter.IsBound at Binding.became.
          joinSlots (fmap filterSlotsOf (foldMap costFilters (CostChoice.unwrap (PayGate.cost gate))))
        ]

-- The slot a target pool draws its candidates from, if it draws them from one
-- (CR 400.1's per-player graveyard), read singly.
poolSlot :: Pool.Pool -> Map.Map SlotName.SlotName SlotArity.SlotArity
poolSlot pool = case pool of
  Pool.Creatures -> Map.empty
  Pool.Players -> Map.empty
  Pool.AnyTarget -> Map.empty
  Pool.Permanents -> Map.empty
  Pool.Spells -> Map.empty
  Pool.Abilities -> Map.empty
  Pool.SpellsAndPermanents -> Map.empty
  Pool.SpellsAndAbilities -> Map.empty
  Pool.PlayersAndPlaneswalkers -> Map.empty
  Pool.PermanentsAnd _ -> Map.empty
  Pool.CardsInGraveyard scope -> case scope of
    ZoneScope.Scoped _ -> Map.empty
    ZoneScope.InSlot slot -> oneSlot slot
    ZoneScope.ControllerOfBound slot blocker -> joinSlots (fmap oneSlot (slot : Foldable.toList blocker))
    ZoneScope.BoundPlayer _ -> Map.empty
  Pool.CardsInExile -> Map.empty
  Pool.CardsInAnte -> Map.empty
  -- The graveyard half's scope; the partner names no slot.
  Pool.CardsInGraveyardAnd _ scope -> case scope of
    ZoneScope.Scoped _ -> Map.empty
    ZoneScope.InSlot slot -> oneSlot slot
    ZoneScope.ControllerOfBound slot blocker -> joinSlots (fmap oneSlot (slot : Foldable.toList blocker))
    ZoneScope.BoundPlayer _ -> Map.empty

-- Every slot a TRIGGERED ability reads: each mode's (modeSlots), its shared
-- clauses', its CR 603.4 intervening "if"'s, and its fixed amounts'. CR
-- 805.4d's "refers to that player" is asked of it.
triggeredAbilitySlots :: TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Map.Map SlotName.SlotName SlotArity.SlotArity
triggeredAbilitySlots ability =
  joinSlots
    ( maybe Map.empty conditionSlots (TriggeredAbility.intervening ability)
        : modeSlots (Mode.MkMode {Mode.clauses = Modal.shared (TriggeredAbility.modal ability), Mode.targetSlots = Map.empty})
        : fmap (quantitySlots . BindAmount.quantity) (TriggeredAbility.fixed ability)
          <> fmap modeSlots (Foldable.toList (Modal.modes (TriggeredAbility.modal ability)))
    )

-- The quantities a conjure reads: its count, and a reference pick's bound
-- (Parun.Types.FromReference's amount).
conjureQuantities :: Conjure.Conjure card -> [Quantity.Type.Quantity]
conjureQuantities conjure =
  Conjure.quantity conjure : case Conjure.cards conjure of
    ConjureCards.Written {} -> []
    ConjureCards.Duplicate {} -> []
    ConjureCards.Reference from -> Maybe.maybeToList (FromReference.amount from)

-- The slot naming what a conjured card enters attached to (CR 303.4i).
conjureHost :: Conjure.Conjure card -> Maybe SlotName.SlotName
conjureHost conjure = case Conjure.destination conjure of
  ConjureDestination.Hand -> Nothing
  ConjureDestination.Library _ -> Nothing
  ConjureDestination.Graveyard -> Nothing
  ConjureDestination.Exile -> Nothing
  ConjureDestination.Battlefield entry -> ConjureEntry.attachedTo entry

-- The quantities a copy's original reads: a reference pick's bound
-- (Parun.Types.FromReference's amount).
originalQuantities :: CopyOriginal.CopyOriginal card -> [Quantity.Type.Quantity]
originalQuantities original = case original of
  CopyOriginal.OfObject {} -> []
  CopyOriginal.Named {} -> []
  CopyOriginal.Defined {} -> []
  CopyOriginal.AtRandom from -> Maybe.maybeToList (FromReference.amount from)

-- The numbers a copy's exceptions state, read in the resolution's own slots
-- (Common.settleCopyExceptions).
copyExceptionQuantities :: [CopyException.CopyException Quantity.Type.Quantity ability] -> [Quantity.Type.Quantity]
copyExceptionQuantities = foldMap (Functor.getConst . Children.copyExceptionChildren (Functor.Const . pure) Children.copyLeaves)

-- The quantities a named copy's names read: a reference pick's bound
-- (Parun.Types.FromReference's amount).
namedCopyQuantities :: OfferNamedCopy.OfferNamedCopy -> [Quantity.Type.Quantity]
namedCopyQuantities x = case OfferNamedCopy.names x of
  NamedCopySource.Unchosen {} -> []
  NamedCopySource.AtRandom from -> Maybe.maybeToList (FromReference.amount from)
  NamedCopySource.SameManaCostAs ref from -> objectRefQuantities ref <> Maybe.maybeToList (FromReference.amount from)

-- | CR 115.1's kind of the spell or ability `resolving` is, which CR 608.2b's
-- re-check and CR 115.7's and CR 707.10c's re-choices hand the targeting
-- funnel (Parun.Engine.TargetRestriction reads it). Every caller holds an object
-- it has just looked up on the stack, so the Spell an object of no kind gets is
-- never answered.
resolvingKind :: ObjectId.ObjectId -> GameState.GameState -> StackObjectKind.StackObjectKind
resolvingKind resolving gs = Maybe.fromMaybe StackObjectKind.Spell (Game.stackObjectKind resolving gs)

-- | CR 607.2a's name for the ability resolving as `resolving`: an activated or
-- triggered ability's name, which is how a linked reference names one of two
-- exiling abilities of an object, and how one another object lent names its
-- pair (Binding.isLinkedExile, CR 607.5). Nothing for every other kind of
-- object, none of which carries a name a reference could state.
resolvingAbilityName :: ObjectId.ObjectId -> GameState.GameState -> Maybe AbilityName.AbilityName
resolvingAbilityName resolving gs = abilityNameOf . Object.source =<< Game.lookupObject resolving gs

-- | resolvingAbilityName for a caller holding the object's source.
abilityNameOf :: Source.Source -> Maybe AbilityName.AbilityName
abilityNameOf src = case src of
  Source.OfAbility a -> ActivatedAbility.name (ActivatedAbilitySource.ability a)
  Source.OfTrigger t -> TriggeredAbility.name (TriggeredAbilitySource.ability t)
  Source.OfInherentTrigger _ -> Nothing
  Source.OfCard _ -> Nothing
  Source.OfSpellCopy _ -> Nothing
  Source.OfCardCopy _ -> Nothing
  Source.OfMeld _ -> Nothing
  Source.OfMerge _ -> Nothing
  Source.OfToken _ -> Nothing
  Source.OfEmblem _ -> Nothing

-- | CR 115.1: every target requirement the spell or ability resolving as
-- `resolving` could have, in every mode (Target.requirementsOf), with CR
-- 612.1's text changes applied as its own slots are. A spell's are its face's,
-- its enchant slot's and any spliced text's.
resolvingRequirements :: ObjectId.ObjectId -> GameState.GameState -> [TargetSlot.TargetSlot]
resolvingRequirements resolving gs = case Game.lookupObject resolving gs of
  Nothing -> []
  Just obj ->
    let ofModal = Target.requirementsOf Map.empty
        printed = case Object.source obj of
          Source.OfAbility a -> ofModal (ActivatedAbility.modal (ActivatedAbilitySource.ability a))
          Source.OfTrigger t -> ofModal (TriggeredAbility.modal (TriggeredAbilitySource.ability t))
          Source.OfInherentTrigger t -> ofModal (TriggeredAbility.modal (InherentTriggerSource.ability t))
          Source.OfCard _ -> spell
          Source.OfSpellCopy _ -> spell
          Source.OfCardCopy _ -> spell
          Source.OfMeld _ -> spell
          Source.OfMerge _ -> spell
          Source.OfToken _ -> spell
          Source.OfEmblem _ -> spell
        enchant = Map.union (Card.enchantSlotMapGiven (Projection.enchantOf resolving gs)) (Card.mutateSlotMapGiven (Object.mutating obj))
        spell =
          foldMap (Target.requirementsOf enchant . Face.spell) (Projection.spellFaceOf resolving gs)
            <> Map.elems (Game.splicedTargetSlots obj gs)
     in fmap (Projection.rewriteTargetSlot (Projection.textChangesAffecting resolving gs)) printed

-- A resolving spell's PROJECTED modes: only its chosen ones (CR 608.2c/700.2),
-- with every text change affecting it applied (CR 612). Modes rather than a flat
-- effect list because CR 603.5's "may" belongs to a clause within a mode.
--
-- The mode's TARGET SLOTS are rewritten by targetSlotsOf instead: CR 608.2b
-- re-reads them off the spell's face (Projection.spellFaceOf), which unions in
-- CR 303.4a's enchant slot and, for CR 702.96b's overloaded spell, drops them
-- all.
modesOf :: ObjectId.ObjectId -> GameState.GameState -> [(ModeInstance.ModeInstance, Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
modesOf oid gs = case Game.lookupObject oid gs of
  Nothing -> []
  Just obj -> case Projection.spellFaceOf oid gs of
    Nothing -> []
    Just face ->
      let chosen = Binding.modesOf (Object.bindings obj)
          changes = Projection.textChangesAffecting oid gs
          rewrite = Projection.rewriteEffect changes
          rewriteClause c =
            c
              { Clause.effects = fmap rewrite (Clause.effects c),
                -- A clause gate's Filters are printed words CR 612.1 changes.
                Clause.condition = fmap (Projection.rewriteCondition changes) (Clause.condition c)
              }
          rewriteMode m = m {Mode.clauses = fmap rewriteClause (Mode.clauses m)}
       in -- CR 702.47b: the spliced text after the spell's own, and CR 702.47c
          -- makes it the spell's text, so CR 612's changes reach it too.
          fmap (fmap rewriteMode) (Card.chosenModes chosen face <> Game.splicedModes obj gs)

-- The ref a Parun.Types.RestrictedCreatures names, when its Named arm does; the
-- Matching arm is a Filter, read by matchingSlots instead.
namedRefs :: RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef -> [ObjectRef.ObjectRef]
namedRefs restricted = case restricted of
  RestrictedCreatures.Named ref -> [ref]
  RestrictedCreatures.Matching _ -> []

-- The slots a Matching class's Filter reads (CR 611.2c), Search's reading; a
-- Named ref is reported at the head by namedRefs.
matchingSlots :: RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef -> Map.Map SlotName.SlotName SlotArity.SlotArity
matchingSlots restricted = case restricted of
  RestrictedCreatures.Named _ -> Map.empty
  RestrictedCreatures.Matching f -> filterSlotsOf f

-- CR 608.2b: a target can stop being legal because an effect changed the spell's
-- text, so the re-check measures the spell's own slots with CR 612.1's changes
-- applied. Off the face rather than off modesOf, which has no room for CR
-- 303.4a's enchant slot. Both readers -- the fizzle test and resolveSpellWith's
-- per-effect skip -- go through this, so they cannot disagree.
targetSlotsOf :: Object.Object -> ObjectId.ObjectId -> GameState.GameState -> Face.Face Card.Type.Card -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
targetSlotsOf obj oid gs face =
  if Keyword.castOverloaded (Object.castUsing obj)
    then
      -- CR 702.96b: a spell cast for its overload cost "won't require any
      -- targets", so CR 608.2b has nothing to re-read. The announcement dropped
      -- the same slots (Parun.Engine.Cast.castProposed), so this is agreement
      -- rather than a second reading.
      --
      -- A REGRESSION FENCE rather than a proved line: the announcement leaves
      -- the slot unbound, so every reader here already answers the same with the
      -- printed map -- mutating this arm away leaves Parun.CastSpec's Overload
      -- group green. stackTargetSlots' copy road (CR 707.10d's retarget) is what
      -- would observe it, and no test copies an overloaded spell.
      Map.empty
    else
      -- CR 608.2b: a "for each opponent" slot is re-judged per copy it bound.
      Target.boundCopies (Map.keysSet (Object.bindings obj)) $
        fmap
          (Projection.rewriteTargetSlot (Projection.textChangesAffecting oid gs))
          -- CR 303.4a's slot comes off the PROJECTION and not off `face`, which is
          -- the only reading that sees a granted enchant ability -- CR 702.103b
          -- gives a spell cast bestowed one, and its printed face declares none. A
          -- printed Aura's projection is seeded from that same printed list, so
          -- this is the wider read rather than a different one.
          --
          -- CR 702.47d's slots ride beside the face's: the spliced text is the
          -- spell's own (CR 702.47c), so its targets are re-checked with the rest.
          (Map.union (Card.modesTargetSlotsGiven (Projection.enchantOf oid gs) (Object.mutating obj) (Binding.modesOf (Object.bindings obj)) face) (Game.splicedTargetSlots obj gs))

-- The TARGETS a spell or ability on the stack currently has, per slot. Every
-- recipient-valued binding restricted to the slots the object actually declares
-- a target in: Binding.targetsOf reports the reserved ones too -- CR 109.5's
-- `you` above all -- and CR 115.10b says outright that "you" indicates no
-- target. Restricted for legalSlot's own reason as well: a slot declaring no
-- target was never targeted, so CR 608.2b has nothing to re-check there.
--
-- Read off the LIVE bindings rather than off what an announcement chose, which
-- is what makes it answer for a copy whose targets CR 707.10c has just changed.
targetsOnStack :: ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
targetsOnStack oid gs =
  Maybe.fromMaybe Map.empty $ do
    obj <- Game.lookupObject oid gs
    pure (Map.restrictKeys (Binding.targetsOf (Object.bindings obj)) (Map.keysSet (stackTargetSlots obj oid gs)))

-- CR 601.2c: the target slots an object on the stack declares, for whichever of
-- CR 707.10's three nouns it is. A CLASSIFICATION off the object's Source, like
-- Parun.Engine.Resolve.Common.copyOnStackOf and never which card it is.
--
-- A card-backed object reads its face (targetSlotsOf over Projection.spellFaceOf,
-- whose spell text is the copiable one, CR 707.2). An ability has no
-- card behind it -- CR 113.1c makes it an object in its own right, and
-- Game.cardOf answers Nothing for one -- so its slots come off the modal its
-- Source carries, which is where Parun.Engine.Activate announced them against and
-- where Parun.Engine.Stack's two ability arms read its modes at resolution.
--
-- CR 612.1's rewrite (Projection.rewriteTargetSlot) is applied on the card-backed
-- half alone, and that is agreement rather than an omission this reader makes:
-- the two roads an ability's slots already travel -- Parun.Engine.Activate's
-- announcement and Parun.Engine.Stack's resolution -- read the modal unrewritten,
-- so a rewrite here would describe a slot neither of them announced. Whenever CR
-- 612 does have to reach an ability on the stack, all three move together.
stackTargetSlots :: Object.Object -> ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
stackTargetSlots obj oid gs =
  let chosen = Binding.modesOf (Object.bindings obj)
      fromFace = maybe Map.empty (targetSlotsOf obj oid gs) (Projection.spellFaceOf oid gs)
      -- CR 603.2's player slots baked in, off the object's OWN bindings -- the
      -- map Parun.Engine.Engine.placeBorne baked with as the ability went on the
      -- stack, and which CR 707.10 copied onto a copy verbatim. Not optional:
      -- Filter.HeldByBound answers False wherever `matches` reaches it
      -- with no slotPlayers entry, so an unbaked slot admits nobody, and CR 707.10c's prompt would then be
      -- elided as "settled" while the copy silently kept the original's target
      -- (Questing Beast's "that player" under Lithoform Engine).
      baked = Target.bakeModal (Binding.playerSlots (Object.bindings obj))
      -- The per-player copies the announcement bound, as CR 608.2b reads them. A
      -- REGRESSION FENCE: no test copies or re-targets a per-player ability.
      copies = Target.boundCopies (Map.keysSet (Object.bindings obj))
   in case Object.source obj of
        Source.OfAbility a -> copies (Modal.Engine.modesTargetSlots chosen (baked (ActivatedAbility.modal (ActivatedAbilitySource.ability a))))
        Source.OfTrigger t -> copies (Modal.Engine.modesTargetSlots chosen (baked (TriggeredAbility.modal (TriggeredAbilitySource.ability t))))
        Source.OfInherentTrigger t -> copies (Modal.Engine.modesTargetSlots chosen (baked (TriggeredAbility.modal (InherentTriggerSource.ability t))))
        Source.OfCard _ -> fromFace
        Source.OfSpellCopy _ -> fromFace
        Source.OfCardCopy _ -> fromFace
        Source.OfMeld _ -> fromFace
        Source.OfMerge _ -> fromFace
        Source.OfToken _ -> fromFace
        Source.OfEmblem _ -> fromFace

-- CR 707.10d and CR 707.10e's shared test, and the whole of what either rule
-- leaves to arithmetic: for each candidate, the target maps the copy would carry
-- if EVERY instance of the word "target" named that candidate. A candidate that
-- cannot fill them all is dropped, which is rule 707.10d's last sentence -- "if
-- that player or object isn't a legal target for each instance of the word
-- 'target', a copy isn't created for that player or object" -- and rule
-- 707.10e's "the copy isn't created", the same test with one candidate. CR
-- 603.4's intervening "if" asks it too, through framedByRetargets below.
--
-- A slot the original filled with TWO targets keeps nobody, and that is the
-- rule rather than a shortcut: every one of the copy's targets must be the same
-- object, and one object cannot fill two instances of "target" in one slot.
--
-- Legality is measured against `judged`, the object the caller picks:
-- copyStatedTargets passes a hypothetical copy minted on a scratch board, while
-- copyForEachTargets and framedByRetargets pass the original. It is judged from
-- `perspective`'s seat, which each caller also names. Rule 707.10c's own
-- derivation, with the same seed: the slots being written are dropped from the
-- environment, so a sibling read is not answered off the target it is about to
-- replace.
--
-- A candidate is a player or an object (CR 115.1), matched against the offered
-- recipients by referent, since the pool that offers a permanent tags it
-- (Recipient.ToCreature) where the ref that named it did not.
--
-- An original that has left the stack is read as it last existed (CR 608.2h),
-- through lastKnownOriginal below.
copyRetargets :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [Recipient.Recipient] -> [(Recipient.Recipient, Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))]
copyRetargets perspective judged live candidates = Maybe.fromMaybe [] $ do
  let gs = lastKnownOriginal judged live
  obj <- Game.lookupObject judged gs
  let slots = stackTargetSlots obj judged gs
      current = targetsOnStack judged gs
      seed = Map.withoutKeys (Object.bindings obj) (Map.keysSet slots)
      fresh = Target.legalSets (resolvingKind judged gs) (resolvingAbilityName judged gs) (resolvingRequirements judged gs) (Just perspective) False seed judged slots gs
      takes candidate slot = Set.filter (Recipient.sameReferent candidate) (Map.findWithDefault Set.empty slot fresh)
      pick candidate =
        let chosen = Map.mapWithKey (\slot _ -> takes candidate slot) current
         in if not (Map.null current)
              && Foldable.and (Map.elems (Map.map ((== 1) . Set.size) current))
              && Foldable.and (Map.elems (Map.map ((== 1) . Set.size) chosen))
              && Target.jointlyCoherent (resolvingKind judged gs) (resolvingAbilityName judged gs) (resolvingRequirements judged gs) (Just perspective) seed judged slots chosen gs
              then Just (candidate, chosen)
              else Nothing
  pure (Maybe.mapMaybe pick candidates)

-- CR 608.2h: the board with a copy's ORIGINAL as it last existed. A spell that
-- has left the stack is put back into the object map off Snapshots.stackArchive,
-- in no zone's list, so every live reader of its face, slots, targets and
-- controller answers its last known information while nothing else on the board
-- can see it. A live original answers the board unchanged. data/scenarios/copy's
-- cr-608-2h-ivy-* (Ivy, Gleeful Spellthief) and cr-608-2h-zada-* prove the
-- stated and the for-each roads.
lastKnownOriginal :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
lastKnownOriginal original gs = case (Game.lookupObject original gs, Map.lookup original (Snapshots.stackArchive (GameState.snapshots gs))) of
  (Nothing, Just obj) -> gs {GameState.objects = Map.insert original obj (GameState.objects gs)}
  _ -> gs

-- CR 603.4 with CR 115.1 / 707.10e: `context` framed so Filter.CouldBeTargetedBy
-- asks copyRetargets' question of the object a slot of these bindings holds, so
-- an intervening "if" and the choice it guards (Beamsplitter Mage's "other
-- creatures that spell could target ... choose one of those creatures") cannot
-- disagree: both checks and effectContext frame through here. Judged from the
-- original's controller (CR 109.5), copyForEachTargets' seat, and off its last
-- known information where it has left the stack (CR 608.2h).
framedByRetargets :: GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding -> Filter.Context -> Filter.Context
framedByRetargets live bindings context =
  let objects = Binding.objectsOfSlots (Binding.recipientsBySlot (Binding.targetsOf bindings) bindings)
      couldTarget candidate original =
        let gs = lastKnownOriginal original live
         in case Game.lookupObject original gs of
              Nothing -> False
              Just obj -> not (Foldable.null (copyRetargets (Maybe.fromMaybe (Projection.defaultControllerOf obj) (Projection.controllerOf original gs)) original gs [candidate]))
   in context {Filter.slotCouldTarget = \slot candidate -> Foldable.any (couldTarget candidate) (Map.findWithDefault Set.empty slot objects)}

-- CR 701.8a / 608.2c: what this effect does toward what its spell destroys --
-- what Parun.Engine.Resolve.wouldDestroyOf reads off a spell for
-- Filter.WouldDestroy. Nothing for every other instruction, a destruction nested
-- inside another one included: Equinox's rulings (2004-10-04) count neither an
-- indirect destruction nor one only a choice or a game rule brings about, and a
-- nested one waits on its container's (Cleansing's "unless any player pays").
--
-- Casing on Effect here is a CLASSIFICATION, Parun.Engine.ManaAbility's posture:
-- every arm answers the one question in the type.
-- Exhaustive, not over Parun.Engine.Children: a classification, every atom judged by someone reading it.
foreseen :: Effect.Effect card ability -> Maybe (Foreseen.Foreseen ability)
foreseen effect = case effect of
  Effect.Destroy d -> Just (Foreseen.Destroys (Destroy.ref d))
  Effect.Abandon {} -> Nothing
  Effect.ActivateManaAbilities {} -> Nothing
  Effect.Adapt {} -> Nothing
  Effect.AddMana {} -> Nothing
  Effect.AddPhases {} -> Nothing
  Effect.AddStep {} -> Nothing
  Effect.AffectPlayers {} -> Nothing
  Effect.Airbend {} -> Nothing
  Effect.Amass {} -> Nothing
  Effect.Ante {} -> Nothing
  Effect.ArmDelayedTrigger {} -> Nothing
  Effect.Arrange {} -> Nothing
  Effect.AsYouCascade {} -> Nothing
  Effect.Assemble {} -> Nothing
  Effect.Assimilate {} -> Nothing
  Effect.Attach {} -> Nothing
  Effect.AttachAll {} -> Nothing
  Effect.AttachAsThoughCreature {} -> Nothing
  Effect.AttachBound {} -> Nothing
  Effect.AttachTarget {} -> Nothing
  Effect.AttachTargetToEach {} -> Nothing
  Effect.BecomeCopy {} -> Nothing
  Effect.BecomeMonarch {} -> Nothing
  Effect.BecomeProtector {} -> Nothing
  Effect.BecomesBlocked {} -> Nothing
  Effect.Bid {} -> Nothing
  Effect.BindAmount {} -> Nothing
  Effect.BindLeaders {} -> Nothing
  Effect.BindObjects bind -> Just (Foreseen.Names bind)
  Effect.BindPlayers {} -> Nothing
  Effect.Blight {} -> Nothing
  Effect.BlockAttacker {} -> Nothing
  Effect.Bolster {} -> Nothing
  Effect.ChangeTargets {} -> Nothing
  Effect.ChangeText {} -> Nothing
  Effect.ChaosEnsues {} -> Nothing
  Effect.ChooseCardName {} -> Nothing
  Effect.ChooseCastSpell {} -> Nothing
  Effect.ChooseDamageSource {} -> Nothing
  Effect.ChooseGroup {} -> Nothing
  Effect.ChooseNewTargets {} -> Nothing
  Effect.ChooseNumber {} -> Nothing
  Effect.ChoosePermanents {} -> Nothing
  Effect.ChoosePlayer {} -> Nothing
  Effect.ChoosePlayerAtRandom {} -> Nothing
  Effect.ChooseQuality {} -> Nothing
  Effect.ClaimPrize {} -> Nothing
  Effect.Clash {} -> Nothing
  Effect.Cloak {} -> Nothing
  Effect.Conjure {} -> Nothing
  Effect.Connive {} -> Nothing
  Effect.ControlPlayerNext {} -> Nothing
  Effect.ControlPlayerThisResolution {} -> Nothing
  Effect.Convert {} -> Nothing
  Effect.CopyStackObject {} -> Nothing
  Effect.Counter {} -> Nothing
  Effect.CounterAndMark {} -> Nothing
  Effect.Crank {} -> Nothing
  Effect.Create {} -> Nothing
  Effect.CreateCopy {} -> Nothing
  Effect.CreateEmblem {} -> Nothing
  Effect.DealDamage {} -> Nothing
  Effect.DecreaseSpeed {} -> Nothing
  Effect.Designate {} -> Nothing
  Effect.Detain {} -> Nothing
  Effect.Discard {} -> Nothing
  Effect.Discover {} -> Nothing
  Effect.Divide {} -> Nothing
  Effect.DoesNotUntapNext {} -> Nothing
  Effect.Draw {} -> Nothing
  Effect.DrawGame {} -> Nothing
  Effect.Earthbend {} -> Nothing
  Effect.EndCombatPhase {} -> Nothing
  Effect.EndTurn {} -> Nothing
  Effect.ExchangeBlocks {} -> Nothing
  Effect.ExchangeCardZones {} -> Nothing
  Effect.ExchangeControl {} -> Nothing
  Effect.ExchangeLifeTotals {} -> Nothing
  Effect.ExchangeOwnership {} -> Nothing
  Effect.ExchangeValues {} -> Nothing
  Effect.ExchangeZones {} -> Nothing
  Effect.ExileAllGraveyards {} -> Nothing
  Effect.ExileHandThenDraw {} -> Nothing
  Effect.ExileHaunting {} -> Nothing
  Effect.ExileThisSpell {} -> Nothing
  Effect.Exploit {} -> Nothing
  Effect.Explore {} -> Nothing
  Effect.Fateseal {} -> Nothing
  Effect.Fight {} -> Nothing
  Effect.Firebend {} -> Nothing
  Effect.Flip {} -> Nothing
  Effect.FlipCoin {} -> Nothing
  Effect.ForEach {} -> Nothing
  Effect.ForEachNumber {} -> Nothing
  Effect.Forage {} -> Nothing
  Effect.ForbidAttack {} -> Nothing
  Effect.ForbidBeingBlocked {} -> Nothing
  Effect.WaiveRule {} -> Nothing
  Effect.FromOutsideTheGame {} -> Nothing
  Effect.GainControl {} -> Nothing
  Effect.GainLife {} -> Nothing
  Effect.GainPlayerCounters {} -> Nothing
  Effect.GiveGift {} -> Nothing
  Effect.Goad {} -> Nothing
  Effect.GrantCopyCast {} -> Nothing
  Effect.GrantLookAtExiled {} -> Nothing
  Effect.GrantPlayFromExile {} -> Nothing
  Effect.Guess {} -> Nothing
  Effect.Heal {} -> Nothing
  Effect.IncreaseSpeed {} -> Nothing
  Effect.ItBecomes {} -> Nothing
  Effect.JoinAttack {} -> Nothing
  Effect.LaterPayment {} -> Nothing
  Effect.Learn {} -> Nothing
  Effect.LookAt {} -> Nothing
  Effect.LoseGame {} -> Nothing
  Effect.LoseLife {} -> Nothing
  Effect.MakeForetold {} -> Nothing
  Effect.MakePlotted {} -> Nothing
  Effect.MakeWarped {} -> Nothing
  Effect.ManifestDread {} -> Nothing
  Effect.Meld {} -> Nothing
  Effect.Mentor {} -> Nothing
  Effect.Mill {} -> Nothing
  Effect.ModifyTarget modify -> Just (Foreseen.Modifies modify)
  Effect.MoveCounters {} -> Nothing
  Effect.MoveMana {} -> Nothing
  Effect.MoveToZone {} -> Nothing
  Effect.NextDamageInstance {} -> Nothing
  Effect.Note {} -> Nothing
  Effect.OfferCast {} -> Nothing
  Effect.OfferNamedCopy {} -> Nothing
  Effect.OfferNotedCopy {} -> Nothing
  Effect.OpenAttraction {} -> Nothing
  Effect.Pair {} -> Nothing
  Effect.PayAny {} -> Nothing
  Effect.PhaseOut {} -> Nothing
  Effect.Planeswalk {} -> Nothing
  Effect.PlaySubgame {} -> Nothing
  Effect.PlayerSacrifices {} -> Nothing
  Effect.Populate {} -> Nothing
  Effect.PreventAllDamage {} -> Nothing
  Effect.PreventNextDamage {} -> Nothing
  Effect.Prohibit {} -> Nothing
  Effect.Proliferate {} -> Nothing
  Effect.PutCounterOfEachKind {} -> Nothing
  Effect.PutCounters {} -> Nothing
  Effect.PutCountersFrom {} -> Nothing
  Effect.PutSticker {} -> Nothing
  Effect.Reassemble {} -> Nothing
  Effect.Recruit {} -> Nothing
  Effect.RedirectDamage {} -> Nothing
  Effect.RedistributeLifeTotals {} -> Nothing
  Effect.RemoveCounters {} -> Nothing
  Effect.RemoveCountersAmong {} -> Nothing
  Effect.RemoveFromCombat {} -> Nothing
  Effect.RemovePlayerCounters {} -> Nothing
  Effect.Repeat {} -> Nothing
  Effect.RepeatIf {} -> Nothing
  Effect.Replace {} -> Nothing
  Effect.RequireAttack {} -> Nothing
  Effect.RequireBlock {} -> Nothing
  Effect.RerollStoredResults {} -> Nothing
  Effect.ReselectAttack {} -> Nothing
  Effect.RestartGame {} -> Nothing
  Effect.Rethrow {} -> Nothing
  Effect.ReturnDuringNextUntap {} -> Nothing
  Effect.Reveal {} -> Nothing
  Effect.ReverseTurnOrder {} -> Nothing
  Effect.RollDie {} -> Nothing
  Effect.RollPlanarDie {} -> Nothing
  Effect.RollToVisit {} -> Nothing
  Effect.Sacrifice {} -> Nothing
  Effect.Scry {} -> Nothing
  Effect.Search {} -> Nothing
  Effect.SetClassLevel {} -> Nothing
  Effect.SetHalfLocked {} -> Nothing
  Effect.SetInMotion {} -> Nothing
  Effect.SetLifeTotal {} -> Nothing
  Effect.SetOwner {} -> Nothing
  Effect.SetX {} -> Nothing
  Effect.Shuffle {} -> Nothing
  Effect.ShuffleIntoLibrary {} -> Nothing
  Effect.SkipPhase {} -> Nothing
  Effect.Surveil {} -> Nothing
  Effect.SwitchBlockers {} -> Nothing
  Effect.TakeExtraTurn {} -> Nothing
  Effect.TakeTheInitiative {} -> Nothing
  Effect.Tap {} -> Nothing
  Effect.TemptWithTheRing {} -> Nothing
  Effect.TimeTravel {} -> Nothing
  Effect.Transform {} -> Nothing
  Effect.TurnFaceDown {} -> Nothing
  Effect.TurnFaceUp {} -> Nothing
  Effect.Unattach {} -> Nothing
  Effect.Undesignate {} -> Nothing
  Effect.Untap {} -> Nothing
  Effect.Venture {} -> Nothing
  Effect.Vote {} -> Nothing
  Effect.WinGame {} -> Nothing

-- CR 701.8a / 608.2d: does this reference name its objects with no choice made
-- and nothing random -- Equinox's rulings (2008-10-01, 2004-10-04)? A choice
-- or a random pick answers what the resolution would do only once it is made.
-- Exhaustive, not over Parun.Engine.Children: a classification, every atom judged by someone reading it.
namesWithoutChoice :: ObjectRef.ObjectRef -> Bool
namesWithoutChoice ref = case ref of
  ObjectRef.InSlot _ -> True
  ObjectRef.EachMatching _ -> True
  ObjectRef.EachCardInGraveyard _ -> True
  ObjectRef.EachCardInYourHand -> True
  ObjectRef.EachCardInHiddenZone _ -> True
  ObjectRef.EachCard _ -> True
  ObjectRef.EachCardInExiledPile _ -> True
  ObjectRef.EachCardEncodedOnSource _ -> True
  ObjectRef.EachSpell _ -> True
  ObjectRef.EachAbility _ -> True
  ObjectRef.EachOnStack _ -> True
  ObjectRef.Players _ -> True
  ObjectRef.TopOfLibrary _ -> True
  ObjectRef.TopOfLibraryUntil _ -> True
  ObjectRef.TopOfGraveyard _ -> True
  ObjectRef.EachCardFromAmong _ -> True
  ObjectRef.AttachedToBound _ -> True
  ObjectRef.AttackedBy _ -> True
  ObjectRef.HostOfBound _ -> True
  ObjectRef.LastDamagerController _ -> True
  ObjectRef.DamageSourcesThisTurn _ -> True
  ObjectRef.FromAnywhere _ -> True
  ObjectRef.AtGrant _ -> True
  ObjectRef.Specific _ -> True
  ObjectRef.AllOf refs -> Foldable.all namesWithoutChoice refs
  ObjectRef.ChosenCardInGraveyard _ -> False
  ObjectRef.ChosenCardInHand _ -> False
  ObjectRef.ChosenCardFromAmong _ -> False
  ObjectRef.ChosenPermanents _ -> False
  ObjectRef.OneAmong _ _ -> False
  ObjectRef.RandomCard _ -> False
  ObjectRef.RandomCardInGraveyard _ -> False
