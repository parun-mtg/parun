{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Card's lints over where a filter atom may appear: the context-
-- relative atoms from CanHostSubject to Specific PlayerRef, each admitted only
-- at the positions whose context fills what it reads, and the lints that catch
-- one elsewhere. Split out of Parun.CardSpec, which keeps the machinery and the
-- filter traversals these walk.
module Parun.FilterPositionLintSpec where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Monoid as Monoid
import Data.Sequence (ViewL ((:<)), (<|))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.CardSpec as CardSpec
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.CardType as CardType.Codec
import qualified Parun.Codec.Filter as Filter.Codec
import qualified Parun.Codec.GrantedAbility as GrantedAbility.Codec
import qualified Parun.Codec.Keyword as Keyword.Codec
import qualified Parun.Codec.KeywordDesignator as KeywordDesignator.Codec
import qualified Parun.Codec.KeywordTally as KeywordTally.Codec
import qualified Parun.Codec.ManaSymbol as ManaSymbol.Codec
import qualified Parun.Codec.Modification as Modification.Codec
import qualified Parun.Codec.Operand as Operand.Codec
import qualified Parun.Codec.PlayerActsTrigger as PlayerActsTrigger.Codec
import qualified Parun.Codec.PlayerRef as PlayerRef.Codec
import qualified Parun.Codec.ProductionTag as ProductionTag.Codec
import qualified Parun.Codec.Quantity as Quantity.Codec
import qualified Parun.Codec.RulePermission as RulePermission.Codec
import qualified Parun.Codec.RuleWaiver as RuleWaiver.Codec
import qualified Parun.Codec.Subtype as Subtype.Codec
import qualified Parun.Codec.Supertype as Supertype.Codec
import qualified Parun.Codec.TriggerCondition as TriggerCondition.Codec
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Event.Binding as Event.Binding
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Keyword as Keyword.Engine
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Resolve.Common as Common
import qualified Parun.Engine.Target as Target
import qualified Parun.Json.Array as Array
import qualified Parun.Json.Object as Object
import qualified Parun.Json.Pair as Pair
import qualified Parun.Json.String as String
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActOnPermanents as ActOnPermanents
import qualified Parun.Types.ActedCards as ActedCards
import qualified Parun.Types.ActedOn as ActedOn
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.Actor as Actor
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AloneUnless as AloneUnless
import qualified Parun.Types.AlternativeCost as AlternativeCost
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AnchorPool as AnchorPool
import qualified Parun.Types.AttachTarget as AttachTarget
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.AttackCostScope as AttackCostScope
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.Behold as Behold
import qualified Parun.Types.BindPlayers as BindPlayers
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.CantBeBlockedBy as CantBeBlockedBy
import qualified Parun.Types.CantBlockCreatures as CantBlockCreatures
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardAbilities as CardAbilities
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CardTypeOffer as CardTypeOffer
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOfCounters as ChoiceOfCounters
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChoiceReading as ChoiceReading
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChooseCardName as ChooseCardName
import qualified Parun.Types.ChooseGroup as ChooseGroup
import qualified Parun.Types.ChooseNumber as ChooseNumber
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.Chooser as Chooser
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ColorlessOption as ColorlessOption
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.ConjureEntry as ConjureEntry
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CountedAgainst as CountedAgainst
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterGrouping as CounterGrouping
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CounterPattern as CounterPattern
import qualified Parun.Types.CounterR as CounterR
import qualified Parun.Types.CounterRestriction as CounterRestriction
import qualified Parun.Types.CounterSubject as CounterSubject
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.Create as Create
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.CrownHeld as CrownHeld
import qualified Parun.Types.CrownMoment as CrownMoment
import qualified Parun.Types.Cycling as Cycling
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DamagedParty as DamagedParty
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DealtDamageTo as DealtDamageTo
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.EarlierChoices as EarlierChoices
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntersWith as EntersWith
import qualified Parun.Types.EntryAct as EntryAct
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryExtent as EntryExtent
import qualified Parun.Types.EntryFlip as EntryFlip
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Equip as Equip
import qualified Parun.Types.EquipTarget as EquipTarget
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FilterPerspective as FilterPerspective
import qualified Parun.Types.FlipCoin as FlipCoin
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.FreeCast as FreeCast
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.Grouping as Grouping
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCostPart as KeywordCostPart
import qualified Parun.Types.KeywordCount as KeywordCount
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordTally as KeywordTally
import qualified Parun.Types.KnownPrintings as KnownPrintings
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LetterPlace as LetterPlace
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.LimitUnless as LimitUnless
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Lookback as Lookback
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.MillTally as MillTally
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.NameChooser as NameChooser
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.OnePer as OnePer
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.OtherCandidates as OtherCandidates
import qualified Parun.Types.OutsideDestination as OutsideDestination
import qualified Parun.Types.PairedAction as PairedAction
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.PerCreature as PerCreature
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerMeasure as PlayerMeasure
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.ProducedType as ProducedType
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersFrom as PutCountersFrom
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.RulePermission as RulePermission
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.SacrificeCause as SacrificeCause
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.Scaling as Scaling
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SelfInclusion as SelfInclusion
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.SourceQuality as SourceQuality
import qualified Parun.Types.SpecialAction as SpecialAction
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.SpendManaAsThough as SpendManaAsThough
import qualified Parun.Types.SpendScope as SpendScope
import qualified Parun.Types.StateTrigger as StateTrigger
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeChoice as SubtypeChoice
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.Ties as Ties
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TopOfLibraryUntil as TopOfLibraryUntil
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TransformTrigger as TransformTrigger
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnUpRewrite as TurnUpRewrite
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger
import qualified Parun.Types.Untap as Untap
import qualified Parun.Types.UntilPaid as UntilPaid
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.WhileLimit as WhileLimit
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

-- The zone set of every search a face authors (CR 701.23a). A wildcard rather
-- than one arm per effect, as storedPlayerScope takes: Parun.Types.Effect is the
-- open half's alphabet, and a new opcode is not a new search. One among cards
-- outside the game alone, no zone (CR 400.11), is left out.
searchZoneSets :: CardSpec.Surveyed -> [Set.Set Zone.Zone]
searchZoneSets =
  let zonesOf effect = case effect of
        Effect.Search search | not (Search.outsideTheGame search && Set.null (Search.zones search)) -> Just (Search.zones search)
        _ -> Nothing
   in Maybe.mapMaybe zonesOf . CardSpec.surveyedResolutionEffects

-- CR 701.3a's Filter.CanHostSubject, counted wherever it appears inside ONE
-- Filter: under And/Or/Not, and inside the typecycling predicate a HasKeyword
-- atom's own keyword may carry (CR 702.29e).
--
-- Counted rather than merely detected, because the completeness cross-check below
-- compares this typed traversal against the codec's independent one,
-- and that comparison needs a number.
canHostSubjects :: Filter.Type.Filter Keyword.Keyword -> Int
canHostSubjects =
  Monoid.getSum
    . filterAtomsOf
      ( \atom -> case atom of
          Filter.Type.CanHostSubject -> Monoid.Sum 1
          _ -> Monoid.Sum 0
      )

-- Every ATOM inside ONE Filter, each handed to `leaf` and the answers combined:
-- under And/Or/Not and into every nest a card author can write a Filter into,
-- the keyword payloads included (CR 702.29e's typecycling, a Sacrifice
-- component of a Cost it names, CR 122.1b's keyword counter).
filterAtomsOf :: (Monoid m) => (Filter.Type.Filter Keyword.Keyword -> m) -> Filter.Type.Filter Keyword.Keyword -> m
filterAtomsOf leaf predicate =
  leaf predicate
    <> Const.getConst
      ( Children.filterChildren
          (Children.descending (Const.Const . filterAtomsOf leaf))
            { Children.keyword = Const.Const . foldMap (filterAtomsOf leaf . snd) . CardSpec.keywordFilters
            }
          predicate
      )

-- Does this position's evaluator frame its context by the SOURCE, through
-- Parun.Engine.SourceContext? Those are the positions that answer every
-- source-derived atom: CR 303.4b's host and CR 607.2d's choices alike.
sourceFramed :: CardSpec.Framing -> Bool
sourceFramed framing = case framing of
  CardSpec.SourceHostFramed -> True
  CardSpec.StandingHostFramed -> True
  CardSpec.InterveningFramed -> True
  CardSpec.PlayerEffectFramed -> True
  CardSpec.ReplacementRowFramed -> True
  CardSpec.InTargetSlot -> True
  CardSpec.MintedTargetSlot -> True
  CardSpec.SearchFramed -> True
  CardSpec.ResolvedMatchFramed -> True
  CardSpec.HandSweepFramed -> True
  CardSpec.ClauseGateFramed -> True
  CardSpec.RepeatGateFramed -> True
  CardSpec.ResolutionAmountFramed -> True
  CardSpec.AffectedSetFramed -> True
  CardSpec.ActivationCostFramed -> True
  CardSpec.TriggerConditionFramed -> True
  CardSpec.DepartedPermanentFramed -> True
  CardSpec.AttachingHostFramed -> True
  CardSpec.ChosenSourceFramed -> True
  CardSpec.AttachDestination -> True
  CardSpec.EntryAttachDestination -> True
  -- The stored CR 611.2c row's: a resolved spell has no permanent behind it to
  -- be attached to anything.
  CardSpec.StoredPlayerEffectFramed -> False
  -- Parun.Engine.Mana.admitsUnder frames its context by no source: the mana's
  -- source may be gone by the time it is spent (CR 106.6).
  CardSpec.ManaRestrictionFramed -> False
  -- Parun.Engine.ManaRider.spentOnMatches likewise frames by no source.
  CardSpec.SpentOnFramed -> False
  -- Conservative, KeywordFramed's posture: refusing the atom only narrows what
  -- a card may write. A keyword's own Filter is matched against an aiming
  -- object at CR 702.16b and CR 702.11d (Parun.Engine.Target.targetable), whose
  -- host is not the carrier's.
  CardSpec.KeywordFramed -> False
  -- The candidate is a printed face with no identity, so the atom is False
  -- whatever the context holds.
  CardSpec.OutsideTheGameFramed -> False
  -- Conservative for KeywordFramed's reason: everything else, some of it read
  -- with no source at all.
  CardSpec.Unframed -> False
  -- Unframed's posture, kept when it was split off for CR 205.2a's bound
  -- comparison: refusing the atom only narrows what a card may write.
  CardSpec.SlotPoolFramed -> False
  -- Unframed's posture likewise, kept when it was split off for CR 205.3m's.
  CardSpec.ChosenEntryHostFramed -> False
  -- Unframed's posture likewise, kept when it was split off for CR 106.7's
  -- could-produce atom.
  CardSpec.SelfReductionFramed -> False
  -- Conservative, Unframed's posture: matched through
  -- Projection.sourceContext, which reads the source's CR 607.2d choices live,
  -- not as the resolution saw them (CR 608.2h); the bake fixes only colours.
  CardSpec.StoredClassFramed -> False
  -- Matched in the attacker's frame (Projection.pairwiseContext).
  CardSpec.StoredBlockersFramed -> False
  -- Parun.Engine.Resolve.Effect.offerCastOnce pays CastOffer.payingInstead,
  -- which carries this tag, framed by the OFFERED card rather than by the
  -- offering object, so a source-derived atom there is a silent False.
  CardSpec.SlotlessCostFramed -> False

-- How many CR 701.3a atoms this card carries in a position framed by an attach
-- -- Effect.AttachTarget's destination, Effect.AttachTargetToEach's,
-- Effect.AttachAll's, or CR 614.1c's EntryRewrite.EntersAttachedTo host choice
-- -- and how many anywhere else. The second number is the offence; the first is
-- what Aura Graft, Synthetic Aura Diffusion, Grifter's Blade and Glamer
-- Spinners legitimately have one of each.
canHostSubjectCounts :: CardSpec.Surveyed -> (Int, Int)
canHostSubjectCounts card =
  let total wanted = Foldable.sum (fmap (\(_, f) -> canHostSubjects f) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.AttachDestination, CardSpec.EntryAttachDestination] == wanted) (CardSpec.surveyedFilters card)))
   in (total True, total False)

-- Every occurrence of one atom's codec tag in an ENCODED face. The completeness
-- witness for the traversal above: Parun.Codec.Face visits every field of a
-- Face, and Parun.CardsSpec round-trips it per card, so a Filter position
-- cardFilters forgets is one this still sees.
--
-- The only string equal to a nullary atom's tag in a card's encoding is that
-- tag; a card of that NAME would be a loud false positive.
jsonAtoms :: Text.Text -> Value.Value -> Int
jsonAtoms = occurrences . Value.String . String.MkString

-- The PlayerRef.Together atoms a face's encoding carries less those that are an
-- Effect.GainLife's, Effect.LoseLife's, Effect.Draw's or counted or random Effect.Discard's own player, an
-- Effect.FlipCoin's flippers, an Effect.Create's creator, a pay gate's payer, an
-- Effect.ChooseQuality's choosers, an Effect.BindPlayers's players, a "may"'s
-- deciders or an either-or's choosers.
strayTogethers :: CardSpec.Surveyed -> Int
strayTogethers face =
  let count = jsonAtoms (Text.pack "Together")
   in CardSpec.surveyedAtoms (Text.pack "Together") face
        - Foldable.sum
          ( do
              Effect.GainLife gain <- CardSpec.surveyedAuthoredEffects face
              pure (count (Codec.encode PlayerRef.Codec.codec (PlayerQuantity.player gain)))
          )
        - Foldable.sum
          ( do
              Effect.LoseLife loss <- CardSpec.surveyedAuthoredEffects face
              pure (count (Codec.encode PlayerRef.Codec.codec (LifeLoss.player loss)))
          )
        - Foldable.sum
          ( do
              Effect.Discard (Discard.Counted counted) <- CardSpec.surveyedAuthoredEffects face
              pure (count (Codec.encode PlayerRef.Codec.codec (CountedDiscard.player counted)))
          )
        - Foldable.sum
          ( do
              Effect.Discard (Discard.These these) <- CardSpec.surveyedAuthoredEffects face
              ObjectRef.RandomCard random <- [TheseDiscard.cards these]
              pure (count (Codec.encode PlayerRef.Codec.codec (RandomCard.player random)))
          )
        - Foldable.sum
          ( do
              Effect.BindPlayers bound <- CardSpec.surveyedAuthoredEffects face
              pure (count (Codec.encode PlayerRef.Codec.codec (BindPlayers.players bound)))
          )
        - Foldable.sum
          ( do
              Effect.FlipCoin flipCoin <- CardSpec.surveyedAuthoredEffects face
              pure (count (Codec.encode PlayerRef.Codec.codec (FlipCoin.flipper flipCoin)))
          )
        - Foldable.sum
          ( do
              Effect.Create creating <- CardSpec.surveyedAuthoredEffects face
              pure (count (Codec.encode PlayerRef.Codec.codec (Create.creator creating)))
          )
        - Foldable.sum
          ( do
              Effect.Search searching <- CardSpec.surveyedAuthoredEffects face
              pure (count (Codec.encode PlayerRef.Codec.codec (Search.searcher searching)))
          )
        - Foldable.sum
          ( do
              Effect.ChooseQuality choice <- CardSpec.surveyedAuthoredEffects face
              QualityChooser.EachPlayer players _ <- [ChooseQuality.chooser choice]
              pure (count (Codec.encode PlayerRef.Codec.codec players))
          )
        - CardSpec.surveyedWalk (Text.pack "Together") (Foldable.sum . fmap count . drawPlayers) face
        - CardSpec.surveyedWalk (Text.pack "Together") (Foldable.sum . fmap count . payGatePayers) face
        - CardSpec.surveyedWalk (Text.pack "Together") (Foldable.sum . fmap count . fieldsNamed (Text.pack "optionality")) face
        - CardSpec.surveyedWalk (Text.pack "Together") (Foldable.sum . fmap count . fieldsNamed (Text.pack "orElse")) face

-- The "player" of every Effect.Draw an encoding carries, at any depth: a
-- granted replacement's rider (Sokrates, Athenian Teacher) included, which the
-- authored effects leave out.
drawPlayers :: Value.Value -> [Value.Value]
drawPlayers value = case value of
  Value.Array a -> Foldable.concatMap drawPlayers (Array.unwrap a)
  Value.Object o ->
    let pairs = Object.unwrap o
        under k = fmap Pair.value . filter ((== Text.pack k) . String.unwrap . Pair.name)
        players = do
          Value.String tag <- under "type" pairs
          Monad.guard (String.unwrap tag == Text.pack "Draw")
          Value.Object inner <- under "value" pairs
          under "player" (Object.unwrap inner)
     in players <> Foldable.concatMap (drawPlayers . Pair.value) pairs
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- Every value an encoding carries under this key, at any depth: "optionality",
-- a CR 603.5 "may" and whom it asks, or "orElse", a CR 608.2d either-or and who
-- announces its branch.
fieldsNamed :: Text.Text -> Value.Value -> [Value.Value]
fieldsNamed key value = case value of
  Value.Array a -> Foldable.concatMap (fieldsNamed key) (Array.unwrap a)
  Value.Object o -> do
    pair <- Object.unwrap o
    if String.unwrap (Pair.name pair) == key then [Pair.value pair] else fieldsNamed key (Pair.value pair)
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- The "payer" of every "payGate" an encoding carries, at any depth: a clause's
-- and a CR 608.2f loop's alike.
payGatePayers :: Value.Value -> [Value.Value]
payGatePayers value = case value of
  Value.Array a -> Foldable.concatMap payGatePayers (Array.unwrap a)
  Value.Object o ->
    let pairs = Object.unwrap o
        named k p = String.unwrap (Pair.name p) == Text.pack k
        payers = do
          gate <- fmap Pair.value (filter (named "payGate") pairs)
          case gate of
            Value.Object inner -> fmap Pair.value (filter (named "payer") (Object.unwrap inner))
            _ -> []
     in payers <> Foldable.concatMap (payGatePayers . Pair.value) pairs
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- Every value an encoding holds under this key, at any depth.
valuesUnder :: Text.Text -> Value.Value -> [Value.Value]
valuesUnder key value = case value of
  Value.Array a -> Foldable.concatMap (valuesUnder key) (Array.unwrap a)
  Value.Object o ->
    let pairs = Object.unwrap o
     in fmap Pair.value (filter ((== key) . String.unwrap . Pair.name) pairs) <> Foldable.concatMap (valuesUnder key . Pair.value) pairs
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- Every "loses all abilities" a face's encoding carries that takes only the
-- mana abilities.
manaOnlyLosses :: CardSpec.Surveyed -> Int
manaOnlyLosses = CardSpec.surveyedWalk (Text.pack "LoseAllAbilities") (occurrences (Codec.encode (Modification.Codec.codec (GrantedAbility.Codec.codec Card.codec)) (Modification.LoseAllAbilities (Just AbilityKind.ManaAbility))))

-- Every "can't have abilities" a face's encoding carries that names one kind.
oneKindBars :: CardSpec.Surveyed -> Int
oneKindBars = Foldable.sum . (\face -> fmap (\kind -> CardSpec.surveyedWalk (Text.pack "CantHaveAbilities") (occurrences (Codec.encode (Modification.Codec.codec (GrantedAbility.Codec.codec Card.codec)) (Modification.CantHaveAbilities (Just kind)))) face) [minBound .. maxBound])

-- Every mana cost with an {X} a face's modifications set.
variableCostsSet :: CardSpec.Surveyed -> Int
variableCostsSet =
  let sets m = case m of
        Modification.SetManaCost (ManaCost.MkManaCost symbols) -> Foldable.elem ManaSymbol.Variable symbols
        _ -> False
   in Foldable.length . filter sets . CardSpec.surveyedModifications

-- Every trigger a face's encoding carries on its own card being in an act that
-- is not collecting evidence.
selfInOtherActs :: CardSpec.Surveyed -> Int
selfInOtherActs face = Foldable.sum $ do
  action <- filter (/= PlayerAction.CollectEvidence) [minBound .. maxBound]
  relation <- [minBound .. maxBound]
  frequency <- [minBound .. maxBound]
  pure (CardSpec.surveyedWalk (Text.pack "Itself") (occurrences (Codec.encode PlayerActsTrigger.Codec.codec (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed action relation ()) frequency ActedCards.Itself))) face)

-- Every PlayerRef.AtGrant and ObjectRef.AtGrant a face's encoding carries.
atGrants :: CardSpec.Surveyed -> Int
atGrants = CardSpec.surveyedAtoms (Text.pack "AtGrant")

-- The AtGrants of a face Resolve.Common.bakeAtGrant leaves standing: every
-- one, less those the grants of its ModifyTarget and MoveToZone entry riders
-- bake.
unbakedAtGrants :: CardSpec.Surveyed -> Int
unbakedAtGrants face =
  let grants =
        Foldable.concat
          ( do
              effect <- CardSpec.surveyedAuthoredEffects face
              pure
                ( case effect of
                    Effect.ModifyTarget modify -> [ModifyTarget.modification modify]
                    Effect.MoveToZone move -> Foldable.toList (EntryRiders.characteristics (MoveToZone.riders move))
                    _ -> []
                )
          )
      count = jsonAtoms (Text.pack "AtGrant") . Codec.encode (Modification.Codec.codec (GrantedAbility.Codec.codec Card.codec))
      baked m = count m - count (Common.bakeAtGrant (const (Just (PlayerId.MkPlayerId 1))) (const []) m)
   in atGrants face - Foldable.sum (fmap baked grants)

-- Every encoded BecomesTapState condition watching a OneOrMore untap.
batchedUntaps :: Value.Value -> [Value.Value]
batchedUntaps value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        named v k = case v of
          Value.Object inner -> fmap Pair.value (filter (\p -> String.unwrap (Pair.name p) == Text.pack k) (Object.unwrap inner))
          _ -> []
        isText t v = case v of
          Value.String x -> String.unwrap x == Text.pack t
          _ -> False
        payload = named value "value"
        here =
          Monad.guard (Foldable.any (isText "BecomesTapState") (named value "type") && Foldable.any (\p -> Foldable.any (isText "OneOrMore") (named p "batching") && Foldable.any (isText "Untapped") (named p "status")) payload) *> [value]
     in here <> Foldable.concatMap (batchedUntaps . Pair.value) pairs
  Value.Array a -> Foldable.concatMap batchedUntaps (Array.unwrap a)
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- Every encoded object pairing `wholeBatch: true` with an EachOccurrence
-- `batching`: Parun.Types.PermanentIsDealtDamage's unprinted combination.
eachOccurrenceWholeBatches :: Value.Value -> [Value.Value]
eachOccurrenceWholeBatches value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        keyed k v = Foldable.any (\p -> String.unwrap (Pair.name p) == Text.pack k && Pair.value p == v) pairs
        here = Monad.guard (keyed "wholeBatch" (Value.boolean True) && keyed "batching" (Value.String (String.MkString (Text.pack "EachOccurrence")))) *> [value]
     in here <> Foldable.concatMap (eachOccurrenceWholeBatches . Pair.value) pairs
  Value.Array a -> Foldable.concatMap eachOccurrenceWholeBatches (Array.unwrap a)
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- Every encoded "is dealt damage ... for the first time each turn" that is not
-- the bearer's own batch: Parun.Types.PermanentIsDealtDamage's unprinted
-- combinations.
widerFirstDamages :: Value.Value -> [Value.Value]
widerFirstDamages value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        at k v = case v of
          Value.Object inner -> fmap Pair.value (filter (\p -> String.unwrap (Pair.name p) == Text.pack k) (Object.unwrap inner))
          _ -> []
        text = Value.String . String.MkString . Text.pack
        firstTime = Foldable.elem (text "FirstTimeEachTurn") (at "frequency" value) && not (Foldable.null (at "dealt" value))
        own = Foldable.elem (text "Self") (at "dealt" value >>= at "recipient" >>= at "type")
        here = Monad.guard (firstTime && not (own && Foldable.all (\k -> Foldable.null (at k value)) ["batching", "wholeBatch", "atLeast"])) *> [value]
     in here <> Foldable.concatMap (widerFirstDamages . Pair.value) pairs
  Value.Array a -> Foldable.concatMap widerFirstDamages (Array.unwrap a)
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- Every encoded object pairing `intoItself: true` with a Matching `permanent`:
-- Parun.Types.TransformTrigger's unprinted combination.
matchingIntoItselves :: Value.Value -> [Value.Value]
matchingIntoItselves value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        named k p = String.unwrap (Pair.name p) == Text.pack k
        matching v = case v of
          Value.Object inner -> Foldable.any (\p -> named "type" p && Pair.value p == Value.String (String.MkString (Text.pack "Matching"))) (Object.unwrap inner)
          _ -> False
        here = Monad.guard (Foldable.any (\p -> named "intoItself" p && Pair.value p == Value.boolean True) pairs && Foldable.any (\p -> named "permanent" p && matching (Pair.value p)) pairs) *> [value]
     in here <> Foldable.concatMap (matchingIntoItselves . Pair.value) pairs
  Value.Array a -> Foldable.concatMap matchingIntoItselves (Array.unwrap a)
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- Every encoded TargetsOnlyOne nest that would match a target off the
-- battlefield. A DealsDamage trigger's nests are skipped: its recipient is a
-- permanent already (Imodane, the Pyrohammer).
zonelessOnlyTargets :: Value.Value -> [Value.Value]
zonelessOnlyTargets value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        tagged tag = Foldable.elem (Pair.MkPair (String.MkString (Text.pack "type")) (Value.String (String.MkString (Text.pack tag)))) pairs
        zoneless v = case Codec.decode (Filter.Codec.codec Keyword.Codec.codec) v of
          Right (Filter.Type.TargetsOnlyOne f) -> not (confinesTarget f)
          _ -> False
        here = Monad.guard (tagged "TargetsOnlyOne" && zoneless value) *> [value]
     in if tagged "DealsDamage" then [] else here <> Foldable.concatMap (zonelessOnlyTargets . Pair.value) pairs
  Value.Array a -> Foldable.concatMap zonelessOnlyTargets (Array.unwrap a)
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- Whether a Filter admits only permanents, players and the source itself.
confinesTarget :: Filter.Type.Filter keyword -> Bool
confinesTarget predicate = case predicate of
  Filter.Type.And fs -> Foldable.any confinesTarget fs
  Filter.Type.Or fs -> Foldable.all confinesTarget fs
  Filter.Type.IsInZone zone -> zone == Zone.Battlefield
  Filter.Type.IsSource -> True
  Filter.Type.IsPlayer _ -> True
  _ -> False

-- Every encoded cost change whose `matching` reads the spell's targets
-- (readsSpellTargets): Parun.Engine.Cast's gate prices a cast before
-- CR 601.2c and searches the aimings only for a change reading them through
-- `whichTargets` or `perTarget` (Parun.Engine.PlayerEffect.spellCostReadsTargets).
targetBlindCostChanges :: Value.Value -> [Value.Value]
targetBlindCostChanges value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        named k p = String.unwrap (Pair.name p) == Text.pack k
        readsTargets v = either (const False) readsSpellTargets (Codec.decode (Filter.Codec.codec Keyword.Codec.codec) v)
        blind v = case v of
          Value.Object inner -> Foldable.any (\p -> named "matching" p && readsTargets (Pair.value p)) (Object.unwrap inner)
          _ -> False
        here = do
          Monad.guard (Foldable.any (\p -> named "type" p && Pair.value p == Value.String (String.MkString (Text.pack "ModifyCost"))) pairs)
          p <- pairs
          Monad.guard (named "value" p && blind (Pair.value p))
          pure value
     in here <> Foldable.concatMap (targetBlindCostChanges . Pair.value) pairs
  Value.Array a -> Foldable.concatMap targetBlindCostChanges (Array.unwrap a)
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- Whether a Filter asks about the candidate's CR 115.1 targets: the atoms
-- Parun.Engine.Filter.matches answers from a view's `targets`, `targetViews` or
-- `targetCount`, and the nests it judges against the same candidate.
-- Exhaustive, not over Parun.Engine.Children: a classification, every atom judged by someone reading it.
readsSpellTargets :: Filter.Type.Filter keyword -> Bool
readsSpellTargets predicate = case predicate of
  Filter.Type.And fs -> Foldable.any readsSpellTargets fs
  Filter.Type.Or fs -> Foldable.any readsSpellTargets fs
  Filter.Type.Not f -> readsSpellTargets f
  Filter.Type.Unwritten f -> readsSpellTargets f
  Filter.Type.Controls {} -> False
  Filter.Type.Measures m -> Measures.measure m == Measure.TargetCount
  Filter.Type.MeasureParity {} -> False
  Filter.Type.ManaCostRepeatsSymbol {} -> False
  Filter.Type.ManaCostHasSymbol {} -> False
  Filter.Type.HasNumeral {} -> False
  Filter.Type.HasManaCost {} -> False
  Filter.Type.HasCardType {} -> False
  Filter.Type.HasSupertype {} -> False
  Filter.Type.HasColor {} -> False
  Filter.Type.Shares {} -> False
  Filter.Type.HasSubtype {} -> False
  Filter.Type.ProducesColorOf {} -> False
  Filter.Type.CouldProduceTypeOf {} -> False
  Filter.Type.HasName {} -> False
  Filter.Type.NameContains {} -> False
  Filter.Type.TextHasWord {} -> False
  Filter.Type.NameAlliterates -> False
  Filter.Type.NameHasChosenLetter {} -> False
  Filter.Type.NameBeginsWithAny {} -> False
  Filter.Type.HasNameOriginallyPrintedIn {} -> False
  Filter.Type.HasKeyword {} -> False
  Filter.Type.HasKeywordFamily {} -> False
  Filter.Type.HasNamedAbility {} -> False
  Filter.Type.HasEnchant {} -> False
  Filter.Type.HasProtectionFrom {} -> False
  Filter.Type.ControllerIs {} -> False
  Filter.Type.HeldBy {} -> False
  Filter.Type.ControlledByRole {} -> False
  Filter.Type.HeldByBound {} -> False
  Filter.Type.HeldByPlayer {} -> False
  Filter.Type.HeldByRecipient {} -> False
  Filter.Type.HeldByMatching {} -> False
  Filter.Type.IsSource {} -> False
  Filter.Type.BecameSource {} -> False
  Filter.Type.PaidWithManaFromSource {} -> False
  Filter.Type.IsObject {} -> False
  Filter.Type.TargetsSource {} -> True
  Filter.Type.TargetsOnlyOne {} -> True
  Filter.Type.TargetsMatching {} -> True
  -- Another object's targets, never the candidate's own.
  Filter.Type.TargetedBy {} -> False
  Filter.Type.TargetsPlayer {} -> True
  -- Through the Context rather than a view field, but what a spell would
  -- destroy turns on its targets.
  Filter.Type.WouldDestroy {} -> True
  Filter.Type.IsBound {} -> False
  Filter.Type.IsTarget {} -> False
  Filter.Type.AmountBound {} -> False
  Filter.Type.CouldBeTargetedBy {} -> False
  Filter.Type.ControllerRelatesToBound {} -> False
  Filter.Type.HasChosenName {} -> False
  Filter.Type.HasChosenColor {} -> False
  Filter.Type.HasChosenSubtype {} -> False
  Filter.Type.HasChosenCardType {} -> False
  Filter.Type.HasChosenPrinted _ -> False
  Filter.Type.Noted {} -> False
  Filter.Type.IsExiledWithSource {} -> False
  Filter.Type.IsLastExiledWithSource {} -> False
  Filter.Type.IsChosenObject {} -> False
  Filter.Type.OfChosenPlayer {} -> False
  Filter.Type.NameStartsLikeCarrierSticker {} -> False
  Filter.Type.OfRelatedPlayer {} -> False
  Filter.Type.OfSpecificPlayer {} -> False
  Filter.Type.OfBoundPlayer {} -> False
  Filter.Type.IsPlayer {} -> False
  Filter.Type.IsPlayerInRole {} -> False
  Filter.Type.IsControllerOfBound {} -> False
  Filter.Type.CardsInZone {} -> False
  Filter.Type.HasLife {} -> False
  Filter.Type.HasPlayerCounters {} -> False
  Filter.Type.FromPerspective {} -> False
  Filter.Type.HoldsBoundAtLeast {} -> False
  Filter.Type.TappedForManaThisTurn {} -> False
  Filter.Type.IsAttackedBy {} -> False
  Filter.Type.IsAttacking {} -> False
  Filter.Type.IsAttackingPlayer {} -> False
  Filter.Type.IsAttackingPlaneswalker {} -> False
  Filter.Type.IsAttackingBattle {} -> False
  Filter.Type.IsBlocking {} -> False
  Filter.Type.HasBlockStatus {} -> False
  Filter.Type.DeclaredThisTurn {} -> False
  Filter.Type.CouldAttackThisTurn {} -> False
  Filter.Type.DeclaredAttackerThisCombat {} -> False
  Filter.Type.DeclaredAttackedThisCombat {} -> False
  Filter.Type.DeclaredBlockerThisCombat {} -> False
  Filter.Type.HadToAttackThisCombat {} -> False
  Filter.Type.IsGoaded {} -> False
  Filter.Type.LeftLibraryThisTurn {} -> False
  Filter.Type.CantPayKeywordCost {} -> False
  Filter.Type.DealtDamageThisTurn {} -> False
  Filter.Type.LostLifeThisTurn {} -> False
  Filter.Type.ActivatedThisTurn {} -> False
  Filter.Type.ActedThisTurn {} -> False
  Filter.Type.DealtDamageTo {} -> False
  Filter.Type.EnteredThisTurn {} -> False
  Filter.Type.CountersMovedThisTurn {} -> False
  Filter.Type.ActedOnThisTurn {} -> False
  Filter.Type.ConvokedSourceThisTurn {} -> False
  Filter.Type.TappedToPaySourceThisTurn {} -> False
  Filter.Type.ControlledSinceTurnBegan {} -> False
  Filter.Type.AttackedInControllersLastTurn {} -> False
  Filter.Type.AttachedTo {} -> False
  Filter.Type.BeforeMove {} -> False
  Filter.Type.HasAttached {} -> False
  Filter.Type.IsAttachedTo {} -> False
  Filter.Type.IsEvaluated {} -> False
  Filter.Type.IsHostOfSource {} -> False
  Filter.Type.LinkedToSource {} -> False
  Filter.Type.CounterLinkedToSource {} -> False
  Filter.Type.AttachedNoLaterThanSource {} -> False
  Filter.Type.CanHostSubject {} -> False
  Filter.Type.CanAttachToSubject {} -> False
  Filter.Type.CanEnterBattlefield {} -> False
  Filter.Type.HostOfSubjectHasCardType {} -> False
  Filter.Type.IsCommander {} -> False
  Filter.Type.IsUnCard {} -> False
  Filter.Type.IsToken {} -> False
  Filter.Type.IsCard {} -> False
  Filter.Type.IsActivatedAbility {} -> False
  Filter.Type.IsAbility {} -> False
  Filter.Type.IsEmblem {} -> False
  Filter.Type.FromSource {} -> False
  Filter.Type.IsTapped {} -> False
  Filter.Type.IsFaceDown {} -> False
  Filter.Type.RepresentedByCard {} -> False
  Filter.Type.IsExiledFaceDown {} -> False
  Filter.Type.HasExileMark {} -> False
  Filter.Type.Transformed {} -> False
  Filter.Type.IsDoubleFaced {} -> False
  Filter.Type.IsCombined {} -> False
  Filter.Type.Printed {} -> False
  Filter.Type.CreatesToken {} -> False
  Filter.Type.IsRingBearer {} -> False
  Filter.Type.IsPaired {} -> False
  Filter.Type.IsHaunted {} -> False
  Filter.Type.IsPairedWith {} -> False
  Filter.Type.IsBlockPartnerOf {} -> False
  Filter.Type.BandmateOfSource {} -> False
  Filter.Type.HasDesignation {} -> False
  Filter.Type.OnSideOfSource {} -> False
  Filter.Type.HasCounters {} -> False
  Filter.Type.HasCountersOfAnyKind {} -> False
  Filter.Type.HasSticker {} -> False
  Filter.Type.Stickered {} -> False
  Filter.Type.HasActivatedAbility {} -> False
  Filter.Type.HasAbility {} -> False
  Filter.Type.IsInZone {} -> False
  Filter.Type.WasCastFrom {} -> False
  Filter.Type.TagWasSpent {} -> False
  Filter.Type.Paid {} -> False
  Filter.Type.EnteredUsing {} -> False
  Filter.Type.IsPrototyped {} -> False
  Filter.Type.IsPreparedSpell {} -> False
  Filter.Type.IsModal {} -> False
  Filter.Type.WouldCounterSpell {} -> False
  Filter.Type.HasInsetFrame {} -> False

-- Every encoded rule permission's `against` carrying a "permanents" key.
filteredWaivers :: Value.Value -> [Value.Value]
filteredWaivers value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        hasKey k v = case v of
          Value.Object inner -> Foldable.any (\p -> String.unwrap (Pair.name p) == Text.pack k) (Object.unwrap inner)
          _ -> False
        here = fmap Pair.value (filter (\p -> (String.unwrap (Pair.name p) == Text.pack "against") && hasKey "permanents" (Pair.value p)) pairs)
     in here <> Foldable.concatMap (filteredWaivers . Pair.value) pairs
  Value.Array a -> Foldable.concatMap filteredWaivers (Array.unwrap a)
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- Every rule permission in a card's encoding waiving `waiver` for anything but
-- the object it is on, wherever that is.
foreignWaiver :: RuleWaiver.RuleWaiver -> Value.Value -> [Value.Value]
foreignWaiver waiver value = case value of
  Value.Object o ->
    let own = Codec.encode RulePermission.Codec.codec (RulePermission.MkRulePermission (Affected.MatchingAnywhere Filter.Type.IsSource) Nothing waiver Nothing Nothing)
        waivesIt v = case v of
          Value.Object inner -> Foldable.elem (Codec.encode RuleWaiver.Codec.codec waiver) (fmap Pair.value (filter (\p -> String.unwrap (Pair.name p) == Text.pack "waives") (Object.unwrap inner)))
          _ -> False
        here = do
          p <- Object.unwrap o
          Monad.guard (String.unwrap (Pair.name p) == Text.pack "rulePermissions")
          Value.Array a <- [Pair.value p]
          filter (\v -> waivesIt v && v /= own) (Array.unwrap a)
     in here <> Foldable.concatMap (foreignWaiver waiver . Pair.value) (Object.unwrap o)
  Value.Array a -> Foldable.concatMap (foreignWaiver waiver) (Array.unwrap a)
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- Every rule permission in a card's encoding that writes the `field` key while
-- waiving a rule outside `readers`, the waivers whose reader asks it. An
-- absent "waives" is the codec's default, Defender.
misfiledWaiverField :: String -> [String] -> Value.Value -> [Value.Value]
misfiledWaiverField field readers value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        keyed k = fmap Pair.value . Foldable.find (\p -> String.unwrap (Pair.name p) == Text.pack k)
        reading v = case v of
          Just (Value.String w) -> Foldable.elem (String.unwrap w) (fmap Text.pack readers)
          -- A keyed waiver, RuleWaiver.LandwalkEvasion naming one landwalk.
          Just (Value.Object w) -> Foldable.any (\p -> Foldable.elem (String.unwrap (Pair.name p)) (fmap Text.pack readers)) (Object.unwrap w)
          Nothing -> Foldable.elem "Defender" readers
          _ -> False
        misfiled v = case v of
          Value.Object inner -> Maybe.isJust (keyed field (Object.unwrap inner)) && not (reading (keyed "waives" (Object.unwrap inner)))
          _ -> False
        here = do
          p <- pairs
          Monad.guard (String.unwrap (Pair.name p) == Text.pack "rulePermissions")
          Value.Array a <- [Pair.value p]
          filter misfiled (Array.unwrap a)
     in here <> Foldable.concatMap (misfiledWaiverField field readers . Pair.value) pairs
  Value.Array a -> Foldable.concatMap (misfiledWaiverField field readers) (Array.unwrap a)
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- How many subtrees of a card's encoding equal `needle`: a bare tag string
-- (jsonAtoms), or a whole encoded atom where its payload is what tells two apart
-- -- Filter.Shares' trait and anchor.
occurrences :: Value.Value -> Value.Value -> Int
occurrences needle value
  | value == needle = 1
  | otherwise = case value of
      Value.Array a -> Foldable.sum (fmap (occurrences needle) (Array.unwrap a))
      Value.Object o -> Foldable.sum (fmap (occurrences needle . Pair.value) (Object.unwrap o))
      Value.String _ -> 0
      Value.Null _ -> 0
      Value.Boolean _ -> 0
      Value.Number _ -> 0

-- Whether this encoding offers colorless beside the colours (CR 105.2c).
offersColorless :: Value.Value -> Bool
offersColorless = (> 0) . occurrences (Value.String (String.MkString (Text.pack "OrColorless")))

-- Whether this encoding offers colorless and reads the choice anywhere but a
-- bare protection or hexproof quality: every reader of ObjectChoices.colors is
-- tagged with a name holding "ChosenColor".
colorlessOffends :: Value.Value -> Bool
colorlessOffends value =
  let chosenColor = atomJson (Filter.Type.HasChosenColor Nothing)
      reader v = case v of
        Value.String x -> Text.isInfixOf (Text.pack "ChosenColor") (String.unwrap x)
        _ -> False
      named k o = fmap Pair.value (filter (\pair -> String.unwrap (Pair.name pair) == Text.pack k) (Object.unwrap o))
      baked v = case v of
        Value.Object o ->
          named "quality" o == [chosenColor]
            || (named "type" o == [Value.String (String.MkString (Text.pack "Hexproof"))] && named "value" o == [chosenColor])
        _ -> False
   in offersColorless value && countValues reader value /= countValues baked value

-- How many values inside this one, itself included, satisfy the predicate.
countValues :: (Value.Value -> Bool) -> Value.Value -> Int
countValues p value =
  fromEnum (p value) + case value of
    Value.Array a -> Foldable.sum (fmap (countValues p) (Array.unwrap a))
    Value.Object o -> Foldable.sum (fmap (countValues p . Pair.value) (Object.unwrap o))
    Value.String _ -> 0
    Value.Null _ -> 0
    Value.Boolean _ -> 0
    Value.Number _ -> 0

-- An atom's own encoding, as a needle for `occurrences`.
atomJson :: Filter.Type.Filter Keyword.Keyword -> Value.Value
atomJson = Codec.encode (Filter.Codec.codec Keyword.Codec.codec)

-- How many copies of `needle` sit in a TRIGGERED ability's own condition -- an
-- object carrying both a "condition" and a "modal", printed or granted --
-- counted off the encoding so a grant nested inside an effect is reached too.
triggerConditionAtoms :: Value.Value -> Value.Value -> Int
triggerConditionAtoms needle value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        named k = fmap Pair.value (filter (\p -> String.unwrap (Pair.name p) == Text.pack k) pairs)
        triggered = not (Foldable.null (named "modal"))
        own = if triggered then Foldable.sum (fmap (occurrences needle) (named "condition")) else 0
        rest =
          Foldable.sum
            (fmap (triggerConditionAtoms needle . Pair.value) (filter (\p -> not (triggered && String.unwrap (Pair.name p) == Text.pack "condition")) pairs))
     in own + rest
  Value.Array a -> Foldable.sum (fmap (triggerConditionAtoms needle) (Array.unwrap a))
  Value.String _ -> 0
  Value.Null _ -> 0
  Value.Boolean _ -> 0
  Value.Number _ -> 0

-- How many triggered abilities on a creature attacking a player (CR 508.3a)
-- read that player, as `thatPlayer`, while naming them by the creature's
-- IsAttackingPlayer rather than by AttackerTrigger.target, which is what tells
-- Parun.Engine.Event.Binding.namesDefendingPlayer the player from CR 508.5's
-- defending player.
misnamedAttackedPlayers :: Value.Value -> Int
misnamedAttackedPlayers value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        named k = fmap Pair.value (filter (\p -> String.unwrap (Pair.name p) == Text.pack k) pairs)
        misnamed condition = case Codec.decode TriggerCondition.Codec.codec condition of
          Right (TriggerCondition.Attacks (AttackTrigger.Attacker t)) -> jsonAtoms (Text.pack "IsAttackingPlayer") (atomJson (AttackerTrigger.creature t)) /= 0
          _ -> False
        readsPlayer = Foldable.any ((/= 0) . jsonAtoms (SlotName.unwrap Binding.triggerPlayer)) (named "modal" <> named "intervening")
        own :: Int
        own = if readsPlayer && Foldable.any misnamed (named "condition") then 1 else 0
     in own + Foldable.sum (fmap (misnamedAttackedPlayers . Pair.value) pairs)
  Value.Array a -> Foldable.sum (fmap misnamedAttackedPlayers (Array.unwrap a))
  Value.String _ -> 0
  Value.Null _ -> 0
  Value.Boolean _ -> 0
  Value.Number _ -> 0

-- The CR 109.5 player-number operand's tag, spelled once.
yoursTag :: Text.Text
yoursTag = Text.pack "Yours"

-- How many Yours operands a card writes where Filter.contextIn frames the
-- match (a trigger condition, a mode's target slot), and how many elsewhere.
yoursCounts :: CardSpec.Surveyed -> (Int, Int)
yoursCounts card
  | CardSpec.surveyedAtoms yoursTag card == 0 = (0, 0)
  | otherwise =
      let admitted framing = Foldable.elem framing [CardSpec.TriggerConditionFramed, CardSpec.DepartedPermanentFramed, CardSpec.InTargetSlot]
          total keep = Foldable.sum (fmap (filterAtoms yoursTag . snd) (filter (keep . fst) (CardSpec.surveyedFilters card)))
       in (total admitted, total (not . admitted))

-- An operand outside an admitted position, one in a target slot's total
-- weight (Parun.Engine.Target.weighing reads it under no perspective), one
-- reading the permanents a player controls or the number they chose for the
-- source (no Context carries either) or the cards in their hand (a Quantity
-- reads those, as Ensnaring Bridge's does), one reading the top card of a
-- library (no Context carries it), or the traversal and the codec disagreeing
-- about how many the card holds.
yoursOffends :: CardSpec.Surveyed -> Bool
yoursOffends card =
  let (framed, elsewhere) = yoursCounts card
      encoded = CardSpec.surveyedEncoding card
      unread = fmap (Codec.encode Operand.Codec.codec . Operand.Yours) [PlayerMeasure.PermanentsControlled, PlayerMeasure.CardsInHand, PlayerMeasure.ChosenNumber]
      yours = CardSpec.surveyedAtoms yoursTag card
      topCard = if CardSpec.surveyedAtoms (Text.pack "TopCardOfLibrary") card == 0 then 0 else Foldable.sum (fmap (filterAtoms (Text.pack "TopCardOfLibrary") . snd) (CardSpec.surveyedFilters card))
   in topCard /= 0 || (yours /= 0 && (elsewhere /= 0 || Foldable.any (\x -> occurrences x encoded /= 0) unread || Foldable.sum (fmap (jsonAtoms yoursTag) (slotWeights encoded)) /= 0 || framed + elsewhere /= yours))

-- Every encoded target slot's total weight (Parun.Types.TotalCap.weight).
slotWeights :: Value.Value -> [Value.Value]
slotWeights value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        named v k = case v of
          Value.Object inner -> fmap Pair.value (filter (\p -> String.unwrap (Pair.name p) == Text.pack k) (Object.unwrap inner))
          _ -> []
        slots v = case v of
          Value.Object inner -> fmap Pair.value (Object.unwrap inner)
          _ -> []
        here = do
          held <- named value "targetSlots"
          slot <- slots held
          total <- named slot "total"
          named total "weight"
     in here <> Foldable.concatMap (slotWeights . Pair.value) pairs
  Value.Array a -> Foldable.concatMap slotWeights (Array.unwrap a)
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- How many copies of `needle` sit in a resolved "can't be blocked" row's
-- BLOCKER filter -- the "blockers" of a "ForbidBeingBlocked" payload -- which
-- Parun.Engine.CombatRestriction.storedEvasions matches in the attacker's
-- pairwise context (Space Beleren).
evasionBlockerAtoms :: Value.Value -> Value.Value -> Int
evasionBlockerAtoms needle value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        named k = fmap Pair.value (filter (\p -> String.unwrap (Pair.name p) == Text.pack k) pairs)
        isEvasion = Foldable.any (\v -> case v of Value.String t -> String.unwrap t == Text.pack "ForbidBeingBlocked"; _ -> False) (named "type")
        blockersOf v = case v of
          Value.Object inner ->
            Foldable.sum
              (fmap (occurrences needle . Pair.value) (filter (\p -> String.unwrap (Pair.name p) == Text.pack "blockers") (Object.unwrap inner)))
          _ -> 0
     in if isEvasion
          then Foldable.sum (fmap blockersOf (named "value"))
          else Foldable.sum (fmap (evasionBlockerAtoms needle . Pair.value) pairs)
  Value.Array a -> Foldable.sum (fmap (evasionBlockerAtoms needle) (Array.unwrap a))
  Value.String _ -> 0
  Value.Null _ -> 0
  Value.Boolean _ -> 0
  Value.Number _ -> 0

-- How many copies of `needle` sit in a filter matched against a card outside
-- the game -- the payload of a "FromOutsideTheGame" arm, an effect's or a draw
-- rewrite's (Synthetic Wishful Djinn), or of an offer's "Sideboard" arm --
-- which Parun.Engine.Event.Outside.matchesPrinted answers.
wishFilterAtoms :: Value.Value -> Value.Value -> Int
wishFilterAtoms needle value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        named k = fmap Pair.value (filter (\p -> String.unwrap (Pair.name p) == Text.pack k) pairs)
        isWish = Foldable.any (\v -> case v of Value.String t -> Foldable.elem (String.unwrap t) [Text.pack "FromOutsideTheGame", Text.pack "Sideboard"]; _ -> False) (named "type")
     in if isWish
          then Foldable.sum (fmap (occurrences needle) (named "value"))
          else Foldable.sum (fmap (wishFilterAtoms needle . Pair.value) pairs)
  Value.Array a -> Foldable.sum (fmap (wishFilterAtoms needle) (Array.unwrap a))
  Value.String _ -> 0
  Value.Null _ -> 0
  Value.Boolean _ -> 0
  Value.Number _ -> 0

-- The CR 601.2c announced-target tag, spelled once.
isTargetTag :: Text.Text
isTargetTag = Text.pack "IsTarget"

-- How many Filter.IsTarget atoms sit OUTSIDE the positions
-- Binding.announcedTargets is stamped for: a spell's additional costs, an
-- activated ability's cost (an object with a "cost" beside a "modal"), the
-- components a cost modifier's CostChange.Add adds, a damage recipient's
-- qualifier (a "matching" beside a "cardType") and a damage shield's described
-- recipient ("whatRecipient"). Anywhere else -- a triggered ability's effects
-- above all -- the atom is a silent False. Counted off the encoding, so a grant
-- nested inside an effect is reached too.
isTargetStrays :: Value.Value -> Int
isTargetStrays value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        nameOf p = String.unwrap (Pair.name p)
        has k = Foldable.any ((== Text.pack k) . nameOf) pairs
        activated = has "cost" && has "modal" && not (has "condition")
        damaged = has "cardType" && has "matching"
        adding = Foldable.any (\p -> nameOf p == Text.pack "type" && Pair.value p == Value.String (String.MkString (Text.pack "Add"))) pairs
        paid p =
          Foldable.elem (nameOf p) (fmap Text.pack ["additionalCosts", "additionalCostChoices", "optionalCosts"])
            || (activated && nameOf p == Text.pack "cost")
            || (adding && nameOf p == Text.pack "value")
            || (damaged && nameOf p == Text.pack "matching")
            || nameOf p == Text.pack "whatRecipient"
        here = fromEnum (Foldable.any (\p -> nameOf p == Text.pack "type" && Pair.value p == Value.String (String.MkString isTargetTag)) pairs)
     in here
          + Foldable.sum
            (fmap (isTargetStrays . Pair.value) (filter (not . paid) pairs))
  Value.Array a -> Foldable.sum (fmap isTargetStrays (Array.unwrap a))
  Value.String _ -> 0
  Value.Null _ -> 0
  Value.Boolean _ -> 0
  Value.Number _ -> 0

-- Does this face ask IsTarget where no announcement stamps the targets?
isTargetOffends :: CardSpec.Surveyed -> Bool
isTargetOffends = (/= 0) . CardSpec.surveyedWalk isTargetTag isTargetStrays

-- Does this face ask AmountBound anywhere but in its own spell's target slots?
amountBoundOffends :: CardSpec.Surveyed -> Bool
amountBoundOffends card =
  let tag = Text.pack "AmountBound"
      slots = Modal.allTargetSlots (Face.spell (CardSpec.surveyedFace card))
      aimed slot = maybe 0 (jsonAtoms tag . atomJson) (TargetSlot.filter slot)
   in CardSpec.surveyedAtoms tag card /= Foldable.sum (fmap aimed slots)

-- The CR 202.3 computed-bound operand's tag, spelled once.
enclosingAmountTag :: Text.Text
enclosingAmountTag = Text.pack "EnclosingAmount"

-- How many comparisons reading the candidate's MANA VALUE one encoded Filter
-- holds whose operand's tag `wanted` accepts, at any depth: a mana value measure,
-- or an Own ManaValue operand reading it from the other side.
manaValueComparisons :: (Text.Text -> Bool) -> Value.Value -> Int
manaValueComparisons wanted value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        named k = fmap Pair.value (filter (\p -> String.unwrap (Pair.name p) == Text.pack k) pairs)
        -- An Arm.enum value is its bare tag, a mixed sum's a @type@ key.
        tagOf v = case v of
          Value.Object x -> do
            p <- Object.unwrap x
            Monad.guard (String.unwrap (Pair.name p) == Text.pack "type")
            Value.String t <- [Pair.value p]
            pure t
          Value.String t -> [t]
          _ -> []
        isManaValue v = fmap String.unwrap (tagOf v) == [Text.pack "ManaValue"]
        operandTags = Foldable.concatMap (fmap String.unwrap . tagOf) (named "operand")
        ownManaValue = case named "operand" of
          [Value.Object x] ->
            Foldable.elem (Text.pack "Own") operandTags && Foldable.any (isManaValue . Pair.value) (filter (\p -> String.unwrap (Pair.name p) == Text.pack "value") (Object.unwrap x))
          _ -> False
        measured = Foldable.any isManaValue (named "measure") || ownManaValue
        here = if measured && Foldable.any wanted operandTags then 1 else 0 :: Int
     in here + Foldable.sum (fmap (manaValueComparisons wanted . Pair.value) pairs)
  Value.Array a -> Foldable.sum (fmap (manaValueComparisons wanted) (Array.unwrap a))
  Value.String _ -> 0
  Value.Null _ -> 0
  Value.Boolean _ -> 0
  Value.Number _ -> 0

-- How many CR 106.6 restrictions admit a spell by its mana value without naming
-- its {X}, on mana a source could still make: everywhere but in a spell's or a
-- triggered ability's own effects, whose mana is in the pool once added. An
-- activated ability inside one of those (a token's, a granted one's) counts.
-- A spend trigger's criterion (Parun.Types.WhenSpent) restricts nothing: Gilanra,
-- Caller of Wirewood's mana pays for any spell.
sourcedManaValueRestrictions :: Value.Value -> Int
sourcedManaValueRestrictions =
  let within sourced value = case value of
        Value.Object o ->
          let pairs = Object.unwrap o
              keyed pair = String.unwrap (Pair.name pair)
              granted = Foldable.any (\pair -> keyed pair == Text.pack "type" && Foldable.elem (Pair.value pair) (fmap (Value.String . String.MkString . Text.pack) ["Activated", "MayTapForMana"])) pairs
              below pair
                | granted || keyed pair == Text.pack "activatedAbilities" = True
                | Foldable.elem (keyed pair) (fmap Text.pack ["spell", "triggeredAbilities", "whenSpent"]) = False
                | otherwise = sourced
              offends pair = sourced && keyed pair == Text.pack "casts" && manaValueComparisons (const True) (Pair.value pair) /= 0 && jsonAtoms (Text.pack "VariableSymbol") (Pair.value pair) == 0
           in Foldable.sum (fmap (\pair -> (if offends pair then 1 else 0) + within (below pair) (Pair.value pair)) pairs)
        Value.Array a -> Foldable.sum (fmap (within sourced) (Array.unwrap a))
        Value.String _ -> 0
        Value.Null _ -> 0
        Value.Boolean _ -> 0
        Value.Number _ -> 0
   in within True

-- A cast ban's conjuncts bounding the mana value from BELOW by its amount
-- (Lavinia, Azorius Renegade's "mana value greater than the number of ..."):
-- an X only raises a mana value, so none takes a spell out of such a bound,
-- and the mana value lint exempts them. Every other shape is the lint's.
castBanFloors :: Filter.Type.Filter keyword -> [Filter.Type.Filter keyword]
castBanFloors criterion = case criterion of
  Filter.Type.And fs -> Foldable.concatMap castBanFloors fs
  Filter.Type.Measures (Measures.MkMeasures Measure.ManaValue comparison Operand.EnclosingAmount)
    | Foldable.elem comparison [Comparison.GreaterThan, Comparison.AtLeast] -> [criterion]
  _ -> []

-- A cast ban's, or a mana-spending clause's, conjuncts holding the mana value to
-- exactly its source's chosen number (Sanctum Prelate, Emissary's Ploy). Of a
-- ban: one mana value is banned, and PlayerEffect.reachableXs samples an
-- announced X at three or more, so one always escapes, as the rule has it, and
-- the mana value lint exempts them. Every other shape is the lint's, one under a Not or an Or included.
castBanPoints :: Filter.Type.Filter keyword -> [Filter.Type.Filter keyword]
castBanPoints criterion = case criterion of
  Filter.Type.And fs -> Foldable.concatMap castBanPoints fs
  Filter.Type.Measures (Measures.MkMeasures Measure.ManaValue Comparison.Exactly Operand.ChosenNumber) -> [criterion]
  _ -> []

-- A cast permission's conjuncts bounding the mana value from ABOVE by its
-- amount (Maralen, Fae Ascendant's "less than or equal to the number of ..."):
-- an X only raises a mana value, so the unraised view
-- PlayerEffect.castPermissionsFrom samples is the most lenient, and the mana
-- value lint exempts them. Every other shape is the lint's.
permissionCeilings :: Filter.Type.Filter keyword -> [Filter.Type.Filter keyword]
permissionCeilings criterion = case criterion of
  Filter.Type.And fs -> Foldable.concatMap permissionCeilings fs
  Filter.Type.Measures (Measures.MkMeasures Measure.ManaValue comparison Operand.EnclosingAmount)
    | Foldable.elem comparison [Comparison.LessThan, Comparison.AtMost] -> [criterion]
  _ -> []

-- CR 702.122d's atom, which no card may write.
cantPayKeywordCostTag :: Text.Text
cantPayKeywordCostTag = Text.pack "CantPayKeywordCost"

-- How many CR 202.3 computed-bound atoms sit inside a position that NAMES an
-- amount, counted off the encoding because that is a property of the enclosing
-- SLOT, which a Framing tag cannot say.
--
-- "pool" is the key that identifies a target slot (Parun.Codec.TargetSlot; the
-- only other writer, Parun.Codec.CastFromZone, names no "filter"), and "amount"
-- beside it names its bound. The arms below are the other positions that fill
-- one. Only that position's own subtree is counted, which is sound because
-- nothing nests below it to be double-counted.
amountedSlotAtoms :: Value.Value -> Int
amountedSlotAtoms value = case value of
  Value.Array a -> Foldable.sum (fmap amountedSlotAtoms (Array.unwrap a))
  Value.Object o ->
    let pairs = Object.unwrap o
        keyed k = fmap Pair.value (filter (\pair -> String.unwrap (Pair.name pair) == Text.pack k) pairs)
        tagged names = Foldable.any (\v -> case v of Value.String t -> Foldable.elem (String.unwrap t) (fmap Text.pack names); _ -> False) (keyed "type")
        referenceAtoms = Foldable.sum (fmap (amountedAtoms "filter") (if tagged ["Reference", "AtRandom", "Choosing"] then keyed "value" else []))
        restrictionAtoms = Foldable.sum (fmap (amountedAtoms "affected") (if tagged ["CantAttack", "CantBlock", "CantBeBlockedBy"] then keyed "value" else []))
        pairwiseAtoms = Foldable.sum (fmap (amountedAtoms "blockers") (if tagged ["CantBeBlockedBy"] then keyed "value" else []))
        freeCastAtoms = Foldable.sum (fmap (amountedAtoms "spells") (if tagged ["PayRatherThanManaCost"] then keyed "value" else []))
        -- A CastFrom value writes "pool" and "amount" too, so the descent below
        -- takes it for a slot and reads its absent "filter": counted here alone.
        castFromAtoms = Foldable.sum (fmap (amountedAtoms "matching") (if tagged ["CastFrom", "CantCastMatching"] then keyed "value" else []))
        asCopyAtoms = Foldable.sum (fmap (amountedAtoms "eligible") (if tagged ["AsCopy"] then keyed "value" else []))
        affectedAtoms = Foldable.sum (fmap (amountedAtoms "matching") (if tagged ["MatchingOffBattlefield"] then keyed "value" else []))
        here =
          if Foldable.null (keyed "pool") || Foldable.null (keyed "amount")
            then affectedAtoms + referenceAtoms + restrictionAtoms + pairwiseAtoms + freeCastAtoms + castFromAtoms + asCopyAtoms
            else Foldable.sum (fmap (jsonAtoms enclosingAmountTag) (keyed "filter"))
     in here + Foldable.sum (fmap (amountedSlotAtoms . Pair.value) pairs)
  Value.String _ -> 0
  Value.Null _ -> 0
  Value.Boolean _ -> 0
  Value.Number _ -> 0

-- A reference pick's value, a combat restriction's
-- (Parun.Types.AffectedUnless or Parun.Types.CantBeBlockedBy), a free-cast grant's (Parun.Types.FreeCast),
-- a cast permission's (Parun.Types.CastFromZone), a cast ban's
-- (Parun.Types.PlayerEffect's CantCastMatching), an enter-as-copy offer's
-- (Parun.Types.AsCopy) or an off-battlefield affected set's
-- (Parun.Types.Affected): the atoms of its subtree at `key` where an
-- "amount" sits beside it, and none where it does not.
amountedAtoms :: String -> Value.Value -> Int
amountedAtoms key value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        keyed k = fmap Pair.value (filter (\pair -> String.unwrap (Pair.name pair) == Text.pack k) pairs)
     in if Foldable.null (keyed "amount") then 0 else Foldable.sum (fmap (jsonAtoms enclosingAmountTag) (keyed key))
  _ -> 0

-- How many CR 202.3 computed-bound operands this card carries in a position
-- that names an amount (amountedSlotAtoms), and how many anywhere else. The
-- second number is the offence.
--
-- Filter.Context.slotAmount is filled off the position's own Quantity
-- (Parun.Engine.Target.slotContext and its kin), so the operand in a slot that
-- names none -- or in a Count filter, a battlefield affected set, a search
-- filter, a cost criterion -- is a silent False. This makes it loud.
enclosingAmountCounts :: CardSpec.Surveyed -> (Int, Int)
enclosingAmountCounts card
  | CardSpec.surveyedAtoms enclosingAmountTag card == 0 = (0, 0)
  | otherwise =
      let encoded = CardSpec.surveyedEncoding card
          slotted = amountedSlotAtoms encoded
       in (slotted, jsonAtoms enclosingAmountTag encoded - slotted)

enclosingAmountOffends :: CardSpec.Surveyed -> Bool
enclosingAmountOffends card = snd (enclosingAmountCounts card) /= 0

-- How many Filter.HasCounters atoms a face's encoding carries whose operand is
-- none of a printed number, the enclosing amount and the candidate's own
-- measure (Corrosion), the only three the pool writes. The other
-- Measure-taking arms are answered off another object's Measure
-- (Parun.Engine.Filter.relatesTo), so a counter-to-counter comparison ("the
-- most +1/+1 counters") written with one would compare counters against power
-- or mana value without error.
measuredCounterAtoms :: CardSpec.Surveyed -> Int
measuredCounterAtoms =
  let named k pairs = fmap Pair.value (filter (\pair -> String.unwrap (Pair.name pair) == Text.pack k) pairs)
      tagged tag v = case v of
        Value.String t -> String.unwrap t == Text.pack tag
        _ -> False
      plain operand = case operand of
        Value.Object x -> Foldable.any (\v -> tagged "Literal" v || tagged "EnclosingAmount" v || tagged "Own" v) (named "type" (Object.unwrap x))
        _ -> False
      walk value = case value of
        Value.Array a -> Foldable.sum (fmap walk (Array.unwrap a))
        Value.Object o ->
          let pairs = Object.unwrap o
              operands = do
                Monad.guard (Foldable.any (tagged "HasCounters") (named "type" pairs))
                Value.Object x <- named "value" pairs
                named "operand" (Object.unwrap x)
           in Foldable.length (filter (not . plain) operands) + Foldable.sum (fmap (walk . Pair.value) pairs)
        Value.String _ -> 0
        Value.Null _ -> 0
        Value.Boolean _ -> 0
        Value.Number _ -> 0
   in CardSpec.surveyedWalk (Text.pack "HasCounters") walk

-- The CR 608.2d other-candidates operand's tag, spelled once.
otherCandidateTag :: Text.Text
otherCandidateTag = Text.pack "OfEachOtherCandidate"

-- How many of those operands sit in a position that gathers a pool, and how
-- many anywhere else. Filter.Context.candidateMeasures is filled only by
-- Filter.amongCandidates' callers and by Parun.Engine.Projection.affectsFramed
-- for a static ability's Matching set, so the operand anywhere else, a choice
-- out of exile or the chooser's own zones and any trigger's filter but a
-- leaves-the-battlefield one's included, is a silent False. Counted off the
-- encoding for amountedSlotAtoms' reason.
otherCandidateCounts :: CardSpec.Surveyed -> (Int, Int)
otherCandidateCounts card
  | CardSpec.surveyedAtoms otherCandidateTag card == 0 = (0, 0)
  | otherwise =
      let encoded = CardSpec.surveyedEncoding card
          edicts value = case value of
            Value.Array a -> Foldable.sum (fmap edicts (Array.unwrap a))
            Value.Object o ->
              let pairs = Object.unwrap o
                  keyed k = fmap Pair.value (filter (\pair -> String.unwrap (Pair.name pair) == Text.pack k) pairs)
                  typed tag = Foldable.any (\v -> case v of Value.String t -> String.unwrap t == Text.pack tag; _ -> False) (keyed "type")
                  field name v = case v of
                    Value.Object x -> fmap Pair.value (filter (\pair -> String.unwrap (Pair.name pair) == Text.pack name) (Object.unwrap x))
                    _ -> []
                  slotFilters v = case v of
                    Value.Object x -> Foldable.concatMap (field "filter" . Pair.value) (Object.unwrap x)
                    _ -> []
                  -- A choice's zone is defaulted, so only the battlefield's omits it;
                  -- the cards of ownZones are matched outside the pool.
                  onBattlefield = filter (\v -> Foldable.null (field "zone" v) && Foldable.null (field "ownZones" v))
                  -- A graveyard choice's chooser, only the controller's gathering one pool.
                  byController = filter (Foldable.any (Foldable.any (\t -> case t of Value.String x -> String.unwrap x == Text.pack "TheController"; _ -> False) . field "type") . field "chooser")
                  -- Your own hand (Resolve.Slots.handCardsOf), one pool: a scope of
                  -- several players would compare within each hand apart.
                  inYourHand = filter (\v -> Foldable.any (isString "Hand") (field "zone" v) && Foldable.any (Foldable.any (isTyped "You") . field "value") (field "scope" v))
                  isString text v = case v of Value.String x -> String.unwrap x == Text.pack text; _ -> False
                  positioned
                    | typed "EachCardInHiddenZone" = Just (Foldable.concatMap (field "filter") (inYourHand (keyed "value")))
                    | typed "PlayerSacrifices" || typed "ChosenCardInHand" || typed "EachCardFromAmong" = Just (Foldable.concatMap (field "filter") (keyed "value"))
                    -- The battlefield's sweep (Resolve.Slots.battlefieldMatching).
                    | typed "EachMatching" = Just (keyed "value")
                    | typed "ChosenCardInGraveyard" = Just (Foldable.concatMap (field "filter") (byController (keyed "value")))
                    | typed "ChosenPermanents" = Just (Foldable.concatMap (field "filter") (onBattlefield (keyed "value")))
                    | typed "ChoosePermanents" = Just (Foldable.concatMap (field "filter") (onBattlefield (Foldable.concatMap (field "permanents") (keyed "value"))))
                    | typed "Leaves" =
                        Just
                          ( do
                              permanent <- Foldable.concatMap (field "permanent") (keyed "value")
                              Monad.guard (Foldable.any (\t -> case t of Value.String x -> String.unwrap x == Text.pack "Matching"; _ -> False) (field "type" permanent))
                              field "value" permanent
                          )
                    | otherwise = Nothing
                  -- A target slot's own filter (CR 601.2c, 608.2b), beside
                  -- whatever else the object holds.
                  nonSlot = filter (\pair -> String.unwrap (Pair.name pair) /= Text.pack "targetSlots") pairs
                  isTyped tag v = Foldable.any (\t -> case t of Value.String x -> String.unwrap x == Text.pack tag; _ -> False) (field "type" v)
                  -- A static ability's battlefield set (CR 611.3a,
                  -- Parun.Engine.Projection.affectsFramed's Matching arm),
                  -- beside whatever else the ability holds -- unless it changes
                  -- control, whose set Parun.Engine.Projection.View.controlNames
                  -- reads without a pool.
                  controls v = Foldable.any (Foldable.any (\m -> isTyped "SetController" m || isTyped "SetControllerToSource" m) . arrayValues) (field "modifications" v)
                  arrayValues v = case v of
                    Value.Array a -> Array.unwrap a
                    _ -> []
                  static v = case v of
                    Value.Object x ->
                      let ps = Object.unwrap x
                          matchingSet pair = not (controls v) && String.unwrap (Pair.name pair) == Text.pack "affected" && isTyped "Matching" (Pair.value pair)
                       in Foldable.sum (fmap (jsonAtoms otherCandidateTag) (Foldable.concatMap (field "value" . Pair.value) (filter matchingSet ps)))
                            + Foldable.sum (fmap (edicts . Pair.value) (filter (not . matchingSet) ps))
                    _ -> edicts v
                  walkPair pair = case (String.unwrap (Pair.name pair) == Text.pack "staticAbilities", Pair.value pair) of
                    (True, Value.Array a) -> Foldable.sum (fmap static (Array.unwrap a))
                    _ -> edicts (Pair.value pair)
               in case positioned of
                    Just filters -> Foldable.sum (fmap (jsonAtoms otherCandidateTag) filters)
                    Nothing -> Foldable.sum (fmap (jsonAtoms otherCandidateTag) (Foldable.concatMap slotFilters (keyed "targetSlots"))) + Foldable.sum (fmap walkPair nonSlot)
            Value.String _ -> 0
            Value.Null _ -> 0
            Value.Boolean _ -> 0
            Value.Number _ -> 0
          held = edicts encoded
       in (held, jsonAtoms otherCandidateTag encoded - held)

-- CR 701.3a is answerable only where an attach FRAMES the match; in any other
-- Filter position Filter.CanHostSubject is a silent False. TWO offences:
--
--   * the traversal found the atom somewhere no attach frames it; and
--   * the traversal and the codec disagree about how many the card holds, a blind
--     spot in cardFilters, whose Face-record fold is hand-maintained.
canHostSubjectOffends :: CardSpec.Surveyed -> Bool
canHostSubjectOffends card =
  let (framed, unframedCount) = canHostSubjectCounts card
   in unframedCount /= 0 || framed + unframedCount /= CardSpec.surveyedAtoms (Text.pack "CanHostSubject") card

-- jsonAtoms narrowed from a whole face to ONE Filter position of it. Sound as a
-- per-position count because a TargetSlot's codec embeds its Filter's encoding
-- verbatim.
filterAtoms :: Text.Text -> Filter.Type.Filter Keyword.Keyword -> Int
filterAtoms tag = jsonAtoms tag . atomJson

-- The CR 701.3a candidate-side tag, spelled once.
canAttachToSubjectTag :: Text.Text
canAttachToSubjectTag = Text.pack "CanAttachToSubject"

-- How many CR 701.3a candidate-side atoms this card carries inside a SEARCH's
-- filter, and how many anywhere else. The second number is the offence; the first
-- is what Auratouched Mage and Sovereigns of Lost Alara legitimately have one of
-- each.
canAttachToSubjectCounts :: CardSpec.Surveyed -> (Int, Int)
canAttachToSubjectCounts card
  | CardSpec.surveyedAtoms canAttachToSubjectTag card == 0 = (0, 0)
  | otherwise =
      let total wanted = Foldable.sum (fmap (\(_, f) -> filterAtoms canAttachToSubjectTag f) (filter (\(framing, _) -> (framing == CardSpec.SearchFramed) == wanted) (CardSpec.surveyedFilters card)))
       in (total True, total False)

-- Filter.CanAttachToSubject is answerable only where the evaluator supplies the
-- fixed host, and Parun.Engine.Resolve's Effect.Search arm is the only one that
-- does. Written into a target slot, an affected set, a Count filter or an attach
-- destination it is a silent False rather than a rejected card, exactly as
-- Filter.CanHostSubject is outside an attach. This is where that is made loud.
--
-- Two offences under one name, for canHostSubjectOffends' two reasons.
canAttachToSubjectOffends :: CardSpec.Surveyed -> Bool
canAttachToSubjectOffends card =
  let (framed, unframedCount) = canAttachToSubjectCounts card
   in unframedCount /= 0 || framed + unframedCount /= CardSpec.surveyedAtoms canAttachToSubjectTag card

-- The CR 608.2d could-enter tag, spelled once.
canEnterBattlefieldTag :: Text.Text
canEnterBattlefieldTag = Text.pack "CanEnterBattlefield"

-- How many atoms of this tag an encoding holds inside an
-- ObjectRef.ChosenCardFromAmong's own filter, at any depth.
chosenFromAmongAtoms :: Text.Text -> Value.Value -> Int
chosenFromAmongAtoms tag value =
  let here = do
        Value.Object payload <- taggedValues (Text.pack "ChosenCardFromAmong") value
        pair <- Object.unwrap payload
        Monad.guard (String.unwrap (Pair.name pair) == Text.pack "filter")
        pure (jsonAtoms tag (Pair.value pair))
      below = case value of
        Value.Array a -> Array.unwrap a
        Value.Object o -> fmap Pair.value (Object.unwrap o)
        Value.String _ -> []
        Value.Null _ -> []
        Value.Boolean _ -> []
        Value.Number _ -> []
   in Foldable.sum here + Foldable.sum (fmap (chosenFromAmongAtoms tag) below)

-- How many could-enter atoms this card carries in a RepeatIf's condition or a
-- ChosenCardFromAmong's own filter, and how many anywhere else. The second
-- number is the offence.
canEnterBattlefieldCounts :: CardSpec.Surveyed -> (Int, Int)
canEnterBattlefieldCounts card =
  let gates = Foldable.sum (fmap (\(framing, f) -> if framing == CardSpec.RepeatGateFramed then filterAtoms canEnterBattlefieldTag f else 0) (CardSpec.surveyedFilters card))
      picks = CardSpec.surveyedWalk canEnterBattlefieldTag (chosenFromAmongAtoms canEnterBattlefieldTag) card
      written = CardSpec.surveyedAtoms canEnterBattlefieldTag card
      admitted = if written == 0 then 0 else gates + picks
   in (admitted, written - admitted)

-- Filter.CanEnterBattlefield is answerable only where the view fills it, by
-- Parun.Engine.Resolve.Common.asEntrant; anywhere else it is a silent False.
canEnterBattlefieldOffends :: CardSpec.Surveyed -> Bool
canEnterBattlefieldOffends card = snd (canEnterBattlefieldCounts card) /= 0

-- The CR 603.4 could-target tag, spelled once.
couldBeTargetedByTag :: Text.Text
couldBeTargetedByTag = Text.pack "CouldBeTargetedBy"

-- How many could-target atoms this card carries in a triggered ability's
-- intervening "if" or an effect's ref, and how many anywhere else. The second
-- number is the offence.
couldBeTargetedByCounts :: CardSpec.Surveyed -> (Int, Int)
couldBeTargetedByCounts card
  | CardSpec.surveyedAtoms couldBeTargetedByTag card == 0 = (0, 0)
  | otherwise =
      let total wanted = Foldable.sum (fmap (\(_, f) -> filterAtoms couldBeTargetedByTag f) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.InterveningFramed, CardSpec.SourceHostFramed] == wanted) (CardSpec.surveyedFilters card)))
       in (total True, total False)

-- Filter.CouldBeTargetedBy is answerable only where
-- Parun.Engine.Resolve.Slots.framedByRetargets fills Filter.Context's
-- slotCouldTarget, which is CR 603.4's two checks and a resolution's
-- effectContext (Beamsplitter Mage's "choose one of those creatures"); anywhere else it is a silent
-- False. canAttachToSubjectOffends' two offences.
couldBeTargetedByOffends :: CardSpec.Surveyed -> Bool
couldBeTargetedByOffends card =
  let (framed, unframedCount) = couldBeTargetedByCounts card
   in unframedCount /= 0 || framed + unframedCount /= CardSpec.surveyedAtoms couldBeTargetedByTag card

-- The CR 106.7 could-produce tag, spelled once.
couldProduceTypeOfTag :: Text.Text
couldProduceTypeOfTag = Text.pack "CouldProduceTypeOf"

-- How many could-produce atoms this card carries in a target slot, an effect's
-- ref or the count or condition of a spell's reduction of its own cost, and how many anywhere else. The
-- second number is the offence.
couldProduceTypeOfCounts :: CardSpec.Surveyed -> (Int, Int)
couldProduceTypeOfCounts card
  | CardSpec.surveyedAtoms couldProduceTypeOfTag card == 0 = (0, 0)
  | otherwise =
      let total wanted = Foldable.sum (fmap (\(_, f) -> filterAtoms couldProduceTypeOfTag f) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.InTargetSlot, CardSpec.SourceHostFramed, CardSpec.SelfReductionFramed] == wanted) (CardSpec.surveyedFilters card)))
       in (total True, total False)

-- Filter.CouldProduceTypeOf is answerable only where Filter.Context's
-- couldProduce is filled: Parun.Engine.Target.slotContext,
-- Parun.Engine.Resolve.Slots.effectContext and
-- Parun.Engine.Cost.selfReductions. Anywhere else it is a silent False.
-- canAttachToSubjectOffends' two offences.
couldProduceTypeOfOffends :: CardSpec.Surveyed -> Bool
couldProduceTypeOfOffends card =
  let (framed, unframedCount) = couldProduceTypeOfCounts card
   in unframedCount /= 0 || framed + unframedCount /= CardSpec.surveyedAtoms couldProduceTypeOfTag card

-- The CR 205.2a subject's-host tag, spelled once.
hostOfSubjectCardTypeTag :: Text.Text
hostOfSubjectCardTypeTag = Text.pack "HostOfSubjectHasCardType"

-- How many CR 205.2a subject's-host atoms this card carries in a position an
-- attach frames, and how many anywhere else. The second number is the offence.
--
-- The SAME position set canHostSubjectCounts admits, because
-- Parun.Engine.Attach.hostsFor is the one filler of
-- Filter.Context.subjectHostCardTypes as of the view's `canHostSubject`. CR
-- 614.1c's entry choice is admitted for that reason alone: the atom is False
-- there, the entering permanent being attached to nothing yet.
hostOfSubjectCardTypeCounts :: CardSpec.Surveyed -> (Int, Int)
hostOfSubjectCardTypeCounts card
  | CardSpec.surveyedAtoms hostOfSubjectCardTypeTag card == 0 = (0, 0)
  | otherwise =
      let total wanted = Foldable.sum (fmap (\(_, f) -> filterAtoms hostOfSubjectCardTypeTag f) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.AttachDestination, CardSpec.EntryAttachDestination] == wanted) (CardSpec.surveyedFilters card)))
       in (total True, total False)

-- Filter.HostOfSubjectHasCardType is answerable only where an attach frames the
-- match, and is a silent False everywhere else -- canAttachToSubjectOffends'
-- claim with the two roles swapped back.
--
-- Two offences under one name, for canHostSubjectOffends' two reasons: the
-- traversal found the atom outside an attach's destination, or the traversal and
-- the codec disagree about how many the card holds.
hostOfSubjectCardTypeOffends :: CardSpec.Surveyed -> Bool
hostOfSubjectCardTypeOffends card =
  let (framed, unframedCount) = hostOfSubjectCardTypeCounts card
   in unframedCount /= 0 || framed + unframedCount /= CardSpec.surveyedAtoms hostOfSubjectCardTypeTag card

-- The CR 201.4 chosen-name tag, spelled once.
hasChosenNameTag :: Text.Text
hasChosenNameTag = Text.pack "HasChosenName"

-- How many CR 201.4 chosen-name atoms this card carries inside one of the
-- ADMITTED positions below, and how many anywhere else. The second number is
-- the offence.
--
-- StandingHostFramed positions are REJECTED, though Parun.Engine.SourceContext
-- fills their contexts: no card asks a chosen name in a CR 604.2 clause
-- yet. The self-test below plants the atom in a static condition and
-- expects the offence.
--
-- An ALLOWLIST rather than "wherever Filter.Context.sourceChosenNames is
-- filled": Parun.Engine.Resolve.Slots.effectContext fills it for every position
-- a RESOLUTION reaches, so this rejects the atom in positions that would in
-- fact answer. Widen it when a card wants one of them.
hasChosenNameCounts :: CardSpec.Surveyed -> (Int, Int)
hasChosenNameCounts card
  | CardSpec.surveyedAtoms hasChosenNameTag card == 0 = (0, 0)
  | otherwise =
      let total wanted = Foldable.sum (fmap (\(_, f) -> filterAtoms hasChosenNameTag f) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.SearchFramed, CardSpec.ResolvedMatchFramed, CardSpec.ResolutionAmountFramed, CardSpec.HandSweepFramed, CardSpec.SourceHostFramed, CardSpec.InTargetSlot, CardSpec.PlayerEffectFramed, CardSpec.StoredPlayerEffectFramed, CardSpec.AffectedSetFramed, CardSpec.ClauseGateFramed, CardSpec.TriggerConditionFramed, CardSpec.InterveningFramed, CardSpec.DepartedPermanentFramed, CardSpec.ReplacementRowFramed] == wanted) (CardSpec.surveyedFilters card)))
       in (total True, total False)

-- CR 201.4's chosen name is answerable only where
-- Filter.Context.sourceChosenNames is filled (`sourceFramed`). Read through a
-- bare Filter.contextFor it is a silent False; this makes it loud. The
-- positions hasChosenNameCounts admits are narrower than that, on purpose: see
-- its note.
--
-- Two offences under one name, for canHostSubjectOffends' two reasons: the
-- traversal found the atom outside those positions, or the traversal and the
-- codec disagree about how many the card holds, a blind spot in cardFilters.
-- The second disjunct is PROVED here rather than a regression fence: the
-- self-test's Effect.ChooseCardName fixture goes to (0, 0) when effectFilters
-- stops reporting it, and the codec half still catches the atom.
hasChosenNameOffends :: CardSpec.Surveyed -> Bool
hasChosenNameOffends card =
  let (framed, elsewhere) = hasChosenNameCounts card
   in elsewhere /= 0 || framed + elsewhere /= CardSpec.surveyedAtoms hasChosenNameTag card

-- The CR 607.2d chosen-colour and chosen-subtype tags, spelled once.
hasChosenColorTag :: Text.Text
hasChosenColorTag = Text.pack "HasChosenColor"

hasChosenSubtypeTag :: Text.Text
hasChosenSubtypeTag = Text.pack "HasChosenSubtype"

nameHasChosenLetterTag :: Text.Text
nameHasChosenLetterTag = Text.pack "NameHasChosenLetter"

hasChosenCardTypeTag :: Text.Text
hasChosenCardTypeTag = Text.pack "HasChosenCardType"

-- How many atoms carrying `tag` this card holds in one of the `admitted`
-- positions, and how many anywhere else. The second number is the offence.
--
-- A SPELL's own positions are moved to the second number although they are
-- admitted: the context reads the answer off the source, and a spell is never
-- the object CR 614.1c's "as this enters" choice was made for, nor attached to
-- anything. The exception is a spell whose own resolution makes a choice
-- `answers` admits (Effect.ChooseQuality): the filters its mode reads AFTER the
-- choice (CR 608.2c) read it, unframed ones included, though its target slots,
-- chosen before it resolves (CR 601.2c), cannot, nor can a filter ahead of it
-- or in another mode.
--
-- So is a spell whose additional cost makes the choice (Behold.chosenType): the
-- cost's own criterion and every filter of the resolution read it, though no
-- target slot, announced before the cost is paid (CR 601.2c).
--
-- A printed triggered or activated ability whose own resolution makes such a
-- choice is admitted after it in EVERY position, unframed ones included:
-- Parun.Engine.Resolve.Slots.effectContext frames the resolution's reads by the
-- source's live choices. So is every such ability of a permanent that made the
-- choice as it entered (EntryRewrite.ChooseQuality), a mana ability's AddMana
-- count included.
chosenValueCounts :: (CardSpec.Framing -> Bool) -> (ChosenQuality.ChosenQuality Keyword.Keyword -> Bool) -> Text.Text -> CardSpec.Surveyed -> (Int, Int)
chosenValueCounts admitted answers tag card
  | CardSpec.surveyedAtoms tag card == 0 = (0, 0)
  | otherwise =
      let total keep pairs = Foldable.sum (fmap (\(_, f) -> filterAtoms tag f) (filter (keep . fst) pairs))
          spellPairs = CardSpec.modalFilters (Face.spell (CardSpec.surveyedFace card))
          paying = filter (Foldable.any (answers . ChosenQuality.Subtype . SubtypeChoice.plain) . Behold.chosenType) (castBeholds (CardSpec.surveyedFace card))
          untargeted modal = modal {Modal.modes = fmap (\mode -> Mode.MkMode (Mode.clauses mode) Map.empty) (Modal.modes modal)}
          answered =
            if Foldable.null paying
              then afterChoice answers (Face.spell (CardSpec.surveyedFace card))
              else CardSpec.modalFilters (untargeted (Face.spell (CardSpec.surveyedFace card)))
          inCost = Foldable.sum (fmap (filterAtoms tag . Behold.whichObjects) paying)
          inSpell = total admitted spellPairs - total admitted answered - inCost
          abilityModals = fmap TriggeredAbility.modal (Face.triggeredAbilities (CardSpec.surveyedFace card)) <> fmap ActivatedAbility.modal (Face.activatedAbilities (CardSpec.surveyedFace card))
          -- A keyword's own filter is read off the keyword long after the
          -- resolution, so the choice answers it only where it is baked
          -- (grantedChosen).
          enteredChoosing = Foldable.any (enteringChoice answers . PrintedReplacement.effect) (Face.replacementEffects (CardSpec.surveyedFace card))
          abilityAnswered = if enteredChoosing then CardSpec.modalFilters else afterChoice answers
          inAbility = total (\framing -> not (admitted framing) && framing /= CardSpec.KeywordFramed) (Foldable.concatMap abilityAnswered abilityModals)
          -- Unframed alone, where an ability admits more: a spell that has
          -- resolved leaves no source for a stored position to read later.
          unframedInSpell = total (\framing -> not (admitted framing) && Foldable.elem framing [CardSpec.Unframed, CardSpec.SlotPoolFramed, CardSpec.ChosenEntryHostFramed]) (afterChoice answers (Face.spell (CardSpec.surveyedFace card)))
          answerable = inAbility + unframedInSpell
       in (total admitted (CardSpec.surveyedFilters card) - inSpell + answerable, total (not . admitted) (CardSpec.surveyedFilters card) + inSpell - answerable)

-- Whether this replacement is CR 614.1c's "as this enters, choose" whose
-- choice answers the atom.
enteringChoice :: (ChosenQuality.ChosenQuality Keyword.Keyword -> Bool) -> ReplacementEffect.ReplacementEffect card ability effect -> Bool
enteringChoice answers replacement = case replacement of
  ReplacementEffect.EntryR (EntryR.MkEntryR Filter.Type.IsSource (EntryRewrite.ChooseQuality _ quality)) -> answers quality
  _ -> False

-- The Behold components of a face's additional costs, mandatory and optional.
castBeholds :: Face.Face Card.Type.Card -> [Behold.Behold Keyword.Keyword]
castBeholds face =
  do
    CostComponent.Behold behold <- CastingCosts.additionalCosts (Face.castingCosts face) <> Foldable.concatMap (Foldable.concatMap Cost.Type.components . NonEmpty.toList . CostChoice.unwrap) (CastingCosts.additionalCostChoices (Face.castingCosts face))
    pure behold

-- The filters a spell's mode reads after its first `Effect.ChooseQuality q`
-- whose `q` answers the atom:
-- modalFilters over what follows it -- the rest of the choosing clause, shorn
-- of the gate asked before it, and every later clause -- with no target slot.
afterChoice :: (ChosenQuality.ChosenQuality Keyword.Keyword -> Bool) -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [(CardSpec.Framing, Filter.Type.Filter Keyword.Keyword)]
afterChoice answers modal =
  let chosen effect = case effect of
        Effect.ChooseQuality q -> answers (ChooseQuality.quality q)
        _ -> False
      rest mode = case Seq.breakl (Foldable.any chosen . Clause.effects) (Mode.clauses mode) of
        (_, after) -> case Seq.viewl after of
          Seq.EmptyL -> Nothing
          chooser :< later ->
            Just
              ( Mode.MkMode
                  (chooser {Clause.condition = Nothing, Clause.payGate = Nothing, Clause.effects = Seq.drop 1 (Seq.dropWhileL (not . chosen) (Clause.effects chooser))} <| later)
                  Map.empty
              )
   in CardSpec.modalFilters modal {Modal.modes = Seq.fromList (Maybe.mapMaybe rest (Foldable.toList (Modal.modes modal)))}

-- Whether a choice of this quality answers HasChosenColor: the field
-- Parun.Engine.Event.Choice.chooseQuality writes.
writesColors :: ChosenQuality.ChosenQuality Keyword.Keyword -> Bool
writesColors quality = case quality of
  ChosenQuality.Colors {} -> True
  ChosenQuality.Subtype {} -> False
  ChosenQuality.CardType {} -> False
  ChosenQuality.Number {} -> False
  ChosenQuality.Parity -> False
  ChosenQuality.Word _ -> False
  ChosenQuality.Letter {} -> False
  ChosenQuality.ExiledCard _ _ -> False
  ChosenQuality.CardName _ -> False
  ChosenQuality.Keyword _ -> False
  ChosenQuality.Printed _ _ -> False
  ChosenQuality.RandomCard _ -> False

-- Whether a choice of this quality answers HasChosenSubtype, writesColors' twin.
writesSubtype :: ChosenQuality.ChosenQuality Keyword.Keyword -> Bool
writesSubtype quality = case quality of
  ChosenQuality.Colors {} -> False
  ChosenQuality.Subtype {} -> True
  ChosenQuality.CardType {} -> False
  ChosenQuality.Number {} -> False
  ChosenQuality.Parity -> False
  ChosenQuality.Word _ -> False
  ChosenQuality.Letter {} -> False
  ChosenQuality.ExiledCard _ _ -> False
  ChosenQuality.CardName _ -> False
  ChosenQuality.Keyword _ -> False
  ChosenQuality.Printed _ _ -> False
  ChosenQuality.RandomCard _ -> False

-- Whether a choice of this quality answers HasChosenCardType, writesColors' twin.
writesCardType :: ChosenQuality.ChosenQuality Keyword.Keyword -> Bool
writesCardType quality = case quality of
  ChosenQuality.Colors {} -> False
  ChosenQuality.Subtype {} -> False
  ChosenQuality.CardType {} -> True
  ChosenQuality.Number {} -> False
  ChosenQuality.Parity -> False
  ChosenQuality.Word _ -> False
  ChosenQuality.Letter {} -> False
  ChosenQuality.ExiledCard _ _ -> False
  ChosenQuality.CardName _ -> False
  ChosenQuality.Keyword _ -> False
  ChosenQuality.Printed _ _ -> False
  ChosenQuality.RandomCard _ -> False

-- Whether a choice of this quality answers NameHasChosenLetter,
-- writesColors' twin. A number is a letter's position only where Letter wrote it.
writesLetter :: ChosenQuality.ChosenQuality Keyword.Keyword -> Bool
writesLetter quality = case quality of
  ChosenQuality.Colors {} -> False
  ChosenQuality.Subtype {} -> False
  ChosenQuality.CardType {} -> False
  ChosenQuality.Number {} -> False
  ChosenQuality.Parity -> False
  ChosenQuality.Word _ -> False
  ChosenQuality.Letter {} -> True
  ChosenQuality.ExiledCard _ _ -> False
  ChosenQuality.CardName _ -> False
  ChosenQuality.Keyword _ -> False
  ChosenQuality.Printed _ _ -> False
  ChosenQuality.RandomCard _ -> False

-- CR 607.2d's chosen letter in the source-framed positions, where
-- Filter.Context.sourceChosenNumbers is filled.
nameHasChosenLetterCounts :: CardSpec.Surveyed -> (Int, Int)
nameHasChosenLetterCounts = chosenValueCounts sourceFramed writesLetter nameHasChosenLetterTag

-- CR 607.2d's chosen-printed-quality tag, spelled once.
hasChosenPrintedTag :: Text.Text
hasChosenPrintedTag = Text.pack "HasChosenPrinted"

-- Whether a choice of this quality answers HasChosenPrinted, writesColors'
-- twin.
writesPrinted :: ChosenQuality.ChosenQuality Keyword.Keyword -> Bool
writesPrinted quality = case quality of
  ChosenQuality.Colors {} -> False
  ChosenQuality.Subtype {} -> False
  ChosenQuality.CardType {} -> False
  ChosenQuality.Number {} -> False
  ChosenQuality.Parity -> False
  ChosenQuality.Word _ -> False
  ChosenQuality.Letter {} -> False
  ChosenQuality.ExiledCard _ _ -> False
  ChosenQuality.CardName _ -> False
  ChosenQuality.Keyword _ -> False
  ChosenQuality.RandomCard _ -> False
  ChosenQuality.Printed _ _ -> True

-- CR 607.2d's chosen watermark, set or artist in the source-framed positions, where
-- Filter.Context.sourceChosenPrinted is filled, and a granted bare protection
-- quality (grantedChosen, Fascist Art Director).
hasChosenPrintedCounts :: CardSpec.Surveyed -> (Int, Int)
hasChosenPrintedCounts card =
  let (framed, elsewhere) = chosenValueCounts sourceFramed writesPrinted hasChosenPrintedTag card
      granted = grantedChosen barePrinted card
   in (framed + granted, elsewhere - granted)

-- grantedChosen's printed-quality atom: a bare protection quality, of the chosen
-- artist or watermark (Parun.Engine.Keyword.printedFact).
barePrinted :: Keyword.Keyword -> Bool
barePrinted k = case k of
  Keyword.Protection protection -> case Protection.quality protection of
    Filter.Type.HasChosenPrinted quality -> quality /= PrintedQuality.Set
    _ -> False
  _ -> False

-- CR 105.2's chosen colour is answerable only where Filter.Context.sourceChosenColors
-- is filled: every source-framed position (sourceFramed), plus a static grant's
-- bare protection quality (grantedChosen) and CR 106.6's mana
-- restriction, which Parun.Engine.Mana.admitsUnder fills off the mana unit
-- (Throne of Eldraine), and a stored player effect, whose row bakes its
-- source's choices as it begins (Parun.Types.ActivePlayerEffect.choices, Faith's Shield).
-- Everywhere else it is a silent False.
hasChosenColorCounts :: CardSpec.Surveyed -> (Int, Int)
hasChosenColorCounts card =
  let (framed, elsewhere) = chosenValueCounts (\framing -> Foldable.elem framing [CardSpec.ManaRestrictionFramed, CardSpec.StoredPlayerEffectFramed] || sourceFramed framing) writesColors hasChosenColorTag card
      granted = grantedChosen bareColor card
   in (framed + granted, elsewhere - granted)

-- CR 607.2d's "protection from the chosen color", CR 702.11d's hexproof from
-- it, CR 702.14a's "landwalk of the chosen type" (bare or a conjunct) and CR
-- 702.16a's "protection from the chosen card type", granted by a STATIC ability
-- or by a resolution's ModifyTarget: Parun.Engine.Keyword.withChoices bakes the
-- choice into a BARE quality only, so the atom buried in a quality stays an
-- offence.
grantedChosen :: (CardSpec.Surveyable a) => (Keyword.Keyword -> Bool) -> a -> Int
grantedChosen bareKeyword card =
  let bare m = case m of
        Modification.GainKeyword k -> bareKeyword k
        _ -> False
   in Foldable.length
        ( ( do
              ability <- Face.staticAbilities (CardSpec.ownFace card)
              m <- NonEmpty.toList (StaticAbility.modifications ability)
              Monad.guard (bare m)
              pure ()
          )
            <> do
              Effect.ModifyTarget modify <- CardSpec.cardResolutionEffects card
              Monad.guard (bare (ModifyTarget.modification modify))
              pure ()
        )

-- grantedChosen's colour atoms: a bare protection or hexproof quality.
bareColor :: Keyword.Keyword -> Bool
bareColor k = case k of
  Keyword.Protection protection -> Protection.quality protection == Filter.Type.HasChosenColor Nothing
  Keyword.Hexproof quality -> quality == Just (Filter.Type.HasChosenColor Nothing)
  _ -> False

-- grantedChosen's subtype atom: a landwalk criterion or a protection
-- quality, bare or a conjunct. The candidate's owner's choice is never baked.
bareSubtype :: Keyword.Keyword -> Bool
bareSubtype k =
  let baked criterion = case criterion of
        Filter.Type.HasChosenSubtype reading -> reading /= ChoiceReading.CandidateOwner
        Filter.Type.And filters -> Foldable.any baked filters
        _ -> False
   in case k of
        Keyword.Landwalk criterion -> baked criterion
        Keyword.Protection protection -> baked (Protection.quality protection)
        _ -> False

-- CR 205.3's chosen subtype in the same positions, plus CR 106.6's restriction,
-- which Parun.Engine.Mana.admitsUnder answers off the mana unit (Pillar of
-- Origins). The colour has no such reading, so the two lists differ.
hasChosenSubtypeCounts :: CardSpec.Surveyed -> (Int, Int)
hasChosenSubtypeCounts card =
  let (framed, elsewhere) = chosenValueCounts (\framing -> framing == CardSpec.ManaRestrictionFramed || sourceFramed framing) writesSubtype hasChosenSubtypeTag card
      granted = grantedChosen bareSubtype card
   in (framed + granted, elsewhere - granted)

-- CR 205.2a's chosen card type in the source-framed positions, a granted
-- bare protection quality (grantedChosen, Serra's Emissary) and a stored player
-- effect, whose row bakes it (Apex Observatory): no mana unit
-- bakes it (Parun.Engine.Production.sourceChoicesOf), so a restriction cannot
-- answer it.
hasChosenCardTypeCounts :: CardSpec.Surveyed -> (Int, Int)
hasChosenCardTypeCounts card =
  let (framed, elsewhere) = chosenValueCounts (\framing -> framing == CardSpec.StoredPlayerEffectFramed || sourceFramed framing) writesCardType hasChosenCardTypeTag card
      granted = grantedChosen bareCardType card
   in (framed + granted, elsewhere - granted)

-- grantedChosen's card-type atom: a bare protection quality.
bareCardType :: Keyword.Keyword -> Bool
bareCardType k = case k of
  Keyword.Protection protection -> Protection.quality protection == Filter.Type.HasChosenCardType ChoiceOrdinal.First
  _ -> False

-- CR 607.2a's last-exiled atom, spelled once: IsLastExiledWithSource's tag.
isLastExiledWithSourceTag :: Text.Text
isLastExiledWithSourceTag = Text.pack "IsLastExiledWithSource"

-- The atom is answerable only in CR 106.6's restriction, where
-- Parun.Engine.Mana.admitsUnder fills Filter.Context.sourceLastExiled off the
-- mana unit (Ice Cauldron); everywhere else it is a silent False.
isLastExiledWithSourceCounts :: CardSpec.Surveyed -> (Int, Int)
isLastExiledWithSourceCounts = chosenValueCounts (== CardSpec.ManaRestrictionFramed) (const False) isLastExiledWithSourceTag

-- Two offences under one name, hasChosenNameOffends' two: an atom outside the
-- admitted positions, or the traversal and the codec disagreeing about how many
-- the card holds.
chosenValueOffends :: (CardSpec.Surveyed -> (Int, Int)) -> Text.Text -> CardSpec.Surveyed -> Bool
chosenValueOffends counts tag card =
  let (framed, elsewhere) = counts card
   in elsewhere /= 0 || framed + elsewhere /= CardSpec.surveyedAtoms tag card

-- The CR 702.16k chosen-player tag, spelled once.
ofChosenPlayerTag :: Text.Text
ofChosenPlayerTag = Text.pack "OfChosenPlayer"

-- The CR 123.6 carrier-sticker tag, spelled once.
nameStartsLikeCarrierStickerTag :: Text.Text
nameStartsLikeCarrierStickerTag = Text.pack "NameStartsLikeCarrierSticker"

-- CR 607.2d's "protection from the chosen player": answerable only as the bare
-- quality of a granted keyword or of a player's protection a resolution stores,
-- where Parun.Engine.Keyword.withChosenPlayer bakes it.
-- hasChosenCardTypeCounts' two numbers, with no source-framed position.
ofChosenPlayerCounts :: CardSpec.Surveyed -> (Int, Int)
ofChosenPlayerCounts card =
  let bare k = case k of
        Keyword.Protection protection -> Protection.quality protection == Filter.Type.OfChosenPlayer
        _ -> False
      stored = Foldable.length $ do
        Effect.AffectPlayers (AffectPlayers.MkAffectPlayers _ _ (PlayerEffect.HasProtectionFrom Filter.Type.OfChosenPlayer)) <- CardSpec.cardResolutionEffects card
        pure ()
      granted = grantedChosen bare card + stored
   in (granted, CardSpec.surveyedAtoms ofChosenPlayerTag card - granted)

-- How many carrier atoms tagged `tag` this card carries inside a KEYWORD's
-- own filter, and how many anywhere else. The second number is the offence; the
-- first is what Knight in _____ Armor legitimately has one of.
carrierCounts :: Text.Text -> CardSpec.Surveyed -> (Int, Int)
carrierCounts tag card =
  let total wanted = Foldable.sum (fmap (\(_, f) -> filterAtoms tag f) (filter (\(framing, _) -> (framing == CardSpec.KeywordFramed) == wanted) (CardSpec.surveyedFilters card)))
   in (total True, total False)

-- CR 123.6's carrier stickers are answerable only where
-- Filter.Context.carrierStickers is filled, by the four readers of a rule
-- 702.16 protection QUALITY. Each takes the filter off a keyword AS A KEYWORD,
-- so the atom in a target slot, an affected set, a Count filter or a cost
-- criterion is a silent False. This makes it loud.
--
-- CR 702.6c's equip quality is not in this bucket: rule 702.6a's minted ability
-- carries it into a target slot, whose context leaves carrierStickers empty. It
-- arrives as MintedTargetSlot rather than KeywordFramed and so offends here;
-- the "CR 123.6 an equip quality is not a protection quality" case below proves
-- it.
--
-- The frame is KEYWORD rather than PROTECTION, which also admits CR 702.14a's
-- landwalk, vacuously. No printing can reach it, that quality being a list with
-- no name on it.
--
-- Two offences under one name, for hasChosenNameOffends' two reasons.
carrierOffends :: Text.Text -> CardSpec.Surveyed -> Bool
carrierOffends tag card =
  let (framed, elsewhere) = carrierCounts tag card
   in elsewhere /= 0 || framed + elsewhere /= CardSpec.surveyedAtoms tag card

-- How many atoms tagged `tag` in an encoding decode to one `wanted` admits:
-- an anchored atom's trait and anchor are what tell its readings apart, and a
-- bound anchor's slot name varies, so no single needle finds them.
decodedAtoms :: String -> (Filter.Type.Filter Keyword.Keyword -> Bool) -> Value.Value -> Int
decodedAtoms tag = decodedAnyAtoms [tag]

-- decodedAtoms over several tags in one walk.
decodedAnyAtoms :: [String] -> (Filter.Type.Filter Keyword.Keyword -> Bool) -> Value.Value -> Int
decodedAnyAtoms tags wanted value =
  let typed = fmap (Pair.MkPair (String.MkString (Text.pack "type")) . Value.String . String.MkString . Text.pack) tags
      tagged = Foldable.any (\pair -> Foldable.elem pair typed) . Object.unwrap
      here :: Value.Value -> Int
      here node = either (const 0) (\atom -> if wanted atom then 1 else 0) (Codec.decode (Filter.Codec.codec Keyword.Codec.codec) node)
      go node = case node of
        Value.Array a -> Foldable.sum (fmap go (Array.unwrap a))
        Value.Object o -> (if tagged o then here node else 0) + Foldable.sum (fmap (go . Pair.value) (Object.unwrap o))
        Value.String _ -> 0
        Value.Null _ -> 0
        Value.Boolean _ -> 0
        Value.Number _ -> 0
   in go value

-- The CR 709.4a atoms Parun.Engine.Projection.framedBySlots answers, in an
-- encoding: Filter.Shares Name at a Bound or Spliced anchor
-- (Filter.Context.slotNames, slotSplicedNames) or the pooled atoms below
-- (pooledAtoms).
framedNameAtoms :: Value.Value -> Int
framedNameAtoms = decodedAtoms "Shares" (\atom -> case atom of Filter.Type.Shares Trait.Name (Anchor.Bound _ _) -> True; Filter.Type.Shares Trait.Name (Anchor.Spliced _) -> True; _ -> pooledAtom atom)

-- Name, Controller, Color, CreatureType or CardType at AnyObject's Permanents,
-- GraveyardCards, SpellsCastThisTurn or BoundAt (Filter.Context.battlefieldViews,
-- graveyardViews, castViews, slotViews), in an encoding: the framedBySlots group atoms.
pooledAtoms :: Value.Value -> Int
pooledAtoms = decodedAtoms "Shares" pooledAtom

pooledAtom :: Filter.Type.Filter Keyword.Keyword -> Bool
pooledAtom atom = case atom of
  Filter.Type.Shares trait (Anchor.AnyObject _ pool _ _) ->
    let framedPool = case pool of
          AnchorPool.Permanents -> True
          AnchorPool.GraveyardCards -> True
          AnchorPool.ExiledCards -> False
          AnchorPool.LibraryTops -> False
          AnchorPool.LibraryCards -> False
          AnchorPool.SpellsCastThisTurn -> True
          AnchorPool.BoundAt _ -> True
        pooledTrait = case trait of
          Trait.Name -> True
          Trait.Controller -> True
          Trait.Color -> True
          Trait.CreatureType -> True
          Trait.CardType _ -> True
          Trait.ManaValue -> True
          Trait.Artist -> True
          Trait.Illustration -> True
          Trait.Owner -> False
          Trait.Sector -> False
          Trait.CardTypeSet -> False
          Trait.LandType -> False
          Trait.NameWord -> False
          Trait.NameInitial -> False
          Trait.Attacked -> False
          Trait.Watermark -> False
          Trait.NamedAbility -> True
     in framedPool && pooledTrait
  _ -> False

-- How many CR 709.4a atoms this card carries in one of the ADMITTED positions
-- and how many anywhere else. The second number is the offence.
--
-- An ALLOWLIST rather than "wherever Filter.Context.slotNames is filled", which
-- is the wider set, so this rejects the atom in positions that would in fact
-- answer, and only in that direction -- widen it when a card wants one of them.
--
-- Two positions are admitted INSIDE a framing rather than as one: an activated
-- ability's CR 701.9a discard cost criterion, which
-- Parun.Engine.Cost.discardCandidates frames through
-- Parun.Engine.Projection.contextWithSlots, and a ChoosePermanents choice's
-- filter (choiceCriteria). The rest of ActivationCostFramed is not, since
-- Cost.xValue and Cost.tapForManaWith read a bare source context.
--
-- The rest admit only some atoms:
--
-- - A printed CR 601.2i cast trigger's spell filter (castTriggerCriteria), the
--   pooled atoms alone. A Bound name there reads the trigger's bindings, empty
--   for a printed trigger, so it stays an offence; so does a pooled atom in a
--   trigger that also counts casts, Match.castOrdinal matching the earlier
--   casts against the live pools rather than `atEvent`'s.
-- - A printed CR 603.6a enters trigger's permanent filter (entersTriggerCriteria),
--   the battlefield pool's atoms alone.
-- - A CR 608.2g cast offer's restriction (offerRestrictionCriteria), the pooled
--   atoms alone, matched per half (CR 709.3a, 716.3a).
-- - A static ability's or a restriction's affected set, the battlefield pool's
--   atoms alone (permanentPoolAtoms); a static player effect, the cast pool's
--   or the battlefield pool's alone. Every other source-framed position answers
--   them too, and stays refused until a card wants one.
-- - A static ability's granted bare hexproof or protection quality, Color or
--   ManaValue at AnyObject's Permanents including the candidate
--   (grantedShared), baked in the granter's frame.
-- - A printed triggered ability's AddMana count (triggeredManaCounts), which
--   both its readers frame by the trigger's bindings. An activated ability's is
--   not, Production.manaOptionsOfGiven reading its count in a bare source
--   context.
framedNameCounts :: CardSpec.Surveyed -> (Int, Int)
framedNameCounts card
  | CardSpec.surveyedAtoms (Text.pack "Shares") card == 0 = (0, 0)
  | otherwise =
      let total wanted = Foldable.sum (fmap (\(_, f) -> framedNameAtoms (atomJson f)) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.InTargetSlot, CardSpec.SearchFramed, CardSpec.HandSweepFramed, CardSpec.ResolutionAmountFramed, CardSpec.SourceHostFramed, CardSpec.InterveningFramed, CardSpec.ClauseGateFramed, CardSpec.RepeatGateFramed, CardSpec.StoredPlayerEffectFramed] == wanted) (CardSpec.surveyedFilters card)))
          inside =
            Foldable.sum (fmap (framedNameAtoms . atomJson) (discardCostCriteria (CardSpec.surveyedFace card) <> choiceCriteria card <> triggeredManaCounts (CardSpec.surveyedFace card)))
              + Foldable.sum (fmap (pooledAtoms . atomJson) (castTriggerCriteria (CardSpec.surveyedFace card) <> offerRestrictionCriteria card))
              + Foldable.sum (fmap (permanentPoolAtoms . atomJson) (entersTriggerCriteria (CardSpec.surveyedFace card)))
              + Foldable.sum (fmap (\(_, f) -> permanentPoolAtoms (atomJson f)) (filter ((== CardSpec.AffectedSetFramed) . fst) (CardSpec.surveyedFilters card)))
              + Foldable.sum (fmap (\(_, f) -> castPoolAtoms (atomJson f) + permanentPoolAtoms (atomJson f)) (filter ((== CardSpec.PlayerEffectFramed) . fst) (CardSpec.surveyedFilters card)))
              + Foldable.sum (fmap (pooledAtoms . atomJson) (grantedShared (CardSpec.surveyedFace card)))
       in (total True + inside, total False - inside)

-- The bare hexproof and protection qualities granted by a STATIC ability that
-- Parun.Engine.Projection bakes in through Parun.Engine.Keyword.grantedBy (CR
-- 702.11d, 702.16a, 607.2a): Shares Color or ManaValue at AnyObject's Permanents
-- including the candidate, Shares CardType at AnyObject's ExiledCards including
-- the candidate, and Shares Color at Evaluated, the receiver. A printed
-- keyword, a resolution's grant, or the atom buried in a quality stays an
-- offence; an evaluated or unread atom in a group filter too
-- (grantedReceiverShared).
grantedShared :: Face.Face Card.Type.Card -> [Filter.Type.Filter Keyword.Keyword]
grantedShared card = do
  ability <- Face.staticAbilities card
  Modification.GainKeyword keyword <- NonEmpty.toList (StaticAbility.modifications ability)
  quality <- case keyword of
    Keyword.Protection protection -> [Protection.quality protection]
    Keyword.Hexproof quality -> Maybe.maybeToList quality
    _ -> []
  case quality of
    Filter.Type.Shares Trait.Color (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate _) -> pure quality
    Filter.Type.Shares Trait.ManaValue (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate _) -> pure quality
    Filter.Type.Shares (Trait.CardType _) (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.ExiledCards SelfInclusion.IncludesCandidate _) -> pure quality
    Filter.Type.Shares Trait.Color Anchor.Evaluated -> pure quality
    _ -> []

-- The pooled atoms at AnyObject's Permanents alone, whatever the quantifier,
-- in an encoding: the ones Parun.Engine.SourceContext.framedWith answers too.
permanentPoolAtoms :: Value.Value -> Int
permanentPoolAtoms = decodedAtoms "Shares" (\atom -> pooledAtom atom && case atom of Filter.Type.Shares _ (Anchor.AnyObject _ AnchorPool.Permanents _ _) -> True; _ -> False)

-- The pooled atoms at AnyObject's SpellsCastThisTurn alone, whatever the
-- quantifier, in an encoding: Parun.Engine.SourceContext.framedWith answers
-- them too.
castPoolAtoms :: Value.Value -> Int
castPoolAtoms = decodedAtoms "Shares" (\atom -> pooledAtom atom && case atom of Filter.Type.Shares _ (Anchor.AnyObject _ AnchorPool.SpellsCastThisTurn _ _) -> True; _ -> False)

-- The Count filters of this face's printed triggered abilities' AddMana counts,
-- each among cardFilters' Unframed positions.
triggeredManaCounts :: Face.Face Card.Type.Card -> [Filter.Type.Filter Keyword.Keyword]
triggeredManaCounts card =
  do
    ability <- Face.triggeredAbilities card
    Effect.AddMana addition <- Modal.allEffects (TriggeredAbility.modal ability)
    snd <$> CardSpec.quantityFilters (ManaAddition.count addition)

-- The spell filters of this face's printed CR 601.2i cast triggers that count
-- no casts (no SpellCast.ordinal), each among cardFilters'
-- TriggerConditionFramed positions.
castTriggerCriteria :: Face.Face Card.Type.Card -> [Filter.Type.Filter Keyword.Keyword]
castTriggerCriteria card =
  let casts condition = case condition of
        TriggerCondition.SpellCast cast -> [cast]
        TriggerCondition.AnyOf conditions -> Foldable.concatMap casts conditions
        _ -> []
   in do
        ability <- Face.triggeredAbilities card
        cast <- casts (TriggeredAbility.condition ability)
        Monad.guard (Maybe.isNothing (SpellCast.ordinal cast))
        ActingPermanent.Matching f <- [SpellCast.spell cast]
        pure f

-- The permanent filters of this face's printed CR 603.6a enters triggers, each
-- among cardFilters' TriggerConditionFramed positions.
entersTriggerCriteria :: Face.Face Card.Type.Card -> [Filter.Type.Filter Keyword.Keyword]
entersTriggerCriteria card =
  let enters condition = case condition of
        TriggerCondition.Enters entering -> [entering]
        TriggerCondition.AnyOf conditions -> Foldable.concatMap enters conditions
        _ -> []
   in do
        ability <- Face.triggeredAbilities card
        entering <- enters (TriggeredAbility.condition ability)
        ActingPermanent.Matching f <- [EntersTrigger.permanent entering]
        pure f

-- The restrictions of this face's CR 608.2g cast offers, each among cardFilters'
-- ResolvedMatchFramed positions.
offerRestrictionCriteria :: (CardSpec.Surveyable a) => a -> [Filter.Type.Filter Keyword.Keyword]
offerRestrictionCriteria card =
  do
    Effect.OfferCast offer <- CardSpec.cardAuthoredEffects card
    Maybe.maybeToList (CastOffer.restriction (OfferCast.offer offer))

-- The criteria of this face's ChoosePermanents choices, each among cardFilters'
-- Unframed positions though Parun.Engine.Resolve.Slots.chosenCandidates matches
-- them in effectContext, which frames the slots.
choiceCriteria :: (CardSpec.Surveyable a) => a -> [Filter.Type.Filter Keyword.Keyword]
choiceCriteria card =
  do
    Effect.ChoosePermanents (ChoosePermanents.MkChoosePermanents choice _ _ _ _ _ _) <- CardSpec.cardAuthoredEffects card
    pure (ChosenPermanents.filter choice)

-- The criteria of this face's activated abilities' CR 701.9a discard costs,
-- each also among cardFilters' ActivationCostFramed positions.
discardCostCriteria :: Face.Face Card.Type.Card -> [Filter.Type.Filter Keyword.Keyword]
discardCostCriteria card =
  do
    ability <- Face.activatedAbilities card
    CostComponent.DiscardCards discard <- Cost.Type.components (ActivatedAbility.cost ability)
    pure (DiscardCards.whichCards discard)

-- CR 709.4a's framed name comparisons (framedNameAtoms) are answerable only
-- where Filter.Context.slotNames and battlefieldViews are filled, through
-- Parun.Engine.Projection.framedBySlots. Filter.contextFor leaves both empty,
-- so either atom in a Count filter read outside a resolution, an affected set
-- or a cost criterion is a silent False. This makes it loud. The positions
-- framedNameCounts admits are narrower than that, on purpose: see its note.
--
-- Two offences under one name, for canHostSubjectOffends' two reasons. The
-- second disjunct, the traversal and the codec disagreeing, is a REGRESSION
-- FENCE: what would observe it is a future Face field cardFilters forgets.
framedNameOffends :: CardSpec.Surveyed -> Bool
framedNameOffends card =
  let (slotted, elsewhere) = framedNameCounts card
   in elsewhere /= 0 || slotted + elsewhere /= CardSpec.surveyedWalk (Text.pack "Shares") framedNameAtoms card

-- The CR 205.3m, CR 205.2a and CR 105.2 atoms anchored at a SLOT in an
-- encoding: Filter.Shares CreatureType, CardType or Color at a Bound anchor,
-- which share a posture.
-- evaluatedOffends polices the Evaluated one.
boundCreatureTypeAtoms :: Value.Value -> Int
boundCreatureTypeAtoms = decodedAtoms "Shares" (\atom -> case atom of Filter.Type.Shares Trait.CreatureType (Anchor.Bound _ _) -> True; Filter.Type.Shares (Trait.CardType _) (Anchor.Bound _ _) -> True; Filter.Type.Shares Trait.Color (Anchor.Bound _ _) -> True; _ -> False)

-- The CR 903.3e atoms in an encoding: Filter.Shares at YourCommander.
yourCommanderAtoms :: Value.Value -> Int
yourCommanderAtoms = decodedAtoms "Shares" (\atom -> case atom of Filter.Type.Shares _ Anchor.YourCommander -> True; _ -> False)

-- How many CR 903.3e atoms this card carries where
-- Parun.Engine.Projection.framedByCommanders fills the commanders' creature
-- types (SpentOnFramed), and how many anywhere else, where the atom is a silent
-- False. The second number is the offence.
yourCommanderCounts :: CardSpec.Surveyed -> (Int, Int)
yourCommanderCounts card
  | CardSpec.surveyedAtoms (Text.pack "Shares") card == 0 = (0, 0)
  | otherwise =
      let total wanted = Foldable.sum (fmap (\(_, f) -> yourCommanderAtoms (atomJson f)) (filter (\(framing, _) -> (framing == CardSpec.SpentOnFramed) == wanted) (CardSpec.surveyedFilters card)))
       in (total True, total False)

-- The atom outside that position, or the traversal and the codec disagreeing
-- about how many the card holds -- boundCreatureTypeOffends' two offences.
yourCommanderOffends :: CardSpec.Surveyed -> Bool
yourCommanderOffends card =
  let (framed, elsewhere) = yourCommanderCounts card
   in elsewhere /= 0 || framed + elsewhere /= CardSpec.surveyedWalk (Text.pack "Shares") yourCommanderAtoms card

-- How many CR 205.3m atoms this card carries in the positions that fill
-- Filter.Context.slotCreatureTypes, slotCardTypes and slotColors: a
-- resolution's own, a target slot, and a pool matched over the same slots, a CR
-- 118.12 gate's cost, a CR 701.21a edict's filter, CR 303.4f's host filter or a
-- triggered ability's AddMana count (triggeredManaCounts).
-- And how many anywhere else, where the atom is a silent True. The second
-- number is the offence.
boundCreatureTypeCounts :: CardSpec.Surveyed -> (Int, Int)
boundCreatureTypeCounts card
  | CardSpec.surveyedAtoms (Text.pack "Shares") card == 0 = (0, 0)
  | otherwise =
      let total wanted = Foldable.sum (fmap (\(_, f) -> boundCreatureTypeAtoms (atomJson f)) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.SourceHostFramed, CardSpec.ClauseGateFramed, CardSpec.SearchFramed, CardSpec.ResolvedMatchFramed, CardSpec.HandSweepFramed, CardSpec.ResolutionAmountFramed, CardSpec.InTargetSlot, CardSpec.SlotPoolFramed, CardSpec.ChosenEntryHostFramed] == wanted) (CardSpec.surveyedFilters card)))
          inside = grantedBoundColor card + Foldable.sum (fmap (boundCreatureTypeAtoms . atomJson) (triggeredManaCounts (CardSpec.surveyedFace card)))
       in (total True + inside, total False - inside)

-- CR 702.16a's "protection from each of that spell's colors" granted by a
-- resolution's ModifyTarget, a bare Shares Color quality at a slot: the one
-- keyword position the slot's colours are answered at, since
-- Parun.Engine.Keyword.withBoundQualities bakes them in as freezeQuantities
-- stores the grant (Opal Titan). A static grant, or the atom buried in a
-- quality, stays an offence.
grantedBoundColor :: (CardSpec.Surveyable a) => a -> Int
grantedBoundColor card = Foldable.length $ do
  Effect.ModifyTarget modify <- CardSpec.cardResolutionEffects card
  Modification.GainKeyword (Keyword.Protection protection) <- [ModifyTarget.modification modify]
  Filter.Type.Shares Trait.Color (Anchor.Bound Nothing _) <- [Protection.quality protection]
  pure ()

-- The atom outside those positions, or the traversal and the codec disagreeing
-- about how many the card holds -- framedNameOffends' two offences, and its
-- second disjunct is the same regression fence.
boundCreatureTypeOffends :: CardSpec.Surveyed -> Bool
boundCreatureTypeOffends card =
  let (framed, elsewhere) = boundCreatureTypeCounts card
   in elsewhere /= 0 || framed + elsewhere /= CardSpec.surveyedWalk (Text.pack "Shares") boundCreatureTypeAtoms card

-- The CR 608.2c bound-object operand's tag, spelled once.
ofBoundTag :: Text.Text
ofBoundTag = Text.pack "OfBound"

-- How many bound-object operands this card carries in a position that fills
-- Filter.Context.slotMeasures (a resolution's own, a target slot, an
-- AttachingHostFramed Filter) or bakes it to a literal
-- (StoredPlayerEffectFramed), and how many anywhere else, where the operand is
-- a silent False. The second number is the offence.
ofBoundCounts :: CardSpec.Surveyed -> (Int, Int)
ofBoundCounts card
  | CardSpec.surveyedAtoms ofBoundTag card == 0 = (0, 0)
  | otherwise =
      let total wanted = Foldable.sum (fmap (\(_, f) -> filterAtoms ofBoundTag f) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.SourceHostFramed, CardSpec.ClauseGateFramed, CardSpec.SearchFramed, CardSpec.ResolvedMatchFramed, CardSpec.ResolutionAmountFramed, CardSpec.HandSweepFramed, CardSpec.AttachingHostFramed, CardSpec.StoredPlayerEffectFramed, CardSpec.InTargetSlot] == wanted) (CardSpec.surveyedFilters card)))
       in (total True, total False)

-- The atom outside those positions, or the traversal and the codec disagreeing
-- about how many the card holds -- boundCreatureTypeOffends' two offences.
ofBoundOffends :: CardSpec.Surveyed -> Bool
ofBoundOffends card =
  let (framed, elsewhere) = ofBoundCounts card
   in elsewhere /= 0 || framed + elsewhere /= CardSpec.surveyedAtoms ofBoundTag card

-- How many CR 110.2 shared-controller atoms under this hop an encoding holds:
-- the tag is shared, and the hop is what tells the two lints' atoms apart.
relatesToBoundAtoms :: Hop.Hop -> Value.Value -> Int
relatesToBoundAtoms hop = decodedAtoms "ControllerRelatesToBound" (\atom -> case atom of Filter.Type.ControllerRelatesToBound _ h _ -> h == hop; _ -> False)

-- How many CR 110.2-of-the-host atoms (Hop.Host) this card carries in a
-- resolution's own positions, which fill Filter.Context.slotHostControllers,
-- and how many anywhere else. The ATTACH DESTINATION is admitted here and not
-- by its siblings: Parun.Engine.Attach.hostsFor takes its Context from the
-- caller, and Simic Guildmage writes this atom there. The second number is the
-- offence.
hostRelatesToBoundCounts :: CardSpec.Surveyed -> (Int, Int)
hostRelatesToBoundCounts card
  | CardSpec.surveyedAtoms (Text.pack "ControllerRelatesToBound") card == 0 = (0, 0)
  | otherwise =
      let total wanted = Foldable.sum (fmap (\(_, f) -> relatesToBoundAtoms Hop.Host (atomJson f)) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.AttachDestination, CardSpec.EntryAttachDestination, CardSpec.SourceHostFramed, CardSpec.ClauseGateFramed, CardSpec.SearchFramed, CardSpec.ResolvedMatchFramed, CardSpec.HandSweepFramed] == wanted) (CardSpec.surveyedFilters card)))
       in (total True, total False)

-- The atom outside those positions, or the traversal and the codec disagreeing
-- about how many the card holds -- boundCreatureTypeOffends' two offences.
hostRelatesToBoundOffends :: CardSpec.Surveyed -> Bool
hostRelatesToBoundOffends card =
  let (framed, elsewhere) = hostRelatesToBoundCounts card
   in elsewhere /= 0 || framed + elsewhere /= CardSpec.surveyedWalk (Text.pack "ControllerRelatesToBound") (relatesToBoundAtoms Hop.Host) card

-- How many CR 301.5a "attached to that creature" atoms this card carries in a
-- mode's target slot, the position a joint check stands behind, or in an amount
-- a resolution reads, a search's filter or an effect's ObjectRef, where
-- Resolve.Slots.effectContext keys slotControllers by every bound slot, a
-- player's included; and how many anywhere else. The second number is the
-- offence: elsewhere the atom's unanswered slot is a silent True
-- (Parun.Engine.Filter.attachedAnchored). An effect's object attached to an
-- OBJECT a slot holds says it with ObjectRef.AttachedToBound.
attachedToBoundCounts :: CardSpec.Surveyed -> (Int, Int)
attachedToBoundCounts card
  | CardSpec.surveyedAtoms (Text.pack "IsAttachedTo") card == 0 = (0, 0)
  | otherwise =
      let total wanted = Foldable.sum (fmap (\(_, f) -> attachedToBoundAtoms (atomJson f)) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.InTargetSlot, CardSpec.ResolutionAmountFramed, CardSpec.SearchFramed, CardSpec.SourceHostFramed] == wanted) (CardSpec.surveyedFilters card)))
       in (total True, total False)

attachedToBoundAtoms :: Value.Value -> Int
attachedToBoundAtoms = decodedAtoms "IsAttachedTo" (\atom -> case atom of Filter.Type.IsAttachedTo (Anchor.Bound _ _) -> True; _ -> False)

-- Two offences, controllerRelatesToBoundOffends' two.
attachedToBoundOffends :: CardSpec.Surveyed -> Bool
attachedToBoundOffends card =
  let (admitted, elsewhere) = attachedToBoundCounts card
   in elsewhere /= 0 || admitted + elsewhere /= CardSpec.surveyedWalk (Text.pack "IsAttachedTo") attachedToBoundAtoms card

-- How many unhopped CR 110.2 shared-controller atoms (Hop.Itself) this card carries inside a MODE's
-- target slot filter, an attach effect's destination, a stored combat
-- restriction class, an effect's ObjectRef, a clause's if or a resolution's
-- amount, and how many anywhere else. The
-- second number is the offence; the first is what Bioshift and Glamer Spinners
-- legitimately have one of.
controllerRelatesToBoundCounts :: CardSpec.Surveyed -> (Int, Int)
controllerRelatesToBoundCounts card
  | CardSpec.surveyedAtoms (Text.pack "ControllerRelatesToBound") card == 0 = (0, 0)
  | otherwise =
      let total wanted = Foldable.sum (fmap (\(_, f) -> relatesToBoundAtoms Hop.Itself (atomJson f)) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.InTargetSlot, CardSpec.AttachDestination, CardSpec.StoredClassFramed, CardSpec.StoredBlockersFramed, CardSpec.SourceHostFramed, CardSpec.ClauseGateFramed, CardSpec.ResolutionAmountFramed] == wanted) (CardSpec.surveyedFilters card)))
       in (total True, total False)

-- CR 110.2's shared-controller comparison is answerable only where
-- Filter.Context.slotControllers is filled: Parun.Engine.Target.slotContext and
-- Parun.Engine.Resolve.Slots.effectContext, and
-- Parun.Engine.Resolve.Common.storedClass, which bakes a stored class's atom.
-- EntryAttachDestination's bare Context is not one. Unlike framedNameOffends'
-- atom, this one is a silent TRUE outside its position, so it would ADMIT what
-- the card excludes.
--
-- Two offences under one name, framedNameOffends' two, the second a REGRESSION
-- FENCE for that function's reason.
controllerRelatesToBoundOffends :: CardSpec.Surveyed -> Bool
controllerRelatesToBoundOffends card =
  let (slotted, elsewhere) = controllerRelatesToBoundCounts card
   in elsewhere /= 0 || slotted + elsewhere /= CardSpec.surveyedWalk (Text.pack "ControllerRelatesToBound") (relatesToBoundAtoms Hop.Itself) card

-- How many CR 701.8a WouldDestroy atoms this card carries in a clause's if, and
-- how many anywhere else. Only Parun.Engine.Resolve.gateHolds fills
-- Filter.Context.wouldDestroy, so the atom elsewhere is a silent False that
-- would refuse what the card counters. Two offences, controllerRelatesToBoundOffends' two.
wouldDestroyCounts :: CardSpec.Surveyed -> (Int, Int)
wouldDestroyCounts card
  | CardSpec.surveyedAtoms wouldDestroyTag card == 0 = (0, 0)
  | otherwise =
      let total wanted = Foldable.sum (fmap (\(_, f) -> filterAtoms wouldDestroyTag f) (filter (\(framing, _) -> (framing == CardSpec.ClauseGateFramed) == wanted) (CardSpec.surveyedFilters card)))
       in (total True, total False)

wouldDestroyOffends :: CardSpec.Surveyed -> Bool
wouldDestroyOffends card =
  let (gated, elsewhere) = wouldDestroyCounts card
   in elsewhere /= 0 || gated + elsewhere /= CardSpec.surveyedAtoms wouldDestroyTag card

-- The CR 701.8a tag, spelled once.
wouldDestroyTag :: Text.Text
wouldDestroyTag = Text.pack "WouldDestroy"

-- Does a face's leaves trigger (CR 603.10a) ask IsHostOfSource of the leaving permanent?
leavesAsksHost :: Face.Face Card.Type.Card -> Bool
leavesAsksHost =
  let asks condition = case condition of
        TriggerCondition.Leaves t -> case LeavesTrigger.permanent t of
          LeavingPermanent.Matching f -> jsonAtoms hostOfSourceTag (Codec.encode (Filter.Codec.codec Keyword.Codec.codec) f) > 0
          _ -> False
        TriggerCondition.AnyOf cs -> Foldable.any asks cs
        _ -> False
   in Foldable.any (asks . TriggeredAbility.condition) . Face.triggeredAbilities

-- leavesAsksHost on a face whose host need not be a creature: neither an
-- Equipment (CR 301.5a) nor an Aura that enchants only creatures (CR 303.4a).
leavesHostOffends :: Face.Face Card.Type.Card -> Bool
leavesHostOffends face =
  let subtypes = TypeLine.subtypes (Face.typeLine face)
      enchantsCreatures = not (Foldable.null (Face.enchant face)) && Foldable.all ((== Pool.Creatures) . TargetSlot.pool) (Face.enchant face)
   in leavesAsksHost face && Foldable.notElem (Subtype.Listed ListedSubtype.Equipment) subtypes && not (Foldable.elem (Subtype.Listed ListedSubtype.Aura) subtypes && enchantsCreatures)

-- The CR 303.4b tag, spelled once.
hostOfSourceTag :: Text.Text
hostOfSourceTag = Text.pack "IsHostOfSource"

-- How many CR 303.4b atoms this card carries in a position whose evaluator
-- supplies the source's host, and how many anywhere else. The second number is the
-- offence; the first is what Ray of Frost legitimately has three of. A spell's
-- own positions count as elsewhere, chosenValueCounts' rule: a spell is attached
-- to nothing.
hostOfSourceCounts :: CardSpec.Surveyed -> (Int, Int)
hostOfSourceCounts = chosenValueCounts hostFramed (const False) hostOfSourceTag

-- The source-framed positions the host atom is admitted in, the ones a card in
-- the pool writes it in. A stored combat restriction's class is read through
-- Projection.sourceContext, so a source sacrificed as a cost answers the host
-- it had (CR 608.2h, Wings of Hubris); its blocker half is not. A trigger
-- condition is outside: CR 704.5n leaves an Equipment unattached before a CR
-- 603.10a look-back is matched. A departed permanent's Filter is inside:
-- Event.Match.leaves reads the host off the board before the event, provided it
-- is a creature there.
hostFramed :: CardSpec.Framing -> Bool
hostFramed framing = case framing of
  CardSpec.SourceHostFramed -> True
  CardSpec.DepartedPermanentFramed -> True
  CardSpec.StandingHostFramed -> True
  CardSpec.InterveningFramed -> True
  CardSpec.PlayerEffectFramed -> True
  CardSpec.ReplacementRowFramed -> True
  CardSpec.StoredClassFramed -> True
  -- Projection.affectedContext and staticContext read SourceContext.framedWith
  -- (Konda's Banner).
  CardSpec.AffectedSetFramed -> True
  -- Resolve.Slots.effectContext reads it too: a clause's "if" (Blade of the
  -- Bloodchief) and an amount (Junk Jet).
  CardSpec.ClauseGateFramed -> True
  CardSpec.ResolutionAmountFramed -> True
  -- Replacement.permanentContext and Slots.chosenCandidates (Curse Artifact,
  -- Hand of Vecna).
  CardSpec.SlotPoolFramed -> True
  -- Target.slotContext (Plasma Caster). chosenValueCounts refuses a spell's.
  CardSpec.InTargetSlot -> True
  _ -> False

-- CR 303.4b's "enchanted" is answerable only where
-- Filter.Context.sourceAttachedTo is filled: the positions `hostFramed` admits,
-- where a source that has left answers the host it had (CR 608.2h).
-- Filter.IsHostOfSource elsewhere is a silent False. This makes it loud.
--
-- Two offences under one name, for canHostSubjectOffends' two reasons, the
-- second a REGRESSION FENCE for framedNameOffends' reason.
hostOfSourceOffends :: CardSpec.Surveyed -> Bool
hostOfSourceOffends card =
  let (framed, elsewhere) = hostOfSourceCounts card
   in elsewhere /= 0 || framed + elsewhere /= CardSpec.surveyedAtoms hostOfSourceTag card

-- CR 613.6: does a static ability on this face ask its host's card type below
-- layer 4? The affected set is asked once, at the lowest layer the effect
-- reaches, so a host that is a creature only by a layer-4 change is missed at
-- every layer. "Equipped creature" is whatever the source is attached to (CR
-- 301.5f, 303.4m), which Affected.Attached says.
earlyTypedHostOffends :: (CardSpec.Surveyable a) => a -> Bool
earlyTypedHostOffends card =
  let conjuncts f = case f of
        Filter.Type.And fs -> Foldable.concatMap conjuncts fs
        _ -> [f]
      hosting f = f == Filter.Type.HasAttached Filter.Type.IsSource || f == Filter.Type.IsHostOfSource
      typed f = Foldable.any hosting (conjuncts f) && Set.member Projection.Types (Projection.filterReads f)
      early = Foldable.any ((< Layer.Type) . Projection.layer) . StaticAbility.modifications
      offends ability = case StaticAbility.affected ability of
        Affected.Matching f -> typed f && early ability
        _ -> False
   in Foldable.any offends (Face.staticAbilities (CardSpec.ownFace card) <> CardSpec.grantedStaticAbilities card)

-- The three atoms reading a ControllerRelation, by tag, and the relation each
-- carries.
relationAtoms :: [(String, Filter.Type.Filter Keyword.Keyword -> Maybe ControllerRelation.ControllerRelation)]
relationAtoms =
  [ ("IsAttackingPlayer", \atom -> case atom of Filter.Type.IsAttackingPlayer rel -> Just rel; _ -> Nothing),
    ("HeldBy", \atom -> case atom of Filter.Type.HeldBy _ rel -> Just rel; _ -> Nothing),
    ("IsPlayer", \atom -> case atom of Filter.Type.IsPlayer rel -> Just rel; _ -> Nothing)
  ]

-- How many of relationAtoms' atoms in this encoding carry a relation `wanted`
-- admits.
relationAtomsIn :: (ControllerRelation.ControllerRelation -> Bool) -> Value.Value -> Int
relationAtomsIn wanted = decodedAnyAtoms (fmap fst relationAtoms) (\atom -> Foldable.any (\(_, relationOf) -> maybe False wanted (relationOf atom)) relationAtoms)

-- Whether a face's encoding writes any of relationAtoms' tags.
holdsRelationAtoms :: CardSpec.Surveyed -> Bool
holdsRelationAtoms card = Foldable.any (\(tag, _) -> CardSpec.surveyedAtoms (Text.pack tag) card /= 0) relationAtoms

-- The relations read off the source (Filter.Context's sourcePlayers).
sourceRelation :: ControllerRelation.ControllerRelation -> Bool
sourceRelation rel = case rel of
  ControllerRelation.NamedBySource _ -> True
  _ -> False

-- How many sourceRelation atoms (IsAttackingPlayer, HeldBy, IsPlayer) this card asks
-- where `sourceFramed` admits them, and how many elsewhere.
enchantedAttackedCounts :: CardSpec.Surveyed -> (Int, Int)
enchantedAttackedCounts card
  | not (holdsRelationAtoms card) = (0, 0)
  | otherwise =
      let atoms framing =
            Foldable.sum
              (fmap (\(_, f) -> relationAtomsIn sourceRelation (atomJson f)) (filter (\(position, _) -> framing position) (CardSpec.surveyedFilters card)))
       in (atoms sourceFramed, atoms (not . sourceFramed))

-- How many IsAttackingPlayer atoms naming a slot's player this card asks where
-- Filter.Context.slotPlayers is filled -- an effect's own ObjectRef, by
-- Resolve.Slots.effectContext (Namor, Atlantean King), a CR 603.4 intervening
-- "if", by the trigger's bindings (Ramses, Assassin Lord), or a target slot
-- naming the trigger's own player, by Parun.Engine.Target.slotContext off the
-- same bindings (Echoing Assault) -- and how many elsewhere. Any other slot in
-- a target slot is a sibling target, unanswered while the target is offered.
slotAttackedCounts :: CardSpec.Surveyed -> (Int, Int)
slotAttackedCounts card
  | not (holdsRelationAtoms card) = (0, 0)
  | otherwise =
      let slotFilled position slot = case position of
            CardSpec.SourceHostFramed -> True
            CardSpec.InterveningFramed -> True
            CardSpec.InTargetSlot -> slot == Binding.triggerPlayer
            _ -> False
          atoms admits =
            Foldable.sum
              (fmap (\(position, f) -> slotAttackedAtoms (admits position) (atomJson f)) (CardSpec.surveyedFilters card))
       in (atoms slotFilled, atoms (\position -> not . slotFilled position))

slotAttackedAtoms :: (SlotName.SlotName -> Bool) -> Value.Value -> Int
slotAttackedAtoms wanted = decodedAtoms "IsAttackingPlayer" (\atom -> case atom of Filter.Type.IsAttackingPlayer (ControllerRelation.InSlot slot) -> wanted slot; _ -> False)

-- How many target slots ask for the player who chose the modes (CR 700.2e), whom
-- Parun.Engine.Target.bakeModal bakes in before a target is offered.
modeChooserTargets :: CardSpec.Surveyed -> Int
modeChooserTargets card =
  Foldable.sum $ do
    (CardSpec.InTargetSlot, f) <- CardSpec.surveyedFilters card
    pure (decodedAtoms "IsPlayer" (\atom -> case atom of Filter.Type.IsPlayer (ControllerRelation.InSlot slot) -> slot == Binding.modeChooser; _ -> False) (atomJson f))

-- The atom asked outside `sourceFramed`, the traversal and the codec disagreeing
-- about how many the card holds (hostOfSourceOffends' fence), a relation
-- naming a resolution's players but where slotAttackedCounts or
-- modeChooserTargets admits it, or an
-- attacked player who is someone's neighbor.
attackedPlayerOffends :: CardSpec.Surveyed -> Bool
attackedPlayerOffends card =
  holdsRelationAtoms card
    && let (framed, elsewhere) = enchantedAttackedCounts card
           encoded = CardSpec.surveyedEncoding card
           baked rel = case rel of
             ControllerRelation.InSlot _ -> True
             ControllerRelation.Among _ -> True
             _ -> False
        in elsewhere /= 0
             || framed + elsewhere /= relationAtomsIn sourceRelation encoded
             || relationAtomsIn baked encoded /= fst (slotAttackedCounts card) + modeChooserTargets card
             || decodedAtoms "IsAttackingPlayer" (\atom -> case atom of Filter.Type.IsAttackingPlayer (ControllerRelation.Neighbor _ _) -> True; _ -> False) encoded /= 0

-- The pools Parun.Engine.SourceContext.framedWith fills as Filter.Shares
-- anchors them, in an encoding: Anchor.AnyObject's ExiledCards (CR 406.1,
-- Cemetery Illuminator's "a card exiled with this creature"), LibraryTops
-- (CR 401.2, Skybreen) and LibraryCards (CR 401.1, Faceless Agent). IsAttachedTo at that anchor reads no pool.
sourcePoolAnchorAtoms :: Value.Value -> Int
sourcePoolAnchorAtoms = decodedAtoms "Shares" (\atom -> case atom of Filter.Type.Shares _ (Anchor.AnyObject _ pool _ _) -> sourceFramedPool pool; _ -> False)

sourceFramedPool :: AnchorPool.AnchorPool -> Bool
sourceFramedPool pool = case pool of
  AnchorPool.ExiledCards -> True
  AnchorPool.LibraryTops -> True
  AnchorPool.LibraryCards -> True
  AnchorPool.Permanents -> False
  AnchorPool.GraveyardCards -> False
  AnchorPool.SpellsCastThisTurn -> False
  AnchorPool.BoundAt _ -> False

-- How many source-framed-pool atoms this card asks where `sourceFramed` admits
-- them, a static grant's quality grantedShared admits among them,
-- and how many elsewhere.
sourcePoolAnchorCounts :: CardSpec.Surveyed -> (Int, Int)
sourcePoolAnchorCounts card
  | CardSpec.surveyedAtoms (Text.pack "Shares") card == 0 = (0, 0)
  | otherwise =
      let atoms framing =
            Foldable.sum
              (fmap (\(_, f) -> sourcePoolAnchorAtoms (atomJson f)) (filter (\(position, _) -> framing position) (CardSpec.surveyedFilters card)))
          granted = Foldable.sum (fmap (sourcePoolAnchorAtoms . atomJson) (grantedShared (CardSpec.surveyedFace card)))
       in (atoms sourceFramed + granted, atoms (not . sourceFramed) - granted)

-- The atom asked outside `sourceFramed`, or the traversal and the codec
-- disagreeing about how many the card holds (hostOfSourceOffends' fence).
sourcePoolAnchorOffends :: CardSpec.Surveyed -> Bool
sourcePoolAnchorOffends card =
  let (framed, elsewhere) = sourcePoolAnchorCounts card
   in elsewhere /= 0 || framed + elsewhere /= CardSpec.surveyedWalk (Text.pack "Shares") sourcePoolAnchorAtoms card

-- How many Filter.Shares atoms anchored at the mana spent this card asks on a
-- CR 609.7a chosen source, and how many elsewhere: the one position that reads
-- Filter.Context.spentColors through Parun.Engine.Resolve.Slots.effectContext
-- and that a damage row bakes for CR 615.9's recheck (Filter.bakeSpentColors).
spentManaAnchorCounts :: CardSpec.Surveyed -> (Int, Int)
spentManaAnchorCounts card
  | CardSpec.surveyedAtoms (Text.pack "Shares") card == 0 = (0, 0)
  | otherwise =
      let atoms framing = Foldable.sum (fmap (\(_, f) -> spentManaAnchorAtoms (atomJson f)) (filter (\(position, _) -> framing position) (CardSpec.surveyedFilters card)))
       in (atoms (== CardSpec.ChosenSourceFramed), atoms (/= CardSpec.ChosenSourceFramed))

-- The anchor asked off a chosen source, or the traversal and the codec
-- disagreeing about how many the card holds (hostOfSourceOffends' fence).
spentManaAnchorOffends :: CardSpec.Surveyed -> Bool
spentManaAnchorOffends card =
  let (framed, elsewhere) = spentManaAnchorCounts card
   in elsewhere /= 0 || framed + elsewhere /= CardSpec.surveyedWalk (Text.pack "Shares") spentManaAnchorAtoms card

spentManaAnchorAtoms :: Value.Value -> Int
spentManaAnchorAtoms = decodedAtoms "Shares" (\atom -> case atom of Filter.Type.Shares _ Anchor.SpentMana -> True; _ -> False)

-- How many Filter.Shares Color atoms anchored at a slot holding mana this card
-- asks in a clause's own condition, and how many elsewhere: the one position a
-- card is known to ask it in, read through
-- Parun.Engine.Resolve.Slots.framedByMana.
boundManaColorCounts :: CardSpec.Surveyed -> (Int, Int)
boundManaColorCounts card
  | CardSpec.surveyedAtoms (Text.pack "Shares") card == 0 = (0, 0)
  | otherwise =
      let atoms framing = Foldable.sum (fmap (\(_, f) -> boundManaColorAtoms (atomJson f)) (filter (\(position, _) -> framing position) (CardSpec.surveyedFilters card)))
       in (atoms (== CardSpec.ClauseGateFramed), atoms (/= CardSpec.ClauseGateFramed))

-- The atom asked elsewhere, or the traversal and the codec disagreeing about
-- how many the card holds (hostOfSourceOffends' fence).
boundManaColorOffends :: CardSpec.Surveyed -> Bool
boundManaColorOffends card =
  let (framed, elsewhere) = boundManaColorCounts card
   in elsewhere /= 0 || framed + elsewhere /= CardSpec.surveyedWalk (Text.pack "Shares") boundManaColorAtoms card

boundManaColorAtoms :: Value.Value -> Int
boundManaColorAtoms = decodedAtoms "Shares" (\atom -> case atom of Filter.Type.Shares Trait.Color (Anchor.Bound _ slot) -> Foldable.elem slot [Binding.producedMana, Binding.paidMana]; _ -> False)

-- How many Filter.HeldByMatching atoms this card asks where `sourceFramed`
-- admits them, and how many elsewhere: the positions
-- Parun.Engine.SourceContext.framedWith fills Filter.Context's holderMatches in.
heldByMatchingCounts :: CardSpec.Surveyed -> (Int, Int)
heldByMatchingCounts card
  | CardSpec.surveyedAtoms (Text.pack "HeldByMatching") card == 0 = (0, 0)
  | otherwise =
      let atoms framing =
            Foldable.sum
              (fmap (\(_, f) -> jsonAtoms (Text.pack "HeldByMatching") (atomJson f)) (filter (\(position, _) -> framing position) (CardSpec.surveyedFilters card)))
       in (atoms sourceFramed, atoms (not . sourceFramed))

-- The atom asked outside `sourceFramed`, or the traversal and the codec
-- disagreeing about how many the card holds (hostOfSourceOffends' fence).
heldByMatchingOffends :: CardSpec.Surveyed -> Bool
heldByMatchingOffends card =
  let (framed, elsewhere) = heldByMatchingCounts card
   in elsewhere /= 0 || framed + elsewhere /= CardSpec.surveyedAtoms (Text.pack "HeldByMatching") card

-- How many Filter.TargetedBy atoms this card asks where `sourceFramed` admits
-- them, and how many elsewhere: the positions
-- Parun.Engine.SourceContext.framedWith fills Filter.Context's stackViews in.
targetedByCounts :: CardSpec.Surveyed -> (Int, Int)
targetedByCounts card
  | CardSpec.surveyedAtoms (Text.pack "TargetedBy") card == 0 = (0, 0)
  | otherwise =
      let atoms framing =
            Foldable.sum
              (fmap (\(_, f) -> jsonAtoms (Text.pack "TargetedBy") (atomJson f)) (filter (\(position, _) -> framing position) (CardSpec.surveyedFilters card)))
       in (atoms sourceFramed, atoms (not . sourceFramed))

-- heldByMatchingOffends for TargetedBy.
targetedByOffends :: CardSpec.Surveyed -> Bool
targetedByOffends card =
  let (framed, elsewhere) = targetedByCounts card
   in elsewhere /= 0 || framed + elsewhere /= CardSpec.surveyedAtoms (Text.pack "TargetedBy") card

-- How many Holder.Putter atoms (putterAtoms) this
-- card asks in an EntryR's own `matching`, and how many elsewhere. Only the
-- CR 614.1c entry loop records a putter (Scratch.enteringPutters), so the atom
-- anywhere else answers False.
putterCounts :: CardSpec.Surveyed -> (Int, Int)
putterCounts card
  | CardSpec.surveyedAtoms (Text.pack "Putter") card == 0 = (0, 0)
  | otherwise =
      let atoms = putterAtoms . atomJson
          matchingOf replacement = case replacement of
            ReplacementEffect.EntryR (EntryR.MkEntryR matching _) -> atoms matching
            _ -> 0
          matched = Foldable.sum (fmap matchingOf (CardSpec.surveyedReplacementEffects card))
       in (matched, putterAtoms (CardSpec.surveyedEncoding card) - matched)

putterAtoms :: Value.Value -> Int
putterAtoms value =
  decodedAtoms "HeldBy" (\atom -> case atom of Filter.Type.HeldBy Holder.Putter _ -> True; _ -> False) value
    + decodedAtoms "HeldByMatching" (\atom -> case atom of Filter.Type.HeldByMatching Holder.Putter _ -> True; _ -> False) value
    + decodedAtoms "FromPerspective" (\atom -> case atom of Filter.Type.FromPerspective (FilterPerspective.OfHolder Holder.Putter) _ -> True; _ -> False) value
    + decodedAtoms "IsAttackingBattle" (\atom -> case atom of Filter.Type.IsAttackingBattle Holder.Putter _ -> True; _ -> False) value

-- How many atoms aimed at a quantity's object an encoding carries:
-- Filter.IsEvaluated by tag, and Filter.Shares and Filter.IsAttachedTo at the
-- Evaluated anchor.
evaluatedAtoms :: Value.Value -> Int
evaluatedAtoms value =
  jsonAtoms (Text.pack "IsEvaluated") value
    + decodedAtoms "Shares" (\atom -> case atom of Filter.Type.Shares _ Anchor.Evaluated -> True; _ -> False) value
    + decodedAtoms "IsAttachedTo" (== Filter.Type.IsAttachedTo Anchor.Evaluated) value

-- How many Filter.Shares, Filter.IsAttachedTo, Filter.IsPairedWith,
-- Filter.IsBlockPartnerOf and anchored Filter.HasChosenColor atoms in an encoding pair an anchor with a reading
-- Parun.Engine.Filter has none for -- sharesAnchored's Nothing (at Color, for
-- HasChosenColor), attachedAnchored's and objectAnchored's, which
-- Filter.matches answers False -- and how many it carries in all.
unreadAnchorCounts :: Value.Value -> (Int, Int)
unreadAnchorCounts value =
  let unread atom = case atom of
        Filter.Type.Shares trait anchor -> Maybe.isNothing (Filter.sharesAnchored trait anchor)
        Filter.Type.IsAttachedTo anchor -> Maybe.isNothing (Filter.attachedAnchored anchor)
        Filter.Type.IsPairedWith anchor -> Maybe.isNothing (Filter.objectAnchored anchor)
        Filter.Type.IsBlockPartnerOf anchor _ -> Maybe.isNothing (Filter.objectAnchored anchor)
        Filter.Type.HasChosenColor anchor -> Foldable.any (Maybe.isNothing . Filter.sharesAnchored Trait.Color) anchor
        _ -> False
      anchoredChoice wanted atom = case atom of
        Filter.Type.HasChosenColor (Just _) -> wanted atom
        _ -> False
      count wanted = decodedAtoms "Shares" wanted value + decodedAtoms "IsAttachedTo" wanted value + decodedAtoms "IsPairedWith" wanted value + decodedAtoms "IsBlockPartnerOf" wanted value + decodedAtoms "HasChosenColor" (anchoredChoice wanted) value
   in (count unread, count (const True))

-- How many of those atoms this card carries in a Count's filter, a damage
-- tally's, a damage pattern's recipient or a static keyword grant's quality
-- grantedEvaluated admits, and how many its encoding carries in all.
evaluatedCounts :: CardSpec.Surveyed -> (Int, Int)
evaluatedCounts card
  | Foldable.all (\tag -> CardSpec.surveyedAtoms (Text.pack tag) card == 0) ["IsEvaluated", "Evaluated"] = (0, 0)
  | otherwise =
      let encoded = CardSpec.surveyedEncoding card
       in ( Foldable.sum (fmap (evaluatedAtoms . atomJson . Count.Type.filter) (CardSpec.cardCounts (CardSpec.surveyedFace card))) + damageSourceAtoms encoded + damageRecipientAtoms encoded + grantedEvaluated card,
            evaluatedAtoms encoded
          )

-- How many evaluated-object atoms sit in a Quantity.DamageDealtThisTurn's
-- source filter (Parun.Types.ObjectDamage.by), counted off the encoding as
-- triggerConditionAtoms counts its own.
damageSourceAtoms :: Value.Value -> Int
damageSourceAtoms value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        named k = fmap Pair.value (filter (\p -> String.unwrap (Pair.name p) == Text.pack k) pairs)
        tally =
          not
            ( Foldable.null
                ( do
                    Value.String t <- named "type"
                    Monad.guard (String.unwrap t == Text.pack "DamageDealtThisTurn")
                    pure t
                )
            )
        own =
          if tally
            then
              Foldable.sum
                ( do
                    Value.Object v <- named "value"
                    by <- fmap Pair.value (filter (\q -> String.unwrap (Pair.name q) == Text.pack "by") (Object.unwrap v))
                    pure (evaluatedAtoms by)
                )
            else 0
     in own + Foldable.sum (fmap (damageSourceAtoms . Pair.value) pairs)
  Value.Array a -> Foldable.sum (fmap damageSourceAtoms (Array.unwrap a))
  Value.String _ -> 0
  Value.Null _ -> 0
  Value.Number _ -> 0
  Value.Boolean _ -> 0

-- How many evaluated-object atoms sit in a damage pattern's recipient filter
-- (Parun.Types.DamagePattern's `whatRecipient`, and each effect's field of that
-- name the engine installs as one), where the damage's source is the evaluated
-- object.
damageRecipientAtoms :: Value.Value -> Int
damageRecipientAtoms value = case value of
  Value.Object o ->
    Foldable.sum (fmap (\p -> if String.unwrap (Pair.name p) == Text.pack "whatRecipient" then evaluatedAtoms (Pair.value p) else damageRecipientAtoms (Pair.value p)) (Object.unwrap o))
  Value.Array a -> Foldable.sum (fmap damageRecipientAtoms (Array.unwrap a))
  Value.String _ -> 0
  Value.Null _ -> 0
  Value.Number _ -> 0
  Value.Boolean _ -> 0

-- Filter.Context.evaluated and evaluatedView are filled by
-- Parun.Engine.Quantity's Count and DamageDealtThisTurn arms and
-- Parun.Engine.Replacement.matchesDamageRecipient and by nothing else, so the
-- atoms anywhere but a Count's filter, a damage tally's source filter, a damage
-- pattern's recipient or the grant Parun.Engine.Projection bakes are a silent
-- False. An atom the codec finds and those do not is the offence -- misplaced,
-- or in a blind spot of a traversal.
evaluatedOffends :: CardSpec.Surveyed -> Bool
evaluatedOffends card =
  let (inCounts, total) = evaluatedCounts card
   in inCounts /= total

-- The evaluated-object atoms in the static keyword grants' qualities
-- grantedShared admits: the bare Shares Color Evaluated alone, the one atom
-- Parun.Engine.Projection answers with the receiver. A group filter's atoms
-- stay offences, since the bake matches the group with Filter.matches, where
-- Filter.Context.evaluated is Nothing.
grantedEvaluated :: CardSpec.Surveyed -> Int
grantedEvaluated = Foldable.sum . fmap (evaluatedAtoms . atomJson) . grantedReceiverShared . CardSpec.surveyedFace

-- The qualities grantedShared admits that are the bare Shares Color Evaluated.
grantedReceiverShared :: Face.Face Card.Type.Card -> [Filter.Type.Filter Keyword.Keyword]
grantedReceiverShared = filter (\quality -> case quality of Filter.Type.Shares Trait.Color Anchor.Evaluated -> True; _ -> False) . grantedShared

-- Any anchored atom Parun.Engine.Filter has no reading for.
unreadAnchorOffends :: CardSpec.Surveyed -> Bool
unreadAnchorOffends card = fst (surveyedUnreadAnchors card) /= 0

-- unreadAnchorCounts over a face's encoding, skipped where it writes none of
-- the atoms counted.
surveyedUnreadAnchors :: CardSpec.Surveyed -> (Int, Int)
surveyedUnreadAnchors card
  | Foldable.all (\tag -> CardSpec.surveyedAtoms (Text.pack tag) card == 0) ["Shares", "IsAttachedTo", "IsPairedWith", "IsBlockPartnerOf", "HasChosenColor"] = (0, 0)
  | otherwise = unreadAnchorCounts (CardSpec.surveyedEncoding card)

-- Earnest Fellowship granting Empty-Shrine Kannushi's quality instead, its
-- group the filter given.
groupedFellowship :: Printing.Printing -> Filter.Type.Filter Keyword.Keyword -> Face.Face Card.Type.Card
groupedFellowship fellowship group =
  let quality = Filter.Type.Shares Trait.Color (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate group)
      grant ability = ability {StaticAbility.modifications = pure (Modification.GainKeyword (Keyword.Protection (Protection.MkProtection quality Nothing)))}
      face = S.combinedFace fellowship
   in face {Face.staticAbilities = fmap grant (Face.staticAbilities face)}

-- Earnest Fellowship with its granted quality printed as its own keyword
-- instead, read in the OTHER object's frame.
printedFellowship :: Printing.Printing -> Face.Face Card.Type.Card
printedFellowship fellowship =
  (S.combinedFace fellowship)
    { Face.staticAbilities = [],
      Face.keywords = Map.singleton (Keyword.Protection (Protection.MkProtection (Filter.Type.Shares Trait.Color Anchor.Evaluated) Nothing)) 1
    }

-- The CR 115.10a bound-object tag, spelled once.
isBoundTag :: Text.Text
isBoundTag = Text.pack "IsBound"

-- How many CR 115.10a bound-object atoms this card carries in a position with
-- no resolution behind it -- a WISH's filter or CR 201.4a's naming restriction,
-- which share OutsideTheGameFramed; a KEYWORD's own; a COST paid with no
-- announcement behind it; or the target slot of an ability rule 702 mints --
-- and how many anywhere else. The FIRST number is the offence here, the sibling
-- position lints turned around.
isBoundCounts :: CardSpec.Surveyed -> (Int, Int)
isBoundCounts card
  | CardSpec.surveyedAtoms isBoundTag card == 0 = (0, 0)
  | otherwise =
      let total wanted = Foldable.sum (fmap (\(_, f) -> filterAtoms isBoundTag f) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.OutsideTheGameFramed, CardSpec.KeywordFramed, CardSpec.SlotlessCostFramed, CardSpec.MintedTargetSlot] == wanted) (CardSpec.surveyedFilters card)))
       in (total True, total False)

-- CR 400.11c's candidates are cards outside the game, which no slot of the
-- resolution names, and Parun.Engine.Projection.View.viewOfCard fills no
-- `identity` for Filter.IsBound to compare. The atom in a wish's filter is
-- therefore a silent False, as it is in CR 201.4a's naming restriction, matched
-- through the same view (Parun.Interpreter.legalCardName). This makes it loud.
--
-- Two offences under one name, for hostOfSourceOffends' two reasons turned
-- around, the second a REGRESSION FENCE for framedNameOffends' reason.
--
-- Only IsBound, of the atoms that read a Context's slots: Shares Name Bound is
-- fenced by its own lint, IsControllerOfBound is False wherever
-- Parun.Engine.Filter.matches reaches it, and HeldByBound is False of a card
-- with no controller (CR 108.4).
isBoundOffends :: CardSpec.Surveyed -> Bool
isBoundOffends card =
  let (wished, elsewhere) = isBoundCounts card
   in wished /= 0 || wished + elsewhere /= CardSpec.surveyedAtoms isBoundTag card

-- The CR 601.2b per-keyword tally's codec tag, spelled once.
timesPaidTag :: Text.Text
timesPaidTag = Text.pack "TimesPaid"

-- Every designator a Quantity.TimesPaid carries in an ENCODED face, as the
-- codec wrote it. Read off the encoding because this module's Quantity
-- traversals answer in Counts and Filters, neither of which can carry a
-- Keyword.
--
-- Only an object whose "type" is the tag contributes the "value" beside it
-- (Parun.JsonCodec.Common's Arm.payload).
timesPaidDesignators :: Value.Value -> [Value.Value]
timesPaidDesignators value = case value of
  Value.Array a -> Foldable.concatMap timesPaidDesignators (Array.unwrap a)
  Value.Object o -> taggedValues timesPaidTag value <> Foldable.concatMap (timesPaidDesignators . Pair.value) (Object.unwrap o)
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- The keywords those designators name whole, under their OfKeyword arm.
timesPaidKeywords :: Value.Value -> [Value.Value]
timesPaidKeywords = Foldable.concatMap (taggedValues (Text.pack "OfKeyword")) . timesPaidDesignators

-- The "value" of an object whose "type" is that tag, or nothing.
taggedValues :: Text.Text -> Value.Value -> [Value.Value]
taggedValues tag value = case value of
  Value.Object o ->
    let pairs = Object.unwrap o
        keyed k = fmap Pair.value (filter (\pair -> String.unwrap (Pair.name pair) == Text.pack k) pairs)
        tagged = Maybe.mapMaybe (\v -> case v of Value.String t | String.unwrap t == tag -> Just (); _ -> Nothing) (keyed "type")
     in if Foldable.null tagged then [] else keyed "value"
  Value.Array _ -> []
  Value.String _ -> []
  Value.Null _ -> []
  Value.Boolean _ -> []
  Value.Number _ -> []

-- CR 601.2b / 702.33c: Parun.Engine.Quantity joins TimesPaid's Keyword to
-- Parun.Engine.Cast's tally by structural equality, and that tally is keyed by
-- the face's own keywords (Parun.Engine.Keyword.optionalCosts) -- so a keyword
-- this face never prints, or the same symbols in another order, reads 0 for the
-- life of the game with nothing red. This makes it loud.
--
-- Compared as ENCODINGS rather than as Keywords; the codec is injective, so
-- that agrees with the Eq the engine joins on.
--
-- Stated about the PRINTED keywords: no TimesPaid names a granted one. A
-- Printed designator offends on a face printing no keyword it links to (CR
-- 607.2i, 702.33e).
timesPaidOffends :: CardSpec.Surveyed -> Bool
timesPaidOffends surveyed =
  let card = CardSpec.surveyedFace surveyed
      encoded = CardSpec.surveyedEncoding surveyed
      printed = fmap (Codec.encode Keyword.Codec.codec) (Keyword.Engine.optionalCosts (Face.keywordSet card))
      designator = Codec.encode (KeywordDesignator.Codec.codec Keyword.Codec.codec)
      linked = do
        keyword <- Foldable.toList (Face.keywordSet card)
        Just family <- [Keyword.Engine.familyOf keyword]
        Monad.guard (Keyword.Engine.designates (KeywordDesignator.Printed (Just family)) keyword)
        pure (designator (KeywordDesignator.Printed (Just family)))
      isPrinted = not . Foldable.null . taggedValues (Text.pack "Printed")
   in CardSpec.surveyedAtoms timesPaidTag surveyed /= 0
        && (Foldable.any (\x -> Foldable.notElem x printed) (timesPaidKeywords encoded) || Foldable.any (\x -> Foldable.notElem x linked) (filter isPrinted (timesPaidDesignators encoded)))

-- Three things a TriggerCondition.AnyOf may not contain, at any depth.
--
-- A CR 603.8 STATE trigger, because the two kinds of condition are gathered by
-- different scans: Parun.Engine.Event.Trigger.stateTriggers walks the
-- battlefield, Event.matchesTrigger the event log. An ability that was both
-- would be gathered by stateTriggers whenever any clause held, and CR 603.8's
-- "not again until the ability has left the stack" would then hold back the
-- EVENT clauses too. Nothing else in the tree catches this.
--
-- A NESTED AnyOf, because a flat list says everything a nested one could.
--
-- And a CausedBy around a state trigger: it narrows an event to one an effect
-- caused (CR 609.1), and a CR 603.8 state has no event. Unprinted, so
-- Parun.Engine.Event.Binding.stateBindingSlots reads `became` off a bare
-- StateIs alone. Nor one narrowed to the causer's controller over a condition
-- that names no player (CausedBy.toController), which nothing could satisfy.
anyOfOffends :: TriggerCondition.TriggerCondition -> Bool
anyOfOffends condition =
  let inside c = case c of
        TriggerCondition.StateIs _ -> True
        TriggerCondition.AnyOf _ -> True
        _ -> False
   in case condition of
        TriggerCondition.AnyOf conditions -> Foldable.any inside conditions || Foldable.any anyOfOffends conditions
        TriggerCondition.CausedBy narrowed -> case CausedBy.condition narrowed of
          TriggerCondition.StateIs _ -> True
          wrapped -> (CausedBy.toController narrowed && Set.notMember Binding.triggerPlayer (Event.Binding.eventBindingSlots wrapped)) || anyOfOffends wrapped
        _ -> False

-- | A position lint's accepting side: each author's atoms, as many as named,
-- all sit in admitted positions, and they are the pool's only ones. The
-- table is what a new author extends; no total is pinned beside it.
--
-- Summed over every face rather than read off the combined one, whose spell is
-- a split card's left half's alone: Consume's edict is the right half's.
assertAuthors ::
  (Stack.HasCallStack) =>
  Spec.Spec IO n ->
  Registry.Registry IO ->
  [(Printing.Printing, [CardSpec.Surveyed])] ->
  String ->
  (CardSpec.Surveyed -> (Int, Int)) ->
  [(String, Int)] ->
  IO ()
assertAuthors s registry pool label counts authors = do
  let facesCount faces = Foldable.foldl' (\(a, b) (c, d) -> (a + c, b + d)) (0, 0) (fmap counts faces)
      authored = facesCount . fmap CardSpec.survey . Foldable.toList . Card.Type.faces . Printing.card
      filed = Registry.filedAs . Printing.card
      -- Bound once: `counts` over the pool is what this costs.
      tallies = fmap (\(p, faces) -> (p, uncurry (+) (facesCount faces))) pool
  printings <- traverse (S.printingOf s registry . fst) authors
  Spec.assertEqWith s label (zip (fmap fst authors) (fmap authored printings)) (fmap (\(name, n) -> (name, (n, 0))) authors)
  -- Named before the total, so a new author's failure says which card to list.
  let listed = Set.fromList (fmap filed printings)
  Spec.assertEqWith
    s
    "and they are the pool's only ones: unlisted authors"
    (fmap (\(p, _) -> filed p) (filter (\(p, n) -> n > 0 && Set.notMember (filed p) listed) tallies))
    []
  Spec.assertEqWith s "and they are the pool's only ones" (Foldable.sum (fmap snd tallies)) (Foldable.sum (fmap snd authors))

-- Every ProductionTag payload under that key in a card's encoding, by
-- Parun.Codec.ProductionTag's keyed spelling: the one-key object
-- {"Supertype": ...}, {"Subtype": ...} or {"CardType": ...}, which no other
-- codec a card reaches writes.
productionTagPayloads :: String -> CardSpec.Surveyed -> [Value.Value]
productionTagPayloads key =
  let go value = case value of
        Value.Object o -> case Object.unwrap o of
          [p] | String.unwrap (Pair.name p) == Text.pack key -> [Pair.value p]
          ps -> Foldable.concatMap (go . Pair.value) ps
        Value.Array a -> Foldable.concatMap go (Array.unwrap a)
        Value.String _ -> []
        Value.Null _ -> []
        Value.Boolean _ -> []
        Value.Number _ -> []
   in go . CardSpec.surveyedEncoding

-- Whether a face writes {L} or {Z}, or asks about mana such a source made.
asksQuality :: SourceQuality.SourceQuality -> CardSpec.Surveyed -> Bool
asksQuality quality face =
  let needles =
        [ Codec.encode ManaSymbol.Codec.codec (ManaSymbol.FromSource quality),
          Codec.encode ProductionTag.Codec.codec (Production.qualityTag quality)
        ]
   in Foldable.any (\needle -> occurrences needle (CardSpec.surveyedEncoding face) > 0) needles

-- A face naming ManaSpecification.ProducedBy or NoMana anywhere but a spend rule
-- on casting it: an alternative cost's, its own CastingRestriction.SpendOnly or
-- a casting permission's (CastFromZone.spendOnly).
castOnlySpendRuleOffends :: Face.Face Card.Type.Card -> Bool
castOnlySpendRuleOffends face =
  let tagged name = Pair.MkPair (String.MkString (Text.pack "type")) (Value.String (String.MkString (Text.pack name)))
      castOnly = [tagged "ProducedBy", tagged "NoMana"]
      go value = case value of
        Value.Object o -> Foldable.any (\pair -> Foldable.elem pair castOnly) (Object.unwrap o) || Foldable.any (go . Pair.value) (Object.unwrap o)
        Value.Array a -> Foldable.any go (Array.unwrap a)
        Value.String _ -> False
        Value.Null _ -> False
        Value.Boolean _ -> False
        Value.Number _ -> False
      spendRule restriction = case restriction of
        CastingRestriction.SpendOnly _ -> True
        _ -> False
      unruled ability = case PlayerStaticAbility.effect ability of
        PlayerEffect.CastFrom grant -> ability {PlayerStaticAbility.effect = PlayerEffect.CastFrom grant {CastFromZone.spendOnly = Nothing}}
        _ -> ability
   in go (CardSpec.encodeFace face {Face.playerAbilities = fmap unruled (Face.playerAbilities face), Face.castingCosts = (Face.castingCosts face) {CastingCosts.alternativeCosts = []}, Face.castingRestrictions = filter (not . spendRule) (Face.castingRestrictions face)})

-- A face asking about mana from a supertype, subtype or card type
-- Parun.Engine.Production.productionTagsGiven never stamps, which would answer 0
-- however the spell was paid for.
untaggedTagOffends :: CardSpec.Surveyed -> Bool
untaggedTagOffends face =
  let stampedSupertypes = fmap (Codec.encode Supertype.Codec.codec) (Set.toList Production.taggedSupertypes)
      stampedSubtypes = fmap (Codec.encode Subtype.Codec.codec) (Set.toList Production.taggedSubtypes)
      stampedCardTypes = fmap (Codec.encode CardType.Codec.codec) (Set.toList Production.taggedCardTypes)
   in Foldable.any (\x -> Foldable.notElem x stampedSupertypes) (productionTagPayloads "Supertype" face)
        || Foldable.any (\x -> Foldable.notElem x stampedSubtypes) (productionTagPayloads "Subtype" face)
        || Foldable.any (\x -> Foldable.notElem x stampedCardTypes) (productionTagPayloads "CardType" face)

-- How many Filter.IsFaceDown atoms an encoding asks of an object that may have
-- left a zone other than the battlefield, read off its CR 608.2h record
-- (Count.lastKnownView). A Count's payload and a Parun.Types.KeywordTally both
-- encode as an untagged {scope, filter}, so one arm reads both. The OverBound
-- arm also refuses a battlefield departure and a live arrival, the safe
-- direction.
departedFaceDownReads :: Value.Value -> Int
departedFaceDownReads value =
  let tagged tag o = Foldable.elem (Pair.MkPair (String.MkString (Text.pack "type")) (Value.String (String.MkString (Text.pack tag)))) (Object.unwrap o)
      faceDown = occurrences (atomJson Filter.Type.IsFaceDown) . atomJson
      untagged o = Foldable.notElem (String.MkString (Text.pack "type")) (fmap Pair.name (Object.unwrap o))
      here = case value of
        Value.Object o
          | tagged "LeavesZone" o -> either (const 0) leavesReads (Codec.decode TriggerCondition.Codec.codec value)
          | untagged o -> either (const 0) tallyReads (Codec.decode (KeywordTally.Codec.codec Keyword.Codec.codec) value)
        _ -> 0
      tallyReads tally
        | readsDeparture (KeywordTally.scope tally) = faceDown (KeywordTally.filter tally)
        | otherwise = 0
      readsDeparture scope = case scope of
        Scope.OverBound _ _ -> True
        Scope.InHistory (EventShape.MovedFrom zone) -> zone /= Zone.Battlefield
        Scope.InHistory (EventShape.MovedBetween moved) -> MovedBetween.from moved /= Zone.Battlefield
        _ -> False
      leavesReads condition = case condition of
        TriggerCondition.LeavesZone t | LeavesZoneTrigger.from t /= Zone.Battlefield -> case LeavesZoneTrigger.card t of
          ActingPermanent.Matching f -> faceDown f
          ActingPermanent.Self -> 0
        _ -> 0
   in here + case value of
        Value.Array a -> Foldable.sum (fmap departedFaceDownReads (Array.unwrap a))
        Value.Object o -> Foldable.sum (fmap (departedFaceDownReads . Pair.value) (Object.unwrap o))
        Value.String _ -> 0
        Value.Null _ -> 0
        Value.Boolean _ -> 0
        Value.Number _ -> 0

-- Unprinted: how many IsAttacking, IsAttackingPlaneswalker and
-- IsAttackingBattle atoms an encoding asks of an EventShape.AttackerDeclared
-- look-back's member, whose view (Count.snapshotView) answers for the attack
-- declared only the player attacked. A Count's payload and a
-- Parun.Types.KeywordTally both encode as an untagged {scope, filter}
-- (departedFaceDownReads).
attackLookBackMisreads :: Value.Value -> Int
attackLookBackMisreads value =
  let here = case value of
        Value.Object o | Foldable.notElem (String.MkString (Text.pack "type")) (fmap Pair.name (Object.unwrap o)) -> either (const 0) misreads (Codec.decode (KeywordTally.Codec.codec Keyword.Codec.codec) value)
        _ -> 0
      misreads tally = case KeywordTally.scope tally of
        Scope.InHistory (EventShape.AttackerDeclared _) -> Foldable.sum (fmap (\tag -> jsonAtoms (Text.pack tag) (atomJson (KeywordTally.filter tally))) ["IsAttacking", "IsAttackingPlaneswalker", "IsAttackingBattle"])
        _ -> 0
   in here + case value of
        Value.Array a -> Foldable.sum (fmap attackLookBackMisreads (Array.unwrap a))
        Value.Object o -> Foldable.sum (fmap (attackLookBackMisreads . Pair.value) (Object.unwrap o))
        Value.String _ -> 0
        Value.Null _ -> 0
        Value.Boolean _ -> 0
        Value.Number _ -> 0

filterPositionLintSpec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> Registry.Registry IO -> [(FilePath, Either Text.Text Card.Type.Card)] -> [(Printing.Printing, [CardSpec.Surveyed])] -> n ()
filterPositionLintSpec s registry corpus pool = Spec.describe s "Lint" $ do
  -- CR 603.2's event triggers and CR 603.8's state triggers are gathered by two
  -- different scans, so one ability may not be both; see anyOfOffends. The
  -- non-vacuity assertion is there because a pool with no AnyOf would pass
  -- unexamined.
  Spec.it s "CR 603.2 no AnyOf mixes in a state trigger or nests another AnyOf, and no CausedBy wraps a state trigger or asks after a player its condition lacks" $ do
    ps <- S.allPrintings s corpus
    let conditions c = fmap TriggeredAbility.condition (Face.triggeredAbilities c)
        isAnyOf c = case c of TriggerCondition.AnyOf _ -> True; _ -> False
        offenders = filter (CardSpec.anyFace (Foldable.any anyOfOffends . conditions) . Printing.card) ps
    Spec.assertBool
      s
      (Foldable.any (CardSpec.anyFace (Foldable.any isAnyOf . conditions) . Printing.card) ps)
      "the pool has a card with an AnyOf condition to lint"
    Spec.assertEqWith s "every AnyOf holds only event triggers, flat" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 301.5a: Parun.Engine.Event.Match.leaves reads a leaving permanent's
  -- looked-back IsHostOfSource as a creature, which a Fortification's host or a
  -- wider Aura's need not be (CR 301.6, 303.4b). Accepted: Unscythe, Killer of
  -- Kings, and Vampiric Embrace.
  Spec.it s "CR 301.5a / 303.4b no card asks IsHostOfSource of a leaving permanent unless its host is a creature" $ do
    ps <- S.allPrintings s corpus
    let offenders = filter (CardSpec.anyFace leavesHostOffends . Printing.card) ps
    Spec.assertBool s (Foldable.any (CardSpec.anyFace leavesAsksHost . Printing.card) ps) "the pool has a card asking after a leaving permanent's host to lint"
    Spec.assertEqWith s "every such card is an Equipment or an Aura that enchants creatures" (fmap (S.nameOf . Printing.card) offenders) []
    -- The lint's own proof: the same trigger on an Aura, by what it enchants.
    scythe <- S.printingOf s registry "Unscythe, Killer of Kings"
    let face = S.combinedFace scythe
        aura pool_ = face {Face.typeLine = (Face.typeLine face) {TypeLine.subtypes = [Subtype.Listed ListedSubtype.Aura]}, Face.enchant = [TargetSlot.required pool_ Nothing]}
    Spec.assertBool s (not (leavesHostOffends face)) "the control: the Equipment is accepted"
    Spec.assertBool s (not (leavesHostOffends (aura Pool.Creatures))) "the same trigger on an Aura that enchants a creature is accepted"
    Spec.assertBool s (leavesHostOffends (aura Pool.Permanents)) "the same trigger on an Aura that enchants a permanent offends"
  -- The REJECTING direction, against hand-built offenders rather than card files,
  -- as the repeated-face-name lint above does it.
  Spec.it s "the lint itself catches a state trigger and a nested AnyOf inside an AnyOf, and a state trigger or a missing player inside a CausedBy" $ do
    let never = Condition.Type.Compares (Compares.MkCompares (Quantity.Type.Literal 0) Comparison.Exactly (Quantity.Type.Literal 1))
        fine = TriggerCondition.AnyOf [TriggerCondition.Enters EntersTrigger.defaultValue, TriggerCondition.RoomFullyUnlocked PlayerRelation.You]
    Spec.assertBool s (not (anyOfOffends fine)) "the control: two event triggers side by side are fine"
    Spec.assertBool s (anyOfOffends (TriggerCondition.AnyOf [TriggerCondition.Enters EntersTrigger.defaultValue, TriggerCondition.StateIs (StateTrigger.ofSelf never)])) "a CR 603.8 state trigger inside an AnyOf is rejected"
    Spec.assertBool s (anyOfOffends (TriggerCondition.AnyOf [fine])) "and so is a nested AnyOf"
    -- The recursion is what the nesting check buys: a state trigger one level
    -- down is caught too.
    Spec.assertBool s (anyOfOffends (TriggerCondition.AnyOf [TriggerCondition.AnyOf [TriggerCondition.StateIs (StateTrigger.ofSelf never)]])) "including a state trigger buried one level down"
    -- NOT an offence outside an AnyOf: a bare state trigger is how every CR 603.8
    -- card in the pool is written, and this lint must not reject those.
    Spec.assertBool s (not (anyOfOffends (TriggerCondition.StateIs (StateTrigger.ofSelf never)))) "a bare state trigger is left alone"
    -- CR 609.1: no event, so no cause, for a CR 603.8 state.
    let causing toController c = TriggerCondition.CausedBy CausedBy.MkCausedBy {CausedBy.controller = PlayerRelation.AnyPlayer, CausedBy.toController = toController, CausedBy.sourceKeyword = Nothing, CausedBy.sourceKind = Nothing, CausedBy.sourceFilter = Nothing, CausedBy.condition = c}
        causedBy = causing False
        shuffles = TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed PlayerAction.Shuffle PlayerRelation.AnyPlayer ()) TriggerFrequency.EveryTime ActedCards.Any)
    Spec.assertBool s (not (anyOfOffends (causing True shuffles))) "the control: an act names its player"
    Spec.assertBool s (anyOfOffends (causing True (TriggerCondition.RoomFullyUnlocked PlayerRelation.You))) "a condition naming no player is rejected under toController"
    Spec.assertBool s (not (anyOfOffends (causedBy (TriggerCondition.Enters EntersTrigger.defaultValue)))) "the control: a CausedBy around an event trigger is fine"
    Spec.assertBool s (anyOfOffends (causedBy (TriggerCondition.StateIs (StateTrigger.ofSelf never)))) "a CausedBy around a state trigger is rejected"
    Spec.assertBool s (anyOfOffends (TriggerCondition.AnyOf [TriggerCondition.Enters EntersTrigger.defaultValue, causedBy (TriggerCondition.StateIs (StateTrigger.ofSelf never))])) "and so is one inside an AnyOf"
  -- CR 603.8: a bystander state trigger's subject is card text like an Enters
  -- one's, so the Filter sweeps reach it.
  Spec.it s "a state trigger's watched subject is swept as card text" $ do
    let watched = Filter.Type.HasCardType CardType.Creature
    Spec.assertBool s (Foldable.elem watched (fmap snd (CardSpec.triggerConditionFilters (TriggerCondition.StateIs (StateTrigger.MkStateTrigger (ActingPermanent.Matching watched) (Condition.Type.All [])))))) "Bomb Squad's \"a creature\" is reached"
  Spec.it s "no mode declares a slot named enchant" $ do
    ps <- S.allPrintings s corpus
    let offends c = Foldable.any (Map.member Card.enchantSlot . Mode.targetSlots) (Modal.modes (Face.spell c))
        offenders = filter (CardSpec.anyFace offends . Printing.card) ps
    Spec.assertEqWith s "the enchant slot is never hand-declared" (fmap (S.nameOf . Printing.card) offenders) []
  -- CR 701.3a: "An Aura, Equipment, or Fortification can't be attached to an
  -- object or player it couldn't enchant, equip, or fortify, respectively." The
  -- atom that asks that question is answerable only where an attach frames the
  -- match, and vacuously False everywhere else. A RESOLUTION-TIME choice of
  -- host never writes it: Infectious Rage's "a creature at random this Aura can
  -- enchant" is EntryHost.Chosen, whose offer is already the Aura's own. See
  -- canHostSubjectOffends for the two offences this one predicate covers.
  Spec.it s "CR 701.3a no card asks CanHostSubject outside a position an attach frames" $ do
    let offenders = fmap fst (filter (Foldable.any canHostSubjectOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only where an attach frames it" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: the pool authors the atom, and the cards that do are ACCEPTED
    -- here rather than skipped -- at least one per framing opcode, so a
    -- cardFilters arm that forgot one would count its atom as zero and redden.
    assertAuthors
      s
      registry
      pool
      "each author's atoms are framed by an attach"
      canHostSubjectCounts
      [ ("Aura Graft", 1), -- its own attach
        ("Synthetic Aura Diffusion", 1), -- CR 303.4d's AttachTargetToEach
        ("Simic Guildmage", 1), -- the card's own CR 608.2d ruling
        ("Grifter's Blade", 1), -- a CR 614.1c entry replacement
        ("Glamer Spinners", 1), -- a group attach's destination
        ("Fumble", 1) -- a group attach, its 2018-06-08 ruling
      ]
    -- The traversal reaches a Filter position no effect, target slot or affected
    -- set would have led it to: CR 702.29e's typecycling predicate, on a real
    -- card. Its absence would not show up in the sweep above, because Ash Barrens
    -- does not author the atom -- only in this. KeywordFramed and not Unframed:
    -- the tag is applied by keywordFilters at the leaf, so a printed keyword's
    -- own filter carries it whatever field quoted the keyword.
    barrens <- S.printingOf s registry "Ash Barrens"
    Spec.assertBool
      s
      ( Foldable.elem
          (CardSpec.KeywordFramed, Filter.Type.And [Filter.Type.HasCardType CardType.Land, Filter.Type.HasSupertype (Supertype.Listed ListedSupertype.Basic)])
          (CardSpec.cardFilters (S.combinedFace barrens))
      )
      "CR 702.29e landcycling's filter is a position the sweep walks"
  -- CR 701.3a from the candidate's side: Filter.CanAttachToSubject is answerable
  -- only where the evaluator supplies the fixed host, which is a search's filter
  -- and nothing else. See canAttachToSubjectOffends for the two offences.
  Spec.it s "CR 701.3a no card asks CanAttachToSubject outside a search's filter" $ do
    let offenders = fmap fst (filter (Foldable.any canAttachToSubjectOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only in a search's filter" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: the pool authors the atom, and every card that does is
    -- ACCEPTED here rather than skipped -- three saying "it" of their own source
    -- and one saying "that creature" of a slot its trigger bound, which is the
    -- axis Parun.Types.Search.subject carries and this lint is blind to.
    assertAuthors
      s
      registry
      pool
      "each author's atom is framed by its own search"
      canAttachToSubjectCounts
      [ ("Auratouched Mage", 1),
        ("Sovereigns of Lost Alara", 1),
        -- A graveyard and a hand, not a library.
        ("Bruna, Light of Alabaster", 1),
        ("Stormkeld Curator", 1)
      ]
    -- The unframed side has room to spare, so a Framing that had stopped marking
    -- searches would fail here rather than pass the sweep above by iterating over
    -- nothing.
    let positions = Foldable.concatMap CardSpec.surveyedFilters (Foldable.concatMap snd pool)
    Spec.assertBool s (Foldable.length (filter ((== CardSpec.SearchFramed) . fst) positions) > 5) "the pool gives the accepted side search filters to be about"
  -- CR 608.2d's could-enter: answerable only in a RepeatIf's condition and a
  -- ChosenCardFromAmong's own filter, whose views Common.asEntrant fills.
  Spec.it s "CR 608.2d no card asks CanEnterBattlefield outside a RepeatIf's condition or a pick from among cards" $ do
    let offenders = fmap fst (filter (Foldable.any canEnterBattlefieldOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only in a RepeatIf's condition or a pick from among cards" (fmap (S.nameOf . Printing.card) offenders) []
    assertAuthors s registry pool "each author's atoms sit in its RepeatIf's condition and its pick" canEnterBattlefieldCounts [("Thieves' Auction", 2)]
    -- The lint's own proof: the same atom in a static restriction's affected set.
    auction <- S.printingOf s registry "Thieves' Auction"
    let face = S.combinedFace auction
        restricted = face {Face.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put (Affected.Matching Filter.Type.CanEnterBattlefield) Nothing]}
    Spec.assertBool s (canEnterBattlefieldOffends (CardSpec.survey restricted)) "the atom in an affected set offends"
    Spec.assertEqWith s "counted outside the admitted position" (canEnterBattlefieldCounts (CardSpec.survey restricted)) (2, 1)
  -- CR 115.1's "could target": answerable only in an intervening "if" or an
  -- effect's ref, whose contexts framedByRetargets fills. See couldBeTargetedByOffends for the two
  -- offences.
  Spec.it s "CR 603.4 no card asks CouldBeTargetedBy outside an intervening if or an effect's ref" $ do
    let offenders = fmap fst (filter (Foldable.any couldBeTargetedByOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only in an intervening if or an effect's ref" (fmap (S.nameOf . Printing.card) offenders) []
    assertAuthors s registry pool "each author's atoms are framed by its intervening if and its ref" couldBeTargetedByCounts [("Beamsplitter Mage", 2), ("Exterminator Magmarch", 2), ("Feather, Radiant Arbiter", 1)]
    -- The lint's own proof: the same atom in a static restriction's affected set.
    mage <- S.printingOf s registry "Beamsplitter Mage"
    let face = S.combinedFace mage
        restricted = face {Face.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put (Affected.Matching (Filter.Type.CouldBeTargetedBy (SlotName.MkSlotName (Text.pack "thatSpell")))) Nothing]}
    Spec.assertBool s (couldBeTargetedByOffends (CardSpec.survey restricted)) "the atom in an affected set offends"
    Spec.assertEqWith s "counted outside the admitted position" (couldBeTargetedByCounts (CardSpec.survey restricted)) (2, 1)
  Spec.it s "CR 106.7 no card asks CouldProduceTypeOf outside a target slot, an effect's ref or a spell's own cost reduction" $ do
    let offenders = fmap fst (filter (Foldable.any couldProduceTypeOfOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only where the context answers it" (fmap (S.nameOf . Printing.card) offenders) []
    -- One author per admitted position: Break the Ice's slot and its overloaded
    -- ref, Mana Web's ref, Obsidian Charmaw's count.
    assertAuthors s registry pool "each author's atoms are framed" couldProduceTypeOfCounts [("Break the Ice", 2), ("Mana Web", 1), ("Obsidian Charmaw", 1)]
    -- The lint's own proof: the same atom in a static restriction's affected set.
    web <- S.printingOf s registry "Mana Web"
    let face = S.combinedFace web
        restricted = face {Face.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put (Affected.Matching (Filter.Type.CouldProduceTypeOf (ProducedType.OfSlot (SlotName.MkSlotName (Text.pack "thatManaSource"))))) Nothing]}
    Spec.assertBool s (couldProduceTypeOfOffends (CardSpec.survey restricted)) "the atom in an affected set offends"
    Spec.assertEqWith s "counted outside the admitted position" (couldProduceTypeOfCounts (CardSpec.survey restricted)) (1, 1)
    -- And in the target test of a spell's reduction of its own cost.
    charmaw <- S.printingOf s registry "Obsidian Charmaw"
    let own = S.combinedFace charmaw
        colorless = Filter.Type.CouldProduceTypeOf (ProducedType.OfType ManaType.Colorless)
        aimed = own {Face.castingCosts = (Face.castingCosts own) {CastingCosts.costReductions = fmap (\reduction -> reduction {CostReduction.whichTargets = Just colorless}) (CastingCosts.costReductions (Face.castingCosts own))}}
    Spec.assertEqWith s "a reduction's target test is counted outside" (couldProduceTypeOfCounts (CardSpec.survey aimed)) (1, 1)
  -- CR 201.4's chosen name is CR 701.3a's atom in nearly the same frame:
  -- answerable only where the resolution's own context is built
  -- (Parun.Engine.Resolve.Slots.effectContext), and a silent False everywhere
  -- else. See hasChosenNameOffends for the two offences.
  Spec.it s "CR 201.4 no card asks HasChosenName outside an admitted position" $ do
    let offenders = fmap fst (filter (Foldable.any hasChosenNameOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only where the resolution overlays the chosen names" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: the pool authors the atom, and EVERY card that does is
    -- ACCEPTED here rather than skipped -- at least one per admitted position,
    -- so a framing that stopped marking any would redden.
    assertAuthors
      s
      registry
      pool
      "each author's atoms are framed where the resolution overlays the chosen names"
      hasChosenNameCounts
      [ ("Ancient Vendetta", 1), -- its own search
        ("Desperate Research", 1), -- its move of the revealed cards with the name
        ("Wood Sage", 1), -- its move of the revealed cards with the name
        ("Dementia Sliver", 1), -- its granted ability's condition
        ("Tunnel Vision", 5), -- its reveal, its two counts and its two moves
        ("Divining Witch", 3), -- its reveal, its move of the named card and its move of the rest
        ("Demonic Consultation", 3), -- Divining Witch's clauses, in a spell
        ("Brain Pry", 1), -- its discard's ObjectRef
        ("Day of the Moon", 3), -- each chapter's goad
        ("Cabal Therapy", 1), -- its discard's hand sweep
        ("Cabal Therapist", 1), -- Cabal Therapy's discard, in a reflexive ability
        ("Nebuchadnezzar", 1), -- its discard of the revealed cards with the name
        ("Isperia the Inscrutable", 1), -- its clause gate
        ("Denied!", 1), -- its clause gate, over the hand revealed
        ("Lost Legacy", 1), -- its own search
        ("Cranial Extraction", 1), -- Lost Legacy's search
        ("The Rise of Sozin", 1), -- its chapter II's search
        ("Predict", 1), -- its own mill tally
        ("Foreshadow", 1), -- its own mill tally, as Predict
        ("Liar's Pendulum", 1), -- its guess's proposition
        ("Lammastide Weave", 2), -- its own mill tally and its life gain's count
        ("Petra Sphinx", 1), -- the ObjectRef its move names
        ("Conundrum Sphinx", 1), -- the ObjectRef its move names
        ("Declaration of Naught", 1), -- its activated ability's target slot
        ("Null Chamber", 2), -- its printed player abilities
        ("Nevermore", 1), -- its printed player ability
        ("Meddling Mage", 1), -- its printed player ability
        ("Runed Halo", 1), -- its printed player ability
        ("Alhammarret, High Arbiter", 1), -- its printed player ability
        ("Council of the Absolute", 2), -- its printed player abilities
        ("Skyseer's Chariot", 1), -- its printed player ability
        ("Anointed Peacekeeper", 2), -- its printed player abilities
        ("Conjurer's Ban", 2), -- its stored player effects
        ("Academic Probation", 1), -- its stored player effect
        ("Failure", 1), -- its Comply half's stored player effect
        ("Cheering Fanatic", 1), -- its stored player effect
        ("Synthetic Name Ward", 1), -- its stored player effect
        ("Immediate Action", 1), -- its static ability's affected set
        ("Alpine Moon", 1), -- its static ability's affected set
        ("Vexing Arcanix", 3), -- its two moves' ObjectRefs and its damage clause's gate
        ("Booby Trap", 1), -- its trigger condition
        ("Echoing Boon", 1), -- its intervening "if"
        ("Adriana's Valor", 1), -- its trigger condition
        ("Assemble the Rank and Vile", 1), -- its static ability's affected set
        ("Brago's Favor", 1), -- its printed player ability
        ("Double Stroke", 1), -- its trigger condition
        ("Hired Heist", 1), -- its trigger condition
        ("Incendiary Dissent", 1), -- its static ability's affected set
        ("Iterative Analysis", 1), -- its trigger condition
        ("Muzzio's Preparations", 1), -- its replacement effect
        ("Natural Unity", 1), -- its static ability's affected set
        ("Secret Summoning", 2), -- its trigger condition and its own search
        ("Secrets of Paradise", 1), -- its static ability's affected set
        ("Unexpected Potential", 1), -- its printed player ability
        ("Summoner's Bond", 2), -- its trigger condition and its own search
        ("Spoils of the Vault", 3), -- its reveal's filter and its two moves' ObjectRefs
        ("Kai Winn, Faithless Leader", 2), -- its trigger condition's two disjuncts
        ("Silverquill Silencer", 1), -- its trigger condition
        ("The Clone Saga", 1), -- its delayed trigger's condition, read after the Saga is gone
        ("Medomai's Prophecy", 1), -- its delayed trigger's condition
        ("Pithing Needle", 1), -- its activation prohibition's affected set
        ("Phyrexian Revoker", 1), -- its activation prohibition's affected set
        ("Voidstone Gargoyle", 2), -- its printed player ability and its activation prohibition's affected set
        ("Petrified Hamlet", 2), -- its activation prohibition's and static ability's affected sets
        ("Sorcerous Spyglass", 1), -- its activation prohibition's affected set
        ("Disruptor Flute", 2), -- its printed player ability and its activation prohibition's affected set
        ("Stain the Mind", 1), -- its own search
        ("Memoricide", 1), -- its own search
        ("Infinite Obliteration", 1), -- its own search
        ("Slaughter Games", 1), -- its own search
        ("Thought Hemorrhage", 2), -- its damage's count and its own search
        ("Dispossess", 1), -- its own search
        ("Necromentia", 1), -- its own search
        ("Unmoored Ego", 1), -- its own search
        ("Sphinx Ambassador", 1), -- its move clause's gate
        ("Diviner's Lockbox", 1), -- its sacrifice clause's gate
        ("Magus of the Scroll", 1), -- its damage clause's gate
        ("Cursed Scroll", 1), -- its damage clause's gate
        ("Mindblaze", 1), -- its damage clause's gate
        ("Mise", 1), -- its draw clause's gate
        ("Tamiyo, Collector of Tales", 1), -- its +1's move from among the revealed cards
        ("The Stone Brain", 1), -- its own search, Ancient Vendetta's shape
        ("Curse of Silence", 2), -- Anointed Peacekeeper's tax and its trigger condition
        ("Gideon's Intervention", 2) -- its printed player ability and its damage row's source
      ]
  -- CR 702.16k's chosen player: answerable only where Keyword.withChosenPlayer
  -- bakes it, a bare quality granted by a static ability or a resolution, or
  -- the quality of a player's protection a resolution stores.
  Spec.it s "CR 702.16k no card asks OfChosenPlayer but as a granted bare protection quality" $ do
    let offends = (/= 0) . snd . ofChosenPlayerCounts
        offenders = fmap fst (filter (Foldable.any offends . snd) pool)
    Spec.assertEqWith s "the atom sits only in a granted keyword" (fmap (S.nameOf . Printing.card) offenders) []
    assertAuthors s registry pool "its author grants it" ofChosenPlayerCounts [("Guardian Archon", 2), ("True-Name Nemesis", 1)]
    -- The same atom printed as a keyword, or buried in a granted one, which
    -- nothing bakes.
    piker <- S.printingOf s registry "Goblin Piker"
    nemesis <- S.printingOf s registry "True-Name Nemesis"
    let protecting quality = Keyword.Protection Protection.MkProtection {Protection.quality = quality, Protection.spares = Nothing}
        printed = (S.combinedFace piker) {Face.keywords = Map.singleton (protecting Filter.Type.OfChosenPlayer) 1}
        bury m = case m of
          Modification.GainKeyword (Keyword.Protection _) -> Modification.GainKeyword (protecting (Filter.Type.And [Filter.Type.OfChosenPlayer]))
          other -> other
        buried = (S.combinedFace nemesis) {Face.staticAbilities = fmap (\a -> a {StaticAbility.modifications = fmap bury (StaticAbility.modifications a)}) (Face.staticAbilities (S.combinedFace nemesis))}
    Spec.assertEqWith s "a printed keyword offends" (ofChosenPlayerCounts (CardSpec.survey printed)) (0, 1)
    Spec.assertEqWith s "a buried granted quality offends" (ofChosenPlayerCounts (CardSpec.survey buried)) (0, 1)
  -- CR 123.6's carrier stickers: answerable only where a protection quality is
  -- read, and every one of those four positions takes its filter off a keyword.
  -- See carrierOffends for the two offences.
  Spec.it s "CR 123.6 no card asks NameStartsLikeCarrierSticker outside a keyword's own filter" $ do
    let offenders = fmap fst (filter (Foldable.any (carrierOffends nameStartsLikeCarrierStickerTag) . snd) pool)
    Spec.assertEqWith s "the atom sits only in a keyword's filter" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: the pool authors the atom, and the card that does is
    -- ACCEPTED here rather than skipped.
    assertAuthors s registry pool "its author's atom is framed by its own keyword" (carrierCounts nameStartsLikeCarrierStickerTag) [("Knight in _____ Armor", 1)]
  -- The hole that bucket had while every keyword payload was KeywordFramed. CR
  -- 702.6c's equip quality is a payload that is NOT read as a keyword: rule
  -- 702.6a's minted ability carries it into a target slot, which
  -- Parun.Engine.Target.slotContext answers with carrierStickers unfilled, so
  -- an equip quality asking CR 123.6's carrier stickers would have passed the lint
  -- above and then matched nothing. MintedTargetSlot is what makes it loud.
  Spec.it s "CR 123.6 an equip quality is not a protection quality" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    blade <- S.printingOf s registry "Dúnedain Blade"
    let base = S.combinedFace piker
        creatures = Filter.Type.HasCardType CardType.Creature
        -- Buried under both combinators, so a lint reading only the top of a
        -- Filter would miss it.
        equipping quality = Keyword.Equip (Equip.MkEquip (Cost.Type.MkCost (Just (ManaCost.MkManaCost [])) []) [] Nothing quality EquipTarget.Creature Nothing)
    let tag = nameStartsLikeCarrierStickerTag
        buried = Filter.Type.And [Filter.Type.Or [creatures, Filter.Type.NameStartsLikeCarrierSticker]]
        offending = base {Face.keywords = Map.singleton (equipping (Just buried)) 1}
        protecting = base {Face.keywords = Map.singleton (Keyword.Protection Protection.MkProtection {Protection.quality = buried, Protection.spares = Nothing}) 1}
    -- Ordered FIRST, and the assertion this framing exists for.
    Spec.assertBool s (carrierOffends tag (CardSpec.survey offending)) "the atom in an equip quality offends"
    Spec.assertEqWith s "counted outside the keyword bucket" (carrierCounts tag (CardSpec.survey offending)) (0, 1)
    -- The pair differing in exactly ONE thing: the same buried atom on the same
    -- face, moved into a quality rule 702.16 really does read off the keyword.
    Spec.assertBool s (not (carrierOffends tag (CardSpec.survey protecting))) "the same atom in a protection quality does not"
    Spec.assertEqWith s "counted inside it" (carrierCounts tag (CardSpec.survey protecting)) (1, 0)
    -- So the framing rejects the ATOM and not the position: the printed quality
    -- in the pool carries it and is accepted.
    Spec.assertBool s (not (carrierOffends nameStartsLikeCarrierStickerTag (CardSpec.survey (S.combinedFace blade)))) "Dúnedain Blade's own quality is accepted"
    Spec.assertEqWith
      s
      "and arrives framed as a minted target slot"
      (fmap fst (filter ((==) (Filter.Type.HasSubtype (Subtype.Listed ListedSubtype.Human)) . snd) (CardSpec.cardFilters (S.combinedFace blade))))
      [CardSpec.MintedTargetSlot]
    -- The other half of what that framing promises, one atom over: the minted
    -- ability announces nothing, so CR 115.10a's bound object is as unanswerable
    -- in an equip quality as in a keyword's own filter, and isBoundCounts puts
    -- the framing in its offending list for that.
    let slot = SlotName.MkSlotName (Text.pack "target")
        bound = Filter.Type.And [Filter.Type.Or [creatures, Filter.Type.IsBound slot]]
    Spec.assertBool s (isBoundOffends (CardSpec.survey (base {Face.keywords = Map.singleton (equipping (Just bound)) 1}))) "IsBound in an equip quality offends too"
    Spec.assertBool s (not (isBoundOffends (CardSpec.survey (base {Face.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put (Affected.Matching bound) Nothing]})))) "and the same atom at an unframed position does not"
  -- CR 701.23a: a search looks through a zone, so one naming none can find
  -- nothing. Nothing else catches an empty set. Search.zones is defaulted-absent
  -- to the library, so a card file has to write "zones": [] on purpose -- and the
  -- result decodes, resolves, finds nothing and shuffles nothing, which reads
  -- exactly like a search whose filter matched nothing.
  Spec.it s "CR 701.23a every search names at least one zone" $ do
    let offenders = fmap fst (filter (Foldable.any (Foldable.any Set.null . searchZoneSets) . snd) pool)
    Spec.assertEqWith s "no card's search names an empty zone set" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: the pool authors searches, and the one naming two zones is
    -- read here rather than skipped.
    moogle <- S.printingOf s registry "Delivery Moogle"
    Spec.assertEqWith
      s
      "Delivery Moogle's search names its library and its graveyard"
      (searchZoneSets (CardSpec.survey (S.combinedFace moogle)))
      [Set.fromList [Zone.Library, Zone.Graveyard]]
    Spec.assertBool s (Foldable.length (Foldable.concatMap searchZoneSets (Foldable.concatMap snd pool)) > 5) "and the pool gives the sweep other searches to be about"
  -- CR 709.4a's Filter.Shares Name, at Bound or AnyPermanent, is answerable
  -- only where Filter.Context.slotNames and battlefieldViews are filled, and a
  -- silent False everywhere else. See framedNameCounts for the positions
  -- admitted, which are narrower than the set that would answer, so this
  -- rejects in the safe direction only; framedNameOffends for the two offences;
  -- and Framing for why CR 303.4a's enchant slot is not one of the safe
  -- positions.
  Spec.it s "CR 709.4a no card asks a framed Shares Name outside a mode's target slot, a search filter, a hand sweep, a resolution's amount, an effect's object, a clause's if, a repeat's condition, a stored player effect, a discard cost, a cast trigger's spell, an enters trigger's permanent, a cast offer's restriction, an affected set, a static player effect or a static protection grant" $ do
    let offenders = fmap fst (filter (Foldable.any framedNameOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only in a target slot's, a search's, a hand sweep's, a resolution's amount's, an effect object's, a clause if's, a repeat condition's, a stored player effect's, a discard cost's, a cast trigger spell's, an enters trigger permanent's, a cast offer restriction's, an affected set's, a static player effect's or a static protection grant's filter" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous, the way the sibling sweeps would be alone: the pool authors the
    -- atom, and the cards that do are ACCEPTED here rather than skipped -- one in
    -- each admitted position, so no member of the set is unwitnessed.
    assertAuthors
      s
      registry
      pool
      "each author's atom is in an admitted position"
      framedNameCounts
      [ ("Exterminator Magmarch", 2), -- its intervening if's count and its loop's ref
        ("Xantcha, Contains Multitudes", 4), -- its four ObjectRefs, against the name its choice bound
        ("Diviner of Fates", 1), -- its seek's ObjectRef, CardType against its discarded cards
        ("Circadian Struggle", 1), -- its seek's ObjectRef, Color at AnyPermanent
        ("Harness the Storm", 1), -- its trigger's target slot
        ("Herald of Vengeance", 1), -- its destruction's ObjectRef, against last turn's sources of damage
        ("Bifurcate", 1), -- its search's filter
        ("Park Map", 1), -- its search's filter, Illustration at AnyPermanent
        ("Grizzled Huntmaster", 1), -- its search's filter, against the card it exiled
        ("Unexpected Conversion", 1), -- its search's filter, against the card it exiled
        ("Pack Hunt", 1), -- Bifurcate's search filter, for up to three cards
        ("March of Burgeoning Life", 1), -- its search's filter
        ("Hour of Glory", 1), -- its hand sweep's filter
        ("Hint of Insanity", 1), -- its hand sweep's filter, against the rest of its revealed hand
        ("Grim Reminder", 1), -- its life loss amount's Count filter
        ("Dwarven Shrine", 1), -- its damage amount's Count filter, against its trigger's spell
        ("Aven Shrine", 1), -- its life gain amount's Count filter
        ("Cabal Shrine", 1), -- its discard count's Count filter
        ("Nantuko Shrine", 1), -- its token count's Count filter
        ("Cephalid Shrine", 1), -- its pay gate's X
        ("Artful Looter", 1), -- its enters trigger's permanent filter, Artist at AnyOtherPermanent
        ("Invoke Prejudice", 1), -- its cast trigger's spell filter, negated, Color at AnyPermanent
        ("Haunting Echoes", 1), -- its search's filter
        ("Summoner's Bond", 1), -- its search's filter, against its trigger's spell
        ("Doubling Chant", 1), -- its search's filter, against its loop's member
        ("Clarion Ultimatum", 1), -- its search's filter, against its loop's member
        ("Shimian Specter", 1), -- its search's filter, against its chosen card
        ("Reap Intellect", 1), -- its search's filter, against its loop's member
        ("Kotose, the Silent Spider", 1), -- its search's filter, against its exiled target
        ("Counterbore", 1), -- its search's filter, against its countered target
        ("Quash", 1), -- its search's filter, against its countered target
        ("Teferi's Contingency", 3), -- its perpetual change's objects, a graveyard and two hand and library sweeps, against its countered target
        ("Minamo's Meddling", 1), -- its hand sweep's filter, Spliced against its countered target
        ("Infernal Tutor", 1), -- its search's filter, against its revealed card
        ("Assembly Hall", 1), -- its search's filter, against its revealed card
        ("Ringsight", 1), -- its search's filter, Color against a legendary creature you control
        ("Lobotomy", 1), -- its search's filter, against its chosen card
        ("Canoptek Wraith", 1), -- Lobotomy's wording: its search's filter, against its chosen land
        ("Extirpate", 1), -- its search's filter, against its graveyard target
        ("Dichotomancy", 1), -- its search's filter, against its loop's member
        ("Mimeofacture", 1), -- its search's filter, against its target
        ("Mask of the Mimic", 1), -- its search's filter, against its target
        ("Moratorium Stone", 2), -- its graveyard and battlefield exiles' objects, against its target
        ("Mishra, Artificer Prodigy", 1), -- its search's filter, against its trigger's spell
        ("Legion's End", 3), -- its battlefield and graveyard exiles' objects and its hand sweep's filter
        ("Maelstrom Pulse", 1), -- its destroy's object
        ("Eye of Singularity", 2), -- its two destroys' objects, at AnyOtherPermanent and against its entered permanent
        ("Deputy of Detention", 1), -- its exile's object
        ("Banishment", 1), -- Deputy of Detention's, across every opponent
        ("Detention Sphere", 1), -- its exile's object
        ("Isle of Vesuva", 1), -- its chaos destroy's object
        ("Legions to Ashes", 1), -- its exile's object
        ("Dual Nature", 1), -- its leave trigger's exile object, against its departed creature
        ("Declaration in Stone", 1), -- its exile's object, against its target
        ("Bile Blight", 1), -- its pump's object, against its target
        ("Echoing Calm", 1), -- its destroy's object, against its target
        ("Echoing Courage", 1), -- its pump's object, against its target
        ("Echoing Decay", 1), -- its pump's object, against its target
        ("Echoing Ruin", 1), -- its destroy's object, against its target
        ("Wake of Destruction", 1), -- its destroy's object, against its target
        ("Echoing Truth", 1), -- its return's object, against its target
        ("Echoing Echo", 1), -- its echo grant's object, against its target
        ("Sever the Bloodline", 1), -- its exile's object, against its target
        ("Homing Lightning", 1), -- its damage's object, against its target
        ("Cylian Sunsinger", 1), -- its pump's object, against its source
        ("Liara of the Flaming Fist", 2), -- its pump's object, at AnyOtherPermanent and AnyGraveyardCard
        ("Naming Screen", 1), -- its static pump's affected set, negated, at AnyOtherPermanent
        ("Unexpected Allies", 2), -- its first strike's if, two counts against its target
        ("Izzet Staticaster", 1), -- its activated damage's object, against its target
        ("Rat King, Verminister", 1), -- its return's object
        ("Echoing Return", 1), -- Rat King's object, returned to hand
        ("Bloodbond March", 1), -- its graveyard return's object, against its trigger's spell
        ("Candles of Leng", 1), -- its bound amount's Count filter, Name at AnyGraveyardCard against its revealed card
        ("Pattern Matcher", 1), -- its search's filter, at AnyPermanent
        ("Viridian Zealot Avatar", 1), -- its search's filter, against its sacrificed creature
        ("Remembrance", 1), -- its search's filter, against its died creature
        ("Verdant Succession", 1), -- its search's filter, against its died creature
        ("Central Elevator", 1), -- its search's filter, negated, at AnyPermanent
        ("Tainted Pact", 2), -- its offer's object and its repeat's condition, negated, against its earlier exiles
        ("Vault 21: House Gambit", 1), -- its token count's Count filter, ManaValue at AnyOtherBound against its revealed cards
        ("Curse of Misfortunes", 1), -- its search's filter, negated, at AnyPermanent against its bound player
        ("Seasinger", 1), -- its ability's target slot, Controller at AnyPermanent
        ("Dwarven Sea Clan", 1), -- its ability's target slot, Controller at AnyPermanent
        ("Key to the Side-Door", 1), -- its ability's discard cost, at AnyPermanent
        ("Jaded Response", 1), -- its counter clause's "if"'s Count filter, Color at AnyPermanent
        ("Winnow", 1), -- its destroy clause's "if"'s Count filter, Name against its target
        ("Barrin's Unmaking", 1), -- its bounce clause's "if"'s Count filter, Color at MostCommonPermanent
        ("Tsabo's Assassin", 1), -- its destroy clause's "if"'s Count filter, Color at MostCommonPermanent
        ("Stroke of Luck", 1), -- its from-among sweep's filter, against the card chosen
        ("Radagast the Brown", 1), -- its from-among choice's filter, negated, CreatureType at AnyPermanent
        ("Mitotic Manipulation", 1), -- its from-among choice's filter, Name at AnyPermanent
        ("Retraced Image", 1), -- its from-among choice's filter, Name at AnyPermanent
        ("Descendants' Path", 1), -- its cast offer's from-among filter, CreatureType at AnyPermanent
        ("Spellweaver Helix", 2), -- its intervening "if"'s Count filter and its choice's filter
        ("Search the City", 2), -- its intervening "if"'s Count filter and its choice's filter
        ("Guardian Project", 2), -- its intervening "if"'s two Count filters
        ("Mace of Disruption", 2), -- its trigger's clause "if"'s two Count filters
        ("Jester's Scepter", 1), -- its counter clause's "if"'s Count filter
        ("Bazaar of Wonders", 2), -- its two counter clauses' "if"'s Count filters, against its trigger's spell
        ("Deadly Cover-Up", 1), -- its search's filter, against its exiled card
        ("Pick the Brain", 1), -- its search's filter, against its exiled card
        ("The Apprentice's Folly", 2), -- its chapters' target slots, negated, at AnyPermanent
        ("Yenna, Redtooth Regent", 1), -- its ability's target slot, negated, at AnyPermanent excluding the candidate
        ("The End", 1), -- its search's filter, against its exiled target
        ("Crumble to Dust", 1), -- its search's filter, against its exiled target
        ("Scour", 1), -- its search's filter, against its exiled target
        ("Sowing Salt", 1), -- its search's filter, against its exiled target
        ("Splinter", 1), -- its search's filter, against its exiled target
        ("Deicide", 1), -- its search's filter, against the card it exiled
        ("Eradicate", 1), -- its search's filter, against its exiled target
        ("Surgical Extraction", 1), -- its search's filter, against its targeted graveyard card
        ("Test of Talents", 1), -- its search's filter, against its countered target
        ("Invasive Surgery", 1), -- its search's filter, against its countered target
        ("Secret Salvage", 1), -- its search's filter, against its exiled target
        ("Light-Paws, Emperor's Voice", 1), -- its search's filter, negated, at AnyPermanent
        ("Second Stage of Magic Design", 2), -- its cast trigger's intervening if, negated, at AnyPermanent and AnyGraveyardCard
        ("Volo, Guide to Monsters", 2), -- its cast trigger's spell filter, negated, at AnyPermanent and AnyGraveyardCard
        ("Konda's Banner", 2), -- its two static abilities' affected sets, at AnyPermanent
        ("Heroic Defiance", 1), -- its static ability's affected set, at MostCommonPermanent
        ("Common Cause", 1), -- its static ability's affected set, Color at CommonToEachPermanent
        ("Frostpyre Arcanist", 1), -- its search's filter, at AnyGraveyardCard
        ("Pyromancer Ascension", 1), -- its cast trigger's spell filter, at AnyGraveyardCard held by the caster
        ("Dragonlord Kolaghan", 1), -- its cast trigger's spell filter, at AnyGraveyardCard held by the caster
        ("Creeping Dread", 1), -- its life loss amount's Count filter, CardType at AnyBound
        ("Everything Comes to Dust", 1), -- its exile's filter, negated, CreatureType at AnyBound against its convokers
        ("Cryptic Gateway", 1), -- its hand choice's filter, CreatureType at EachBound against its tapped creatures
        ("Tibalt's Trickery", 2), -- its exile-until filter and its cast offer's filter, against its countered target
        ("Mondassian Colony Ship", 2), -- its pump's power and toughness Count filters, Controller at AnyPermanent
        ("Reflector Mage", 1), -- its stored cast prohibition's filter, against its bounced target
        ("Twinning Glass", 1), -- its cast offer's restriction, Name at AnySpellCastThisTurn
        ("Mana Maze", 1), -- its static cast prohibition's filter, Color at LatestSpellCastThisTurn
        ("Cornered Market", 2), -- its static cast and land play prohibitions' filters, Name at AnyPermanent
        ("Empty-Shrine Kannushi", 1), -- its static protection grant's quality, Color at AnyPermanent
        ("Pledge of Loyalty", 1), -- its static protection grant's quality, Color at AnyPermanent
        ("Rebbec, Architect of Ascension", 1), -- its static protection grant's quality, ManaValue at AnyPermanent
        ("Sasaya, Orochi Ascendant", 1) -- its flipped face's triggered AddMana count, against the tapped land
      ]
    -- The triggered ability admits it alone: the same AddMana as an activated
    -- ability's is an offence.
    sasaya <- S.printingOf s registry "Sasaya, Orochi Ascendant"
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    let essence = NonEmpty.last (Card.Type.faces (Printing.card sasaya))
        activatedEssence =
          essence
            { Face.triggeredAbilities = [],
              Face.activatedAbilities = do
                ability <- Face.activatedAbilities (S.combinedFace sorcerer)
                trigger <- Face.triggeredAbilities essence
                pure ability {ActivatedAbility.modal = TriggeredAbility.modal trigger}
            }
    Spec.assertEqWith s "Sasaya's Essence's AddMana count in an activated ability is an offence" (framedNameCounts (CardSpec.survey activatedEssence)) (0, 1)
    -- The static grant admits the bare atom alone: the same quality printed as
    -- a keyword is read in the OTHER object's frame, and is an offence.
    kannushi <- S.printingOf s registry "Empty-Shrine Kannushi"
    let kannushiFace = S.combinedFace kannushi
        printedQuality = Filter.Type.Shares Trait.Color (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)))
        printed = kannushiFace {Face.staticAbilities = [], Face.keywords = Map.singleton (Keyword.Protection (Protection.MkProtection printedQuality Nothing)) 1}
    Spec.assertEqWith s "Kannushi's quality printed as a keyword is an offence" (framedNameCounts (CardSpec.survey printed)) (0, 1)
    -- The cast trigger admits the pooled atoms alone: the same trigger asking a
    -- Bound name is an offence.
    volo <- S.printingOf s registry "Volo, Guide to Monsters"
    let voloFace = S.combinedFace volo
        boundName = Filter.Type.Shares Trait.Name (Anchor.Bound Nothing (SlotName.MkSlotName (Text.pack "target")))
        rebind condition = case condition of
          TriggerCondition.SpellCast cast -> TriggerCondition.SpellCast cast {SpellCast.spell = ActingPermanent.Matching boundName}
          other -> other
        rebound = voloFace {Face.triggeredAbilities = fmap (\ability -> ability {TriggeredAbility.condition = rebind (TriggeredAbility.condition ability)}) (Face.triggeredAbilities voloFace)}
    Spec.assertEqWith s "a Bound name in Volo's cast trigger is an offence" (framedNameCounts (CardSpec.survey rebound)) (0, 1)
    -- And so are its own pooled atoms once the trigger counts casts: the
    -- ordinal reads the earlier casts' pools live (Match.castOrdinal).
    let countCasts condition = case condition of
          TriggerCondition.SpellCast cast -> TriggerCondition.SpellCast cast {SpellCast.ordinal = Just 2}
          other -> other
        counting = voloFace {Face.triggeredAbilities = fmap (\ability -> ability {TriggeredAbility.condition = countCasts (TriggeredAbility.condition ability)}) (Face.triggeredAbilities voloFace)}
    Spec.assertEqWith s "Volo's pooled atoms in a cast trigger with an ordinal are an offence" (framedNameCounts (CardSpec.survey counting)) (0, 2)
    -- Both sides of the split, with room to spare under the pool's real figures:
    -- a traversal that had stopped walking, or a Framing that had stopped marking
    -- target slots, would fail here rather than pass the sweep above by iterating
    -- over nothing. Without the second, "elsewhere" would be every occurrence and
    -- this would silently become the sibling atoms' "no card writes it at all".
    let positions = Foldable.concatMap CardSpec.surveyedFilters (Foldable.concatMap snd pool)
    Spec.assertBool s (Foldable.length positions > 100) "the pool gives the traversal Filter positions to walk"
    Spec.assertBool s (Foldable.length (filter ((== CardSpec.InTargetSlot) . fst) positions) > 10) "and target slot filters for the accepted side to be about"
    Spec.assertBool s (Foldable.length (filter ((== CardSpec.SearchFramed) . fst) positions) > 10) "and search filters, the accepted side's other half"
  -- CR 205.3m's bound comparison in Shares Name Bound's frame, one field over:
  -- answerable only where effectContext, Target.slotContext or a gate cost's or
  -- an edict's Projection.contextWithSlots fills Filter.Context.slotCreatureTypes.
  -- See boundCreatureTypeOffends for the two offences.
  Spec.it s "CR 205.3m no card asks a slot-anchored Shares CreatureType outside a resolution's own positions, a target slot, a gate cost or an edict" $ do
    let offenders = fmap fst (filter (Foldable.any boundCreatureTypeOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only where a resolution, a target slot, a gate cost or an edict fills the creature types" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: one card per admitted position the pool uses is ACCEPTED.
    blade <- S.printingOf s registry "Heirloom Blade"
    Spec.assertEqWith s "Heirloom Blade's three atoms are in its ObjectRefs" (boundCreatureTypeCounts (CardSpec.survey (S.combinedFace blade))) (3, 0)
    echoes <- S.printingOf s registry "Mana Echoes"
    Spec.assertEqWith s "Mana Echoes's atom is in its triggered AddMana count" (boundCreatureTypeCounts (CardSpec.survey (S.combinedFace echoes))) (1, 0)
    clanger <- S.printingOf s registry "Mudbutton Clanger"
    let face = S.combinedFace clanger
        atom = Filter.Type.Shares Trait.CreatureType (Anchor.Bound Nothing (SlotName.MkSlotName (Text.pack "self")))
        restricted = face {Face.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put (Affected.Matching atom) Nothing]}
    Spec.assertEqWith s "Mudbutton Clanger's one atom is in its clause's gate" (boundCreatureTypeCounts (CardSpec.survey face)) (1, 0)
    unbury <- S.printingOf s registry "Unbury"
    Spec.assertEqWith s "Unbury's two atoms are in its target slots, one naming each sibling" (boundCreatureTypeCounts (CardSpec.survey (S.combinedFace unbury))) (2, 0)
    gauntlets <- S.printingOf s registry "Gauntlets of Chaos"
    Spec.assertEqWith s "Gauntlets of Chaos's CR 205.2a atom is in its second target slot" (boundCreatureTypeCounts (CardSpec.survey (S.combinedFace gauntlets))) (1, 0)
    winnowing <- S.printingOf s registry "Winnowing"
    Spec.assertEqWith s "Winnowing's atom, narrowed to the candidate's controller, is in its sacrifice's ObjectRef" (boundCreatureTypeCounts (CardSpec.survey (S.combinedFace winnowing))) (1, 0)
    confusion <- S.printingOf s registry "Confusion in the Ranks"
    Spec.assertEqWith s "Confusion in the Ranks's CR 205.2a atom is in its target slot" (boundCreatureTypeCounts (CardSpec.survey (S.combinedFace confusion))) (1, 0)
    rally <- S.printingOf s registry "Rally the Righteous"
    Spec.assertEqWith s "Rally the Righteous's two CR 105.2 atoms are in its ObjectRefs" (boundCreatureTypeCounts (CardSpec.survey (S.combinedFace rally))) (2, 0)
    animosity <- S.printingOf s registry "Shared Animosity"
    Spec.assertEqWith s "Shared Animosity's atom is in its ModifyTarget's locked amount" (boundCreatureTypeCounts (CardSpec.survey (S.combinedFace animosity))) (1, 0)
    braids <- S.printingOf s registry "Braids, Arisen Nightmare"
    Spec.assertEqWith s "Braids, Arisen Nightmare's CR 205.2a atom is in its opponents' gate cost" (boundCreatureTypeCounts (CardSpec.survey (S.combinedFace braids))) (1, 0)
    grudge <- S.printingOf s registry "Fatal Grudge"
    Spec.assertEqWith s "Fatal Grudge's CR 205.2a atom is in its edict's filter" (boundCreatureTypeCounts (CardSpec.survey (S.combinedFace grudge))) (1, 0)
    reins <- S.printingOf s registry "Reins of the Vinesteed"
    Spec.assertEqWith s "Reins of the Vinesteed's atom is in its return's host filter" (boundCreatureTypeCounts (CardSpec.survey (S.combinedFace reins))) (1, 0)
    titan <- S.printingOf s registry "Opal Titan"
    Spec.assertEqWith s "Opal Titan's CR 105.2 atom is its resolution's bare protection quality" (boundCreatureTypeCounts (CardSpec.survey (S.combinedFace titan))) (1, 0)
    -- The same quality granted by a static ability, which nothing bakes.
    voice <- S.printingOf s registry "Voice of All"
    let voiceFace = S.combinedFace voice
        regrant m = case m of
          Modification.GainKeyword (Keyword.Protection protection) -> Modification.GainKeyword (Keyword.Protection protection {Protection.quality = Filter.Type.Shares Trait.Color (Anchor.Bound Nothing (SlotName.MkSlotName (Text.pack "thatSpell")))})
          other -> other
        statically = voiceFace {Face.staticAbilities = fmap (\ability -> ability {StaticAbility.modifications = fmap regrant (StaticAbility.modifications ability)}) (Face.staticAbilities voiceFace)}
    Spec.assertEqWith s "the quality granted statically offends" (boundCreatureTypeCounts (CardSpec.survey statically)) (0, 1)
    -- The lint's own proof, the pair differing in one position: the same atom in
    -- a static restriction's affected set, read through a bare contextFor.
    Spec.assertBool s (boundCreatureTypeOffends (CardSpec.survey restricted)) "the atom in an affected set offends"
    Spec.assertEqWith s "counted outside the admitted positions" (boundCreatureTypeCounts (CardSpec.survey restricted)) (1, 1)
  -- CR 903.3e's commander comparison: answerable only where
  -- Parun.Engine.ManaRider.spentOnMatches fills
  -- Filter.Context.commanderCreatureTypes.
  Spec.it s "CR 903.3e no card compares against its commander outside what mana was spent on" $ do
    let offenders = fmap fst (filter (Foldable.any yourCommanderOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only in a spend trigger or rider" (fmap (S.nameOf . Printing.card) offenders) []
    path <- S.printingOf s registry "Path of Ancestry"
    let face = S.combinedFace path
        atom = Filter.Type.Shares Trait.CreatureType Anchor.YourCommander
        restricted = face {Face.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put (Affected.Matching atom) Nothing]}
    Spec.assertEqWith s "Path of Ancestry's one atom is in its spend trigger" (yourCommanderCounts (CardSpec.survey face)) (1, 0)
    Spec.assertBool s (yourCommanderOffends (CardSpec.survey restricted)) "the atom in an affected set offends"
  -- CR 208.1's bound comparison in the arm above's frame, one Filter.Context field
  -- over: answerable only where effectContext or Target.slotContext fills
  -- Filter.Context.slotMeasures, or affectPlayers bakes it to a literal. See
  -- ofBoundOffends for the two offences.
  Spec.it s "CR 208.1 no card compares against a bound object outside a resolution's own positions or a target slot" $ do
    let offenders = fmap fst (filter (Foldable.any ofBoundOffends . snd) pool)
    Spec.assertEqWith s "the operand sits only where a resolution or a target slot fills the bound measures" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: one card per admitted position the pool uses is ACCEPTED.
    profaner <- S.printingOf s registry "Profaner of the Dead"
    let face = S.combinedFace profaner
        atom = Filter.Type.Measures (Measures.MkMeasures Measure.Toughness Comparison.LessThan (Operand.OfBound (BoundMeasure.MkBoundMeasure (SlotName.MkSlotName (Text.pack "thatExploitedCreature")) Measure.Toughness)))
        restricted = face {Face.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put (Affected.Matching atom) Nothing]}
    Spec.assertEqWith s "Profaner of the Dead's one atom is in its ObjectRef" (ofBoundCounts (CardSpec.survey face)) (1, 0)
    ring <- S.printingOf s registry "Boxing Ring"
    Spec.assertEqWith s "Boxing Ring's one atom is in its target slot, framed by its CR 603.2 binding" (ofBoundCounts (CardSpec.survey (S.combinedFace ring))) (1, 0)
    breakthrough <- S.printingOf s registry "Inventive Iteration"
    Spec.assertEqWith s "Living Breakthrough's one atom is in its stored player effect, baked as it resolves" (ofBoundCounts (CardSpec.survey (NonEmpty.last (Card.Type.faces (Printing.card breakthrough))))) (1, 0)
    baral <- S.printingOf s registry "Baral and Kari Zev"
    Spec.assertEqWith s "Baral and Kari Zev's one atom is in its offer's restriction" (ofBoundCounts (CardSpec.survey (S.combinedFace baral))) (1, 0)
    thrall <- S.printingOf s registry "Evil's Thrall"
    Spec.assertEqWith s "Evil's Thrall's one atom is in the number it binds" (ofBoundCounts (CardSpec.survey (S.combinedFace thrall))) (1, 0)
    -- The lint's own proof, the pair differing in one position: the same atom in
    -- a static restriction's affected set, read through a bare contextFor.
    Spec.assertBool s (ofBoundOffends (CardSpec.survey restricted)) "the atom in an affected set offends"
    Spec.assertEqWith s "counted outside the admitted positions" (ofBoundCounts (CardSpec.survey restricted)) (1, 1)
  -- CR 110.2 asked of the bound object's HOST (CR 303.4b), the arm above's frame
  -- one Filter.Context field over and one position wider: effectContext fills
  -- Filter.Context.slotHostControllers, and the attach destination is one of its
  -- positions now that Parun.Engine.Attach.hostsFor takes its Context from the
  -- caller. See hostRelatesToBoundOffends for the two offences.
  Spec.it s "CR 110.2 no card asks a hopped ControllerRelatesToBound outside a resolution's own positions" $ do
    let offenders = fmap fst (filter (Foldable.any hostRelatesToBoundOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only where the resolution fills the hosts' controllers" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: the pool authors the atom, and the card that does is ACCEPTED.
    guildmage <- S.printingOf s registry "Simic Guildmage"
    let face = S.combinedFace guildmage
        atom = Filter.Type.ControllerRelatesToBound PlayerRelation.You Hop.Host (SlotName.MkSlotName (Text.pack "target"))
        restricted = face {Face.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put (Affected.Matching atom) Nothing]}
    Spec.assertEqWith s "Simic Guildmage's one atom is in its attach destination" (hostRelatesToBoundCounts (CardSpec.survey face)) (1, 0)
    -- The lint's own proof, the pair differing in one position: the same atom in
    -- a static restriction's affected set, read through a bare contextFor.
    Spec.assertBool s (hostRelatesToBoundOffends (CardSpec.survey restricted)) "the atom in an affected set offends"
    Spec.assertEqWith s "counted outside the admitted positions" (hostRelatesToBoundCounts (CardSpec.survey restricted)) (1, 1)
  -- CR 205.2a asked of the same host (CR 303.4b), the arm above one
  -- characteristic over and one position NARROWER: this atom reads
  -- Filter.Context.subjectHostCardTypes, which Parun.Engine.Attach.hostsFor fills
  -- and nothing else does, so an attach's destination is the only position that
  -- answers it. See hostOfSubjectCardTypeOffends for the two offences.
  Spec.it s "CR 205.2a no card asks HostOfSubjectHasCardType outside a position an attach frames" $ do
    let offenders = fmap fst (filter (Foldable.any hostOfSubjectCardTypeOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only where an attach fills the subject's host" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: the pool authors the atom, and the card that does is
    -- ACCEPTED. Two of them, one per card type "of that type" ranges over.
    alteration <- S.printingOf s registry "Enchantment Alteration"
    let face = S.combinedFace alteration
        atom = Filter.Type.HostOfSubjectHasCardType CardType.Creature
        restricted = face {Face.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put (Affected.Matching atom) Nothing]}
    Spec.assertEqWith s "Enchantment Alteration's two atoms are in its attach destination" (hostOfSubjectCardTypeCounts (CardSpec.survey face)) (2, 0)
    -- The lint's own proof, the pair differing in one position: the same atom in
    -- a static restriction's affected set, read through a bare contextFor.
    Spec.assertBool s (hostOfSubjectCardTypeOffends (CardSpec.survey restricted)) "the atom in an affected set offends"
    Spec.assertEqWith s "counted outside the admitted positions" (hostOfSubjectCardTypeCounts (CardSpec.survey restricted)) (2, 1)
  -- CR 110.2's Filter.ControllerRelatesToBound under Hop.Itself is CR 709.4a's atom one characteristic
  -- over, in the same position and with the STAKES reversed: it is vacuously TRUE
  -- where Filter.Context.slotControllers has no key for its slot, so an atom
  -- outside the positions filling it admits every candidate the card meant to
  -- exclude rather than none. See controllerRelatesToBoundOffends.
  Spec.it s "CR 110.2 no card asks ControllerRelatesToBound outside a mode's target slot, an attach destination, a stored class, an effect's object, a clause's if or a resolution's amount" $ do
    let offenders = fmap fst (filter (Foldable.any controllerRelatesToBoundOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only in an admitted position" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: the pool authors the atom, and the cards that do are ACCEPTED
    -- here rather than skipped -- one in each admitted position.
    assertAuthors
      s
      registry
      pool
      "each author's atom is in an admitted position"
      controllerRelatesToBoundCounts
      [ ("Bioshift", 1), -- its second target slot
        ("Craterous Stomp", 2), -- its two changes' objects, against its target
        ("Flames of the Raze-Boar", 1), -- its damage's object, against its target
        ("Public Execution", 1), -- its pump's object, against its target
        ("Simic Guildmage", 1), -- its first ability, Bioshift's sentence
        ("Down for Repairs", 1), -- its second target slot, relative to the first's opponent
        ("Glamer Spinners", 1), -- its attach destination
        ("Sorrow's Path", 1), -- its second target slot
        ("Mark for Death", 1), -- its stored class, baked by Parun.Engine.Resolve.Common.storedClass
        ("Team Spirit", 1), -- its modification's object, relative to the targeted player
        ("Concussive Bolt", 1), -- its metalcraft prohibition's stored class, Mark for Death's shape
        ("Flame Wave", 1), -- its damage's object
        ("Chandra Nalaar", 1), -- its -8, Flame Wave's sentence
        ("Chandra, Pyrogenius", 1), -- its -10, Flame Wave's sentence
        ("Chandra's Fury", 1), -- its damage's object, Flame Wave's sentence
        ("Angrath, Minotaur Pirate", 1), -- its +2's damage object, Flame Wave's sentence
        ("Necrotic Plague", 1), -- its trigger's target slot, relative to the dead creature's controller
        ("Confusion in the Ranks", 1), -- its trigger's target slot, relative to the entering permanent's controller
        ("Grand Ossuary", 1), -- its death trigger's target slot, Necrotic Plague's shape
        ("Chandra, Pyromaster", 1), -- its +1's second target slot, Flame Wave's sentence
        ("Huntmaster of the Fells", 1), -- Ravager's trigger's second target slot, Chandra, Pyromaster's shape
        ("Soul of Shandalar", 2), -- both abilities' second target slots, Flame Wave's sentence
        ("Cloak and Dagger, Entwined", 1), -- its trigger's second target slot, Soul of Shandalar's shape
        ("Legion's End", 1), -- its exile's object, relative to the target's controller
        ("Tectonic Instability", 1), -- its tap's object, relative to the entering land's controller
        ("Mana Web", 1), -- its tap's object, relative to the tapped land's controller, Tectonic Instability's shape
        ("Declaration in Stone", 1), -- its exile's object, relative to the target's controller
        ("Deputy of Detention", 1), -- its exile's object, relative to the target's controller
        ("Run Away Together", 2), -- both target slots, each relative to the other
        ("Kitsune, Dragon's Daughter", 2), -- both target slots, Run Away Together's shape
        ("Modify Memory", 2), -- both target slots, Run Away Together's shape
        ("Trial of Agony", 1), -- its second target slot, Sorrow's Path's shape
        ("Incriminate", 1), -- its second target slot, Trial of Agony's shape
        ("Barrin's Spite", 1), -- its second target slot, Incriminate's shape
        ("Cannibalize", 1), -- its second target slot, Barrin's Spite's shape
        ("Retribution", 1), -- its second target slot, Barrin's Spite's shape
        ("Keeper of the Dead", 1), -- its second target slot, Barrin's Spite's shape
        ("Fear, Fire, Foes!", 1), -- its damage's object, relative to the target's controller
        ("Legions to Ashes", 1), -- its exile's object, relative to the target's controller
        ("The Fall of Kroog", 1), -- its land target slot, Cloak and Dagger, Entwined's shape
        ("Yosei, the Morning Star", 1), -- its trigger's permanents slot, The Fall of Kroog's shape
        ("Skulking Killer", 1), -- its clause's if, relative to the target's controller
        ("Which of You Burns Brightest?", 1), -- its damage's object, Flame Wave's sentence
        ("Alpha Brawl", 1), -- the objects both its loops read, relative to the target's controller
        ("Mutiny", 1), -- its second target slot, Bioshift's shape
        ("Breaking of the Fellowship", 1), -- its second target slot, Mutiny's shape
        ("Bonfire of the Damned", 1), -- its damage's object, Flame Wave's sentence
        ("Lavalanche", 1), -- its damage's object, Bonfire of the Damned's sentence
        ("Searing Blaze", 1), -- its second target slot, Huntmaster of the Fells's shape
        ("Weight of Spires", 1), -- its damage amount's Count filter, relative to the target's controller
        ("Goblin Welder", 1), -- its graveyard card's target slot, Bioshift's shape over a card's owner (CR 108.4a)
        ("Heart of Bogardan", 1), -- its trigger's damage object, Chandra's Fury's sentence
        ("Goblin Lyre", 1), -- its losing flip's damage amount's Count filter, Weight of Spires's shape
        ("Portal Manipulator", 1), -- its creatures' target slot, relative to the target player
        ("Power Struggle", 1) -- its trigger's second target slot, relative to the upkeep's player
      ]
    -- The REJECTING direction, hand-built for the reason every sibling lint's is:
    -- a card that offends must not be loadable, so no file can carry one. Buried
    -- under all three combinators, so an implementation reading only the top of a
    -- Filter would accept it.
    piker <- S.printingOf s registry "Goblin Piker"
    let atom = Filter.Type.ControllerRelatesToBound PlayerRelation.You Hop.Itself (SlotName.MkSlotName (Text.pack "from"))
        buried = Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not atom]]
        planted =
          (S.combinedFace piker)
            { Face.staticAbilities =
                [ StaticAbility.MkStaticAbility
                    (Affected.Matching buried)
                    Nothing
                    Set.empty
                    Nothing
                    Nothing
                    False
                    (NonEmpty.singleton (Modification.LoseAllAbilities Nothing))
                ]
            }
    Spec.assertEqWith s "the same atom in a static ability's affected set is an offence" (controllerRelatesToBoundCounts (CardSpec.survey planted)) (0, 1)
    Spec.assertBool s (controllerRelatesToBoundOffends (CardSpec.survey planted)) "and the lint says so"
    Spec.assertBool s (not (controllerRelatesToBoundOffends (CardSpec.survey (S.combinedFace piker)))) "where the ungrafted card is accepted"
  Spec.it s "CR 701.8a no card asks WouldDestroy outside a clause's if" $ do
    let offenders = fmap fst (filter (Foldable.any wouldDestroyOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only in an admitted position" (fmap (S.nameOf . Printing.card) offenders) []
    assertAuthors
      s
      registry
      pool
      "each author's atom is in an admitted position"
      wouldDestroyCounts
      [ ("Equinox", 1) -- its granted ability's clause's if
      ]
    piker <- S.printingOf s registry "Goblin Piker"
    let planted =
          (S.combinedFace piker)
            { Face.staticAbilities =
                [ StaticAbility.MkStaticAbility
                    (Affected.Matching (Filter.Type.And [Filter.Type.Not (Filter.Type.WouldDestroy (Filter.Type.HasCardType CardType.Land))]))
                    Nothing
                    Set.empty
                    Nothing
                    Nothing
                    False
                    (NonEmpty.singleton (Modification.LoseAllAbilities Nothing))
                ]
            }
    Spec.assertEqWith s "the atom in a static ability's affected set is an offence" (wouldDestroyCounts (CardSpec.survey planted)) (0, 1)
    Spec.assertBool s (wouldDestroyOffends (CardSpec.survey planted)) "and the lint says so"
  -- CR 301.5a's Filter.IsAttachedTo at Bound, vacuously TRUE at an unanswered
  -- slot for ControllerRelatesToBound's reason above. See attachedToBoundOffends.
  Spec.it s "CR 301.5a no card asks IsAttachedTo at a bound slot outside a target slot, a resolution's amount, a search's filter or an effect's object" $ do
    let offenders = fmap fst (filter (Foldable.any attachedToBoundOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only in an admitted position" (fmap (S.nameOf . Printing.card) offenders) []
    assertAuthors
      s
      registry
      pool
      "each author's atom is in an admitted position"
      attachedToBoundCounts
      [ ("Curse of Surveillance", 1), -- its draw amount
        ("Curse of Thirst", 1), -- its damage amount
        ("Baki's Curse", 1), -- its damage amount, per creature of its loop
        ("Fiery Annihilation", 1), -- its second target slot
        ("Hateful Eidolon", 1), -- its draw amount
        ("Curse of Misfortunes", 1), -- its search's filter, at AnyPermanent
        ("Witchbane Orb", 1), -- its Destroy's EachMatching
        ("Lynde, Cheerful Tormentor", 1), -- its BindObjects' EachMatching
        ("The Unluckiest Planeswalker", 1) -- its ForEach's EachMatching
      ]
    piker <- S.printingOf s registry "Goblin Piker"
    let atom = Filter.Type.IsAttachedTo (Anchor.Bound Nothing (SlotName.MkSlotName (Text.pack "from")))
        buried = Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not atom]]
        planted =
          (S.combinedFace piker)
            { Face.staticAbilities =
                [ StaticAbility.MkStaticAbility
                    (Affected.Matching buried)
                    Nothing
                    Set.empty
                    Nothing
                    Nothing
                    False
                    (NonEmpty.singleton (Modification.LoseAllAbilities Nothing))
                ]
            }
    Spec.assertEqWith s "the same atom in a static ability's affected set is an offence" (attachedToBoundCounts (CardSpec.survey planted)) (0, 1)
    Spec.assertBool s (attachedToBoundOffends (CardSpec.survey planted)) "and the lint says so"
    Spec.assertBool s (not (attachedToBoundOffends (CardSpec.survey (S.combinedFace piker)))) "where the ungrafted card is accepted"
  -- Parun.Engine.Cost.priceXs samples an announced X at the mana values the
  -- pools' restricted mana names, not those of mana yet to be made: Troyan,
  -- Gutsy Explorer's and Helga, Skittish Seer's admit any spell with {X}.
  Spec.it s "CR 106.6 no source restricts its mana by mana value but to admit {X} as well" $ do
    let offenders = fmap fst (filter (Foldable.any ((/= 0) . sourcedManaValueRestrictions . CardSpec.encodingWith ["ManaValue"]) . snd) pool)
    Spec.assertEqWith s "no card's source restricts its mana so" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: Ashling, Rimebound's restriction, a triggered ability's, is
    -- an offence on Troyan's activated one.
    ashling <- S.printingOf s registry "Ashling, Rekindled"
    troyan <- S.printingOf s registry "Troyan, Gutsy Explorer"
    let face = S.combinedFace troyan
        rimebound = Filter.Type.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtLeast (Operand.Literal 4))
        encoded = Codec.encode (Filter.Codec.codec Keyword.Codec.codec) rimebound
        restricted effect = case effect of
          Effect.AddMana addition -> Effect.AddMana addition {ManaAddition.restriction = Just (ManaRestriction.onlyCasts rimebound)}
          _ -> effect
        doctored = face {Face.activatedAbilities = fmap (\ability -> ability {ActivatedAbility.modal = (ActivatedAbility.modal ability) {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap (\clause -> clause {Clause.effects = fmap restricted (Clause.effects clause)}) (Mode.clauses mode)}) (Modal.modes (ActivatedAbility.modal ability))}}) (Face.activatedAbilities face)}
    Spec.assertBool s (Foldable.any ((/= 0) . occurrences encoded . CardSpec.encodeFace) (Card.Type.faces (Printing.card ashling))) "Ashling, Rimebound writes the restriction"
    Spec.assertBool s (sourcedManaValueRestrictions (CardSpec.encodeFace face) == 0) "Troyan's own is accepted"
    Spec.assertBool s (sourcedManaValueRestrictions (CardSpec.encodeFace doctored) /= 0) "Ashling's on Troyan's ability is rejected"
  -- CR 601.3a's lookahead (Parun.Engine.Filter.manaValueThresholds) bounds its
  -- sample by the mana value LITERALS a prohibition compares against, so a
  -- player effect comparing a mana value against any other operand would leave
  -- the sample too short with nothing failing. The position lints above keep
  -- some operands out of a player effect; this keeps the rest out too. The
  -- exemptions:
  --
  -- - A printed free-cast grant's spells: freeCastAdmits reaches neither
  --   choiceCouldEscape nor choiceCouldApply, and CR 107.3b fixes an announced
  --   X at 0 under the grant, while a defined X's every value is asked (CR
  --   107.3c).
  -- - A cast permission's upper bound beside an `amount` (permissionCeilings):
  --   an X only raises the mana value, so the view as it stands is the bound's
  --   most lenient, and admitsUnder re-judges the announced X against it (CR
  --   601.2e).
  -- - A cast ban's lower bound beside an `amount` (castBanFloors): likewise
  --   nothing to sample, and prohibitsAtManaValue re-judges the announced X.
  -- - A cast ban on the one mana value its source's chosen number names
  --   (castBanPoints): some sampled X always escapes it, and
  --   prohibitsAtManaValue judges the announced one.
  -- - A mana-spending clause's spells: nothing prohibits, and Cost.priceXs
  --   samples X past its source's chosen number as past a literal.
  -- - A stored player effect's bound operand:
  --   Parun.Engine.Resolve.Arms.Objects.affectPlayers bakes it to a literal
  --   before any lookahead reads it.
  Spec.it s "CR 601.3a no player effect compares a mana value against anything but a literal" $ do
    let encode = Codec.encode (Filter.Codec.codec Keyword.Codec.codec)
        freeCastSpells c =
          ( do
              PlayerEffect.PayRatherThanManaCost grant <- fmap PlayerStaticAbility.effect (Face.playerAbilities c)
              pure (FreeCast.spells grant)
          )
            <> ( do
                   PlayerEffect.CastFrom grant <- fmap PlayerStaticAbility.effect (Face.playerAbilities c)
                   Monad.guard (Maybe.isJust (CastFromZone.amount grant))
                   permissionCeilings (CastFromZone.matching grant)
               )
            <> do
              PlayerEffect.SpendManaAsThough clause <- fmap PlayerStaticAbility.effect (Face.playerAbilities c)
              SpendScope.Casting criterion <- [SpendManaAsThough.scope clause]
              castBanPoints criterion
            <> do
              PlayerEffect.CantCastMatching criterion (Just _) <- fmap PlayerStaticAbility.effect (Face.playerAbilities c)
              castBanFloors criterion
            <> do
              PlayerEffect.CantCastMatching criterion _ <- fmap PlayerStaticAbility.effect (Face.playerAbilities c)
              castBanPoints criterion
        inPlayerEffects wanted surveyed =
          Foldable.sum
            (fmap (\(_, f) -> manaValueComparisons wanted (encode f)) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.PlayerEffectFramed, CardSpec.StoredPlayerEffectFramed]) (CardSpec.surveyedFilters surveyed)))
            - Foldable.sum (fmap (manaValueComparisons wanted . encode) (freeCastSpells (CardSpec.surveyedFace surveyed)))
            - Foldable.sum
              ( do
                  (CardSpec.StoredPlayerEffectFramed, f) <- CardSpec.surveyedFilters surveyed
                  pure (manaValueComparisons (\t -> wanted t && t == ofBoundTag) (encode f))
              )
        nonLiteral = (/= Text.pack "Literal")
        offenders = fmap fst (filter (Foldable.any ((/= 0) . inPlayerEffects nonLiteral) . snd) pool)
    Spec.assertEqWith s "every player effect's mana value comparison is against a literal" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: the traversal reaches the pool's literal ones, and the
    -- counter sees a non-literal one buried under a combinator.
    Spec.assertBool s (Foldable.sum (fmap (Foldable.sum . fmap (inPlayerEffects (== Text.pack "Literal")) . snd) pool) /= 0) "the pool's player effects compare mana values against literals"
    Spec.assertEqWith s "a planted comparison against the candidate's own power is counted" (manaValueComparisons nonLiteral (encode (Filter.Type.Not (Filter.Type.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.Own Measure.Power)))))) 1
    -- And the same read from the other side: power against the candidate's own
    -- mana value varies with X exactly as the measure would.
    Spec.assertEqWith s "so is one reading the mana value through the operand" (manaValueComparisons nonLiteral (encode (Filter.Type.Measures (Measures.MkMeasures Measure.Power Comparison.GreaterThan (Operand.Own Measure.ManaValue))))) 1
    Spec.assertEqWith s "and a power literal is not" (manaValueComparisons nonLiteral (encode (Filter.Type.Measures (Measures.MkMeasures Measure.Power Comparison.AtLeast (Operand.Literal 4))))) 0
    -- And a cast ban's amount as a CEILING is counted, Lavinia's own floor
    -- turned to "less than", while the floor itself is exempt.
    lavinia <- S.printingOf s registry "Lavinia, Azorius Renegade"
    let lowered comparison = if comparison == Comparison.GreaterThan then Comparison.LessThan else comparison
        capped ability = case PlayerStaticAbility.effect ability of
          PlayerEffect.CantCastMatching (Filter.Type.And fs) amount -> ability {PlayerStaticAbility.effect = PlayerEffect.CantCastMatching (Filter.Type.And (fmap (\f -> case f of Filter.Type.Measures m -> Filter.Type.Measures m {Measures.comparison = lowered (Measures.comparison m)}; _ -> f) fs)) amount}
          _ -> ability
        ceilinged = (S.combinedFace lavinia) {Face.playerAbilities = fmap capped (Face.playerAbilities (S.combinedFace lavinia))}
    Spec.assertEqWith s "Lavinia's floor is exempt" (inPlayerEffects nonLiteral (CardSpec.survey (S.combinedFace lavinia))) 0
    Spec.assertEqWith s "a cast ban's ceiling is counted" (inPlayerEffects nonLiteral (CardSpec.survey ceilinged)) 1
    -- And a cast ban's chosen number is exempt only as the one mana value
    -- banned: Sanctum Prelate's turned to "other than the chosen number", or to
    -- a ceiling, is counted.
    prelate <- S.printingOf s registry "Sanctum Prelate"
    let rebanned f ability = case PlayerStaticAbility.effect ability of
          PlayerEffect.CantCastMatching (Filter.Type.And fs) amount -> ability {PlayerStaticAbility.effect = PlayerEffect.CantCastMatching (Filter.Type.And (fmap f fs)) amount}
          _ -> ability
        doctored f = (S.combinedFace prelate) {Face.playerAbilities = fmap (rebanned f) (Face.playerAbilities (S.combinedFace prelate))}
        negated f = case f of
          Filter.Type.Measures _ -> Filter.Type.Not f
          _ -> f
        capping f = case f of
          Filter.Type.Measures m -> Filter.Type.Measures m {Measures.comparison = Comparison.AtMost}
          _ -> f
    Spec.assertEqWith s "Sanctum Prelate's chosen number is exempt" (inPlayerEffects nonLiteral (CardSpec.survey (S.combinedFace prelate))) 0
    Spec.assertEqWith s "a cast ban on every other mana value is counted" (inPlayerEffects nonLiteral (CardSpec.survey (doctored negated))) 1
    Spec.assertEqWith s "and so is one on the chosen number or less" (inPlayerEffects nonLiteral (CardSpec.survey (doctored capping))) 1
    -- And the mirror on a cast permission: Maralen's ceiling is exempt, the
    -- same bound turned to a floor is counted.
    maralen <- S.printingOf s registry "Maralen, Fae Ascendant"
    let raised comparison = if comparison == Comparison.AtMost then Comparison.AtLeast else comparison
        floored ability = case PlayerStaticAbility.effect ability of
          PlayerEffect.CastFrom grant -> ability {PlayerStaticAbility.effect = PlayerEffect.CastFrom grant {CastFromZone.matching = Filter.Type.And (fmap (\f -> case f of Filter.Type.Measures m -> Filter.Type.Measures m {Measures.comparison = raised (Measures.comparison m)}; _ -> f) (andConjuncts (CastFromZone.matching grant)))}}
          _ -> ability
        andConjuncts f = case f of
          Filter.Type.And fs -> fs
          _ -> [f]
        flooredMaralen = (S.combinedFace maralen) {Face.playerAbilities = fmap floored (Face.playerAbilities (S.combinedFace maralen))}
    Spec.assertEqWith s "Maralen's ceiling is exempt" (inPlayerEffects nonLiteral (CardSpec.survey (S.combinedFace maralen))) 0
    Spec.assertEqWith s "a cast permission's floor is counted" (inPlayerEffects nonLiteral (CardSpec.survey flooredMaralen)) 1
  -- CR 202.3's computed bound: Filter.Context.slotAmount is filled off the
  -- enclosing position's own Quantity, so an EnclosingAmount operand in one
  -- naming no amount is a silent False. See enclosingAmountCounts.
  Spec.it s "CR 202.3 no card compares against an enclosing amount outside a slot that names one" $ do
    let offenders = fmap fst (filter (Foldable.any enclosingAmountOffends . snd) pool)
    Spec.assertEqWith s "the operand sits only where the slot supplies the bound" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: the pool authors the operand, and every card that does is
    -- ACCEPTED here rather than skipped.
    --
    -- Synthetic Measured Refrain's bound folds over what a sibling slot names,
    -- proved by data/scenarios/target's "CR 700.2d a repeated mode's computed
    -- bound measures its own occurrence's sibling slot".
    assertAuthors
      s
      registry
      pool
      "each author's one operand is in the slot that names its bound"
      enclosingAmountCounts
      [ ("Angel of Eternal Dawn", 1),
        ("Betor, Ancestor's Voice", 1),
        ("Myra the Magnificent", 1),
        ("Brazen Boarding", 1),
        ("Devoted Jeskai", 1),
        ("Devoted Sultai", 1),
        ("Hammerhead Tyrant", 1),
        ("Lazotep Quarry", 1),
        ("Jet Collector", 1),
        ("Celestine, the Living Saint", 1),
        ("HELIOS One", 1),
        ("Puca's Covenant", 1),
        ("Puca's Mischief", 1),
        ("Kozilek's Command", 1),
        ("Moseo, Vein's New Dean", 1),
        ("Rodolf Duskbringer", 1),
        ("Ratchet, Field Medic", 1),
        ("Vhal, Scholar of Mortality", 1),
        ("Venerable Warsinger", 1),
        ("Stir the Grave", 1),
        ("Minamo Sightbender", 1),
        ("Profane Command", 1),
        ("Confront the Past", 1),
        ("Blue Sun's Twilight", 1),
        ("Agadeem's Awakening", 1),
        ("Dune Drifter", 1),
        ("Kinetic Ooze", 1),
        ("Thieving Skydiver", 1),
        ("Synthetic Borrowed Exhumation", 1),
        ("Synthetic Measured Refrain", 1),
        ("Blighted Nightmare", 1),
        ("Pool of Vigorous Growth", 1),
        ("Svega, the Unconventional", 1),
        -- A conjure names its bound, as the token copy above does.
        ("Cosmic Sovereign", 1),
        ("Roalesk, Prime Specimen", 1),
        ("Anina, Natural Parallelist", 1),
        ("Expansive Reapplication", 1),
        ("Variable Solutions", 1),
        ("Tajic, Legion's Valor", 1),
        ("Fabrication Foundry", 1),
        ("Sundering Archaic", 1),
        ("Astelli Reclaimer", 1),
        ("Custodi Soulcaller", 1),
        ("Squirming Emergence", 1),
        ("Lay Down Arms", 1),
        ("Drown in the Loch", 2),
        ("Neural Network", 1),
        ("Dominating Vampire", 1),
        ("Spellstutter Sprite", 1),
        ("Goma Fada Vanguard", 1),
        ("Vedalken Shackles", 1),
        ("Temporary Insanity", 1),
        ("Tameshi, Reality Architect", 1),
        ("Figure of Destiny Avatar", 1),
        ("Chthonian Nightmare", 1),
        ("Shelob, Dread Weaver", 1),
        ("Ink-Eyes, Servant of Oni Avatar", 1),
        ("Gelatinous Cube", 1),
        ("Bronzebeak Foragers", 1),
        ("Geth, Lord of the Vault", 1),
        ("Entrancing Lyre", 1),
        ("Likeness Looter", 1),
        ("Sequence Engine", 1),
        ("Lazav, the Multifarious", 1),
        ("League Guildmage", 1),
        ("Linessa, Zephyr Mage", 1),
        ("The Mycosynth Gardens", 1),
        ("Rydia, Summoner of Mist", 1),
        ("Tamiyo, Compleated Sage", 1),
        ("Sorin, Vengeful Bloodlord", 1),
        ("Liliana, Heretical Healer", 1),
        ("Synthetic Counted Verdict", 1),
        ("Synthetic Announced Verdict", 1),
        ("Synthetic Wide Verdict", 1),
        ("Synthetic Paired Verdict", 1),
        ("Synthetic Total Verdict", 1),
        ("Synthetic Divided Verdict", 1),
        ("Synthetic Wide Muster", 1),
        ("Spell Blast", 1),
        ("Detonate", 1),
        ("Disembowel", 1),
        ("Kaervek's Purge", 1),
        ("Deepfire Elemental", 1),
        ("Ent-Draught Basin", 1),
        ("Gorilla Shaman", 1),
        ("Hearth Kami", 1),
        ("Plaguebearer", 1),
        ("Molder", 1),
        ("Lullmage's Domination", 1),
        ("Entrancing Melody", 1),
        ("Dominate", 1),
        ("Stolen by the Fae", 1),
        ("Fear of Change", 1),
        ("Ornate Imitations", 1),
        ("Salvaged Imitations", 1),
        ("Next Iteration", 1),
        ("Diabolic Formula", 1),
        ("Momir Vig, Simic Visionary Avatar", 1),
        ("Sliver Queen Avatar", 1),
        ("Stonehewer Giant Avatar", 1),
        ("Spawnbroker", 1),
        ("Nihiloor", 1),
        ("Grishnákh, Brash Instigator", 1),
        ("Custodi Peacekeeper", 1),
        ("March of Otherworldly Light", 1),
        ("March of Burgeoning Life", 1),
        ("Ensnaring Bridge", 1),
        ("Kraken of the Straits", 1),
        ("Omnipresence", 1),
        ("As Foretold", 1),
        ("Fires of Invention", 1),
        ("Maralen, Fae Ascendant", 1),
        ("Arcade Gannon", 1),
        ("Lavinia, Azorius Renegade", 1),
        ("Mockingbird", 1),
        ("Isareth the Awakener", 1),
        ("Halo Forager", 1),
        ("Wishing Well", 1),
        ("Sidisi, Regent of the Mire", 1),
        ("Scrap Trawler", 1),
        ("Riveteers Ascendancy", 1),
        ("Clement, the Worrywort", 1),
        ("Invasion of Lorwyn", 1),
        ("Invasion of New Phyrexia", 1),
        ("Go-Shintai of Hidden Cruelty", 1),
        ("Dimension X Pizzasaur", 1),
        ("Scrap Welder", 1),
        ("Unforgiving One", 1),
        ("Beguiler of Wills", 1),
        ("Abaddon the Despoiler", 1)
      ]
    -- The rejected side, which the sweep above cannot show while the pool has no
    -- offender: the SAME atom, buried under all three combinators, in a target
    -- slot that names no amount -- the position a card author would most plausibly
    -- reach for, since it differs from the accepted one by an absent key alone.
    piker <- S.printingOf s registry "Goblin Piker"
    let buried = Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not (Filter.Type.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost Operand.EnclosingAmount))]]
        slotWith slot =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) slot) Seq.empty
            }
        amountless = slotWith (TargetSlot.required Pool.Creatures (Just buried))
    Spec.assertEqWith s "a planted atom in an amountless slot is an offence" (enclosingAmountCounts (CardSpec.survey amountless)) (0, 1)
    Spec.assertBool s (enclosingAmountOffends (CardSpec.survey amountless)) "and the lint says so"
    -- And the pair that differs in exactly one thing: the same face with the same
    -- filter, in a slot that DOES name an amount, is accepted -- so the lint is
    -- reading the amount key rather than rejecting every planted atom.
    let amounted = slotWith (TargetSlot.withAmount (Quantity.Type.LifeChanged (LifeTally.MkLifeTally (PlayerRef.Relative PlayerRelation.You) LifeDirection.Gained WhichTurn.ThisTurn)) (TargetSlot.required Pool.Creatures (Just buried)))
    Spec.assertEqWith s "the same atom in a slot that names one is not" (enclosingAmountCounts (CardSpec.survey amounted)) (1, 0)
    -- The same pair at the other position: a conjure's reference pick, which
    -- fills the bound only where it names one.
    let conjuring amount =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneMode (Seq.singleton (Effect.Conjure (Conjure.MkConjure Conjure.defaultQuantity (ConjureCards.Reference (FromReference.MkFromReference buried amount Nothing Nothing)) Conjure.defaultSelection False (ConjureDestination.Battlefield ConjureEntry.defaultValue) Nothing (PlayerRef.Relative PlayerRelation.You) Nothing [])))
            }
    Spec.assertEqWith s "a planted atom in a reference pick naming no amount is an offence" (enclosingAmountCounts (CardSpec.survey (conjuring Nothing))) (0, 1)
    Spec.assertEqWith s "and one naming an amount is not" (enclosingAmountCounts (CardSpec.survey (conjuring (Just (Quantity.Type.Literal 4))))) (1, 0)
    -- And at the third: a combat restriction's affected set.
    let restricting amount =
          (S.combinedFace piker)
            { Face.combatRestrictions = [CombatRestriction.CantAttack (AffectedUnless.MkAffectedUnless (Affected.Matching buried) Nothing Nothing amount)]
            }
    Spec.assertEqWith s "a planted atom in a restriction naming no amount is an offence" (enclosingAmountCounts (CardSpec.survey (restricting Nothing))) (0, 1)
    Spec.assertEqWith s "and one naming an amount is not" (enclosingAmountCounts (CardSpec.survey (restricting (Just (Quantity.Type.Literal 4))))) (1, 0)
    -- And at the fourth: a cast permission's criterion, Maralen's own with its
    -- amount struck.
    maralen <- S.printingOf s registry "Maralen, Fae Ascendant"
    let struck ability = case PlayerStaticAbility.effect ability of
          PlayerEffect.CastFrom grant -> ability {PlayerStaticAbility.effect = PlayerEffect.CastFrom grant {CastFromZone.amount = Nothing}}
          _ -> ability
        permitting = (S.combinedFace maralen) {Face.playerAbilities = fmap struck (Face.playerAbilities (S.combinedFace maralen))}
    Spec.assertEqWith s "a cast permission naming no amount is an offence" (enclosingAmountCounts (CardSpec.survey permitting)) (0, 1)
    -- And at the fifth: a cast ban's criterion, Lavinia's own with its amount
    -- struck.
    lavinia <- S.printingOf s registry "Lavinia, Azorius Renegade"
    let unbounded ability = case PlayerStaticAbility.effect ability of
          PlayerEffect.CantCastMatching f _ -> ability {PlayerStaticAbility.effect = PlayerEffect.CantCastMatching f Nothing}
          _ -> ability
        banning = (S.combinedFace lavinia) {Face.playerAbilities = fmap unbounded (Face.playerAbilities (S.combinedFace lavinia))}
    Spec.assertEqWith s "Lavinia's cast ban is accepted" (enclosingAmountCounts (CardSpec.survey (S.combinedFace lavinia))) (1, 0)
    Spec.assertEqWith s "a cast ban naming no amount is an offence" (enclosingAmountCounts (CardSpec.survey banning)) (0, 1)
    -- And at the sixth: an off-battlefield affected set, Abaddon's own with its
    -- amount struck.
    abaddon <- S.printingOf s registry "Abaddon the Despoiler"
    let uncounted ability = case StaticAbility.affected ability of
          Affected.MatchingOffBattlefield f onlyNth _ -> ability {StaticAbility.affected = Affected.MatchingOffBattlefield f onlyNth Nothing}
          _ -> ability
        granting = (S.combinedFace abaddon) {Face.staticAbilities = fmap uncounted (Face.staticAbilities (S.combinedFace abaddon))}
    Spec.assertEqWith s "Abaddon's affected set is accepted" (enclosingAmountCounts (CardSpec.survey (S.combinedFace abaddon))) (1, 0)
    Spec.assertEqWith s "an affected set naming no amount is an offence" (enclosingAmountCounts (CardSpec.survey granting)) (0, 1)
  -- CR 608.2d's other-candidates operand is answerable only where a choice,
  -- a sweep, a bound group's matches, your hand, a leaves trigger or a static
  -- ability's set gathers a pool. See otherCandidateCounts.
  Spec.it s "CR 608.2d no card compares against other candidates outside a choice's, a sweep's, a group's, your hand's, a leaves trigger's or a static ability's pool" $ do
    let offenders = fmap fst (filter (Foldable.any ((/= 0) . snd . otherCandidateCounts) . snd) pool)
    Spec.assertEqWith s "the operand sits only in a choice's, a target slot's, a sweep's, a group's, a leaves trigger's or a static ability's filter" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: these author it, and are accepted -- each with how many.
    -- Juxtapose writes two, one per ChoosePermanents.
    let authors :: [(String, Int)]
        authors =
          [ ("Blot Out", 1),
            ("Break Under Pressure", 1),
            ("Consume", 1),
            ("Consumed by Greed", 1),
            ("Crackling Doom", 1),
            ("Culling Scales", 1), -- a target slot
            ("Desecrator Hag", 1), -- a ChosenCardInGraveyard
            ("Draconic Fealty", 1), -- a ChosenCardInHand
            ("Citystalker Connoisseur", 1), -- a ChosenCardInHand
            ("Drop of Honey", 1),
            ("End of the Hunt", 1),
            ("Extract a Confession", 1),
            ("Fall of the Impostor", 1),
            ("Favor of the Mighty", 1), -- a static ability's set
            ("First Come, First Served", 1), -- a static ability's set
            ("Flare of Malice", 1),
            ("Fuel Tank Feaster", 1), -- an EachCardInHiddenZone
            ("Gix's Command", 1),
            ("Highcliff Felidar", 1),
            ("Intruder's Inquisition", 1), -- a ChosenCardInHand
            ("Ol\243rin's Searing Light", 1),
            ("Item Crate", 1), -- its token's target slot
            ("Juxtapose", 2),
            ("Kraven the Hunter", 1), -- a Leaves trigger
            ("Myrkul's Edict", 1),
            ("Padishah Emperor Shaddam IV", 1), -- a target slot
            ("Papalymo Totolymo", 1),
            ("Penregon Besieged", 1),
            ("Porphyry Nodes", 1),
            ("Professor Onyx", 1),
            ("Purging Scythe", 1),
            ("Riveteers Charm", 1),
            ("Shadowgrange Archfiend", 1),
            ("Soul Shatter", 1),
            ("Szat's Will", 1),
            ("Stronghold Gambit", 1), -- an EachCardFromAmong
            ("Tariff", 1),
            ("Topple", 1), -- a target slot
            ("Triumph of Gerrard", 3), -- a target slot per chapter
            ("Summon: Valefor", 1),
            ("The Dining Car", 1),
            ("Will of the Abzan", 1),
            ("Witch-king, Bringer of Ruin", 1),
            ("Bounce Chamber", 1),
            ("Zzzyxas's Abyss", 1) -- an EachMatching
          ]
    assertAuthors s registry pool "each author's operands are in a choice's, a target slot's or a leaves trigger's filter" otherCandidateCounts authors
    -- The rejected side: the same atom in an entry trigger's filter, which
    -- gathers no pool.
    piker <- S.printingOf s registry "Goblin Piker"
    let atom = Filter.Type.And [Filter.Type.HasCardType CardType.Creature, Filter.Type.Measures (Measures.MkMeasures Measure.Power Comparison.AtLeast (Operand.OfEachOtherCandidate (OtherCandidates.MkOtherCandidates Measure.Power CandidateScope.SameController)))]
        planted = (S.combinedFace piker) {Face.triggeredAbilities = [CardSpec.oneEffectTrigger (TriggerCondition.Enters (EntersTrigger.matching atom)) (Effect.Draw (Draw.MkDraw (PlayerRef.InSlot Binding.you) (Quantity.Type.Literal 1) Nothing Nothing Nothing Nothing False))]}
    Spec.assertEqWith s "a planted atom in an entry trigger's filter is an offence" (otherCandidateCounts (CardSpec.survey planted)) (0, 1)
    -- And in a target slot's filter, and a chosen permanent's on the
    -- battlefield, but not in exile: chosenCandidates' exile arm never calls
    -- Filter.amongCandidates.
    let targeting =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just atom))) Seq.empty
            }
        choosing zone =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneMode (Seq.singleton (Effect.Destroy (Destroy.MkDestroy (ObjectRef.ChosenPermanents (ChosenPermanents.MkChosenPermanents atom (PlayerRef.InSlot Binding.you) HowMany.one Nothing zone Set.empty CardSelection.ByChoice Set.empty)) Regenerability.Regenerable Nothing Nothing Nothing)))
            }
    Spec.assertEqWith s "the atom in a target slot's filter is accepted" (otherCandidateCounts (CardSpec.survey targeting)) (1, 0)
    Spec.assertEqWith s "and in a battlefield choice's filter" (otherCandidateCounts (CardSpec.survey (choosing Zone.Battlefield))) (1, 0)
    Spec.assertEqWith s "and in an exile choice's filter is an offence" (otherCandidateCounts (CardSpec.survey (choosing Zone.Exile))) (0, 1)
    -- And in a static ability's battlefield set, but not in a MatchingAnywhere
    -- set, which gathers no pool: the pair differs in the Affected constructor
    -- alone.
    let statically affected =
          (S.combinedFace piker)
            { Face.staticAbilities =
                [ StaticAbility.MkStaticAbility
                    (affected atom)
                    Nothing
                    Set.empty
                    Nothing
                    Nothing
                    False
                    (NonEmpty.singleton (Modification.LoseAllAbilities Nothing))
                ]
            }
    Spec.assertEqWith s "and in a static ability's Matching set" (otherCandidateCounts (CardSpec.survey (statically Affected.Matching))) (1, 0)
    Spec.assertEqWith s "and in a MatchingAnywhere set is an offence" (otherCandidateCounts (CardSpec.survey (statically Affected.MatchingAnywhere))) (0, 1)
    -- And in a control-changing static's Matching set, which layer 2 reads
    -- without a pool: the pair differs in the modification alone.
    let stealing =
          (S.combinedFace piker)
            { Face.staticAbilities =
                [ StaticAbility.MkStaticAbility
                    (Affected.Matching atom)
                    Nothing
                    Set.empty
                    Nothing
                    Nothing
                    False
                    (NonEmpty.singleton (Modification.SetControllerToSource Nothing))
                ]
            }
    Spec.assertEqWith s "and in a control-changing static's Matching set is an offence" (otherCandidateCounts (CardSpec.survey stealing)) (0, 1)
    -- And in a graveyard choice's, the pair differing in the chooser alone:
    -- only the controller's choice gathers one pool (Resolve.Common.graveyardCards).
    let fromGraveyard chooser =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneMode (Seq.singleton (Effect.Destroy (Destroy.MkDestroy (ObjectRef.ChosenCardInGraveyard (ChosenCardInGraveyard.MkChosenCardInGraveyard chooser (ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You)) atom HowMany.one Nothing Set.empty)) Regenerability.Regenerable Nothing Nothing Nothing)))
            }
    Spec.assertEqWith s "the atom in the controller's graveyard choice is accepted" (otherCandidateCounts (CardSpec.survey (fromGraveyard Chooser.TheController))) (1, 0)
    Spec.assertEqWith s "and in each scoped player's is an offence" (otherCandidateCounts (CardSpec.survey (fromGraveyard Chooser.EachInScope))) (0, 1)
    -- And among the cards of a hidden zone, your own hand's alone: a library's
    -- are matched with no pool.
    let hidden relation zone =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneMode (Seq.singleton (Effect.Destroy (Destroy.MkDestroy (ObjectRef.EachCardInHiddenZone (EachCardInHiddenZone.MkEachCardInHiddenZone zone (ZoneScope.Scoped (PlayerScope.Related relation)) (Just atom))) Regenerability.Regenerable Nothing Nothing Nothing)))
            }
    Spec.assertEqWith s "the atom among the cards of your hand is accepted" (otherCandidateCounts (CardSpec.survey (hidden PlayerRelation.You HiddenZone.Hand))) (1, 0)
    Spec.assertEqWith s "and of each player's is an offence" (otherCandidateCounts (CardSpec.survey (hidden PlayerRelation.AnyPlayer HiddenZone.Hand))) (0, 1)
    Spec.assertEqWith s "and of your library an offence" (otherCandidateCounts (CardSpec.survey (hidden PlayerRelation.You HiddenZone.Library))) (0, 1)
  -- CR 303.4b / 607.2d's source player as IsAttackingPlayer and HeldBy name it
  -- is answerable only where Filter.Context.sourcePlayers is filled: the
  -- positions `sourceFramed` admits. Their InSlot and Among relations name a
  -- resolution's players, which no filter is baked with, so a card writing
  -- either is an offence too, with the exceptions attackedPlayerOffends states.
  Spec.it s "CR 303.4b no card asks IsAttackingPlayer or HeldBy of a player the filter cannot read" $ do
    let offenders = fmap fst (filter (Foldable.any attackedPlayerOffends . snd) pool)
    Spec.assertEqWith s "the atom names only a player its position supplies" (fmap (S.nameOf . Printing.card) offenders) []
    assertAuthors s registry pool "each author's atoms are framed" enchantedAttackedCounts [("Accursed Witch", 1), ("Archangel of Strife", 2), ("Beckoning Will-o'-Wisp", 1), ("Bitter Feud", 2), ("Bow to My Command", 1), ("Call to Arms", 2), ("Canker Abomination", 1), ("Crown of Doom", 1), ("Curse of Clinging Webs", 1), ("Curse of Echoes", 1), ("Curse of Hospitality", 1), ("Curse of the Forsaken", 1), ("Curse of Predation", 1), ("Curse of the Restless Dead", 1), ("Curse of Shaken Faith", 3), ("Curse of Silence", 1), ("Curse of Vengeance", 1), ("Fraying Sanity", 1), ("Imprison This Insolent Wretch", 1), ("Jihad", 2), ("Lost Order of Jarkeld", 2), ("Maddening Hex", 1), ("Pallimud", 1), ("Radiant Grace", 1), ("Sawhorn Nemesis", 1), ("Selective Obliteration", 5), ("Sewer Nemesis", 1), ("Skyshroud War Beast", 2), ("Tenuous Truce", 1), ("Trespasser's Curse", 1), ("Triarch Stalker", 1), ("Two Streams Facility", 1)]
    assertAuthors
      s
      registry
      pool
      "each author's slot is a resolution's"
      slotAttackedCounts
      [ ("Creepy Crawler", 1),
        ("Echoing Assault", 1),
        ("Goldengrave", 1),
        ("Namor, Atlantean King", 1),
        ("Ordruun Mentor", 1),
        ("Ramses, Assassin Lord", 1),
        ("Within Range", 1)
      ]
    -- The rejected side: the atom in a spell's scry amount, which no source
    -- frames, and an InSlot relation naming a sibling in a target slot.
    piker <- S.printingOf s registry "Goblin Piker"
    curse <- S.printingOf s registry "Curse of Hospitality"
    let counting atom =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneMode (Seq.singleton (Effect.Scry (PlayerQuantity.MkPlayerQuantity (PlayerRef.InSlot Binding.you) (Quantity.Type.Count (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.Type.And [Filter.Type.Not atom]) Aggregation.Members)))))
            }
        slotted atom =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just atom))) Seq.empty
            }
        destroying atom =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneMode (Seq.singleton (Effect.Destroy (Destroy.MkDestroy (ObjectRef.EachMatching atom) Regenerability.Regenerable Nothing Nothing Nothing)))
            }
        enchanted = Filter.Type.IsAttackingPlayer (ControllerRelation.NamedBySource SourcePlayer.Enchanted)
        inSlot = Filter.Type.IsAttackingPlayer (ControllerRelation.InSlot (SlotName.MkSlotName (Text.pack "target")))
        toTheLeft = Neighbor.MkNeighbor (Just SeatSide.Leftward) PlayerRelation.AnyPlayer
    Spec.assertEqWith s "a planted atom is an offence" (enchantedAttackedCounts (CardSpec.survey (counting enchanted))) (0, 1)
    Spec.assertBool s (attackedPlayerOffends (CardSpec.survey (counting enchanted))) "and the lint says so"
    Spec.assertBool s (not (attackedPlayerOffends (CardSpec.survey (slotted enchanted)))) "a target slot is framed by its source"
    Spec.assertBool s (attackedPlayerOffends (CardSpec.survey (slotted inSlot))) "an InSlot relation naming a sibling in a target slot is an offence"
    Spec.assertBool s (not (attackedPlayerOffends (CardSpec.survey (slotted (Filter.Type.IsAttackingPlayer (ControllerRelation.InSlot Binding.triggerPlayer)))))) "but not one naming the trigger's player"
    Spec.assertBool s (attackedPlayerOffends (CardSpec.survey (counting inSlot))) "and in an amount"
    Spec.assertBool s (not (attackedPlayerOffends (CardSpec.survey (destroying inSlot)))) "but not in an effect's own ObjectRef"
    Spec.assertBool s (attackedPlayerOffends (CardSpec.survey (destroying (Filter.Type.HeldBy Holder.Controller (ControllerRelation.InSlot (SlotName.MkSlotName (Text.pack "target"))))))) "where HeldBy's still is"
    Spec.assertBool s (attackedPlayerOffends (CardSpec.survey (destroying (Filter.Type.IsAttackingPlayer (ControllerRelation.Among Set.empty))))) "as is an Among relation"
    Spec.assertBool s (attackedPlayerOffends (CardSpec.survey (counting (Filter.Type.HeldBy Holder.Controller (ControllerRelation.NamedBySource SourcePlayer.Enchanted))))) "and HeldBy's atom is one too"
    Spec.assertBool s (attackedPlayerOffends (CardSpec.survey (counting (Filter.Type.HeldBy Holder.Controller (ControllerRelation.NamedBySource SourcePlayer.Chosen))))) "and so is the chosen player's"
    Spec.assertBool s (attackedPlayerOffends (CardSpec.survey (slotted (Filter.Type.HeldBy Holder.Controller (ControllerRelation.InSlot (SlotName.MkSlotName (Text.pack "target"))))))) "as is HeldBy's InSlot relation"
    Spec.assertBool s (attackedPlayerOffends (CardSpec.survey (counting (Filter.Type.IsPlayer (ControllerRelation.NamedBySource SourcePlayer.Enchanted))))) "and IsPlayer's enchanted player too"
    Spec.assertBool s (attackedPlayerOffends (CardSpec.survey (slotted (Filter.Type.IsPlayer (ControllerRelation.InSlot (SlotName.MkSlotName (Text.pack "target"))))))) "as is IsPlayer's InSlot relation"
    Spec.assertBool s (not (attackedPlayerOffends (CardSpec.survey (slotted (Filter.Type.IsPlayer (ControllerRelation.InSlot Binding.modeChooser)))))) "but not a target slot's mode chooser"
    Spec.assertBool s (not (attackedPlayerOffends (CardSpec.survey (S.combinedFace curse)))) "and the Curse itself is not"
    Spec.assertBool s (attackedPlayerOffends (CardSpec.survey (slotted (Filter.Type.IsAttackingPlayer (ControllerRelation.Neighbor toTheLeft Nothing))))) "an attacked player to your left is an offence"
    Spec.assertBool s (not (attackedPlayerOffends (CardSpec.survey (slotted (Filter.Type.HeldBy Holder.Controller (ControllerRelation.Neighbor toTheLeft Nothing)))))) "and HeldBy's is not"
    Spec.assertBool s (not (attackedPlayerOffends (CardSpec.survey (slotted (Filter.Type.IsPlayer (ControllerRelation.Neighbor toTheLeft Nothing)))))) "nor IsPlayer's"
  -- CR 508.3a / 508.7a. See misnamedAttackedPlayers.
  Spec.it s "CR 508.7a no attack trigger reading the attacked player names them by the creature's filter" $ do
    let offends = (/= 0) . CardSpec.surveyedWalk (Text.pack "IsAttackingPlayer") misnamedAttackedPlayers
        offenders = fmap fst (filter (Foldable.any offends . snd) pool)
    Spec.assertEqWith s "each names them by the trigger's target" (fmap (S.nameOf . Printing.card) offenders) []
    piker <- S.printingOf s registry "Goblin Piker"
    let attacking = Filter.Type.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.Opponent)
        drawing reader = (S.combinedFace piker) {Face.triggeredAbilities = [CardSpec.oneEffectTrigger (TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.creature = attacking})) (Effect.Draw (Draw.MkDraw reader (Quantity.Type.Literal 1) Nothing Nothing Nothing Nothing False))]}
    Spec.assertBool s (offends (CardSpec.survey (drawing (PlayerRef.InSlot Binding.triggerPlayer)))) "a planted reader is an offence"
    Spec.assertBool s (not (offends (CardSpec.survey (drawing (PlayerRef.Relative PlayerRelation.You))))) "and a trigger reading nobody is not"
  -- A holder's player view is answerable only where Filter.Context.holderMatches
  -- is filled, which Parun.Engine.SourceContext.framedWith fills: the
  -- positions `sourceFramed` admits. See heldByMatchingOffends.
  Spec.it s "CR 110.2 no card asks HeldByMatching outside a source-framed position" $ do
    let offenders = fmap fst (filter (Foldable.any heldByMatchingOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only where the views are supplied" (fmap (S.nameOf . Printing.card) offenders) []
    assertAuthors s registry pool "each author's atoms are framed" heldByMatchingCounts [("Admiral Beckett Brass", 1), ("Land Equilibrium", 1), ("Myth Unbound", 1), ("Out of Town", 1), ("Sheltering Prayers", 1), ("The Lorwyn Lizard", 8)]
    -- The rejected side: the atom in a spell's scry amount, which no source
    -- frames, beside the same atom in a target slot, which one does.
    piker <- S.printingOf s registry "Goblin Piker"
    let atom = Filter.Type.HeldByMatching Holder.Controller Filter.Type.LostLifeThisTurn
        counting =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneMode (Seq.singleton (Effect.Scry (PlayerQuantity.MkPlayerQuantity (PlayerRef.InSlot Binding.you) (Quantity.Type.Count (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.Type.And [Filter.Type.Not atom]) Aggregation.Members)))))
            }
        slotted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just atom))) Seq.empty
            }
    Spec.assertEqWith s "a planted atom in a scry amount is an offence" (heldByMatchingCounts (CardSpec.survey counting)) (0, 1)
    Spec.assertBool s (heldByMatchingOffends (CardSpec.survey counting)) "and the lint says so"
    Spec.assertBool s (not (heldByMatchingOffends (CardSpec.survey slotted))) "a target slot is framed by its source"
  -- Unprinted: Filter.TargetedBy outside the positions `sourceFramed` admits,
  -- where Filter.contextFor leaves stackViews empty and the atom is a silent
  -- False.
  Spec.it s "CR 115.1 no card asks TargetedBy outside a source-framed position" $ do
    let offenders = fmap fst (filter (Foldable.any targetedByOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only where the views are supplied" (fmap (S.nameOf . Printing.card) offenders) []
    assertAuthors s registry pool "each author's atoms are framed" targetedByCounts [("Dack Fayden", 1), ("Echoing Boon", 1), ("Exterminator Magmarch", 2), ("Goblin Artisans", 1), ("Orvar, the All-Form", 2)]
    -- The rejected side: the atom in a spell's scry amount, which no source
    -- frames, beside the same atom in a target slot, which one does.
    piker <- S.printingOf s registry "Goblin Piker"
    let atom = Filter.Type.TargetedBy Filter.Type.IsAbility
        counting =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneMode (Seq.singleton (Effect.Scry (PlayerQuantity.MkPlayerQuantity (PlayerRef.InSlot Binding.you) (Quantity.Type.Count (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.Type.And [Filter.Type.Not atom]) Aggregation.Members)))))
            }
        slotted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Spells (Just atom))) Seq.empty
            }
    Spec.assertEqWith s "a planted atom in a scry amount is an offence" (targetedByCounts (CardSpec.survey counting)) (0, 1)
    Spec.assertBool s (targetedByOffends (CardSpec.survey counting)) "and the lint says so"
    Spec.assertBool s (not (targetedByOffends (CardSpec.survey slotted))) "a target slot is framed by its source"
  -- Unprinted: Holder.Putter outside an entry replacement's own filter, where
  -- no putter is recorded (putterCounts).
  Spec.it s "CR 110.2a no card names a putter outside an entry replacement's own filter" $ do
    let offenders = fmap fst (filter (Foldable.any ((/= 0) . snd . putterCounts) . snd) pool)
    Spec.assertEqWith s "the atom sits only in an EntryR's matching" (fmap (S.nameOf . Printing.card) offenders) []
    assertAuthors s registry pool "each author's atoms are in an EntryR's matching" putterCounts [("Land Equilibrium", 1)]
    -- The rejected side: the atom in a target slot, beside Land
    -- Equilibrium's own.
    piker <- S.printingOf s registry "Goblin Piker"
    let slotted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just (Filter.Type.HeldBy Holder.Putter (ControllerRelation.Related PlayerRelation.You))))) Seq.empty
            }
    Spec.assertEqWith s "a planted atom in a target slot is an offence" (putterCounts (CardSpec.survey slotted)) (0, 1)
  -- CR 406.1's exiled pool and CR 401's libraries are answerable only where
  -- Filter.Context.exiledViews, libraryTopViews and libraryViews are filled, which
  -- Parun.Engine.SourceContext.framedWith fills: the positions `sourceFramed`
  -- admits, and a static grant's quality, which grantedShared admits.
  -- Filter.contextFor leaves them empty, so the anchor elsewhere is a silent
  -- False. See sourcePoolAnchorOffends.
  Spec.it s "CR 406.1 / 401.2 no card anchors Shares at the exiled pool or the library tops outside a source-framed position" $ do
    let offenders = fmap fst (filter (Foldable.any sourcePoolAnchorOffends . snd) pool)
    Spec.assertEqWith s "the anchor sits only where its pool is supplied" (fmap (S.nameOf . Printing.card) offenders) []
    assertAuthors
      s
      registry
      pool
      "each author's anchors are framed"
      sourcePoolAnchorCounts
      [ ("Ashiok's Erasure", 1),
        ("Cemetery Gatekeeper", 1),
        ("Cemetery Illuminator", 1),
        ("Cemetery Protector", 1),
        ("Circle of Confinement", 1),
        ("Circu, Dimir Lobotomist", 1),
        ("Crown of Convergence", 1),
        ("Darkstar Banisher", 1),
        ("Exclusion Ritual", 1),
        ("Extraplanar Lens", 1),
        ("Faceless Agent", 1),
        ("Adherent's Heirloom", 1), -- its seek's filter, Faceless Agent's
        ("Godsend", 1),
        ("Grimoire Thief", 1),
        ("Invader Parasite", 1),
        ("Ixalan's Binding", 1),
        ("Menagerie Curator", 1),
        ("Mindreaver", 1),
        ("Mirror Golem", 1),
        ("Mourner's Shield", 1),
        ("Semblance Anvil", 1),
        ("Skybreen", 1),
        ("Strata Scythe", 2),
        ("Thought Prison", 2)
      ]
    -- The rejected side: the anchor in a spell's scry amount, which no source
    -- frames, beside the same anchor in a target slot, which one does.
    piker <- S.printingOf s registry "Goblin Piker"
    let exiled = Filter.Type.Shares Trait.Color (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.ExiledCards SelfInclusion.IncludesCandidate (Filter.Type.And []))
        counting =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneMode (Seq.singleton (Effect.Scry (PlayerQuantity.MkPlayerQuantity (PlayerRef.InSlot Binding.you) (Quantity.Type.Count (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.Type.And [Filter.Type.Not exiled]) Aggregation.Members)))))
            }
        slotted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just exiled))) Seq.empty
            }
    Spec.assertEqWith s "a planted anchor in a scry amount is an offence" (sourcePoolAnchorCounts (CardSpec.survey counting)) (0, 1)
    Spec.assertBool s (sourcePoolAnchorOffends (CardSpec.survey counting)) "and the lint says so"
    Spec.assertEqWith s "the same anchor in a target slot is not" (sourcePoolAnchorCounts (CardSpec.survey slotted)) (1, 0)
    Spec.assertBool s (not (sourcePoolAnchorOffends (CardSpec.survey slotted))) "and the lint accepts it"
    let tops = Filter.Type.Shares Trait.Color (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.LibraryTops SelfInclusion.IncludesCandidate (Filter.Type.And []))
        countingTops =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneMode (Seq.singleton (Effect.Scry (PlayerQuantity.MkPlayerQuantity (PlayerRef.InSlot Binding.you) (Quantity.Type.Count (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.Type.And [Filter.Type.Not tops]) Aggregation.Members)))))
            }
    Spec.assertBool s (sourcePoolAnchorOffends (CardSpec.survey countingTops)) "a planted library-top anchor in a scry amount is an offence too"
    -- The static grant admits the bare quality alone: the same quality printed
    -- as a keyword is read in the OTHER object's frame, and is an offence.
    golem <- S.printingOf s registry "Mirror Golem"
    let golemFace = S.combinedFace golem
        printed = golemFace {Face.staticAbilities = [], Face.keywords = Map.singleton (Keyword.Protection (Protection.MkProtection (Filter.Type.Shares (Trait.CardType Nothing) (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.ExiledCards SelfInclusion.IncludesCandidate (Filter.Type.And []))) Nothing)) 1}
    Spec.assertEqWith s "Mirror Golem's quality printed as a keyword is an offence" (sourcePoolAnchorCounts (CardSpec.survey printed)) (0, 1)
  -- CR 303.4b's Filter.IsHostOfSource is CR 709.4a's atom one axis over again:
  -- answerable only in the positions `hostFramed` admits. See hostOfSourceOffends for the two offences.
  -- Unprinted: the mana spent read anywhere but a chosen source, where nothing
  -- fills it, or where no damage row bakes it past the resolution that paid.
  Spec.it s "CR 601.2h / 609.7a no card anchors Shares at the mana spent outside a chosen source" $ do
    let offenders = fmap fst (filter (Foldable.any spentManaAnchorOffends . snd) pool)
    Spec.assertEqWith s "the anchor sits only on a chosen source" (fmap (S.nameOf . Printing.card) offenders) []
    assertAuthors s registry pool "each author's anchor is on a chosen source" spentManaAnchorCounts [("Protective Sphere", 1)]
    -- The rejected side: the anchor in a target slot, chosen before the mana
    -- is spent (CR 601.2c, 601.2h).
    piker <- S.printingOf s registry "Goblin Piker"
    let slotted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just (Filter.Type.Shares Trait.Color Anchor.SpentMana)))) Seq.empty
            }
    Spec.assertEqWith s "a planted anchor in a target slot is an offence" (spentManaAnchorCounts (CardSpec.survey slotted)) (0, 1)
    Spec.assertBool s (spentManaAnchorOffends (CardSpec.survey slotted)) "and the lint says so"
  -- Unprinted: a slot's mana compared anywhere but a clause's own "if"; only a
  -- resolution's own context fills it (Parun.Engine.Resolve.Slots.framedByMana).
  Spec.it s "CR 106.12a no card compares colors with a slot's mana outside a clause's condition" $ do
    let offenders = fmap fst (filter (Foldable.any boundManaColorOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only in a clause's condition" (fmap (S.nameOf . Printing.card) offenders) []
    assertAuthors s registry pool "each author's atom is in a clause's condition" boundManaColorCounts [("C.A.M.P.", 1)]
    -- The rejected side: the atom in a target slot.
    piker <- S.printingOf s registry "Goblin Piker"
    let slotted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just (Filter.Type.Shares Trait.Color (Anchor.Bound Nothing Binding.producedMana))))) Seq.empty
            }
    Spec.assertEqWith s "a planted atom in a target slot is an offence" (boundManaColorCounts (CardSpec.survey slotted)) (0, 1)
    Spec.assertBool s (boundManaColorOffends (CardSpec.survey slotted)) "and the lint says so"
  Spec.it s "CR 303.4b no card asks IsHostOfSource where the source's host is unknown" $ do
    let offenders = fmap fst (filter (Foldable.any hostOfSourceOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only where the host is supplied" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: the pool authors the atom, and the cards that do are ACCEPTED
    -- here rather than skipped, every leg of the tagging among them.
    assertAuthors
      s
      registry
      pool
      "each author's atoms are framed"
      hostOfSourceCounts
      [ ("Clout of the Dominus", 2), -- Edge of the Divinity's wording
        ("Teferi's Talent", 1), -- "enchanted planeswalker", its counter's subject
        ("Vivien's Talent", 1), -- Teferi's Talent's wording
        ("Goblin Caves", 1), -- Edge of the Divinity's wording, a CR 604.2 clause on its host
        ("Goblin Shrine", 1), -- Edge of the Divinity's wording, a CR 604.2 clause on its host
        ("Earthlore", 1), -- its CR 602.5 clause
        ("Arachnus Web", 1), -- its CR 603.4 clause on its host's power
        ("Domestication", 1), -- Arachnus Web's wording
        ("Frenzied Fugue", 3), -- what its triggers do to its host
        ("Incriminating Impetus", 1), -- its entering trigger's object
        ("T-45 Power Armor", 2), -- what its trigger does to its host
        ("Tourach's Gate", 1), -- Earthlore's wording
        ("Helm of the Ghastlord", 2), -- Edge of the Divinity's wording
        ("Ray of Frost", 2), -- a CR 603.4 clause and an Effect.Tap's ObjectRef
        ("Scourge of the Nobilis", 2), -- two CR 604.2 clauses, one per colour of its host
        ("Edge of the Divinity", 2), -- a CR 604.2 clause per colour
        ("Konda's Banner", 2), -- its two static abilities' affected sets, inside AnyPermanent
        ("Favor of the Overbeing", 2), -- Edge of the Divinity's wording
        ("Gift of the Deity", 2), -- Edge of the Divinity's wording
        ("Runes of the Deus", 2), -- Edge of the Divinity's wording
        ("Shield of the Oversoul", 2), -- Edge of the Divinity's wording
        ("Steel of the Godhead", 2), -- Edge of the Divinity's wording
        ("Oppressive Rays", 1), -- a printed player ability's own effect (Parun.PlayerEffectSpec)
        ("Observed Stasis", 1), -- the ObjectRef of its removal from combat
        ("Power Artifact", 1), -- Oppressive Rays' wording: a printed player ability's own effect
        ("Robe of Stars", 1), -- "equipped creature phases out", an Effect.PhaseOut's ObjectRef
        ("Loose in the Park", 1), -- the ObjectRef of what becomes a copy
        ("Luxior, Ignited", 2), -- "equipped creature gets ... and gains", each grant's ObjectRef
        ("Pariah", 1), -- a CR 614.1 replacement row's own Filter (Parun.ReplacementSpec)
        ("Artifact Ward", 1), -- Pariah's wording: a CR 614.1 replacement row's own Filter
        ("Pariah's Shield", 1), -- Pariah's wording on an Equipment (CR 301.5a)
        ("With Great Power . . .", 1), -- Pariah's wording
        ("Kumano's Blessing", 1), -- a CR 614.1 replacement row's own Filter, `DealtDamageThisTurn` by the host
        ("Animate Dead", 1), -- the ObjectRef of its return
        ("Parasitic Implant", 1), -- the ObjectRef of its sacrifice
        ("Reality Acid", 1), -- Parasitic Implant's sacrifice, in its own leaves trigger, read off its last-known host
        ("Animate Spell", 2), -- Reality Acid's shape, an offered cast and an owner's sacrifice
        ("Bewitching Leechcraft", 1), -- a CR 603.4 tap
        ("Containment Protocol", 1), -- a CR 603.4 tap on entering, Bewitching Leechcraft's shape
        ("Malfunction", 1), -- a CR 603.4 tap
        ("Hold for Questioning", 1), -- a CR 603.4 tap on entering, Malfunction's shape
        ("Narcolepsy", 2), -- a CR 603.4 tap in a trigger on each upkeep
        ("Curse of Chains", 1), -- a tap on each upkeep, Narcolepsy's without its condition
        ("Captivating Glance", 2), -- the ObjectRef of each control change in its end-step trigger
        ("Coils of the Medusa", 1), -- the host in an IsBlocking nest of its sacrifice ability, read off its last-known host
        ("Betrothed of Fire", 1), -- the ObjectRef of its host's pump
        ("Biting Tether", 1), -- a counter put on each upkeep, Narcolepsy's shape
        ("Consuming Ferocity", 2), -- Biting Tether's counter put and a destroy of its host, in one upkeep trigger
        ("Predatory Hunger", 1), -- a counter put on its host, Biting Tether's shape in a cast trigger
        ("Stark's Ingenuity", 1), -- Predatory Hunger's shape, in a draw trigger
        ("Sadistic Glee", 1), -- Predatory Hunger's counter, in a dies trigger
        ("Vampiric Embrace", 1), -- the damager its leaves trigger asks after (CR 603.10a)
        ("Abduction", 1), -- an untap in the same entering trigger
        ("Runner's Bane", 1), -- the tap in its entering trigger
        ("Tangle Kelp", 1), -- the tap in its entering trigger, Runner's Bane's shape
        ("Carry Away", 1), -- a CR 603.4 Effect.Unattach
        ("Tamiyo's Compleation", 2), -- its tap and its unattach
        ("Bronzehide Lion", 1), -- the quoted ability its CR 611.2e return grants
        ("Freed from the Real", 2), -- an activated tap and untap
        ("Instill Energy", 1), -- an activated untap
        ("Aura of Dominion", 1), -- Instill Energy's activated untap, its cost a tap of a creature
        ("Burden of Guilt", 1), -- an activated tap
        ("Pooling Venom", 1), -- an activated destroy of its host
        ("Infinite Reflection", 1), -- a CR 707.5 copy entry, read as Pariah's is
        ("Mirrormind Crown", 1), -- a CR 614.1a token row's copied permanent, read as Pariah's is
        ("Moonlit Meditation", 1), -- Mirrormind Crown's token row, through an Aura
        ("Firebreathing", 1), -- an activated pump
        ("Fiery Mantle", 1), -- Firebreathing's wording
        ("Manacles of Decay", 2), -- Firebreathing's shape with -1/-1, and an activated can't-block prohibition on its host
        ("Shadow Lance", 1), -- Firebreathing's pump, for {1}{B} and +2/+2
        ("Nature's Kiss", 1), -- Shadow Lance's pump, for {1} and the top card of its controller's graveyard and +1/+1
        ("Adventuring Gear", 1), -- Firebreathing's pump, from a landfall trigger
        ("Skyclave Pick-Axe", 1), -- Adventuring Gear's wording
        ("Leering Emblem", 1), -- Adventuring Gear's pump on an Equipment's host, from a cast trigger
        ("Shiv's Embrace", 1), -- Firebreathing's wording
        ("Ghitu Firebreathing", 1), -- Firebreathing's wording
        ("Dragon Breath", 1), -- Firebreathing's wording
        ("Demonspine Whip", 1), -- Firebreathing's wording, on an Equipment's host
        ("Blessing", 1), -- Firebreathing's shape, its pump +1/+1
        ("Flowstone Blade", 1), -- Firebreathing's shape, its pump +1/-1
        ("Regeneration", 1), -- a loop whose member its shield names
        ("Fortitude", 1), -- Regeneration's wording, its cost a Forest sacrifice
        ("Ring of Xathrid", 2), -- Regeneration's wording, through an Equipment
        ("Gaea's Embrace", 1), -- Regeneration's wording
        ("Serpent Skin", 1), -- Regeneration's wording
        ("Blessing of Leeches", 1), -- Regeneration's wording
        ("Nurturing Licid", 1), -- Blessing of Leeches' regeneration, on its own activated ability
        ("Jolrael's Favor", 1), -- Regeneration's wording, for {1}{G}
        ("Genju of the Cedars", 4), -- an activated animation of its host, one atom per modification
        ("Genju of the Falls", 5), -- an activated animation of its host, one atom per modification
        ("Genju of the Fens", 5), -- an activated animation of its host, one atom per modification
        ("Genju of the Fields", 5), -- an activated animation of its host, one atom per modification
        ("Genju of the Realm", 5), -- an activated animation of its host, one atom per modification
        ("Genju of the Spires", 4), -- an activated animation of its host, one atom per modification
        ("Claustrophobia", 1), -- Bewitching Leechcraft's entering tap
        ("Charmed Sleep", 1), -- Claustrophobia's wording
        ("Encase in Ice", 1), -- Claustrophobia's wording
        ("Mystic Restraints", 1), -- Claustrophobia's wording
        ("Motion Sickness", 1), -- Claustrophobia's wording
        ("Last Voyage of the _____", 1), -- its leaving trigger's object
        ("Paralyze", 1), -- the entering tap
        ("Chromatic Armor", 1), -- the recipient of its damage prevention
        ("Dance of the Dead", 1), -- Animate Dead's return
        ("Mark of Eviction", 2), -- an upkeep trigger's return of its host and the Auras attached to it
        ("Cooped Up", 1), -- an activated exile of its host
        ("Flickerform", 1), -- a ForEach over its host, in an activated exile
        ("Sigarda's Imprisonment", 1), -- Cooped Up's wording
        ("De-evolve", 1), -- an upkeep trigger's exile of its host
        ("Caught in the Brights", 1), -- a Vehicle-attacks trigger's exile of its host
        ("Yoke of the Damned", 1), -- a dies trigger's destroy of its host
        ("Parallax Dementia", 1), -- Reality Acid's leaves trigger, destroying its last-known host
        ("Waterknot", 1), -- Claustrophobia's wording
        ("Sleep Paralysis", 1), -- Claustrophobia's wording
        ("Capture Sphere", 1), -- Claustrophobia's wording
        ("Fall from Favor", 1), -- Claustrophobia's entering tap
        ("Bitter Chill", 1), -- Claustrophobia's wording
        ("Sleeping Potion", 1), -- Claustrophobia's wording
        ("Psychic Overload", 1), -- Claustrophobia's wording
        ("Melancholy", 1), -- Claustrophobia's wording
        ("Thirst", 1), -- Melancholy's wording
        ("Wellspring", 3), -- the entering and the upkeep control change, and the untap, of its host
        ("Castaway's Despair", 1), -- Claustrophobia's wording
        ("Mesmerizing Dose", 1), -- Claustrophobia's entering tap, before a proliferate
        ("Blossombind", 1), -- Claustrophobia's wording
        ("Unquenchable Thirst", 1), -- Claustrophobia's wording, behind a Desert check
        ("So Shiny", 1), -- Claustrophobia's tap, behind a token check
        ("Frozen in Ice", 1), -- Claustrophobia's wording
        ("Starlight Snare", 1), -- Claustrophobia's wording
        ("Winter's Rest", 1), -- Claustrophobia's wording
        ("Ringing Strike Mastery", 1), -- Claustrophobia's wording
        ("Singing Bell Strike", 1), -- Ringing Strike Mastery's wording
        ("Tractor Beam", 1), -- Claustrophobia's entering tap
        ("Marooned", 1), -- Claustrophobia's tap, behind a paid gate
        ("Weakstone's Subjugation", 1), -- Marooned's wording
        ("Infinite Coursework", 2), -- Claustrophobia's tap, and the Effect.Undesignate beside it
        ("Artificer's Hex", 2), -- its intervening "if" and the destruction it gates
        ("Armor of Faith", 1), -- an activated ability pumping the Aura's host
        ("Vanishing", 1), -- Armor of Faith's activated ability, a phase-out of the Aura's host
        ("Holy Armor", 1), -- the same, with +0/+1
        ("Torture", 1), -- an activated ability putting a counter on it
        ("Daily Regimen", 1), -- Torture's shape, a +1/+1 counter
        ("Krasis Incubation", 1), -- Torture's wording, its host kept when the Aura returns as a cost
        ("The Brute", 1), -- an activated ability regenerating it
        ("Strands of Undeath", 1), -- The Brute's wording
        ("Carapace", 1), -- the same, with the Aura sacrificed as the cost (CR 113.7a)
        ("Thrull Retainer", 1), -- the same as Carapace
        ("Stamina", 1), -- the same as Carapace
        ("Briar Shield", 1), -- Carapace's sacrifice cost, its pump's ref the host
        ("Kithkin Armor", 1), -- Carapace's sacrifice cost, its damage prevention's ref the host
        ("Dark Privilege", 1), -- The Brute's regenerate, paid by sacrificing a creature, its ForEach's ref the host
        ("Sun Clasp", 1), -- an activated return of it to its owner's hand
        ("Soul Channeling", 1), -- Strands of Undeath's regenerate, paid with life
        ("Keldon Mantle", 3), -- Strands of Undeath's regenerate, Armor of Faith's pump, and the pump's keyword sibling
        ("Crown of Flames", 1), -- Armor of Faith's pump, with +1/+0
        ("Prismatic Ward", 1), -- a CR 614.1 replacement row's own Filter, as Pariah's
        ("Inviolability", 1), -- a CR 614.1 replacement row's own Filter, as Prismatic Ward's
        ("Treacherous Link", 1), -- a CR 614.1 replacement row's own Filter, as Inviolability's
        ("Enchanted River's Grasp", 2), -- its entering tap and counter removal
        ("Honest Work", 2), -- Enchanted River's Grasp's wording
        ("Stunning Strike", 2), -- its entering tap and removal from combat
        ("Flood the Engine", 1), -- Enchanted River's Grasp's entering tap
        ("Stop Cold", 1), -- Flood the Engine's wording
        ("Silken Strength", 1), -- Abduction's entering untap
        ("Triclopean Sight", 1), -- Abduction's entering untap
        ("Super Speed", 1), -- a pump in the entering trigger, as Abduction's untap
        ("Uneasy Alliance", 1), -- an activated exile of it, the Aura sacrificed as Carapace's is
        ("Spiral into Solitude", 1), -- Uneasy Alliance's wording
        ("Choking Restraints", 1), -- Uneasy Alliance's exile of its host, the Aura sacrificed as the cost
        ("Ghostly Wings", 1), -- an activated ability returning its host to its owner's hand
        ("Phantom Wings", 1), -- Ghostly Wings's return
        ("Disappear", 1), -- Ghostly Wings's return of its host, with its own Aura
        ("Gilt-Leaf's Embrace", 2), -- two keywords in the entering trigger, as Super Speed's pump
        ("Aquitect's Defenses", 1), -- hexproof in the entering trigger, as Super Speed's first strike
        ("Path to Redemption", 1), -- Spiral into Solitude's wording
        ("Watery Grasp", 1), -- an activated ability shuffling it into its owner's library
        ("Sleep Magic", 1), -- Claustrophobia's entering tap
        ("Stay Hidden, Stay Silent", 2), -- Claustrophobia's entering tap and Watery Grasp's shuffle
        ("Stuck in Summoner's Sanctum", 1), -- Tractor Beam's entering tap
        ("Fire-Rim Form", 1), -- Super Speed's wording
        ("Captain's Tutelage", 1), -- Super Speed's wording
        ("Military Discipline", 1), -- Super Speed's wording
        ("Colossification", 1), -- Claustrophobia's entering tap
        ("Kitnap", 2), -- Claustrophobia's entering tap and the stun counters the gift gates
        ("Fae Flight", 1), -- Aquitect's Defenses' entering hexproof
        ("Convenient Target", 1), -- a loop over its host, suspecting it in the entering trigger
        ("Dramatic Accusation", 2), -- Stay Hidden, Stay Silent's tap and shuffle
        ("Airtight Alibi", 3), -- Abduction's entering untap, Fae Flight's hexproof and an unsuspecting
        ("Sleep with the Fishes", 1), -- Claustrophobia's entering tap, before a token
        ("Crackling Emergence", 1), -- Pariah's replacement row, on a destruction
        ("Harmonious Emergence", 1), -- Crackling Emergence's wording
        ("Cradle of Safety", 1), -- Aquitect's Defenses' entering hexproof
        ("Accelerated Evolution", 1), -- Aquitect's Defenses' entering hexproof
        ("Saving Grace", 1), -- Aquitect's Defenses' entering trigger, redirecting damage to its host
        ("Candletrap", 1), -- Path to Redemption's wording, an exile behind coven
        ("Bind the Monster", 1), -- Claustrophobia's entering tap
        ("Bubble Snare", 1), -- Claustrophobia's entering tap, behind kicker
        ("Aspect of Manticore", 1), -- first strike in the entering trigger, as Super Speed's pump
        ("Starlit Mantle", 1), -- Aquitect's Defenses' entering hexproof
        ("Sentinel's Mark", 1), -- Aquitect's Defenses' entering lifelink
        ("Dreadful Apathy", 1), -- Cooped Up's wording
        ("Wings of Hubris", 2), -- a stored evasion's class and a delayed sacrifice, the Equipment sacrificed as Carapace's is
        ("Ephara's Enlightenment", 1), -- an entering trigger putting a counter on its host
        ("Forced Adaptation", 1), -- De-evolve's upkeep trigger, putting a counter on its host
        ("Glistening Oil", 1), -- Forced Adaptation's upkeep put, its counter a -1/-1
        ("Crab Umbra", 1), -- Instill Energy's activated untap
        ("Unscythe, Killer of Kings", 1), -- a dies trigger's departed permanent, its host looked back at (CR 603.10a)
        ("Scythe of the Wretched", 1), -- Unscythe's dies trigger
        ("Flowstone Embrace", 1), -- Armor of Faith's activated pump
        ("Mistform Mask", 1), -- Armor of Faith's activated ability, a creature-type change on the Aura's host
        ("Quiet Disrepair", 1), -- Artificer's Hex's upkeep destruction, as one mode
        ("Second Wind", 2), -- Instill Energy's activated untap, and a tap beside it
        ("Level Up", 1), -- an entering trigger putting a counter on its host, Ephara's Enlightenment's position
        ("Seismic Tutelage", 1), -- an entering trigger putting a counter on its host, Ephara's Enlightenment's position
        ("Mantle of Leadership", 1), -- an entering trigger pumping its host, Ephara's Enlightenment's position
        ("Spellweaver Volute", 2), -- its exile and the other card its re-attach chooses
        ("Stonehands", 1), -- Crown of Flames's wording
        ("Utter Insignificance", 1), -- Cooped Up's wording
        ("Soul Kiss", 1), -- Armor of Faith's activated pump, for {B} and 1 life, three times each turn
        ("Cocoon", 3), -- an entering trigger's tap, and its upkeep trigger's counter put and flying grant on its host
        ("Dream Coat", 1), -- an activated ability recolouring its host, Armor of Faith's shape
        -- What each does to its host, or excludes it from, once it has left.
        ("Assault Suit", 2),
        ("Awakened Awareness", 1),
        ("Blade of the Bloodchief", 4),
        ("Bronze Cudgels", 1),
        ("Earthbind", 2),
        ("Erebos's Emissary", 1),
        ("Everflame Eidolon", 1),
        ("Fatal Attraction", 2),
        ("Fylgja", 1),
        ("Gelid Shackles", 1),
        ("Ghost Lantern", 1),
        ("Hand of Vecna", 1),
        ("Historian's Wisdom", 2),
        ("Howl of the Hunt", 2),
        ("Hydra's Growth", 2),
        ("Junk Jet", 1),
        ("Krovikan Plague", 1),
        ("Locked in the Cemetery", 1),
        ("Lost Jitte", 1),
        ("Maze's Mantle", 2),
        ("Mob Mentality", 1),
        ("Nature's Chosen", 1),
        ("Nettling Curse", 1),
        ("Ocular Halo", 1),
        ("Pemmin's Aura", 5),
        ("Plasma Caster", 1),
        ("Primal Cocoon", 1),
        ("Redemption Arc", 1),
        ("Ring of Evos Isle", 2),
        ("Ring of Kalonia", 1),
        ("Ring of Thune", 1),
        ("Ring of Valkas", 1),
        ("Roots", 1),
        ("Shape of the Wiitigo", 2),
        ("Shattered Ego", 1),
        ("Sporogenic Infection", 1),
        ("Sting, the Glinting Dagger", 1),
        ("Sword of the Paruns", 2),
        ("Synthetic Tethering Charm", 1),
        ("Tarrian's Soulcleaver", 1),
        ("Thirsting Axe", 2),
        ("Tilonalli's Crown", 1),
        ("Umezawa's Jitte", 1),
        ("Venarian Gold", 2),
        ("Volition Reins", 2),
        ("Ward of Piety", 1),
        ("Weight of Conscience", 1)
      ]
    -- The rejected side, which the sweep above cannot show while the pool has no
    -- offender: the same atom planted in a SPELL's target slot -- the position a
    -- card author would most plausibly reach for -- IS counted as elsewhere.
    piker <- S.printingOf s registry "Goblin Piker"
    let buried = Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not Filter.Type.IsHostOfSource]]
        planted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just buried))) Seq.empty
            }
    Spec.assertEqWith s "a planted atom is an offence" (hostOfSourceCounts (CardSpec.survey planted)) (0, 1)
    Spec.assertBool s (hostOfSourceOffends (CardSpec.survey planted)) "and the lint says so"
    -- A PERMANENT's trigger condition is source-framed, but CR 704.5n has
    -- unattached an Equipment before a CR 603.10a look-back is matched, so it
    -- is refused.
    let onTrigger = (S.combinedFace piker) {Face.triggeredAbilities = [CardSpec.oneEffectTrigger (TriggerCondition.Enters (EntersTrigger.matching buried)) (Effect.Draw (Draw.MkDraw (PlayerRef.InSlot Binding.you) (Quantity.Type.Literal 1) Nothing Nothing Nothing Nothing False))]}
    Spec.assertEqWith s "a trigger condition asking it is an offence too" (hostOfSourceCounts (CardSpec.survey onTrigger)) (0, 1)
    -- CastOffer.payingInstead carries SlotlessCostFramed and is paid framed by
    -- the OFFERED card (Parun.Engine.Resolve.Effect.offerCastOnce), so neither the
    -- host nor a chosen value of the offering object answers there.
    Spec.assertEqWith s "an offer's cost is not source-framed" (sourceFramed CardSpec.SlotlessCostFramed, hostFramed CardSpec.SlotlessCostFramed) (False, False)
    -- A stored evasion's blocker half is matched in the attacker's frame
    -- (Projection.pairwiseContext), so it is refused where its class is admitted.
    wings <- S.printingOf s registry "Wings of Hubris"
    let evading = Mint.oneMode (Seq.singleton (Effect.ForbidBeingBlocked (ForbidBeingBlocked.MkForbidBeingBlocked Duration.UntilEndOfTurn Filter.Type.IsHostOfSource buried 0)))
        doctored = (S.combinedFace wings) {Face.activatedAbilities = fmap (\a -> a {ActivatedAbility.modal = evading}) (Face.activatedAbilities (S.combinedFace wings))}
    Spec.assertEqWith s "an evasion's blockers asking it are an offence" (hostOfSourceCounts (CardSpec.survey doctored)) (1, 1)
  -- CR 613.4c's "it": the atoms aimed at a quantity's object are answerable only
  -- in a Count's filter, a damage tally's source filter, a damage pattern's
  -- recipient, or a static hexproof or protection grant's quality naming its
  -- receiver. See evaluatedOffends.
  Spec.it s "CR 613.4c no card asks an evaluated-object atom outside a Count, a damage tally, a damage pattern's recipient or a static hexproof or protection grant" $ do
    let offenders = fmap fst (filter (Foldable.any evaluatedOffends . snd) pool)
    Spec.assertEqWith s "the atom sits only in a Count's, a damage tally's, a damage recipient's or a keyword grant's filter" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: Thran Power Suit writes it twice, once per half of its pump.
    suit <- S.printingOf s registry "Thran Power Suit"
    Spec.assertEqWith s "Thran Power Suit's two atoms are both in Counts" (evaluatedCounts (CardSpec.survey (S.combinedFace suit))) (2, 2)
    -- Coat of Arms writes IsEvaluated and the Evaluated anchor once per half.
    coat <- S.printingOf s registry "Coat of Arms"
    Spec.assertEqWith s "Coat of Arms' four atoms are all in Counts" (evaluatedCounts (CardSpec.survey (S.combinedFace coat))) (4, 4)
    -- Blazing Effigy writes IsEvaluated once, in its damage tally's source filter.
    effigy <- S.printingOf s registry "Blazing Effigy"
    Spec.assertEqWith s "Blazing Effigy's atom is in its damage tally" (evaluatedCounts (CardSpec.survey (S.combinedFace effigy))) (1, 1)
    -- Well-Laid Plans writes IsEvaluated and the Evaluated anchor in its
    -- prevention's recipient filter.
    plans <- S.printingOf s registry "Well-Laid Plans"
    Spec.assertEqWith s "Well-Laid Plans' atoms are in its damage recipient" (evaluatedCounts (CardSpec.survey (S.combinedFace plans))) (2, 2)
    -- Earnest Fellowship writes the Evaluated anchor once, in its grant's
    -- quality; the same quality printed as a keyword is an offence.
    fellowship <- S.printingOf s registry "Earnest Fellowship"
    Spec.assertEqWith s "Earnest Fellowship's atom is in its grant" (evaluatedCounts (CardSpec.survey (S.combinedFace fellowship))) (1, 1)
    Spec.assertEqWith s "Earnest Fellowship's quality printed as a keyword is an offence" (evaluatedCounts (CardSpec.survey (printedFellowship fellowship))) (0, 1)
    -- The atom buried in an admitted grant's group is an offence: the bake
    -- matches the group with no evaluated object.
    Spec.assertBool s (evaluatedOffends (CardSpec.survey (groupedFellowship fellowship (Filter.Type.Shares Trait.Color Anchor.Evaluated)))) "the quality buried in a granted group is an offence"
    Spec.assertEqWith s "an atom in a granted group is an offence" (evaluatedCounts (CardSpec.survey (groupedFellowship fellowship (Filter.Type.IsAttachedTo Anchor.Evaluated)))) (0, 1)
    -- The rejected side: the same atom planted in a target slot.
    piker <- S.printingOf s registry "Goblin Piker"
    let buried = Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not (Filter.Type.IsAttachedTo Anchor.Evaluated)]]
        planted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just buried))) Seq.empty
            }
    Spec.assertEqWith s "a planted atom is outside every Count" (evaluatedCounts (CardSpec.survey planted)) (0, 1)
    Spec.assertBool s (evaluatedOffends (CardSpec.survey planted)) "and the lint says so"
    let others = Filter.Type.And [Filter.Type.Not Filter.Type.IsEvaluated, Filter.Type.Shares Trait.CreatureType Anchor.Evaluated]
        plantedOthers =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just others))) Seq.empty
            }
    Spec.assertEqWith s "Coat of Arms' two atoms planted are outside every Count" (evaluatedCounts (CardSpec.survey plantedOthers)) (0, 2)
  -- A pair Filter.matches has no reading for answers False wherever it sits,
  -- so it is rejected outright rather than by position. Unprinted: the card
  -- that needs such a pair adds its reading.
  Spec.it s "no card writes a Shares, IsAttachedTo, IsPairedWith, IsBlockPartnerOf or HasChosenColor anchor the filter context carries no values for" $ do
    let encodedFace = CardSpec.encodeFace
        offenders = fmap fst (filter (Foldable.any unreadAnchorOffends . snd) pool)
    Spec.assertEqWith s "every anchored atom has a reading" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: the pool writes the atoms the sweep is about.
    Spec.assertBool s (Foldable.sum (fmap (snd . surveyedUnreadAnchors) (Foldable.concatMap snd pool)) > 10) "the pool writes anchored atoms"
    -- Shares Color Evaluated has a reading (a damage pattern's recipient), so
    -- Earnest Fellowship's quality printed as a keyword is fenced by position
    -- instead, in the CR 613.4c evaluated-object lint.
    fellowship <- S.printingOf s registry "Earnest Fellowship"
    Spec.assertBool s (not (unreadAnchorOffends (CardSpec.survey (printedFellowship fellowship)))) "Earnest Fellowship's quality printed as a keyword has a reading"
    Spec.assertBool s (evaluatedOffends (CardSpec.survey (printedFellowship fellowship))) "and is out of position"
    -- The rejected side: an owner shared with a group anchor, planted in a
    -- target slot, beside a read pair that is not counted.
    piker <- S.printingOf s registry "Goblin Piker"
    let slot = SlotName.MkSlotName (Text.pack "target")
        plantedWith atom =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton slot (TargetSlot.required Pool.Creatures (Just (Filter.Type.And [Filter.Type.Not atom])))) Seq.empty
            }
    Spec.assertEqWith s "a planted Shares Owner AnyPermanent is unread" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.Shares Trait.Owner (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.Type.And [])))))) (1, 1)
    Spec.assertEqWith s "a planted Shares CreatureType EachPermanent is unread" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.Shares Trait.CreatureType (Anchor.AnyObject GroupQuantifier.EachMember AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.Type.And [])))))) (1, 1)
    Spec.assertEqWith s "a planted Shares CreatureType EachBound is read" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.Shares Trait.CreatureType (Anchor.AnyObject GroupQuantifier.EachMember (AnchorPool.BoundAt slot) SelfInclusion.IncludesCandidate (Filter.Type.And [])))))) (0, 1)
    Spec.assertEqWith s "a planted Shares Color MostCommonPermanent is read" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.Shares Trait.Color (Anchor.AnyObject (GroupQuantifier.MostCommon Ties.TiesIncluded) AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.Type.And [])))))) (0, 1)
    Spec.assertEqWith s "a planted Shares Color MostCommonExiledCard is unread" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.Shares Trait.Color (Anchor.AnyObject (GroupQuantifier.MostCommon Ties.TiesIncluded) AnchorPool.ExiledCards SelfInclusion.IncludesCandidate (Filter.Type.And [])))))) (1, 1)
    Spec.assertEqWith s "a planted Shares Color CommonToEachPermanent is read" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.Shares Trait.Color (Anchor.AnyObject GroupQuantifier.CommonToEach AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.Type.And [])))))) (0, 1)
    Spec.assertEqWith s "a planted Shares Color CommonToEachExiledCard is unread" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.Shares Trait.Color (Anchor.AnyObject GroupQuantifier.CommonToEach AnchorPool.ExiledCards SelfInclusion.IncludesCandidate (Filter.Type.And [])))))) (1, 1)
    Spec.assertEqWith s "a planted Shares Color LatestSpellCastThisTurn is read" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.Shares Trait.Color (Anchor.AnyObject GroupQuantifier.LatestMember AnchorPool.SpellsCastThisTurn SelfInclusion.IncludesCandidate (Filter.Type.And [])))))) (0, 1)
    Spec.assertEqWith s "a planted Shares Color LatestPermanent is unread" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.Shares Trait.Color (Anchor.AnyObject GroupQuantifier.LatestMember AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.Type.And [])))))) (1, 1)
    Spec.assertEqWith s "a planted Shares Color Bound is read" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.Shares Trait.Color (Anchor.Bound Nothing slot))))) (0, 1)
    Spec.assertEqWith s "a planted HasChosenColor at UniquelyMostCommonPermanent is read" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.HasChosenColor (Just (Anchor.AnyObject (GroupQuantifier.MostCommon Ties.TiesExcluded) AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.Type.And []))))))) (0, 1)
    Spec.assertEqWith s "a planted HasChosenColor at UniquelyMostCommonExiledCard is unread" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.HasChosenColor (Just (Anchor.AnyObject (GroupQuantifier.MostCommon Ties.TiesExcluded) AnchorPool.ExiledCards SelfInclusion.IncludesCandidate (Filter.Type.And []))))))) (1, 1)
    Spec.assertEqWith s "a planted bare HasChosenColor is no anchored atom" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.HasChosenColor Nothing)))) (0, 0)
    Spec.assertEqWith s "a planted IsAttachedTo AnyPermanent is unread" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.IsAttachedTo (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.Type.And [])))))) (1, 1)
    Spec.assertEqWith s "a planted IsAttachedTo Bound is read" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.IsAttachedTo (Anchor.Bound Nothing slot))))) (0, 1)
    Spec.assertEqWith s "a planted Shares Name Bound is read" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.Shares Trait.Name (Anchor.Bound Nothing slot))))) (0, 1)
    Spec.assertEqWith s "a planted Shares CreatureType at a Bound narrowed to the candidate's controller is read" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.Shares Trait.CreatureType (Anchor.Bound (Just Holder.Controller) slot))))) (0, 1)
    Spec.assertEqWith s "a planted Shares Name at one is unread" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.Shares Trait.Name (Anchor.Bound (Just Holder.Controller) slot))))) (1, 1)
    Spec.assertEqWith s "a planted Shares CreatureType at a Bound narrowed to the candidate's owner is unread" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.Shares Trait.CreatureType (Anchor.Bound (Just Holder.Owner) slot))))) (1, 1)
    Spec.assertEqWith s "a planted IsAttachedTo at a narrowed Bound is unread" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.IsAttachedTo (Anchor.Bound (Just Holder.Controller) slot))))) (1, 1)
    Spec.assertEqWith s "a planted IsPairedWith Bound is read" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.IsPairedWith (Anchor.Bound Nothing slot))))) (0, 1)
    Spec.assertEqWith s "a planted IsPairedWith Evaluated is unread" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.IsPairedWith Anchor.Evaluated)))) (1, 1)
    Spec.assertEqWith s "a planted IsBlockPartnerOf Bound is read" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.IsBlockPartnerOf (Anchor.Bound Nothing slot) BlockRole.Attacker)))) (0, 1)
    Spec.assertEqWith s "a planted IsBlockPartnerOf Evaluated is unread" (unreadAnchorCounts (encodedFace (plantedWith (Filter.Type.IsBlockPartnerOf Anchor.Evaluated BlockRole.Attacker)))) (1, 1)
  -- CR 702.33d: a kicker tally names one of the face's OWN kicker keywords,
  -- joined to Parun.Engine.Cast's per-keyword map by structural equality. See
  -- timesPaidOffends for why this is read off the encoding.
  Spec.it s "CR 702.33d every kicker tally names a cost its face prints" $ do
    let offenders = fmap fst (filter (Foldable.any timesPaidOffends . snd) pool)
    Spec.assertEqWith s "no card counts a kicker cost its face never prints" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: the pool authors the arm, and the cards that do are ACCEPTED
    -- here rather than swept past. Gnarlid Pack counts its multikicker once and
    -- Sunscape Battlemage its two CR 702.33b kickers once each.
    gnarlid <- S.printingOf s registry "Gnarlid Pack"
    sunscape <- S.printingOf s registry "Sunscape Battlemage"
    let tallies = Foldable.length . timesPaidKeywords . CardSpec.encodeFace . S.combinedFace
    Spec.assertEqWith s "the pool writes three tallies for this lint to be about" (fmap tallies [gnarlid, sunscape]) [1, 2]
    -- The REJECTING direction, as faces differing from the printed one in the
    -- kicker cost ALONE: Gnarlid Pack's {1}{G} respelled {G}{1} is a different Map
    -- key, so the tally reads 0 for the life of the game.
    let face = S.combinedFace gnarlid
        reverseMana cost = cost {Cost.Type.mana = fmap (\(ManaCost.MkManaCost symbols) -> ManaCost.MkManaCost (reverse symbols)) (Cost.Type.mana cost)}
        respell keyword = case keyword of
          Keyword.Multikicker cost -> Keyword.Multikicker (reverseMana cost)
          Keyword.StickerKicker cost -> Keyword.StickerKicker (reverseMana cost)
          _ -> keyword
    Spec.assertBool s (not (timesPaidOffends (CardSpec.survey face))) "the control: Gnarlid Pack as printed is accepted"
    Spec.assertBool s (timesPaidOffends (CardSpec.survey (face {Face.keywords = Map.mapKeys respell (Face.keywords face)}))) "a reordered multikicker cost is rejected"
    Spec.assertBool s (timesPaidOffends (CardSpec.survey (face {Face.keywords = Map.empty}))) "and so is a face that counts a kicker it prints none of"
    burst <- S.printingOf s registry "Burst Lightning"
    Spec.assertBool s (not (timesPaidOffends (CardSpec.survey (S.combinedFace burst)))) "the control: Burst Lightning's Printed Kicker reading is accepted"
    Spec.assertBool s (timesPaidOffends (CardSpec.survey ((S.combinedFace burst) {Face.keywords = Map.empty}))) "and rejected on a face printing no kicker"
    scrapshooter <- S.printingOf s registry "Scrapshooter"
    Spec.assertBool s (not (timesPaidOffends (CardSpec.survey (S.combinedFace scrapshooter)))) "the control: Scrapshooter's Printed Gift reading is accepted"
    Spec.assertBool s (timesPaidOffends (CardSpec.survey ((S.combinedFace scrapshooter) {Face.keywords = Map.empty}))) "and rejected on a face printing no gift"
  -- CR 702.122d's and 702.196b's Filter.CantPayKeywordCost is the one atom here
  -- that no card may write ANYWHERE: it is answerable only where
  -- Parun.Engine.Cost.tapCandidates gathers the prohibition, and is minted only
  -- by the keywords' own cost builders, which confines each rule to its
  -- keyword's cost, the same cost components being printable outside one
  -- (data/cards/synthetic-crewed-battery.json).
  Spec.it s "CR 702.122d no card asks CantPayKeywordCost" $ do
    let authors tag = fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any ((/= 0) . CardSpec.surveyedAtoms tag) . snd) pool)
    Spec.assertEqWith s "the pool authors the atom nowhere" (authors cantPayKeywordCostTag) []
    -- NOT vacuous in the way an unreachable sweep would be: the tag the sweep
    -- counts is the atom's own wire name, so a renamed constructor fails here
    -- rather than passing by counting nothing.
    Spec.assertEqWith
      s
      "and that tag is what the atom encodes as"
      (jsonAtoms cantPayKeywordCostTag (Codec.encode (Filter.Codec.codec Keyword.Codec.codec) (Filter.Type.CantPayKeywordCost KeywordCostPart.Crew)))
      1
    -- The traversal reaches a card's filters at all, which the zero above cannot
    -- show: the same sweep over an atom the pool DOES author is non-zero.
    Spec.assertBool
      s
      (not (Foldable.null (authors (Text.pack "HasCardType"))))
      "and the sweep reaches the filters a card does write"
  -- CR 601.2c: Filter.IsTarget reads the targets a cast or an activation
  -- stamped, so it is answerable in the cost that announcement pays, and in a
  -- damage recipient's qualifier or a damage shield's described recipient,
  -- framed with the deal-time targets of the spell or ability dealing it, and a
  -- silent False elsewhere (isTargetStrays).
  Spec.it s "CR 601.2c no card asks IsTarget outside a cost an announcement pays or a damage recipient" $ do
    Spec.assertEqWith s "no card asks IsTarget where nothing stamps the targets" (fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any isTargetOffends . snd) pool)) []
    edict <- S.printingOf s registry "Synthetic Spiteful Edict"
    rite <- S.printingOf s registry "Synthetic Spiteful Rite"
    altar <- S.printingOf s registry "Synthetic Spiteful Altar"
    let atoms = jsonAtoms isTargetTag . CardSpec.encodeFace . S.combinedFace
    imodane <- S.printingOf s registry "Imodane, the Pyrohammer"
    silhouette <- S.printingOf s registry "Silhouette"
    Spec.assertEqWith s "and the added, additional and activation costs and the damage recipients that ask it are accepted" (fmap atoms [edict, rite, altar, imodane, silhouette], fmap (isTargetOffends . CardSpec.survey . S.combinedFace) [edict, rite, altar, imodane, silhouette]) ([1, 1, 1, 1, 1], [False, False, False, False, False])
    piker <- S.printingOf s registry "Goblin Piker"
    let planted = (S.combinedFace piker) {Face.spell = Mint.oneMode (Seq.singleton (Effect.Destroy (Destroy.MkDestroy (ObjectRef.EachMatching (Filter.Type.Not Filter.Type.IsTarget)) Regenerability.Regenerable Nothing Nothing Nothing)))}
    Spec.assertBool s (isTargetOffends (CardSpec.survey planted)) "the same atom in an effect's filter is an offence"
  -- Filter.AmountBound is a passage a payment drops from what a spell targets
  -- (CR 601.2c). A filter stored past its resolution would need it baked first
  -- (Parun.Engine.Filter.bakeBound).
  Spec.it s "CR 601.2c no card asks AmountBound outside its spell's target slots" $ do
    Spec.assertEqWith s "no card asks AmountBound elsewhere" (fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any amountBoundOffends . snd) pool)) []
    blow <- S.printingOf s registry "Cleaver Blow"
    Spec.assertEqWith s "Cleaver Blow asks it thrice" (jsonAtoms (Text.pack "AmountBound") (CardSpec.encodeFace (S.combinedFace blow))) 3
    let planted = (S.combinedFace blow) {Face.spell = Mint.oneMode (Seq.singleton (Effect.Destroy (Destroy.MkDestroy (ObjectRef.EachMatching (Filter.Type.AmountBound (SlotName.MkSlotName (Text.pack "thatOptionalCost1")))) Regenerability.Regenerable Nothing Nothing Nothing)))}
    Spec.assertBool s (amountBoundOffends (CardSpec.survey planted)) "the same atom in an effect's filter is an offence"
  -- CR 115.10a's Filter.IsBound is unanswerable in CR 400.11c's wish filter,
  -- whose candidates are printed faces rather than objects in the game. See
  -- isBoundOffends for the two offences.
  Spec.it s "CR 400.11c no card asks IsBound in a wish's filter" $ do
    let offenders = fmap fst (filter (Foldable.any isBoundOffends . snd) pool)
    Spec.assertEqWith s "no card names a bound slot where the candidate is a card outside the game" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous: the pool authors the atom, and the cards that do are ACCEPTED
    -- here rather than skipped: Showstopping Surprise writes "each other
    -- creature" as Not (IsBound "target"), and that atom is counted on the
    -- accepted side.
    surprise <- S.printingOf s registry "Showstopping Surprise"
    Spec.assertEqWith
      s
      "Showstopping Surprise's one atom is outside a wish's filter"
      (isBoundCounts (CardSpec.survey (S.combinedFace surprise)))
      (0, 1)
    Spec.assertBool s (Foldable.sum (fmap (snd . isBoundCounts) (Foldable.concatMap snd pool)) > 5) "and the pool gives the accepted side other atoms to be about"
    -- The rejected side, which the sweep above cannot show while the pool has no
    -- offender: the SAME atom, buried under all three combinators, in a wish's
    -- own filter -- so an implementation reading only the top of a Filter would
    -- accept it.
    let slot = SlotName.MkSlotName (Text.pack "target")
        buried = Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Sorcery, Filter.Type.Not (Filter.Type.IsBound slot)]]
        spellOf effects =
          Mint.oneMode (Seq.fromList effects)
    piker <- S.printingOf s registry "Goblin Piker"
    let base = S.combinedFace piker
        wished = base {Face.spell = spellOf [Effect.FromOutsideTheGame (FromOutsideTheGame.MkFromOutsideTheGame 1 False OutsideDestination.Hand buried True Set.empty Nothing Nothing False CardSelection.ByChoice Nothing False Nothing)]}
    Spec.assertEqWith s "a planted atom in a wish's filter is an offence" (isBoundCounts (CardSpec.survey wished)) (1, 0)
    Spec.assertBool s (isBoundOffends (CardSpec.survey wished)) "and the lint says so"
    -- And the pair that differs in exactly one thing: the same face carrying the
    -- same filter in a position whose candidates ARE objects is accepted -- so the
    -- lint is reading the position rather than rejecting every planted atom.
    let destroying = base {Face.spell = spellOf [Effect.Destroy (Destroy.MkDestroy (ObjectRef.EachMatching buried) Regenerability.Regenerable Nothing Nothing Nothing)]}
    Spec.assertEqWith s "the same atom over objects is not" (isBoundCounts (CardSpec.survey destroying)) (0, 1)
    Spec.assertBool s (not (isBoundOffends (CardSpec.survey destroying))) "and the lint accepts it"
    -- THE THIRD POSITION: a CR 118.12 gate's cost, measured and paid with the
    -- resolving object's slots (Cost.canPayReading, Cost.payReadingThen), so the
    -- same buried atom is answerable there and accepted -- Calim, Djinn
    -- Emperor's "two other cards named Calim" is the printing.
    --
    -- Written as a gate over the SAME `base` face and the SAME `buried` filter as
    -- the two legs above, so the three differ in position and in nothing else.
    let gated =
          base
            { Face.spell =
                Mint.oneModeOf
                  Map.empty
                  ( Seq.singleton
                      ( Clause.MkClause
                          Nothing
                          Nothing
                          Nothing
                          Optionality.Mandatory
                          ( Just
                              PayGate.MkPayGate
                                { PayGate.payer = PlayerRef.Relative PlayerRelation.You,
                                  PayGate.grouping = PayerGrouping.Severally,
                                  PayGate.cost = CostChoice.MkCostChoice (Cost.Type.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 1)) buried Set.empty)] :| []),
                                  PayGate.basis = Nothing,
                                  PayGate.branch = PayBranch.IfNotPaid,
                                  PayGate.obligation = PayObligation.Optional,
                                  PayGate.perEach = Nothing,
                                  PayGate.x = Nothing,
                                  PayGate.offeredAt = Nothing,
                                  PayGate.marks = Map.empty
                                }
                          )
                          False
                          (Seq.singleton (Effect.Sacrifice SacrificeEffect.MkSacrificeEffect {SacrificeEffect.ref = ObjectRef.InSlot slot, SacrificeEffect.sacrificer = Sacrificer.EffectController, SacrificeEffect.sacrificed = Nothing, SacrificeEffect.permanents = Nothing}))
                      )
                  )
            }
    Spec.assertEqWith s "CR 118.12 the same atom in a gate's cost is not an offence" (isBoundCounts (CardSpec.survey gated)) (0, 1)
    Spec.assertBool s (not (isBoundOffends (CardSpec.survey gated))) "and the lint accepts it"
    -- THE OTHER COST POSITIONS, every one paid through the same
    -- Parun.Engine.Cost.pay, split by whether an announcement is behind them.
    -- Built over the SAME `base` face and the SAME `buried` filter as every leg
    -- above, so they differ from the accepted leg in position and in nothing
    -- else.
    let sacrificing = [CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 1)) buried Set.empty)]
        sacrificeCost = Cost.Type.MkCost (Just (ManaCost.MkManaCost [])) sacrificing
        -- CR 601.2f, paid as the cast is announced -- after CR 601.2c.
        added = base {Face.castingCosts = (Face.castingCosts base) {CastingCosts.additionalCosts = sacrificing}}
        -- CR 118.9, the cost half only -- the CR 604.2 condition an alternative
        -- may carry is a separate question and is not tagged with it.
        alternatively = base {Face.castingCosts = (Face.castingCosts base) {CastingCosts.alternativeCosts = [AlternativeCost.MkAlternativeCost Nothing sacrificeCost Nothing Nothing]}}
        -- CR 602.2b, paid as the ability is activated -- after CR 601.2c too.
        activating = base {Face.activatedAbilities = [ActivatedAbility.MkActivatedAbility sacrificeCost [] [] Nothing (spellOf []) [] (Activator.Related PlayerRelation.You) Nothing Nothing Nothing Copyability.Copyable Nothing]}
        -- CR 116.2d: a special action uses no stack (CR 116.1), so no
        -- announcement could answer in any engine.
        ignoring = base {Face.specialActions = [SpecialAction.IgnoreThisUntilEndOfTurn (AbilityName.MkAbilityName (Text.pack "the prohibition")) sacrificeCost]}
        -- CR 116.2c: the same special action, as the price of ending an effect.
        ending = base {Face.spell = spellOf [Effect.AffectPlayers (AffectPlayers.MkAffectPlayers (Duration.UntilPaid (UntilPaid.MkUntilPaid (PlayerRef.Relative PlayerRelation.You) (Just sacrificeCost) Nothing)) (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You)) PlayerEffect.CantCastSpells)]}
        -- CR 508.1h and CR 509.1d: a declaration announces no target.
        attacking = base {Face.attackCosts = [AttackCost.MkAttackCost (Affected.Matching (Filter.Type.HasCardType CardType.Creature)) (PerCreature.Fixed sacrificeCost) (AttackCostScope.Protecting (Set.singleton AttackTargetKind.OfPlayer)) Nothing]}
        blocking = base {Face.blockCosts = [BlockCost.MkBlockCost (Affected.Matching (Filter.Type.HasCardType CardType.Creature)) (PerCreature.Fixed sacrificeCost) Nothing PairwiseFrame.Counterpart Nothing]}
    -- Ordered FIRST: the positions an announcement pays are accepted, which is
    -- what #2924 changed -- Parun.Engine.Cost.pay reads CR 601.2c's targets off
    -- the stack object, so the atom is answered there.
    Spec.assertEqWith
      s
      "CR 601.2f / 118.9 / 602.2b a planted atom in a cost an announcement pays is answered"
      (fmap (isBoundCounts . CardSpec.survey) [added, alternatively, activating])
      [(0, 1), (0, 1), (0, 1)]
    Spec.assertBool s (not (Foldable.any (isBoundOffends . CardSpec.survey) [added, alternatively, activating])) "and the lint accepts all three"
    Spec.assertEqWith
      s
      "CR 116.2d / 116.2c / 508.1h / 509.1d a planted atom in a cost nothing announces is an offence"
      (fmap (isBoundCounts . CardSpec.survey) [ignoring, ending, attacking, blocking])
      [(1, 0), (1, 0), (1, 0), (1, 0)]
    Spec.assertBool s (Foldable.all (isBoundOffends . CardSpec.survey) [ignoring, ending, attacking, blocking]) "and the lint says so at all four"
  -- CR 702 / CR 122.1b: a keyword's own Filter is read through
  -- Parun.Engine.Filter.contextFor, which fills neither the resolution's slots
  -- nor the source's host. keywordFilters tags it KeywordFramed at the LEAF
  -- that produces it, so a quoting position's promise is not inherited by the
  -- keyword's text: counterKindFilters is reached from positions that promise
  -- more than a keyword can keep.
  Spec.it s "CR 702 a keyword's own filter is framed by the keyword and not by whatever quotes it" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let base = S.combinedFace piker
        slot = SlotName.MkSlotName (Text.pack "target")
        creatures = Filter.Type.HasCardType CardType.Creature
        -- Buried under all three combinators at every plant, so a lint reading
        -- only the top of a Filter would miss each one.
        bury atom = Filter.Type.And [Filter.Type.Or [creatures, Filter.Type.Not atom]]
        boundAtom = bury (Filter.Type.IsBound slot)
        hostAtom = bury Filter.Type.IsHostOfSource
        nameAtom = bury (Filter.Type.Shares Trait.Name (Anchor.Bound Nothing slot))
        groupAtom = bury (Filter.Type.Shares Trait.Name (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate creatures))
        keywordOf f = Keyword.Hexproof (Just f)
        kindOf f = CounterKind.Keyword (keywordOf f)
        plain = CounterKind.PlusOnePlusOne
        prohibiting kind = [CounterRestriction.MkCounterRestriction CounterAct.Put (Affected.Matching creatures) (Just kind)]
        granting keyword =
          [ StaticAbility.MkStaticAbility
              (Affected.Matching creatures)
              Nothing
              Set.empty
              Nothing
              Nothing
              False
              (NonEmpty.singleton (Modification.GainKeyword keyword))
          ]
        scaling kind onWhat =
          [ PrintedReplacement.MkPrintedReplacement
              Nothing
              (ReplacementEffect.CounterR (CounterR.MkCounterR (CounterPattern.MkCounterPattern (Just kind) CounterSubject.ByAnything (ControllerRelation.Related PlayerRelation.You) onWhat Nothing Nothing) (Scaling.AddMore (Quantity.Type.Literal 1)) False False))
              Set.empty
              Nothing
          ]
        spellOf targetSlot =
          Mint.oneModeTargeting (Map.singleton slot targetSlot) Seq.empty
        counting kind f = spellOf (TargetSlot.withAmount (Quantity.Type.ObjectCounters kind) (TargetSlot.required Pool.Creatures f))
        -- CR 614.1c's own row, carrying the entry rewrite under test. Filter.IsSource
        -- is what every "[this permanent] enters ..." clause matches on.
        entering rewrite =
          [ PrintedReplacement.MkPrintedReplacement
              Nothing
              (ReplacementEffect.EntryR (EntryR.MkEntryR Filter.Type.IsSource rewrite))
              Set.empty
              Nothing
          ]
        -- CR 208.2b's option, distinct P/T so nothing here is a numeric
        -- coincidence, and the keyword is the only thing carrying a Filter.
        optionWith keywords = EntryOption.MkEntryOption (Just (SetPowerToughness.MkSetPowerToughness 2 5)) keywords [] Set.empty Set.empty
    -- Ordered FIRST, and CR 115.10a's half of the claim: the atom whose offence
    -- is the mirror of the others' is rejected at all three sites a keyword's
    -- Filter is reached from. A site that lost the tag reddens under its own
    -- label rather than under a total.
    let sited =
          [ ("CR 702.11d's printed keyword", isBoundCounts (CardSpec.survey (base {Face.keywords = Map.singleton (keywordOf boundAtom) 1}))),
            ("CR 613's granted keyword", isBoundCounts (CardSpec.survey (base {Face.staticAbilities = granting (keywordOf boundAtom)}))),
            ("CR 122.1b's keyword counter", isBoundCounts (CardSpec.survey (base {Face.counterRestrictions = prohibiting (kindOf boundAtom)}))),
            -- CR 208.2b's as-enters options and CR 614.1c's outright grant, the
            -- three positions #3232 named: each carries a Set of whole Keywords,
            -- so each reaches a Filter the same way CR 707.9a's exception does.
            -- ONE option of the flip's two carries the atom, so the count is 1
            -- here as it is at every other site.
            ("CR 208.2b's as-enters option", isBoundCounts (CardSpec.survey (base {Face.replacementEffects = entering (EntryRewrite.ChoiceOf [optionWith (Set.singleton (keywordOf boundAtom))])}))),
            ("CR 705.2's flipped option", isBoundCounts (CardSpec.survey (base {Face.replacementEffects = entering (EntryRewrite.ChoiceByCoinFlip EntryFlip.MkEntryFlip {EntryFlip.heads = optionWith (Set.singleton (keywordOf boundAtom)), EntryFlip.tails = optionWith Set.empty})}))),
            ("CR 614.1c's granted keyword", isBoundCounts (CardSpec.survey (base {Face.replacementEffects = entering (EntryRewrite.EntersWith (EntersWith.MkEntersWith Nothing (Set.singleton (keywordOf boundAtom)) Seq.empty Set.empty))})))
          ]
    Spec.assertEqWith s "IsBound under a keyword is an offence at every site that reaches one" sited (fmap (fmap (const (1, 0))) sited)
    -- The pair that differs in exactly ONE thing: the same prohibition, the same
    -- buried atom, moved off the KIND and onto the affected set beside it -- an
    -- ordinary unframed position, where the resolution's slots are supplied and
    -- the atom is accepted. So the lint is reading the keyword and not rejecting
    -- every plant.
    let besideIt = base {Face.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put (Affected.Matching boundAtom) (Just plain)]}
    Spec.assertEqWith s "the same atom beside the kind rather than under it is not" (isBoundCounts (CardSpec.survey besideIt)) (0, 1)
    Spec.assertBool s (not (isBoundOffends (CardSpec.survey besideIt))) "and the lint accepts it"
    -- CR 303.4b, the first position #2733 named: a CR 614.1 replacement row's own
    -- Filters ARE read with the source's host supplied, and the keyword counter
    -- inside one is not.
    let rowKeyword = base {Face.replacementEffects = scaling (kindOf hostAtom) creatures}
        rowItself = base {Face.replacementEffects = scaling plain hostAtom}
    Spec.assertEqWith s "IsHostOfSource under a replacement row's keyword counter is an offence" (hostOfSourceCounts (CardSpec.survey rowKeyword)) (0, 1)
    Spec.assertBool s (hostOfSourceOffends (CardSpec.survey rowKeyword)) "and the lint says so"
    Spec.assertEqWith s "the same atom in the row's own pattern is not" (hostOfSourceCounts (CardSpec.survey rowItself)) (1, 0)
    Spec.assertBool s (not (hostOfSourceOffends (CardSpec.survey rowItself))) "and the lint accepts it"
    -- CR 709.4a, the second: a MODE's target slot IS matched with the bound names
    -- supplied, and the keyword counter inside the slot's CR 202.3 amount is not.
    let amountKeyword = base {Face.spell = counting (kindOf nameAtom) Nothing}
        slotItself = base {Face.spell = counting plain (Just nameAtom)}
    Spec.assertEqWith s "Shares Name Bound under a slot amount's keyword counter is an offence" (framedNameCounts (CardSpec.survey amountKeyword)) (0, 1)
    Spec.assertBool s (framedNameOffends (CardSpec.survey amountKeyword)) "and the lint says so"
    Spec.assertEqWith s "the same atom in the slot's own filter is not" (framedNameCounts (CardSpec.survey slotItself)) (1, 0)
    Spec.assertBool s (not (framedNameOffends (CardSpec.survey slotItself))) "and the lint accepts it"
    -- The same pair for the group anchor, which framedBySlots fills beside the slot names.
    let groupKeyword = base {Face.spell = counting (kindOf groupAtom) Nothing}
        groupSlot = base {Face.spell = counting plain (Just groupAtom)}
    Spec.assertEqWith s "Shares Name AnyPermanent under a slot amount's keyword counter is an offence" (framedNameCounts (CardSpec.survey groupKeyword)) (0, 1)
    Spec.assertBool s (framedNameOffends (CardSpec.survey groupKeyword)) "and the lint says so"
    Spec.assertEqWith s "the same group atom in the slot's own filter is not" (framedNameCounts (CardSpec.survey groupSlot)) (1, 0)
    Spec.assertBool s (not (framedNameOffends (CardSpec.survey groupSlot))) "and the lint accepts it"
    -- NOT vacuous: the codec sees exactly one atom in each planted face, so
    -- every pair above is a comparison against a real occurrence rather than
    -- against nothing -- and a (0, 0) from a traversal that stopped digging would
    -- fail the cross-check inside each lint rather than pass quietly.
    let encoded tag card = jsonAtoms tag (CardSpec.encodeFace card)
        authored =
          [ ("IsBound beside the kind", encoded isBoundTag besideIt),
            ("IsHostOfSource under the row's keyword counter", encoded hostOfSourceTag rowKeyword),
            ("IsHostOfSource in the row's own pattern", encoded hostOfSourceTag rowItself),
            ("Shares Name Bound under the amount's keyword counter", framedNameAtoms (CardSpec.encodeFace amountKeyword)),
            ("Shares Name Bound in the slot's own filter", framedNameAtoms (CardSpec.encodeFace slotItself)),
            ("Shares Name AnyPermanent under the amount's keyword counter", framedNameAtoms (CardSpec.encodeFace groupKeyword)),
            ("Shares Name AnyPermanent in the slot's own filter", framedNameAtoms (CardSpec.encodeFace groupSlot))
          ]
    Spec.assertEqWith s "each planted face encodes exactly one atom" authored (fmap (fmap (const 1)) authored)
  -- CR 122.1b lets a counter's KIND be a whole Keyword, and a keyword may carry
  -- a Filter of its own (CR 702.11d, 702.29e, any Cost it names), so the
  -- traversals above have to walk every counter-kind position (#2728).
  --
  -- A Filter they miss is still rejected, by each position lint's codec
  -- cross-check, but MISCLASSIFIED: a blind spot in cardFilters rather than the
  -- atom's position, and a legitimately placed atom rejected by the same
  -- arithmetic. So this is proved on the TRAVERSALS and not on the offence
  -- boolean, which is True either way.
  Spec.it s "CR 122.1b a Filter under a keyword counter is walked at every counter-kind position" $ do
    let -- Buried under all three combinators, so a walk reading only the top of a
        -- keyword's own Filter would miss it.
        buried = Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not Filter.Type.CanAttachToSubject]]
        kind = CounterKind.Keyword (Keyword.Hexproof (Just buried))
        one = Quantity.Type.Literal 1
        slot = SlotName.MkSlotName (Text.pack "target")
        anywhere = ObjectRef.EachMatching (Filter.Type.HasCardType CardType.Creature)
        riders = EntryRiders.defaultValue {EntryRiders.counters = Map.singleton (EntryCounter.unconditional kind) one}
        -- CR 118.12's gate, whose multiplier is a Quantity and so writes the kind
        -- as a NUMBER (rule 702.24a's own count); see #2876. Its cost is empty, so
        -- the row below reports the multiplier rather than a walk that found the
        -- cost's filters instead.
        gate =
          PayGate.MkPayGate
            { PayGate.payer = PlayerRef.Relative PlayerRelation.You,
              PayGate.grouping = PayerGrouping.Severally,
              PayGate.cost = CostChoice.MkCostChoice (Cost.Type.MkCost (Just (ManaCost.MkManaCost [])) [] :| []),
              PayGate.basis = Nothing,
              PayGate.branch = PayBranch.IfNotPaid,
              PayGate.obligation = PayObligation.Optional,
              PayGate.perEach = Just (Quantity.Type.ObjectCounters kind),
              PayGate.x = Nothing,
              PayGate.offeredAt = Nothing,
              PayGate.marks = Map.empty
            }
        -- The PAIR, not just the Filter: PR #2739's reader's test says a keyword's
        -- own Filter carries KeywordFramed out through every quoting position, and
        -- `frame` fills in only the ones still Unframed, so a position that
        -- overwrote the tag is an offence here exactly as a position that lost the
        -- Filter is. What reads that tag is framedSlotsReadSingly (#2741).
        holds :: [(CardSpec.Framing, Filter.Type.Filter Keyword.Keyword)] -> Bool
        holds = Foldable.elem (CardSpec.KeywordFramed, buried)
        -- The same kind written as a NUMBER rather than as a kind: CR 122.1's
        -- per-object tally, which is what the three traversals below reach.
        counting = Condition.Type.Compares (Compares.MkCompares (Quantity.Type.ObjectCounters kind) Comparison.AtLeast one)
        topDepth = ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary (PlayerRef.Relative PlayerRelation.You) (Quantity.Type.ObjectCounters kind) Nothing LibraryPosition.Top (Filter.Type.And []))
        -- Every position a card may write a CounterKind in, each named for the
        -- traversal that has to reach it. An arm that stops digging names itself.
        walked =
          [ ("EntryRiders' kinds", holds (CardSpec.riderFilters CardSpec.Unframed riders)),
            ("Effect.PutCounters' kind", holds (CardSpec.effectFilters (Effect.PutCounters (PutCounters.MkPutCounters kind [] one anywhere Nothing Nothing Nothing [])))),
            ("Effect.PutCounters' further kind", holds (CardSpec.effectFilters (Effect.PutCounters (PutCounters.MkPutCounters CounterKind.PlusOnePlusOne [] one anywhere Nothing Nothing Nothing [PutCountersPart.MkPutCountersPart kind [] one anywhere])))),
            ("Effect.RemoveCounters' kind", holds (CardSpec.effectFilters (Effect.RemoveCounters (RemoveCounters.MkRemoveCounters kind one (ObjectRef.InSlot slot) Nothing)))),
            ("Effect.RemoveCountersAmong' kind", holds (CardSpec.effectFilters (Effect.RemoveCountersAmong (RemoveCountersAmong.MkRemoveCountersAmong (RemovalCount.Exactly one) anywhere (WhichCounters.OfKind kind) Nothing Nothing)))),
            ("Effect.MoveCounters' kinds", holds (CardSpec.effectFilters (Effect.MoveCounters (MoveCounters.MkMoveCounters anywhere (MovedKinds.Named kind one) Nothing Nothing anywhere)))),
            ("Effect.PutCountersFrom' kind", holds (CardSpec.effectFilters (Effect.PutCountersFrom (PutCountersFrom.MkPutCountersFrom slot (Just kind) anywhere Nothing)))),
            ("Quantity.ObjectCounters' kind", holds (CardSpec.quantityFilters (Quantity.Type.ObjectCounters kind))),
            ("CR 715.2b's threshold", holds (CardSpec.triggerConditionFilters (TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind kind)) (CounterMotion.Put PlayerRelation.AnyPlayer) CounterHolder.Self (Just 2) CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))))),
            ("CR 603.2c's batch placement", holds (CardSpec.triggerConditionFilters (TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind kind)) (CounterMotion.Put PlayerRelation.AnyPlayer) (CounterHolder.Permanent (Filter.Type.HasCardType CardType.Creature) Nothing) Nothing CounterGrouping.EachBatch TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))))),
            ("CR 614.1's scaling pattern", holds (CardSpec.replacementEffectFilters (ReplacementEffect.CounterR (CounterR.MkCounterR (CounterPattern.MkCounterPattern (Just kind) CounterSubject.ByAnything (ControllerRelation.Related PlayerRelation.You) (Filter.Type.HasCardType CardType.Creature) Nothing Nothing) (Scaling.AddMore (Quantity.Type.Literal 1)) False False)))),
            ("CR 614.1c's as-enters sacrifice", holds (CardSpec.entryRewriteFilters (EntryRewrite.ActOnPermanents (ActOnPermanents.MkActOnPermanents (Filter.Type.HasCardType CardType.Creature) (Just kind) one (EntryAct.Sacrifice SacrificeCause.Ordinary) EntryExtent.AnyNumber Nothing)))),
            -- Its MULTIPLIER, a road of its own: the field is a Quantity, so the
            -- kind rides in a number here rather than in the row's own `kind`,
            -- which this case leaves empty to keep the two apart.
            ("CR 702.82a's per-sacrifice multiplier", holds (CardSpec.entryRewriteFilters (EntryRewrite.ActOnPermanents (ActOnPermanents.MkActOnPermanents (Filter.Type.HasCardType CardType.Creature) Nothing (Quantity.Type.ObjectCounters kind) (EntryAct.Sacrifice SacrificeCause.Ordinary) EntryExtent.AnyNumber Nothing)))),
            ("CR 613.2a's size from the as-enters sacrifice", holds (CardSpec.entryRewriteFilters (EntryRewrite.ActOnPermanents (ActOnPermanents.MkActOnPermanents (Filter.Type.HasCardType CardType.Creature) Nothing one (EntryAct.Sacrifice SacrificeCause.Ordinary) EntryExtent.AnyNumber (Just (CharacteristicPT.MkCharacteristicPT one (Quantity.Type.ObjectCounters kind))))))),
            ("CR 614.1c's as-enters counters", holds (CardSpec.entryRewriteFilters (EntryRewrite.WithCounters (WithCounters.one kind one)))),
            ("CR 614.1c's as-enters choice of counters", holds (CardSpec.entryRewriteFilters (EntryRewrite.ChoiceOfCounters (ChoiceOfCounters.MkChoiceOfCounters (WithCounters.MkWithCounters (Map.fromList [(kind, one), (CounterKind.Shield, one)])) 1)))),
            ("CR 614.1e's turn-up counters", holds (CardSpec.turnUpRewriteFilters (TurnUpRewrite.WithCounters (WithCounters.one kind one)))),
            -- The four roads a card writes the kind inside a NUMBER instead, each
            -- reaching a Quantity by its own traversal (#2740). Reading a
            -- Condition's, a Duration's, an ObjectRef's or a CR 118.12 gate's
            -- Counts alone answers [] here, since quantityCounts has no Count to
            -- hand back for an ObjectCounters.
            ("a Condition's own number", holds (CardSpec.conditionFilters counting)),
            ("CR 611.2b's for-as-long-as clause", holds (CardSpec.durationFilters (Duration.ForAsLongAs counting WhileLimit.Unlimited))),
            ("a library depth", holds (CardSpec.objectRefFilters topDepth)),
            ("its reveal-until mirror", holds (CardSpec.objectRefFilters (ObjectRef.TopOfLibraryUntil (TopOfLibraryUntil.MkTopOfLibraryUntil (PlayerRef.Relative PlayerRelation.You) (Filter.Type.HasCardType CardType.Land) (Quantity.Type.Literal 1) (Quantity.Type.ObjectCounters kind) Nothing Nothing LibraryPosition.Top)))),
            -- The fourth: the gate is a clause's FIELD rather than an effect, so
            -- payGateFilters is the only traversal that reaches it (#2876).
            ("CR 118.12's gate multiplier", holds (CardSpec.payGateFilters gate)),
            -- And the same three as cardFilters actually reaches them, one opcode
            -- or trigger condition deep, so the tagging survives the quoting
            -- position rather than only the leaf.
            ("CR 603.8's state trigger", holds (CardSpec.triggerConditionFilters (TriggerCondition.StateIs (StateTrigger.ofSelf counting)))),
            ("a stored duration's clause", holds (CardSpec.effectFilters (Effect.GainControl (GainControl.MkGainControl (Duration.ForAsLongAs counting WhileLimit.Unlimited) anywhere Nothing (PlayerRef.Relative PlayerRelation.You))))),
            ("a depth under an opcode", holds (CardSpec.effectFilters (Effect.Tap (Tap.plain topDepth))))
          ]
    -- Ordered FIRST, and the assertion this case exists for: every position digs
    -- the keyword's Filter out. A dropped arm reddens under its own label.
    Spec.assertEqWith s "every counter-kind position is walked" walked (fmap (fmap (const True)) walked)
    -- The pair that differs in exactly ONE thing: the same positions carrying a
    -- kind that is not a keyword hand back no Filter at all, so what the row above
    -- reports is the KIND's payload rather than a walk that returns everything.
    let plain = CounterKind.PlusOnePlusOne
    Spec.assertEqWith
      s
      "a kind carrying no keyword contributes nothing"
      ( CardSpec.counterKindFilters plain,
        CardSpec.effectFilters (Effect.RemoveCounters (RemoveCounters.MkRemoveCounters plain one (ObjectRef.InSlot slot) Nothing)),
        CardSpec.quantityFilters (Quantity.Type.ObjectCounters plain),
        CardSpec.triggerConditionFilters (TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind plain)) (CounterMotion.Removed Nothing) CounterHolder.Self (Just 0) CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))))
      )
      ([], [], [], [])
    -- The same pair over the three number-shaped roads: a plain kind inside the
    -- tally hands back nothing, so what those rows report is the KIND's payload
    -- rather than a walk that returns the whole Quantity.
    let plainNumber = Condition.Type.Compares (Compares.MkCompares (Quantity.Type.ObjectCounters plain) Comparison.AtLeast one)
    Spec.assertEqWith
      s
      "a number naming a plain kind contributes nothing either"
      ( CardSpec.conditionFilters plainNumber,
        CardSpec.durationFilters (Duration.ForAsLongAs plainNumber WhileLimit.Unlimited),
        CardSpec.objectRefFilters (ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary (PlayerRef.Relative PlayerRelation.You) (Quantity.Type.ObjectCounters plain) Nothing LibraryPosition.Top (Filter.Type.And [])))
      )
      ([], [], [])
    -- And the whole road, end to end, at the ONE position no traversal above
    -- reaches on its own: a CR 122.6 prohibition names its kind on the Face
    -- record, so cardFilters' own fold is what has to carry it. The atom is
    -- CanAttachToSubject, answerable only inside a search (CR 701.3a), so the
    -- counts say the traversal found it and filed it OUTSIDE one -- where before
    -- this walk both counts read zero and only the codec cross-check objected.
    piker <- S.printingOf s registry "Goblin Piker"
    let base = S.combinedFace piker
        prohibiting =
          base
            { Face.counterRestrictions =
                [CounterRestriction.MkCounterRestriction CounterAct.Put (Affected.Matching (Filter.Type.HasCardType CardType.Creature)) (Just kind)]
            }
    Spec.assertEqWith s "a prohibition's kind is counted outside a search" (canAttachToSubjectCounts (CardSpec.survey prohibiting)) (0, 1)
    -- NOT vacuous: the codec sees exactly one atom in that face, so the pair above
    -- is being compared against a real occurrence rather than against nothing.
    Spec.assertEqWith s "and the codec agrees there is one" (jsonAtoms canAttachToSubjectTag (CardSpec.encodeFace prohibiting)) 1
    Spec.assertBool s (canAttachToSubjectOffends (CardSpec.survey prohibiting)) "and the lint says so"
    -- The pair that differs in one thing again: the same prohibition over a
    -- plain kind carries no atom, so the face is accepted.
    let plainly = base {Face.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put (Affected.Matching (Filter.Type.HasCardType CardType.Creature)) (Just plain)]}
    Spec.assertEqWith s "a prohibition naming a plain kind carries none" (canAttachToSubjectCounts (CardSpec.survey plainly)) (0, 0)
    Spec.assertBool s (not (canAttachToSubjectOffends (CardSpec.survey plainly))) "and the lint accepts it"
    -- The gate's OTHER position, end to end over a printing rather than a
    -- fixture: Lithophage's "unless you sacrifice a Mountain" writes card text
    -- into PayGate.cost, and it is far from the only printing that does. That
    -- half was unswept before #2876 for the same reason the kind was, and a
    -- corpus card is the evidence a hand-built mode would not be.
    lithophage <- S.printingOf s registry "Lithophage"
    Spec.assertBool
      s
      (Foldable.elem (CardSpec.SlotPoolFramed, Filter.Type.HasSubtype (Subtype.Listed ListedSubtype.Mountain)) (CardSpec.cardFilters (S.combinedFace lithophage)))
      "CR 118.12 a gate cost's own filter reaches cardFilters, tagged for the resolution's slots it reads"
  -- The batch-bound slot lint used to answer two ways about one piece of text.
  -- filterSlotsReadSingly deliberately does not descend into Filter.HasKeyword or
  -- Filter.HasCounters -- a keyword's own Filter is read through
  -- Parun.Engine.Filter.contextFor, which fills no slot map -- but the sweep that
  -- folds it over a card's Filters dropped the tag first, so the same keyword
  -- filter arriving as a top-level KeywordFramed pair from counterKindFilters was
  -- walked after all. framedSlotsReadSingly is the one funnel now (#2741).
  Spec.it s "CR 122.1b a keyword's own Filter reads no slot on either route" $ do
    let bound = SlotName.MkSlotName (Text.pack "bound")
        -- The ONE arm of filterSlotsReadSingly that answers with a slot, so a
        -- route that swept the keyword's Filter is visible and no other atom is
        -- on trial.
        atom = Filter.Type.IsControllerOfBound bound
        kind = CounterKind.Keyword (Keyword.Hexproof (Just atom))
        one = Quantity.Type.Literal 1
        anywhere = ObjectRef.EachMatching (Filter.Type.HasCardType CardType.Creature)
        -- NESTED: the atom reached by descending an ordinary Filter, which the
        -- walk stops at.
        nested = CardSpec.filterSlotsReadSingly (Filter.Type.HasCounters Comparison.AtLeast (Operand.Literal 1) kind)
        -- TOP-LEVEL: the same keyword, the same atom, handed back by
        -- counterKindFilters as its own (KeywordFramed, f) pair -- the route that
        -- used to disagree.
        topLevel = Foldable.concatMap CardSpec.framedSlotsReadSingly (CardSpec.effectFilters (Effect.PutCounters (PutCounters.MkPutCounters kind [] one anywhere Nothing Nothing Nothing [])))
    -- Ordered FIRST, and the assertion this case exists for.
    Spec.assertEqWith s "both routes to a keyword's own Filter read no slot" (nested, topLevel) ([], [])
    -- NOT vacuous, and the pair differing in exactly ONE thing: the same atom in
    -- the same card's text at a position that is not a keyword's own IS reported,
    -- so what the pair above says is that the FRAMING silences it rather than that
    -- the walk answers nothing anywhere.
    Spec.assertEqWith
      s
      "the same atom outside a keyword is read singly"
      (Foldable.concatMap CardSpec.framedSlotsReadSingly (CardSpec.effectFilters (Effect.Tap (Tap.plain (ObjectRef.EachMatching atom)))))
      [bound]
    -- One row per Framing constructor, off [minBound .. maxBound] rather than a
    -- hand-kept list: a constructor added to that type lengthens the left side and
    -- reddens here rather than picking up whichever answer the new position
    -- happens to inherit.
    Spec.assertEqWith
      s
      "every framing's answer, one row per constructor"
      (fmap (\framing -> (framing, CardSpec.framedSlotsReadSingly (framing, atom))) [minBound .. maxBound])
      [ (CardSpec.Unframed, [bound]),
        (CardSpec.AttachDestination, [bound]),
        (CardSpec.EntryAttachDestination, [bound]),
        (CardSpec.InTargetSlot, [bound]),
        (CardSpec.SourceHostFramed, [bound]),
        (CardSpec.StandingHostFramed, [bound]),
        (CardSpec.InterveningFramed, [bound]),
        (CardSpec.PlayerEffectFramed, [bound]),
        (CardSpec.StoredPlayerEffectFramed, [bound]),
        (CardSpec.SearchFramed, [bound]),
        (CardSpec.ReplacementRowFramed, [bound]),
        (CardSpec.OutsideTheGameFramed, [bound]),
        (CardSpec.KeywordFramed, []),
        (CardSpec.SlotlessCostFramed, [bound]),
        (CardSpec.MintedTargetSlot, [bound]),
        (CardSpec.ResolvedMatchFramed, [bound]),
        (CardSpec.HandSweepFramed, [bound]),
        (CardSpec.ClauseGateFramed, [bound]),
        (CardSpec.SlotPoolFramed, [bound]),
        (CardSpec.RepeatGateFramed, [bound]),
        (CardSpec.ResolutionAmountFramed, [bound]),
        (CardSpec.AffectedSetFramed, [bound]),
        (CardSpec.ActivationCostFramed, [bound]),
        (CardSpec.ManaRestrictionFramed, [bound]),
        (CardSpec.SpentOnFramed, [bound]),
        (CardSpec.TriggerConditionFramed, [bound]),
        (CardSpec.DepartedPermanentFramed, [bound]),
        (CardSpec.AttachingHostFramed, [bound]),
        (CardSpec.StoredClassFramed, [bound]),
        (CardSpec.StoredBlockersFramed, [bound]),
        (CardSpec.ChosenSourceFramed, [bound]),
        (CardSpec.ChosenEntryHostFramed, [bound]),
        (CardSpec.SelfReductionFramed, [bound])
      ]
  -- A comparison against the SOURCE's measures, names (CR 702.60a's ripple),
  -- colours (CR 702.78a's conspire) or creature types (CR 702.38a's amplify) is
  -- answerable only where Parun.Engine.Projection.withCharacteristicsOf has
  -- filled the context. They are empty inside the CR 613 layer fold (but for
  -- the names and measures Projection.modificationContext fills and what
  -- Projection.affectedContext fills) and in a bare Filter.contextFor, so the
  -- atom in a card's affected set or static condition would be a silent False.
  -- Outside the positions admitted below, only Parun.Engine.Keyword's keywords
  -- and Parun.Engine.Ring's emblem write them, and this keeps that true.
  Spec.it s "CR 702.134a / 702.60a / 702.78a no card compares against the source outside the positions that fill it" $ do
    let ofSource = Value.String (String.MkString (Text.pack "OfSource"))
        sameWatermark = atomJson (Filter.Type.Shares Trait.Watermark Anchor.Source)
        needles = ofSource : fmap (\trait -> atomJson (Filter.Type.Shares trait Anchor.Source)) [Trait.Name, Trait.Color, Trait.Sector, Trait.CreatureType, Trait.Attacked, Trait.Watermark]
        encoded = CardSpec.surveyedEncoding
        pairwise e needle c = Foldable.sum (fmap (occurrences needle . atomJson) (Foldable.concatMap pairwiseFilters (Face.combatRestrictions (CardSpec.surveyedFace c)))) + evasionBlockerAtoms needle e
        pairwiseFilters r = case r of
          CombatRestriction.CantBeBlockedBy x -> [CantBeBlockedBy.blockers x]
          CombatRestriction.CantBlockCreatures x -> [CantBlockCreatures.attackers x]
          CombatRestriction.CantAttackAlone x -> Maybe.maybeToList (AloneUnless.alongside x)
          CombatRestriction.CantBlockAlone x -> Maybe.maybeToList (AloneUnless.alongside x)
          _ -> []
        inSlots needle c =
          Foldable.sum
            ( do
                (CardSpec.InTargetSlot, f) <- CardSpec.surveyedFilters c
                pure (occurrences needle (atomJson f))
            )
        inPayments needle c =
          Foldable.sum
            ( do
                PlayerEffect.PayRatherThanManaCost grant <- fmap PlayerStaticAbility.effect (Face.playerAbilities (CardSpec.surveyedFace c))
                f <- Foldable.concatMap CardSpec.costComponentFilters (FreeCast.instead grant)
                pure (occurrences needle (atomJson f))
            )
        -- A static lend's lenders, by name, and a static power or toughness
        -- change's counts, by measure: both matched in
        -- Projection.modificationContext, which fills those two of the source
        -- and nothing else of it.
        sameName = atomJson (Filter.Type.Shares Trait.Name Anchor.Source)
        inModifications needle c =
          Foldable.sum
            ( do
                a <- Face.staticAbilities (CardSpec.surveyedFace c)
                modification <- NonEmpty.toList (StaticAbility.modifications a)
                case modification of
                  Modification.GainCardAbilities lend | needle == sameName -> pure (occurrences needle (atomJson (CardAbilities.cards lend)))
                  Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness p t) | needle == ofSource -> fmap (occurrences needle . Codec.encode Quantity.Codec.codec) [p, t]
                  _ -> []
            )
        -- An affected set of a static ability applied after every layer (CR
        -- 613.11), printed or granted, matched in Projection.affectedContext,
        -- which fills the source's measures and names off the layers before;
        -- its other atoms stay out.
        inRulesStatics needle c =
          if Foldable.notElem needle [ofSource, sameName]
            then 0
            else
              Foldable.sum
                ( do
                    a <- Face.staticAbilities (CardSpec.surveyedFace c) <> CardSpec.grantedStaticAbilities c
                    Monad.guard (Foldable.all ((== Layer.Rules) . Projection.layer) (StaticAbility.modifications a))
                    Affected.Matching f <- [StaticAbility.affected a]
                    pure (occurrences needle (atomJson f))
                )
        -- A search's filter, matched in Resolve.Slots.effectContext, which frames
        -- it through Projection.framedWith.
        inSearches needle c =
          Foldable.sum
            ( do
                (CardSpec.SearchFramed, f) <- CardSpec.surveyedFilters c
                pure (occurrences needle (atomJson f))
            )
        -- A CR 603.4 intervening "if", matched in the trigger's own context,
        -- which frames it through Projection.framedWith
        -- (plane-merge-elf-ignores-a-creature-of-no-shared-type).
        inInterveningIfs needle c =
          Foldable.sum
            ( do
                (CardSpec.InterveningFramed, f) <- CardSpec.surveyedFilters c
                pure (occurrences needle (atomJson f))
            )
        -- A printed cost modifier's spells or permanents, matched in
        -- PlayerEffect.contextFor, which frames it through Projection.framedWith.
        inCostModifiers needle c =
          Foldable.sum
            ( do
                PlayerEffect.ModifyCost modifier <- fmap PlayerStaticAbility.effect (Face.playerAbilities (CardSpec.surveyedFace c))
                pure (occurrences needle (atomJson (CostModifier.matching modifier)))
            )
        -- CR 106.6's restriction, where Parun.Engine.Mana.admitsUnder fills the
        -- watermark, and nothing else of the source, off the mana unit.
        inManaRestrictions needle c =
          if needle /= sameWatermark
            then 0
            else
              Foldable.sum
                ( do
                    (CardSpec.ManaRestrictionFramed, f) <- CardSpec.surveyedFilters c
                    pure (occurrences needle (atomJson f))
                )
        -- `e` is the face's encoding, made once however many needles read it.
        admittedIn e needle c = (pairwise e needle c, wishFilterAtoms needle e, triggerConditionAtoms needle e, inSlots needle c, inPayments needle c, inModifications needle c, inRulesStatics needle c, inSearches needle c, inCostModifiers needle c, inInterveningIfs needle c)
        outsideIn e needle c = let (p, w, t, i, a, l, r, h, m, v) = admittedIn e needle c in occurrences needle e - p - w - t - i - a - l - r - h - m - v - inManaRestrictions needle c
        admitted needle c = admittedIn (encoded c) needle c
        outside needle c = outsideIn (encoded c) needle c
        strays c = let e = encoded c in filter (\needle -> CardSpec.surveyedMayHold needle c && outsideIn e needle c /= 0) needles
        offenders = do
          (p, faces) <- pool
          needle <- Foldable.concatMap strays faces
          pure (needle, S.nameOf (Printing.card p))
    Spec.assertEqWith s "the atoms are written only where the source is filled" offenders []
    -- NOT vacuous: each admitted position has its author, and each is accepted.
    djinn <- S.printingOf s registry "Synthetic Wishful Djinn"
    kami <- S.printingOf s registry "Kami of Mourning"
    spitfire <- S.printingOf s registry "Spitfire Handler"
    giant <- S.printingOf s registry "Stone Giant"
    Spec.assertEqWith
      s
      "the Djinn's is in a wish, the Kami's in a trigger condition, the Handler's pairwise, the Giant's in a target slot"
      (fmap (\p -> (admitted ofSource (CardSpec.survey (S.combinedFace p)), outside ofSource (CardSpec.survey (S.combinedFace p)))) [djinn, kami, spitfire, giant])
      [((0, 1, 0, 0, 0, 0, 0, 0, 0, 0), 0), ((0, 0, 1, 0, 0, 0, 0, 0, 0, 0), 0), ((1, 0, 0, 0, 0, 0, 0, 0, 0, 0), 0), ((0, 0, 0, 1, 0, 0, 0, 0, 0, 0), 0)]
    Spec.assertBool s (Foldable.all (CardSpec.surveyedMayHold ofSource . CardSpec.survey . S.combinedFace) [djinn, kami, spitfire, giant]) "and the sweep reads each of them"
    halls <- S.printingOf s registry "Dream Halls"
    let sameColor = atomJson (Filter.Type.Shares Trait.Color Anchor.Source)
    Spec.assertEqWith s "Dream Halls' is in an alternative cost's payment" (admitted sameColor (CardSpec.survey (S.combinedFace halls)), outside sameColor (CardSpec.survey (S.combinedFace halls))) ((0, 0, 0, 0, 1, 0, 0, 0, 0, 0), 0)
    marvin <- S.printingOf s registry "Marvin, Murderous Mimic"
    Spec.assertEqWith s "Marvin, Murderous Mimic's is in a static lend's lenders" (admitted sameName (CardSpec.survey (S.combinedFace marvin)), outside sameName (CardSpec.survey (S.combinedFace marvin))) ((0, 0, 0, 0, 0, 1, 0, 0, 0, 0), 0)
    judge <- S.printingOf s registry "The Judge of Height"
    Spec.assertEqWith s "The Judge of Height's is in a static power change's count" (admitted ofSource (CardSpec.survey (S.combinedFace judge)), outside ofSource (CardSpec.survey (S.combinedFace judge))) ((0, 0, 0, 0, 0, 1, 0, 0, 0, 0), 0)
    baeloth <- S.printingOf s registry "Baeloth Barrityl, Entertainer"
    Spec.assertEqWith s "Baeloth Barrityl, Entertainer's is in a goad's affected set" (admitted ofSource (CardSpec.survey (S.combinedFace baeloth)), outside ofSource (CardSpec.survey (S.combinedFace baeloth))) ((0, 0, 0, 0, 0, 0, 1, 0, 0, 0), 0)
    doppelganger <- S.printingOf s registry "Mocking Doppelganger"
    Spec.assertEqWith s "Mocking Doppelganger's is in its copy's goad's affected set" (admitted sameName (CardSpec.survey (S.combinedFace doppelganger)), outside sameName (CardSpec.survey (S.combinedFace doppelganger))) ((0, 0, 0, 0, 0, 0, 1, 0, 0, 0), 0)
    -- The resolved row's blocker filter is pairwise too, and Space Beleren's +1
    -- writes one there.
    beleren <- S.printingOf s registry "Space Beleren"
    let sameSector = atomJson (Filter.Type.Shares Trait.Sector Anchor.Source)
    Spec.assertEqWith s "Space Beleren's is in a resolved evasion's blocker filter" (admitted sameSector (CardSpec.survey (S.combinedFace beleren)), outside sameSector (CardSpec.survey (S.combinedFace beleren))) ((1, 0, 0, 0, 0, 0, 0, 0, 0, 0), 0)
    kasmina <- S.printingOf s registry "Kasmina, Enigma Sage"
    Spec.assertEqWith s "Kasmina, Enigma Sage's is in a search's filter" (admitted sameColor (CardSpec.survey (S.combinedFace kasmina)), outside sameColor (CardSpec.survey (S.combinedFace kasmina))) ((0, 0, 0, 0, 0, 0, 0, 1, 0, 0), 0)
    warchief <- S.printingOf s registry "Mistform Warchief"
    let sameType = atomJson (Filter.Type.Shares Trait.CreatureType Anchor.Source)
    Spec.assertEqWith s "Mistform Warchief's is in a cost modifier's spells" (admitted sameType (CardSpec.survey (S.combinedFace warchief)), outside sameType (CardSpec.survey (S.combinedFace warchief))) ((0, 0, 0, 0, 0, 0, 0, 0, 1, 0), 0)
    -- NOT vacuous the other way either: the same counter over a hand-built face
    -- that DOES carry each atom -- buried under all three combinators, in a
    -- layer-6 static ability's affected set, outside the after-every-layer
    -- position Projection.affectedContext is read in -- finds it. An effect's ObjectRef would answer
    -- (Resolve.Slots.effectContext frames it, as it does a search's filter), but
    -- no card writes one there, so the lint refuses it in the safe direction.
    piker <- S.printingOf s registry "Goblin Piker"
    let atoms = [Filter.Type.Measures (Measures.MkMeasures Measure.Power Comparison.LessThan (Operand.OfSource Measure.Power)), Filter.Type.Shares Trait.Name Anchor.Source, Filter.Type.Shares Trait.Color Anchor.Source, Filter.Type.Shares Trait.Sector Anchor.Source]
        planted atom =
          (S.combinedFace piker)
            { Face.staticAbilities =
                [ StaticAbility.MkStaticAbility
                    (Affected.Matching (Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not atom]]))
                    Nothing
                    Set.empty
                    Nothing
                    Nothing
                    False
                    (NonEmpty.singleton (Modification.LoseAllAbilities Nothing))
                ]
            }
    Spec.assertEqWith s "a planted atom is seen" (zipWith (\needle atom -> outside needle (CardSpec.survey (planted atom))) needles atoms) [1, 1, 1, 1]
    base <- S.printingOf s registry "Secret Base"
    Spec.assertEqWith s "Secret Base's is in a mana restriction, and a planted one is seen" (fmap (outside sameWatermark . CardSpec.survey) [S.combinedFace base, planted (Filter.Type.Shares Trait.Watermark Anchor.Source)]) [0, 1]
  -- CR 120.1: what the SOURCE dealt is answerable only where
  -- Parun.Engine.Projection.withCharacteristicsOf fills it; empty inside the CR
  -- 613 layer fold and a bare Filter.contextFor, so a card's affected set would
  -- be a silent False. Admits the two positions a resolving or targeting ability
  -- frames through Projection.framedWith.
  Spec.it s "CR 120.1 no card asks what its source dealt outside the positions that fill it" $ do
    let bySource atom = case atom of
          Filter.Type.DealtDamageTo asked -> DealtDamageTo.dealer asked == Actor.Source
          _ -> False
        atoms = decodedAtoms "DealtDamageTo" bySource
        admitted c =
          Foldable.sum
            (fmap (\(_, f) -> atoms (atomJson f)) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.SourceHostFramed, CardSpec.InTargetSlot]) (CardSpec.surveyedFilters c)))
        outside c = atoms (CardSpec.encodingWith ["DealtDamageTo"] c) - admitted c
        offenders = fmap fst (filter (Foldable.any (\c -> outside c /= 0) . snd) pool)
    Spec.assertEqWith s "the atom sits only where the source's damage is filled" (fmap (S.nameOf . Printing.card) offenders) []
    hellkite <- S.printingOf s registry "Steel Hellkite"
    Spec.assertEqWith s "NOT vacuous: Steel Hellkite's is accepted" (admitted (CardSpec.survey (S.combinedFace hellkite)), outside (CardSpec.survey (S.combinedFace hellkite))) (1, 0)
    let atom = Filter.Type.DealtDamageTo DealtDamageTo.MkDealtDamageTo {DealtDamageTo.party = DamagedParty.Anyone, DealtDamageTo.kind = Nothing, DealtDamageTo.window = Lookback.ThisTurn, DealtDamageTo.dealer = Actor.Source}
        planted =
          (S.combinedFace hellkite)
            { Face.staticAbilities =
                [ StaticAbility.MkStaticAbility
                    (Affected.Matching (Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not atom]]))
                    Nothing
                    Set.empty
                    Nothing
                    Nothing
                    False
                    (NonEmpty.singleton (Modification.LoseAllAbilities Nothing))
                ]
            }
    Spec.assertEqWith s "a planted atom in an affected set is seen" (outside (CardSpec.survey planted)) 1
  -- CR 702.122c / 702.110b: what the SOURCE crewed or exploited is filled where
  -- what it dealt is (Projection.withCharacteristicsOf), which Parun.Engine.Event.Match's
  -- bearer context reaches too, so a trigger condition is admitted as well, and
  -- the resolution's own context, so a clause's "if" is (ClauseGateFramed).
  Spec.it s "CR 702.122c no card asks what its source crewed or exploited outside the positions that fill it" $ do
    let bySource atom = case atom of
          Filter.Type.ActedOnThisTurn asked -> ActedOn.actor asked == Actor.Source
          _ -> False
        atoms = decodedAtoms "ActedOnThisTurn" bySource
        admitted c =
          Foldable.sum
            (fmap (\(_, f) -> atoms (atomJson f)) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.SourceHostFramed, CardSpec.InTargetSlot, CardSpec.ClauseGateFramed, CardSpec.TriggerConditionFramed, CardSpec.DepartedPermanentFramed]) (CardSpec.surveyedFilters c)))
        outside c = atoms (CardSpec.encodingWith ["ActedOnThisTurn"] c) - admitted c
        offenders = fmap fst (filter (Foldable.any (\c -> outside c /= 0) . snd) pool)
    Spec.assertEqWith s "the atom sits only where the source's acts are filled" (fmap (S.nameOf . Printing.card) offenders) []
    balthier <- S.printingOf s registry "Balthier and Fran"
    Spec.assertEqWith s "NOT vacuous: Balthier and Fran's is accepted" (admitted (CardSpec.survey (S.combinedFace balthier)), outside (CardSpec.survey (S.combinedFace balthier))) (1, 0)
    scavenger <- S.printingOf s registry "Silumgar Scavenger"
    Spec.assertEqWith s "NOT vacuous: Silumgar Scavenger's is accepted" (admitted (CardSpec.survey (S.combinedFace scavenger)), outside (CardSpec.survey (S.combinedFace scavenger))) (1, 0)
    let planted =
          (S.combinedFace balthier)
            { Face.staticAbilities =
                [ StaticAbility.MkStaticAbility
                    (Affected.Matching (Filter.Type.And [Filter.Type.HasCardType CardType.Creature, Filter.Type.ActedOnThisTurn (ActedOn.MkActedOn PairedAction.Crew Actor.Source)]))
                    Nothing
                    Set.empty
                    Nothing
                    Nothing
                    False
                    (NonEmpty.singleton (Modification.LoseAllAbilities Nothing))
                ]
            }
    Spec.assertEqWith s "a planted atom in an affected set is seen" (outside (CardSpec.survey planted)) 1
  -- CR 120.1: what a SLOT's object dealt is filled by
  -- Parun.Engine.Projection.framedBySlots, and an absent key is vacuously True
  -- for CR 601.2c's offer, so anywhere but a target slot the atom would admit
  -- everything. Glen Elendra's "that player" is the one position admitted.
  Spec.it s "CR 120.1 no card asks what a slot's object dealt outside a target slot" $ do
    let bySlot atom = case atom of
          Filter.Type.DealtDamageTo asked -> case DealtDamageTo.dealer asked of
            Actor.InSlot _ -> True
            Actor.Candidate -> False
            Actor.Source -> False
          _ -> False
        atoms = decodedAtoms "DealtDamageTo" bySlot
        admitted c =
          Foldable.sum
            (fmap (\(_, f) -> atoms (atomJson f)) (filter (\(framing, _) -> framing == CardSpec.InTargetSlot) (CardSpec.surveyedFilters c)))
        outside c = atoms (CardSpec.encodingWith ["DealtDamageTo"] c) - admitted c
        offenders = fmap fst (filter (Foldable.any (\c -> outside c /= 0) . snd) pool)
    Spec.assertEqWith s "the atom sits only in a target slot" (fmap (S.nameOf . Printing.card) offenders) []
    glen <- S.printingOf s registry "Glen Elendra"
    Spec.assertEqWith s "NOT vacuous: Glen Elendra's is accepted" (admitted (CardSpec.survey (S.combinedFace glen)), outside (CardSpec.survey (S.combinedFace glen))) (1, 0)
    let atom = Filter.Type.DealtDamageTo DealtDamageTo.MkDealtDamageTo {DealtDamageTo.party = DamagedParty.Anyone, DealtDamageTo.kind = Nothing, DealtDamageTo.window = Lookback.ThisTurn, DealtDamageTo.dealer = Actor.InSlot (SlotName.MkSlotName (Text.pack "yours"))}
        planted =
          (S.combinedFace glen)
            { Face.staticAbilities =
                [ StaticAbility.MkStaticAbility
                    (Affected.Matching (Filter.Type.And [Filter.Type.HasCardType CardType.Creature, atom]))
                    Nothing
                    Set.empty
                    Nothing
                    Nothing
                    False
                    (NonEmpty.singleton (Modification.LoseAllAbilities Nothing))
                ]
            }
    Spec.assertEqWith s "a planted atom in an affected set is seen" (outside (CardSpec.survey planted)) 1
  -- CR 702.22c: the SOURCE's bandmates are filled in
  -- Projection.withCharacteristicsFrom and in a replacement row's own Filters
  -- (Replacement.candidateContext), and empty in the CR 613 layer fold and a
  -- bare Filter.contextFor, so a card's affected set would be a silent False.
  --
  -- IsBlockPartnerOf Source needs no fence: its sourceBlocked half is only the
  -- departed source's fallback, and the live half reads Context.source, which
  -- every position fills.
  Spec.it s "CR 702.22c no card asks its source's bandmates outside the positions that fill them" $ do
    let atoms = decodedAtoms "BandmateOfSource" (const True)
        admitted c =
          Foldable.sum
            (fmap (\(_, f) -> atoms (atomJson f)) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.SourceHostFramed, CardSpec.ReplacementRowFramed, CardSpec.InTargetSlot, CardSpec.TriggerConditionFramed, CardSpec.DepartedPermanentFramed]) (CardSpec.surveyedFilters c)))
        outside c = atoms (CardSpec.encodingWith ["BandmateOfSource"] c) - admitted c
        offenders = fmap fst (filter (Foldable.any (\c -> outside c /= 0) . snd) pool)
    Spec.assertEqWith s "the atom sits only where the source's bandmates are filled" (fmap (S.nameOf . Printing.card) offenders) []
    engine <- S.printingOf s registry "Urza's Engine"
    Spec.assertEqWith s "NOT vacuous: Urza's Engine's is accepted" (admitted (CardSpec.survey (S.combinedFace engine)), outside (CardSpec.survey (S.combinedFace engine))) (1, 0)
    camel <- S.printingOf s registry "Camel"
    Spec.assertEqWith s "NOT vacuous: Camel's recipient is accepted" (admitted (CardSpec.survey (S.combinedFace camel)), outside (CardSpec.survey (S.combinedFace camel))) (1, 0)
    let planted =
          (S.combinedFace engine)
            { Face.staticAbilities =
                [ StaticAbility.MkStaticAbility
                    (Affected.Matching (Filter.Type.And [Filter.Type.HasCardType CardType.Creature, Filter.Type.BandmateOfSource]))
                    Nothing
                    Set.empty
                    Nothing
                    Nothing
                    False
                    (NonEmpty.singleton (Modification.LoseAllAbilities Nothing))
                ]
            }
    Spec.assertEqWith s "a planted atom in an affected set is seen" (outside (CardSpec.survey planted)) 1
  -- Unprinted: an actor naming a slot ("crewed by that creature"), which no
  -- context fills (Parun.Engine.Filter's ActedOnThisTurn arm).
  Spec.it s "CR 702.122c no card names a slot as the actor" $ do
    let bySlot atom = case atom of
          Filter.Type.ActedOnThisTurn (ActedOn.MkActedOn _ (Actor.InSlot _)) -> True
          _ -> False
        atoms = decodedAtoms "ActedOnThisTurn" bySlot
        offenders = fmap fst (filter (Foldable.any ((/= 0) . atoms . CardSpec.encodingWith ["ActedOnThisTurn"]) . snd) pool)
    Spec.assertEqWith s "no actor names a slot" (fmap (S.nameOf . Printing.card) offenders) []
    balthier <- S.printingOf s registry "Balthier and Fran"
    let face = S.combinedFace balthier
        planted =
          face
            { Face.staticAbilities =
                [ StaticAbility.MkStaticAbility
                    (Affected.Matching (Filter.Type.And [Filter.Type.HasCardType CardType.Creature, Filter.Type.ActedOnThisTurn (ActedOn.MkActedOn PairedAction.Crew (Actor.InSlot (SlotName.MkSlotName (Text.pack "it"))))]))
                    Nothing
                    Set.empty
                    Nothing
                    Nothing
                    False
                    (NonEmpty.singleton (Modification.LoseAllAbilities Nothing))
                ]
            }
    Spec.assertEqWith s "NOT vacuous: the real Balthier and Fran is accepted" (atoms (CardSpec.encodeFace face)) 0
    Spec.assertEqWith s "a planted slot crewer is seen" (atoms (CardSpec.encodeFace planted)) 1
  -- CR 400.7: what the SOURCE was before its move is filled where what it
  -- crewed is (Projection.withCharacteristicsOf), so the same positions admit it,
  -- with a replacement row's, read through Replacement.candidateContext.
  Spec.it s "CR 400.7 no card asks what its source was before its move outside the positions that fill it" $ do
    let atoms = jsonAtoms (Text.pack "BecameSource")
        admitted c =
          Foldable.sum
            (fmap (\(_, f) -> atoms (atomJson f)) (filter (\(framing, _) -> Foldable.elem framing [CardSpec.SourceHostFramed, CardSpec.InTargetSlot, CardSpec.TriggerConditionFramed, CardSpec.DepartedPermanentFramed, CardSpec.ReplacementRowFramed]) (CardSpec.surveyedFilters c)))
        outside c = CardSpec.surveyedAtoms (Text.pack "BecameSource") c - admitted c
        offenders = fmap fst (filter (Foldable.any (\c -> outside c /= 0) . snd) pool)
    Spec.assertEqWith s "the atom sits only where the source's earlier incarnation is filled" (fmap (S.nameOf . Printing.card) offenders) []
    alania <- S.printingOf s registry "Alania, Divergent Storm"
    Spec.assertEqWith s "NOT vacuous: Alania, Divergent Storm's is accepted" (admitted (CardSpec.survey (S.combinedFace alania)), outside (CardSpec.survey (S.combinedFace alania))) (1, 0)
    entity <- S.printingOf s registry "Storm Entity"
    Spec.assertEqWith s "NOT vacuous: Storm Entity's is accepted" (admitted (CardSpec.survey (S.combinedFace entity)), outside (CardSpec.survey (S.combinedFace entity))) (1, 0)
    let planted =
          (S.combinedFace alania)
            { Face.staticAbilities =
                [ StaticAbility.MkStaticAbility
                    (Affected.Matching (Filter.Type.And [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not Filter.Type.BecameSource]))
                    Nothing
                    Set.empty
                    Nothing
                    Nothing
                    False
                    (NonEmpty.singleton (Modification.LoseAllAbilities Nothing))
                ]
            }
    Spec.assertEqWith s "a planted atom in an affected set is seen" (outside (CardSpec.survey planted)) 1
  -- CR 702.140a's comparison is the source-comparison atom's owner trait, and
  -- its one filler is Parun.Engine.Target.slotContext -- so it is answerable
  -- only inside a TARGET SLOT's own filter and would be a silent False in an
  -- affected set, a Count filter, a cost criterion or a search filter. Only
  -- Parun.Engine.Keyword writes it -- mutate -- and into a slot the rule MINTS
  -- rather than one a card authors, so what is swept here is every card filter
  -- alike.
  Spec.it s "CR 702.140a no card writes a source-owner comparison" $ do
    let count = occurrences (atomJson (Filter.Type.Shares Trait.Owner Anchor.Source))
        atoms = count . CardSpec.encodeFace
        offenders = fmap fst (filter (Foldable.any ((/= 0) . count . CardSpec.surveyedEncoding) . snd) pool)
    Spec.assertEqWith s "the atom is the engine's alone" (fmap (S.nameOf . Printing.card) offenders) []
    -- NOT vacuous, the sweeps above's reason: the same counter over a hand-built
    -- face that DOES carry the atom finds it.
    piker <- S.printingOf s registry "Goblin Piker"
    let buried = Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not (Filter.Type.Shares Trait.Owner Anchor.Source)]]
        planted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just buried))) Seq.empty
            }
    Spec.assertEqWith s "a planted atom is seen" (atoms planted) 1
  -- CR 508.5's atom is answerable only where the CONTEXT supplies
  -- Filter.Context.defendingPlayers:
  --
  -- - a target slot (Parun.Engine.Target.admittedGiven);
  -- - a CR 508.1c gate, and a combat restriction GRANTED as a Rules ability
  --   (Parun.Engine.CombatRestriction.inForce);
  -- - a source that is itself attacking or was removed from combat, so a static
  --   ability affecting just its source and the source's own "whenever this
  --   creature attacks" ability (Parun.Engine.SourceContext.framedWith);
  -- - the modifications of a static ability affecting its source's host, never
  --   its condition or affected set (CR 508.5a,
  --   Parun.Engine.Projection.applyModification);
  -- - a damage trigger binding one damager (Batching.EachOccurrence), or the
  --   defending player its controller chose as it resolved
  --   (Parun.Engine.Projection.framedBySlots);
  -- - an activation restriction of a source with no attack
  --   (Parun.Engine.ActivationRestriction.onlyIfHolds).
  --
  -- Any OTHER position -- an Aura's or anthem's static, a search filter,
  -- another triggered ability -- goes unproved and may be a silent False; this
  -- sweeps the atom out of them. A target slot of a trigger on ANOTHER creature
  -- attacking or blocking is swept too: the slot reads the source's attack or
  -- the controller's choice, where CR 508.5 names the trigger's own attacker's
  -- defending player, which that trigger binds as `thatPlayer`.
  Spec.it s "CR 508.5 no card writes ControlledByRole Defending outside a combat restriction, an ability of its own attacking source, a modification of its source's host, a damage trigger, an activation restriction or a target slot not of another creature's attack trigger" $ do
    let needle = atomJson (Filter.Type.ControlledByRole PlayerRole.Defending)
        atoms c = occurrences needle (CardSpec.encodeFace c)
        inSlots c =
          Foldable.sum
            ( do
                (CardSpec.InTargetSlot, f) <- CardSpec.cardFilters c
                pure (occurrences needle (atomJson f))
            )
        onItsSource ability = StaticAbility.affected ability == Affected.Matching Filter.Type.IsSource
        -- Only the modifications: applyModification's context answers, while
        -- the condition and the affected set are read without one.
        onItsHost ability = case StaticAbility.affected ability of
          Affected.Attached -> True
          Affected.Matching (Filter.Type.And conjuncts) -> Foldable.elem (Filter.Type.HasAttached Filter.Type.IsSource) conjuncts
          _ -> False
        modification = occurrences needle . Codec.encode (Modification.Codec.codec (GrantedAbility.Codec.codec Card.codec))
        hostResidue c ability = atoms c {Face.staticAbilities = [ability]} - atoms c {Face.staticAbilities = []} - Foldable.sum (fmap modification (StaticAbility.modifications ability))
        framedTrigger ability = case TriggeredAbility.condition ability of
          TriggerCondition.Attacks (AttackTrigger.Attacker trigger) -> AttackerTrigger.creature trigger == Filter.Type.IsSource
          TriggerCondition.DealsDamage trigger -> DamageTrigger.batching trigger == Batching.EachOccurrence
          _ -> False
        anotherAttacks condition = case condition of
          TriggerCondition.AnyOf conditions -> Foldable.any anotherAttacks conditions
          TriggerCondition.Attacks (AttackTrigger.Attacker trigger) -> AttackerTrigger.creature trigger /= Filter.Type.IsSource
          TriggerCondition.Attacks (AttackTrigger.Unblocked trigger) -> UnblockedTrigger.creature trigger /= Filter.Type.IsSource
          TriggerCondition.Blocks trigger -> BlockTrigger.creature trigger /= Filter.Type.IsSource
          _ -> False
        inWatcherSlots c =
          Foldable.sum
            ( do
                ability <- Face.triggeredAbilities c <> CardSpec.grantedTriggeredAbilities c
                Monad.guard (anotherAttacks (TriggeredAbility.condition ability))
                (CardSpec.InTargetSlot, f) <- CardSpec.triggeredAbilityFilters ability
                pure (occurrences needle (atomJson f))
            )
        granted = occurrences needle . Codec.encode (GrantedAbility.Codec.codec Card.codec) . GrantedAbility.Rules
        inGrantedGates c = Foldable.sum (fmap (\rules -> granted rules - granted rules {RuleAbilities.combatRestrictions = []}) (CardSpec.grantedRuleAbilities c))
        gated restriction = case restriction of
          ActivationRestriction.OnlyIf _ -> True
          _ -> False
        ungated ability = ability {ActivatedAbility.restrictions = filter (not . gated) (ActivatedAbility.restrictions ability)}
        elsewhere c = let bare = c {Face.combatRestrictions = [], Face.staticAbilities = filter (\a -> not (onItsSource a || onItsHost a)) (Face.staticAbilities c), Face.triggeredAbilities = filter (not . framedTrigger) (Face.triggeredAbilities c), Face.activatedAbilities = fmap ungated (Face.activatedAbilities c)} in atoms bare - inSlots bare + inWatcherSlots bare - inGrantedGates bare + Foldable.sum (fmap (hostResidue bare) (filter onItsHost (Face.staticAbilities c)))
        -- Only a face whose encoding holds the atom can hold it elsewhere.
        offenders = fmap fst (filter (Foldable.any (\c -> CardSpec.surveyedMayHold needle c && occurrences needle (CardSpec.surveyedEncoding c) /= 0 && elsewhere (CardSpec.surveyedFace c) /= 0) . snd) pool)
    Spec.assertEqWith s "the atom is the engine's alone outside a gate" (fmap (S.nameOf . Printing.card) offenders) []
    -- Legs of anti-vacuity, because the narrowing above could hide a real
    -- offender by blinding the counter rather than by being true.
    --
    -- One: the pool DOES write the atom, in the position the narrowing accepts.
    -- Armored Galleon's CR 508.1c gate is the whole of its text, so the counter
    -- sees it and `elsewhere` does not.
    galleon <- S.printingOf s registry "Armored Galleon"
    Spec.assertEqWith s "the Galleon's gate carries the atom" (atoms (S.combinedFace galleon)) 1
    Spec.assertEqWith s "and nothing outside it does" (elsewhere (S.combinedFace galleon)) 0
    -- Two: the same counter over a hand-built face carrying the atom in a target
    -- slot finds it, and `elsewhere` does not -- the position Sensational
    -- Spider-Man writes it in.
    piker <- S.printingOf s registry "Goblin Piker"
    let buried = Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not (Filter.Type.ControlledByRole PlayerRole.Defending)]]
        targetSlot = TargetSlot.required Pool.Creatures (Just buried)
        planted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) targetSlot) Seq.empty
            }
    Spec.assertEqWith s "a planted atom is seen" (atoms planted) 1
    Spec.assertEqWith s "and in a target slot it is accepted" (elsewhere planted) 0
    -- Three: the same atom in a counter restriction's affected set is an
    -- offence, which is what says neither subtraction drops the rest of the face.
    let affected = (S.combinedFace piker) {Face.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put (Affected.Matching buried) Nothing]}
    Spec.assertEqWith s "and outside both positions it is still seen" (elsewhere affected) 1
    -- Four: Gaea's Liege's statics carry the atom and are accepted, and the same
    -- abilities affecting anything but their source, an anthem's shape, are not.
    liege <- S.printingOf s registry "Gaea's Liege"
    let liegeFace = S.combinedFace liege
        anthem = liegeFace {Face.staticAbilities = fmap (\ability -> ability {StaticAbility.affected = Affected.Matching (Filter.Type.HasCardType CardType.Creature)}) (Face.staticAbilities liegeFace)}
    Spec.assertBool s (atoms liegeFace /= 0) "the Liege's statics carry the atom"
    Spec.assertEqWith s "and on their source they are accepted" (elsewhere liegeFace) 0
    Spec.assertEqWith s "and as an anthem they are not" (elsewhere anthem) (atoms liegeFace)
    -- Five: Swathcutter Giant's attack trigger carries the atom and is accepted,
    -- and the same ability on any creature's attack is not.
    giant <- S.printingOf s registry "Swathcutter Giant"
    let giantFace = S.combinedFace giant
        anyAttacker ability = case TriggeredAbility.condition ability of
          TriggerCondition.Attacks (AttackTrigger.Attacker trigger) -> ability {TriggeredAbility.condition = TriggerCondition.Attacks (AttackTrigger.Attacker trigger {AttackerTrigger.creature = Filter.Type.HasCardType CardType.Creature})}
          _ -> ability
        watcher = giantFace {Face.triggeredAbilities = fmap anyAttacker (Face.triggeredAbilities giantFace)}
    Spec.assertBool s (atoms giantFace /= 0) "the Giant's trigger carries the atom"
    Spec.assertEqWith s "and on its own attack it is accepted" (elsewhere giantFace) 0
    Spec.assertEqWith s "and on any creature's attack it is not" (elsewhere watcher) (atoms giantFace)
    -- Nor in a target slot of any creature's attack, Elite Scaleguard's shape:
    -- Spring Splasher's slot carries the atom and is accepted on its own attack.
    splasher <- S.printingOf s registry "Spring Splasher"
    let splasherFace = S.combinedFace splasher
        slotWatcher = splasherFace {Face.triggeredAbilities = fmap anyAttacker (Face.triggeredAbilities splasherFace)}
    Spec.assertEqWith s "the Splasher's target slot carries the atom" (atoms splasherFace) 1
    Spec.assertEqWith s "and on its own attack it is accepted" (elsewhere splasherFace) 0
    Spec.assertEqWith s "and in a slot of any creature's attack it is not" (elsewhere slotWatcher) 1
    -- And Snowblind's statics on its host carry the atom and are
    -- accepted, and the same abilities as an anthem are not.
    snowblind <- S.printingOf s registry "Snowblind"
    let snowblindFace = S.combinedFace snowblind
        unhosted = snowblindFace {Face.staticAbilities = fmap (\ability -> ability {StaticAbility.affected = Affected.Matching (Filter.Type.HasCardType CardType.Creature)}) (Face.staticAbilities snowblindFace)}
    Spec.assertBool s (atoms snowblindFace /= 0) "Snowblind's statics carry the atom"
    Spec.assertEqWith s "and on its host they are accepted" (elsewhere snowblindFace) 0
    Spec.assertEqWith s "and as an anthem they are not" (elsewhere unhosted) (atoms snowblindFace)
    -- Nor in a host static's condition, which no context answers.
    let defendersLand = Condition.Type.Compares (Compares.MkCompares (Quantity.Type.Count (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.Type.ControlledByRole PlayerRole.Defending) Aggregation.Members)) Comparison.AtLeast (Quantity.Type.Literal 1))
        conditioned = snowblindFace {Face.staticAbilities = fmap (\ability -> ability {StaticAbility.condition = Just defendersLand}) (Face.staticAbilities snowblindFace)}
    Spec.assertEqWith s "and in their condition it is not" (elsewhere conditioned) (Foldable.length (Face.staticAbilities snowblindFace))
    -- Six: Veiled Serpent's granted gate carries the atom and is accepted, and the
    -- same atom in a granted counter restriction is not.
    serpent <- S.printingOf s registry "Veiled Serpent"
    let serpentFace = S.combinedFace serpent
        grantRules rules = (S.combinedFace piker) {Face.spell = Mint.oneMode (Seq.singleton (Effect.ModifyTarget (ModifyTarget.MkModifyTarget Duration.UntilEndOfTurn (Modification.GainAbility (GrantedAbility.Rules rules)) (ObjectRef.EachMatching Filter.Type.IsSource) Nothing)))}
        grantedCounter = grantRules mempty {RuleAbilities.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put (Affected.Matching buried) Nothing]}
    Spec.assertEqWith s "the Serpent's granted gate carries the atom" (atoms serpentFace) 1
    Spec.assertEqWith s "and as a granted gate it is accepted" (elsewhere serpentFace) 0
    Spec.assertEqWith s "and in a granted counter restriction it is not" (elsewhere grantedCounter) 1
    -- Seven: Kusari-Gama's damage trigger, binding one damager, carries the atom
    -- and is accepted, and the same trigger batched, binding several, is not.
    gama <- S.printingOf s registry "Kusari-Gama"
    let gamaFace = S.combinedFace gama
        batch ability = case TriggeredAbility.condition ability of
          TriggerCondition.DealsDamage trigger -> ability {TriggeredAbility.condition = TriggerCondition.DealsDamage trigger {DamageTrigger.batching = Batching.OneOrMore}}
          _ -> ability
        batched = gamaFace {Face.triggeredAbilities = fmap batch (Face.triggeredAbilities gamaFace)}
    Spec.assertEqWith s "Kusari-Gama's trigger carries the atom" (atoms gamaFace) 1
    Spec.assertEqWith s "and on a one-damager trigger it is accepted" (elsewhere gamaFace) 0
    Spec.assertEqWith s "and on a batched one it is not" (elsewhere batched) 1
    -- Eight: Kjeldoran Guard's activation restriction carries the atom and is
    -- accepted, and the same condition as the ability's "as long as" gate is not.
    guard <- S.printingOf s registry "Kjeldoran Guard"
    let guardFace = S.combinedFace guard
        asLongAs ability = case ActivatedAbility.restrictions ability of
          [window, ActivationRestriction.OnlyIf condition] -> ability {ActivatedAbility.restrictions = [window], ActivatedAbility.condition = Just condition}
          _ -> ability
        ungranted = guardFace {Face.activatedAbilities = fmap asLongAs (Face.activatedAbilities guardFace)}
    Spec.assertEqWith s "the Guard's restriction carries the atom" (atoms guardFace) 1
    Spec.assertEqWith s "and as an activation restriction it is accepted" (elsewhere guardFace) 0
    Spec.assertEqWith s "and as an as-long-as gate it is not" (elsewhere ungranted) 1
  -- CR 802.2a: a source with no attack chooses its defending player through
  -- the targets (Parun.Engine.Target.targetsChoseDefending), which settles the
  -- choice only where a slot's filter conjoins the atom. Anywhere else in a
  -- target slot it names nobody and the choice would need asking (MTGJSON
  -- AtomicCards, 2026-10, no hit).
  Spec.it s "CR 802.2a no card writes ControlledByRole Defending in a target slot but as a conjunct" $ do
    let needle = atomJson (Filter.Type.ControlledByRole PlayerRole.Defending)
        unsettled c =
          Foldable.length
            ( do
                (CardSpec.InTargetSlot, f) <- CardSpec.surveyedFilters c
                Monad.guard (occurrences needle (atomJson f) /= 0)
                Monad.guard (not (Target.settlesDefendingPlayer f))
                pure ()
            )
        offenders = fmap fst (filter (Foldable.any ((/= 0) . unsettled) . snd) pool)
    Spec.assertEqWith s "the atom is a conjunct wherever a target slot writes it" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: Yare's conjunct is accepted, and the same slot negated is
    -- seen.
    yare <- S.printingOf s registry "Yare"
    piker <- S.printingOf s registry "Goblin Piker"
    let negated = TargetSlot.required Pool.Creatures (Just (Filter.Type.And [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not (Filter.Type.ControlledByRole PlayerRole.Defending)]))
        planted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) negated) Seq.empty
            }
    Spec.assertEqWith s "Yare's slot settles the choice" (unsettled (CardSpec.survey (S.combinedFace yare))) 0
    Spec.assertEqWith s "and a negated atom does not" (unsettled (CardSpec.survey planted)) 1
  -- CR 508.5's role asked of a PLAYER candidate is printed only in a CR 508.1c
  -- gate (Vantress Gargoyle), which Parun.Engine.CombatRestriction.inForce
  -- reads once per defending player; "target defending player" is unprinted
  -- (MTGJSON AtomicCards, 2026-11-18), and no other position is proved to fill
  -- Filter.Context.defendingPlayers for a player.
  Spec.it s "CR 508.5 no card writes IsPlayerInRole Defending outside a combat restriction" $ do
    let needle = atomJson (Filter.Type.IsPlayerInRole PlayerRole.Defending)
        atoms c = occurrences needle (CardSpec.encodeFace c)
        elsewhere c = atoms c {Face.combatRestrictions = []}
        -- Only a face whose encoding holds the atom can hold it elsewhere.
        offenders = fmap fst (filter (Foldable.any (\c -> CardSpec.surveyedMayHold needle c && occurrences needle (CardSpec.surveyedEncoding c) /= 0 && elsewhere (CardSpec.surveyedFace c) /= 0) . snd) pool)
    Spec.assertEqWith s "the atom is a gate's alone" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: Vantress Gargoyle's gate carries the atom and is accepted, the
    -- same atom planted in a player target slot is an offence, and Cmdr. Troi's
    -- Active one is not the atom.
    gargoyle <- S.printingOf s registry "Vantress Gargoyle"
    piker <- S.printingOf s registry "Goblin Piker"
    troi <- S.printingOf s registry "Cmdr. Troi, Outgoing Empath"
    Spec.assertEqWith s "the Gargoyle's gate carries the atom" (atoms (S.combinedFace gargoyle)) 1
    Spec.assertEqWith s "and nothing outside it does" (elsewhere (S.combinedFace gargoyle)) 0
    let targetSlot = TargetSlot.required Pool.Players (Just (Filter.Type.And [Filter.Type.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent), Filter.Type.IsPlayerInRole PlayerRole.Defending]))
        planted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) targetSlot) Seq.empty
            }
    Spec.assertEqWith s "a planted atom is seen" (elsewhere planted) 1
    Spec.assertEqWith s "and the Active one is not" (atoms (S.combinedFace troi)) 0
  -- CR 122.1: no printed card compares an object's counters against another
  -- object's (MTGJSON AtomicCards, 2026-11-24, "most ... counters", "more ...
  -- counters than", no object hit), so card data keeps HasCounters to a number
  -- or the candidate's own measure. See measuredCounterAtoms.
  Spec.it s "CR 122.1 no card writes HasCounters against another object's measure" $ do
    let offenders = fmap fst (filter (Foldable.any ((/= 0) . measuredCounterAtoms) . snd) pool)
    Spec.assertEqWith s "every HasCounters operand is a number or the candidate's own" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: Figure of Destiny Avatar's EnclosingAmount operand and
    -- Corrosion's Own one are read and accepted, and a planted other-candidates
    -- or source operand is seen.
    corrosion <- S.printingOf s registry "Corrosion"
    Spec.assertBool s (jsonAtoms (Text.pack "Own") (CardSpec.encodeFace (S.combinedFace corrosion)) /= 0) "Corrosion carries an Own operand"
    Spec.assertEqWith s "and it is accepted" (measuredCounterAtoms (CardSpec.survey (S.combinedFace corrosion))) 0
    avatar <- S.printingOf s registry "Figure of Destiny Avatar"
    piker <- S.printingOf s registry "Goblin Piker"
    let avatarFace = S.combinedFace avatar
        planted operand =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just (Filter.Type.And [Filter.Type.HasCardType CardType.Creature, Filter.Type.HasCounters Comparison.AtLeast operand CounterKind.PlusOnePlusOne])))) Seq.empty
            }
    Spec.assertBool s (jsonAtoms (Text.pack "HasCounters") (CardSpec.encodeFace avatarFace) /= 0) "the Avatar carries HasCounters"
    Spec.assertEqWith s "and its EnclosingAmount operand is accepted" (measuredCounterAtoms (CardSpec.survey avatarFace)) 0
    Spec.assertEqWith s "a literal operand is accepted" (measuredCounterAtoms (CardSpec.survey (planted (Operand.Literal 3)))) 0
    Spec.assertEqWith s "an other-candidates operand is seen" (measuredCounterAtoms (CardSpec.survey (planted (Operand.OfEachOtherCandidate (OtherCandidates.MkOtherCandidates Measure.Power CandidateScope.EveryCandidate))))) 1
    Spec.assertEqWith s "and a source one" (measuredCounterAtoms (CardSpec.survey (planted (Operand.OfSource Measure.ManaValue)))) 1
  -- CR 603.2's baked half: a PlayerId that only a resolution can know,
  -- round-tripped by a total codec, so nothing but this keeps card JSON from
  -- naming a seat (#199). The UNBAKED atom beside it is card data and is not swept
  -- (Parun.Engine.Resolve.Slots.modeSlots checks the slot it names).
  Spec.it s "CR 603.2 no card writes HeldByPlayer" $ do
    let atomsIn = jsonAtoms (Text.pack "HeldByPlayer")
        atoms = atomsIn . CardSpec.encodeFace
        offenders = fmap fst (filter (Foldable.any ((/= 0) . CardSpec.surveyedAtoms (Text.pack "HeldByPlayer")) . snd) pool)
    Spec.assertEqWith s "the baked atom is the engine's alone" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous, for the sibling sweep's reason: the same counter over a
    -- hand-built face carrying the atom in a target slot finds it.
    piker <- S.printingOf s registry "Goblin Piker"
    let buried = Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not (Filter.Type.HeldByPlayer Holder.Controller (PlayerId.MkPlayerId 1))]]
        targetSlot = TargetSlot.required Pool.Creatures (Just buried)
        planted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) targetSlot) Seq.empty
            }
    Spec.assertEqWith s "a planted atom is seen" (atoms planted) 1
    let owned = (S.combinedFace piker) {Face.spell = Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just (Filter.Type.HeldByPlayer Holder.Owner (PlayerId.MkPlayerId 1))))) Seq.empty}
    Spec.assertEqWith s "and its owner holder" (atoms owned) 1
  -- CR 603.2c's batched untap is one event only where the untap is one: CR
  -- 502.3's turn-based untap brackets its batch, and Effect.Untap does not
  -- (Parun.Engine.Resolve.Arms.Counters.untap). So every OneOrMore untap trigger
  -- a card writes is The Millennium Calendar's, gated on its controller's untap
  -- step.
  Spec.it s "CR 603.2c no card writes a batched untap trigger outside the untap step" $ do
    calendar <- S.printingOf s registry "The Millennium Calendar"
    let untaps = batchedUntaps . CardSpec.encodeFace
        allowed = untaps (S.combinedFace calendar)
        offenders = fmap fst (filter (not . Foldable.all (Foldable.all (\y -> Foldable.elem y allowed) . batchedUntaps . CardSpec.encodingWith ["BecomesTapState"]) . snd) pool)
    Spec.assertEqWith s "the Calendar writes the one allowed shape" (Foldable.length allowed) 1
    Spec.assertEqWith s "every batched untap trigger is the Calendar's" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: the Calendar's trigger with its untap-step gate dropped is seen.
    let ungate ta = case TriggeredAbility.condition ta of
          TriggerCondition.BecomesTapState watched -> ta {TriggeredAbility.condition = TriggerCondition.BecomesTapState watched {BecomesTapState.while = Nothing}}
          _ -> ta
        planted = (S.combinedFace calendar) {Face.triggeredAbilities = fmap ungate (Face.triggeredAbilities (S.combinedFace calendar))}
    Spec.assertEqWith s "a planted ungated trigger is seen" (fmap (\y -> Foldable.elem y allowed) (untaps planted)) [False]
  -- Parun.Types.PermanentIsDealtDamage's wholeBatch reads under OneOrMore
  -- only: "one or more creatures are dealt damage" (Magmatic Galleon) has no
  -- per-source printing.
  Spec.it s "CR 603.2c no card writes wholeBatch beside EachOccurrence" $ do
    galleon <- S.printingOf s registry "Magmatic Galleon"
    let found = eachOccurrenceWholeBatches . CardSpec.encodeFace
        offenders = fmap fst (filter (not . Foldable.all (Foldable.null . eachOccurrenceWholeBatches . CardSpec.encodingWith ["EachOccurrence"]) . snd) pool)
    Spec.assertEqWith s "no card pairs them" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: the Galleon's trigger read per source is seen.
    let perSource ta = case TriggeredAbility.condition ta of
          TriggerCondition.IsDealtDamage watched -> ta {TriggeredAbility.condition = TriggerCondition.IsDealtDamage watched {PermanentIsDealtDamage.batching = Batching.EachOccurrence}}
          _ -> ta
        planted = (S.combinedFace galleon) {Face.triggeredAbilities = fmap perSource (Face.triggeredAbilities (S.combinedFace galleon))}
    Spec.assertEqWith s "a planted per-source whole batch is seen" (Foldable.length (found planted)) 1
  -- Parun.Types.PermanentIsDealtDamage's FirstTimeEachTurn reads the bearer's
  -- own first batch: Scryfall o:/dealt.*damage for the first time/, 2026-12-22,
  -- finds Hercules, Olympian Hero alone.
  Spec.it s "CR 603.2 no card writes a first-time damage trigger beyond its bearer's" $ do
    hercules <- S.printingOf s registry "Hercules, Olympian Hero"
    let found = widerFirstDamages . CardSpec.encodeFace
        offenders = fmap fst (filter (not . Foldable.all (Foldable.null . widerFirstDamages . CardSpec.encodingWith ["FirstTimeEachTurn"]) . snd) pool)
    Spec.assertEqWith s "no card writes one" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: each widening of Hercules' own trigger is seen.
    let widened f ta = case TriggeredAbility.condition ta of
          TriggerCondition.IsDealtDamage watched -> ta {TriggeredAbility.condition = TriggerCondition.IsDealtDamage (f watched)}
          _ -> ta
        planted f = (S.combinedFace hercules) {Face.triggeredAbilities = fmap (widened f) (Face.triggeredAbilities (S.combinedFace hercules))}
        widenings =
          [ \w -> w {PermanentIsDealtDamage.dealt = (PermanentIsDealtDamage.dealt w) {DealtDamage.recipient = ActingPermanent.Matching (Filter.Type.HasCardType CardType.Creature)}},
            \w -> w {PermanentIsDealtDamage.batching = Batching.EachOccurrence},
            \w -> w {PermanentIsDealtDamage.wholeBatch = True},
            \w -> w {PermanentIsDealtDamage.atLeast = 3}
          ]
    Spec.assertEqWith s "every planted widening is seen" (fmap (Foldable.length . found . planted) widenings) [1, 1, 1, 1]
  -- Parun.Types.TransformTrigger's intoItself reads under a Self subject only:
  -- no card prints "whenever a permanent transforms into [this card's name]".
  Spec.it s "CR 701.27f no card writes intoItself beside a Matching subject" $ do
    cult <- S.printingOf s registry "Cult of the Waxing Moon"
    let found = matchingIntoItselves . CardSpec.encodeFace
        offenders = fmap fst (filter (not . Foldable.all (Foldable.null . matchingIntoItselves . CardSpec.surveyedEncoding) . snd) pool)
    Spec.assertEqWith s "no card pairs them" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: the Cult's bystander trigger read into itself is seen.
    let intoItself ta = case TriggeredAbility.condition ta of
          TriggerCondition.Transforms watched -> ta {TriggeredAbility.condition = TriggerCondition.Transforms watched {TransformTrigger.intoItself = True}}
          _ -> ta
        planted = (S.combinedFace cult) {Face.triggeredAbilities = fmap intoItself (Face.triggeredAbilities (S.combinedFace cult))}
    Spec.assertEqWith s "a planted Matching into itself is seen" (Foldable.length (found planted)) 1
  -- CR 601.2c / 601.2f: "spells that target this" is written `whichTargets`,
  -- which the cast gate searches the aimings for; the same words as a
  -- `matching` atom read targets no gate-time spell has.
  Spec.it s "CR 601.2f no card reads a spell's targets in a cost change's matching" $ do
    ouphe <- S.printingOf s registry "Spellwild Ouphe"
    let found = targetBlindCostChanges . CardSpec.encodeFace
        offenders = fmap fst (filter (not . Foldable.all (Foldable.null . targetBlindCostChanges . CardSpec.encodingWith ["ModifyCost"]) . snd) pool)
    Spec.assertEqWith s "no card reads them there" (fmap (S.nameOf . Printing.card) offenders) []
    let face = S.combinedFace ouphe
        blind ability = case PlayerStaticAbility.effect ability of
          PlayerEffect.ModifyCost modifier -> ability {PlayerStaticAbility.effect = PlayerEffect.ModifyCost modifier {CostModifier.matching = Filter.Type.TargetsSource, CostModifier.whichTargets = Nothing}}
          _ -> ability
        planted = face {Face.playerAbilities = fmap blind (Face.playerAbilities face)}
    Spec.assertEqWith s "the control: Spellwild Ouphe as printed is accepted" (Foldable.length (found face)) 0
    Spec.assertEqWith s "a planted TargetsSource matching is seen" (Foldable.length (found planted)) 1
  -- CR 109.2: "targets only a single creature" means a permanent, and the atom
  -- judges a target in any zone.
  Spec.it s "CR 109.2 no card reads a single target without confining it to the battlefield" $ do
    let found = zonelessOnlyTargets . CardSpec.encodeFace
        offenders = fmap fst (filter (Foldable.any ((/= 0) . CardSpec.surveyedWalk (Text.pack "TargetsOnlyOne") (Foldable.length . zonelessOnlyTargets)) . snd) pool)
    Spec.assertEqWith s "every single target is a permanent, a player or the source" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: Muck Drubb's target slot is accepted, and refused once its
    -- nest, or one branch of it, names no zone.
    drubb <- S.printingOf s registry "Muck Drubb"
    let creature = Filter.Type.HasCardType CardType.Creature
        aimed nest = (S.combinedFace drubb) {Face.triggeredAbilities = fmap (\ta -> ta {TriggeredAbility.modal = Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "spell")) (TargetSlot.required Pool.Spells (Just (Filter.Type.TargetsOnlyOne nest)))) Seq.empty}) (Face.triggeredAbilities (S.combinedFace drubb))}
        anyPlayer = Filter.Type.IsPlayer (ControllerRelation.Related PlayerRelation.AnyPlayer)
    Spec.assertEqWith s "Muck Drubb is accepted" (Foldable.length (found (S.combinedFace drubb))) 0
    Spec.assertEqWith s "a creature in any zone is seen" (Foldable.length (found (aimed creature))) 1
    Spec.assertEqWith s "and so is one beside a player" (Foldable.length (found (aimed (Filter.Type.Or [anyPlayer, creature])))) 1
    Spec.assertEqWith s "but not a permanent beside a player" (Foldable.length (found (aimed (Filter.Type.Or [anyPlayer, Filter.Type.IsInZone Zone.Battlefield])))) 0
  -- Parun.Types.ChooseNumber's selection at random reads a bound and no
  -- chooser or floor: every random number printed ranges from 0 to a stated
  -- most, and nobody chooses it.
  Spec.it s "no card writes a random ChooseNumber with no bound or a chooser" $ do
    jaya <- S.printingOf s registry "Jaya Ballard Avatar"
    let randoms face = do
          Effect.ChooseNumber n <- CardSpec.cardAuthoredEffects face
          Monad.guard (ChooseNumber.selection n == CardSelection.AtRandom)
          pure n
        unprinted n = Maybe.isNothing (ChooseNumber.upTo n) || ChooseNumber.chooser n /= PlayerRef.Relative PlayerRelation.You
        found card = filter unprinted (randoms card)
        offenders = fmap fst (filter (Foldable.any (not . Foldable.null . found) . snd) pool)
    Spec.assertEqWith s "no card writes any" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: Jaya's random number is read, and each shape planted is seen.
    Spec.assertEqWith s "Jaya's random number is read" (Foldable.length (randoms (S.combinedFace jaya))) 1
    let plant n = (S.combinedFace jaya) {Face.spell = Mint.oneModeTargeting Map.empty (Seq.singleton (Effect.ChooseNumber n))}
        number = SlotName.MkSlotName (Text.pack "number")
        unbounded = ChooseNumber.MkChooseNumber number 0 Nothing (PlayerRef.Relative PlayerRelation.You) CardSelection.AtRandom
        chosen = ChooseNumber.MkChooseNumber number 0 (Just (Quantity.Type.Literal 4)) (PlayerRef.InSlot number) CardSelection.AtRandom
    Spec.assertEqWith s "a planted unbounded random number is seen" (Foldable.length (found (plant unbounded))) 1
    Spec.assertEqWith s "a planted random number with a chooser is seen" (Foldable.length (found (plant chosen))) 1
  -- Parun.Types.ChooseGroup's selection at random reads piles and nothing
  -- else: every random group printed is a pile nobody chooses, about no object.
  Spec.it s "no card writes a random ChooseGroup over sectors, with a chooser or about an object" $ do
    whims <- S.printingOf s registry "Whims of the Fates"
    let randoms face = do
          Effect.ChooseGroup g <- CardSpec.cardAuthoredEffects face
          Monad.guard (ChooseGroup.selection g == CardSelection.AtRandom)
          pure g
        unprinted g = ChooseGroup.among g == Grouping.Sectors || ChooseGroup.chooser g /= PlayerRef.Relative PlayerRelation.You || Maybe.isJust (ChooseGroup.about g)
        found card = filter unprinted (randoms card)
        offenders = fmap fst (filter (Foldable.any (not . Foldable.null . found) . snd) pool)
    Spec.assertEqWith s "no card writes any" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: the Whims' random pile is read, and each shape planted is seen.
    Spec.assertEqWith s "the Whims' random pile is read" (Foldable.length (randoms (S.combinedFace whims))) 1
    let plant g = (S.combinedFace whims) {Face.spell = Mint.oneModeTargeting Map.empty (Seq.singleton (Effect.ChooseGroup g))}
        doomed = SlotName.MkSlotName (Text.pack "doomed")
        piles = Grouping.Piles (doomed :| [])
        you = PlayerRef.Relative PlayerRelation.You
        sector = ChooseGroup.MkChooseGroup Grouping.Sectors doomed Nothing you CardSelection.AtRandom
        chosen = ChooseGroup.MkChooseGroup piles doomed Nothing (PlayerRef.InSlot doomed) CardSelection.AtRandom
        about = ChooseGroup.MkChooseGroup piles doomed (Just (ObjectRef.InSlot doomed)) you CardSelection.AtRandom
    Spec.assertEqWith s "a planted random sector is seen" (Foldable.length (found (plant sector))) 1
    Spec.assertEqWith s "a planted random pile with a chooser is seen" (Foldable.length (found (plant chosen))) 1
    Spec.assertEqWith s "a planted random pile about an object is seen" (Foldable.length (found (plant about))) 1
  -- CR 601.2c's baked "that player's graveyard", for HeldByPlayer's reason:
  -- Parun.Engine.Target.bakePerPlayer writes it, and no card may name a seat.
  -- Unprinted: a target pool scoped to a controller as of a block, whose
  -- candidates would turn on a second slot where Target.scopeSlot names one.
  Spec.it s "CR 601.2c no card scopes a target pool to a controller as of a block" $ do
    let tag = Text.pack "ControllerWhenBlockedByBound"
        inPools = Foldable.sum . fmap (jsonAtoms tag) . valuesUnder (Text.pack "targetSlots") . CardSpec.surveyedEncoding
        offenders = fmap fst (filter (Foldable.any ((/= 0) . inPools) . snd) pool)
    Spec.assertEqWith s "no target pool reads a block's controller" (fmap (S.nameOf . Printing.card) offenders) []
    glyph <- S.printingOf s registry "Glyph of Reincarnation"
    let glyphFace = CardSpec.survey (S.combinedFace glyph)
    Spec.assertEqWith s "NOT vacuous: Glyph of Reincarnation's choice is accepted" (CardSpec.surveyedAtoms tag glyphFace, inPools glyphFace) (1, 0)
    let scope = ZoneScope.ControllerOfBound (SlotName.MkSlotName (Text.pack "victim")) (Just (SlotName.MkSlotName (Text.pack "wall")))
        targetSlot = TargetSlot.required (Pool.CardsInGraveyard scope) Nothing
        planted = (S.combinedFace glyph) {Face.spell = Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "card")) targetSlot) Seq.empty}
    Spec.assertEqWith s "a planted pool is seen" (inPools (CardSpec.survey planted)) 1
  Spec.it s "CR 601.2c no card writes ZoneScope.BoundPlayer" $ do
    let atomsIn = jsonAtoms (Text.pack "BoundPlayer")
        atoms = atomsIn . CardSpec.encodeFace
        offenders = fmap fst (filter (Foldable.any ((/= 0) . CardSpec.surveyedAtoms (Text.pack "BoundPlayer")) . snd) pool)
    Spec.assertEqWith s "the baked scope is the engine's alone" (fmap (S.nameOf . Printing.card) offenders) []
    piker <- S.printingOf s registry "Goblin Piker"
    let targetSlot = TargetSlot.required (Pool.CardsInGraveyard (ZoneScope.BoundPlayer (PlayerId.MkPlayerId 1))) Nothing
        planted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) targetSlot) Seq.empty
            }
    Spec.assertEqWith s "a planted scope is seen" (atoms planted) 1
  -- CR 702.119c's baked half, in the position the atom above holds: an ObjectId
  -- that only a cast can know, written by Parun.Engine.Cost.candidateCostsGiven
  -- into an emerge candidate's sacrifice criterion and round-tripped by a total
  -- codec, so nothing but this keeps card JSON from naming an object.
  Spec.it s "CR 702.119c no card writes IsObject" $ do
    let atomsIn = jsonAtoms (Text.pack "IsObject")
        atoms = atomsIn . CardSpec.encodeFace
        offenders = fmap fst (filter (Foldable.any ((/= 0) . CardSpec.surveyedAtoms (Text.pack "IsObject")) . snd) pool)
    Spec.assertEqWith s "the baked atom is the engine's alone" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous, for the sibling sweep's reason.
    piker <- S.printingOf s registry "Goblin Piker"
    let buried = Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not (Filter.Type.IsObject (ObjectId.MkObjectId 1))]]
        targetSlot = TargetSlot.required Pool.Creatures (Just buried)
        planted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) targetSlot) Seq.empty
            }
    Spec.assertEqWith s "a planted atom is seen" (atoms planted) 1
  -- CR 702.16i's baked half, HeldByPlayer's position: a PlayerId only a
  -- resolution can know, written by Parun.Engine.Keyword.withBoundQualities
  -- into a granted protection's quality. The UNBAKED OfRelatedPlayer and
  -- OfBoundPlayer beside it are card data -- Figure of Fable and Eon Frolicker
  -- write them -- and are not swept.
  Spec.it s "CR 702.16i no card writes OfSpecificPlayer" $ do
    let atomsIn = jsonAtoms (Text.pack "OfSpecificPlayer")
        atoms = atomsIn . CardSpec.encodeFace
        offenders = fmap fst (filter (Foldable.any ((/= 0) . CardSpec.surveyedAtoms (Text.pack "OfSpecificPlayer")) . snd) pool)
    Spec.assertEqWith s "the baked atom is the engine's alone" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous, for the sibling sweep's reason.
    piker <- S.printingOf s registry "Goblin Piker"
    let quality = Filter.Type.OfSpecificPlayer (PlayerId.MkPlayerId 1)
        planted = (S.combinedFace piker) {Face.keywords = Map.singleton (Keyword.Protection (Protection.MkProtection quality Nothing)) 1}
    Spec.assertEqWith s "a planted atom is seen" (atoms planted) 1
  -- CR 611.2b's baked half: a PlayerId only a resolution can know, written by
  -- Parun.Engine.Condition.bakeBound and round-tripped by a total codec, so
  -- nothing but this keeps card JSON from naming a seat. The UNBAKED
  -- PlayerRef.InSlot beside it is card data and is not swept. HolderOfObject is
  -- the same baked half for an object slot, and swept beside it, as is
  -- ObjectRef.Specific, which shares the tag.
  Spec.it s "CR 611.2b no card writes a Specific PlayerRef or ObjectRef" $ do
    let atoms c = Foldable.sum (fmap (\tag -> CardSpec.surveyedAtoms (Text.pack tag) c) ["Specific", "HolderOfObject"])
        offenders = fmap fst (filter (Foldable.any ((/= 0) . atoms) . snd) pool)
    Spec.assertEqWith s "the baked reference is the engine's alone" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous, for the sibling sweeps' reason: the same counter over a
    -- hand-built face carrying the reference inside a duration's condition finds
    -- it.
    piker <- S.printingOf s registry "Goblin Piker"
    let crowned =
          Condition.Type.Compares
            ( Compares.MkCompares
                (Quantity.Type.IsMonarch (CrownHeld.MkCrownHeld (SoleDesignation.Crown Crown.Monarch) (PlayerRef.Specific (PlayerId.MkPlayerId 1)) CrownMoment.Now))
                Comparison.AtLeast
                (Quantity.Type.Literal 1)
            )
        planted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures Nothing)) (Seq.singleton (Effect.GainControl (GainControl.MkGainControl (Duration.ForAsLongAs crowned WhileLimit.Unlimited) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Nothing (PlayerRef.Relative PlayerRelation.You))))
            }
    Spec.assertEqWith s "a planted reference is seen" (atoms (CardSpec.survey planted)) 1
  -- Unprinted: a PlayerRef.Together anywhere but where its reader handles a
  -- player named twice: an Effect.GainLife's player, summed into one event (CR
  -- 119.3, Angel of Destiny's ruling); an Effect.LoseLife's, every loss of which
  -- is one event; a draw's, a counted or random discard's,
  -- a coin flip's, a token creation's or a search's, whose arms take the named
  -- players as a set (CR 101.4, 608.2f); or a pay gate's payer, a quality's or an
  -- either-or's choosers or a "may"'s deciders, asked once per seat
  -- (Resolve.Common.apnapDecidersOf). Another reader may act once per naming,
  -- as a mill's does.
  Spec.it s "CR 119.3 no card writes a PlayerRef.Together outside a life gain or loss, a draw, a counted or random discard, a coin flip, a creator, a search's searchers, a payer, a quality's choosers, players bound for a later instruction, a may's deciders or an either-or's choosers" $ do
    let offenders = fmap fst (filter (Foldable.any ((/= 0) . strayTogethers) . snd) pool)
    Spec.assertEqWith s "every Together is a life gain's or loss's, a draw's, a counted or random discard's, a coin flip's, a creator, a search's searchers, a payer, a quality's choosers, players bound for a later instruction, a may's deciders or an either-or's choosers" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: the same counter over a hand-built face finds one under a
    -- mill and passes one under a gain.
    piker <- S.printingOf s registry "Goblin Piker"
    let together = PlayerRef.Together (PlayerRef.Relative PlayerRelation.You :| [PlayerRef.Relative PlayerRelation.Opponent])
        planted effect = (S.combinedFace piker) {Face.triggeredAbilities = [CardSpec.oneEffectTrigger (TriggerCondition.Enters (EntersTrigger.matching (Filter.Type.HasCardType CardType.Creature))) effect]}
    Spec.assertEqWith s "a planted mill is seen" (strayTogethers (CardSpec.survey (planted (Effect.Mill (Mill.MkMill together (Quantity.Type.Literal 1) Nothing Nothing))))) 1
    Spec.assertEqWith s "a planted gain is not" (strayTogethers (CardSpec.survey (planted (Effect.GainLife (PlayerQuantity.MkPlayerQuantity together (Quantity.Type.Literal 1)))))) 0
    lightning <- S.printingOf s registry "Rhystic Lightning"
    let struck = CardSpec.survey (S.combinedFace lightning)
    Spec.assertEqWith s "Rhystic Lightning's two payers are passed" (CardSpec.surveyedAtoms (Text.pack "Together") struck, strayTogethers struck) (2, 0)
    safe <- S.printingOf s registry "Expert-Level Safe"
    let cracked = CardSpec.survey (S.combinedFace safe)
    Spec.assertEqWith s "Expert-Level Safe's two choosers are passed" (CardSpec.surveyedAtoms (Text.pack "Together") cracked, strayTogethers cracked) (1, 0)
    spider <- S.printingOf s registry "Thran Spider"
    let spinning = CardSpec.survey (S.combinedFace spider)
    Spec.assertEqWith s "Thran Spider's two creators are passed" (CardSpec.surveyedAtoms (Text.pack "Together") spinning, strayTogethers spinning) (1, 0)
    tiro <- S.printingOf s registry "King Tiro of Meletis"
    let reigning = CardSpec.survey (S.combinedFace tiro)
    Spec.assertEqWith s "King Tiro of Meletis's two searchers are passed" (CardSpec.surveyedAtoms (Text.pack "Together") reigning, strayTogethers reigning) (1, 0)
    cait <- S.printingOf s registry "Cait, Cage Brawler"
    let brawling = CardSpec.survey (S.combinedFace cait)
    Spec.assertEqWith s "Cait, Cage Brawler's drawers and discarders are passed" (CardSpec.surveyedAtoms (Text.pack "Together") brawling, strayTogethers brawling) (2, 0)
    zurzoth <- S.printingOf s registry "Zurzoth, Chaos Rider"
    let rioting = CardSpec.survey (S.combinedFace zurzoth)
    Spec.assertEqWith s "Zurzoth, Chaos Rider's drawers and random discarders are passed" (CardSpec.surveyedAtoms (Text.pack "Together") rioting, strayTogethers rioting) (2, 0)
    sokrates <- S.printingOf s registry "Sokrates, Athenian Teacher"
    let teaching = CardSpec.survey (S.combinedFace sokrates)
    Spec.assertEqWith s "Sokrates's drawers, in a rider it grants, are passed" (CardSpec.surveyedAtoms (Text.pack "Together") teaching, strayTogethers teaching) (1, 0)
    tyrant <- S.printingOf s registry "Karazikar, the Eye Tyrant"
    let tempting = CardSpec.survey (S.combinedFace tyrant)
    Spec.assertEqWith s "Karazikar's drawers and losers are passed" (CardSpec.surveyedAtoms (Text.pack "Together") tempting, strayTogethers tempting) (2, 0)
    model <- S.printingOf s registry "Model of Unity"
    let uniting = CardSpec.survey (S.combinedFace model)
    Spec.assertEqWith s "Model of Unity's scryers are passed" (CardSpec.surveyedAtoms (Text.pack "Together") uniting, strayTogethers uniting) (1, 0)
    waker <- S.printingOf s registry "Eumidian Wastewaker"
    let waking = CardSpec.survey (S.combinedFace waker)
    Spec.assertEqWith s "Eumidian Wastewaker's choosers are passed" (CardSpec.surveyedAtoms (Text.pack "Together") waking, strayTogethers waking) (2, 0)
    life <- S.printingOf s registry "Get a Life"
    let trading = CardSpec.survey (S.combinedFace life)
    Spec.assertEqWith s "Get a Life's pairs are passed" (CardSpec.surveyedAtoms (Text.pack "Together") trading, strayTogethers trading) (1, 0)
  -- Unprinted: a "loses all abilities" that takes only the mana abilities
  -- (Modification.LoseAllAbilities).
  Spec.it s "CR 613.1f no card loses only its mana abilities" $ do
    let offenders = fmap fst (filter (Foldable.any ((/= 0) . manaOnlyLosses) . snd) pool)
    Spec.assertEqWith s "no removal takes only the mana abilities" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: Blood Sun's removal, restated to take the mana abilities, is seen.
    sun <- S.printingOf s registry "Blood Sun"
    let restate m = case m of
          Modification.LoseAllAbilities _ -> Modification.LoseAllAbilities (Just AbilityKind.ManaAbility)
          _ -> m
        planted face = face {Face.staticAbilities = fmap (\a -> a {StaticAbility.modifications = fmap restate (StaticAbility.modifications a)}) (Face.staticAbilities face)}
    Spec.assertEqWith s "the real Blood Sun is accepted" (manaOnlyLosses (CardSpec.survey (S.combinedFace sun))) 0
    Spec.assertEqWith s "the restated Blood Sun is seen" (manaOnlyLosses (CardSpec.survey (planted (S.combinedFace sun)))) 1
  -- Unprinted: a "can't have abilities" that names one kind of ability
  -- (Modification.CantHaveAbilities).
  Spec.it s "CR 113.11 no card bars only one kind of ability" $ do
    let offenders = fmap fst (filter (Foldable.any ((/= 0) . oneKindBars) . snd) pool)
    Spec.assertEqWith s "no bar names a kind" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: Margle's bar, restated to name a kind, is seen.
    margle <- S.printingOf s registry "Margle, Cousin of Yargle"
    let restate m = case m of
          Modification.CantHaveAbilities _ -> Modification.CantHaveAbilities (Just AbilityKind.NonManaAbility)
          _ -> m
        planted face = face {Face.staticAbilities = fmap (\a -> a {StaticAbility.modifications = fmap restate (StaticAbility.modifications a)}) (Face.staticAbilities face)}
    Spec.assertEqWith s "the real Margle is accepted" (oneKindBars (CardSpec.survey (S.combinedFace margle))) 0
    Spec.assertEqWith s "the restated Margle is seen" (oneKindBars (CardSpec.survey (planted (S.combinedFace margle)))) 1
  -- Unprinted: a mana cost set to one with an {X} (Modification.SetManaCost).
  Spec.it s "CR 107.3 no card sets a mana cost with an X" $ do
    let offenders = fmap fst (filter (Foldable.any ((/= 0) . variableCostsSet) . snd) pool)
    Spec.assertEqWith s "no cost set has an {X}" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: Thought Partition's cost, restated as {X}, is seen.
    partition <- S.printingOf s registry "Thought Partition"
    let restate clause = clause {Clause.effects = fmap restated (Clause.effects clause)}
        restated effect = case effect of
          Effect.ModifyTarget m | Modification.SetManaCost _ <- ModifyTarget.modification m -> Effect.ModifyTarget m {ModifyTarget.modification = Modification.SetManaCost (ManaCost.MkManaCost [ManaSymbol.Variable])}
          _ -> effect
        planted face = face {Face.spell = (Face.spell face) {Modal.modes = fmap (\mode -> mode {Mode.clauses = fmap restate (Mode.clauses mode)}) (Modal.modes (Face.spell face))}}
    Spec.assertEqWith s "the real Thought Partition is accepted" (variableCostsSet (CardSpec.survey (S.combinedFace partition))) 0
    Spec.assertEqWith s "the restated Thought Partition is seen" (variableCostsSet (CardSpec.survey (planted (S.combinedFace partition)))) 1
  -- Unprinted: a card watching for itself in an act other than collecting
  -- evidence (ActedCards.Itself).
  Spec.it s "CR 701.59a no card watches for itself in another act" $ do
    let offenders = fmap fst (filter (Foldable.any ((/= 0) . selfInOtherActs) . snd) pool)
    Spec.assertEqWith s "only evidence is watched for so" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: Irrefutable Evidence's trigger, restated to watch a conjure, is seen.
    evidence <- S.printingOf s registry "Irrefutable Evidence"
    let conjures = TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed PlayerAction.Conjure PlayerRelation.You ()) TriggerFrequency.EveryTime ActedCards.Itself)
        planted face = face {Face.triggeredAbilities = fmap (\a -> a {TriggeredAbility.condition = conjures}) (Face.triggeredAbilities face)}
    Spec.assertEqWith s "the real Irrefutable Evidence is accepted" (selfInOtherActs (CardSpec.survey (S.combinedFace evidence))) 0
    Spec.assertEqWith s "the restated Irrefutable Evidence is seen" (selfInOtherActs (CardSpec.survey (planted (S.combinedFace evidence)))) 1
  -- Unprinted: a PlayerRef.AtGrant or ObjectRef.AtGrant anywhere Resolve.Common.bakeAtGrant does
  -- not reach -- outside a granted triggered ability's trigger, askers and
  -- effects, outside a ModifyTarget's or an entry rider's grant, in a
  -- token's printed text, or around a choice (CR 608.2d) -- stays unbaked and
  -- names nothing.
  Spec.it s "CR 608.2h no card writes an AtGrant its grant does not bake" $ do
    let offenders = fmap fst (filter (Foldable.any ((/= 0) . unbakedAtGrants) . snd) pool)
    Spec.assertEqWith s "every AtGrant is baked as its grant applies" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: the producers' AtGrants are seen and baked.
    rebuke <- S.printingOf s registry "Hellish Rebuke"
    takklemaggot <- S.printingOf s registry "Takklemaggot"
    Spec.assertEqWith s "Hellish Rebuke's AtGrant is seen" (atGrants (CardSpec.survey (S.combinedFace rebuke))) 1
    Spec.assertEqWith s "Takklemaggot's AtGrant is seen" (atGrants (CardSpec.survey (S.combinedFace takklemaggot)) /= 0) True
    piker <- S.printingOf s registry "Goblin Piker"
    let draw = Effect.Draw (Draw.MkDraw (PlayerRef.AtGrant (PlayerRef.Relative PlayerRelation.You)) (Quantity.Type.Literal 1) Nothing Nothing Nothing Nothing False)
        planted = (S.combinedFace piker) {Face.spell = Mint.oneModeTargeting Map.empty (Seq.singleton draw)}
    Spec.assertEqWith s "an AtGrant outside a grant is seen" (unbakedAtGrants (CardSpec.survey planted)) 1
    massimo <- S.printingOf s registry "Massimo, the Magician"
    Spec.assertEqWith s "Massimo's AtGrant is seen" (atGrants (CardSpec.survey (S.combinedFace massimo))) 1
    let named = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled"))
        untapping ref = Modification.GainAbility (GrantedAbility.Triggered (Mint.trigger Mint.dealsCombatDamageToAPlayer (Seq.singleton (Effect.Untap (Untap.plain (ObjectRef.AtGrant ref))))))
        bakedIn = unbakedAtGrants . CardSpec.survey . granting
        granting ref = (S.combinedFace piker) {Face.spell = Mint.oneModeTargeting Map.empty (Seq.singleton (Effect.ModifyTarget (ModifyTarget.MkModifyTarget Duration.Indefinite (untapping ref) named Nothing)))}
    Spec.assertEqWith s "one around a read is baked" (bakedIn named) 0
    Spec.assertEqWith s "one around a choice is seen" (bakedIn (ObjectRef.OneAmong CardSelection.ByChoice named)) 1
  -- CR 400.7's baked half of DurationEvent.BoundCardCast: the object a cost
  -- exiled, written by Parun.Engine.Expiry.arm and round-tripped by a total
  -- codec, so nothing but this keeps card JSON from naming it. The unbaked slot
  -- is card data (Emrakul, the Exigent Doom) and is not swept.
  Spec.it s "CR 611.2a no card writes a CardCast duration" $ do
    let atomsIn = jsonAtoms (Text.pack "CardCast")
        atoms = atomsIn . CardSpec.encodeFace
        offenders = fmap fst (filter (Foldable.any ((/= 0) . CardSpec.surveyedAtoms (Text.pack "CardCast")) . snd) pool)
    Spec.assertEqWith s "the baked event is the engine's alone" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous, for the sibling sweeps' reason.
    piker <- S.printingOf s registry "Goblin Piker"
    let planted =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures Nothing)) (Seq.singleton (Effect.GainControl (GainControl.MkGainControl (Duration.UntilEvent (DurationEvent.CardCast (ObjectId.MkObjectId 1)) WhileLimit.Unlimited) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Nothing (PlayerRef.Relative PlayerRelation.You))))
            }
    Spec.assertEqWith s "a planted event is seen" (atoms planted) 1
  -- Parun.Types.AimedAt's permanents filter is read only on a stored
  -- ForbidAttack row (Parun.Engine.CombatRestriction.cantAttackPermanent);
  -- Parun.Engine.RulePermission's waiver reach is keyed by seat and kind and
  -- ignores it, so a card writing it there would be silently wider.
  Spec.it s "CR 508.1c no card writes a permanents filter on a rule permission" $ do
    saddlebrute <- S.printingOf s registry "Frenzied Saddlebrute"
    let found = filteredWaivers . CardSpec.encodeFace
        offenders = fmap fst (filter (not . Foldable.all (Foldable.null . filteredWaivers . CardSpec.surveyedEncoding) . snd) pool)
    Spec.assertEqWith s "no rule permission carries one" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: the Saddlebrute's waiver narrowed to Jaces is seen.
    let narrow permission = permission {RulePermission.against = fmap (\aimed -> aimed {AimedAt.permanents = Just (Filter.Type.HasSubtype (Subtype.Listed ListedSubtype.Jace))}) (RulePermission.against permission)}
        base = S.combinedFace saddlebrute
        planted = base {Face.rulePermissions = fmap narrow (Face.rulePermissions base)}
    Spec.assertEqWith s "a planted filter is seen" (Foldable.length (found planted)) 1
  -- Parun.Engine.RulePermission.blockWaived reads the attackers filter of a
  -- RuleWaiver.FlyingEvasion, RuleWaiver.ShadowEvasion or RuleWaiver.LandwalkEvasion waiver alone, so a card writing it on another
  -- waiver would be silently wider.
  Spec.it s "CR 509.1a no card writes an attackers filter on a waiver blocking does not ask" $ do
    hunter <- S.printingOf s registry "Dragon Hunter"
    let misfiledAttackers = misfiledWaiverField "attackers" ["FlyingEvasion", "ShadowEvasion", "LandwalkEvasion"]
        found = misfiledAttackers . CardSpec.encodeFace
        offenders = fmap fst (filter (not . Foldable.all (Foldable.null . misfiledAttackers . CardSpec.surveyedEncoding) . snd) pool)
    Spec.assertEqWith s "no rule permission carries one" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: the Hunter's filter moved onto a defender waiver is seen.
    let misfile permission = permission {RulePermission.waives = RuleWaiver.Defender}
        base = S.combinedFace hunter
        planted = base {Face.rulePermissions = fmap misfile (Face.rulePermissions base)}
    Spec.assertEqWith s "the Hunter's own filter is accepted" (Foldable.length (found base)) 0
    Spec.assertEqWith s "a misfiled filter is seen" (Foldable.length (found planted)) 1
  -- Parun.Engine.Combat reads the against of a waiver an attack asks alone;
  -- Parun.Engine.RulePermission.blockWaived, Parun.Engine.Cost and
  -- Parun.Engine.Damage ignore it, so a card writing it on another waiver would
  -- be silently wider.
  Spec.it s "CR 508.1b no card writes an against on a waiver attacking does not ask" $ do
    saddlebrute <- S.printingOf s registry "Frenzied Saddlebrute"
    let misfiledAgainst = misfiledWaiverField "against" ["Defender", "AttackSickness"]
        found = misfiledAgainst . CardSpec.encodeFace
        offenders = fmap fst (filter (not . Foldable.all (Foldable.null . misfiledAgainst . CardSpec.surveyedEncoding) . snd) pool)
    Spec.assertEqWith s "no rule permission carries one" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: the Saddlebrute's reach moved onto a flying waiver is seen.
    let misfile permission = permission {RulePermission.waives = RuleWaiver.FlyingEvasion}
        base = S.combinedFace saddlebrute
        planted = base {Face.rulePermissions = fmap misfile (Face.rulePermissions base)}
    Spec.assertEqWith s "the Saddlebrute's own reach is accepted" (Foldable.length (found base)) 0
    Spec.assertEqWith s "a misfiled reach is seen" (Foldable.length (found planted)) 1
  -- Parun.Engine.RulePermission.keepsCounters and foundInAnySearch each ask one
  -- object's own rows alone, in every zone, so a card writing either waiver
  -- over anything but itself everywhere would do less than it says.
  Foldable.for_ [("CR 122.2 no card keeps the counters on another object", "Skullbriar, the Walking Grave", RuleWaiver.CounterLoss), ("CR 701.23a no card lets a search find another card", "Omnipresent Impostor", RuleWaiver.SearchedQuality)] $ \(title, name, waiver) -> Spec.it s title $ do
    bearer <- S.printingOf s registry name
    let found = foreignWaiver waiver . CardSpec.encodeFace
        offenders = fmap fst (filter (not . Foldable.all (Foldable.null . foreignWaiver waiver . CardSpec.surveyedEncoding) . snd) pool)
    Spec.assertEqWith s "no rule permission does" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: the bearer's waiver widened, or confined to the battlefield, is seen.
    let over affected permission = permission {RulePermission.affected = affected}
        base = S.combinedFace bearer
        planted affected = base {Face.rulePermissions = fmap (over affected) (Face.rulePermissions base)}
    Spec.assertEqWith s "the bearer's own is accepted" (Foldable.length (found base)) 0
    Spec.assertEqWith s "one over creatures is seen" (Foldable.length (found (planted (Affected.MatchingAnywhere (Filter.Type.HasCardType CardType.Creature))))) 1
    Spec.assertEqWith s "one of the battlefield alone is seen" (Foldable.length (found (planted (Affected.Matching Filter.Type.IsSource)))) 1
  -- The rejecting direction, which no pool card exercises -- hand-built,
  -- because a card that offends a lint must not be loadable.
  --
  -- Every fixture plants the atom BURIED under all three combinators, so an
  -- implementation that looked only at the top of a Filter would accept it.
  -- Each is asserted through canHostSubjectCounts as well as the predicate: the
  -- counts say the TRAVERSAL found it, where the predicate alone is also
  -- satisfied by the codec half noticing an atom the traversal missed.
  Spec.it s "the lint itself catches CanHostSubject outside an attach's destination" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    graft <- S.printingOf s registry "Aura Graft"
    let base = S.combinedFace piker
        slot = SlotName.MkSlotName (Text.pack "target")
        atom = Filter.Type.CanHostSubject
        buried = Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not atom]]
        counted = Quantity.Type.Count (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) buried Aggregation.Members)
        -- A one-mode, one-clause, mandatory spell running these effects and
        -- declaring these slots -- the smallest carrier that reaches a mode's
        -- clauses and its targetSlots at once.
        spellOf effects slots =
          Mint.oneModeTargeting slots (Seq.fromList effects)
        boostedBy quantity =
          StaticAbility.MkStaticAbility
            (Affected.Matching Filter.Type.IsSource)
            Nothing
            Set.empty
            Nothing
            Nothing
            False
            (NonEmpty.singleton (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness quantity (Quantity.Type.Literal 0))))
        planted =
          [ ( "a target slot",
              base {Face.spell = spellOf [] (Map.singleton slot (TargetSlot.required Pool.Permanents (Just buried)))}
            ),
            ( "CR 303.4a's enchant ability",
              base {Face.enchant = [TargetSlot.required Pool.Permanents (Just buried)]}
            ),
            ( "a static ability's affected set",
              base
                { Face.staticAbilities =
                    [ StaticAbility.MkStaticAbility
                        (Affected.Matching buried)
                        Nothing
                        Set.empty
                        Nothing
                        Nothing
                        False
                        (NonEmpty.singleton (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Type.Literal 1) (Quantity.Type.Literal 1))))
                    ]
                }
            ),
            ( "a Count's filter",
              base
                { Face.staticAbilities =
                    [ boostedBy
                        ( Quantity.Type.Count
                            (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) buried Aggregation.Members)
                        )
                    ]
                }
            ),
            ( "a Search filter",
              base {Face.spell = spellOf [Effect.Search Search.MkSearch {Search.searcher = PlayerRef.Relative PlayerRelation.You, Search.owner = PlayerRef.Relative PlayerRelation.You, Search.zones = Set.singleton Zone.Library, Search.outsideTheGame = False, Search.quantity = Just (Quantity.Type.Literal 1), Search.filter = buried, Search.descriptions = Seq.empty, Search.upTo = False, Search.destination = SearchDestination.RevealThenHand, Search.counters = Map.empty, Search.under = Nothing, Search.subject = Nothing, Search.slot = Nothing, Search.handSlot = Nothing, Search.librarySlot = Nothing, Search.differentIn = Set.empty, Search.exactly = False, Search.andOr = False, Search.portion = Nothing, Search.selection = CardSelection.ByChoice, Search.total = Nothing, Search.sharing = Nothing}] Map.empty}
            ),
            ( "an ObjectRef.EachMatching set",
              base {Face.spell = spellOf [Effect.Destroy (Destroy.MkDestroy (ObjectRef.EachMatching buried) Regenerability.Regenerable Nothing Nothing Nothing)] Map.empty}
            ),
            ( "CR 603.6a's trigger condition",
              base
                { Face.triggeredAbilities =
                    [ CardSpec.oneEffectTrigger
                        (TriggerCondition.Enters (EntersTrigger.matching buried))
                        (Effect.Draw (Draw.MkDraw (PlayerRef.InSlot Binding.you) (Quantity.Type.Literal 1) Nothing Nothing Nothing Nothing False))
                    ]
                }
            ),
            ( "CR 601.2f's sacrifice cost component",
              (S.combinedFace sorcerer)
                { Face.activatedAbilities =
                    fmap
                      (\a -> a {ActivatedAbility.cost = (ActivatedAbility.cost a) {Cost.Type.components = [CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 1)) buried Set.empty)]}})
                      (Face.activatedAbilities (S.combinedFace sorcerer))
                }
            ),
            ( "CR 702.29e's typecycling predicate",
              base {Face.keywords = Map.singleton (Keyword.Cycling (Cycling.MkCycling (Cost.Type.MkCost (Just (ManaCost.MkManaCost [])) []) (Just buried))) 1}
            ),
            ( "CR 613.11's spell-cost modifier",
              base
                { Face.playerAbilities =
                    [PlayerStaticAbility.MkPlayerStaticAbility {PlayerStaticAbility.scope = PlayerScope.Related PlayerRelation.You, PlayerStaticAbility.condition = Nothing, PlayerStaticAbility.functionsFrom = Set.empty, PlayerStaticAbility.name = Nothing, PlayerStaticAbility.effect = PlayerEffect.ModifyCost (CostModifier.MkCostModifier CostSubject.Spells buried Nothing 1 Nothing Nothing CountedAgainst.ChangeSource Nothing (CostChange.Increase (ManaCost.MkManaCost [ManaSymbol.Generic 1])))}]
                }
            ),
            ( "CR 508.1c's combat restriction",
              base {Face.combatRestrictions = [CombatRestriction.CantAttack (AffectedUnless.MkAffectedUnless (Affected.Matching buried) Nothing Nothing Nothing)]}
            ),
            -- The number each combat restriction shape compares against, written
            -- as a Count: Tromokratis' and Kraken of the Straits' are.
            ( "CR 508.1c's restriction amount",
              base {Face.combatRestrictions = [CombatRestriction.CantAttack (AffectedUnless.MkAffectedUnless (Affected.Matching (Filter.Type.HasCardType CardType.Creature)) Nothing Nothing (Just counted))]}
            ),
            ( "CR 509.1b's counted bound on blockers",
              base {Face.combatRestrictions = [CombatRestriction.CantBlockMoreThan (LimitUnless.MkLimitUnless counted Comparison.AtLeast Nothing Nothing Nothing)]}
            ),
            ( "CR 509.1b's blockers a bound counts",
              base {Face.combatRestrictions = [CombatRestriction.CantBlockMoreThan (LimitUnless.MkLimitUnless (Quantity.Type.Literal 1) Comparison.AtLeast Nothing (Just (Affected.Matching buried)) Nothing)]}
            ),
            ( "CR 509.1b's pairwise restriction amount",
              base {Face.combatRestrictions = [CombatRestriction.CantBeBlockedBy (CantBeBlockedBy.MkCantBeBlockedBy (Affected.Matching Filter.Type.IsSource) (Filter.Type.HasCardType CardType.Creature) PairwiseFrame.Counterpart Nothing Nothing (Just counted))]}
            ),
            ( "CR 508.1h's cost to attack",
              base {Face.attackCosts = [AttackCost.MkAttackCost (Affected.Matching buried) (PerCreature.Fixed (Cost.Type.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) [])) (AttackCostScope.Protecting (Set.singleton AttackTargetKind.OfPlayer)) Nothing]}
            ),
            ( "CR 508.1h's counted share",
              base
                { Face.attackCosts =
                    [ AttackCost.MkAttackCost
                        (Affected.Matching (Filter.Type.HasCardType CardType.Creature))
                        ( PerCreature.Counted
                            ( Quantity.Type.Count
                                (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) buried Aggregation.Members)
                            )
                        )
                        (AttackCostScope.Protecting (Set.singleton AttackTargetKind.OfPlayer))
                        Nothing
                    ]
                }
            ),
            ( "CR 509.1d's cost to block",
              base {Face.blockCosts = [BlockCost.MkBlockCost (Affected.Matching buried) (PerCreature.Fixed (Cost.Type.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 3])) [])) Nothing PairwiseFrame.Counterpart Nothing]}
            ),
            ( "CR 509.1b's block-cost attacker filter",
              base {Face.blockCosts = [BlockCost.MkBlockCost (Affected.Matching Filter.Type.IsSource) (PerCreature.Fixed (Cost.Type.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])) [])) (Just buried) PairwiseFrame.Counterpart Nothing]}
            ),
            ( "CR 509.1d's counted share",
              base
                { Face.blockCosts =
                    [ BlockCost.MkBlockCost
                        (Affected.Matching (Filter.Type.HasCardType CardType.Creature))
                        ( PerCreature.Counted
                            ( Quantity.Type.Count
                                (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) buried Aggregation.Members)
                            )
                        )
                        Nothing
                        PairwiseFrame.Counterpart
                        Nothing
                    ]
                }
            ),
            ( "CR 614.1's counter-placement pattern",
              base
                { Face.replacementEffects =
                    [ PrintedReplacement.MkPrintedReplacement
                        Nothing
                        (ReplacementEffect.CounterR (CounterR.MkCounterR (CounterPattern.MkCounterPattern Nothing CounterSubject.ByAnything (ControllerRelation.Related PlayerRelation.You) buried Nothing Nothing) (Scaling.AddMore (Quantity.Type.Literal 1)) False False))
                        Set.empty
                        Nothing
                    ]
                }
            ),
            ( "CR 604.2's clause gating a printed replacement ability",
              base
                { Face.replacementEffects =
                    [ PrintedReplacement.MkPrintedReplacement
                        ( Just
                            ( Condition.Type.Compares
                                ( Compares.MkCompares
                                    ( Quantity.Type.Count
                                        (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) buried Aggregation.Members)
                                    )
                                    Comparison.AtLeast
                                    (Quantity.Type.Literal 1)
                                )
                            )
                        )
                        (ReplacementEffect.DestructionR (DestructionR.MkDestructionR Nothing (DestructionRewrite.Regenerate Seq.Empty)))
                        Set.empty
                        Nothing
                    ]
                }
            ),
            ( "a created token's own static ability",
              base
                { Face.spell =
                    spellOf
                      [ Effect.Create
                          Create.MkCreate
                            { Create.quantity = Quantity.Type.Literal 1,
                              Create.card = CardSpec.oneFaced (base {Face.staticAbilities = [StaticAbility.MkStaticAbility (Affected.Matching buried) Nothing Set.empty Nothing Nothing False (NonEmpty.singleton (Modification.LoseAllAbilities Nothing))]}),
                              Create.riders = EntryRiders.defaultValue,
                              Create.slot = Nothing,
                              Create.creator = PlayerRef.Relative PlayerRelation.You,
                              Create.linked = False,
                              Create.investigate = False,
                              Create.die = Nothing,
                              Create.triggeredAbilitiesOf = Nothing,
                              Create.individually = False,
                              Create.also = [],
                              Create.named = False,
                              Create.alsoCommander = False
                            }
                      ]
                      Map.empty
                }
            ),
            ( "CR 103.5b's pregame action",
              base {Face.mulliganActions = [HandAction.MkHandAction Nothing [Effect.Search Search.MkSearch {Search.searcher = PlayerRef.Relative PlayerRelation.You, Search.owner = PlayerRef.Relative PlayerRelation.You, Search.zones = Set.singleton Zone.Library, Search.outsideTheGame = False, Search.quantity = Just (Quantity.Type.Literal 1), Search.filter = buried, Search.descriptions = Seq.empty, Search.upTo = False, Search.destination = SearchDestination.RevealThenHand, Search.counters = Map.empty, Search.under = Nothing, Search.subject = Nothing, Search.slot = Nothing, Search.handSlot = Nothing, Search.librarySlot = Nothing, Search.differentIn = Set.empty, Search.exactly = False, Search.andOr = False, Search.portion = Nothing, Search.selection = CardSelection.ByChoice, Search.total = Nothing, Search.sharing = Nothing}]]}
            )
          ]
        report (label, card) = (label, canHostSubjectOffends (CardSpec.survey card), canHostSubjectCounts (CardSpec.survey card))
    Spec.assertEqWith
      s
      "every unframed position is rejected, and the traversal is what finds it"
      (fmap report planted)
      (fmap (\(label, _) -> (label, True, (0, 1))) planted)
    -- The cross-check agrees on every fixture, which is what says it reports a
    -- blind spot rather than firing on cards that have none.
    Spec.assertEqWith
      s
      "and the codec counts exactly the atoms the traversal does"
      (fmap (\(_, card) -> jsonAtoms (Text.pack "CanHostSubject") (CardSpec.encodeFace card)) planted)
      (fmap (const 1) planted)
    -- The nesting, stated on its own: a top-level-only check would score every
    -- one of these zero but the first.
    Spec.assertEqWith
      s
      "the atom is found at every nesting depth"
      ( fmap
          canHostSubjects
          [ atom,
            Filter.Type.And [atom],
            Filter.Type.Or [atom],
            Filter.Type.Not atom,
            buried,
            Filter.Type.HasKeyword (Keyword.Cycling (Cycling.MkCycling (Cost.Type.MkCost Nothing []) (Just atom))),
            -- CR 303.4's attachment atom, which carries the HOST's description and
            -- is therefore a Filter position like the combinators above. No card
            -- nests this atom there -- it would be nonsense text -- so this is the
            -- only observer that descent has.
            Filter.Type.AttachedTo atom
          ]
      )
      [1, 1, 1, 1, 1, 1, 1]
    -- The ACCEPTING direction, twice: the real card, and the buried atom in an
    -- AttachTarget destination grafted onto a card with no attach of its own --
    -- so the acceptance is about the POSITION and not about Aura Graft.
    Spec.assertEqWith
      s
      "Aura Graft is accepted"
      (canHostSubjectOffends (CardSpec.survey (S.combinedFace graft)), canHostSubjectCounts (CardSpec.survey (S.combinedFace graft)))
      (False, (1, 0))
    let grafted = base {Face.spell = spellOf [Effect.AttachTarget (AttachTarget.MkAttachTarget slot buried)] (Map.singleton slot (TargetSlot.required Pool.Permanents Nothing))}
    Spec.assertEqWith
      s
      "a buried atom in an AttachTarget destination is accepted"
      (canHostSubjectOffends (CardSpec.survey grafted), canHostSubjectCounts (CardSpec.survey grafted))
      (False, (1, 0))
    Spec.assertEqWith
      s
      "and the ungrafted base card carries no atom at all"
      (canHostSubjectOffends (CardSpec.survey base), canHostSubjectCounts (CardSpec.survey base))
      (False, (0, 0))
  -- The rejecting direction for CR 709.4a, hand-built, buried under all three
  -- combinators and asserted through framedNameCounts as well as the predicate,
  -- for the reasons the test above gives.
  Spec.it s "the lint itself catches a framed Shares Name outside a mode's target slot, a search filter, a hand sweep, a resolution's amount, an effect's object, a clause's if or a discard cost" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    harness <- S.printingOf s registry "Harness the Storm"
    let base = S.combinedFace piker
        slot = SlotName.MkSlotName (Text.pack "target")
        atom = Filter.Type.Shares Trait.Name (Anchor.Bound Nothing (SlotName.MkSlotName (Text.pack "thatSpell")))
        buried = Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not atom]]
        spellOf effects slots =
          Mint.oneModeTargeting slots (Seq.fromList effects)
        boostedBy quantity =
          StaticAbility.MkStaticAbility
            (Affected.Matching Filter.Type.IsSource)
            Nothing
            Set.empty
            Nothing
            Nothing
            False
            (NonEmpty.singleton (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness quantity (Quantity.Type.Literal 0))))
        planted =
          [ -- THE one that separates this lint from a copy of the sibling: an
            -- enchant slot is a TargetSlot, and is still not a position that can
            -- answer -- Attach.attachmentFor (CR 303.4j) and
            -- Sba.stillLegalEnchant (CR 303.4c) both re-ask it through
            -- Target.admittedRecipients, which binds nothing.
            ( "CR 303.4a's enchant ability",
              base {Face.enchant = [TargetSlot.required Pool.Permanents (Just buried)]}
            ),
            ( "a static ability's affected set",
              base
                { Face.staticAbilities =
                    [ StaticAbility.MkStaticAbility
                        (Affected.Matching buried)
                        Nothing
                        Set.empty
                        Nothing
                        Nothing
                        False
                        (NonEmpty.singleton (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Type.Literal 1) (Quantity.Type.Literal 1))))
                    ]
                }
            ),
            ( "a Count's filter",
              base
                { Face.staticAbilities =
                    [ boostedBy
                        ( Quantity.Type.Count
                            (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) buried Aggregation.Members)
                        )
                    ]
                }
            ),
            ( "CR 603.6a's trigger condition",
              base
                { Face.triggeredAbilities =
                    [ CardSpec.oneEffectTrigger
                        (TriggerCondition.Enters (EntersTrigger.matching buried))
                        (Effect.Draw (Draw.MkDraw (PlayerRef.InSlot Binding.you) (Quantity.Type.Literal 1) Nothing Nothing Nothing Nothing False))
                    ]
                }
            ),
            ( "CR 601.2f's sacrifice cost component",
              (S.combinedFace sorcerer)
                { Face.activatedAbilities =
                    fmap
                      (\a -> a {ActivatedAbility.cost = (ActivatedAbility.cost a) {Cost.Type.components = [CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 1)) buried Set.empty)]}})
                      (Face.activatedAbilities (S.combinedFace sorcerer))
                }
            ),
            ( "CR 702.29e's typecycling predicate",
              base {Face.keywords = Map.singleton (Keyword.Cycling (Cycling.MkCycling (Cost.Type.MkCost (Just (ManaCost.MkManaCost [])) []) (Just buried))) 1}
            ),
            ( "a created token's own static ability",
              base
                { Face.spell =
                    spellOf
                      [ Effect.Create
                          Create.MkCreate
                            { Create.quantity = Quantity.Type.Literal 1,
                              Create.card = CardSpec.oneFaced (base {Face.staticAbilities = [StaticAbility.MkStaticAbility (Affected.Matching buried) Nothing Set.empty Nothing Nothing False (NonEmpty.singleton (Modification.LoseAllAbilities Nothing))]}),
                              Create.riders = EntryRiders.defaultValue,
                              Create.slot = Nothing,
                              Create.creator = PlayerRef.Relative PlayerRelation.You,
                              Create.linked = False,
                              Create.investigate = False,
                              Create.die = Nothing,
                              Create.triggeredAbilitiesOf = Nothing,
                              Create.individually = False,
                              Create.also = [],
                              Create.named = False,
                              Create.alsoCommander = False
                            }
                      ]
                      Map.empty
                }
            )
          ]
        report (label, card) = (label, framedNameOffends (CardSpec.survey card), framedNameCounts (CardSpec.survey card))
    Spec.assertEqWith
      s
      "every position that cannot answer is rejected, and the traversal is what finds it"
      (fmap report planted)
      (fmap (\(label, _) -> (label, True, (0, 1))) planted)
    Spec.assertEqWith
      s
      "and the codec counts exactly the atoms the traversal does"
      (fmap (\(_, card) -> framedNameAtoms (CardSpec.encodeFace card)) planted)
      (fmap (const 1) planted)
    -- The nesting, stated on its own: a top-level-only check would score every one
    -- of these zero but the first.
    Spec.assertEqWith
      s
      "the atom is found at every nesting depth"
      ( fmap
          (framedNameAtoms . atomJson)
          [ atom,
            Filter.Type.And [atom],
            Filter.Type.Or [atom],
            Filter.Type.Not atom,
            buried,
            Filter.Type.HasKeyword (Keyword.Cycling (Cycling.MkCycling (Cost.Type.MkCost Nothing []) (Just atom)))
          ]
      )
      [1, 1, 1, 1, 1, 1]
    -- The ACCEPTING direction, twice: the real card, and the buried atom in a mode
    -- target slot grafted onto a card that declares none of its own -- so the
    -- acceptance is about the POSITION and not about Harness the Storm.
    Spec.assertEqWith
      s
      "Harness the Storm is accepted"
      (framedNameOffends (CardSpec.survey (S.combinedFace harness)), framedNameCounts (CardSpec.survey (S.combinedFace harness)))
      (False, (1, 0))
    let slotted = base {Face.spell = spellOf [] (Map.singleton slot (TargetSlot.required Pool.Permanents (Just buried)))}
    Spec.assertEqWith
      s
      "a buried atom in a mode's target slot is accepted"
      (framedNameOffends (CardSpec.survey slotted), framedNameCounts (CardSpec.survey slotted))
      (False, (1, 0))
    -- The OTHER accepted position, and the pair to the rejections above: a search
    -- filter is matched in the resolution's own context
    -- (Parun.Engine.Resolve.Slots.effectContext), so the same buried atom that offends
    -- in every position above is accepted here.
    let searched = base {Face.spell = spellOf [Effect.Search Search.MkSearch {Search.searcher = PlayerRef.Relative PlayerRelation.You, Search.owner = PlayerRef.Relative PlayerRelation.You, Search.zones = Set.singleton Zone.Library, Search.outsideTheGame = False, Search.quantity = Just (Quantity.Type.Literal 1), Search.filter = buried, Search.descriptions = Seq.empty, Search.upTo = False, Search.destination = SearchDestination.RevealThenHand, Search.counters = Map.empty, Search.under = Nothing, Search.subject = Nothing, Search.slot = Nothing, Search.handSlot = Nothing, Search.librarySlot = Nothing, Search.differentIn = Set.empty, Search.exactly = False, Search.andOr = False, Search.portion = Nothing, Search.selection = CardSelection.ByChoice, Search.total = Nothing, Search.sharing = Nothing}] Map.empty}
    Spec.assertEqWith
      s
      "a buried atom in a search's filter is accepted"
      (framedNameOffends (CardSpec.survey searched), framedNameCounts (CardSpec.survey searched))
      (False, (1, 0))
    -- The THIRD accepted position, and the one that separates this lint from a
    -- rule about ObjectRefs: EachCardInHiddenZone's own filter is matched in the
    -- resolution's context (Resolve.Slots.objectRefObjects), where the
    -- EachMatching set planted above is not a position slotNames reaches -- the
    -- two sit in the same field of the same effect and answer differently.
    let sweptHand = base {Face.spell = spellOf [Effect.Reveal (Reveal.MkReveal (ObjectRef.EachCardInHiddenZone (EachCardInHiddenZone.MkEachCardInHiddenZone HiddenZone.Hand (ZoneScope.ControllerOfBound slot Nothing) (Just buried))) Nothing Nothing)] Map.empty}
    Spec.assertEqWith
      s
      "a buried atom in a hand sweep's filter is accepted"
      (framedNameOffends (CardSpec.survey sweptHand), framedNameCounts (CardSpec.survey sweptHand))
      (False, (1, 0))
    Spec.assertEqWith
      s
      "and the ungrafted base card carries no atom at all"
      (framedNameOffends (CardSpec.survey base), framedNameCounts (CardSpec.survey base))
      (False, (0, 0))
  -- The rejecting direction for CR 201.4, for the reason the two tests above give:
  -- Ancient Vendetta only exercises the ACCEPTING one, and a card that offends a
  -- lint must not be loadable, so the offenders are hand-built rather than filed.
  --
  -- Every fixture buries the atom under all three combinators, for the sibling's
  -- reason, and each is asserted through hasChosenNameCounts as well as the
  -- predicate.
  Spec.it s "the lint itself catches HasChosenName outside an admitted position" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    vendetta <- S.printingOf s registry "Ancient Vendetta"
    let base = S.combinedFace piker
        slot = SlotName.MkSlotName (Text.pack "target")
        atom = Filter.Type.HasChosenName NameChooser.AnyChooser
        buried = Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not atom]]
        spellOf effects slots =
          Mint.oneModeTargeting slots (Seq.fromList effects)
        searchFor f = Effect.Search Search.MkSearch {Search.searcher = PlayerRef.Relative PlayerRelation.You, Search.owner = PlayerRef.Relative PlayerRelation.You, Search.zones = Set.singleton Zone.Library, Search.outsideTheGame = False, Search.quantity = Just (Quantity.Type.Literal 1), Search.filter = f, Search.descriptions = Seq.empty, Search.upTo = False, Search.destination = SearchDestination.Exile, Search.counters = Map.empty, Search.under = Nothing, Search.subject = Nothing, Search.slot = Nothing, Search.handSlot = Nothing, Search.librarySlot = Nothing, Search.differentIn = Set.empty, Search.exactly = False, Search.andOr = False, Search.portion = Nothing, Search.selection = CardSelection.ByChoice, Search.total = Nothing, Search.sharing = Nothing}
        planted =
          [ ( "CR 303.4a's enchant ability",
              base {Face.enchant = [TargetSlot.required Pool.Permanents (Just buried)]}
            ),
            ( "CR 201.4a's own restriction on the choosing effect",
              base {Face.spell = spellOf [Effect.ChooseCardName (ChooseCardName.MkChooseCardName (PlayerRef.Relative PlayerRelation.You) buried Nothing CardSelection.ByChoice EarlierChoices.Forgotten Nothing Nothing)] Map.empty}
            ),
            -- THE counter-example to the ObjectRef position accepted below, and
            -- the reason StandingHostFramed is a constructor of its own (#3320):
            -- Parun.Engine.Projection.conditionHolds builds this clause's context
            -- through Filter.contextFor, which leaves sourceChosenNames empty, so
            -- the atom here is the silent False the lint exists to catch. It was
            -- ACCEPTED between #2992 and #3320, when both positions shared a tag.
            ( "CR 604.2's clause gating a static ability",
              base
                { Face.staticAbilities =
                    [ StaticAbility.MkStaticAbility
                        (Affected.Matching Filter.Type.IsSource)
                        ( Just
                            ( Condition.Type.Compares
                                ( Compares.MkCompares
                                    ( Quantity.Type.Count
                                        (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) buried Aggregation.Members)
                                    )
                                    Comparison.AtLeast
                                    (Quantity.Type.Literal 1)
                                )
                            )
                        )
                        Set.empty
                        Nothing
                        Nothing
                        False
                        (NonEmpty.singleton (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Type.Literal 1) (Quantity.Type.Literal 1))))
                    ]
                }
            ),
            ( "CR 601.2f's sacrifice cost component",
              (S.combinedFace sorcerer)
                { Face.activatedAbilities =
                    fmap
                      (\a -> a {ActivatedAbility.cost = (ActivatedAbility.cost a) {Cost.Type.components = [CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 1)) buried Set.empty)]}})
                      (Face.activatedAbilities (S.combinedFace sorcerer))
                }
            ),
            ( "CR 702.29e's typecycling predicate",
              base {Face.keywords = Map.singleton (Keyword.Cycling (Cycling.MkCycling (Cost.Type.MkCost (Just (ManaCost.MkManaCost [])) []) (Just buried))) 1}
            )
          ]
        report (label, card) = (label, hasChosenNameOffends (CardSpec.survey card), hasChosenNameCounts (CardSpec.survey card))
    Spec.assertEqWith
      s
      "every position that cannot answer is rejected, and the traversal is what finds it"
      (fmap report planted)
      (fmap (\(label, _) -> (label, True, (0, 1))) planted)
    Spec.assertEqWith
      s
      "and the codec counts exactly the atoms the traversal does"
      (fmap (\(_, card) -> jsonAtoms hasChosenNameTag (CardSpec.encodeFace card)) planted)
      (fmap (const 1) planted)
    -- The ACCEPTING direction, twice: the real card, and the buried atom in a
    -- search's filter grafted onto a card that declares none of its own -- so the
    -- acceptance is about the POSITION and not about Ancient Vendetta.
    Spec.assertEqWith
      s
      "Ancient Vendetta is accepted"
      (hasChosenNameOffends (CardSpec.survey (S.combinedFace vendetta)), hasChosenNameCounts (CardSpec.survey (S.combinedFace vendetta)))
      (False, (1, 0))
    let searched = base {Face.spell = spellOf [searchFor buried] Map.empty}
    Spec.assertEqWith
      s
      "a buried atom in a search's filter is accepted"
      (hasChosenNameOffends (CardSpec.survey searched), hasChosenNameCounts (CardSpec.survey searched))
      (False, (1, 0))
    -- A trigger condition's own Filter, grafted the same way: Parun.Engine.Event.Match
    -- reads it through Projection.sourceContext, which carries the bearer's
    -- chosen names -- Booby Trap's "a card with the chosen name".
    let triggered =
          base
            { Face.triggeredAbilities =
                [ CardSpec.oneEffectTrigger
                    (TriggerCondition.Enters (EntersTrigger.matching buried))
                    (Effect.Draw (Draw.MkDraw (PlayerRef.InSlot Binding.you) (Quantity.Type.Literal 1) Nothing Nothing Nothing Nothing False))
                ]
            }
    Spec.assertEqWith
      s
      "a buried atom in a trigger condition is accepted"
      (hasChosenNameOffends (CardSpec.survey triggered), hasChosenNameCounts (CardSpec.survey triggered))
      (False, (1, 0))
    -- The second accepting position, grafted the same way: the mill arm's
    -- tally reads the resolution's own context, so its filter answers exactly as
    -- the search's does.
    let tallied = base {Face.spell = spellOf [Effect.Mill (Mill.MkMill (PlayerRef.Relative PlayerRelation.You) (Quantity.Type.Literal 1) (Just (MillTally.MkMillTally slot buried)) Nothing)] Map.empty}
    Spec.assertEqWith
      s
      "a buried atom in a mill's tally is accepted"
      (hasChosenNameOffends (CardSpec.survey tallied), hasChosenNameCounts (CardSpec.survey tallied))
      (False, (1, 0))
    -- A mode's target slot: Parun.Engine.Target.slotContext frames it by its
    -- source, so a name the source chose as it entered (CR 614.1c) answers
    -- there -- Declaration of Naught's "target spell with the chosen name".
    let targeting = base {Face.spell = spellOf [] (Map.singleton slot (TargetSlot.required Pool.Permanents (Just buried)))}
    Spec.assertEqWith
      s
      "a buried atom in a mode's target slot is accepted"
      (hasChosenNameOffends (CardSpec.survey targeting), hasChosenNameCounts (CardSpec.survey targeting))
      (False, (1, 0))
    -- And the third, see #2992: an ObjectRef's own Filter is matched through
    -- Resolve.Slots.objectRefObjects, which builds the same context, so Petra
    -- Sphinx's "if that card has the chosen name" answers there too. This one was
    -- among the rejections above until then.
    let referenced = base {Face.spell = spellOf [Effect.Destroy (Destroy.MkDestroy (ObjectRef.EachMatching buried) Regenerability.Regenerable Nothing Nothing Nothing)] Map.empty}
    Spec.assertEqWith
      s
      "a buried atom in an ObjectRef's own filter is accepted"
      (hasChosenNameOffends (CardSpec.survey referenced), hasChosenNameCounts (CardSpec.survey referenced))
      (False, (1, 0))
    -- And a static ability's affected set, Immediate Action's: matched through
    -- Projection.affectedContext, which frames it by its source. This one was
    -- among the rejections above until then.
    let affected =
          base
            { Face.staticAbilities =
                [ StaticAbility.MkStaticAbility
                    (Affected.Matching buried)
                    Nothing
                    Set.empty
                    Nothing
                    Nothing
                    False
                    (NonEmpty.singleton (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Type.Literal 1) (Quantity.Type.Literal 1))))
                ]
            }
    Spec.assertEqWith
      s
      "a buried atom in a static ability's affected set is accepted"
      (hasChosenNameOffends (CardSpec.survey affected), hasChosenNameCounts (CardSpec.survey affected))
      (False, (1, 0))
    Spec.assertEqWith
      s
      "and the ungrafted base card carries no atom at all"
      (hasChosenNameOffends (CardSpec.survey base), hasChosenNameCounts (CardSpec.survey base))
      (False, (0, 0))
  -- CR 607.2d's chosen colour and chosen subtype: answerable only where the
  -- asking ability's SOURCE supplies its choice, and a silent False elsewhere.
  -- See chosenValueCounts for the positions and chosenValueOffends for the two
  -- offences.
  Spec.it s "CR 607.2d no card asks HasChosenColor, HasChosenSubtype, HasChosenCardType, HasChosenPrinted or NameHasChosenLetter outside an admitted position" $ do
    let offends faces =
          Foldable.any (chosenValueOffends hasChosenColorCounts hasChosenColorTag) faces
            || Foldable.any (chosenValueOffends hasChosenSubtypeCounts hasChosenSubtypeTag) faces
            || Foldable.any (chosenValueOffends hasChosenCardTypeCounts hasChosenCardTypeTag) faces
            || Foldable.any (chosenValueOffends hasChosenPrintedCounts hasChosenPrintedTag) faces
            || Foldable.any (chosenValueOffends nameHasChosenLetterCounts nameHasChosenLetterTag) faces
    Spec.assertEqWith s "the atoms sit only where the source's choice is supplied" (fmap (S.nameOf . Printing.card . fst) (filter (offends . snd) pool)) []
    -- NOT vacuous: a card per admitted position is ACCEPTED rather than skipped,
    -- so a framing that stopped marking one would redden.
    Foldable.for_
      [ ("Caged Sun", hasChosenColorCounts, "an affected set", (1, 0)),
        ("Cho-Manno's Blessing", hasChosenColorCounts, "a static grant's protection quality", (1, 0)),
        ("Pentarch Paladin", hasChosenColorCounts, "an activated ability's target slot", (1, 0)),
        ("Obelisk of Urd", hasChosenSubtypeCounts, "an affected set", (1, 0)),
        ("Doom Cannon", hasChosenSubtypeCounts, "an activated ability's cost", (1, 0)),
        ("From the Rubble", hasChosenSubtypeCounts, "a triggered ability's target slot", (1, 0)),
        ("Kindred Boon", hasChosenSubtypeCounts, "an activated ability's target slot", (1, 0)),
        ("Etchings of the Chosen", hasChosenSubtypeCounts, "an affected set and an activated ability's cost", (2, 0)),
        ("Pillar of Origins", hasChosenSubtypeCounts, "a mana restriction", (1, 0)),
        ("Umori, the Collector", hasChosenCardTypeCounts, "a player effect's cost change", (1, 0)),
        ("Serra's Emissary", hasChosenCardTypeCounts, "a player's and a static grant's protection quality", (2, 0)),
        ("Stamp of Approval", hasChosenPrintedCounts, "an affected set", (1, 0)),
        ("Fascist Art Director", hasChosenPrintedCounts, "a resolution's granted protection quality", (1, 0)),
        ("Throne of Eldraine", hasChosenColorCounts, "a mana restriction", (1, 0)),
        ("Kindred Discovery", hasChosenSubtypeCounts, "two trigger conditions", (2, 0)),
        ("Brass Herald", hasChosenSubtypeCounts, "an affected set and a resolution's own filter", (2, 0)),
        ("Orcrist, Goblin-cleaver", hasChosenSubtypeCounts, "a triggered ability's Create quantity after its own choice", (1, 0)),
        ("Persecute", hasChosenColorCounts, "a spell's own hand sweep after its own choice", (1, 0)),
        ("Harmonized Crescendo", hasChosenSubtypeCounts, "a spell's Draw quantity after its own choice", (1, 0)),
        ("Celestial Reunion", hasChosenSubtypeCounts, "a spell's behold cost and its resolution after the cost's own choice", (3, 0)),
        ("Caller of the Hunt", hasChosenSubtypeCounts, "a characteristic-defining ability's two Counts", (2, 0)),
        ("Story Circle", hasChosenColorCounts, "an activated ability's chosen damage source", (1, 0)),
        ("Avacyn, Guardian Angel", hasChosenColorCounts, "two activated abilities' damage shields", (2, 0)),
        ("Faith's Shield", hasChosenColorCounts, "a spell's stored player protection and two resolution grants after its own choice", (3, 0)),
        ("Monkey Monkey Monkey", nameHasChosenLetterCounts, "a static ability's two counts after its entry choice", (2, 0)),
        ("Three Tree City", hasChosenSubtypeCounts, "a mana ability's AddMana count after its entry choice", (1, 0))
      ]
      $ \(name, counts, position, expected) -> do
        printing <- S.printingOf s registry name
        Spec.assertEqWith s (name <> "'s atoms are framed by " <> position) (counts (CardSpec.survey (S.combinedFace printing))) expected
    -- On its back face, which the list above does not survey.
    eye <- S.printingOf s registry "Eye of Ojer Taq"
    Spec.assertEqWith s "Apex Observatory's atom is framed by a stored player effect" (fmap (hasChosenCardTypeCounts . CardSpec.survey) (Foldable.toList (Card.Type.faces (Printing.card eye)))) [(0, 0), (1, 0)]
    -- The cost answers only where it asks for a type: the same card, its
    -- behold choosing none, has all three atoms unanswered.
    reunion <- S.printingOf s registry "Celestial Reunion"
    let untyped component = case component of
          CostComponent.Behold behold -> CostComponent.Behold behold {Behold.chosenType = Nothing}
          other -> other
        untypedCost cost = cost {Cost.Type.components = fmap untyped (Cost.Type.components cost)}
        costs = Face.castingCosts (S.combinedFace reunion)
        stripped = (S.combinedFace reunion) {Face.castingCosts = costs {CastingCosts.additionalCostChoices = fmap (CostChoice.MkCostChoice . fmap untypedCost . CostChoice.unwrap) (CastingCosts.additionalCostChoices costs)}}
    Spec.assertEqWith s "a behold cost choosing no type answers nothing" (hasChosenSubtypeCounts (CardSpec.survey stripped)) (0, 3)
    -- Only a BARE granted card-type quality is baked: the same grant buried
    -- in an And is read off the host and rejected.
    emissary <- S.printingOf s registry "Serra's Emissary"
    let bury m = case m of
          Modification.GainKeyword (Keyword.Protection protection) -> Modification.GainKeyword (Keyword.Protection protection {Protection.quality = Filter.Type.And [Protection.quality protection]})
          other -> other
        buriedGrant = (S.combinedFace emissary) {Face.staticAbilities = fmap (\a -> a {StaticAbility.modifications = fmap bury (StaticAbility.modifications a)}) (Face.staticAbilities (S.combinedFace emissary))}
    Spec.assertEqWith s "a buried granted card-type quality is rejected" (hasChosenCardTypeCounts (CardSpec.survey buriedGrant)) (1, 1)
    -- Nor is a granted quality of a chosen set.
    director <- S.printingOf s registry "Fascist Art Director"
    let ofSet effect = case effect of
          Effect.ModifyTarget modify | Modification.GainKeyword (Keyword.Protection protection) <- ModifyTarget.modification modify -> Effect.ModifyTarget modify {ModifyTarget.modification = Modification.GainKeyword (Keyword.Protection protection {Protection.quality = Filter.Type.HasChosenPrinted PrintedQuality.Set})}
          other -> other
        setGrant = (S.combinedFace director) {Face.activatedAbilities = fmap (\ability -> ability {ActivatedAbility.modal = Mint.oneModeTargeting Map.empty (Seq.fromList (fmap ofSet (Foldable.toList (Modal.allEffects (ActivatedAbility.modal ability)))))}) (Face.activatedAbilities (S.combinedFace director))}
    Spec.assertEqWith s "a granted quality of the chosen set is rejected" (hasChosenPrintedCounts (CardSpec.survey setGrant)) (0, 1)
    -- Nor is a granted quality reading the candidate's owner's choice.
    riders <- S.printingOf s registry "Riders of Gavony"
    let owners filter_ = case filter_ of
          Filter.Type.HasChosenSubtype _ -> Filter.Type.HasChosenSubtype ChoiceReading.CandidateOwner
          Filter.Type.And filters -> Filter.Type.And (fmap owners filters)
          other -> other
        ownersIn m = case m of
          Modification.GainKeyword (Keyword.Protection protection) -> Modification.GainKeyword (Keyword.Protection protection {Protection.quality = owners (Protection.quality protection)})
          other -> other
        ownersGrant = (S.combinedFace riders) {Face.staticAbilities = fmap (\a -> a {StaticAbility.modifications = fmap ownersIn (StaticAbility.modifications a)}) (Face.staticAbilities (S.combinedFace riders))}
    Spec.assertEqWith s "a granted quality of the chosen type is baked, of the owner's chosen type rejected" (fmap (hasChosenSubtypeCounts . CardSpec.survey) [S.combinedFace riders, ownersGrant]) [(1, 0), (0, 1)]
  -- A colorless pick is baked only into a granted protection or hexproof
  -- quality (Parun.Engine.Keyword.withChoices); Parun.Engine.Event's
  -- chooseQuality names the readers that cannot see it.
  Spec.it s "CR 105.2c no card reads a choice offering colorless but as a granted protection or hexproof quality" $ do
    let faceJson = CardSpec.surveyedEncoding
    Spec.assertEqWith s "a colorless pick is read only where it is baked" (fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any (colorlessOffends . faceJson) . snd) pool)) []
    -- NOT vacuous: the cards offering colorless are examined and accepted, and
    -- one more reader beside Angelic Intervention's grant is rejected.
    Foldable.for_ ["Angelic Intervention", "Giver of Runes"] $ \name -> do
      printing <- S.printingOf s registry name
      let face = CardSpec.encodeFace (S.combinedFace printing)
      Spec.assertEqWith s (name <> " offers colorless and is accepted") (offersColorless face, colorlessOffends face) (True, False)
    intervention <- S.printingOf s registry "Angelic Intervention"
    let doctored = Value.Array (Array.MkArray [CardSpec.encodeFace (S.combinedFace intervention), atomJson (Filter.Type.HasChosenColor Nothing)])
    Spec.assertBool s (colorlessOffends doctored) "a second reader of Angelic Intervention's choice is rejected"
  -- The rejecting direction, for both atoms: each buried under all three
  -- combinators and planted in a spell's positions, which cannot answer, then
  -- in source-framed ones, which can.
  Spec.it s "the lint itself catches HasChosenColor, HasChosenSubtype, HasChosenCardType, HasChosenPrinted and NameHasChosenLetter outside an admitted position" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    let base = S.combinedFace piker
        slot = SlotName.MkSlotName (Text.pack "target")
        spellOf effects slots =
          Mint.oneModeTargeting slots (Seq.fromList effects)
        aimed f = Map.singleton slot (TargetSlot.required Pool.Permanents (Just f))
        withAbility change = (S.combinedFace sorcerer) {Face.activatedAbilities = fmap change (Face.activatedAbilities (S.combinedFace sorcerer))}
        affecting f =
          base
            { Face.staticAbilities =
                [ StaticAbility.MkStaticAbility
                    (Affected.Matching f)
                    Nothing
                    Set.empty
                    Nothing
                    Nothing
                    False
                    (NonEmpty.singleton (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Type.Literal 1) (Quantity.Type.Literal 1))))
                ]
            }
        destroying f = Effect.Destroy (Destroy.MkDestroy (ObjectRef.EachMatching f) Regenerability.Regenerable Nothing Nothing Nothing)
        rejected quality f =
          [ ("a spell's target slot", base {Face.spell = spellOf [] (aimed f)}),
            ("a spell's own filter", base {Face.spell = spellOf [destroying f] Map.empty}),
            ("a spell's own filter before its own choice", base {Face.spell = spellOf [destroying f, Effect.ChooseQuality (ChooseQuality.MkChooseQuality quality False False (QualityChooser.Player (PlayerRef.Relative PlayerRelation.You)) Nothing)] Map.empty}),
            ("a spell's draw count with no choice", base {Face.spell = spellOf [drawing f] Map.empty}),
            ("a spell's draw count before its own choice", base {Face.spell = spellOf [drawing f, Effect.ChooseQuality (ChooseQuality.MkChooseQuality quality False False (QualityChooser.Player (PlayerRef.Relative PlayerRelation.You)) Nothing)] Map.empty}),
            ("an activated ability's scry amount with no entry choice", withAbility (\a -> a {ActivatedAbility.modal = spellOf [scrying f] Map.empty})),
            ( "a spell's own filter in another mode than its choice",
              base {Face.spell = (spellOf [Effect.ChooseQuality (ChooseQuality.MkChooseQuality quality False False (QualityChooser.Player (PlayerRef.Relative PlayerRelation.You)) Nothing)] Map.empty) {Modal.modes = Modal.modes (spellOf [Effect.ChooseQuality (ChooseQuality.MkChooseQuality quality False False (QualityChooser.Player (PlayerRef.Relative PlayerRelation.You)) Nothing)] Map.empty) <> Modal.modes (spellOf [destroying f] Map.empty)}}
            )
          ]
        accepted quality f =
          [ ("a static ability's affected set", affecting f),
            ("a spell's own filter after its own choice", base {Face.spell = spellOf [Effect.ChooseQuality (ChooseQuality.MkChooseQuality quality False False (QualityChooser.Player (PlayerRef.Relative PlayerRelation.You)) Nothing), destroying f] Map.empty}),
            ("a spell's draw count after its own choice", base {Face.spell = spellOf [Effect.ChooseQuality (ChooseQuality.MkChooseQuality quality False False (QualityChooser.Player (PlayerRef.Relative PlayerRelation.You)) Nothing), drawing f] Map.empty}),
            ("an activated ability's target slot", withAbility (\a -> a {ActivatedAbility.modal = spellOf [] (aimed f)})),
            ("an activated ability's draw count after CR 614.1c's entry choice", (withAbility (\a -> a {ActivatedAbility.modal = spellOf [drawing f] Map.empty})) {Face.replacementEffects = choosingAsItEnters quality}),
            ("an activated ability's sacrifice cost", withAbility (\a -> a {ActivatedAbility.cost = (ActivatedAbility.cost a) {Cost.Type.components = [CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 1)) f Set.empty)]}})),
            ("CR 603.6a's trigger condition", base {Face.triggeredAbilities = [CardSpec.oneEffectTrigger (TriggerCondition.Enters (EntersTrigger.matching f)) draw]}),
            ("a triggered ability's own filter", base {Face.triggeredAbilities = [CardSpec.oneEffectTrigger (TriggerCondition.Enters EntersTrigger.defaultValue) (Effect.Destroy (Destroy.MkDestroy (ObjectRef.EachMatching f) Regenerability.Regenerable Nothing Nothing Nothing))]}),
            ( "CR 603.4's intervening clause",
              base {Face.triggeredAbilities = [(CardSpec.oneEffectTrigger (TriggerCondition.Enters EntersTrigger.defaultValue) draw) {TriggeredAbility.intervening = Just (Condition.Type.Compares (Compares.MkCompares (Quantity.Type.Count (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) f Aggregation.Members)) Comparison.AtLeast (Quantity.Type.Literal 1)))}]}
            )
          ]
        draw = Effect.Draw (Draw.MkDraw (PlayerRef.InSlot Binding.you) (Quantity.Type.Literal 1) Nothing Nothing Nothing Nothing False)
        choosingAsItEnters quality = [PrintedReplacement.MkPrintedReplacement Nothing (ReplacementEffect.EntryR (EntryR.MkEntryR Filter.Type.IsSource (EntryRewrite.ChooseQuality PlayerRelation.You quality))) Set.empty Nothing]
        drawing f = Effect.Draw (Draw.MkDraw (PlayerRef.InSlot Binding.you) (Quantity.Type.Count (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) f Aggregation.Members)) Nothing Nothing Nothing Nothing False)
        scrying f = Effect.Scry (PlayerQuantity.MkPlayerQuantity (PlayerRef.InSlot Binding.you) (Quantity.Type.Count (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) f Aggregation.Members)))
    Foldable.for_
      [ (Filter.Type.HasChosenColor Nothing, ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 1) ColorlessOption.ColorsOnly Nothing CardSelection.ByChoice, hasChosenColorCounts, hasChosenColorTag),
        (Filter.Type.HasChosenSubtype (ChoiceReading.At ChoiceOrdinal.First), ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.BasicLandType), hasChosenSubtypeCounts, hasChosenSubtypeTag),
        (Filter.Type.HasChosenCardType ChoiceOrdinal.First, ChosenQuality.CardType ChoiceOrdinal.First ChoiceDistinct.MayRepeat [] CardTypeOffer.Every, hasChosenCardTypeCounts, hasChosenCardTypeTag),
        (Filter.Type.HasChosenPrinted PrintedQuality.Watermark, ChosenQuality.Printed PrintedQuality.Watermark [], hasChosenPrintedCounts, hasChosenPrintedTag),
        (Filter.Type.NameHasChosenLetter LetterPlace.AtStart, ChosenQuality.Letter ChoiceOrdinal.First Nothing, nameHasChosenLetterCounts, nameHasChosenLetterTag)
      ]
      $ \(atom, quality, counts, tag) -> do
        let buried = Filter.Type.And [Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not atom]]
            report (label, card) = (label, chosenValueOffends counts tag (CardSpec.survey card), counts (CardSpec.survey card))
        Spec.assertEqWith
          s
          "every position that cannot answer is rejected"
          (fmap report (rejected quality buried))
          (fmap (\(label, _) -> (label, True, (0, 1))) (rejected quality buried))
        Spec.assertEqWith
          s
          "and every position that can is accepted"
          (fmap report (accepted quality buried))
          (fmap (\(label, _) -> (label, False, (1, 0))) (accepted quality buried))
        Spec.assertEqWith
          s
          "and the codec counts exactly the atoms the traversal does"
          (fmap (\(_, card) -> jsonAtoms tag (CardSpec.encodeFace card)) (rejected quality buried <> accepted quality buried))
          (fmap (const 1) (rejected quality buried <> accepted quality buried))

  -- CR 607.2a's last exiled card: answerable in a mana restriction alone. Ice
  -- Cauldron is accepted rather than skipped, and the same atom moved into an
  -- activated ability's target slot is rejected, so the lint is not vacuous.
  Spec.it s "CR 607.2a no card asks IsLastExiledWithSource outside a mana restriction" $ do
    Spec.assertEqWith
      s
      "the atom sits only in a mana restriction"
      (fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any (chosenValueOffends isLastExiledWithSourceCounts isLastExiledWithSourceTag) . snd) pool))
      []
    cauldron <- S.printingOf s registry "Ice Cauldron"
    Spec.assertEqWith s "Ice Cauldron's atom is framed by a mana restriction" (isLastExiledWithSourceCounts (CardSpec.survey (S.combinedFace cauldron))) (1, 0)
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    let slot = SlotName.MkSlotName (Text.pack "target")
        aimed =
          Mint.oneModeTargeting (Map.singleton slot (TargetSlot.required Pool.Permanents (Just Filter.Type.IsLastExiledWithSource))) Seq.empty
        planted = (S.combinedFace sorcerer) {Face.activatedAbilities = fmap (\a -> a {ActivatedAbility.modal = aimed}) (Face.activatedAbilities (S.combinedFace sorcerer))}
    Spec.assertEqWith
      s
      "and a target slot asking it is rejected"
      (chosenValueOffends isLastExiledWithSourceCounts isLastExiledWithSourceTag (CardSpec.survey planted), isLastExiledWithSourceCounts (CardSpec.survey planted))
      (True, (0, 1))

  -- CR 109.5: a player's counters and life total are on the Context only
  -- where Filter.contextIn built it; a trigger condition and a mode's target
  -- slot (Parun.Engine.Target.admittedGiven) are framed so, and a static
  -- ability's affected set (Filter.contextFor) is not, nor is a target slot's
  -- total weight (Target.weighing). The permanents a player controls are on no
  -- Context, so no position admits them.
  Spec.it s "CR 109.5 no card compares against a player's number outside a contextIn position" $ do
    Spec.assertEqWith
      s
      "the operand is written only in an admitted position"
      (fmap (\(p, _) -> S.nameOf (Printing.card p)) (filter (\(_, faces) -> Foldable.any yoursOffends faces) pool))
      []
    mizzix <- S.printingOf s registry "Mizzix of the Izmagnus"
    Spec.assertEqWith s "Mizzix's is in its trigger condition" (yoursCounts (CardSpec.survey (S.combinedFace mizzix))) (1, 0)
    hope <- S.printingOf s registry "Blazing Hope"
    Spec.assertEqWith s "Blazing Hope's is in its target slot" (yoursCounts (CardSpec.survey (S.combinedFace hope))) (1, 0)
    let permanents = Filter.Type.Measures (Measures.MkMeasures Measure.Power Comparison.AtLeast (Operand.Yours PlayerMeasure.PermanentsControlled))
        retargeted =
          (S.combinedFace hope)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just permanents))) Seq.empty
            }
    Spec.assertEqWith s "and one comparing against the permanents you control is rejected" (yoursOffends (CardSpec.survey retargeted)) True
    let hand = Filter.Type.Measures (Measures.MkMeasures Measure.Power Comparison.AtLeast (Operand.Yours PlayerMeasure.CardsInHand))
        handTargeted =
          (S.combinedFace hope)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just hand))) Seq.empty
            }
    Spec.assertEqWith s "and so is one comparing against the cards in your hand" (yoursOffends (CardSpec.survey handTargeted)) True
    let chosen = Filter.Type.Measures (Measures.MkMeasures Measure.Power Comparison.AtLeast (Operand.Yours PlayerMeasure.ChosenNumber))
        chosenTargeted =
          (S.combinedFace hope)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just chosen))) Seq.empty
            }
    Spec.assertEqWith s "and so is one comparing against the number you chose" (yoursOffends (CardSpec.survey chosenTargeted)) True
    let topCard = Filter.Type.Measures (Measures.MkMeasures Measure.Power Comparison.AtLeast (Operand.Yours (PlayerMeasure.TopCardOfLibrary Measure.ManaValue)))
        topCardTargeted =
          (S.combinedFace hope)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (TargetSlot.required Pool.Creatures (Just topCard))) Seq.empty
            }
    Spec.assertEqWith s "and so is one comparing against the top card of your library" (yoursOffends (CardSpec.survey topCardTargeted)) True
    let lifeTotal = Filter.Type.Measures (Measures.MkMeasures Measure.Power Comparison.AtLeast (Operand.Yours PlayerMeasure.LifeTotal))
        weight = Quantity.Type.Count (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) lifeTotal Aggregation.Members)
        weighed =
          (S.combinedFace hope)
            { Face.spell =
                Mint.oneModeTargeting (Map.singleton (SlotName.MkSlotName (Text.pack "target")) ((TargetSlot.required Pool.Creatures Nothing) {TargetSlot.total = Just (TotalCap.MkTotalCap weight (Quantity.Type.Literal 6))})) Seq.empty
            }
    Spec.assertEqWith s "and one in a target slot's total weight is rejected" (yoursCounts (CardSpec.survey weighed), yoursOffends (CardSpec.survey weighed)) ((1, 0), True)
    piker <- S.printingOf s registry "Goblin Piker"
    let atom = Filter.Type.Measures (Measures.MkMeasures Measure.ManaValue Comparison.GreaterThan (Operand.Yours (PlayerMeasure.CountersOf PlayerCounterKind.Experience)))
        planted =
          (S.combinedFace piker)
            { Face.staticAbilities =
                [ StaticAbility.MkStaticAbility
                    (Affected.Matching atom)
                    Nothing
                    Set.empty
                    Nothing
                    Nothing
                    False
                    (NonEmpty.singleton (Modification.LoseAllAbilities Nothing))
                ]
            }
    Spec.assertEqWith s "and one in an affected set is seen" (yoursCounts (CardSpec.survey planted), yoursOffends (CardSpec.survey planted)) ((0, 1), True)
  -- CR 106.3: a unit records only the supertypes Production.taggedSupertypes,
  -- subtypes Production.taggedSubtypes and card types Production.taggedCardTypes list, so a
  -- card asking about mana from any other would read 0 for every payment.
  Spec.it s "CR 106.3 no card asks about mana from a supertype, subtype or card type the engine does not stamp" $ do
    let offenders = fmap fst (filter (Foldable.any untaggedTagOffends . snd) pool)
    Spec.assertEqWith s "every production-tag supertype, subtype and card type is stamped" (fmap (S.nameOf . Printing.card) offenders) []
    -- Not vacuous: Imperiosaur's basic, Bat Colony's Cave and Shadow the
    -- Hedgehog's artifact are seen and accepted, and the same count over a
    -- world source, a Forest or an enchantment is rejected.
    imperiosaur <- S.printingOf s registry "Imperiosaur"
    Spec.assertBool s (not (Foldable.null (productionTagPayloads "Supertype" (CardSpec.survey (S.combinedFace imperiosaur))))) "Imperiosaur's basic tag is seen"
    Spec.assertBool s (not (untaggedTagOffends (CardSpec.survey (S.combinedFace imperiosaur)))) "and accepted"
    colony <- S.printingOf s registry "Bat Colony"
    Spec.assertBool s (not (Foldable.null (productionTagPayloads "Subtype" (CardSpec.survey (S.combinedFace colony))))) "Bat Colony's Cave tag is seen"
    Spec.assertBool s (not (untaggedTagOffends (CardSpec.survey (S.combinedFace colony)))) "and accepted"
    shadow <- S.printingOf s registry "Shadow the Hedgehog"
    Spec.assertBool s (not (Foldable.null (productionTagPayloads "CardType" (CardSpec.survey (S.combinedFace shadow))))) "Shadow the Hedgehog's artifact tag is seen"
    Spec.assertBool s (not (untaggedTagOffends (CardSpec.survey (S.combinedFace shadow)))) "and accepted"
    piker <- S.printingOf s registry "Goblin Piker"
    let counting tag =
          (S.combinedFace piker)
            { Face.spell =
                Mint.oneModeTargeting Map.empty (Seq.singleton (Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Type.ManaSpent (ManaSpent.Tagged tag)) Nothing Nothing Nothing Nothing False)))
            }
    Spec.assertBool s (untaggedTagOffends (CardSpec.survey (counting (ProductionTag.Supertype (Supertype.Listed ListedSupertype.World))))) "a count of mana from a world source is an offence"
    Spec.assertBool s (not (untaggedTagOffends (CardSpec.survey (counting (ProductionTag.Supertype (Supertype.Listed ListedSupertype.Snow)))))) "and the same count from a snow source is not"
    Spec.assertBool s (untaggedTagOffends (CardSpec.survey (counting (ProductionTag.Subtype (Subtype.Listed ListedSubtype.Forest))))) "a count of mana from a Forest is an offence"
    Spec.assertBool s (not (untaggedTagOffends (CardSpec.survey (counting (ProductionTag.Subtype (Subtype.Listed ListedSubtype.Cave)))))) "and the same count from a Cave is not"
    Spec.assertBool s (untaggedTagOffends (CardSpec.survey (counting (ProductionTag.CardType CardType.Enchantment)))) "a count of mana from an enchantment is an offence"
    Spec.assertBool s (not (untaggedTagOffends (CardSpec.survey (counting (ProductionTag.CardType CardType.Creature))))) "and the same count from a creature is not"
  -- Production.productionTagsGiven stamps {L}'s and {Z}'s tags only where
  -- KnownPrintings.qualitiesAsked finds a symbol asking for them.
  Spec.it s "no card asks for a source quality only where KnownPrintings does not look" $ do
    let offends (printing, faces) = Foldable.any (\quality -> Set.notMember quality (KnownPrintings.qualitiesIn (Printing.card printing)) && Foldable.any (asksQuality quality) faces) [SourceQuality.Legendary, SourceQuality.Rainbow]
    Spec.assertEqWith s "every card asking has a symbol in a mana cost or an activation cost" (fmap (S.nameOf . Printing.card . fst) (filter offends pool)) []
    -- Not vacuous: the symbols are seen where the pool writes them, and a
    -- count of either tag on a card with neither is rejected.
    five <- S.printingOf s registry "Experiment Five"
    Spec.assertBool s (asksQuality SourceQuality.Rainbow (CardSpec.survey (S.combinedFace five))) "Experiment Five's {Z} is seen"
    Spec.assertEqWith s "and found" (KnownPrintings.qualitiesIn (Printing.card five)) (Set.singleton SourceQuality.Rainbow)
    keeper <- S.printingOf s registry "Keeper of the Crown"
    Spec.assertBool s (asksQuality SourceQuality.Legendary (CardSpec.survey (S.combinedFace keeper))) "Keeper of the Crown's {L} is seen"
    Spec.assertEqWith s "and found" (KnownPrintings.qualitiesIn (Printing.card keeper)) (Set.singleton SourceQuality.Legendary)
    piker <- S.printingOf s registry "Goblin Piker"
    let counting tag =
          CardSpec.survey
            (S.combinedFace piker)
              { Face.spell =
                  Mint.oneModeTargeting Map.empty (Seq.singleton (Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Type.ManaSpent (ManaSpent.Tagged tag)) Nothing Nothing Nothing Nothing False)))
              }
        rejected quality = offends (piker, [counting (Production.qualityTag quality)])
    Spec.assertBool s (rejected SourceQuality.Legendary) "a count of legendary sources' mana alone is an offence"
    Spec.assertBool s (rejected SourceQuality.Rainbow) "and so is one of rainbow mana"
  -- Parun.Engine.Mana.producing stamps ProductionTag.CostLife only where
  -- KnownPrintings.lifeCostIn finds a casting permission asking for it.
  Spec.it s "no card asks for mana that cost life only where KnownPrintings does not look" $ do
    let asks face = occurrences (Codec.encode ProductionTag.Codec.codec ProductionTag.CostLife) (CardSpec.surveyedEncoding face) > 0
        offends (printing, faces) = not (KnownPrintings.lifeCostIn (Printing.card printing)) && Foldable.any asks faces
    Spec.assertEqWith s "every card asking has such a permission" (fmap (S.nameOf . Printing.card . fst) (filter offends pool)) []
    planner <- S.printingOf s registry "Yawgmoth's Day Planner"
    Spec.assertBool s (asks (CardSpec.survey (S.combinedFace planner))) "Yawgmoth's Day Planner is seen"
    Spec.assertBool s (KnownPrintings.lifeCostIn (Printing.card planner)) "and found"
    piker <- S.printingOf s registry "Goblin Piker"
    let counting = (S.combinedFace piker) {Face.spell = Mint.oneModeTargeting Map.empty (Seq.singleton (Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Type.ManaSpent (ManaSpent.Tagged ProductionTag.CostLife)) Nothing Nothing Nothing Nothing False)))}
    Spec.assertBool s (offends (piker, [CardSpec.survey counting])) "a count of such mana alone is an offence"
  -- Unprinted: ManaSpecification.ProducedBy and NoMana are spent only by a spend
  -- rule on casting a spell, an alternative cost's (Security Rhox), the
  -- spell's own (Myr Superion, Hogaak) or a casting permission's (Yawgmoth's
  -- Day Planner); a mana trigger's
  -- (Parun.Engine.Event.Match's producedSpecified) or an activation's would go
  -- unread or unproved.
  Spec.it s "no card narrows a mana trigger or an activation to mana a kind of source produced, or to none" $ do
    Spec.assertEqWith
      s
      "ProducedBy and NoMana ride only a spend rule on a cast"
      (fmap (S.nameOf . Printing.card . fst) (filter (Foldable.any (\c -> CardSpec.surveyedAnyAtoms ["ProducedBy", "NoMana"] c && castOnlySpendRuleOffends (CardSpec.surveyedFace c)) . snd) pool))
      []
    rhox <- S.printingOf s registry "Security Rhox"
    Spec.assertBool s (not (castOnlySpendRuleOffends (S.combinedFace rhox))) "Security Rhox's spend rule is accepted"
    superion <- S.printingOf s registry "Myr Superion"
    Spec.assertBool s (not (castOnlySpendRuleOffends (S.combinedFace superion))) "Myr Superion's spend rule is accepted"
    hogaak <- S.printingOf s registry "Hogaak, Arisen Necropolis"
    Spec.assertBool s (not (castOnlySpendRuleOffends (S.combinedFace hogaak))) "Hogaak's spend rule is accepted"
    throne <- S.printingOf s registry "Throne of Eldraine"
    let spending specified ability = ability {ActivatedAbility.restrictions = [ActivationRestriction.SpendOnly specified]}
        doctored specified = (S.combinedFace throne) {Face.activatedAbilities = fmap (spending specified) (Face.activatedAbilities (S.combinedFace throne))}
    Spec.assertBool s (not (castOnlySpendRuleOffends (S.combinedFace throne))) "Throne of Eldraine's chosen colour is accepted"
    Spec.assertBool s (castOnlySpendRuleOffends (doctored (ManaSpecification.ProducedBy (Set.singleton (ProductionTag.Subtype (Subtype.Listed ListedSubtype.Treasure)))))) "and the same ability spending only Treasures' mana is an offence"
    Spec.assertBool s (castOnlySpendRuleOffends (doctored ManaSpecification.NoMana)) "and the same ability spending no mana is an offence"
  -- CR 613.6: see earlyTypedHostOffends.
  Spec.it s "CR 613.6 no card asks its host's card type for an effect that starts below layer 4" $ do
    Spec.assertEqWith
      s
      "an effect on control, name or text affects whatever its source is attached to"
      (fmap (S.nameOf . Printing.card . fst) (filter (CardSpec.anySurveyedOrMinted earlyTypedHostOffends . snd) pool))
      []
    paper <- S.printingOf s registry "Psychic Paper"
    bonesplitter <- S.printingOf s registry "Bonesplitter"
    -- The rejected side: Psychic Paper with Bonesplitter's typed set.
    let typed = Affected.Matching (Filter.Type.And [Filter.Type.HasCardType CardType.Creature, Filter.Type.HasAttached Filter.Type.IsSource])
        face = S.combinedFace paper
        doctored = face {Face.staticAbilities = fmap (\a -> a {StaticAbility.affected = typed}) (Face.staticAbilities face)}
    Spec.assertBool s (earlyTypedHostOffends doctored) "a typed host under a layer-3 name is an offence"
    Spec.assertEqWith s "Bonesplitter writes that set" (fmap StaticAbility.affected (Face.staticAbilities (S.combinedFace bonesplitter))) [typed]
    Spec.assertBool s (not (earlyTypedHostOffends (S.combinedFace bonesplitter))) "and is accepted, its bonus being layer 7c"
  -- CR 608.2h: a face-down spell or exiled card that leaves its zone is filed
  -- face up (Parun.Engine.Event.Leave.lastKnownFrom), so IsFaceDown asked of that
  -- record would be a silent False. Battlefield departures are filed right:
  -- Cryptic Pursuit's dies trigger asks it and is accepted.
  Spec.it s "CR 608.2h no card asks IsFaceDown of an object that left a zone other than the battlefield" $ do
    let asked = departedFaceDownReads . CardSpec.encodeFace
    Spec.assertEqWith
      s
      "no departure's record is asked IsFaceDown"
      (fmap (\(p, _) -> S.nameOf (Printing.card p)) (filter (\(_, faces) -> Foldable.any ((/= 0) . CardSpec.surveyedWalk (Text.pack "IsFaceDown") departedFaceDownReads) faces) pool))
      []
    pursuit <- S.printingOf s registry "Cryptic Pursuit"
    Spec.assertEqWith s "Cryptic Pursuit's battlefield departure is accepted" (asked (S.combinedFace pursuit)) 0
    -- The lint itself catches the issue's shape: Hurl into History's countered
    -- spell, read through its slot after it left the stack, and asked whether
    -- it was face down.
    hurl <- S.printingOf s registry "Hurl into History"
    let slot = SlotName.MkSlotName (Text.pack "spell")
        drawIf scope =
          (S.combinedFace hurl)
            { Face.spell =
                Mint.oneModeTargeting
                  (Map.singleton slot (TargetSlot.required Pool.Spells Nothing))
                  ( Seq.fromList
                      [ Effect.Counter (Counter.MkCounter (ObjectRef.InSlot slot) Nothing Nothing Nothing),
                        Effect.Draw (Draw.MkDraw (PlayerRef.InSlot Binding.you) (Quantity.Type.Count (Count.Type.MkCount scope (Filter.Type.And [Filter.Type.Or [Filter.Type.IsFaceDown]]) Aggregation.Members)) Nothing Nothing Nothing Nothing False)
                      ]
                  )
            }
    Spec.assertEqWith s "Hurl into History as printed asks nothing" (asked (S.combinedFace hurl)) 0
    Spec.assertEqWith s "a countered spell asked IsFaceDown is seen" (asked (drawIf (Scope.OverBound BoundReading.AsBound slot))) 1
    Spec.assertEqWith s "and so is a look-back over cards that left exile" (asked (drawIf (Scope.InHistory (EventShape.MovedFrom Zone.Exile)))) 1
    Spec.assertEqWith s "or over spells put from the stack into a graveyard" (asked (drawIf (Scope.InHistory (EventShape.MovedBetween (MovedBetween.MkMovedBetween Zone.Stack Zone.Graveyard))))) 1
    Spec.assertEqWith s "but not one over permanents that left the battlefield" (asked (drawIf (Scope.InHistory (EventShape.MovedFrom Zone.Battlefield)))) 0
    chalk <- S.printingOf s registry "Chalk Outline"
    let leaving zone =
          (S.combinedFace chalk)
            { Face.triggeredAbilities =
                do
                  ability <- Face.triggeredAbilities (S.combinedFace chalk)
                  TriggerCondition.LeavesZone t <- [TriggeredAbility.condition ability]
                  pure (ability {TriggeredAbility.condition = TriggerCondition.LeavesZone t {LeavesZoneTrigger.from = zone, LeavesZoneTrigger.card = ActingPermanent.Matching Filter.Type.IsFaceDown}})
            }
    Spec.assertEqWith s "a card leaving exile asked IsFaceDown is seen" (asked (leaving Zone.Exile)) 1
    -- A keyword tally encodes untagged (Parun.Codec.KeywordTally): one planted
    -- face per position it sits in, a keyword's N and a pick's OnePer.CardType.
    let fromHand = KeywordTally.MkKeywordTally (Scope.InHistory (EventShape.MovedFrom Zone.Hand)) (Filter.Type.And [Filter.Type.Or [Filter.Type.IsFaceDown]])
        mobilizing tally = (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.keywords = Map.singleton (Keyword.Mobilize (KeywordCount.Tally tally)) 1}
        picking tally =
          let you = PlayerRef.Relative PlayerRelation.You
              pick = ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong (SlotName.MkSlotName (Text.pack "picked")) (Filter.Type.And []) HowMany.one Nothing (Just (OnePer.CardType (Just tally))) Set.empty you Nothing False CardSelection.ByChoice False)
           in (CardSpec.vanillaFace "Planted" CardSpec.instantLine) {Face.spell = Mint.oneMode (Seq.singleton (Effect.Destroy (Destroy.MkDestroy pick Regenerability.Regenerable Nothing Nothing Nothing)))}
        leftBattlefield = fromHand {KeywordTally.scope = Scope.InHistory (EventShape.MovedFrom Zone.Battlefield)}
    Spec.assertEqWith s "a mobilize tally over cards that left a hand asked IsFaceDown is seen" (asked (mobilizing fromHand)) 1
    Spec.assertEqWith s "and so is a pick's tally" (asked (picking fromHand)) 1
    Spec.assertEqWith s "but not a mobilize tally over permanents that left the battlefield" (asked (mobilizing leftBattlefield)) 0
    Spec.assertEqWith s "nor a pick's" (asked (picking leftBattlefield)) 0
  -- See attackLookBackMisreads.
  Spec.it s "CR 508.1b no card asks an attack look-back what its member is attacking but a player" $ do
    let misreads = attackLookBackMisreads . CardSpec.encodeFace
    Spec.assertEqWith
      s
      "no look-back asks it"
      (fmap (\(p, _) -> S.nameOf (Printing.card p)) (filter (\(_, faces) -> Foldable.any ((/= 0) . attackLookBackMisreads . CardSpec.encodingWith ["IsAttacking", "IsAttackingPlaneswalker", "IsAttackingBattle"]) faces) pool))
      []
    -- The rejected side: Ramses's own count, asked each unanswered atom.
    ramses <- S.printingOf s registry "Ramses, Assassin Lord"
    let counting atom =
          (S.combinedFace ramses)
            { Face.spell =
                Mint.oneMode (Seq.singleton (Effect.Draw (Draw.MkDraw (PlayerRef.InSlot Binding.you) (Quantity.Type.Count (Count.Type.MkCount (Scope.InHistory (EventShape.AttackerDeclared AttackWindow.ThisTurn)) (Filter.Type.And [Filter.Type.Not atom]) Aggregation.Members)) Nothing Nothing Nothing Nothing False)))
            }
    Spec.assertEqWith s "Ramses, Assassin Lord as printed is accepted" (misreads (S.combinedFace ramses)) 0
    Spec.assertEqWith
      s
      "each planted atom is seen"
      (fmap (misreads . counting) [Filter.Type.IsAttacking Nothing, Filter.Type.IsAttackingPlaneswalker PlayerRelation.You, Filter.Type.IsAttackingBattle Holder.Protector PlayerRelation.You])
      [1, 1, 1]

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> Registry.Registry IO -> [(FilePath, Either Text.Text Card.Type.Card)] -> [(Printing.Printing, [CardSpec.Surveyed])] -> n ()
spec s registry corpus pool = Spec.describe s "Parun.Engine.Card" $ do
  filterPositionLintSpec s registry corpus pool
