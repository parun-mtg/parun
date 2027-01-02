{-# LANGUAGE Safe #-}

-- The static reading of an effect: which slots it defines and reads, which
-- object and player references it carries, whether its slots are exhaustive and
-- whether it reads X or the mana spent on it. Pure over the effect's shape;
-- nothing here resolves anything.
module Parun.Engine.Resolve.Slots where

import qualified Control.Monad as Monad
import qualified Data.Bifoldable as Bifoldable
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
import qualified Parun.Engine.Commander as Commander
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
import qualified Parun.Types.ActivateWithoutPaying as ActivateWithoutPaying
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
import qualified Parun.Types.ArtistInitials as ArtistInitials
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.AttachAll as AttachAll
import qualified Parun.Types.AttachBound as AttachBound
import qualified Parun.Types.AttachR as AttachR
import qualified Parun.Types.AttachRewrite as AttachRewrite
import qualified Parun.Types.AttachTarget as AttachTarget
import qualified Parun.Types.AttachedToBound as AttachedToBound
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackedBy as AttackedBy
import qualified Parun.Types.AttackingPlayers as AttackingPlayers
import qualified Parun.Types.BecomeCopy as BecomeCopy
import qualified Parun.Types.BecomesBlocked as BecomesBlocked
import qualified Parun.Types.Bid as Bid
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.BindLeaders as BindLeaders
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BindPlayers as BindPlayers
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Blight as Blight.Type
import qualified Parun.Types.Bolster as Bolster
import qualified Parun.Types.Boon as Boon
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
import qualified Parun.Types.ChooseCounterKind as ChooseCounterKind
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
import qualified Parun.Types.ConjurePart as ConjurePart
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
import qualified Parun.Types.CountersInstead as CountersInstead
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
import qualified Parun.Types.ExchangedZones as ExchangedZones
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
import qualified Parun.Types.GiveFromOutsideTheGame as GiveFromOutsideTheGame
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
import qualified Parun.Types.InstructionRewrite as InstructionRewrite
import qualified Parun.Types.JoinAttack as JoinAttack
import qualified Parun.Types.JoinedAttack as JoinedAttack
import qualified Parun.Types.KeptNote as KeptNote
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
import qualified Parun.Types.LifeLossRewrite as LifeLossRewrite
import qualified Parun.Types.Links as Links
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCostOf as ManaCostOf
import qualified Parun.Types.ManaCount as ManaCount
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaR as ManaR
import qualified Parun.Types.ManifestDread as ManifestDread.Type
import qualified Parun.Types.MarkTracker as MarkTracker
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
import qualified Parun.Types.NameLikeness as NameLikeness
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
import qualified Parun.Types.OutsideOffer as OutsideOffer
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
import qualified Parun.Types.PlaySubgame as PlaySubgame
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
import qualified Parun.Types.QualitiesHeld as QualitiesHeld
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.RandomCardInGraveyard as RandomCardInGraveyard
import qualified Parun.Types.Reach as Reach
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RecipientRef as RecipientRef
import qualified Parun.Types.RedirectDamage as RedirectDamage
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.RemoveCommanderDamage as RemoveCommanderDamage
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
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
import qualified Parun.Types.Resolution as Resolution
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
import qualified Parun.Types.SecretNames as SecretNames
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
import qualified Parun.Types.SourceAbilities as SourceAbilities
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
import qualified Parun.Types.Untap as Untap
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
import qualified Parun.Types.WhileLimit as WhileLimit
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR
import qualified Parun.Types.ZoneScope as ZoneScope

-- The read side of the D4 dataflow lint: WHICH slots, and HOW MANY recipients
-- apiece. These combinators take the conservative arity wherever two reads
-- disagree, unlike Map's left-biased Monoid.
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

-- The slots a Quantity reads. Quantity.objectSlots evaluates against one
-- object, so a slot naming several leaves the number unanswered: SlotArity.One.
-- Every other slot QuantitySlot.slots reports is a Quantity.InSlot, which reads
-- the slot's amount: SlotArity.Amount. Map.union is left-biased, so a slot read
-- both ways is One.
--
-- Neither function reports a PlayerRef or CR 400.7j's Scope.OverBound buried in
-- the number (QuantitySlot.nestedRefs, at playerRefSlots' arities), nor a
-- nested Count's filter, judged against the resolving object's bindings.
quantitySlots :: Quantity.Type.Quantity -> Map.Map SlotName.SlotName SlotArity.SlotArity
quantitySlots quantity =
  joinSlots
    ( Map.union
        (Map.fromSet (const SlotArity.One) (Quantity.objectSlots quantity))
        (Map.fromSet (const SlotArity.Amount) (QuantitySlot.slots quantity))
        : fmap (filterSlotsOf . Count.Type.filter) (QuantitySlot.nestedCounts quantity)
          <> fmap (either playerRefSlots (\x -> Map.singleton x SlotArity.Many)) (Set.toList (QuantitySlot.nestedRefs quantity))
    )

-- The slots a CR 608.2g repetition's budget or per-quality bound reads.
repetitionSlots :: CastRepetition.CastRepetition -> Map.Map SlotName.SlotName SlotArity.SlotArity
repetitionSlots = joinSlots . fmap quantitySlots . repetitionQuantities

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

-- The Quantities an entry rider carries: CR 122.6's count per counter kind, and
-- those of CR 611.2e's effects. Every arm that reads a rider matches it as `_`,
-- so each walker below must go through this.
riderQuantities :: EntryRiders.EntryRiders Quantity.Type.Quantity ability -> [Quantity.Type.Quantity]
riderQuantities riders = Map.elems (EntryRiders.counters riders) <> foldMap Projection.quantitiesOf (EntryRiders.characteristics riders)

-- The Quantity a MoveToZone's placement carries (CR 401.7).
placementQuantities :: LibraryPlacement.LibraryPlacement -> [Quantity.Type.Quantity]
placementQuantities placement = case placement of
  LibraryPlacement.Stated _ -> []
  LibraryPlacement.EndChosenBy _ -> []
  LibraryPlacement.RandomOrder _ -> []
  LibraryPlacement.ArrangedBy _ -> []
  LibraryPlacement.Beneath quantity -> [quantity]
  LibraryPlacement.BeneathOrBottom quantity -> [quantity]

-- The Quantities an Effect.Create's token card carries that the creating effect
-- evaluates rather than the token (CR 111.3): the printed power and toughness
-- of every face, and nothing else.
--
-- It has to widen together with
-- Parun.Engine.Resolve.Common.bakeTokenCharacteristics: a box baked there but
-- not reported here would be a slot read the CR 603.3b dataflow lint cannot
-- see.
tokenBoxQuantities :: Card.Type.Card -> [Quantity.Type.Quantity]
tokenBoxQuantities card =
  foldMap
    (\face -> foldMap (pure . Power.unwrap) (Face.power face) <> foldMap (pure . Toughness.unwrap) (Face.toughness face))
    (Card.Type.faces card)

createQuantities :: Create.Create Card.Type.Card ability -> [Quantity.Type.Quantity]
createQuantities create =
  foldMap (\part -> CreatePart.quantity part : tokenBoxQuantities (CreatePart.card part)) (Create.parts create)
    <> fmap ShownDie.result (Maybe.maybeToList (Create.die create))
    <> riderQuantities (Create.riders create)

-- CR 110.2a's instructed player and CR 303.4f's host chooser.
riderPlayerRefs :: EntryRiders.EntryRiders count ability -> [PlayerRef.PlayerRef]
riderPlayerRefs riders =
  let instructed = entryControllerRefs (EntryRiders.under riders)
      chooser = case EntryRiders.attachedTo riders of
        Just (EntryHost.Chosen _ who _) -> Maybe.maybeToList who
        Just (EntryHost.Specified {}) -> []
        Nothing -> []
   in instructed <> chooser

-- CR 110.2a's named players. An owner is none.
entryControllerRefs :: EntryController.EntryController -> [PlayerRef.PlayerRef]
entryControllerRefs under = case under of
  EntryController.Instructed who -> [who]
  EntryController.EachOwner -> []
  EntryController.Stated who -> Maybe.maybeToList who
  EntryController.Divided (EntryDivision.MkEntryDivision putter _ other) -> [putter, other]

-- The slots an entry rider reads. Each but CR 110.2a's division is read singly,
-- the attachment even where the printing writes "up to one target": the arity
-- is how many the effect may read.
riderSlots :: EntryRiders.EntryRiders count ability -> Map.Map SlotName.SlotName SlotArity.SlotArity
riderSlots riders =
  let attacked = case EntryRiders.attacking riders of
        Just (EntryAttack.SameAs slot) -> oneSlot slot
        Just (EntryAttack.UnderPlayer slot) -> oneSlot slot
        Just (EntryAttack.ThatPlayer slot) -> oneSlot slot
        Just EntryAttack.Chosen -> Map.empty
        Nothing -> Map.empty
      blocked = case EntryRiders.blocking riders of
        Just (EntryBlock.Specified slot) -> oneSlot slot
        Just (EntryBlock.SameAs slot) -> oneSlot slot
        Just EntryBlock.Chosen -> Map.empty
        Nothing -> Map.empty
      hosted = case EntryRiders.attachedTo riders of
        Just (EntryHost.Specified _ slot) -> oneSlot slot
        Just (EntryHost.Chosen _ _ filter_) -> filterSlotsOf filter_
        Nothing -> Map.empty
      divided = case EntryRiders.under riders of
        EntryController.Instructed _ -> Map.empty
        EntryController.EachOwner -> Map.empty
        EntryController.Stated _ -> Map.empty
        EntryController.Divided division -> Map.singleton (EntryDivision.slot division) SlotArity.Many
   in joinSlots [attacked, blocked, hosted, divided, foldMap oneSlot (EntryRiders.countersOf riders)]

-- The slots a PlayerRef reads. Arity One where a slot naming several would name
-- no one player, controller or source.
playerRefSlots :: PlayerRef.PlayerRef -> Map.Map SlotName.SlotName SlotArity.SlotArity
playerRefSlots ref = case ref of
  -- CR 104.2c: the slot may name a whole team.
  PlayerRef.EachPlayerExcept slot -> Map.singleton slot SlotArity.Many
  PlayerRef.EachOpponentExcept slot -> Map.singleton slot SlotArity.Many
  PlayerRef.RelativeToBound _ slot -> Map.singleton slot SlotArity.One
  PlayerRef.Relative _ -> Map.empty
  PlayerRef.InSlot slot -> Map.singleton slot SlotArity.One
  PlayerRef.EachInSlot slot -> Map.singleton slot SlotArity.Many
  PlayerRef.Specific _ -> Map.empty
  PlayerRef.HolderOfObject _ _ -> Map.empty
  -- The granting resolution's slots, read as the grant applies.
  PlayerRef.AtGrant inner -> playerRefSlots inner
  PlayerRef.Candidate -> Map.empty
  PlayerRef.HolderOfBound _ _ slot -> Map.singleton slot SlotArity.One
  PlayerRef.HoldersOfBound _ _ slots -> Map.fromList (fmap (\slot -> (slot, SlotArity.Many)) (NonEmpty.toList slots))
  PlayerRef.OwnersOfExiledBy _ slot -> Map.singleton slot SlotArity.One
  PlayerRef.PlayerHostOfBound slot -> Map.singleton slot SlotArity.One
  PlayerRef.AttackedByBound _ slot -> Map.singleton slot SlotArity.One
  -- CR 508.5a determines it for one attacking creature.
  PlayerRef.DefendingPlayerOfBound slot -> Map.singleton slot SlotArity.One
  PlayerRef.ChosenPlayerOfBound slot choice -> joinSlots [Map.singleton slot SlotArity.One, Functor.getConst (QuantitySlot.overPlayerChoiceSlots (\x -> Functor.Const (Map.singleton x SlotArity.One)) choice)]
  PlayerRef.Attacking (AttackingPlayers.MkAttackingPlayers _ slot) -> Map.singleton slot SlotArity.One
  PlayerRef.Superlative _ -> Map.empty
  PlayerRef.InRole _ -> Map.empty
  PlayerRef.Neighbor _ anchor -> foldMap (\slot -> Map.singleton slot SlotArity.One) anchor
  PlayerRef.LostTheGame -> Map.empty
  PlayerRef.Together refs -> joinSlots (fmap playerRefSlots (NonEmpty.toList refs))

chooserSlots :: Chooser.Chooser -> Map.Map SlotName.SlotName SlotArity.SlotArity
chooserSlots chooser = case chooser of
  Chooser.TheController -> Map.empty
  Chooser.EachInScope -> Map.empty
  Chooser.TheControllerInEach -> Map.empty
  Chooser.BoundInSlot slot -> Map.singleton slot SlotArity.One

-- The slots a ZoneScope reads.
zoneScopeSlots :: ZoneScope.ZoneScope -> Map.Map SlotName.SlotName SlotArity.SlotArity
zoneScopeSlots scope = case scope of
  ZoneScope.Scoped _ -> Map.empty
  ZoneScope.InSlot slot -> Map.singleton slot SlotArity.Many
  -- Arity One: "its controller" names that of the ONE object the slot holds. A
  -- blocker slot names one object too.
  ZoneScope.ControllerOfBound slot blocker -> joinSlots (fmap oneSlot (slot : Foldable.toList blocker))
  ZoneScope.BoundPlayer _ -> Map.empty

-- The slots an ObjectRef reads. Reporting a scope's slot does not make the
-- swept cards targets (CR 115.10a).
--
-- The PlayerRefs the per-player arms hold come from objectRefPlayerRefs, so no
-- arm of the case names one.
objectRefSlots :: ObjectRef.ObjectRef -> Map.Map SlotName.SlotName SlotArity.SlotArity
objectRefSlots ref = joinTwo (joinSlots (fmap playerRefSlots (objectRefPlayerRefs ref))) $ case ref of
  ObjectRef.InSlot slot -> Map.singleton slot SlotArity.Many
  -- Never a target (CR 115.10a).
  ObjectRef.FromAnywhere (FromAnywhere.MkFromAnywhere slot among _) -> Map.fromList (fmap (\named -> (named, SlotArity.Many)) (slot : Foldable.toList among))
  ObjectRef.EachMatching filter_ -> filterSlotsOf filter_
  -- The scope is reported because a card whose only use of a target slot is the
  -- scope would otherwise declare a target nothing reads; the Filter's, because
  -- one may name its target slot only there (Parun.AbilitySlotLintSpec's "every
  -- slot an activated ability reads"). The Filter reads of most arms below are
  -- regression fences.
  ObjectRef.EachCardInGraveyard (EachCardInGraveyard.MkEachCardInGraveyard scope filter_) -> joinTwo (zoneScopeSlots scope) (filterSlotsOf filter_)
  ObjectRef.EachCardInYourHand -> Map.empty
  ObjectRef.EachCardInHiddenZone (EachCardInHiddenZone.MkEachCardInHiddenZone _ scope filter_) -> joinTwo (zoneScopeSlots scope) (maybeFilterSlots filter_)
  ObjectRef.EachCard filter_ -> filterSlotsOf filter_
  ObjectRef.EachCommander _ -> Map.empty
  ObjectRef.EachAnywhere filter_ -> filterSlotsOf filter_
  ObjectRef.EachCardInExiledPile pile -> maybeFilterSlots (EachCardInExiledPile.filter pile)
  ObjectRef.EachCardEncodedOnSource filter_ -> maybeFilterSlots filter_
  ObjectRef.EachSpell filter_ -> filterSlotsOf filter_
  ObjectRef.EachAbility filter_ -> filterSlotsOf filter_
  ObjectRef.EachOnStack filter_ -> filterSlotsOf filter_
  ObjectRef.Players (PlayersWho.MkPlayersWho _ who whose) -> joinSlots (foldMap filterSlotsOf who : fmap quantitySlots (foldMap conditionQuantities whose))
  ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary _ count _ _ filter_) -> joinSlots [filterSlotsOf filter_, quantitySlots count]
  ObjectRef.TopOfLibraryUntil (TopOfLibraryUntil.MkTopOfLibraryUntil _ filter_ weight count cap _ _) -> joinSlots (filterSlotsOf filter_ : fmap quantitySlots (weight : count : Maybe.maybeToList cap))
  ObjectRef.TopOfGraveyard (TopOfGraveyard.MkTopOfGraveyard _ count filter_ _) -> joinSlots [filterSlotsOf filter_, quantitySlots count]
  ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard chooser scope filter_ count total _) -> joinSlots ([chooserSlots chooser, zoneScopeSlots scope, filterSlotsOf filter_] <> fmap quantitySlots (Foldable.toList (HowMany.quantity count) <> totalCapQuantities total))
  ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand _ filter_ count onePer) -> joinSlots (filterSlotsOf filter_ : foldMap onePerSlotsOf onePer : fmap quantitySlots (Foldable.toList (HowMany.quantity count)))
  -- Many: the ref reads every member of the group to offer them.
  ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong slot filter_ count total onePer _ _ _ _ _ _) -> joinSlots (Map.singleton slot SlotArity.Many : filterSlotsOf filter_ : foldMap onePerSlotsOf onePer : fmap quantitySlots (Foldable.toList (HowMany.quantity count) <> totalCapQuantities total))
  ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong slot filter_ _) -> joinTwo (Map.singleton slot SlotArity.Many) (filterSlotsOf filter_)
  ObjectRef.RandomCard (RandomCard.MkRandomCard _ _ filter_ count) -> joinTwo (filterSlotsOf filter_) (quantitySlots count)
  ObjectRef.RandomCardInGraveyard (RandomCardInGraveyard.MkRandomCardInGraveyard scope filter_ count) -> joinSlots [zoneScopeSlots scope, filterSlotsOf filter_, quantitySlots count]
  ObjectRef.OneAmong _ inner -> objectRefSlots inner
  ObjectRef.ChosenPermanents choice -> joinSlots (filterSlotsOf (ChosenPermanents.filter choice) : fmap quantitySlots (chosenPermanentsQuantities choice))
  ObjectRef.AttachedToBound (AttachedToBound.MkAttachedToBound slot filter_ _) -> joinTwo (Map.singleton slot SlotArity.Many) (filterSlotsOf filter_)
  ObjectRef.AttackedBy (AttackedBy.MkAttackedBy slot _) -> Map.singleton slot SlotArity.Many
  ObjectRef.HostOfBound (HostOfBound.MkHostOfBound slot filter_ _) -> joinTwo (Map.singleton slot SlotArity.Many) (foldMap filterSlotsOf filter_)
  ObjectRef.LastDamagerController filter_ -> filterSlotsOf filter_
  ObjectRef.DamageSources (DamageSources.MkDamageSources (SourceDealtDamage.MkSourceDealtDamage _ recipients) by _) ->
    joinSlots
      ( filterSlotsOf by : do
          DamageRecipient.Permanent _ qualifier <- Set.toList recipients
          pure (filterSlotsOf qualifier)
      )
  ObjectRef.AllOf refs -> joinSlots (fmap objectRefSlots (NonEmpty.toList refs))
  -- The granting resolution's slots, read as the grant applies.
  ObjectRef.AtGrant inner -> objectRefSlots inner
  ObjectRef.Specific _ -> Map.empty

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

searchPortionQuantities :: Maybe SearchPortion.SearchPortion -> [Quantity.Type.Quantity]
searchPortionQuantities portion = case portion of
  Just (SearchPortion.Top count) -> [count]
  Just (SearchPortion.Among _) -> []
  Nothing -> []

totalCapQuantities :: Maybe TotalCap.TotalCap -> [Quantity.Type.Quantity]
totalCapQuantities = foldMap (\(TotalCap.MkTotalCap weight most) -> [weight, most])

-- The Quantities an ObjectRef carries. Every payload is destructured
-- positionally: a `{}` would keep compiling when one gains a Quantity field.
objectRefQuantities :: ObjectRef.ObjectRef -> [Quantity.Type.Quantity]
objectRefQuantities ref = case ref of
  ObjectRef.InSlot _ -> []
  ObjectRef.EachMatching _ -> []
  ObjectRef.EachCardInGraveyard (EachCardInGraveyard.MkEachCardInGraveyard _ _) -> []
  ObjectRef.EachCardInYourHand -> []
  ObjectRef.EachCardInHiddenZone (EachCardInHiddenZone.MkEachCardInHiddenZone _ _ _) -> []
  ObjectRef.EachCard _ -> []
  ObjectRef.EachCommander _ -> []
  ObjectRef.EachAnywhere _ -> []
  ObjectRef.EachCardInExiledPile _ -> []
  ObjectRef.EachCardEncodedOnSource _ -> []
  ObjectRef.EachSpell _ -> []
  ObjectRef.EachAbility _ -> []
  ObjectRef.EachOnStack _ -> []
  ObjectRef.Players (PlayersWho.MkPlayersWho _ _ whose) -> foldMap conditionQuantities whose
  ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary _ count _ _ _) -> [count]
  ObjectRef.TopOfLibraryUntil (TopOfLibraryUntil.MkTopOfLibraryUntil _ _ weight count cap _ _) -> weight : count : Maybe.maybeToList cap
  ObjectRef.TopOfGraveyard (TopOfGraveyard.MkTopOfGraveyard _ count _ _) -> [count]
  ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard _ _ _ count total _) -> Foldable.toList (HowMany.quantity count) <> totalCapQuantities total
  ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand _ _ count _) -> Foldable.toList (HowMany.quantity count)
  ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong _ _ count total _ _ _ _ _ _ _) -> Foldable.toList (HowMany.quantity count) <> totalCapQuantities total
  ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong _ _ _) -> []
  ObjectRef.RandomCard (RandomCard.MkRandomCard _ _ _ count) -> [count]
  ObjectRef.RandomCardInGraveyard (RandomCardInGraveyard.MkRandomCardInGraveyard _ _ count) -> [count]
  ObjectRef.OneAmong _ inner -> objectRefQuantities inner
  ObjectRef.ChosenPermanents choice -> chosenPermanentsQuantities choice
  ObjectRef.AttachedToBound _ -> []
  ObjectRef.AttackedBy _ -> []
  ObjectRef.HostOfBound _ -> []
  ObjectRef.LastDamagerController _ -> []
  ObjectRef.DamageSources (DamageSources.MkDamageSources _ _ _) -> []
  ObjectRef.FromAnywhere _ -> []
  ObjectRef.AtGrant inner -> objectRefQuantities inner
  ObjectRef.Specific _ -> []
  ObjectRef.AllOf refs -> Foldable.concatMap objectRefQuantities refs

-- Every PlayerRef nested in one ObjectRef. objectRefSlots takes its player
-- reads from here, so a reference dropped here stops being reported there. No
-- wildcard.
objectRefPlayerRefs :: ObjectRef.ObjectRef -> [PlayerRef.PlayerRef]
objectRefPlayerRefs ref = case ref of
  ObjectRef.InSlot _ -> []
  ObjectRef.EachMatching _ -> []
  ObjectRef.EachCardInGraveyard (EachCardInGraveyard.MkEachCardInGraveyard _ _) -> []
  ObjectRef.EachCardInYourHand -> []
  ObjectRef.EachCardInHiddenZone (EachCardInHiddenZone.MkEachCardInHiddenZone _ _ _) -> []
  ObjectRef.EachCard _ -> []
  ObjectRef.EachCommander whose -> [whose]
  ObjectRef.EachAnywhere _ -> []
  ObjectRef.EachCardInExiledPile _ -> []
  ObjectRef.EachCardEncodedOnSource _ -> []
  ObjectRef.EachSpell _ -> []
  ObjectRef.EachAbility _ -> []
  ObjectRef.EachOnStack _ -> []
  ObjectRef.Players (PlayersWho.MkPlayersWho player _ _) -> [player]
  ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary player _ _ _ _) -> [player]
  ObjectRef.TopOfLibraryUntil (TopOfLibraryUntil.MkTopOfLibraryUntil player _ _ _ _ _ _) -> [player]
  ObjectRef.TopOfGraveyard (TopOfGraveyard.MkTopOfGraveyard player _ _ _) -> [player]
  ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard _ _ _ _ _ _) -> []
  ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand player _ _ _) -> [player]
  -- The seat that picks out of the group, and the one that takes a pile
  -- (CR 700.3). No card observes this report; Parun.CardSpec's planted
  -- objectRefPlayerRefPositions pins it and ChosenPermanents'.
  ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong _ _ _ _ _ _ chooser pileChooser _ _ _) -> chooser : Foldable.toList pileChooser
  ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong _ _ _) -> []
  ObjectRef.RandomCard (RandomCard.MkRandomCard _ player _ _) -> [player]
  ObjectRef.RandomCardInGraveyard (RandomCardInGraveyard.MkRandomCardInGraveyard _ _ _) -> []
  ObjectRef.OneAmong _ inner -> objectRefPlayerRefs inner
  ObjectRef.ChosenPermanents choice -> [ChosenPermanents.chooser choice]
  ObjectRef.AttachedToBound _ -> []
  ObjectRef.AttackedBy _ -> []
  ObjectRef.HostOfBound _ -> []
  ObjectRef.LastDamagerController _ -> []
  ObjectRef.DamageSources (DamageSources.MkDamageSources (SourceDealtDamage.MkSourceDealtDamage _ recipients) _ _) -> do
    DamageRecipient.Player player <- Set.toList recipients
    pure player
  ObjectRef.FromAnywhere _ -> []
  ObjectRef.AtGrant inner -> objectRefPlayerRefs inner
  ObjectRef.Specific _ -> []
  ObjectRef.AllOf refs -> Foldable.concatMap objectRefPlayerRefs refs

-- The refs a group to choose among names; sectors are designations and name
-- none.
groupingRefs :: Grouping.Grouping -> [ObjectRef.ObjectRef]
groupingRefs grouping = case grouping of
  Grouping.Sectors -> []
  Grouping.Piles slots -> fmap ObjectRef.InSlot (NonEmpty.toList slots)

-- Every ObjectRef this one effect holds, its own only: not a nested effect's,
-- nor one inside a child visited whole (a Duration, a replacement).
--
-- Nothing forces a field widened to an ObjectRef to be added here; slotsOf's
-- corpus lints and Parun.CardSpec's planted objectRefPositions cover that.
effectObjectRefs :: Effect.Effect card ability -> [ObjectRef.ObjectRef]
effectObjectRefs effect = case effect of
  -- CR 702.85b.
  Effect.AsYouCascade slot -> [ObjectRef.InSlot slot]
  -- CR 700.3.
  Effect.ChooseGroup choice -> groupingRefs (ChooseGroup.among choice) <> Foldable.toList (ChooseGroup.about choice)
  -- CR 116.2c's effects, which no caller's recursion reaches.
  Effect.LaterPayment x -> foldMap effectObjectRefs (LaterPayment.effects x)
  _ -> Functor.getConst (Children.effectChildren Children.effectLeaves {Children.onObjectRef = \ref -> Functor.Const [ref]} effect)

-- Every PlayerRef this one effect holds in a field of its own: not the ones
-- nested in an ObjectRef (objectRefPlayerRefs), in a Quantity
-- (Parun.Engine.Quantity's readers), or in a nested effect.
--
-- Nothing forces a field widened to a PlayerRef to be added here; slotsOf's
-- corpus lints and Parun.CardSpec's planted playerRefPositions cover that. Read
-- a reference through the payload's accessor, so a new field beside it cannot
-- be absorbed in argument order.
--
-- The arms carrying a Duration join durationPlayerRefs exactly where slotsOf
-- joins durationSlots. What ArmDelayedTrigger captures (CR 603.7c) is the armed
-- ability's to say, save the player its onset names, which the arming reads.
--
-- Exhaustive, not over Parun.Engine.Children: a classification, each arm
-- choosing which nested references it joins.
effectPlayerRefs :: Effect.Effect card ability -> [PlayerRef.PlayerRef]
effectPlayerRefs effect = case effect of
  Effect.DealDamage {} -> []
  Effect.Fight {} -> []
  Effect.ModifyTarget x -> durationPlayerRefs (ModifyTarget.duration x)
  Effect.ChangeText x -> durationPlayerRefs (ChangeText.duration x)
  Effect.AddMana (ManaAddition.MkManaAddition ref production _ _ _ _ _ _) -> ref : productionPlayerRefs production
  Effect.Firebend (ManaAddition.MkManaAddition ref production _ _ _ _ _ _) -> ref : productionPlayerRefs production
  Effect.ActivateManaAbilities (ActivateManaAbilities.MkActivateManaAbilities ref _ _) -> [ref]
  Effect.ActivateWithoutPaying {} -> []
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
  Effect.Draw (Draw.MkDraw ref _ _ _ _ _ _) -> [ref]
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
  Effect.ExchangeZones x ->
    ExchangeZones.player x : case ExchangeZones.zones x of
      ExchangedZones.Own _ -> []
      ExchangedZones.EachWith with -> [with]
  Effect.ExchangeCardZones {} -> []
  Effect.SetLifeTotal (PlayerQuantity.MkPlayerQuantity ref _) -> [ref]
  Effect.LoseGame ref -> [ref]
  Effect.WinGame ref -> [ref]
  Effect.ResetCommanderTax ref -> [ref]
  Effect.AddCompanions {} -> []
  Effect.GiveFromOutsideTheGame {} -> []
  Effect.BecomeStartingPlayer ref -> [ref]
  Effect.RemoveCommanderDamage x -> [RemoveCommanderDamage.from x]
  Effect.RemoveFromGame x -> case x of
    RemoveFromGame.Objects _ -> []
    RemoveFromGame.ChosenName -> []
    RemoveFromGame.FromSideboard ref _ -> [ref]
  Effect.DrawGame -> []
  Effect.WinnerWinsMatch -> []
  Effect.ReverseTurnOrder -> []
  Effect.RedistributeLifeTotals -> []
  Effect.IncreaseSpeed (PlayerQuantity.MkPlayerQuantity ref _) -> [ref]
  Effect.SetCoolness (PlayerQuantity.MkPlayerQuantity ref _) -> [ref]
  Effect.DecreaseSpeed (SpeedDecrease.MkSpeedDecrease ref _ _) -> [ref]
  Effect.Create (Create.MkCreate _ _ _ _ creator _ _ _ _ _ _ _ _) -> [creator]
  Effect.Conjure x -> Conjure.conjurer x : Foldable.toList (Conjure.owner x)
  Effect.CreateCopy x -> [CreateCopy.creator x]
  Effect.BecomeCopy x -> foldMap durationPlayerRefs (BecomeCopy.duration x)
  Effect.CopyStackObject (CopyStackObject.MkCopyStackObject _ _ _ copier _ _ _ _) -> [copier]
  Effect.SetX {} -> []
  Effect.Replace x -> durationPlayerRefs (Replace.duration x)
  Effect.SkipPhase (SkipPhase.MkSkipPhase ref _ _ duration _) -> ref : durationPlayerRefs duration
  Effect.PreventNextDamage x -> durationPlayerRefs (PreventNextDamage.duration x)
  Effect.LaterPayment x -> LaterPayment.payer x : durationPlayerRefs (LaterPayment.duration x) <> foldMap effectPlayerRefs (LaterPayment.effects x)
  Effect.PreventAllDamage x -> durationPlayerRefs (PreventAllDamage.duration x)
  Effect.NextDamageInstance x -> durationPlayerRefs (NextDamageInstance.duration x)
  Effect.RedirectDamage x -> durationPlayerRefs (RedirectDamage.duration x)
  Effect.Counter {} -> []
  Effect.PutCounters x -> Maybe.maybeToList (PutCounters.putter x)
  Effect.Divide divide -> [Divide.chooser divide]
  Effect.RemoveCounters {} -> []
  Effect.RemoveCountersAmong x -> Maybe.maybeToList (RemoveCountersAmong.removers x)
  Effect.MoveCounters {} -> []
  Effect.PutCountersFrom x -> Maybe.maybeToList (PutCountersFrom.putter x)
  Effect.PutCounterOfEachKind {} -> []
  Effect.GainPlayerCounters gain -> [PlayerCounters.player gain]
  Effect.RemovePlayerCounters removal -> [RemovePlayerCounters.player removal]
  Effect.PayAny payload -> [PayAny.payer payload]
  Effect.ChooseNumber number -> [ChooseNumber.chooser number]
  Effect.ChooseCounterKind choice -> [ChooseCounterKind.chooser choice]
  Effect.BindAmount {} -> []
  Effect.BindPlayers payload -> [BindPlayers.players payload]
  Effect.BindObjects {} -> []
  Effect.BindLeaders {} -> []
  Effect.Tap tap -> Maybe.maybeToList (Tap.tapper tap)
  Effect.Untap untap -> Maybe.maybeToList (Untap.untapper untap)
  Effect.Unattach {} -> []
  Effect.Host {} -> []
  Effect.Detain {} -> []
  Effect.Goad {} -> []
  Effect.TriggerAbilityOf {} -> []
  Effect.ChooseSides {} -> []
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
    foldMap durationPlayerRefs (ArmDelayedTrigger.duration arm) <> fmap Boon.player (Maybe.maybeToList (ArmDelayedTrigger.boon arm)) <> case ArmDelayedTrigger.onset arm of
      Onset.FromNextTurnOf ref -> Maybe.maybeToList ref
      Onset.Immediately -> []
      Onset.FromThatExtraTurn -> []
      Onset.FromThatCombatPhase _ -> []
  -- The references inside the permission payload, and the players the effect
  -- covers.
  Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ affected playerEffect) -> Functor.getConst (Children.affectedPlayersChildren (Functor.Const . pure) affected) <> PlayerEffect.playerRefsIn playerEffect
  Effect.RequireBlock {} -> []
  Effect.Prohibit {} -> []
  Effect.RequireAttack (RequireAttack.MkRequireAttack duration _ defender) -> case defender of
    Just (RecipientRef.Players ref) -> ref : durationPlayerRefs duration
    Just (RecipientRef.Permanents _) -> durationPlayerRefs duration
    Nothing -> durationPlayerRefs duration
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
  Effect.LoseEmblem {} -> []
  Effect.SetHalfLocked {} -> []
  Effect.CounterAndMark {} -> []
  Effect.Specialize _ -> []
  Effect.Combine _ -> []
  Effect.BecomeProtector {} -> []
  Effect.Mentor {} -> []
  Effect.Exploit -> []
  Effect.GiveGift -> []
  Effect.ItBecomes {} -> []
  Effect.ExileHaunting {} -> []
  Effect.PlaySubgame {} -> []
  Effect.ChoosePlayer choice -> [ChoosePlayer.chooser choice, ChoosePlayer.perspective choice]
  Effect.ChoosePlayerAtRandom choice -> Maybe.maybeToList (ChoosePlayerAtRandom.excluding choice)
  Effect.ChooseDamageSource {} -> []
  Effect.ChooseCastSpell {} -> []
  Effect.ChoosePermanents choice -> ChosenPermanents.chooser (ChoosePermanents.permanents choice) : Foldable.toList (ChoosePermanents.pileChooser choice)
  Effect.ChooseGroup choice -> [ChooseGroup.chooser choice]
  Effect.RollDie rollDie -> [RollDie.roller rollDie]
  Effect.FlipCoin flipCoin -> [FlipCoin.flipper flipCoin]
  Effect.ExileHandThenDraw -> []
  Effect.MarkTracker mark -> Bifoldable.bifoldMap pure (const []) (MarkTracker.place mark)
  Effect.Note (NoteKind.Number _ for) -> Foldable.toList for
  Effect.Note NoteKind.ManaSpent -> []
  Effect.Note NoteKind.ArtistInitials {} -> []
  Effect.Note (NoteKind.InGame _ _) -> []
  Effect.Proliferate _ -> []
  Effect.Rethrow -> []
  Effect.RerollStoredResults _ -> []
  Effect.ChooseCardName (ChooseCardName.MkChooseCardName ref _ _ _ _ likeness _) -> ref : foldMap (objectRefPlayerRefs . NameLikeness.objectOf) likeness
  Effect.ChooseQuality choice -> case ChooseQuality.chooser choice of
    QualityChooser.Player ref -> [ref]
    QualityChooser.EachPlayer ref _ -> [ref]
  Effect.Bolster {} -> []
  Effect.Adapt {} -> []
  Effect.Amass (Amass.Type.MkAmass ref _ _ _) -> [ref]
  Effect.Blight (Blight.Type.MkBlight ref _ _) -> [ref]
  Effect.Earthbend {} -> []
  -- CR 701.65a names the owner of each exiled card, whom no slot can hold.
  Effect.Airbend {} -> []
  Effect.Assimilate {} -> []
  Effect.ResolveSpell {} -> []
  Effect.TemptWithTheRing -> []
  Effect.OpenAttraction -> []
  Effect.RollToVisit -> []
  Effect.Planeswalk {} -> []
  Effect.ChaosEnsues {} -> []
  Effect.RollPlanarDie -> []
  Effect.Abandon -> []
  Effect.ResetModes -> []
  Effect.SetInMotion _ -> []
  Effect.ClaimPrize -> []
  Effect.Forage -> []
  Effect.Populate _ -> []
  Effect.TimeTravel -> []
  Effect.HoldTurnEffect -> []
  Effect.Recruit -> []
  Effect.Discover (Discover.MkDiscover ref _ _) -> [ref]
  Effect.Learn -> []
  Effect.Cloak (Cloak.MkCloak who _ _ _ _) -> [who]
  Effect.ManifestDread (ManifestDread.Type.MkManifestDread ref _ _) -> [ref]
  Effect.Venture {} -> []
  Effect.PlayerSacrifices (PlayerSacrifices.MkPlayerSacrifices players _ _ _ _ _ _ _) -> [players]
  -- CR 701.38a's specified player, the starting seat.
  Effect.Vote (Vote.MkVote starter _ _ _) -> [starter]
  Effect.Bid bid -> [Bid.bidders bid]
  Effect.TakeExtraTurn takeExtraTurn -> [TakeExtraTurn.player takeExtraTurn]
  Effect.ShuffleIntoLibrary (ShuffleIntoLibrary.MkShuffleIntoLibrary named _ _) -> Maybe.maybeToList named
  Effect.Ante (Ante.MkAnte player _ _) -> [player]
  Effect.PutSticker (PutSticker.MkPutSticker player _ _ _ _ _ _ _) -> [player]
  Effect.SetOwner (SetOwner.MkSetOwner player _) -> [player]
  Effect.ExchangeOwnership {} -> []
  Effect.Shuffle ref -> [ref]
  Effect.OfferCast (OfferCast.MkOfferCast _ outside caster _ _ _ _ _ _ _ _ _) -> caster : foldMap (\x -> case x of OutsideOffer.Owned -> []; OutsideOffer.Sideboard owner _ -> [owner]) outside
  Effect.OfferNamedCopy {} -> []
  Effect.OfferNotedCopy {} -> []
  Effect.GrantPlayFromExile x -> durationPlayerRefs (GrantPlayFromExile.duration x) <> [GrantPlayFromExile.player x]
  Effect.GrantCopyCast x -> durationPlayerRefs (GrantCopyCast.duration x) <> [GrantCopyCast.player x]
  Effect.GrantLookAtExiled x -> [GrantLookAtExiled.player x]
  Effect.MakePlotted {} -> []
  Effect.ChangeCommander {} -> []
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
  Effect.ChooseNewTargets x -> [ChooseNewTargets.chooser x]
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
  ManaProduction.NotedColors _ _ -> []
  ManaProduction.ColorAmong _ -> []
  ManaProduction.ManaCostOf _ -> []

-- The slots a production reads (CR 106.7).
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
  ManaProduction.NotedColors _ _ -> Map.empty
  ManaProduction.ColorAmong among -> filterSlotsOf (ColorAmong.among among)
  ManaProduction.ManaCostOf manaCostOf -> filterSlotsOf (ManaCostOf.among manaCostOf)

monarchTargetSlots :: MonarchTarget.MonarchTarget -> Map.Map SlotName.SlotName SlotArity.SlotArity
monarchTargetSlots target = case target of
  MonarchTarget.TheController -> Map.empty
  MonarchTarget.ControllerOfSource -> Map.empty
  MonarchTarget.InSlot slot -> Map.singleton slot SlotArity.One
  MonarchTarget.Nobody -> Map.empty

-- BetweenTargets takes both sides out of one slot (CR 601.2c), so it must see
-- the whole set.
exchangeSidesSlots :: ExchangeSides.ExchangeSides -> Map.Map SlotName.SlotName SlotArity.SlotArity
exchangeSidesSlots sides = case sides of
  ExchangeSides.WithController slot -> Map.singleton slot SlotArity.One
  ExchangeSides.BetweenTargets slot -> Map.singleton slot SlotArity.Many

exchangedObjectRefs :: ExchangedValue.ExchangedValue -> [ObjectRef.ObjectRef]
exchangedObjectRefs value = case value of
  ExchangedValue.LifeTotal _ -> []
  ExchangedValue.Power ref -> [ref]
  ExchangedValue.BasePower ref -> [ref]
  ExchangedValue.Toughness ref -> [ref]

exchangedPlayerRefs :: ExchangedValue.ExchangedValue -> [PlayerRef.PlayerRef]
exchangedPlayerRefs value = case value of
  ExchangedValue.LifeTotal ref -> [ref]
  ExchangedValue.Power _ -> []
  ExchangedValue.BasePower _ -> []
  ExchangedValue.Toughness _ -> []

-- WithinSlot takes both permanents out of one slot (CR 601.2c, 608.2d) and
-- BetweenSlots each slot's group, so both must see the whole set.
controlSidesSlots :: ControlSides.ControlSides -> Map.Map SlotName.SlotName SlotArity.SlotArity
controlSidesSlots sides = case sides of
  ControlSides.WithinSlot slot -> Map.singleton slot SlotArity.Many
  ControlSides.WithSource slot -> Map.singleton slot SlotArity.One
  ControlSides.AllWithController slot -> Map.singleton slot SlotArity.One
  ControlSides.BetweenSlots (ControlSlots.MkControlSlots one two) -> Map.fromList [(one, SlotArity.Many), (two, SlotArity.Many)]

-- slotsOf over an instruction sequence that runs with `defined` already bound:
-- each instruction's reads, less `defined` and what the instructions ahead of
-- it bind (CR 608.2c).
sequenceSlots :: Set.Set SlotName.SlotName -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Map.Map SlotName.SlotName SlotArity.SlotArity
sequenceSlots defined = joinSlots . snd . Traversable.mapAccumL (\seen effect -> (seen <> boundSlots effect, Map.withoutKeys (slotsOf effect) seen)) defined

-- Exhaustive, not over Parun.Engine.Children: a classification, every slot judged a read or a definition, at its reader's arity.
slotsOf :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Map.Map SlotName.SlotName SlotArity.SlotArity
slotsOf effect = joinTwo (joinTwo (joinSlots (fmap objectRefSlots (effectObjectRefs effect))) (joinSlots (fmap playerRefSlots (effectPlayerRefs effect)))) $ case effect of
  -- Every object the dealer slot names deals (CR 120.2b, 608.2f), and an amount
  -- reading that slot reads it one dealer at a time, so its singular read is no
  -- claim on the slot. Under a sweep of dealers the slot is no read at all: the
  -- arm itself binds each dealer there.
  --
  -- Unprinted: several dealers under an instruction that states or tallies
  -- excess damage (CR 120.4a, 120.10). Its dealer stays one object, so
  -- Parun.AbilitySlotLintSpec's "every slot that may take more than one target
  -- is read where a set fits" refuses a plural dealer slot there.
  Effect.DealDamage (DealDamage.MkDealDamage parts dealer sweep excess _ _ excessTally _ _) ->
    let amounts = joinSlots (fmap (quantitySlots . DamagePart.quantity) (Foldable.toList parts))
     in case dealer of
          Just slot | Maybe.isJust sweep -> Map.delete slot amounts
          Just slot | Maybe.isNothing excess && Maybe.isNothing excessTally -> Map.insert slot SlotArity.Many amounts
          _ -> joinTwo amounts (maybe Map.empty oneSlot dealer)
  -- A paired fight reads each slot's whole group (CR 701.14a), and one slot
  -- named as both its pair.
  Effect.Fight (Fight.MkFight first second _ _ paired) ->
    let arity = if paired || first == second then SlotArity.Many else SlotArity.One
     in joinTwo (Map.singleton first arity) (Map.singleton second arity)
  -- The per-object name is subtracted: the arm itself binds it while it
  -- freezes, and nowhere else. A frozen lend's Filter is matched as the effect
  -- begins (Common.expandGrant), and a granted keyword's quality baked from a
  -- slot likewise (Keyword.slotBakedQuality), so both are read here.
  Effect.ModifyTarget (ModifyTarget.MkModifyTarget duration modification _ each) ->
    let grants = case modification of
          Modification.GainCardAbilities lend | Projection.freezesLend (CardAbilities.from lend) -> filterSlotsOf (CardAbilities.cards lend)
          Modification.GainKeyword k -> foldMap filterSlotsOf (Keyword.slotBakedQuality k)
          Modification.GainAbilitiesOfSource (SourceAbilities.SharedBy slot) -> oneSlot slot
          _ -> Map.empty
     in joinTwo (joinTwo (maybe id Map.delete each (joinSlots (fmap quantitySlots (Projection.quantitiesOf modification)))) (durationSlots duration)) grants
  Effect.ChangeText (ChangeText.MkChangeText _ _ slot duration) -> joinTwo (oneSlot slot) (durationSlots duration)
  Effect.AddMana (ManaAddition.MkManaAddition _ production count _ _ _ _ _) -> joinTwo (productionSlots production) (quantitySlots count)
  Effect.Firebend (ManaAddition.MkManaAddition _ production count _ _ _ _ _) -> joinTwo (productionSlots production) (quantitySlots count)
  Effect.ActivateManaAbilities (ActivateManaAbilities.MkActivateManaAbilities _ filter_ _) -> filterSlotsOf filter_
  Effect.ActivateWithoutPaying (ActivateWithoutPaying.MkActivateWithoutPaying _ filter_) -> filterSlotsOf filter_
  Effect.MoveMana {} -> Map.empty
  -- A target slot may be read by the filter alone (Bifurcate).
  Effect.Search (Search.MkSearch _ _ _ _ quantity filter_ descriptions _ _ counters _ subject _ _ _ _ _ _ portion _ total _) ->
    joinTwo
      (joinTwo (joinSlots (fmap quantitySlots (Maybe.maybeToList quantity <> searchPortionQuantities portion <> Map.elems counters <> totalCapQuantities total))) (joinSlots (fmap filterSlotsOf (filter_ : Foldable.toList descriptions))))
      -- CR 701.3a's fixed host is read at arity ONE: a slot naming several
      -- objects names no one host. A portion's slot is read whole.
      (joinTwo (maybe Map.empty oneSlot subject) (case portion of Just (SearchPortion.Among slot) -> Map.singleton slot SlotArity.Many; Just (SearchPortion.Top _) -> Map.empty; Nothing -> Map.empty))
  Effect.ExileAllGraveyards -> Map.empty
  -- The arm gives every recipient in the slot its counters.
  Effect.Proliferate targeted -> foldMap (\slot -> Map.singleton slot SlotArity.Many) (targeted >>= AnotherCounter.slotOf)
  Effect.Rethrow -> Map.empty
  Effect.RerollStoredResults slot -> oneSlot slot
  -- No card's restriction Filter reads a slot, so it is not reported. The group
  -- is the names' source, and the likeness's object is what a name is measured
  -- by.
  Effect.ChooseCardName (ChooseCardName.MkChooseCardName _ _ among _ _ likeness _) -> joinTwo (foldMap (\y -> Map.singleton y SlotArity.Many) among) (maybe Map.empty (objectRefSlots . NameLikeness.objectOf) likeness)
  Effect.ChooseQuality choice -> foldMap (\y -> Map.singleton (QualitiesHeld.slot y) SlotArity.Many) (ChooseQuality.among choice)
  -- The card comes from outside the game, where CR 400.11c lets nothing target;
  -- the slot is a DEFINITION.
  Effect.FromOutsideTheGame _ -> Map.empty
  Effect.ExileThisSpell -> Map.empty
  -- The slot is a DEFINITION.
  Effect.Bolster (Bolster.MkBolster quantity _) -> quantitySlots quantity
  Effect.Adapt quantity -> quantitySlots quantity
  -- The amass slot is a DEFINITION.
  Effect.Amass (Amass.Type.MkAmass _ quantity _ _) -> quantitySlots quantity
  -- The slot is a DEFINITION.
  Effect.Blight (Blight.Type.MkBlight _ quantity _) -> quantitySlots quantity
  Effect.Earthbend (Earthbend.MkEarthbend quantity _) -> quantitySlots quantity
  Effect.Airbend {} -> Map.empty
  Effect.Assimilate {} -> Map.empty
  Effect.ResolveSpell {} -> Map.empty
  Effect.TemptWithTheRing -> Map.empty
  Effect.OpenAttraction -> Map.empty
  Effect.RollToVisit -> Map.empty
  Effect.Planeswalk {} -> Map.empty
  Effect.ChaosEnsues {} -> Map.empty
  Effect.RollPlanarDie -> Map.empty
  Effect.Abandon -> Map.empty
  Effect.ResetModes -> Map.empty
  Effect.SetInMotion _ -> Map.empty
  Effect.ClaimPrize -> Map.empty
  Effect.Forage -> Map.empty
  Effect.Populate _ -> Map.empty
  Effect.TimeTravel -> Map.empty
  Effect.HoldTurnEffect -> Map.empty
  Effect.Recruit -> Map.empty
  Effect.Discover (Discover.MkDiscover _ quantity _) -> quantitySlots quantity
  Effect.Learn -> Map.empty
  Effect.Cloak {} -> Map.empty
  Effect.ManifestDread (ManifestDread.Type.MkManifestDread _ quantity _) -> quantitySlots quantity
  Effect.Venture {} -> Map.empty
  Effect.ExileHandThenDraw -> Map.empty
  Effect.MarkTracker mark -> joinSlots (fmap quantitySlots (Foldable.toList mark))
  Effect.Note (NoteKind.Number quantity _) -> quantitySlots quantity
  Effect.Note NoteKind.ManaSpent -> Map.empty
  -- The second slot is boundSlots' half.
  Effect.Note (NoteKind.ArtistInitials initials) -> oneSlot (ArtistInitials.object initials)
  Effect.Note (NoteKind.InGame _ note) -> case note of
    KeptNote.Number quantity -> quantitySlots quantity
    KeptNote.ChosenName -> Map.empty
    KeptNote.CreatureTypeOf slot -> oneSlot slot
    KeptNote.TwoColors slot -> foldMap oneSlot slot
    KeptNote.SecretNames names -> filterSlotsOf (SecretNames.filter names)
    KeptNote.RevealedNameOf slot -> oneSlot slot
  Effect.PlayerSacrifices (PlayerSacrifices.MkPlayerSacrifices _ _ _ _ quantity _ _ _) -> quantitySlots quantity
  -- The slot a vote WRITES is boundSlots' half.
  Effect.Vote (Vote.MkVote _ choices _ _) -> case choices of
    VoteChoices.Objects objects -> filterSlotsOf (VoteObjects.filter objects)
    VoteChoices.Words _ -> Map.empty
    VoteChoices.Players _ -> Map.empty
  -- The two slots are boundSlots' half.
  Effect.Bid bid -> quantitySlots (Bid.opening bid)
  Effect.RestartGame _ -> Map.empty
  Effect.ControlPlayerNext next -> oneSlot (ControlPlayerNext.slot next)
  Effect.ControlPlayerThisResolution (ControlPlayer.MkControlPlayer slot _) -> oneSlot slot
  -- The three slot fields are DEFINITIONS.
  Effect.Destroy {} -> Map.empty
  Effect.Sacrifice {} -> Map.empty
  Effect.TurnFaceDown {} -> Map.empty
  Effect.TurnFaceUp {} -> Map.empty
  Effect.RemoveFromCombat _ -> Map.empty
  Effect.BlockAttacker _ -> Map.empty
  Effect.ReselectAttack _ -> Map.empty
  Effect.JoinAttack _ -> Map.empty
  Effect.BecomesBlocked (BecomesBlocked.MkBecomesBlocked _ by) -> foldMap oneSlot by
  -- CR 601.2c gives this one "target" exactly two recipients and resolution
  -- reads both.
  Effect.SwitchBlockers slot -> Map.singleton slot SlotArity.Many
  Effect.ExchangeBlocks (ExchangeBlocks.MkExchangeBlocks firstSlot secondSlot) -> insertOne firstSlot (oneSlot secondSlot)
  Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ placement duration _) -> joinTwo (joinTwo (joinSlots (fmap quantitySlots (riderQuantities riders <> placementQuantities placement))) (riderSlots riders)) (foldMap moveDurationSlots duration)
  -- CR 121.1's bound slot is a DEFINITION.
  Effect.Draw (Draw.MkDraw _ quantity _ _ _ _ _) -> quantitySlots quantity
  -- The tally's slot and CR 701.17c's are DEFINITIONS.
  Effect.Mill (Mill.MkMill _ quantity _ _) -> quantitySlots quantity
  -- The bound slot is a DEFINITION.
  Effect.Reveal {} -> Map.empty
  -- The bound slot is a DEFINITION.
  Effect.LookAt {} -> Map.empty
  -- The two slots are DEFINITIONS.
  Effect.Guess guess -> case Guess.subject guess of
    GuessSubject.Cards cards -> filterSlotsOf (CardGuess.proposition cards)
    GuessSubject.SecretNumber _ -> Map.empty
    GuessSubject.Permanent among secret _ -> insertOne secret (filterSlotsOf among)
    GuessSubject.Names _ -> Map.empty
    GuessSubject.Artist _ -> Map.empty
    GuessSubject.Characteristic _ -> Map.empty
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
    -- The bound slot is a DEFINITION.
    Discard.Counted (CountedDiscard.MkCountedDiscard _ quantity _ _) -> quantitySlots quantity
    Discard.These {} -> Map.empty
    Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard _ (AnyNumberMatching.MkAnyNumberMatching filter_ atMost) _) ->
      joinTwo (maybe Map.empty quantitySlots atMost) (filterSlotsOf filter_)
  Effect.LoseLife (LifeLoss.MkLifeLoss _ quantity _ _) -> quantitySlots quantity
  Effect.GainLife (PlayerQuantity.MkPlayerQuantity _ quantity) -> quantitySlots quantity
  Effect.ExchangeLifeTotals x -> exchangeSidesSlots (LifeExchange.sides x)
  Effect.ExchangeValues x -> durationSlots (ExchangeValues.duration x)
  Effect.ExchangeZones {} -> Map.empty
  Effect.ExchangeCardZones {} -> Map.empty
  Effect.SetLifeTotal (PlayerQuantity.MkPlayerQuantity _ quantity) -> quantitySlots quantity
  Effect.LoseGame {} -> Map.empty
  Effect.WinGame {} -> Map.empty
  Effect.ResetCommanderTax {} -> Map.empty
  Effect.AddCompanions {} -> Map.empty
  Effect.GiveFromOutsideTheGame {} -> Map.empty
  Effect.BecomeStartingPlayer {} -> Map.empty
  Effect.RemoveCommanderDamage {} -> Map.empty
  Effect.RemoveFromGame {} -> Map.empty
  Effect.DrawGame {} -> Map.empty
  Effect.WinnerWinsMatch {} -> Map.empty
  Effect.ReverseTurnOrder {} -> Map.empty
  Effect.RedistributeLifeTotals -> Map.empty
  Effect.IncreaseSpeed (PlayerQuantity.MkPlayerQuantity _ quantity) -> quantitySlots quantity
  Effect.SetCoolness (PlayerQuantity.MkPlayerQuantity _ quantity) -> quantitySlots quantity
  Effect.DecreaseSpeed d -> quantitySlots (SpeedDecrease.quantity d)
  -- Create's slot is a DEFINITION. The token's printed P/T is defined by the
  -- creating effect (CR 111.3, tokenBoxQuantities), so it is a read.
  Effect.Create create -> joinSlots [joinSlots (fmap quantitySlots (createQuantities create)), riderSlots (Create.riders create)]
  -- The conjure's other candidates are literal card data.
  Effect.Conjure conjure -> joinSlots (foldMap (pure . oneSlot) (conjureHost conjure) <> fmap quantitySlots (conjureQuantities conjure))
  -- CR 607.1d: the exiled cards whose links move to the token.
  Effect.CreateCopy (CreateCopy.MkCreateCopy quantity original riders _ exceptions _ _ linkExiled _) -> joinSlots [quantitySlots quantity, joinSlots (fmap quantitySlots (riderQuantities riders <> originalQuantities original <> copyExceptionQuantities exceptions)), riderSlots riders, foldMap (\y -> Map.singleton y SlotArity.Many) linkExiled]
  Effect.BecomeCopy (BecomeCopy.MkBecomeCopy original _ duration exceptions _ _) -> joinSlots (foldMap durationSlots duration : fmap quantitySlots (originalQuantities original <> copyExceptionQuantities exceptions))
  Effect.CopyStackObject (CopyStackObject.MkCopyStackObject _ _ quantity _ exceptions _ _ _) -> joinSlots (fmap quantitySlots (quantity : copyExceptionQuantities exceptions))
  Effect.SetX (SetX.MkSetX value _) -> joinSlots (fmap quantitySlots (NewX.quantities value))
  -- The ROW's own Filters and Quantities are READS too: Filter.IsBound in one
  -- names an object an earlier effect of this resolution defined, which the
  -- row's captured environment answers at CR 616.1.
  Effect.Replace (Replace.MkReplace duration _ _ condition re) ->
    joinSlots [durationSlots duration, joinSlots (fmap conditionSlots (Maybe.maybeToList condition)), replacementRowSlots re]
  Effect.SkipPhase x -> joinSlots [durationSlots (SkipPhase.duration x), quantitySlots (SkipPhase.count x)]
  -- CR 615.5's rider reads, less the reserved slots Resolve.runPreventionRider
  -- binds. The card-authored filters are reads too: the recipient description
  -- and CR 609.7b's source properties ride the installed row, and CR 609.7a's
  -- chosen-source predicate is asked once as this effect resolves.
  Effect.LaterPayment (LaterPayment.MkLaterPayment duration _ _ effects _) -> joinSlots [durationSlots duration, riderSlotsOf effects]
  Effect.PreventNextDamage (PreventNextDamage.MkPreventNextDamage duration _ _ whatRecipient _ chosenSource whatSource quantity rider) ->
    joinSlots
      [ durationSlots duration,
        quantitySlots quantity,
        joinSlots (damageRecipientSlotsOf whatRecipient : fmap filterSlotsOf (Maybe.maybeToList chosenSource <> [whatSource])),
        riderSlotsOf rider
      ]
  Effect.PreventAllDamage (PreventAllDamage.MkPreventAllDamage duration _ _ whatRecipient _ _ chosenSource whatSource rider _) ->
    joinSlots
      [ durationSlots duration,
        joinSlots (damageRecipientSlotsOf whatRecipient : fmap filterSlotsOf (Maybe.maybeToList chosenSource <> [whatSource])),
        riderSlotsOf rider
      ]
  Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance duration _ _ whatRecipient _ _ chosenSource whatSource rider _) ->
    joinSlots [durationSlots duration, joinSlots (damageRecipientSlotsOf whatRecipient : fmap filterSlotsOf (Maybe.maybeToList chosenSource <> [whatSource])), riderSlotsOf rider]
  -- CR 614.9.
  Effect.RedirectDamage (RedirectDamage.MkRedirectDamage duration _ amount _ whatRecipient _ _ chosenSource _ whatSource _ _) ->
    joinSlots
      [ durationSlots duration,
        joinSlots (fmap quantitySlots (Maybe.maybeToList amount)),
        joinSlots (damageRecipientSlotsOf whatRecipient : fmap filterSlotsOf (Maybe.maybeToList chosenSource <> [whatSource]))
      ]
  -- The bound slot is a DEFINITION.
  Effect.Counter {} -> Map.empty
  Effect.PutCounters put -> joinSlots (fmap (quantitySlots . PutCountersPart.quantity) (Foldable.toList (PutCounters.parts put)))
  Effect.Divide divide -> joinSlots (fmap quantitySlots [Divide.quantity divide, Divide.fewest divide])
  -- CR 122.8 reads its tally off ONE object (or one event's, under
  -- Binding.thoseKinds), so `from` is read singly.
  Effect.PutCountersFrom (PutCountersFrom.MkPutCountersFrom from _ _ _) -> oneSlot from
  Effect.PutCounterOfEachKind (PutCounterOfEachKind.MkPutCounterOfEachKind among _ _ _ _) -> case among of
    CounterKindsFrom.KindsOn _ -> Map.empty
    CounterKindsFrom.KindsBound slot -> oneSlot slot
    CounterKindsFrom.KeywordsOn _ _ -> Map.empty
  Effect.RemoveCounters (RemoveCounters.MkRemoveCounters _ quantity _ _) -> quantitySlots quantity
  Effect.RemoveCountersAmong (RemoveCountersAmong.MkRemoveCountersAmong count _ _ _ _) -> foldMap quantitySlots (RemovalCount.quantityOf count)
  -- CR 122.5's pair is joined at the head. The bound slot is a DEFINITION.
  --
  -- Both sides report SlotArity.Many, but a slot the count names as an object
  -- still comes out One, through joinTwo's `min`, so "up to two target
  -- creatures" cannot fill it.
  Effect.MoveCounters (MoveCounters.MkMoveCounters _ kinds _ _ _) -> foldMap quantitySlots (MovedKinds.quantityOf kinds)
  Effect.GainPlayerCounters gain -> joinSlots (fmap (quantitySlots . PlayerCountersPart.quantity) (Foldable.toList (PlayerCounters.parts gain)))
  Effect.RemovePlayerCounters removal -> quantitySlots (RemovePlayerCounters.quantity removal)
  -- The SlotName is a DEFINITION.
  Effect.PayAny payload -> foldMap quantitySlots (PayAny.upTo payload)
  Effect.ChooseNumber number -> foldMap quantitySlots (ChooseNumber.upTo number)
  Effect.ChooseCounterKind {} -> Map.empty
  Effect.BindAmount payload -> quantitySlots (BindAmount.quantity payload)
  Effect.BindPlayers {} -> Map.empty
  Effect.BindObjects payload -> foldMap pickedActSlots (BindObjects.act payload)
  Effect.BindLeaders payload -> Map.singleton (BindLeaders.among payload) SlotArity.Many
  Effect.Tap _ -> Map.empty
  Effect.Untap _ -> Map.empty
  Effect.Unattach _ -> Map.empty
  Effect.Host _ -> Map.empty
  Effect.Detain _ -> Map.empty
  Effect.Goad {} -> Map.empty
  Effect.TriggerAbilityOf _ -> Map.empty
  Effect.ChooseSides _ -> Map.empty
  Effect.Pair _ -> Map.empty
  Effect.GrantLookAtExiled _ -> Map.empty
  Effect.MakePlotted _ -> Map.empty
  Effect.ChangeCommander _ -> Map.empty
  Effect.MakeForetold _ -> Map.empty
  Effect.MakeWarped _ -> Map.empty
  Effect.DoesNotUntapNext _ -> Map.empty
  Effect.ReturnDuringNextUntap _ -> Map.empty
  Effect.Transform _ -> Map.empty
  Effect.Convert _ -> Map.empty
  Effect.Flip _ -> Map.empty
  -- The combined back face is literal card data and names no slot.
  Effect.Meld (Meld.MkMeld _ _ riders) -> riderSlots riders
  Effect.PhaseOut (PhaseOut.MkPhaseOut _ duration _ _ phasingIn) -> joinTwo (foldMap moveDurationSlots duration) (foldMap filterSlotsOf phasingIn)
  Effect.AddPhases _ -> Map.empty
  Effect.AddStep _ -> Map.empty
  Effect.EndTurn -> Map.empty
  Effect.EndCombatPhase -> Map.empty
  Effect.GainControl {} -> Map.empty
  Effect.ExchangeControl sides -> controlSidesSlots sides
  Effect.ArmDelayedTrigger {} -> Map.empty
  -- CR 601.2c's recipient a stored damage-pattern effect names, at arity Many:
  -- Resolve.bakeDamagePatternRecipient stores one effect per recipient. Then
  -- the numbers the effect fixes as it is stored, and the slots its Filters
  -- name, captured into the row.
  Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ playerEffect) ->
    joinSlots
      [ joinSlots (fmap (\slot -> Map.singleton slot SlotArity.Many) (PlayerEffect.boundRecipientSlots playerEffect)),
        joinSlots (fmap quantitySlots (PlayerEffect.resolutionQuantitiesIn playerEffect)),
        playerEffectFilterSlots playerEffect
      ]
  Effect.RequireBlock (RequireBlock.MkRequireBlock duration blocker attacker _) -> joinTwo (durationSlots duration) (joinTwo (matchingSlots blocker) (foldMap matchingSlots attacker))
  Effect.Prohibit (Prohibit.MkProhibit _ duration affected) -> joinTwo (durationSlots duration) (matchingSlots affected)
  Effect.ForbidAttack (ForbidAttack.MkForbidAttack duration affected aimedAt) -> joinTwo (durationSlots duration) (joinTwo (matchingSlots affected) (foldMap filterSlotsOf (aimedAt >>= AimedAt.permanents)))
  Effect.ForbidBeingBlocked (ForbidBeingBlocked.MkForbidBeingBlocked duration f barred _) -> joinTwo (durationSlots duration) (joinTwo (filterSlotsOf f) (filterSlotsOf barred))
  Effect.WaiveRule (WaiveRule.MkWaiveRule duration f _ while) -> joinTwo (durationSlots duration) (joinTwo (filterSlotsOf f) (foldMap conditionSlots while))
  Effect.RequireAttack (RequireAttack.MkRequireAttack duration attacker _) ->
    joinTwo (durationSlots duration) (matchingSlots attacker)
  Effect.CreateEmblem {} -> Map.empty
  Effect.BecomeMonarch target -> monarchTargetSlots (Crowned.player target)
  Effect.TakeTheInitiative _ -> Map.empty
  -- CR 701.37c's X is an amount the same resolution may have bound.
  Effect.Designate (Designate.MkDesignate _ slot value) -> joinTwo (oneSlot slot) (joinSlots (fmap quantitySlots (Foldable.toList value)))
  Effect.SetClassLevel (SetClassLevel.MkSetClassLevel _ slot) -> oneSlot slot
  Effect.Undesignate _ -> Map.empty
  Effect.LoseEmblem {} -> Map.empty
  -- WHICH half is chosen at resolution and is no slot.
  Effect.SetHalfLocked _ -> Map.empty
  Effect.CounterAndMark (PermanentActed.MkPermanentActed _ slot () () () ()) -> oneSlot slot
  Effect.Specialize _ -> Map.empty
  Effect.Combine _ -> Map.empty
  Effect.BecomeProtector slot -> oneSlot slot
  Effect.Mentor slot -> oneSlot slot
  Effect.Exploit -> Map.empty
  Effect.GiveGift -> Map.empty
  Effect.ItBecomes _ -> Map.empty
  Effect.ExileHaunting (ExileHaunting.MkExileHaunting card slot duration) -> joinSlots (oneSlot card : oneSlot slot : fmap moveDurationSlots (Foldable.toList duration))
  Effect.Attach slot -> oneSlot slot
  Effect.AttachAsThoughCreature slot -> oneSlot slot
  Effect.AttachTarget (AttachTarget.MkAttachTarget slot _) -> oneSlot slot
  Effect.AttachTargetToEach (AttachTarget.MkAttachTarget slot _) -> oneSlot slot
  -- Two READS. CardSpec's declared-equals-read lint subtracts the reserved
  -- `became` from this side.
  Effect.AttachBound (AttachBound.MkAttachBound subject destination) -> joinSlots [oneSlot subject, oneSlot destination]
  Effect.AttachAll (AttachAll.MkAttachAll _ destination) -> filterSlotsOf destination
  -- CR 730.1/730.1b: the slot is a DEFINITION (the subgame's winner).
  Effect.PlaySubgame _ -> Map.empty
  -- The slot is a DEFINITION (CR 608.2d); the excluded players and the
  -- narrowing Filter are READS.
  Effect.ChoosePlayer choice -> joinTwo (maybeFilterSlots (ChoosePlayer.who choice)) (maybe Map.empty (\slot -> Map.singleton slot SlotArity.Many) (ChoosePlayer.excluding choice))
  -- A DEFINITION only.
  Effect.ChooseGroup _ -> Map.empty
  -- The slot is a DEFINITION; what the condition counts is READ.
  Effect.ChoosePlayerAtRandom choice -> joinSlots (fmap quantitySlots (foldMap conditionQuantities (ChoosePlayerAtRandom.whose choice)))
  -- The slot is a DEFINITION.
  Effect.ChooseDamageSource choice -> filterSlotsOf (ChooseDamageSource.filter choice)
  Effect.ChooseCastSpell choice -> filterSlotsOf (ChooseCastSpell.filter choice)
  -- The slot is a DEFINITION.
  Effect.ChoosePermanents (ChoosePermanents.MkChoosePermanents choice _ _ _ _ act _) ->
    joinSlots (maybe Map.empty pickedActSlots act : filterSlotsOf (ChosenPermanents.filter choice) : fmap quantitySlots (chosenPermanentsQuantities choice))
  -- The result slot is a DEFINITION, but the count and CR 706.2 modifier read
  -- what an earlier effect of this resolution bound (CR 608.2c). A regression
  -- fence, like the two arms below.
  Effect.RollDie rollDie -> quantitySlots (RollDie.count rollDie) <> maybe Map.empty quantitySlots (RollDie.modifier rollDie)
  -- The result slot is a DEFINITION.
  Effect.FlipCoin flipCoin -> case FlipCoin.count flipCoin of
    FlipCount.Coins coins -> quantitySlots coins
    FlipCount.UntilLoss (FlipStop.AtLossOrCount coins) -> quantitySlots coins
    FlipCount.UntilLoss {} -> Map.empty
  Effect.TakeExtraTurn takeExtraTurn -> quantitySlots (TakeExtraTurn.count takeExtraTurn)
  Effect.ShuffleIntoLibrary {} -> Map.empty
  Effect.Ante {} -> Map.empty
  Effect.PutSticker putSticker -> foldMap quantitySlots (PutSticker.ticketCap putSticker)
  Effect.SetOwner {} -> Map.empty
  Effect.ExchangeOwnership {} -> Map.empty
  Effect.Shuffle {} -> Map.empty
  -- The reference is a read, bound by an earlier effect of the list (CR 400.7).
  Effect.OfferCast (OfferCast.MkOfferCast ref _ _ _ _ offer repetition _ _ _ targeting _) -> joinSlots [maybe Map.empty objectRefSlots ref, maybe Map.empty objectRefSlots targeting, repetitionSlots repetition, foldMap filterSlotsOf (CastOffer.restriction offer)]
  Effect.OfferNamedCopy x -> joinSlots (fmap quantitySlots (namedCopyQuantities x))
  Effect.OfferNotedCopy {} -> Map.empty
  Effect.GrantPlayFromExile grant -> joinTwo (durationSlots (GrantPlayFromExile.duration grant)) (maybe Map.empty conditionSlots (GrantPlayFromExile.condition grant))
  Effect.GrantCopyCast grant -> joinTwo (durationSlots (GrantCopyCast.duration grant)) (maybe Map.empty conditionSlots (GrantCopyCast.recopy grant))
  -- What the body reads from outside the loop, and what its per-member gate
  -- reads. The loop's own member slot, what an earlier body instruction bound,
  -- Binding.chosenForOthers and a loop over numbers' Binding.gatePlayers are
  -- the loop's own definitions, so no read: an optional clause holding only
  -- such reads would otherwise be judged inert before the loop has run
  -- (Parun.Engine.Resolve.clauseIsInert).
  Effect.ForEach loop@(ForEach.MkForEach _ _ slot _ _ gate _ _) -> joinTwo (maybe Map.empty payGateSlots gate) (sequenceSlots (Set.fromList [slot, Binding.chosenForOthers]) (Foldable.toList (Children.loopBodies loop)))
  Effect.ForEachNumber (ForEachNumber.MkForEachNumber upTo slot body gate _) -> joinTwo (joinTwo (quantitySlots upTo) (maybe Map.empty payGateSlots gate)) (sequenceSlots (Set.insert slot (foldMap (const (Set.singleton Binding.gatePlayers)) gate)) (Foldable.toList body))
  Effect.Repeat (Repeat.MkRepeat again body ifDone gate _ ifAgain payGate _) -> joinSlots (foldMap quantitySlots (moreTimes again) : maybe Map.empty conditionSlots gate : maybe Map.empty payGateSlots payGate : fmap slotsOf (Foldable.toList (body <> ifDone <> ifAgain)))
  -- The condition reads what the process bound, which boundSlots defines.
  Effect.RepeatIf (RepeatIf.MkRepeatIf process condition ifHolds _) -> joinSlots (conditionSlots condition : fmap slotsOf (Foldable.toList (process <> ifHolds)))
  Effect.Heal _ -> Map.empty
  Effect.ChooseNewTargets _ -> Map.empty
  Effect.ChangeTargets _ -> Map.empty

-- Every PlayerRef nested in a Duration: the seat CR 611.2a's window is counted
-- against. Read by effectPlayerRefs, so the slot it names reaches
-- Parun.EffectLintSpec's singly-read classification.
durationPlayerRefs :: Duration.Duration -> [PlayerRef.PlayerRef]
durationPlayerRefs duration = case duration of
  Duration.UntilEndOfNextTurnOf ref -> [ref]
  Duration.UntilNextTurnOf ref -> [ref]
  Duration.DuringNextOf next -> [NextWindowOf.player next]
  Duration.DuringYourNextTurn -> []
  Duration.DuringThatExtraTurn -> []
  Duration.DuringThatCombatPhase _ -> []
  Duration.UntilEndOfTurn -> []
  Duration.Indefinite -> []
  Duration.Perpetual -> []
  Duration.UntilNextStepOf next -> [NextStepOf.player next]
  Duration.UntilEndOfYourNextTurn -> []
  Duration.UntilEndOfNextTurn -> []
  -- A Condition's own references are reached through conditionSlots.
  Duration.ForAsLongAs _ _ -> []
  Duration.UntilPaid untilPaid -> [UntilPaid.payer untilPaid]
  Duration.UntilEndOfCombat -> []
  Duration.UntilEndOfCombatOnYourNextTurn -> []
  Duration.UntilUsed _ _ -> []
  Duration.UntilEvent _ _ -> []

-- CR 610.3: the one object whose leaving ends the move.
moveDurationSlots :: MoveDuration.MoveDuration -> Map.Map SlotName.SlotName SlotArity.SlotArity
moveDurationSlots duration = case duration of
  MoveDuration.UntilLeavesTheBattlefield watched -> foldMap oneSlot watched
  MoveDuration.UntilAnOpponentBecomesTheMonarch -> Map.empty
  MoveDuration.UntilAPlayerPlaneswalks _ -> Map.empty
  MoveDuration.UntilDieRolled _ -> Map.empty

-- CR 611.2b: only ForAsLongAs carries a Quantity, through its Condition.
durationSlots :: Duration.Duration -> Map.Map SlotName.SlotName SlotArity.SlotArity
durationSlots duration = case duration of
  Duration.UntilEndOfTurn -> Map.empty
  Duration.Indefinite -> Map.empty
  Duration.Perpetual -> Map.empty
  Duration.UntilNextStepOf next -> playerRefSlots (NextStepOf.player next)
  Duration.UntilEndOfYourNextTurn -> Map.empty
  Duration.UntilEndOfNextTurn -> Map.empty
  Duration.UntilEndOfNextTurnOf ref -> playerRefSlots ref
  Duration.UntilNextTurnOf ref -> playerRefSlots ref
  Duration.DuringNextOf next -> playerRefSlots (NextWindowOf.player next)
  Duration.DuringYourNextTurn -> Map.empty
  Duration.DuringThatExtraTurn -> Map.empty
  Duration.DuringThatCombatPhase _ -> Map.empty
  Duration.ForAsLongAs condition _ -> conditionSlots condition
  -- A Cost reads no slot: CR 116.2c's price is paid outside any resolution, so
  -- there is no binding environment for it to name. The event beside it may.
  Duration.UntilPaid untilPaid -> foldMap (\event -> durationSlots (Duration.UntilEvent event WhileLimit.Unlimited)) (UntilPaid.orEvent untilPaid)
  Duration.UntilEndOfCombat -> Map.empty
  Duration.UntilEndOfCombatOnYourNextTurn -> Map.empty
  -- Expiry.WhenUsed reads the effect's own Filter, walked wherever that
  -- effect's payload is. The slot it may name is WRITTEN (boundSlots).
  Duration.UntilUsed _ _ -> Map.empty
  -- CR 611.2a: a criterion may name a seat by slot, which
  -- Parun.Engine.Expiry.arm bakes.
  Duration.UntilEvent DurationEvent.SourceTurnedFaceDown _ -> Map.empty
  Duration.UntilEvent (DurationEvent.Planeswalked _) _ -> Map.empty
  Duration.UntilEvent DurationEvent.SourceExiledCard _ -> Map.empty
  Duration.UntilEvent DurationEvent.SourceLeftBattlefield _ -> Map.empty
  Duration.UntilEvent (DurationEvent.SpellCast criterion) _ -> filterSlotsOf criterion
  -- CR 601.2i / 400.7: baked the same way.
  Duration.UntilEvent (DurationEvent.BoundCardCast slot) _ -> oneSlot slot
  Duration.UntilEvent (DurationEvent.CardCast _) _ -> Map.empty
  Duration.UntilEvent (DurationEvent.DieRolled _) _ -> Map.empty

conditionSlots :: Condition.Type.Condition -> Map.Map SlotName.SlotName SlotArity.SlotArity
conditionSlots condition = case condition of
  Condition.Type.Compares c ->
    joinTwo (quantitySlots (Compares.measured c)) (quantitySlots (Compares.threshold c))
  Condition.Type.Any conditions -> joinSlots (fmap conditionSlots conditions)
  Condition.Type.All conditions -> joinSlots (fmap conditionSlots conditions)
  Condition.Type.During _ -> Map.empty
  Condition.Type.IsNumber _ measured -> quantitySlots measured

-- Everything one waiting ROW can name a slot with: the Filters and the
-- Quantities of its pattern and its rewrite. Read by replacementRowSlots
-- (CR 603.3b), by installDamageRow and the Effect.Replace arm, which restrict
-- what the row CAPTURES to it, and by referredToSources (CR 609.7a). A read
-- missing here is one the row cannot answer at the event, and neither -Werror
-- nor the card dataflow lint catches it, so no wildcard.
--
-- SYNTACTIC rather than per-reader: a slot NAME anywhere in the row's data is
-- an object it refers to, whether or not a reader builds a slot-aware
-- Filter.Context today. The nested EFFECTS are replacementRowEffects' answer.
replacementRowReads :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> ([Filter.Type.Filter Keyword.Type.Keyword], [Quantity.Type.Quantity])
replacementRowReads re = case re of
  -- Only the arrival counters' amounts can name a slot beside the pattern.
  ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR pat _ _ _ _ _ counters _) -> ([ZoneChangePattern.whatObject pat], foldMap (Map.elems . WithCounters.counters) counters)
  ReplacementEffect.EntryR (EntryR.MkEntryR pat rewrite) -> addFilter pat (entryRewriteReads rewrite)
  ReplacementEffect.DamageR (DamageR.MkDamageR pat rewrite _ _ _) ->
    let (filters, quantities) = damageRewriteReads rewrite
     in (DamagePattern.whatSource pat : (Maybe.maybeToList (DamagePattern.whatRecipient pat) <> filters), foldMap (pure . ComparedTo.threshold) (DamagePattern.whatAmount pat) <> quantities)
  ReplacementEffect.DestructionR (DestructionR.MkDestructionR matching _) -> (Maybe.maybeToList matching, [])
  ReplacementEffect.CounterR (CounterR.MkCounterR pat _ _ _) -> ([CounterPattern.onWhat pat], [])
  -- The appended token is card data of its own, but a copying row names a
  -- permanent (CR 707.2).
  ReplacementEffect.TokenR (TokenR.MkTokenR pat _ plus _ _) -> (TokenPattern.whatToken pat : foldMap tokenPlusReads plus, [])
  ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR pat _ _ rewrite) -> addFilter pat (turnUpRewriteReads rewrite)
  ReplacementEffect.AttachR (AttachR.MkAttachR pat (AttachRewrite.AsCopy asCopy)) -> addFilter pat (asCopyReads asCopy)
  ReplacementEffect.AttachR (AttachR.MkAttachR pat (AttachRewrite.ChooseQuality quality)) -> (pat : chosenQualityReads quality, [])
  ReplacementEffect.TransformR (TransformR.MkTransformR pat _) -> ([pat], [])
  ReplacementEffect.SetInMotionR _ -> ([], [])
  ReplacementEffect.UntapR (UntapR.MkUntapR matching _ _) -> (Maybe.maybeToList matching, [])
  ReplacementEffect.LifeLossR {} -> ([], [])
  ReplacementEffect.LifeGainR {} -> ([], [])
  ReplacementEffect.CounterLossR r -> ([CounterLossR.onWhat r], [])
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ sourceFilter rewrite) -> maybe id addFilter sourceFilter (drawRewriteReads rewrite)
  ReplacementEffect.DrawCountR {} -> ([], [])
  ReplacementEffect.InstructionR row -> maybe id addFilter (InstructionR.spellFilter row) $ case InstructionR.rewrite row of
    InstructionRewrite.PutCountersInstead instead -> ([CountersInstead.filter instead], [])
    _ -> ([], [])
  ReplacementEffect.DieRollR {} -> ([], [])
  ReplacementEffect.PerformerR row -> ([PerformerR.performer row], [])
  ReplacementEffect.ManaR r -> ([ManaR.matching r], [])
  ReplacementEffect.BonusR f -> ([f], [])
  ReplacementEffect.GameLossR {} -> ([], [])
  ReplacementEffect.CounteringR {} -> ([], [])
  ReplacementEffect.PlaneswalkR {} -> ([], [])
  ReplacementEffect.PhaseR _ -> ([], [])

addFilter :: Filter.Type.Filter Keyword.Type.Keyword -> ([Filter.Type.Filter Keyword.Type.Keyword], [Quantity.Type.Quantity]) -> ([Filter.Type.Filter Keyword.Type.Keyword], [Quantity.Type.Quantity])
addFilter filter_ (filters, quantities) = (filter_ : filters, quantities)

-- No wildcard. Every arm is a REGRESSION FENCE: no Effect.Replace row in
-- data/cards/ carries a rewrite naming a slot, but a read left out is a slot
-- the installed row does not carry, answered vacuously at the event.
entryRewriteReads :: EntryRewrite.EntryRewrite (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> ([Filter.Type.Filter Keyword.Type.Keyword], [Quantity.Type.Quantity])
entryRewriteReads rewrite = case rewrite of
  EntryRewrite.AsCopy asCopy -> asCopyReads asCopy
  EntryRewrite.ChoiceOf _ -> ([], [])
  EntryRewrite.ChoiceByCoinFlip _ -> ([], [])
  EntryRewrite.ChooseQuality _ quality -> (chosenQualityReads quality, [])
  EntryRewrite.ChoosePlayer {} -> ([], [])
  EntryRewrite.ChooseCardNames restriction -> ([restriction], [])
  EntryRewrite.NameIt _ -> ([], [])
  -- CR 614.1c's counts are evaluated as the row applies, against the ROW's
  -- Context, so a Quantity.InSlot in one reads the captured map.
  EntryRewrite.WithCounters counters -> ([], Map.elems (WithCounters.counters counters))
  EntryRewrite.ChoiceOfCounters choice -> ([], Map.elems (WithCounters.counters (ChoiceOfCounters.from choice)))
  EntryRewrite.WithCounterOfEachKind filter_ -> ([filter_], [])
  -- A granted keyword names no slot: a Filter it carries (CR 702.14c) is judged
  -- against the board, not a resolution's bindings. A quoted ability's slots
  -- are its own, bound when IT resolves.
  EntryRewrite.EntersWith entersWith -> ([], foldMap (Map.elems . WithCounters.counters) (EntersWith.counters entersWith))
  EntryRewrite.UnderControlOf _ -> ([], [])
  EntryRewrite.ActOnPermanents sacrifice -> ([ActOnPermanents.filter sacrifice], ActOnPermanents.each sacrifice : foldMap (\pt -> [CharacteristicPT.power pt, CharacteristicPT.toughness pt]) (ActOnPermanents.size sacrifice))
  EntryRewrite.PayToEnter payment -> ([PayToEnter.filter payment], [])
  EntryRewrite.RevealAnyNumber reveal -> ([RevealAnyNumber.filter reveal], [])
  EntryRewrite.ExileFromGraveyard exile -> ([ExileFromGraveyard.filter exile], Foldable.toList (HowMany.quantity (ExileFromGraveyard.count exile)) <> [ExileFromGraveyard.each exile])
  -- Reported although an entry replacement has no resolution whose slots it
  -- could name: Parun.Engine.Event.Core evaluates it under a bare
  -- Filter.contextFor.
  EntryRewrite.EntersAttachedTo filter_ -> ([filter_], [])
  EntryRewrite.MergeInto filter_ -> ([filter_], [])
  EntryRewrite.Riot -> ([], [])
  EntryRewrite.ReadAhead -> ([], [])
  EntryRewrite.Unleash -> ([], [])
  EntryRewrite.ChooseSide -> ([], [])
  EntryRewrite.Sunburst -> ([], [])
  EntryRewrite.ModularSunburst -> ([], [])
  EntryRewrite.Bloodthirst _ -> ([], [])
  EntryRewrite.Tribute _ -> ([], [])
  EntryRewrite.Compleated _ -> ([], [])
  EntryRewrite.EntersTapState _ -> ([], [])
  EntryRewrite.Prepared -> ([], [])
  EntryRewrite.EntersAttacking -> ([], [])
  EntryRewrite.OrTapped (OrTapped.MkOrTapped price unless_ counters) ->
    let waived = foldMap conditionQuantities unless_ <> foldMap (Map.elems . WithCounters.counters) counters
     in case price of
          EntryPrice.PayLife _ -> ([], waived)
          EntryPrice.Reveal filter_ -> ([filter_], waived)
          EntryPrice.Behold filter_ -> ([filter_], waived)
          EntryPrice.ReturnToHand filter_ -> ([filter_], waived)
          EntryPrice.PutExiledIntoGraveyard exiled -> ([ExiledToGraveyard.filter exiled], waived)
  EntryRewrite.PayAnyLife cap -> ([], Foldable.toList cap)
  EntryRewrite.EntersTransformed -> ([], [])
  -- The nested effects' reads are replacementRowEffects' answer.
  EntryRewrite.RunEffects _ _ -> ([], [])
  EntryRewrite.InOrder _ rewrites -> foldMap entryRewriteReads rewrites

-- No wildcard, as in entryRewriteReads.
turnUpRewriteReads :: TurnUpRewrite.TurnUpRewrite ability effect -> ([Filter.Type.Filter Keyword.Type.Keyword], [Quantity.Type.Quantity])
turnUpRewriteReads rewrite = case rewrite of
  TurnUpRewrite.WithCounters counters -> ([], Map.elems (WithCounters.counters counters))
  TurnUpRewrite.MayAttachTo filter_ -> ([filter_], [])
  TurnUpRewrite.AsCopy asCopy -> asCopyReads asCopy
  TurnUpRewrite.ChoiceOf _ -> ([], [])
  TurnUpRewrite.Becomes _ -> ([], [])

-- What a copy rewrite reads, on either event class: the eligible filter, its
-- count and amount, each clause's CR 707.9f condition and CR 707.9e counters, and a
-- domain's slot (CR 608.2h). Every duration an AsCopy states names no slot.
asCopyReads :: AsCopy.AsCopy ability effect -> ([Filter.Type.Filter Keyword.Type.Keyword], [Quantity.Type.Quantity])
asCopyReads asCopy =
  let clause part = foldMap conditionQuantities (CopyClause.condition part) <> foldMap (Map.elems . WithCounters.counters) (CopyClause.counters part)
      domain = case AsCopy.among asCopy of
        CopyDomain.InSlot slot -> [Filter.Type.IsBound slot]
        CopyDomain.InZone _ -> []
        CopyDomain.InPile _ -> []
        CopyDomain.FlipHalf -> []
        CopyDomain.Named _ -> []
        CopyDomain.AtRandom _ -> []
   in (AsCopy.eligible asCopy : domain, AsCopy.count asCopy : Maybe.maybeToList (AsCopy.amount asCopy) <> foldMap clause (AsCopy.clauses asCopy))

-- Every Quantity a Condition holds. A Quantity carries card text on two axes,
-- the Filter of every Count under it and the Filter a CR 122.1b keyword counter
-- hides under its CounterKind: a traversal reaching a Condition's Counts
-- directly misses the second.
conditionQuantities :: Condition.Type.Condition -> [Quantity.Type.Quantity]
conditionQuantities condition = case condition of
  Condition.Type.Compares c -> [Compares.measured c, Compares.threshold c]
  Condition.Type.Any conditions -> foldMap conditionQuantities conditions
  Condition.Type.All conditions -> foldMap conditionQuantities conditions
  Condition.Type.During _ -> []
  Condition.Type.IsNumber _ measured -> [measured]

-- SYNTACTIC: a slot NAME is declared though Filter.IsBound answers nothing for
-- a card outside the game (CR 400.11c).
drawRewriteReads :: DrawRewrite.DrawRewrite effect -> ([Filter.Type.Filter Keyword.Type.Keyword], [Quantity.Type.Quantity])
drawRewriteReads rewrite = case rewrite of
  DrawRewrite.GainLife _ -> ([], [])
  DrawRewrite.FromOutsideTheGame payload -> ([FromOutsideTheGame.filter payload], [])
  DrawRewrite.Dredge _ -> ([], [])
  DrawRewrite.YouDraw -> ([], [])
  DrawRewrite.OthersMayPayLife _ -> ([], [])
  DrawRewrite.UnlessPays _ -> ([], [])
  DrawRewrite.FromGraveyardOrLose filter_ _ -> ([filter_], [])
  DrawRewrite.RevealUntilChosenKind _ -> ([], [])
  DrawRewrite.DrawInstead _ -> ([], [])
  DrawRewrite.DiscardThenDrawOrMill -> ([], [])
  DrawRewrite.KeepOneOfTopThenDraw keep -> ([], Foldable.toList keep)
  DrawRewrite.RunEffects _ _ -> ([], [])

-- The slots a player effect's own Filters read: what slotsOf reports for
-- Effect.AffectPlayers and what Parun.Engine.Resolve.Arms.Objects.affectPlayers
-- captures into the stored row. The player walk passes a spend-as-though clause
-- whole, so its Filters are walked here.
playerEffectFilterSlots :: PlayerEffect.Type.PlayerEffect -> Map.Map SlotName.SlotName SlotArity.SlotArity
playerEffectFilterSlots =
  let filters :: Filter.Type.Filter Keyword.Type.Keyword -> Functor.Const [Map.Map SlotName.SlotName SlotArity.SlotArity] (Filter.Type.Filter Keyword.Type.Keyword)
      filters = Functor.Const . pure . filterSlotsOf
      spending = Children.spendManaAsThoughChildren Children.manaLeaves {Children.manaCriterion = filters}
   in joinSlots . Functor.getConst . Children.playerEffectChildren Children.playerEffectLeaves {Children.playerFilter = filters, Children.playerSpending = spending}

-- replacementRowReads as a slot map, with the recipient a damage pattern names
-- by slot, at arity Many: the install stores one row for each. The two capture
-- sites take Map.keysSet, so the arity reaches only slotsOf's Replace arm.
replacementRowSlots :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Map.Map SlotName.SlotName SlotArity.SlotArity
replacementRowSlots re =
  let (filters, quantities) = replacementRowReads re
      nested = Map.withoutKeys (joinSlots (fmap slotsOf (replacementRowEffects re))) (replacedEventSlots re)
      recipient = case re of
        ReplacementEffect.DamageR r -> foldMap (\slot -> Map.singleton slot SlotArity.Many) (DamagePattern.boundRecipient (DamageR.matching r))
        _ -> Map.empty
   in joinSlots (fmap filterSlotsOf filters <> fmap quantitySlots quantities <> [nested, recipient] <> fmap relationSlots (relationsOf re))

-- The reserved slots the REPLACED event binds for a row's nested effects, so no
-- read of the installing resolution:
-- Parun.Engine.Resolve.Effect.runDamageRewriteEffect publishes a damage row's
-- amount (Parun.AbilitySlotLintSpec's "no dangling triggered-ability slot").
replacedEventSlots :: ReplacementEffect.ReplacementEffect card ability effect -> Set.Set SlotName.SlotName
replacedEventSlots re = case re of
  ReplacementEffect.DamageR _ -> Set.singleton Binding.eventAmount
  _ -> Set.empty

-- Arity Many: the install bakes every player the slot holds.
relationSlots :: ControllerRelation.ControllerRelation -> Map.Map SlotName.SlotName SlotArity.SlotArity
relationSlots rel = case rel of
  ControllerRelation.InSlot slot -> Map.singleton slot SlotArity.Many
  ControllerRelation.Related _ -> Map.empty
  ControllerRelation.NamedBySource _ -> Map.empty
  ControllerRelation.Among _ -> Map.empty
  ControllerRelation.Neighbor _ _ -> Map.empty

relationsOf :: ReplacementEffect.ReplacementEffect card ability effect -> [ControllerRelation.ControllerRelation]
relationsOf = Functor.getConst . overRelations (Functor.Const . pure)

-- CR 614.1: every ControllerRelation one row's pattern carries, as a traversal,
-- so relationsOf and the install's bake cannot disagree about where they sit.
--
-- No wildcard: an arm whose pattern comes to carry a relation must answer here,
-- or an InSlot in it is never baked and admits nobody.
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
        -- The relation rides the Filter (CR 109.5).
        ReplacementEffect.CounterLossR _ -> pure re
        ReplacementEffect.DrawR r -> (\w -> ReplacementEffect.DrawR r {DrawR.whose = w}) <$> f (DrawR.whose r)
        ReplacementEffect.DrawCountR r -> (\w -> ReplacementEffect.DrawCountR r {DrawCountR.whose = w}) <$> f (DrawCountR.whose r)
        ReplacementEffect.InstructionR r -> (\w -> ReplacementEffect.InstructionR r {InstructionR.whose = w}) <$> f (InstructionR.whose r)
        ReplacementEffect.DieRollR r -> (\w -> ReplacementEffect.DieRollR r {DieRollR.whose = w}) <$> f (DieRollR.whose r)
        ReplacementEffect.PerformerR _ -> pure re
        ReplacementEffect.ManaR _ -> pure re
        ReplacementEffect.BonusR _ -> pure re
        ReplacementEffect.GameLossR r -> (\w -> ReplacementEffect.GameLossR r {GameLossR.whose = w}) <$> f (GameLossR.whose r)
        ReplacementEffect.CounteringR r -> (\w -> ReplacementEffect.CounteringR r {CounteringR.whose = w}) <$> f (CounteringR.whose r)
        ReplacementEffect.PlaneswalkR r -> (\w -> ReplacementEffect.PlaneswalkR r {PlaneswalkR.whose = w}) <$> f (PlaneswalkR.whose r)
        ReplacementEffect.PhaseR r -> (\w -> ReplacementEffect.PhaseR r {PhaseR.phases = (PhaseR.phases r) {PhasePattern.whosePhase = w}}) <$> f (PhasePattern.whosePhase (PhaseR.phases r))
        -- The player half of the recipient (CR 120.3a); the object half rides a Filter.
        ReplacementEffect.DamageR r ->
          let pat = DamageR.matching r
           in (\w -> ReplacementEffect.DamageR r {DamageR.matching = pat {DamagePattern.whoRecipient = w}}) <$> traverse f (DamagePattern.whoRecipient pat)
        -- EntryR's relation rides its Filter (CR 109.5); the other four name no
        -- player.
        ReplacementEffect.EntryR _ -> pure re
        ReplacementEffect.DestructionR _ -> pure re
        ReplacementEffect.TurnUpR _ -> pure re
        ReplacementEffect.AttachR _ -> pure re
        ReplacementEffect.TransformR _ -> pure re
        ReplacementEffect.SetInMotionR _ -> pure re
        ReplacementEffect.UntapR _ -> pure re

-- The card-authored effect programs one waiting row carries (CR 614.1a, 614.1c,
-- 615.5).
--
-- No wildcard: an arm that comes to nest a program must answer here, or its
-- reads go undeclared: a slot unannounced at cast (CR 601.2c) and uncaptured at
-- install (CR 609.7a;
-- data/scenarios/damage-replacement/cr-614-1a-the-instead-effect-destroys-a-second-target-the-pattern-never-names.json).
replacementRowEffects :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
replacementRowEffects re = case re of
  ReplacementEffect.EntryR (EntryR.MkEntryR _ rewrite) -> entryRewriteEffects rewrite
  -- CR 615.5's rider, then CR 614.1a's instead-effects.
  ReplacementEffect.DamageR (DamageR.MkDamageR _ rewrite riders _ _) -> Foldable.toList riders <> damageRewriteEffects rewrite
  -- CR 603.11's linked trigger resolves as its own ability. A redirect's riders
  -- (CR 614.6) are printed only on static abilities in data/cards/, which no
  -- resolution installs.
  ReplacementEffect.ZoneChangeR _ -> []
  ReplacementEffect.DestructionR (DestructionR.MkDestructionR _ rewrite) -> case rewrite of
    DestructionRewrite.RunEffects effects -> Foldable.toList effects
    DestructionRewrite.Regenerate rider -> Foldable.toList rider
    DestructionRewrite.RemoveShieldCounter -> []
    DestructionRewrite.UmbraArmor -> []
    DestructionRewrite.Heal _ -> []
  ReplacementEffect.CounterR _ -> []
  ReplacementEffect.TokenR r -> foldMap (\plus -> case plus of TokenPlus.RunEffects _ effects -> Foldable.toList effects; _ -> []) (TokenR.plus r)
  ReplacementEffect.TurnUpR _ -> []
  ReplacementEffect.AttachR _ -> []
  ReplacementEffect.TransformR (TransformR.MkTransformR _ (TransformRewrite.RunEffects effects)) -> Foldable.toList effects
  ReplacementEffect.TransformR (TransformR.MkTransformR _ (TransformRewrite.ChoosePlayer _)) -> []
  ReplacementEffect.SetInMotionR _ -> []
  ReplacementEffect.UntapR (UntapR.MkUntapR _ _ rewrite) -> case rewrite of
    UntapRewrite.RunEffects effects -> Foldable.toList effects
    UntapRewrite.RemoveStunCounter -> []
    UntapRewrite.RemoveCounterToUntap _ -> []
  ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR _ (LifeLossRewrite.RunEffects effects ifCant)) -> Foldable.toList (effects <> ifCant)
  ReplacementEffect.LifeLossR _ -> []
  ReplacementEffect.LifeGainR _ -> []
  ReplacementEffect.CounterLossR _ -> []
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ _ (DrawRewrite.RunEffects _ effects)) -> Foldable.toList effects
  ReplacementEffect.DrawR _ -> []
  ReplacementEffect.DrawCountR _ -> []
  ReplacementEffect.InstructionR _ -> []
  ReplacementEffect.DieRollR _ -> []
  ReplacementEffect.PerformerR _ -> []
  ReplacementEffect.ManaR _ -> []
  ReplacementEffect.BonusR _ -> []
  ReplacementEffect.GameLossR (GameLossR.MkGameLossR _ effects) -> Foldable.toList effects
  ReplacementEffect.CounteringR (CounteringR.MkCounteringR _ effects) -> Foldable.toList effects
  ReplacementEffect.PlaneswalkR r -> (case PlaneswalkR.rewrite r of PlaneswalkRewrite.ArrangeTopTwo -> []; PlaneswalkRewrite.RunEffects effects -> Foldable.toList effects)
  ReplacementEffect.PhaseR r -> (case PhaseR.rewrite r of PhaseRewrite.Skip -> []; PhaseRewrite.MaySkipFor effects -> Foldable.toList effects)

chosenQualityReads :: ChosenQuality.ChosenQuality Keyword.Type.Keyword -> [Filter.Type.Filter Keyword.Type.Keyword]
chosenQualityReads = Functor.getConst . Children.chosenQualityChildren (const (Functor.Const [])) (const (Functor.Const [])) (\filter_ -> Functor.Const [filter_])

-- No wildcard: a second arm that nests a program must answer here.
entryRewriteEffects :: EntryRewrite.EntryRewrite (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
entryRewriteEffects rewrite = case rewrite of
  EntryRewrite.RunEffects _ effects -> Foldable.toList effects
  -- CR 707.9g's linked trigger resolves as its own ability, under the bindings
  -- Parun.Engine.Event.Copy.becomeCopyAs stamps on it, so nothing it reads is
  -- the row's to capture.
  EntryRewrite.AsCopy _ -> []
  EntryRewrite.ChoiceOf _ -> []
  EntryRewrite.ChoiceByCoinFlip _ -> []
  EntryRewrite.ChooseQuality {} -> []
  EntryRewrite.ChoosePlayer {} -> []
  EntryRewrite.ChooseCardNames _ -> []
  EntryRewrite.NameIt _ -> []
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
  EntryRewrite.MergeInto _ -> []
  EntryRewrite.Riot -> []
  EntryRewrite.ReadAhead -> []
  EntryRewrite.Unleash -> []
  EntryRewrite.ChooseSide -> []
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

-- No wildcard: a second arm that nests a program must answer here.
damageRewriteEffects :: DamageRewrite.DamageRewrite (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
damageRewriteEffects rewrite = case rewrite of
  DamageRewrite.RunEffects effects ifCant -> Foldable.toList (effects <> ifCant)
  DamageRewrite.PreventAll -> []
  DamageRewrite.PreventRemovingShieldCounter -> []
  DamageRewrite.PreventRemovingCounters _ -> []
  DamageRewrite.PreventNext _ -> []
  DamageRewrite.PreventAllBut _ -> []
  DamageRewrite.PreventUpTo {} -> []
  DamageRewrite.PreventHalf _ -> []
  DamageRewrite.Scale _ -> []
  DamageRewrite.Redirect _ -> []
  DamageRewrite.RedirectNext _ _ -> []
  DamageRewrite.RedirectMatching _ -> []
  DamageRewrite.TurnFaceUp -> []
  DamageRewrite.AlsoToSourceController -> []
  DamageRewrite.AddDieRoll _ -> []
  DamageRewrite.HealSourceFirst -> []

tokenPlusReads :: TokenPlus.TokenPlus card effect -> [Filter.Type.Filter Keyword.Type.Keyword]
tokenPlusReads plus = case plus of
  TokenPlus.One _ -> []
  TokenPlus.ThatMany _ -> []
  TokenPlus.Instead _ -> []
  TokenPlus.InsteadCopies copied -> [copied]
  TokenPlus.RunEffects _ _ -> []

-- No wildcard: a later rewrite describing something must answer here, or its slot
-- reads go undeclared.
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
  DamageRewrite.PreventUpTo _ _ quantity -> ([], [quantity])
  DamageRewrite.PreventHalf _ -> ([], [])
  DamageRewrite.Scale (Scaling.AddMore quantity) -> ([], [quantity])
  DamageRewrite.Scale (Scaling.Multiply _) -> ([], [])
  DamageRewrite.Scale (Scaling.Subtract _) -> ([], [])
  DamageRewrite.Scale Scaling.Halve -> ([], [])
  DamageRewrite.Scale (Scaling.Exactly quantity) -> ([], [quantity])
  -- The nested effects are replacementRowEffects' answer.
  DamageRewrite.RunEffects _ _ -> ([], [])
  DamageRewrite.TurnFaceUp -> ([], [])
  DamageRewrite.AlsoToSourceController -> ([], [])
  DamageRewrite.AddDieRoll _ -> ([], [])
  DamageRewrite.HealSourceFirst -> ([], [])

filterSlotsOf :: Filter.Type.Filter Keyword.Type.Keyword -> Map.Map SlotName.SlotName SlotArity.SlotArity
filterSlotsOf = BoundSlots.slotArities

-- Less IsTarget's Binding.announcedTargets: the damage event frames that one
-- with the targets of the spell or ability causing it
-- (DamageEvent.causeTargets), not this resolution.
damageRecipientSlotsOf :: Maybe (Filter.Type.Filter Keyword.Type.Keyword) -> Map.Map SlotName.SlotName SlotArity.SlotArity
damageRecipientSlotsOf = foldMap (Map.delete Binding.announcedTargets . filterSlotsOf)

onePerSlotsOf :: OnePer.OnePer -> Map.Map SlotName.SlotName SlotArity.SlotArity
onePerSlotsOf per = case per of
  OnePer.ColorAmong among -> filterSlotsOf among
  OnePer.Owner -> Map.empty
  OnePer.CardType among -> foldMap (\(KeywordTally.MkKeywordTally within filter_) -> quantitySlots (Quantity.Type.Count (Count.Type.MkCount within filter_ Aggregation.Members))) among

maybeFilterSlots :: Maybe (Filter.Type.Filter Keyword.Type.Keyword) -> Map.Map SlotName.SlotName SlotArity.SlotArity
maybeFilterSlots = maybe Map.empty filterSlotsOf

-- A CR 615.5 rider's slot reads, less the reserved slots
-- Parun.Engine.Resolve.Effect.runPreventionRider binds as the rider runs.
riderSlotsOf :: Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Map.Map SlotName.SlotName SlotArity.SlotArity
riderSlotsOf rider =
  Map.withoutKeys
    (joinSlots (fmap slotsOf (Foldable.toList rider)))
    (Set.fromList [Binding.eventAmount, Binding.offeredDamage, Binding.preventedDamageSource])

-- Is slotsOf's answer the whole of what applying this effect reads off the
-- resolving object's bindings? Engine.orderInert may elide CR 603.3b's ordering
-- prompt only for an ability that reads nothing.
--
-- It is not where ArmDelayedTrigger captures what the ability it arms reads
-- (CR 603.7c), a Duration slotsOf's arm drops names a slot (CR 611.2b), a
-- PlayerRef is nested in a Quantity (Quantity.slotsAreExhaustive's half), or
-- CR 726.2's ControllerOfSource reads the trigger-source slot, which is not a
-- target.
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
-- fields and its nested effects.
--
-- No wildcard: a new opcode must answer here as well as in slotsOf. The `{}`
-- arms answer a constant, so a new FIELD on one is not forced. Not over
-- Parun.Engine.Children: a classification.
ownSlotsAreExhaustive :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
ownSlotsAreExhaustive effect = case effect of
  Effect.DealDamage (DealDamage.MkDealDamage parts _ _ _ _ _ _ _ _) -> Foldable.all (Quantity.slotsAreExhaustive . DamagePart.quantity) parts
  Effect.Fight {} -> True
  Effect.ModifyTarget (ModifyTarget.MkModifyTarget duration modification _ _) ->
    durationSlotsAreExhaustive duration
      && Foldable.all Quantity.slotsAreExhaustive (Projection.quantitiesOf modification)
  Effect.ChangeText x -> durationSlotsAreExhaustive (ChangeText.duration x)
  Effect.AddMana _ -> True
  Effect.Firebend _ -> True
  Effect.ActivateManaAbilities _ -> True
  Effect.ActivateWithoutPaying _ -> True
  Effect.MoveMana _ -> True
  -- The filter's reads are exhaustive by construction: no Filter atom carries a
  -- Quantity.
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
  Effect.ResolveSpell {} -> True
  Effect.TemptWithTheRing -> True
  Effect.OpenAttraction -> True
  Effect.RollToVisit -> True
  Effect.Planeswalk {} -> True
  Effect.ChaosEnsues {} -> True
  Effect.RollPlanarDie -> True
  Effect.Abandon -> True
  Effect.ResetModes -> True
  Effect.SetInMotion _ -> True
  Effect.ClaimPrize -> True
  Effect.Forage -> True
  Effect.Populate _ -> True
  Effect.TimeTravel -> True
  Effect.HoldTurnEffect -> True
  Effect.Recruit -> True
  Effect.Discover (Discover.MkDiscover _ quantity _) -> Quantity.slotsAreExhaustive quantity
  Effect.Learn -> True
  Effect.Cloak {} -> True
  Effect.ManifestDread (ManifestDread.Type.MkManifestDread _ quantity _) -> Quantity.slotsAreExhaustive quantity
  Effect.Venture {} -> True
  Effect.ExileHandThenDraw -> True
  Effect.MarkTracker mark -> Foldable.all Quantity.slotsAreExhaustive mark
  Effect.Note (NoteKind.Number quantity _) -> Quantity.slotsAreExhaustive quantity
  Effect.Note NoteKind.ManaSpent -> True
  Effect.Note NoteKind.ArtistInitials {} -> True
  Effect.Note (NoteKind.InGame _ note) -> case note of
    KeptNote.Number quantity -> Quantity.slotsAreExhaustive quantity
    KeptNote.ChosenName -> True
    KeptNote.CreatureTypeOf _ -> True
    KeptNote.TwoColors _ -> True
    KeptNote.SecretNames _ -> True
    KeptNote.RevealedNameOf _ -> True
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
  Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ placement _ _) -> Foldable.all Quantity.slotsAreExhaustive (riderQuantities riders <> placementQuantities placement)
  Effect.Draw (Draw.MkDraw _ quantity _ _ _ _ _) -> Quantity.slotsAreExhaustive quantity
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
  Effect.ResetCommanderTax {} -> True
  Effect.AddCompanions {} -> True
  Effect.GiveFromOutsideTheGame {} -> True
  Effect.BecomeStartingPlayer {} -> True
  Effect.RemoveCommanderDamage {} -> True
  Effect.RemoveFromGame {} -> True
  Effect.DrawGame {} -> True
  Effect.WinnerWinsMatch {} -> True
  Effect.ReverseTurnOrder {} -> True
  Effect.RedistributeLifeTotals -> True
  Effect.IncreaseSpeed (PlayerQuantity.MkPlayerQuantity _ quantity) -> Quantity.slotsAreExhaustive quantity
  Effect.SetCoolness (PlayerQuantity.MkPlayerQuantity _ quantity) -> Quantity.slotsAreExhaustive quantity
  Effect.DecreaseSpeed d -> Quantity.slotsAreExhaustive (SpeedDecrease.quantity d)
  -- CR 111.1's token is minted with empty bindings, so its card is literal text
  -- but for the P/T box the creating effect defines (CR 111.3).
  Effect.Create create -> Foldable.all Quantity.slotsAreExhaustive (createQuantities create)
  -- Every WRITTEN candidate is literal text THROUGHOUT, unlike Create's token:
  -- nothing bakes a conjured card's printed box. A DUPLICATE reads its card off
  -- the board.
  Effect.Conjure conjure -> Foldable.all Quantity.slotsAreExhaustive (conjureQuantities conjure)
  Effect.CreateCopy (CreateCopy.MkCreateCopy quantity original riders _ exceptions _ _ _ _) -> Foldable.all Quantity.slotsAreExhaustive (quantity : riderQuantities riders <> originalQuantities original <> copyExceptionQuantities exceptions)
  Effect.BecomeCopy (BecomeCopy.MkBecomeCopy original _ duration exceptions _ _) -> Foldable.all durationSlotsAreExhaustive duration && Foldable.all Quantity.slotsAreExhaustive (originalQuantities original <> copyExceptionQuantities exceptions)
  Effect.CopyStackObject (CopyStackObject.MkCopyStackObject _ _ quantity _ exceptions _ _ _) -> Foldable.all Quantity.slotsAreExhaustive (quantity : copyExceptionQuantities exceptions)
  Effect.SetX (SetX.MkSetX value _) -> Foldable.all Quantity.slotsAreExhaustive (NewX.quantities value)
  -- slotsOf reports the row's Filters through replacementRowSlots.
  Effect.Replace (Replace.MkReplace duration _ _ condition re) ->
    durationSlotsAreExhaustive duration
      && Foldable.all conditionSlotsAreExhaustive condition
      && Foldable.all Quantity.slotsAreExhaustive (snd (replacementRowReads re))
      && Foldable.all slotsAreExhaustive (replacementRowEffects re)
  Effect.SkipPhase (SkipPhase.MkSkipPhase _ _ _ duration count) -> durationSlotsAreExhaustive duration && Quantity.slotsAreExhaustive count
  Effect.LaterPayment (LaterPayment.MkLaterPayment duration _ _ effects _) -> durationSlotsAreExhaustive duration && Foldable.all slotsAreExhaustive effects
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
  Effect.PutCountersFrom {} -> True
  Effect.PutCounterOfEachKind {} -> True
  Effect.RemoveCounters (RemoveCounters.MkRemoveCounters _ quantity _ _) -> Quantity.slotsAreExhaustive quantity
  Effect.RemoveCountersAmong (RemoveCountersAmong.MkRemoveCountersAmong count _ _ _ _) -> Foldable.all Quantity.slotsAreExhaustive (RemovalCount.quantityOf count)
  -- CR 122.5's GIVER may carry a count too, through its ObjectRef, which is
  -- effectObjectRefs' half.
  Effect.MoveCounters (MoveCounters.MkMoveCounters _ kinds _ _ _) -> Foldable.all Quantity.slotsAreExhaustive (MovedKinds.quantityOf kinds)
  Effect.GainPlayerCounters gain -> Foldable.all (Quantity.slotsAreExhaustive . PlayerCountersPart.quantity) (PlayerCounters.parts gain)
  Effect.RemovePlayerCounters removal -> Quantity.slotsAreExhaustive (RemovePlayerCounters.quantity removal)
  Effect.PayAny payload -> Foldable.all Quantity.slotsAreExhaustive (PayAny.upTo payload)
  Effect.ChooseNumber number -> Foldable.all Quantity.slotsAreExhaustive (ChooseNumber.upTo number)
  Effect.ChooseCounterKind {} -> True
  Effect.BindAmount payload -> Quantity.slotsAreExhaustive (BindAmount.quantity payload)
  Effect.BindPlayers {} -> True
  Effect.BindObjects {} -> True
  Effect.BindLeaders {} -> True
  Effect.Tap _ -> True
  Effect.Untap _ -> True
  Effect.Unattach _ -> True
  Effect.Host _ -> True
  Effect.Detain _ -> True
  Effect.Goad {} -> True
  Effect.TriggerAbilityOf _ -> True
  Effect.ChooseSides _ -> True
  Effect.Pair _ -> True
  Effect.GrantLookAtExiled _ -> True
  Effect.MakePlotted _ -> True
  Effect.ChangeCommander _ -> True
  Effect.MakeForetold _ -> True
  Effect.MakeWarped _ -> True
  Effect.DoesNotUntapNext _ -> True
  Effect.ReturnDuringNextUntap _ -> True
  Effect.Transform _ -> True
  Effect.Convert _ -> True
  Effect.Flip _ -> True
  -- The combined face is interned with EMPTY bindings, so its text is literal.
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
  -- slotsOf's arm drops this Duration too.
  Effect.AffectPlayers (AffectPlayers.MkAffectPlayers duration _ playerEffect) ->
    Map.null (durationSlots duration) && durationSlotsAreExhaustive duration && Foldable.all Quantity.slotsAreExhaustive (PlayerEffect.resolutionQuantitiesIn playerEffect)
  Effect.RequireBlock (RequireBlock.MkRequireBlock duration _ _ _) -> durationSlotsAreExhaustive duration
  Effect.Prohibit (Prohibit.MkProhibit _ duration _) -> durationSlotsAreExhaustive duration
  Effect.ForbidAttack (ForbidAttack.MkForbidAttack duration _ _) ->
    Map.null (durationSlots duration) && durationSlotsAreExhaustive duration
  Effect.RequireAttack (RequireAttack.MkRequireAttack duration _ _) -> durationSlotsAreExhaustive duration
  Effect.ForbidBeingBlocked (ForbidBeingBlocked.MkForbidBeingBlocked duration _ _ _) -> durationSlotsAreExhaustive duration
  Effect.WaiveRule (WaiveRule.MkWaiveRule duration _ _ while) -> durationSlotsAreExhaustive duration && Foldable.all conditionSlotsAreExhaustive while
  -- Minted with EMPTY bindings, so its card is literal text (CR 114.2).
  Effect.CreateEmblem _ -> True
  Effect.BecomeMonarch (Crowned.MkCrowned _ MonarchTarget.TheController) -> True
  -- CR 726.2 reads Binding.triggerSource.
  Effect.BecomeMonarch (Crowned.MkCrowned _ MonarchTarget.ControllerOfSource) -> False
  Effect.BecomeMonarch (Crowned.MkCrowned _ (MonarchTarget.InSlot _)) -> True
  Effect.BecomeMonarch (Crowned.MkCrowned _ MonarchTarget.Nobody) -> True
  Effect.TakeTheInitiative InitiativeTarget.TheController -> True
  -- CR 727.2 reads Binding.triggerSource.
  Effect.TakeTheInitiative InitiativeTarget.ControllerOfSource -> False
  Effect.Designate (Designate.MkDesignate _ _ value) -> Foldable.all Quantity.slotsAreExhaustive value
  Effect.SetClassLevel (SetClassLevel.MkSetClassLevel _ _) -> True
  Effect.Undesignate _ -> True
  Effect.LoseEmblem {} -> True
  Effect.SetHalfLocked (SetHalfLocked.MkSetHalfLocked {}) -> True
  Effect.CounterAndMark _ -> True
  Effect.Specialize _ -> True
  Effect.Combine _ -> True
  Effect.BecomeProtector _ -> True
  Effect.Mentor _ -> True
  Effect.Exploit -> True
  Effect.GiveGift -> True
  Effect.ItBecomes _ -> True
  Effect.ExileHaunting (ExileHaunting.MkExileHaunting {}) -> True
  Effect.Attach _ -> True
  Effect.AttachAsThoughCreature _ -> True
  Effect.AttachTarget (AttachTarget.MkAttachTarget _ _) -> True
  Effect.AttachTargetToEach (AttachTarget.MkAttachTarget _ _) -> True
  Effect.AttachBound (AttachBound.MkAttachBound _ _) -> True
  Effect.AttachAll (AttachAll.MkAttachAll _ _) -> True
  Effect.PlaySubgame _ -> True
  Effect.ChoosePlayer _ -> True
  Effect.ChooseGroup _ -> True
  Effect.ChoosePlayerAtRandom choice -> Foldable.all Quantity.slotsAreExhaustive (foldMap conditionQuantities (ChoosePlayerAtRandom.whose choice))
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
  Effect.ForEach loop@(ForEach.MkForEach _ _ _ _ _ gate _ _) -> Foldable.all slotsAreExhaustive (Children.loopBodies loop) && Foldable.all (\g -> Foldable.all Quantity.slotsAreExhaustive (PayGate.perEach g) && Foldable.all Quantity.slotsAreExhaustive (foldMap Children.gateXQuantities (PayGate.x g))) gate
  Effect.ForEachNumber (ForEachNumber.MkForEachNumber upTo _ body gate _) -> Quantity.slotsAreExhaustive upTo && Foldable.all slotsAreExhaustive body && Foldable.all (\g -> Foldable.all Quantity.slotsAreExhaustive (PayGate.perEach g) && Foldable.all Quantity.slotsAreExhaustive (foldMap Children.gateXQuantities (PayGate.x g))) gate
  Effect.Repeat (Repeat.MkRepeat again body ifDone gate _ ifAgain payGate _) -> Foldable.all Quantity.slotsAreExhaustive (moreTimes again) && Foldable.all conditionSlotsAreExhaustive gate && Foldable.all slotsAreExhaustive (body <> ifDone <> ifAgain) && Foldable.all (\g -> Foldable.all Quantity.slotsAreExhaustive (PayGate.perEach g) && Foldable.all Quantity.slotsAreExhaustive (foldMap Children.gateXQuantities (PayGate.x g))) payGate
  Effect.RepeatIf (RepeatIf.MkRepeatIf process condition ifHolds _) -> conditionSlotsAreExhaustive condition && Foldable.all slotsAreExhaustive (process <> ifHolds)
  Effect.Heal _ -> True
  Effect.ChooseNewTargets _ -> True
  Effect.ChangeTargets _ -> True

-- Only ForAsLongAs can answer False (CR 611.2b).
durationSlotsAreExhaustive :: Duration.Duration -> Bool
durationSlotsAreExhaustive duration = case duration of
  Duration.UntilEndOfTurn -> True
  Duration.Indefinite -> True
  Duration.Perpetual -> True
  Duration.UntilNextStepOf _ -> True
  Duration.UntilEndOfYourNextTurn -> True
  Duration.UntilEndOfNextTurn -> True
  -- playerRefSlots' answer is complete for every arm.
  Duration.UntilEndOfNextTurnOf _ -> True
  Duration.UntilNextTurnOf _ -> True
  Duration.DuringNextOf _ -> True
  Duration.DuringYourNextTurn -> True
  Duration.DuringThatExtraTurn -> True
  Duration.DuringThatCombatPhase _ -> True
  Duration.ForAsLongAs condition _ -> conditionSlotsAreExhaustive condition
  Duration.UntilPaid _ -> True
  Duration.UntilEndOfCombat -> True
  Duration.UntilEndOfCombatOnYourNextTurn -> True
  Duration.UntilUsed _ _ -> True
  Duration.UntilEvent _ _ -> True

conditionSlotsAreExhaustive :: Condition.Type.Condition -> Bool
conditionSlotsAreExhaustive condition = case condition of
  Condition.Type.Compares c ->
    Quantity.slotsAreExhaustive (Compares.measured c) && Quantity.slotsAreExhaustive (Compares.threshold c)
  Condition.Type.Any conditions -> Foldable.all conditionSlotsAreExhaustive conditions
  Condition.Type.All conditions -> Foldable.all conditionSlotsAreExhaustive conditions
  Condition.Type.During _ -> True
  Condition.Type.IsNumber _ measured -> Quantity.slotsAreExhaustive measured

conditionHasRead :: StaticRead.StaticRead -> Condition.Type.Condition -> Bool
conditionHasRead wanted condition = case condition of
  Condition.Type.Compares c -> Quantity.hasRead wanted (Compares.measured c) || Quantity.hasRead wanted (Compares.threshold c)
  Condition.Type.Any conditions -> Foldable.any (conditionHasRead wanted) conditions
  Condition.Type.All conditions -> Foldable.any (conditionHasRead wanted) conditions
  Condition.Type.During _ -> False
  Condition.Type.IsNumber _ measured -> Quantity.hasRead wanted measured

-- Does any of these effects make the read `wanted` names? A card that reads X
-- must declare it in its cost (CR 107.3, 107.3a, 118.4); one that reads the
-- mana spent on X has its payer asked which mana that was (CR 601.2h,
-- Parun.Engine.Cost.recordXShares).
--
-- When an existing opcode gains a Quantity field, add its arm here by hand: an
-- arm written `{} -> False` keeps compiling. Exhaustive, not over
-- Parun.Engine.Children: a classification.
hasRead :: StaticRead.StaticRead -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Bool
hasRead wanted =
  let isX = wanted == StaticRead.ReadsX
      -- A ref's filter too, "mana value X or less".
      refHasRead ref = Foldable.any (Quantity.hasRead wanted) (objectRefQuantities ref) || (isX && Map.member Binding.variableX (objectRefSlots ref))
      effectHasRead effect = Foldable.any refHasRead (effectObjectRefs effect) || effectOwnHasRead effect
      filterHasRead f = isX && Map.member Binding.variableX (filterSlotsOf f)
      classHasRead restricted = isX && Map.member Binding.variableX (matchingSlots restricted)
      effectOwnHasRead effect = case effect of
        Effect.DealDamage (DealDamage.MkDealDamage parts _ _ _ _ _ _ _ _) -> Foldable.any (Quantity.hasRead wanted . DamagePart.quantity) parts
        Effect.Fight {} -> False
        Effect.ModifyTarget (ModifyTarget.MkModifyTarget _ modification _ _) -> Foldable.any (Quantity.hasRead wanted) (Projection.quantitiesOf modification)
        Effect.ChangeText {} -> False
        Effect.AddMana addition -> Quantity.hasRead wanted (ManaAddition.count addition)
        Effect.Firebend addition -> Quantity.hasRead wanted (ManaAddition.count addition)
        Effect.ActivateManaAbilities _ -> False
        Effect.ActivateWithoutPaying _ -> False
        Effect.MoveMana _ -> False
        -- The filter too: "mana value X or less" compares against X itself
        -- (Operand.AmountInSlot), which no Quantity holds.
        Effect.Search (Search.MkSearch _ _ _ _ quantity filter_ descriptions _ _ counters _ _ _ _ _ _ _ _ portion _ total _) -> Foldable.any (Quantity.hasRead wanted) (Maybe.maybeToList quantity <> searchPortionQuantities portion <> Map.elems counters <> totalCapQuantities total) || (isX && Foldable.any (Set.member Binding.variableX . BoundSlots.boundSlots) (filter_ : Foldable.toList descriptions))
        Effect.ExileAllGraveyards -> False
        Effect.Proliferate _ -> False
        Effect.Rethrow -> False
        Effect.RerollStoredResults _ -> False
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
        Effect.ResolveSpell {} -> False
        Effect.TemptWithTheRing -> False
        Effect.OpenAttraction -> False
        Effect.RollToVisit -> False
        Effect.Planeswalk {} -> False
        Effect.ChaosEnsues {} -> False
        Effect.RollPlanarDie -> False
        Effect.Abandon -> False
        Effect.ResetModes -> False
        Effect.SetInMotion _ -> False
        Effect.ClaimPrize -> False
        Effect.Forage -> False
        Effect.Populate _ -> False
        Effect.TimeTravel -> False
        Effect.HoldTurnEffect -> False
        Effect.Recruit -> False
        Effect.Discover (Discover.MkDiscover _ quantity _) -> Quantity.hasRead wanted quantity
        Effect.Learn -> False
        Effect.Cloak {} -> False
        Effect.ManifestDread (ManifestDread.Type.MkManifestDread _ quantity _) -> Quantity.hasRead wanted quantity
        Effect.Venture {} -> False
        Effect.ExileHandThenDraw -> False
        Effect.MarkTracker mark -> Foldable.any (Quantity.hasRead wanted) mark
        Effect.Note (NoteKind.Number quantity _) -> Quantity.hasRead wanted quantity
        Effect.Note NoteKind.ManaSpent -> False
        Effect.Note NoteKind.ArtistInitials {} -> False
        Effect.Note (NoteKind.InGame _ note) -> case note of
          KeptNote.Number quantity -> Quantity.hasRead wanted quantity
          KeptNote.ChosenName -> False
          KeptNote.CreatureTypeOf _ -> False
          KeptNote.TwoColors _ -> False
          KeptNote.SecretNames _ -> False
          KeptNote.RevealedNameOf _ -> False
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
        Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ riders _ _ placement _ _) -> Foldable.any (Quantity.hasRead wanted) (riderQuantities riders <> placementQuantities placement)
        Effect.Draw (Draw.MkDraw _ quantity _ _ _ _ _) -> Quantity.hasRead wanted quantity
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
        Effect.ResetCommanderTax {} -> False
        Effect.AddCompanions {} -> False
        Effect.GiveFromOutsideTheGame {} -> False
        Effect.BecomeStartingPlayer {} -> False
        Effect.RemoveCommanderDamage {} -> False
        Effect.RemoveFromGame {} -> False
        Effect.DrawGame {} -> False
        Effect.WinnerWinsMatch {} -> False
        Effect.ReverseTurnOrder {} -> False
        Effect.RedistributeLifeTotals -> False
        Effect.IncreaseSpeed (PlayerQuantity.MkPlayerQuantity _ quantity) -> Quantity.hasRead wanted quantity
        Effect.SetCoolness (PlayerQuantity.MkPlayerQuantity _ quantity) -> Quantity.hasRead wanted quantity
        Effect.DecreaseSpeed d -> Quantity.hasRead wanted (SpeedDecrease.quantity d)
        -- The token's printed P/T box is the creating effect's number too
        -- (tokenBoxQuantities).
        Effect.Create create -> Foldable.any (Quantity.hasRead wanted) (createQuantities create)
        Effect.Conjure conjure -> Foldable.any (Quantity.hasRead wanted) (conjureQuantities conjure)
        Effect.CopyStackObject (CopyStackObject.MkCopyStackObject _ _ quantity _ exceptions _ _ _) -> Foldable.any (Quantity.hasRead wanted) (quantity : copyExceptionQuantities exceptions)
        Effect.SetX (SetX.MkSetX value _) -> Foldable.any (Quantity.hasRead wanted) (NewX.quantities value)
        Effect.CreateCopy (CreateCopy.MkCreateCopy quantity original riders _ exceptions _ _ _ _) -> Foldable.any (Quantity.hasRead wanted) (quantity : riderQuantities riders <> originalQuantities original <> copyExceptionQuantities exceptions)
        Effect.BecomeCopy x -> Foldable.any (Quantity.hasRead wanted) (originalQuantities (BecomeCopy.original x) <> copyExceptionQuantities (BecomeCopy.exceptions x))
        -- CR 601.2b's X reaches the effects a rewrite or a CR 615.5 rider
        -- nests, and the row's own counts.
        Effect.Replace (Replace.MkReplace _ _ _ _ re) -> hasRead wanted (replacementRowEffects re) || Foldable.any (Quantity.hasRead wanted) (snd (replacementRowReads re))
        Effect.SkipPhase skipPhase -> Quantity.hasRead wanted (SkipPhase.count skipPhase)
        Effect.PreventNextDamage (PreventNextDamage.MkPreventNextDamage _ _ _ _ _ _ _ quantity rider) -> Quantity.hasRead wanted quantity || hasRead wanted (Foldable.toList rider)
        Effect.LaterPayment (LaterPayment.MkLaterPayment _ _ _ effects _) -> hasRead wanted (Foldable.toList effects)
        Effect.PreventAllDamage (PreventAllDamage.MkPreventAllDamage _ _ _ _ _ _ _ _ rider _) -> hasRead wanted (Foldable.toList rider)
        Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance _ _ _ _ _ _ _ _ rider _) -> hasRead wanted (Foldable.toList rider)
        Effect.RedirectDamage (RedirectDamage.MkRedirectDamage _ _ amount _ _ _ _ _ _ _ _ _) -> Foldable.any (Quantity.hasRead wanted) amount
        Effect.Counter {} -> False
        Effect.PutCounters put -> Foldable.any (Quantity.hasRead wanted . PutCountersPart.quantity) (PutCounters.parts put)
        Effect.Divide divide -> Foldable.any (Quantity.hasRead wanted) [Divide.quantity divide, Divide.fewest divide]
        Effect.PutCountersFrom {} -> False
        Effect.PutCounterOfEachKind {} -> False
        Effect.RemoveCounters (RemoveCounters.MkRemoveCounters _ quantity _ _) -> Quantity.hasRead wanted quantity
        Effect.RemoveCountersAmong (RemoveCountersAmong.MkRemoveCountersAmong count _ _ _ _) -> Foldable.any (Quantity.hasRead wanted) (RemovalCount.quantityOf count)
        Effect.MoveCounters (MoveCounters.MkMoveCounters _ kinds _ _ _) -> Foldable.any (Quantity.hasRead wanted) (MovedKinds.quantityOf kinds)
        Effect.GainPlayerCounters gain -> Foldable.any (Quantity.hasRead wanted . PlayerCountersPart.quantity) (PlayerCounters.parts gain)
        Effect.RemovePlayerCounters removal -> Quantity.hasRead wanted (RemovePlayerCounters.quantity removal)
        Effect.PayAny payload -> Foldable.any (Quantity.hasRead wanted) (PayAny.upTo payload)
        Effect.ChooseNumber number -> Foldable.any (Quantity.hasRead wanted) (ChooseNumber.upTo number)
        Effect.ChooseCounterKind {} -> False
        Effect.BindAmount payload -> Quantity.hasRead wanted (BindAmount.quantity payload)
        Effect.BindPlayers {} -> False
        Effect.BindObjects {} -> False
        Effect.BindLeaders {} -> False
        Effect.Tap _ -> False
        Effect.Untap _ -> False
        Effect.Unattach _ -> False
        Effect.Host _ -> False
        Effect.Detain _ -> False
        Effect.Goad {} -> False
        Effect.TriggerAbilityOf _ -> False
        Effect.ChooseSides _ -> False
        Effect.Pair _ -> False
        Effect.GrantLookAtExiled _ -> False
        Effect.MakePlotted _ -> False
        Effect.ChangeCommander _ -> False
        Effect.MakeForetold _ -> False
        Effect.MakeWarped _ -> False
        Effect.DoesNotUntapNext _ -> False
        Effect.ReturnDuringNextUntap _ -> False
        Effect.Transform _ -> False
        Effect.Convert _ -> False
        Effect.Flip _ -> False
        Effect.Meld _ -> False
        Effect.PhaseOut payload -> Foldable.any filterHasRead (PhaseOut.phasingIn payload)
        Effect.AddPhases _ -> False
        Effect.AddStep _ -> False
        Effect.EndTurn -> False
        Effect.EndCombatPhase -> False
        Effect.GainControl (GainControl.MkGainControl {}) -> False
        Effect.ExchangeControl _ -> False
        Effect.ArmDelayedTrigger {} -> False
        Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ playerEffect) -> Foldable.any (Quantity.hasRead wanted) (PlayerEffect.resolutionQuantitiesIn playerEffect)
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
        Effect.LoseEmblem {} -> False
        Effect.SetHalfLocked (SetHalfLocked.MkSetHalfLocked {}) -> False
        Effect.CounterAndMark _ -> False
        Effect.Specialize _ -> False
        Effect.Combine _ -> False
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
        Effect.ChoosePlayerAtRandom choice -> Foldable.any (Quantity.hasRead wanted) (foldMap conditionQuantities (ChoosePlayerAtRandom.whose choice))
        Effect.ChooseDamageSource _ -> False
        Effect.ChooseCastSpell _ -> False
        Effect.ChoosePermanents choice -> Foldable.any (Quantity.hasRead wanted) (chosenPermanentsQuantities (ChoosePermanents.permanents choice)) || filterHasRead (ChosenPermanents.filter (ChoosePermanents.permanents choice))
        Effect.RollDie rollDie -> Quantity.hasRead wanted (RollDie.count rollDie) || Foldable.any (Quantity.hasRead wanted) (RollDie.modifier rollDie)
        Effect.FlipCoin flipCoin -> case FlipCoin.count flipCoin of
          FlipCount.Coins coins -> Quantity.hasRead wanted coins
          FlipCount.UntilLoss (FlipStop.AtLossOrCount coins) -> Quantity.hasRead wanted coins
          FlipCount.UntilLoss {} -> False
        Effect.TakeExtraTurn takeExtraTurn -> Quantity.hasRead wanted (TakeExtraTurn.count takeExtraTurn)
        Effect.ShuffleIntoLibrary {} -> False
        Effect.Ante {} -> False
        Effect.PutSticker putSticker -> Foldable.any (Quantity.hasRead wanted) (PutSticker.ticketCap putSticker)
        Effect.SetOwner {} -> False
        Effect.ExchangeOwnership {} -> False
        Effect.Shuffle {} -> False
        -- "The mana you spent on {X}" reads that mana.
        Effect.OfferCast offer -> Foldable.any (Quantity.hasRead wanted) (repetitionQuantities (OfferCast.repetition offer)) || (wanted == StaticRead.ReadsManaSpentOnX && CastOffer.payableFromSpent (OfferCast.offer offer)) || (isX && Foldable.any (Set.member Binding.variableX . BoundSlots.boundSlots) (CastOffer.restriction (OfferCast.offer offer)))
        Effect.OfferNamedCopy x -> Foldable.any (Quantity.hasRead wanted) (namedCopyQuantities x)
        Effect.OfferNotedCopy {} -> False
        Effect.GrantPlayFromExile {} -> False
        Effect.GrantCopyCast {} -> False
        Effect.ForEach loop -> hasRead wanted (Foldable.toList (Children.loopBodies loop))
        Effect.ForEachNumber (ForEachNumber.MkForEachNumber upTo _ body _ _) -> Quantity.hasRead wanted upTo || hasRead wanted (Foldable.toList body)
        Effect.Repeat (Repeat.MkRepeat again body ifDone gate _ ifAgain _ _) -> Foldable.any (Quantity.hasRead wanted) (moreTimes again) || Foldable.any (conditionHasRead wanted) gate || hasRead wanted (Foldable.toList (body <> ifDone <> ifAgain))
        Effect.RepeatIf (RepeatIf.MkRepeatIf process condition ifHolds _) -> conditionHasRead wanted condition || hasRead wanted (Foldable.toList (process <> ifHolds))
        Effect.Heal _ -> False
        Effect.ChooseNewTargets _ -> False
        Effect.ChangeTargets _ -> False
   in Foldable.any effectHasRead

destroyedPermanentsSlot :: DestroyedPermanents.DestroyedPermanents -> SlotName.SlotName
destroyedPermanentsSlot permanents = case permanents of
  DestroyedPermanents.Destroyed slot -> slot
  DestroyedPermanents.Died slot -> slot

-- slotsOf's mirror for ONE effect: the slots it BINDS, which is also the set
-- Parun.CardSpec's reserved-name sweep ranges over. No wildcard: it would file
-- a new bind position under "binds nothing" in both the dataflow lint and that
-- sweep, with no diagnostic. Not over Parun.Engine.Children: a classification.
boundSlots :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set SlotName.SlotName
boundSlots effect = case effect of
  -- CR 400.7: the incarnation minted at the destination.
  Effect.MoveToZone (MoveToZone.MkMoveToZone _ _ _ mSlot _ _ _ _) -> foldMap Set.singleton mSlot
  -- CR 400.7: the anted incarnations.
  Effect.Ante (Ante.MkAnte _ _ mSlot) -> foldMap Set.singleton mSlot
  -- CR 400.7: the shuffled-in incarnations.
  Effect.ShuffleIntoLibrary shuffleIntoLibrary -> foldMap Set.singleton (ShuffleIntoLibrary.slot shuffleIntoLibrary)
  -- CR 123.6e: the placed sticker.
  Effect.PutSticker putSticker -> foldMap Set.singleton (PutSticker.bound putSticker)
  Effect.SetOwner {} -> Set.empty
  Effect.ExchangeOwnership {} -> Set.empty
  -- The tokens this Create minted (CR 603.7c).
  Effect.Create (Create.MkCreate _ _ _ mSlot _ _ _ _ _ _ _ _ _) -> foldMap Set.singleton mSlot
  -- The conjured cards.
  Effect.Conjure (Conjure.MkConjure _ _ _ _ _ mSlot _ _ _) -> foldMap Set.singleton mSlot
  -- The copy tokens minted.
  Effect.CreateCopy (CreateCopy.MkCreateCopy _ _ _ mSlot _ _ _ _ _) -> foldMap Set.singleton mSlot
  -- CR 400.7h: the spell the offered cast put on the stack.
  Effect.OfferCast offer -> foldMap Set.singleton (OfferCast.slot offer)
  Effect.BecomeCopy {} -> Set.empty
  -- CR 707.10: the copies put onto the stack.
  Effect.CopyStackObject (CopyStackObject.MkCopyStackObject _ _ _ _ _ mSlot _ _) -> foldMap Set.singleton mSlot
  Effect.SetX {} -> Set.empty
  -- CR 730.1b: the subgame's winner, reported rather than chosen.
  Effect.PlaySubgame game -> Set.singleton (PlaySubgame.winner game)
  Effect.ChoosePlayer choice -> Set.singleton (ChoosePlayer.slot choice)
  Effect.ChoosePlayerAtRandom choice -> Set.singleton (ChoosePlayerAtRandom.slot choice)
  Effect.ChooseDamageSource choice -> Set.singleton (ChooseDamageSource.slot choice)
  Effect.ChooseCastSpell choice -> Set.fromList [ChooseCastSpell.player choice, ChooseCastSpell.spell choice]
  Effect.ChoosePermanents choice -> Set.singleton (ChoosePermanents.slot choice) <> foldMap Set.singleton (ChoosePermanents.rest choice)
  Effect.ChooseGroup choice -> Set.singleton (ChooseGroup.slot choice)
  -- CR 706.4: the result the roller used, the other result of the same
  -- instruction, and the players at one end of the results.
  Effect.RollDie rollDie -> Set.singleton (RollDie.slot rollDie) <> foldMap Set.singleton (RollDie.other rollDie) <> foldMap Set.singleton (RollDie.natural rollDie) <> foldMap (Set.singleton . RollExtreme.slot) (RollDie.extreme rollDie)
  -- CR 705.2: the flips won (or heads), and those lost; where the coins belong
  -- to objects or players, those on either side.
  Effect.FlipCoin flipCoin -> Set.singleton (FlipCoin.slot flipCoin) <> foldMap Set.singleton (FlipCoin.misses flipCoin)
  -- CR 701.15a: the creatures goaded this way.
  Effect.Goad _ named -> foldMap Set.singleton named
  -- CR 701.8: how many permanents it ACTUALLY destroyed, the cards it put into
  -- a graveyard (CR 400.7's incarnations), and the PERMANENTS it destroyed.
  Effect.Destroy (Destroy.MkDestroy _ _ mSlot mBuried mPermanents) -> foldMap Set.singleton mSlot <> foldMap Set.singleton mBuried <> foldMap (Set.singleton . destroyedPermanentsSlot) mPermanents
  -- How many permanents CR 701.21a actually sacrificed, and WHICH.
  Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect _ _ mSacrificed mPermanents) -> foldMap Set.singleton mSacrificed <> foldMap Set.singleton mPermanents
  -- The PERMANENTS an edict sacrificed, and the cards it put into a graveyard.
  Effect.PlayerSacrifices playerSacrifices -> foldMap Set.singleton (PlayerSacrifices.permanents playerSacrifices) <> foldMap Set.singleton (PlayerSacrifices.buried playerSacrifices)
  -- How many milled cards matched the tally's filter, and WHICH cards the mill
  -- put in the graveyard (CR 701.17c). A card may write either without the
  -- other.
  Effect.Mill (Mill.MkMill _ _ mTally mSlot) -> foldMap (Set.singleton . MillTally.slot) mTally <> foldMap Set.singleton mSlot
  Effect.Reveal (Reveal.MkReveal _ mSlot _) -> foldMap Set.singleton mSlot
  Effect.LookAt (LookAt.MkLookAt _ slot _) -> Set.singleton slot
  Effect.Guess guess -> Set.insert (Guess.right guess) $ case Guess.subject guess of
    GuessSubject.Cards cards -> Set.singleton (CardGuess.slot cards)
    GuessSubject.SecretNumber number -> Set.singleton (NumberGuess.slot number)
    GuessSubject.Permanent _ _ slot -> Set.singleton slot
    GuessSubject.Names _ -> Set.empty
    GuessSubject.Artist _ -> Set.empty
    GuessSubject.Characteristic _ -> Set.empty
  Effect.Scry {} -> Set.empty
  -- CR 400.7: the incarnations the graveyard moves minted.
  Effect.Surveil (Surveil.MkSurveil _ _ mSlot) -> foldMap Set.singleton mSlot
  Effect.Fateseal {} -> Set.empty
  -- CR 701.30b / 701.30d.
  Effect.Clash clash -> Set.singleton (Clash.slot clash) <> foldMap (foldMap Set.singleton) [Clash.opponent clash, Clash.winner clash, Clash.winningCard clash]
  Effect.AsYouCascade {} -> Set.empty
  Effect.Explore {} -> Set.empty
  Effect.Assemble {} -> Set.empty
  Effect.Reassemble {} -> Set.empty
  Effect.Crank -> Set.empty
  Effect.Arrange payload -> foldMap Set.singleton (Arrange.slot payload)
  Effect.Connive {} -> Set.empty
  -- The damage actually dealt over every recipient (CR 120.4b), the objects it
  -- reached, and the excess (CR 120.10).
  Effect.DealDamage (DealDamage.MkDealDamage _ _ _ _ mTally mDamaged mExcessTally _ _) -> foldMap Set.singleton mTally <> foldMap Set.singleton mDamaged <> foldMap Set.singleton mExcessTally
  -- CR 120.10's excess.
  Effect.Fight (Fight.MkFight _ _ _ mExcessTally _) -> foldMap Set.singleton mExcessTally
  Effect.ModifyTarget {} -> Set.empty
  Effect.ChangeText {} -> Set.empty
  Effect.AddMana _ -> Set.empty
  Effect.Firebend _ -> Set.empty
  Effect.ActivateManaAbilities _ -> Set.empty
  Effect.ActivateWithoutPaying _ -> Set.empty
  Effect.MoveMana move -> foldMap Set.singleton (MoveMana.tally move)
  -- CR 400.7: the incarnations the destination minted, and the players whose
  -- library it read.
  Effect.Search search -> foldMap Set.singleton (Search.slot search) <> foldMap Set.singleton (Search.handSlot search) <> foldMap Set.singleton (Search.librarySlot search)
  Effect.ExileAllGraveyards -> Set.empty
  -- The permanents this proliferate ACTUALLY put a counter on.
  Effect.Proliferate targeted -> foldMap Set.singleton (targeted >>= AnotherCounter.boundOf)
  Effect.Rethrow -> Set.empty
  Effect.RerollStoredResults _ -> Set.empty
  Effect.ChooseCardName choice -> foldMap Set.singleton (ChooseCardName.bound choice)
  Effect.ChooseQuality _ -> Set.empty
  Effect.FromOutsideTheGame payload -> foldMap Set.singleton (FromOutsideTheGame.slot payload)
  Effect.ExileThisSpell -> Set.empty
  -- CR 701.39a's creature.
  Effect.Bolster (Bolster.MkBolster _ mSlot) -> foldMap Set.singleton mSlot
  Effect.Adapt _ -> Set.empty
  -- CR 701.47c's "the amassed Army".
  Effect.Amass (Amass.Type.MkAmass _ _ _ mSlot) -> foldMap Set.singleton mSlot
  -- CR 701.68c's "blighted creature".
  Effect.Blight (Blight.Type.MkBlight _ _ mSlot) -> foldMap Set.singleton mSlot
  -- Binding.earthbentLand is a reserved slot the engine stamps for its own
  -- delayed ability; reporting it would make every earthbending card fail
  -- Parun.CardSpec's reserved-binding sweep.
  Effect.Earthbend _ -> Set.empty
  -- Binding.airbentObjects is reserved likewise.
  Effect.Airbend _ -> Set.empty
  -- The reserved slots Parun.Engine.Assimilate's instructions name live in the
  -- arm's own `legal` and are never stored.
  Effect.Assimilate _ -> Set.empty
  Effect.ResolveSpell _ -> Set.empty
  Effect.TemptWithTheRing -> Set.empty
  Effect.OpenAttraction -> Set.empty
  Effect.RollToVisit -> Set.empty
  Effect.Planeswalk {} -> Set.empty
  Effect.ChaosEnsues {} -> Set.empty
  Effect.RollPlanarDie -> Set.empty
  Effect.Abandon -> Set.empty
  Effect.ResetModes -> Set.empty
  Effect.SetInMotion _ -> Set.empty
  Effect.ClaimPrize -> Set.empty
  Effect.Forage -> Set.empty
  Effect.Populate mSlot -> foldMap Set.singleton mSlot
  Effect.TimeTravel -> Set.empty
  Effect.HoldTurnEffect -> Set.empty
  Effect.Recruit -> Set.empty
  -- CR 701.57c's discovered card, as it was in exile.
  Effect.Discover (Discover.MkDiscover _ _ mSlot) -> foldMap Set.singleton mSlot
  Effect.Learn -> Set.empty
  -- The permanents the cloaks put onto the battlefield (CR 701.58a).
  Effect.Cloak (Cloak.MkCloak _ _ _ _ mSlot) -> foldMap Set.singleton mSlot
  -- The permanents the manifests put onto the battlefield (CR 701.62a).
  Effect.ManifestDread (ManifestDread.Type.MkManifestDread _ _ mSlot) -> foldMap Set.singleton mSlot
  Effect.Venture {} -> Set.empty
  Effect.ExileHandThenDraw -> Set.empty
  -- How many letters were noted for the first time.
  Effect.Note (NoteKind.ArtistInitials initials) -> Set.singleton (ArtistInitials.new initials)
  Effect.Note NoteKind.ManaSpent -> Set.empty
  Effect.Note NoteKind.Number {} -> Set.empty
  Effect.Note NoteKind.InGame {} -> Set.empty
  Effect.MarkTracker {} -> Set.empty
  -- CR 701.38a: the objects tied for most votes. A word vote has one slot per
  -- word, holding its tally (CR 701.38b); a player vote one slot holding every
  -- player's tally.
  Effect.Vote (Vote.MkVote _ choices _ _) -> case choices of
    VoteChoices.Objects objects -> Set.singleton (VoteObjects.slot objects) <> foldMap Set.singleton (VoteObjects.others objects)
    VoteChoices.Words voteWords -> Set.fromList (NonEmpty.toList voteWords)
    VoteChoices.Players players -> Set.singleton (VotePlayers.slot players)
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
  Effect.Draw (Draw.MkDraw _ _ mSlot mDrawers mCounted mAmong _) -> foldMap (foldMap Set.singleton) [mSlot, mDrawers, mCounted, mAmong]
  -- CR 701.9a's cards "discarded this way", as CR 400.7's incarnations
  -- (Parun.CardSpec's "no dangling or unused slots").
  Effect.Discard subject -> case subject of
    Discard.Counted (CountedDiscard.MkCountedDiscard _ _ mDiscarded _) -> foldMap Set.singleton mDiscarded
    Discard.These (TheseDiscard.MkTheseDiscard _ mDiscarded) -> foldMap Set.singleton mDiscarded
    Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard _ _ mDiscarded) -> foldMap Set.singleton mDiscarded
  -- How much life was ACTUALLY lost, summed over the players (CR 702.101a).
  Effect.LoseLife (LifeLoss.MkLifeLoss _ _ _ mTally) -> foldMap Set.singleton mTally
  Effect.GainLife {} -> Set.empty
  -- How much life the controller lost in the exchange.
  Effect.ExchangeLifeTotals x -> foldMap Set.singleton (LifeExchange.tally x)
  Effect.ExchangeValues _ -> Set.empty
  Effect.ExchangeZones _ -> Set.empty
  Effect.ExchangeCardZones _ -> Set.empty
  Effect.SetLifeTotal {} -> Set.empty
  Effect.LoseGame {} -> Set.empty
  Effect.WinGame {} -> Set.empty
  Effect.ResetCommanderTax {} -> Set.empty
  Effect.AddCompanions {} -> Set.empty
  Effect.GiveFromOutsideTheGame given -> Set.fromList [GiveFromOutsideTheGame.player given, GiveFromOutsideTheGame.slot given]
  Effect.BecomeStartingPlayer {} -> Set.empty
  Effect.RemoveCommanderDamage {} -> Set.empty
  Effect.RemoveFromGame {} -> Set.empty
  Effect.DrawGame {} -> Set.empty
  Effect.WinnerWinsMatch {} -> Set.empty
  Effect.ReverseTurnOrder {} -> Set.empty
  Effect.RedistributeLifeTotals -> Set.empty
  Effect.IncreaseSpeed {} -> Set.empty
  Effect.SetCoolness {} -> Set.empty
  Effect.DecreaseSpeed {} -> Set.empty
  Effect.Replace (Replace.MkReplace _ _ _ _ re) -> foldMap boundSlots (replacementRowEffects re)
  Effect.SkipPhase {} -> Set.empty
  -- CR 615.5's rider is an effect list, so a name IT authors is this card's.
  Effect.PreventNextDamage (PreventNextDamage.MkPreventNextDamage _ _ _ _ _ _ _ _ rider) -> foldMap boundSlots rider
  Effect.LaterPayment (LaterPayment.MkLaterPayment _ _ _ effects _) -> foldMap boundSlots effects
  Effect.PreventAllDamage (PreventAllDamage.MkPreventAllDamage _ _ _ _ _ _ _ _ rider _) -> foldMap boundSlots rider
  Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance _ _ _ _ _ _ _ _ rider _) -> foldMap boundSlots rider
  Effect.RedirectDamage {} -> Set.empty
  -- How many spells were ACTUALLY countered and which, and the permanents whose
  -- abilities were (CR 113.7).
  Effect.Counter (Counter.MkCounter _ mSlot mSources mInstead) -> foldMap Set.singleton mSlot <> foldMap Set.singleton mSources <> foldMap (foldMap Set.singleton . CounterDestination.slot) mInstead
  -- The permanents this placement ACTUALLY put a counter on.
  Effect.PutCounters putCounters -> foldMap Set.singleton (PutCounters.slot putCounters)
  Effect.Divide divide -> Set.singleton (Divide.slot divide)
  Effect.PutCountersFrom {} -> Set.empty
  Effect.PutCounterOfEachKind payload -> foldMap Set.singleton (PutCounterOfEachKind.tally payload)
  -- CR 122.1: how many counters the removal actually took off.
  Effect.RemoveCounters removeCounters -> foldMap Set.singleton (RemoveCounters.tally removeCounters)
  Effect.RemoveCountersAmong removeCounters -> foldMap Set.singleton (RemoveCountersAmong.tally removeCounters)
  -- How many counters CR 122.5 ACTUALLY moved.
  Effect.MoveCounters (MoveCounters.MkMoveCounters _ _ mSlot _ _) -> foldMap Set.singleton mSlot
  Effect.GainPlayerCounters {} -> Set.empty
  Effect.RemovePlayerCounters removal -> foldMap Set.singleton (RemovePlayerCounters.tally removal)
  -- CR 107.14 / 119.4: how much the payer paid.
  Effect.PayAny payload -> Set.singleton (PayAny.slot payload)
  Effect.ChooseNumber (ChooseNumber.MkChooseNumber slot _ _ _ _) -> Set.singleton slot
  Effect.ChooseCounterKind choice -> Set.singleton (ChooseCounterKind.slot choice)
  Effect.BindAmount payload -> Set.singleton (BindAmount.slot payload)
  Effect.BindPlayers payload -> Set.singleton (BindPlayers.slot payload)
  Effect.BindObjects payload -> Set.singleton (BindObjects.slot payload)
  Effect.BindLeaders payload -> Set.singleton (BindLeaders.slot payload)
  Effect.Tap tap -> foldMap Set.singleton (Tap.tapped tap)
  Effect.Untap _ -> Set.empty
  Effect.Unattach _ -> Set.empty
  Effect.Host _ -> Set.empty
  Effect.Detain _ -> Set.empty
  Effect.TriggerAbilityOf _ -> Set.empty
  Effect.ChooseSides _ -> Set.empty
  Effect.Pair _ -> Set.empty
  Effect.GrantLookAtExiled _ -> Set.empty
  Effect.MakePlotted _ -> Set.empty
  Effect.ChangeCommander _ -> Set.empty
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
  -- How many named permanents actually phased out.
  Effect.PhaseOut phaseOut -> foldMap Set.singleton (PhaseOut.slot phaseOut)
  Effect.AddPhases _ -> Set.empty
  Effect.AddStep _ -> Set.empty
  Effect.EndTurn -> Set.empty
  Effect.EndCombatPhase -> Set.empty
  -- CR 608.2c: the objects whose control this instruction set.
  Effect.GainControl (GainControl.MkGainControl _ _ mSlot _) -> foldMap Set.singleton mSlot
  Effect.ExchangeControl _ -> Set.empty
  Effect.ArmDelayedTrigger {} -> Set.empty
  -- CR 611.2a: the spell whose cast uses the grant up, bound after this
  -- resolution by Parun.Engine.Cast.bindUser.
  Effect.AffectPlayers (AffectPlayers.MkAffectPlayers (Duration.UntilUsed slot _) _ _) -> foldMap Set.singleton slot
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
  Effect.LoseEmblem {} -> Set.empty
  Effect.SetHalfLocked (SetHalfLocked.MkSetHalfLocked {}) -> Set.empty
  Effect.CounterAndMark _ -> Set.empty
  Effect.Specialize _ -> Set.empty
  Effect.Combine _ -> Set.empty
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
  -- The loop's member slot, plus every name the BODY authors, left bound once
  -- the loop is over to the union across its members.
  Effect.ForEach loop -> Set.insert (ForEach.slot loop) (foldMap boundSlots (Children.loopBodies loop))
  Effect.ForEachNumber (ForEachNumber.MkForEachNumber _ slot body _ _) -> Set.insert slot (foldMap boundSlots body)
  Effect.Repeat (Repeat.MkRepeat _ body ifDone _ _ ifAgain _ _) -> foldMap boundSlots (body <> ifDone <> ifAgain)
  Effect.RepeatIf (RepeatIf.MkRepeatIf process _ ifHolds _) -> foldMap boundSlots (process <> ifHolds)
  Effect.Heal _ -> Set.empty
  Effect.ChooseNewTargets _ -> Set.empty
  Effect.ChangeTargets _ -> Set.empty

-- CR 608.2b: the ONE recipient still legal in `slot`: nothing when the slot
-- named none, its target became illegal, or it names SEVERAL
-- (Binding.oneBySlot). Parun.AbilitySlotLintSpec's "no multi-target slot is
-- read one at a time" keeps a card from aiming one of those at such a reader.
legalOne :: SlotName.SlotName -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe Recipient.Recipient
legalOne slot legal = Map.lookup slot (Binding.oneBySlot legal)

-- Every recipient still legal in `slot` (CR 608.2b).
legalMany :: SlotName.SlotName -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> [Recipient.Recipient]
legalMany slot legal = Set.toList (Map.findWithDefault Set.empty slot legal)

-- The players a PlayerRef names DURING a resolution, read from the slots this
-- resolution filled rather than the source's bindings, with CR 608.2h's last
-- known information for an object the clause has already moved. Nobody where
-- the slot is unfilled or illegal (CR 608.2b). In PlayerId order; a caller with
-- an ordering rule imposes it.
playerRefPlayers :: Resolution.Resolution -> GameState.GameState -> PlayerRef.PlayerRef -> [PlayerId.PlayerId]
playerRefPlayers resolution gs =
  Maybe.fromMaybe [] . Players.named (resolutionReads resolution gs) gs

-- What a resolution of `resolving`, an ability of @source@, reads, cut to the
-- range Plane.rangePerspective gives it. A plural object read also sees the
-- groups this resolution bound (Binding.objectsBySlot); the singular one keeps
-- to `legal`.
resolutionReads :: Resolution.Resolution -> GameState.GameState -> Players.Reads
resolutionReads resolution gs =
  let groups = Binding.objectsBySlot (Resolution.legal resolution) (slotBindings (Resolution.resolving resolution) gs)
   in (Players.resolution (\x -> Projection.controllerAsMoved (Resolution.source resolution) x gs) (\x -> Game.ownerWithLastKnown x gs) (\x -> Just (Projection.viewOfObject x gs)) (Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) gs) (Resolution.legal resolution) (Plane.rangePerspective (Resolution.source resolution) (Resolution.controller resolution) gs) (Resolution.controller resolution) gs)
        { Players.slotObjects = \slot -> fmap Set.toList (Map.lookup slot groups),
          Players.sourceObject = Just (Resolution.source resolution)
        }

-- CR 608.2d: the candidates an ObjectRef.ChosenPermanents offers, out of its
-- zone. Outside the battlefield, its cards the Filter matches, in APNAP order
-- of owner and then ascending ObjectId.
--
-- After them, the same read over the chooser's ownZones, where the chooser ref
-- names one seat; Parun.Codec.ChosenPermanents refuses the ref that can name
-- several beside ownZones.
chosenCandidates :: Resolution.Resolution -> GameState.GameState -> ChosenPermanents.ChosenPermanents -> [ObjectId.ObjectId]
chosenCandidates resolution gs choice =
  let -- CR 614.12a: an as-enters choice is made before the permanent enters, so
      -- it can't name the entering subject (Scratch.enteringSubjects).
      shared = case ChosenPermanents.zone choice of
        Zone.Battlefield -> filter (\x -> Map.notMember x (Scratch.enteringSubjects (GameState.scratch gs))) (battlefieldMatching resolution gs (ChosenPermanents.filter choice))
        zone -> Foldable.concatMap (inZoneOf zone) (Game.apnapOrder gs)
      context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
      viewOf = Projection.viewsOf gs
      baked = Filter.bakeBound (Binding.playerSlots (slotBindings (Resolution.resolving resolution) gs)) Map.empty Map.empty (const Nothing) (ChosenPermanents.filter choice)
      inZoneOf zone pid = List.sort (filter (\oid -> Filter.matches context (viewOf oid) baked) (Game.cardsIn zone pid gs))
   in shared <> case playerRefPlayers resolution gs (ChosenPermanents.chooser choice) of
        [pid] -> Foldable.concatMap (\x -> inZoneOf x pid) (Set.toList (ChosenPermanents.ownZones choice))
        _ -> []

-- CR 800.4i: the permanents a departed player the Filter names controlled just
-- before leaving, matched as they were then, for an instruction that only reads
-- them. By the ids they had: one its controller only borrowed may be live under
-- its owner, the rest are last known information (CR 608.2h).
-- docs/decisions/what-a-count-reads-of-a-player-who-has-left-the-game.md.
departedMatching :: Resolution.Resolution -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
departedMatching resolution gs filter_ =
  let context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
      held = Count.departedHoldings (effectViewOf resolution gs) context gs Zone.Battlefield
   in Map.keys (Map.filter (\view -> Filter.matches context view filter_) (Map.unions (Maybe.mapMaybe held (Set.toList (Filter.namedHolders context filter_)))))

-- Every zone at once, in ascending id, less a phased-out permanent (CR
-- 702.26b), which stays in the objects map
-- (data/scenarios/archenemy/i-am-never-alone-copies-no-phased-out-commander.json).
matchingAnywhere :: Resolution.Resolution -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
matchingAnywhere resolution gs filter_ =
  let context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
      viewOf = Projection.viewsOf gs
      admitted oid _ = Map.notMember oid (GameState.phasedOut gs) && Filter.matches context (viewOf oid) filter_
   in Map.keys (Map.filterWithKey admitted (GameState.objects gs))

-- CR 109.2's battlefield, narrowed by an effect-borne Filter and sorted into
-- CR 608.2f's APNAP order. Shared by ObjectRef.EachMatching and
-- chosenCandidates, so the sweep and the offer cannot disagree about what
-- matches.
--
-- CR 303.4b's host is read live.
--
-- Through effectContext, never a bare contextFor: Filter.IsBound answers False
-- for every candidate against an empty slot map, so "each other creature" (`Not
-- (IsBound "target")`) would silently sweep in its own target.
battlefieldMatching :: Resolution.Resolution -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
battlefieldMatching resolution gs filter_ =
  let context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
      viewOf = Projection.viewsOf gs
      -- CR 603.2's player slots baked in: Filter.matches answers
      -- Filter.HeldByBound False wherever the Context binds its slot to no one
      -- player, so an unbaked "that player controls" sweeps nobody
      -- (data/scenarios/card-trigger's Total War scenarios).
      baked = Filter.bakeBound (Binding.playerSlots (slotBindings (Resolution.resolving resolution) gs)) Map.empty Map.empty (const Nothing) filter_
      grants = Projection.controlGrants gs
      -- CR 801.10 / 801.5a: only permanents in the controller's range, or every
      -- one for CR 801.18's planar source.
      reach = Plane.rangePerspective (Resolution.source resolution) (Resolution.controller resolution) gs
      -- CR 608.2d: the OfEachOtherCandidate operand compares against the rest
      -- of what matches.
      matching =
        Filter.amongCandidates context viewOf baked $
          filter
            (\oid -> Foldable.all (\you -> Projection.objectInRangeGiven grants you oid gs) reach)
            -- CR 614.12: less a batch an entry loop or its as-enters effects
            -- hold off the battlefield (Scratch.enteringBeside), and, for an
            -- entering permanent's own as-enters effect, less that permanent
            -- (Scratch.enteringSubjects), unless the filter names it
            -- (cr-614-12-overlaid-terrain-entering-as-a-land-does-not-sacrifice-itself).
            (Set.toList (Set.difference (GameState.battlefield gs) (Set.union (Scratch.enteringBeside scratch) subjects)))
      scratch = GameState.scratch gs
      subjects
        | Map.member (Resolution.resolving resolution) (Scratch.enteringSubjects scratch) && not (Filter.confinedToSource filter_) = Map.keysSet (Scratch.enteringSubjects scratch)
        | otherwise = Set.empty
      order = Game.apnapOrder gs
      last_ = Foldable.length order
      seat oid = case Projection.controllerOfGiven grants oid gs of
        Nothing -> last_
        Just pid -> Maybe.fromMaybe last_ (List.elemIndex pid order)
   in List.sortOn (\oid -> (seat oid, oid)) matching

-- CR 508.1b / 608.2h: the player or planeswalker each creature the slot holds
-- is attacking, live or as last known. A creature attacking a battle, or
-- nothing (CR 506.4c), names nothing: Raid Bombardment's ruling (2023-09-01),
-- save where the reference counts battles (Battle Myrsphere). A
-- permanent answers by its card types now, not by the announcement (CR 506.4e;
-- planeswalker-combat/cr-506-4e-raid-bombardment-damages-a-planeswalker-attacked-as-a-battle).
attackedBy :: Resolution.Resolution -> GameState.GameState -> AttackedBy.AttackedBy -> [Recipient.Recipient]
attackedBy resolution gs (AttackedBy.MkAttackedBy slot battles) =
  let permanent oid
        | Projection.isPlaneswalkerOf oid gs = Just (Recipient.ToPlaneswalker oid)
        | battles && Projection.isBattleOf oid gs = Just (Recipient.ToBattle oid)
        | otherwise = Nothing
      attacked target = case target of
        AttackTarget.OfPlayer pid -> Just (Recipient.ToPlayer pid)
        AttackTarget.OfPlaneswalker oid -> permanent oid
        AttackTarget.OfBattle oid -> permanent oid
   in ListUtils.nubOrd (Maybe.mapMaybe (\x -> attacked =<< Game.attackTargetWithLastKnown x gs) (objectRefObjects resolution gs (ObjectRef.InSlot slot)))

-- The objects an ObjectRef names during a resolution, for every arm whose
-- answer is a read. The arms that are a CR 608.2d question answer [] here and
-- are carried out by the opcode arms that reach the Game monad.
--
-- The list is fixed at the moment the caller runs (CR 608.2h). The caller owes
-- CR 608.2f's other half: it hands the whole list to its funnel as one batch
-- rather than calling it per element.
--
-- A caller that stores a continuous effect owes CR 611.2c: it freezes this
-- answer as Affected.TheseObjects, less what CR 702.26e leaves out
-- (Resolve.Effect.frozenAffected). Nothing enforces it; such a caller must not
-- reach for Affected.Matching, a static ability's set.
--
-- The arms folding over per-player zones answer in APNAP order (CR 608.2f),
-- then ascending ObjectId; the arms over a shared zone keep that zone's own
-- order. CR 608.2f's secondary sentence and CR 701.44d's per-seat choice are
-- asked in `forEachOrder`.
objectRefObjects :: Resolution.Resolution -> GameState.GameState -> ObjectRef.ObjectRef -> [ObjectId.ObjectId]
objectRefObjects resolution gs ref = case ref of
  ObjectRef.InSlot slot -> case slotGroup slot (Resolution.resolving resolution) gs of
    -- Ahead of the target read and not subject to `legal`: a group binding is a
    -- definition, never a target (CR 115.10a). slotGroup says why being ahead
    -- is safe.
    Just group -> Foldable.toList group
    Nothing -> Maybe.mapMaybe Recipient.objectOf (legalMany slot (Resolution.legal resolution))
  ObjectRef.EachMatching filter_ -> battlefieldMatching resolution gs filter_
  -- A CR 608.2d question, asked in Resolve.Effect.askingObjects. Under an
  -- opcode that never reaches that function this empty answer is an inert
  -- card-data error, which Parun.EffectLintSpec's inertChoosers rejects.
  ObjectRef.ChosenPermanents _ -> []
  -- CR 303.4b read off each object the slot holds: what is attached to it now,
  -- or, once it has left, CR 608.2h's record of what was attached as it left,
  -- still on the battlefield: CR 704.5n unattaches an Equipment before a dies
  -- trigger resolves (cass-hand-of-vengeance-*).
  --
  -- In the graveyard instead, CR 400.7f's finding: what each id attached to a
  -- departed host became where its one logged move put it into a graveyard; a
  -- host still here has buried nothing. One move and no further, as
  -- Game.publicIncarnations reads CR 400.7j.
  ObjectRef.AttachedToBound (AttachedToBound.MkAttachedToBound slot filter_ zone) ->
    let hosts = objectRefObjects resolution gs (ObjectRef.InSlot slot)
        departedWith host
          | Set.member host (GameState.battlefield gs) = Set.empty
          | otherwise = maybe Set.empty (Map.keysSet . LastKnown.attached) (Game.lastKnownOf host gs)
        attachedTo host
          | Set.member host (GameState.battlefield gs) = Game.attachments host gs
          | otherwise = departedWith host
        attached = foldMap attachedTo hosts
     in case zone of
          Zone.Graveyard ->
            let context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
                viewOf = Projection.viewsOf gs
                buried arrival = Game.zoneOf arrival gs == Just Zone.Graveyard && Filter.matches context (viewOf arrival) filter_
             in Foldable.concatMap (\oid -> filter buried (Game.arrivalsOf WhichTurn.ThisTurn oid gs)) (Set.toList (foldMap departedWith hosts))
          _ -> filter (\x -> Set.member x attached) (battlefieldMatching resolution gs filter_)
  -- An attacked player is no object; objectRefRecipients names one.
  ObjectRef.AttackedBy slot -> Maybe.mapMaybe Recipient.objectOf (attackedBy resolution gs slot)
  -- CR 608.2h: the host each object the slot holds has now, or had as it last
  -- existed, by the id it had then. A host that has since moved is a new object
  -- (CR 400.7), so an opcode over that id acts on nothing but a copy, which
  -- Common.castableCopy makes from its last known information (CR 707.12;
  -- spellweaver-volute-copies-its-card-by-last-known-information-after-both-have-moved).
  -- "Enchanted creature" asks no Filter of a host that is no creature any more:
  -- docs/decisions/the-creature-captured-by-the-consulate-redirects-to-after-it-leaves.md.
  -- A Filter reads the host as it is now, so a departed one matches nothing.
  -- `leftFirst` keeps a host that left before the slot's object did:
  -- docs/decisions/whether-a-creature-that-left-before-its-aura-still-deals-the-damage-the-aura-gives-it.md.
  ObjectRef.HostOfBound (HostOfBound.MkHostOfBound slot filter_ leftFirst) ->
    let hostOf = if leftFirst then Game.hostWithLastKnown else Game.hostAsLastExisted
        hosts = ListUtils.nubOrd (Maybe.mapMaybe (\x -> hostOf x gs) (objectRefObjects resolution gs (ObjectRef.InSlot slot)))
     in maybe hosts (\f -> matchingFromAmong resolution gs f hosts) filter_
  -- Names a player, so no object; objectRefRecipients names them.
  ObjectRef.LastDamagerController _ -> []
  -- CR 120.1 / 608.2h: the sources of that turn's damage the payload admits,
  -- each judged as it dealt the damage, so "you controlled at the time" reads
  -- the deal-time controller. Once each, in the order each first dealt such
  -- damage, by the id it dealt it under, never the object it became (CR 400.7).
  ObjectRef.DamageSources (DamageSources.MkDamageSources dealt by which) ->
    let context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
        views = Count.historyViews (effectViewOf resolution gs) context gs (EventShape.SourceDealtDamage dealt) (fmap LoggedEvent.event (Foldable.toList (Game.turnLog which (Filter.perspective context) gs)))
     in ListUtils.nubOrd (Maybe.mapMaybe Filter.identity (filter (\view -> Filter.matches context view by) views))
  -- CR 400.7j: each object the slot holds, followed through the whole game's
  -- logged zone changes to the objects it is now; given an `among`, kept only
  -- where that slot holds the incarnation too
  -- (ante-bronze-tablet-destroyed-in-response-trades-only-the-target,
  -- heart-shaped-herb-cannot-return-a-darksteel-colossus-from-its-library).
  ObjectRef.FromAnywhere (FromAnywhere.MkFromAnywhere slot among reach) ->
    let held named = case (reach, Binding.objectsOf named (resolvingBindings (Resolution.resolving resolution) gs)) of
          -- Past slotGroup, which leaves a phased-out member out
          -- (docs/decisions/whether-the-highland-runner-finds-a-phased-out-commander.md).
          (Reach.EvenPhasedOut, Just group) -> Foldable.toList group
          _ -> objectRefObjects resolution gs (ObjectRef.InSlot named)
        follow = case reach of
          Reach.PublicZone -> Game.publicIncarnations
          Reach.AnyZone -> Game.currentIncarnations
          Reach.EvenPhasedOut -> Game.currentIncarnations
        followed = Foldable.concatMap (\x -> follow x gs) (held slot)
     in maybe followed (\named -> filter (\x -> Foldable.elem x (held named)) followed) among
  ObjectRef.AllOf refs -> ListUtils.nubOrd (Foldable.concatMap (objectRefObjects resolution gs) refs)
  -- CR 109.2a over CR 400.1's per-player graveyards. Whose is
  -- Target.zoneScopePlayers: CR 109.5's perspective, or the players another
  -- slot of this announcement targets.
  ObjectRef.EachCardInGraveyard (EachCardInGraveyard.MkEachCardInGraveyard scope filter_) ->
    -- With CR 303.4b's host filled for "return enchanted creature card".
    let context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
     in Foldable.concatMap (\pid -> graveyardCardsOf context gs pid filter_) (Target.zoneScopePlayers (Plane.rangePerspective (Resolution.source resolution) (Resolution.controller resolution) gs) (Just (Resolution.controller resolution)) (Resolution.legal resolution) scope gs)
  -- Only the resolving controller's hand, in the zone's own order (CR 402.3),
  -- or each member's for a planar source in Two-Headed Giant (CR 901.12c;
  -- data/scenarios/planechase/cr-901-12c-academy-at-tolaria-west-s-chaos-discards-each-member-s-hand.json).
  -- A move reads the controller's own hand instead (CR 810.5,
  -- Resolve.Arms.Zones.moveToZone).
  ObjectRef.EachCardInYourHand -> Foldable.concatMap (\you -> Game.cardsIn Zone.Hand you gs) (Plane.planarYous (Resolution.source resolution) (Resolution.controller resolution) gs)
  -- CR 109.2a over the hands or libraries Target.zoneScopePlayers names, in
  -- APNAP order (CR 608.2f) across seats, and within a seat in the zone's own
  -- order. CR 108.2 keeps a token out (Game.cardsIn). Not a search
  -- (CR 701.23a), so no shuffle.
  --
  -- effectContext and not Filter.contextFor, or a filter reading a slot is
  -- vacuously False here (data/scenarios/resolve's Hour of Glory scenarios).
  ObjectRef.EachCardInHiddenZone (EachCardInHiddenZone.MkEachCardInHiddenZone hidden scope mFilter) ->
    let context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
        inZone = case hidden of
          HiddenZone.Hand -> Zone.Hand
          HiddenZone.Library -> Zone.Library
        held pid =
          let cards = Game.cardsIn inZone pid gs
           in maybe cards (\filter_ -> Filter.amongCandidates context (Projection.viewsOf gs) filter_ cards) mFilter
     in Foldable.concatMap held (Target.zoneScopePlayers (Plane.rangePerspective (Resolution.source resolution) (Resolution.controller resolution) gs) (Just (Resolution.controller resolution)) (Resolution.legal resolution) scope gs)
  -- CR 108.2 keeps a token and a copy out of "card" (Game.isCardObject;
  -- data/scenarios/static-discharge-intensifies.json).
  ObjectRef.EachCard filter_ -> filter (\oid -> Game.isCardObject oid gs) (matchingAnywhere resolution gs filter_)
  ObjectRef.EachAnywhere filter_ -> matchingAnywhere resolution gs filter_
  -- CR 903.3: read off the designation and not through a filter, so a commander
  -- CR 702.26b or a change of owner (CR 407.3) hides is still theirs.
  ObjectRef.EachCommander whose -> Foldable.concatMap (\pid -> Commander.commandersOf pid gs) (playerRefPlayers resolution gs whose)
  -- CR 607.2a's linked set: the cards Game.linkedPile files against this
  -- effect's source, which a stated Filter then narrows. `source` and not
  -- `resolving`, since CR 607.2a links two abilities of one object and for a
  -- dies trigger the two ids differ. Ascending id, exile being one shared zone
  -- (CR 400.1).
  --
  -- Only what the exiling abilities paired with the resolving one exiled
  -- (Binding.isLinkedExile, CR 607.5;
  -- data/scenarios/wormfang-crab-returns-only-what-its-own-trigger-exiled.json).
  --
  -- An ability referring back to what its own earlier instruction exiled names
  -- the slot that instruction bound instead (CR 400.7j, 608.2c).
  --
  -- A named pile is the cards that one ability exiled: another exiling ability
  -- of the same object is not read (Parun.ResolveSpec's "Synthetic Split
  -- Reliquary returns only").
  --
  -- The top card is the pile's first, linkedPile answering in arrival order,
  -- which a shuffled move takes from Prompt.Shuffle (CR 701.24a;
  -- data/scenarios/parallel-thoughts-replaces-a-draw-with-the-top-card-of-its-pile.json).
  ObjectRef.EachCardInExiledPile (EachCardInExiledPile.MkEachCardInExiledPile pile mFilter top departed) ->
    let context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
        viewOf = Count.orLastKnown (Just . Projection.viewsOf gs) gs
        stated oid = case mFilter of
          Nothing -> True
          Just filter_ -> maybe False (\view -> Filter.matches context view filter_) (viewOf oid)
        reader = resolvingAbilityName (Resolution.resolving resolution) gs
        acquisition = Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) gs (Resolution.source resolution)
        held
          | departed = Set.toAscList (Game.everExiled reader acquisition pile (Resolution.source resolution) gs)
          | otherwise = Game.linkedPile (Just (Resolution.controller resolution)) reader acquisition pile (Resolution.source resolution) gs
     in (if top then take 1 else id) (filter stated held)
  -- CR 702.99b. Keyed on the source's id alone, so a trigger whose creature has
  -- since left still finds the card it last had encoded (CR 608.2h).
  ObjectRef.EachCardEncodedOnSource mFilter ->
    let context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
        viewOf = Projection.viewsOf gs
        stated oid = case mFilter of
          Nothing -> True
          Just filter_ -> Filter.matches context (viewOf oid) filter_
     in filter
          (\oid -> Map.lookup oid (Links.encoded (GameState.links gs)) == Just (Resolution.source resolution) && stated oid)
          (Set.toList (GameState.exile gs))
  -- CR 109.2b: "spell" means the stack. In the STACK's own order, top first
  -- (CR 405.2), not APNAP, and read LIVE (CR 608.2h). In Grand Melee, the
  -- resolving object's own marker's stack
  -- (docs/decisions/which-stack-and-turn-a-resolving-grand-melee-object-names.md).
  ObjectRef.EachSpell filter_ ->
    let context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
        viewOf = Projection.viewsOf gs
     in filter
          (\oid -> Game.isSpell oid gs && Filter.matches context (viewOf oid) filter_)
          (TurnRegisters.stack (GameState.turn gs))
  -- CR 113.9. Game.isAbility is the SIBLING classification of Game.isSpell,
  -- never its complement. Same order, read LIVE.
  ObjectRef.EachAbility filter_ ->
    let context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
        viewOf = Projection.viewsOf gs
     in filter
          (\oid -> Game.isAbility oid gs && Filter.matches context (viewOf oid) filter_)
          (TurnRegisters.stack (GameState.turn gs))
  -- CR 405.1's whole zone. Same order, read LIVE.
  ObjectRef.EachOnStack filter_ ->
    let context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
        viewOf = Projection.viewsOf gs
     in filter
          (\oid -> Filter.matches context (viewOf oid) filter_)
          (TurnRegisters.stack (GameState.turn gs))
  ObjectRef.Players _ -> []
  -- CR 401.2's ordered pile, top first (CR 121.1). A shorter library gives what
  -- it has (CR 609.3). Delivered in the turn order (CR 608.2f, 101.4), which
  -- also drops a player CR 800.4 removed.
  --
  -- The depth is evaluated here (CR 608.2h), off the announcement CR 601.2b
  -- left on the resolving object, so `resolving` rather than `source` is the
  -- announcedOn id, and once per library, with that library's player as the
  -- recipient. A depth that will not evaluate, or evaluates negative, is zero
  -- cards (CR 107.2, 107.1b).
  --
  -- Cards, so a token waiting in the library for CR 704.5d is passed over
  -- (data/scenarios/warp-world-counts-a-token-but-reveals-only-cards.json).
  --
  -- The Bottom end's cards are named top first all the same. The depth counts
  -- only the cards matching the Filter
  -- (data/scenarios/bank-job-exiles-the-bottom-creature-card-past-a-lower-noncreature.json).
  ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary player count deck end filter_) ->
    let named = playerRefPlayers resolution gs player
        viewOf = effectViewOf resolution gs
        context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
        depth pid = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf (context {Filter.recipient = Just pid}) gs (Resolution.resolving resolution) (Resolution.source resolution) (Quantity.forCandidate pid count))
        matching = case filter_ of
          Filter.Type.And [] -> id
          _ -> filter (\oid -> Filter.matches context (Projection.viewsOf gs oid) filter_)
        fromEnd pid = case end of
          LibraryPosition.Top -> List.genericTake (depth pid)
          LibraryPosition.Bottom -> List.reverse . List.genericTake (depth pid) . List.reverse
     in Foldable.concatMap
          (\pid -> fromEnd pid (matching (deckCards deck pid gs)))
          (filter (\x -> Foldable.elem x named) (Game.apnapOrder gs))
  -- TopOfLibrary's walk with its Quantity counting matches rather than cards.
  -- The card whose match brings the tally up to the count is in the prefix.
  --
  -- Each match adds its weight, read against that card's projection. An
  -- unevaluable or negative weight adds nothing (CR 107.2, 107.1b;
  -- data/scenarios/improvisation-capstone-exiles-until-total-mana-value-4.json).
  --
  -- A library whose matches fall short of the count is given up whole
  -- (CR 609.3), and the rest of the instruction is then performed on all of it
  -- (CR 101.3). A count of zero names nothing, an unevaluable or negative one
  -- being clamped to it.
  --
  -- Per named library and in APNAP order. The Filter is matched against each
  -- card's own projection as the walk reaches it (CR 608.2c). Cards only, as
  -- above.
  --
  -- A cap ends the walk after that many cards whether or not the count is
  -- reached; it is clamped like the count
  -- (data/scenarios/thought-dissector-stops-after-x-cards.json).
  ObjectRef.TopOfLibraryUntil (TopOfLibraryUntil.MkTopOfLibraryUntil player filter_ weight count cap deck end) ->
    let named = playerRefPlayers resolution gs player
        viewOf = effectViewOf resolution gs
        context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
        clamped q = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) q)
        wanted = clamped count
        viewOfCard = Projection.viewsOf gs
        matches oid = Filter.matches context (viewOfCard oid) filter_
        weighs oid = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) oid weight)
        walkDown remaining oids =
          if remaining <= (0 :: Natural.Natural)
            then []
            else case oids of
              [] -> []
              oid : rest -> oid : walkDown (if matches oid then remaining - min remaining (weighs oid) else remaining) rest
        fromEnd = case end of
          LibraryPosition.Top -> id
          LibraryPosition.Bottom -> List.reverse
        walk pid = walkDown wanted (maybe id (List.genericTake . clamped) cap (fromEnd (deckCards deck pid gs)))
     in Foldable.concatMap walk (filter (\x -> Foldable.elem x named) (Game.apnapOrder gs))
  -- CR 404.1's ordered pile, whose top is the newest arrival, the LAST member:
  -- Game.insertIntoZone appends a graveyard arrival where it prepends a library
  -- one, and Game.topDown reads it from that end. TopOfLibrary's depth and
  -- clamp, per named graveyard in APNAP order. No prompt, CR 404.2 fixing the
  -- order. The depth counts only the cards matching the Filter
  -- (data/scenarios/corpse-dance-returns-the-top-creature-card-past-a-newer-noncreature.json).
  -- The Bottom end counts from the oldest arrival
  -- (data/scenarios/phyrexian-furnace-exiles-the-bottom-card-not-the-top.json).
  ObjectRef.TopOfGraveyard (TopOfGraveyard.MkTopOfGraveyard player count filter_ end) ->
    let named = playerRefPlayers resolution gs player
        viewOf = effectViewOf resolution gs
        context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
        depth pid = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf (context {Filter.recipient = Just pid}) gs (Resolution.resolving resolution) (Resolution.source resolution) (Quantity.forCandidate pid count))
        matches oid = Filter.matches context (Projection.viewsOf gs oid) filter_
        fromEnd pid = case end of
          LibraryPosition.Top -> List.genericTake (depth pid)
          LibraryPosition.Bottom -> List.reverse . List.genericTake (depth pid) . List.reverse
     in Foldable.concatMap
          (\pid -> fromEnd pid (filter matches (Game.topDown Zone.Graveyard pid gs)))
          (filter (\x -> Foldable.elem x named) (Game.apnapOrder gs))
  -- A QUESTION, which Resolve.Common.askingObjects asks.
  ObjectRef.ChosenCardInGraveyard {} -> []
  ObjectRef.ChosenCardInHand {} -> []
  ObjectRef.ChosenCardFromAmong {} -> []
  -- Asks nobody anything, so answered here. The members are InSlot's own read
  -- of the slot, so the sentence naming the matches and a later one naming the
  -- rest cannot see different groups. The group's mint order survives
  -- (CR 608.2f).
  ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong slot filter_ first) ->
    (if first then take 1 else id) . matchingFromAmong resolution gs filter_ $
      objectRefObjects resolution gs (ObjectRef.InSlot slot)
  -- LEFT STANDING it names nothing: baked as its grant applies
  -- (Resolve.Common.bakeAtGrant).
  ObjectRef.AtGrant _ -> []
  -- CR 607.2a: only the cards still in the exile zone, never last known
  -- information
  -- (data/scenarios/massimo-the-magician-s-creature-copies-nothing-once-the-exiled-card-is-gone.json).
  ObjectRef.Specific oids -> filter (\oid -> Maybe.isJust (Game.lookupObject oid gs)) (Set.toList oids)
  -- Randomness, answered for real by Resolve.Common.askingObjects.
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
-- ObjectId. `context` is THIS EFFECT's (CR 109.5), slots included: a bare
-- contextFor would answer `IsBound` False on every candidate.
graveyardCardsOf :: Filter.Context -> GameState.GameState -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
graveyardCardsOf context gs pid filter_ =
  let viewOf = Projection.viewsOf gs
   in List.sort
        ( filter
            (\oid -> Filter.matches context (viewOf oid) filter_)
            (Game.cardsIn Zone.Graveyard pid gs)
        )

-- The cards in one player's hand matching the filter, in this effect's context
-- (CR 109.5). An OfEachOtherCandidate operand compares within this one hand
-- (CR 608.2d).
--
-- Not sorted: the candidates keep the zone's own order, which no rule reads
-- (CR 402.3).
handCardsOf :: Filter.Context -> GameState.GameState -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
handCardsOf context gs pid filter_ =
  let viewOf = Projection.viewsOf gs
   in Filter.amongCandidates context viewOf filter_ (Game.cardsIn Zone.Hand pid gs)

-- The cards in ONE player's library matching the filter, SORTED: CR 401.2 keeps
-- the library's order from everyone, so the candidates must not carry it.
libraryCardsOf :: Filter.Context -> GameState.GameState -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
libraryCardsOf context gs pid filter_ =
  let viewOf = Projection.viewsOf gs
   in List.sort
        ( filter
            (\oid -> Filter.matches context (viewOf oid) filter_)
            (Game.cardsIn Zone.Library pid gs)
        )

hiddenCardsOf :: HiddenZone.HiddenZone -> Filter.Context -> GameState.GameState -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId]
hiddenCardsOf zone = case zone of
  HiddenZone.Hand -> handCardsOf
  HiddenZone.Library -> libraryCardsOf

-- The objects bound into `slot` as a group, read off the resolving stack
-- object's live bindings rather than out of `chosen`, which holds CR 601.2c's
-- targets only, so a later effect of the same resolution can name what an
-- earlier one minted.
--
-- A Just here wins over the slot's target, which would skip a CR 608.2b
-- re-validation. A payment of several objects carries both fields, naming the
-- same objects, and is never a declared target; otherwise a Parun.CardSpec lint
-- ("no delayed ability declares a target slot under a name its card defines")
-- rules the case out.
--
-- Less a phased-out member (CR 702.26b;
-- thatcher-revolt-phased-out-token-outlives-the-sacrifice).
slotGroup :: SlotName.SlotName -> ObjectId.ObjectId -> GameState.GameState -> Maybe (Seq.Seq ObjectId.ObjectId)
slotGroup slot resolving gs = Seq.filter (\x -> Map.notMember x (GameState.phasedOut gs)) <$> Binding.objectsOf slot (resolvingBindings resolving gs)

-- What an attach to a slot may move to: every object of a group binding, a
-- definition and so never a target (CR 115.10a), or else the one legal
-- recipient.
attachDestinations :: SlotName.SlotName -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> [Recipient.Recipient]
attachDestinations slot resolving legal gs = case fmap Foldable.toList (slotGroup slot resolving gs) of
  Just group@(_ : _) -> fmap Recipient.ToObject group
  _ -> Maybe.maybeToList (legalOne slot legal)

-- The bindings of the object whose own resolution this is, live while it is on
-- the stack and CR 608.2h's last known information once it is not: a spell can
-- move itself (CR 201.5), and CR 400.7 then deletes the id the next clause
-- would read its slots off.
--
-- Parun.Engine.Resolve.Common's overHolderBindings writes both maps, so the two
-- cannot drift. The read prefers the live board, since CR 702.50a's epic files
-- its archive entry while the spell is still on the stack and that entry must
-- not answer for it.
resolvingBindings :: ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding
resolvingBindings resolving gs = case Game.lookupObject resolving gs of
  Just obj -> Object.bindings obj
  Nothing -> maybe Map.empty Object.bindings (Map.lookup resolving (Snapshots.stackArchive (GameState.snapshots gs)))

-- The context every effect of a resolution evaluates its quantities and its
-- ref-borne filters in.
--
-- Of the target half, only the recipients CR 608.2b left legal. A slot naming
-- several legal objects names all of them (Binding.objectsBySlot;
-- data/scenarios/target/cr-601-2c-command-the-dreadhorde-deals-the-total-mana-value-of-both-targets.json).
--
-- The groups and the amounts come in beside `legal` rather than through it: a
-- group is a definition and never a target (CR 115.10a), so they are read live
-- off the resolving object (slotBindings), and a slot an earlier clause defined
-- is visible to a later one (CR 608.2c).
--
-- This is the only filler of CR 607.2d's chosen values on the resolution side.
-- Parun.FilterPositionLintSpec holds a card to the positions this fills.
effectContext :: GameState.GameState -> Resolution.Resolution -> Map.Map SlotName.SlotName Binding.Type.Binding -> Filter.Context
effectContext gs resolution bindings =
  -- CR 115.1's "could target".
  framedByRetargets gs bindings . framedByMana bindings . framedByNames bindings $
    Projection.framedBySlots
      gs
      (Binding.recipientsBySlot (Resolution.legal resolution) bindings)
      -- CR 607.2d: the source's choices (CR 113.7), read live, since a later
      -- clause is read against a name an earlier one chose (CR 608.2c).
      -- choicesOf holds CR 608.2h's last-known reader. CR 607.5: only the
      -- choices of the abilities the resolving one came with
      -- (Game.readingAcquisition).
      (Projection.framedWith (SourceContext.choicesOf (Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) gs (Resolution.source resolution)) (Resolution.source resolution) gs) (Resolution.source resolution) gs (Filter.contextIn gs (Just (Resolution.controller resolution)) (Just (Resolution.source resolution))))
        { -- CR 608.2c: the numbers earlier clauses of THIS resolution stamped on
          -- slots, for the Filter.Measures operand AmountInSlot. Live off the
          -- resolving object.
          Filter.boundAmounts = Map.mapMaybe Binding.Type.amount bindings,
          Filter.slotStickers = Map.mapMaybe Binding.Type.sticker bindings,
          Filter.slotVotes = Map.mapMaybe Binding.Type.votes bindings,
          -- CR 607.5: the resolving ability's own name, so what it means by
          -- "exiled with" its source is its own pair's. A REGRESSION FENCE: no
          -- ability in data/cards/ an object can acquire reads a quantity or a
          -- filter of its pile as it resolves.
          Filter.reader = resolvingAbilityName (Resolution.resolving resolution) gs,
          -- CR 107.2 / 208.3: an amount over a noncreature's missing power or
          -- toughness reads 0 for that operand.
          Filter.zeroMissingPowerToughness = True,
          Filter.recallsDeparted = True,
          -- CR 601.2h / 602.2b: what paid for the resolving object itself: an
          -- activation's record is on the ability and not its source.
          Filter.spentColors = spentColorsOf (Resolution.resolving resolution) gs,
          -- CR 106.7, read as the instruction is followed (CR 608.2c;
          -- mana-web-*).
          Filter.couldProduce = Production.couldProduce gs
        }

-- CR 106.1a / 106.12a: a slot holding mana has that mana's colours, for Shares
-- Color Bound.
--
-- Unprinted: a slot's mana compared outside a clause's own "if";
-- Parun.FilterPositionLintSpec's "CR 106.12a no card compares colors with a
-- slot's mana outside a clause's condition" keeps it out of card data.
framedByMana :: Map.Map SlotName.SlotName Binding.Type.Binding -> Filter.Context -> Filter.Context
framedByMana bindings context =
  context {Filter.slotColors = Map.unionWith Set.union (Filter.slotColors context) (Map.mapMaybe (fmap ManaSymbolText.colorsOf . Binding.Type.mana) bindings)}

-- CR 201.4: a slot holding chosen names has them, for Shares Name Bound.
framedByNames :: Map.Map SlotName.SlotName Binding.Type.Binding -> Filter.Context -> Filter.Context
framedByNames bindings context =
  context {Filter.slotNames = Map.unionWith Set.union (Filter.slotNames context) (Map.mapMaybe Binding.Type.names bindings)}

-- CR 106.1a: the colours of the mana spent to cast or activate the resolving
-- spell or ability, none for an object nothing paid for.
spentColorsOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set Color.Color
spentColorsOf resolving = maybe Set.empty (ManaSymbolText.colorsOf . Object.manaSpent) . Game.lookupObject resolving

-- effectContext with `slot` naming `oid` alone, for an effect applied once per
-- object. Re-framed through Projection.framedBySlots rather than by overriding
-- slotObjects, so every slot-derived field reads that one object too.
--
-- framedByNames here is a regression fence: no card applies an effect once per
-- object and compares a name it chose.
effectContextNaming :: SlotName.SlotName -> ObjectId.ObjectId -> GameState.GameState -> Resolution.Resolution -> Map.Map SlotName.SlotName Binding.Type.Binding -> Filter.Context
effectContextNaming slot oid gs resolution bindings =
  framedByNames bindings $
    Projection.framedBySlots
      gs
      (Map.insert slot (Set.singleton (Recipient.ToObject oid)) (Binding.recipientsBySlot (Resolution.legal resolution) bindings))
      (effectContext gs resolution bindings)

-- Every object a resolution's TARGET slots name, CR 608.2b's legal ones only.
effectTargetObjects :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set ObjectId.ObjectId
effectTargetObjects = foldMap (Set.fromList . Maybe.mapMaybe Recipient.objectOf . Set.toList)

-- The bindings a resolution has made so far, read LIVE off the resolving
-- object: a slot an earlier clause defined is part of the state a later one is
-- read against (CR 608.2c).
slotBindings :: ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding
slotBindings = resolvingBindings

-- CR 608.2h's reader for one resolution: Projection.viewWithLastKnown, widened
-- to every object a slot of this resolution names.
--
-- A target is one: `legal` already omits a target CR 608.2b found illegal, so a
-- slot's object that is gone now was moved by an earlier instruction of this
-- same resolution
-- (data/scenarios/resolve/cr-608-2h-swords-to-plowshares-gains-the-exiled-creature-s-power.json).
--
-- So are Binding.sacrificedPermanent (CR 601.2h), Binding.departedPermanent
-- (CR 603.10a), and a member of a group the resolution has bound so far.
--
-- Any other id keeps viewWithLastKnown's blank for a gone object.
effectViewOf :: Resolution.Resolution -> GameState.GameState -> ObjectId.ObjectId -> Maybe Filter.View
effectViewOf resolution gs =
  let named = effectTargetObjects (Binding.recipientsBySlot (Resolution.legal resolution) (slotBindings (Resolution.resolving resolution) gs))
   in \oid ->
        if Set.member oid named
          then Projection.viewWithLastKnownAnywhere gs oid
          else Projection.viewWithLastKnown (Resolution.source resolution) gs oid

-- The members of a group that a ref's own Filter matches, in this effect's
-- context (CR 109.5). Shared by "a card from among them" and "all cards from
-- among them", so the two cannot come apart. The caller's order survives, which
-- for a group is mint order (CR 608.2f).
--
-- Through effectViewOf, so a member that no longer exists answers from
-- CR 608.2h's last known information and one with none filed matches nothing
-- (data/scenarios/damage-replacement/cr-608-2h-a-creature-source-that-has-left-is-still-a-creature-source-so-its-cont.json).
--
-- Through Filter.amongCandidates, so an Operand.OfEachOtherCandidate compares
-- each member against the other members the rest of the Filter admits
-- (CR 608.2c; data/scenarios/stronghold-gambit/).
matchingFromAmong :: Resolution.Resolution -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
matchingFromAmong = matchingFromAmongWith (const id)

-- matchingFromAmong with each member's view amended before the Filter reads it.
matchingFromAmongWith :: (ObjectId.ObjectId -> Filter.View -> Filter.View) -> Resolution.Resolution -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
matchingFromAmongWith amend resolution gs filter_ members =
  let context = effectContext gs resolution (slotBindings (Resolution.resolving resolution) gs)
      viewOf = effectViewOf resolution gs
   in fmap fst (Filter.amongCandidates context snd filter_ (Maybe.mapMaybe (\oid -> fmap ((,) oid . amend oid) (viewOf oid)) members))

-- Every slot one target slot reads. Its own name is not among them, CR 601.2c
-- binding it only once it has been answered.
--
-- Asked of each place a card declares a target slot: Mode.targetSlots, whose
-- reads must pair with the mode's declarations; and Face.enchant (CR 303.4a)
-- and its granted twin Modification.GainEnchant, whose slot is in no mode's
-- declared set and is read after any granting announcement is gone. Those two
-- may read no slot: Parun.CardSpec's "an enchant slot reads no slot, printed or
-- granted".
targetSlotSlots :: TargetSlot.TargetSlot -> Map.Map SlotName.SlotName SlotArity.SlotArity
targetSlotSlots slot =
  -- A "for each opponent" slot's "that player" is bound by the slot itself
  -- (Target.announcedSlots), so it is no read of anything else; nor is the seat
  -- announcing it (SlotChooser.slot, Target.stampChoosers).
  maybe id (Map.delete . PlayerSlot.slot) (TargetSlot.perPlayer slot)
    . maybe id Map.delete (SlotChooser.slot =<< TargetSlot.chooser slot)
    $ joinSlots
      [ poolSlot (TargetSlot.pool slot),
        maybeFilterSlots (TargetSlot.filter slot),
        maybeFilterSlots (TargetSlot.asCast slot),
        -- CR 202.3's computed bound. Reporting it catches a card whose bound
        -- names an amount its condition does not supply
        -- (Parun.Engine.Event.Binding.eventBindingSlots;
        -- Parun.AbilitySlotLintSpec's "the lint itself catches a computed
        -- bound").
        maybe Map.empty quantitySlots (TargetSlot.amount slot),
        -- CR 601.2c's computed COUNT.
        maybe Map.empty quantitySlots (SlotCount.quantity (TargetSlot.count slot)),
        -- CR 601.2d's divided total.
        maybe Map.empty quantitySlots (TargetSlot.divided slot),
        -- CR 601.2c's total cap.
        joinSlots (fmap quantitySlots (totalCapQuantities (TargetSlot.total slot))),
        -- The seat a CR 115.1 chooser names through a binding, which its
        -- condition must supply.
        maybe Map.empty (playerRefSlots . SlotChooser.player) (TargetSlot.chooser slot)
      ]

-- Every slot a whole MODE reads.
modeSlots :: Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Map.Map SlotName.SlotName SlotArity.SlotArity
modeSlots mode =
  joinSlots
    [ joinSlots (fmap clauseSlots (Foldable.toList (Mode.clauses mode))),
      joinSlots (fmap targetSlotSlots (Map.elems (Mode.targetSlots mode)))
    ]

-- Every slot one CLAUSE reads. A payer, multiplier, gate or asker slot no
-- effect also reads would otherwise dangle, and CR 702.33g's "that part of the
-- ability" (Parun.Engine.Cast.clauseTargetSlotNames) is the clause whole.
clauseSlots :: Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Map.Map SlotName.SlotName SlotArity.SlotArity
clauseSlots clause =
  joinSlots
    [ joinSlots (fmap slotsOf (Foldable.toList (Clause.effects clause))),
      maybe Map.empty payGateSlots (Clause.payGate clause),
      -- The ASKER of CR 603.5's "may".
      case Clause.optionality clause of
        Optionality.Mandatory -> Map.empty
        Optionality.Optional ref _ -> playerRefSlots ref,
      -- CR 608.2d's branch CHOOSER.
      maybe Map.empty (playerRefSlots . OrElse.chooser) (Clause.orElse clause),
      -- The slot a per-member either-or walks (CR 608.2f).
      maybe Map.empty (\loop -> Map.singleton (OrElseLoop.members loop) SlotArity.Many) (OrElse.forEach =<< Clause.orElse clause),
      -- CR 701.46a's "if" may read what an earlier clause of the same
      -- resolution bound (CR 608.2c). A gate is the ONLY place a card may read
      -- a slot and perform nothing, so a read reported nowhere else dangles
      -- here.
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

-- Every slot a CR 118.12 gate reads, wherever it rides: its payer, multiplier
-- and chosen X; the slot a described cost reads its mana part off, at arity One
-- since a slot naming several names no one mana cost; and every slot a
-- component of the cost names, at arity One for the same reason. Not CR 107.3's
-- X, which the gate substitutes before any component reads it
-- (Parun.Engine.Resolve.Common.gateCostOf).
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
          joinSlots (fmap playerRefSlots (foldMap costPlayers (CostChoice.unwrap (PayGate.cost gate)))),
          joinSlots (fmap filterSlotsOf (foldMap costFilters (CostChoice.unwrap (PayGate.cost gate))))
        ]

-- The slot a target pool draws its candidates from (CR 400.1's per-player
-- graveyard), read singly.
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
  Pool.CardsInHand -> Map.empty
  -- The partner names no slot.
  Pool.CardsInGraveyardAnd _ scope -> case scope of
    ZoneScope.Scoped _ -> Map.empty
    ZoneScope.InSlot slot -> oneSlot slot
    ZoneScope.ControllerOfBound slot blocker -> joinSlots (fmap oneSlot (slot : Foldable.toList blocker))
    ZoneScope.BoundPlayer _ -> Map.empty

-- Every slot a TRIGGERED ability reads.
triggeredAbilitySlots :: TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Map.Map SlotName.SlotName SlotArity.SlotArity
triggeredAbilitySlots ability =
  joinSlots
    ( maybe Map.empty conditionSlots (TriggeredAbility.intervening ability)
        : modeSlots (Mode.MkMode {Mode.clauses = Modal.shared (TriggeredAbility.modal ability), Mode.targetSlots = Map.empty})
        : fmap (quantitySlots . BindAmount.quantity) (TriggeredAbility.fixed ability)
          <> fmap modeSlots (Foldable.toList (Modal.modes (TriggeredAbility.modal ability)))
    )

conjureQuantities :: Conjure.Conjure card -> [Quantity.Type.Quantity]
conjureQuantities =
  let ofPart part =
        ConjurePart.quantity part : case ConjurePart.cards part of
          ConjureCards.Written {} -> []
          ConjureCards.Duplicate {} -> []
          ConjureCards.Reference from -> Maybe.maybeToList (FromReference.amount from)
      entering conjure = case Conjure.destination conjure of
        ConjureDestination.Battlefield entry -> Map.elems (ConjureEntry.counters entry)
        _ -> []
   in \conjure -> Foldable.concatMap ofPart (Conjure.parts conjure) <> entering conjure

-- The slot naming what a conjured card enters attached to (CR 303.4i).
conjureHost :: Conjure.Conjure card -> Maybe SlotName.SlotName
conjureHost conjure = case Conjure.destination conjure of
  ConjureDestination.Hand -> Nothing
  ConjureDestination.Library _ -> Nothing
  ConjureDestination.Graveyard -> Nothing
  ConjureDestination.Exile _ -> Nothing
  ConjureDestination.Command -> Nothing
  ConjureDestination.Battlefield entry -> ConjureEntry.attachedTo entry

originalQuantities :: CopyOriginal.CopyOriginal card -> [Quantity.Type.Quantity]
originalQuantities original = case original of
  CopyOriginal.OfObject {} -> []
  CopyOriginal.Named {} -> []
  CopyOriginal.ChosenName -> []
  CopyOriginal.Defined {} -> []
  CopyOriginal.AtRandom _ from -> Maybe.maybeToList (FromReference.amount from)
  CopyOriginal.Choosing from -> Maybe.maybeToList (FromReference.amount from)

copyExceptionQuantities :: [CopyException.CopyException Quantity.Type.Quantity ability] -> [Quantity.Type.Quantity]
copyExceptionQuantities = foldMap (Functor.getConst . Children.copyExceptionChildren (Functor.Const . pure) Children.copyLeaves)

namedCopyQuantities :: OfferNamedCopy.OfferNamedCopy -> [Quantity.Type.Quantity]
namedCopyQuantities x = case OfferNamedCopy.names x of
  NamedCopySource.Unchosen {} -> []
  NamedCopySource.Choosing from -> Maybe.maybeToList (FromReference.amount from)
  NamedCopySource.AtRandom from -> Maybe.maybeToList (FromReference.amount from)
  NamedCopySource.SameManaCostAs ref from -> objectRefQuantities ref <> Maybe.maybeToList (FromReference.amount from)

-- | CR 115.1's kind of the spell or ability `resolving` is. Every caller holds
-- an object it has just looked up on the stack, so the Spell an object of no
-- kind gets is never answered.
resolvingKind :: ObjectId.ObjectId -> GameState.GameState -> StackObjectKind.StackObjectKind
resolvingKind resolving gs = Maybe.fromMaybe StackObjectKind.Spell (Game.stackObjectKind resolving gs)

-- | CR 607.2a's name for the ability resolving as `resolving`, which is how a
-- linked reference names one of two exiling abilities of an object, and how one
-- another object lent names its pair (Binding.isLinkedExile, CR 607.5). Nothing
-- for every other kind of object.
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
-- `resolving` could have, in every mode, with CR 612.1's text changes applied.
-- A spell's are its face's, its enchant slot's and any spliced text's.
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

-- A resolving spell's projected modes: only its chosen ones (CR 608.2c /
-- 700.2), with every text change affecting it applied (CR 612).
--
-- The mode's target slots are targetSlotsOf's instead: CR 608.2b re-reads them
-- off the spell's face, which unions in CR 303.4a's enchant slot and, for
-- CR 702.96b's overloaded spell, drops them all.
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
                Clause.condition = fmap (Projection.rewriteCondition changes) (Clause.condition c)
              }
          rewriteMode m = m {Mode.clauses = fmap rewriteClause (Mode.clauses m)}
       in -- CR 702.47b: the spliced text after the spell's own, and CR 702.47c
          -- makes it the spell's text, so CR 612's changes reach it too.
          fmap (fmap rewriteMode) (Card.chosenModes chosen face <> Game.splicedModes obj gs)

matchingSlots :: RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef -> Map.Map SlotName.SlotName SlotArity.SlotArity
matchingSlots restricted = case restricted of
  RestrictedCreatures.Named _ -> Map.empty
  RestrictedCreatures.Matching f -> filterSlotsOf f

-- CR 608.2b: a target can stop being legal because an effect changed the
-- spell's text, so the re-check measures the spell's own slots with CR 612.1's
-- changes applied. Off the face rather than off modesOf, which has no room for
-- CR 303.4a's enchant slot. Both readers, the fizzle test and
-- resolveSpellWith's per-effect skip, must go through this.
targetSlotsOf :: Object.Object -> ObjectId.ObjectId -> GameState.GameState -> Face.Face Card.Type.Card -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
targetSlotsOf obj oid gs face =
  if Keyword.castOverloaded (Object.castUsing obj)
    then
      -- CR 702.96b: an overloaded spell has no targets for CR 608.2b to
      -- re-read. A regression fence: the announcement leaves the slot unbound,
      -- so every reader here already answers the same with the printed map.
      Map.empty
    else
      -- CR 608.2b: a "for each opponent" slot is re-judged per copy it bound.
      Target.boundCopies (Map.keysSet (Object.bindings obj)) $
        fmap
          (Projection.rewriteTargetSlot (Projection.textChangesAffecting oid gs))
          -- CR 303.4a's slot comes off the projection and not off `face`, the
          -- only reading that sees a granted enchant ability (CR 702.103b). The
          -- spliced text's slots ride beside the face's (CR 702.47c, 702.47d).
          (Map.union (Card.modesTargetSlotsGiven (Projection.enchantOf oid gs) (Object.mutating obj) (Binding.modesOf (Object.bindings obj)) face) (Game.splicedTargetSlots obj gs))

-- The targets a spell or ability on the stack currently has, per slot,
-- restricted to the slots it declares a target in: Binding.targetsOf reports
-- the reserved ones too (CR 115.10b).
--
-- Read off the live bindings rather than off what an announcement chose, so it
-- answers for a copy whose targets CR 707.10c has just changed.
targetsOnStack :: ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
targetsOnStack oid gs =
  Maybe.fromMaybe Map.empty $ do
    obj <- Game.lookupObject oid gs
    pure (Map.restrictKeys (Binding.targetsOf (Object.bindings obj)) (Map.keysSet (stackTargetSlots obj oid gs)))

-- CR 601.2c: the target slots an object on the stack declares.
--
-- CR 612.1's rewrite (Projection.rewriteTargetSlot) is applied on the
-- card-backed half alone: Parun.Engine.Activate's announcement and
-- Parun.Engine.Stack's resolution read an ability's modal unrewritten, so a
-- rewrite here would describe a slot neither of them announced. All three move
-- together.
stackTargetSlots :: Object.Object -> ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
stackTargetSlots obj oid gs =
  let chosen = Binding.modesOf (Object.bindings obj)
      fromFace = maybe Map.empty (targetSlotsOf obj oid gs) (Projection.spellFaceOf oid gs)
      -- CR 603.2's player slots baked in, off the object's OWN bindings, which
      -- CR 707.10 copied onto a copy verbatim. Not optional: Filter.HeldByBound
      -- answers False with no slotPlayers entry, so an unbaked slot admits
      -- nobody, and CR 707.10c's prompt would be elided as "settled" while the
      -- copy silently kept the original's target.
      baked = Target.bakeModal (Binding.playerSlots (Object.bindings obj))
      -- The per-player copies the announcement bound (CR 608.2b). A REGRESSION
      -- FENCE: no test copies or re-targets a per-player ability.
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

-- CR 707.10d and 707.10e's shared test: for each candidate, the target maps the
-- copy would carry if every instance of the word "target" named that candidate.
-- A candidate that cannot fill them all is dropped.
--
-- A slot the original filled with two targets keeps nobody: every one of the
-- copy's targets must be the same object, and one object cannot fill two
-- instances of "target" in one slot.
--
-- Legality is measured against `judged` from `perspective`'s seat, both of
-- which the caller picks: copyStatedTargets passes a hypothetical copy minted
-- on a scratch board, the others the original. The slots being written are
-- dropped from the environment, so a sibling read is not answered off the
-- target it is about to replace.
--
-- A candidate is matched against the offered recipients by referent, since the
-- pool that offers a permanent tags it (Recipient.ToCreature) where the ref
-- that named it did not.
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
-- has left the stack is put back into the object map, in no zone's list, so
-- every live reader of its face, slots, targets and controller answers its last
-- known information while nothing else on the board can see it
-- (data/scenarios/copy's cr-608-2h-ivy-* and cr-608-2h-zada-*).
lastKnownOriginal :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
lastKnownOriginal original gs = case (Game.lookupObject original gs, Map.lookup original (Snapshots.stackArchive (GameState.snapshots gs))) of
  (Nothing, Just obj) -> gs {GameState.objects = Map.insert original obj (GameState.objects gs)}
  _ -> gs

-- CR 603.4 with CR 115.1 / 707.10e: `context` framed so
-- Filter.CouldBeTargetedBy asks copyRetargets' question of the object a slot of
-- these bindings holds, so an intervening "if" and the choice it guards cannot
-- disagree: both must frame through here. Judged from the original's controller
-- (CR 109.5).
framedByRetargets :: GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding -> Filter.Context -> Filter.Context
framedByRetargets live bindings context =
  let objects = Binding.objectsOfSlots (Binding.recipientsBySlot (Binding.targetsOf bindings) bindings)
      couldTarget candidate original =
        let gs = lastKnownOriginal original live
         in case Game.lookupObject original gs of
              Nothing -> False
              Just obj -> not (Foldable.null (copyRetargets (Maybe.fromMaybe (Projection.defaultControllerOf obj) (Projection.controllerOf original gs)) original gs [candidate]))
   in context {Filter.slotCouldTarget = \slot candidate -> Foldable.any (couldTarget candidate) (Map.findWithDefault Set.empty slot objects)}

-- CR 701.8a / 608.2c: what this effect does toward what its spell destroys, for
-- Filter.WouldDestroy. Nothing for every other instruction, a destruction
-- nested inside another one included: Equinox's rulings (2004-10-04) count
-- neither an indirect destruction nor one only a choice or a game rule brings
-- about. Exhaustive, not over Parun.Engine.Children: a classification.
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
  Effect.ResolveSpell {} -> Nothing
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
  Effect.ChooseCounterKind {} -> Nothing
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
  Effect.Specialize _ -> Nothing
  Effect.Combine _ -> Nothing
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
  Effect.WinnerWinsMatch {} -> Nothing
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
  Effect.TriggerAbilityOf {} -> Nothing
  Effect.ChooseSides {} -> Nothing
  Effect.GrantCopyCast {} -> Nothing
  Effect.GrantLookAtExiled {} -> Nothing
  Effect.GrantPlayFromExile {} -> Nothing
  Effect.Guess {} -> Nothing
  Effect.Heal {} -> Nothing
  Effect.IncreaseSpeed {} -> Nothing
  Effect.SetCoolness {} -> Nothing
  Effect.ItBecomes {} -> Nothing
  Effect.JoinAttack {} -> Nothing
  Effect.LaterPayment {} -> Nothing
  Effect.Learn {} -> Nothing
  Effect.LookAt {} -> Nothing
  Effect.LoseEmblem {} -> Nothing
  Effect.LoseGame {} -> Nothing
  Effect.LoseLife {} -> Nothing
  Effect.MakeForetold {} -> Nothing
  Effect.MakePlotted {} -> Nothing
  Effect.ChangeCommander {} -> Nothing
  Effect.MakeWarped {} -> Nothing
  Effect.ManifestDread {} -> Nothing
  Effect.Meld {} -> Nothing
  Effect.Mentor {} -> Nothing
  Effect.Mill {} -> Nothing
  Effect.ModifyTarget modify -> Just (Foreseen.Modifies modify)
  Effect.MoveCounters {} -> Nothing
  Effect.ActivateWithoutPaying {} -> Nothing
  Effect.MoveMana {} -> Nothing
  Effect.MoveToZone {} -> Nothing
  Effect.NextDamageInstance {} -> Nothing
  Effect.Note {} -> Nothing
  Effect.MarkTracker {} -> Nothing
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
  Effect.HoldTurnEffect {} -> Nothing
  Effect.Transform {} -> Nothing
  Effect.TurnFaceDown {} -> Nothing
  Effect.TurnFaceUp {} -> Nothing
  Effect.Unattach {} -> Nothing
  Effect.Host {} -> Nothing
  Effect.Undesignate {} -> Nothing
  Effect.Untap {} -> Nothing
  Effect.Venture {} -> Nothing
  Effect.Vote {} -> Nothing
  Effect.WinGame {} -> Nothing
  Effect.ResetCommanderTax {} -> Nothing
  Effect.AddCompanions {} -> Nothing
  Effect.GiveFromOutsideTheGame {} -> Nothing
  Effect.BecomeStartingPlayer {} -> Nothing
  Effect.RemoveCommanderDamage {} -> Nothing
  Effect.RemoveFromGame {} -> Nothing
  Effect.ResetModes -> Nothing

-- CR 701.8a / 608.2d: does this reference name its objects with no choice made
-- and nothing random (Equinox's rulings, 2008-10-01, 2004-10-04)? Exhaustive,
-- not over Parun.Engine.Children: a classification.
namesWithoutChoice :: ObjectRef.ObjectRef -> Bool
namesWithoutChoice ref = case ref of
  ObjectRef.InSlot _ -> True
  ObjectRef.EachMatching _ -> True
  ObjectRef.EachCardInGraveyard _ -> True
  ObjectRef.EachCardInYourHand -> True
  ObjectRef.EachCardInHiddenZone _ -> True
  ObjectRef.EachCard _ -> True
  ObjectRef.EachCommander _ -> True
  ObjectRef.EachAnywhere _ -> True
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
  ObjectRef.DamageSources _ -> True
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
