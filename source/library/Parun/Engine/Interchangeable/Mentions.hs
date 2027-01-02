{-# LANGUAGE Safe #-}

-- | The effect DSL's one walk, answering questions of a tree -- an effect, an
-- ability, a replacement, a cost, a duration, a card -- through the leaves an
-- Asking names: whether it might name one object, say, or which of the turn's
-- history it reads (CR 733.3).
--
-- One function per type, each matching every constructor POSITIONALLY, so a new
-- constructor is a missing-pattern error here and a new field an arity error,
-- rather than an ObjectId or a history read this silently stops reading. A
-- field whose type can hold no ObjectId, slot name, Filter or history read is a
-- named discard, and that is the one site nothing forces: a type that later
-- gains one owes every discard of it here a function. A type with a traversal
-- in Parun.Engine.Children is matched there instead, its leaf types discarded
-- there.
--
-- A tree names an object in three ways: an ObjectId it holds outright, a slot
-- it reads (slotNames), and a Filter atom (filterNames). A Card it holds is
-- printed data and names nothing -- Parun.FilterPositionLintSpec's "CR 702.119c
-- no card writes IsObject" keeps the one runtime atom out of it -- so
-- Parun.Engine.Interchangeable passes `const mempty` for it, a token's own text
-- apart (its textNames: CR 201.5a's creator, baked by id), and
-- Parun.Engine.Fragmented cardNames. A type parameter is answered by the
-- function the caller passes for it.
--
-- A tree reads the history through the arm of the construct whose engine read
-- site consults TurnRegisters.events or TurnRegisters.activationsThisTurn --
-- and through Parun.Engine.Children's keywordLooksBack and costLooksBack, for a
-- keyword the engine EXPANDS into one or whose cost it gates on one, and for a
-- cost component.
module Parun.Engine.Interchangeable.Mentions where

import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Monoid as Monoid
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding.Engine
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Keyword as Keyword.Engine
import qualified Parun.Types.AbilityAct as AbilityAct
import qualified Parun.Types.ActedOn as ActedOn
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.ActivationProhibition as ActivationProhibition
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.ActiveLaterPayment as ActiveLaterPayment
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.Actor as Actor
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.AlsoCommander as AlsoCommander
import qualified Parun.Types.AlternativeCost as AlternativeCost
import qualified Parun.Types.Amass as Amass
import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.AttachRestriction as AttachRestriction
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.AttackRequirement as AttackRequirement
import qualified Parun.Types.AttackingPlayers as AttackingPlayers
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.BlockPermission as BlockPermission
import qualified Parun.Types.BlockRequirement as BlockRequirement
import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardArrivedIn as CardArrivedIn
import qualified Parun.Types.CardTypeOffer as CardTypeOffer
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.Chooser as Chooser
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.CombatDamageAmount as CombatDamageAmount
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostBasis as CostBasis
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.Count as Count
import qualified Parun.Types.CountedLoyalty as CountedLoyalty
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterLimit as CounterLimit
import qualified Parun.Types.CounterLinked as CounterLinked
import qualified Parun.Types.CounterRestriction as CounterRestriction
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageTally as DamageTally
import qualified Parun.Types.DamagedParty as DamagedParty
import qualified Parun.Types.DealtDamageTo as DealtDamageTo
import qualified Parun.Types.DeckRule as DeckRule
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.DefinedX as DefinedX
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.DieRollR as DieRollR
import qualified Parun.Types.DieRollRewrite as DieRollRewrite
import qualified Parun.Types.DiscardTally as DiscardTally
import qualified Parun.Types.DungeonRoom as DungeonRoom
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRestriction as EntryRestriction
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.Fight as Fight
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FloatingCandidate as FloatingCandidate
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.Happening as Happening
import qualified Parun.Types.HistoryRead as HistoryRead
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HostOfBound as HostOfBound
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.InstructionR as InstructionR
import qualified Parun.Types.InstructionRewrite as InstructionRewrite
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCostRestriction as KeywordCostRestriction
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordHolders as KeywordHolders
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.LentKeyword as LentKeyword
import qualified Parun.Types.LibraryDeparture as LibraryDeparture
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.LoyaltyMeasure as LoyaltyMeasure
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCostSource as ManaCostSource
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifiedRoll as ModifiedRoll
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.ObjectRestriction as ObjectRestriction
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OptionalCost as OptionalCost
import qualified Parun.Types.OtherCandidates as OtherCandidates
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PendingEntryEffect as PendingEntryEffect
import qualified Parun.Types.PendingReplacementEffect as PendingReplacementEffect
import qualified Parun.Types.Performance as Performance
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentCandidate as PermanentCandidate
import qualified Parun.Types.PermissionPool as PermissionPool
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PregameExile as PregameExile
import qualified Parun.Types.Prevention as Prevention
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.RollModifier as RollModifier
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.RulePermission as RulePermission
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.ShownCards as ShownCards
import qualified Parun.Types.Shows as Shows
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpecialAction as SpecialAction
import qualified Parun.Types.SpellTally as SpellTally
import qualified Parun.Types.SpendManaAsThough as SpendManaAsThough
import qualified Parun.Types.SpentOn as SpentOn
import qualified Parun.Types.StartingHandSize as StartingHandSize
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TimesHappened as TimesHappened
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnOrdinal as TurnOrdinal
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.UntapRestriction as UntapRestriction
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

-- | What a traversal answers at each kind of leaf, combined over the tree by
-- r's Monoid: whether a tree might name one object (Parun.Engine.Interchangeable,
-- over Data.Monoid.Any), or which history it reads (Parun.Engine.Fragmented).
data Asking r = MkAsking
  { -- | An ObjectId the tree holds, by the test it passes.
    names :: (ObjectId.ObjectId -> Bool) -> r,
    -- | A slot read, or an atom reading the resolution context.
    context :: r,
    -- | A slot read, by the slot's name, beside `context`.
    slotRead :: SlotName.SlotName -> r,
    -- | A Filter atom reading a record kept per object id, which whole-object
    -- Eq does not compare.
    keyed :: r,
    -- | A read of the turn's history (CR 733.3).
    history :: HistoryRead.HistoryRead -> r,
    -- | A read of what the source's own prevention effect stopped (CR 615.13).
    prevention :: r,
    -- | A read of what the source's own effects linked to objects (CR 607.1 /
    -- 607.5): the counters they moved, or the permanents they put onto the
    -- battlefield.
    sourceLinks :: r,
    -- | A read of the cards in exile linked to the source (CR 607.2).
    exilePile :: r,
    -- | A read of the cards the source has ever exiled, those that have left
    -- exile included (CR 607.2a): how many, which was last, or their
    -- keywords.
    exileTally :: r,
    -- | A Filter atom reading the defending player its context frames (CR
    -- 506.2 / 508.5 / 802.2a).
    defending :: r,
    -- | A reference, by the attachment and not by a slot, to what the source is
    -- attached to (CR 301.5a / 303.4b).
    host :: r,
    -- | A reference, by a filter and not by a slot, to what a spell or ability
    -- targets (CR 115.1), given the filter describing the targets referred to.
    aimed :: Filter.Filter Keyword.Keyword -> r,
    -- | A read of whether a permanent is tapped (CR 110.5), or declared as an
    -- attacker this combat (CR 508.1a).
    status :: r,
    -- | The same read, asked of the source alone ("as long as this creature is
    -- untapped").
    ownStatus :: r,
    -- | A kind of counter the tree names, or an instruction or a keyword's entry
    -- it holds puts by its rules (CR 122.1).
    counter :: CounterKind.CounterKind Keyword.Keyword -> r,
    -- | An instruction, a cost, a modifier or a replacement by which a player
    -- rolls or rerolls a die (CR 706.1, 706.2b), the planar die and a roll to
    -- visit included.
    dice :: r,
    -- | What an inline card answers as a meld pair's combined back face (CR
    -- 713.1a), given what it answers as any inline card.
    melded :: r -> r
  }

-- | CR 201.4e / 713.1a: the combined back faces a card's meld instructions
-- carry inline, each the whole card the melded permanent shows.
combinedBackFaces :: Card.Card -> [Card.Card]
combinedBackFaces =
  let asking =
        MkAsking
          { names = const mempty,
            context = mempty,
            slotRead = const mempty,
            keyed = mempty,
            history = const mempty,
            prevention = mempty,
            sourceLinks = mempty,
            exilePile = mempty,
            exileTally = mempty,
            defending = mempty,
            host = mempty,
            aimed = const mempty,
            status = mempty,
            ownStatus = mempty,
            counter = const mempty,
            dice = mempty,
            melded = \(inline, backs) -> ([], inline <> backs)
          }
   in snd . foldMap (faceNames asking (\card -> ([card], []))) . Card.faces

-- | Does this ability read what its source's prevention effect stopped?
readsPrevention :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Bool
readsPrevention =
  let asking =
        MkAsking
          { names = const mempty,
            context = mempty,
            slotRead = const mempty,
            keyed = mempty,
            history = const mempty,
            prevention = Monoid.Any True,
            sourceLinks = mempty,
            exilePile = mempty,
            exileTally = mempty,
            defending = mempty,
            host = mempty,
            aimed = const mempty,
            status = mempty,
            ownStatus = mempty,
            counter = const mempty,
            dice = mempty,
            melded = id
          }
   in Monoid.getAny
        . triggeredAbilityNames
          asking
          (const mempty)
          (grantedAbilityNames asking (const mempty))

-- | The question whose answer is whether a tree asks if a permanent is tapped or
-- declared as an attacker, one asking it of its source alone answering `own`.
readsStatus :: Bool -> Asking Monoid.Any
readsStatus own = readsSourceLinks {sourceLinks = mempty, status = Monoid.Any True, ownStatus = Monoid.Any own}

-- | The question whose answer is whether a tree reads what its source's own
-- effects linked to objects.
readsSourceLinks :: Asking Monoid.Any
readsSourceLinks =
  MkAsking
    { names = const mempty,
      context = mempty,
      slotRead = const mempty,
      keyed = mempty,
      history = const mempty,
      prevention = mempty,
      sourceLinks = Monoid.Any True,
      exilePile = mempty,
      exileTally = mempty,
      defending = mempty,
      host = mempty,
      aimed = const mempty,
      status = mempty,
      ownStatus = mempty,
      counter = const mempty,
      dice = mempty,
      melded = id
    }

-- | The question whose answer is the slots a tree reads.
slotReads :: Asking (Set.Set SlotName.SlotName)
slotReads =
  MkAsking
    { names = const Set.empty,
      context = Set.empty,
      slotRead = Set.singleton,
      keyed = Set.empty,
      history = const Set.empty,
      prevention = Set.empty,
      sourceLinks = Set.empty,
      exilePile = Set.empty,
      exileTally = Set.empty,
      defending = Set.empty,
      host = Set.empty,
      aimed = const Set.empty,
      status = mempty,
      ownStatus = mempty,
      counter = const mempty,
      dice = mempty,
      melded = id
    }

-- | CR 122.1: the question whose answer is the kinds of counter a tree names.
countersNamed :: Asking (Set.Set (CounterKind.CounterKind Keyword.Keyword))
countersNamed =
  MkAsking
    { names = const Set.empty,
      context = Set.empty,
      slotRead = const Set.empty,
      keyed = Set.empty,
      history = const Set.empty,
      prevention = Set.empty,
      sourceLinks = Set.empty,
      exilePile = Set.empty,
      exileTally = Set.empty,
      defending = Set.empty,
      host = Set.empty,
      aimed = const Set.empty,
      status = Set.empty,
      ownStatus = Set.empty,
      counter = Set.singleton,
      dice = mempty,
      melded = id
    }

-- | CR 607.2: the question whose answer is whether a tree reads the cards its
-- source exiled. Parun.EffectLintSpec's "CR 607.2b a card reads what its source
-- exiled exactly where its data names a pile" holds it to the pool.
readsExilePile :: Asking Monoid.Any
readsExilePile = readsSourceLinks {sourceLinks = mempty, exilePile = Monoid.Any True}

-- | CR 607.2a: the question whose answer is whether a tree reads the cards its
-- source has ever exiled.
readsExileTally :: Asking Monoid.Any
readsExileTally = readsSourceLinks {sourceLinks = mempty, exileTally = Monoid.Any True}

-- | CR 706.1: the question whose answer is whether a tree lets a player roll a
-- die, or has one rolled, an ability it quotes included. Reading a result
-- (CR 706.2) or moving one answers nothing. Parun.EffectLintSpec's "CR 706.1 a
-- card lets a player roll a die exactly where its data rolls one" holds it to
-- the pool.
rollsDice :: Asking Monoid.Any
rollsDice = readsSourceLinks {sourceLinks = mempty, dice = Monoid.Any True}

-- | CR 609.7a: the question whose answer is whether an ability refers to what
-- its source is attached to, by the attachment or by the slot it is bound
-- under. Parun.AbilitySlotLintSpec's "CR 609.7a an ability refers to its host
-- and its granter wherever its data names one" holds it to the pool.
refersToHost :: Asking Monoid.Any
refersToHost = readsSourceLinks {sourceLinks = mempty, host = Monoid.Any True, slotRead = Monoid.Any . (== Binding.Engine.attachedHost)}

-- | CR 609.7a: the question whose answer is the filters a cast trigger describes
-- the spell's targets by.
describesSpellTargets :: Asking [Filter.Filter Keyword.Keyword]
describesSpellTargets =
  MkAsking
    { names = const [],
      context = [],
      slotRead = const [],
      keyed = [],
      history = const [],
      prevention = [],
      sourceLinks = [],
      exilePile = [],
      exileTally = [],
      defending = [],
      host = [],
      aimed = pure,
      status = mempty,
      ownStatus = mempty,
      counter = const [],
      dice = mempty,
      melded = id
    }

-- | CR 201.5a / 609.7a: the question whose answer is whether a granted ability
-- refers to `granter`, by the id its name was baked to
-- (Parun.Engine.Projection.bakeGranter) or by slot.
refersToGranter :: ObjectId.ObjectId -> Asking Monoid.Any
refersToGranter granter = readsSourceLinks {sourceLinks = mempty, names = \named -> Monoid.Any (named granter), slotRead = Monoid.Any . (== Binding.Engine.grantingPermanent)}

-- | CR 609.7a: the question whose answer is whether a tree reads `slot`.
refersToSlot :: SlotName.SlotName -> Asking Monoid.Any
refersToSlot slot = readsSourceLinks {sourceLinks = mempty, slotRead = Monoid.Any . (== slot)}

-- | CR 802.2a: does this mode read "defending player" outside its target
-- slots, whose announcement already chose one
-- (Parun.Engine.Target.stampDefendingPlayers)? Not inside a granted ability or
-- an inline card, whose text is not this mode's reference.
readsDefendingPlayer :: Mode.Mode card ability -> Bool
readsDefendingPlayer =
  let asking =
        MkAsking
          { names = const mempty,
            context = mempty,
            slotRead = const mempty,
            keyed = mempty,
            history = const mempty,
            prevention = mempty,
            sourceLinks = mempty,
            exilePile = mempty,
            exileTally = mempty,
            defending = Monoid.Any True,
            host = mempty,
            aimed = const mempty,
            status = mempty,
            ownStatus = mempty,
            counter = const mempty,
            dice = mempty,
            melded = id
          }
   in Monoid.getAny . Const.getConst . Children.modeChildren (modalVisitors asking (const mempty) (const mempty)) {Children.modalTargetSlot = const (Const.Const mempty)}

-- A read of a slot's object, or under Hop.Host of what that is attached to: the
-- source's own host where the slot is the source's.
hoppedNames :: (Monoid r) => Asking r -> Hop.Hop -> SlotName.SlotName -> r
hoppedNames asking hop slot =
  slotNames asking slot <> case hop of
    Hop.Host | slot == Binding.Engine.triggerSource -> host asking
    _ -> mempty

-- Does this Filter admit the source alone, or the source with a further
-- quality? The nest of a HasAttached that names the source's host.
isSource :: Filter.Filter keyword -> Bool
isSource criterion = case criterion of
  Filter.IsSource -> True
  Filter.IsBound slot -> slot == Binding.Engine.triggerSource
  Filter.And nested -> Foldable.any isSource nested
  _ -> False

-- A conjunction's members, a conjunction among them opened in turn.
conjuncts :: Filter.Filter keyword -> [Filter.Filter keyword]
conjuncts criterion = case criterion of
  Filter.And nested -> foldMap conjuncts nested
  _ -> [criterion]

-- Does this Filter admit exactly the targets of the spell a cast trigger watched?
isTargetOfCast :: Filter.Filter keyword -> Bool
isTargetOfCast criterion = case criterion of
  Filter.TargetedBy (Filter.IsBound slot) -> slot == Binding.Engine.castSpell
  _ -> False

within :: Zone.Zone -> Filter.Filter keyword -> Filter.Filter keyword
within zone criterion = Filter.And [Filter.IsInZone zone, criterion]

-- Whether reading this slot might name the object, and the slot read.
slotNames :: (Semigroup r) => Asking r -> SlotName.SlotName -> r
slotNames asking named = contextNames asking <> slotRead asking named

actorNames :: (Monoid r) => Asking r -> Actor.Actor -> r
actorNames asking actor = case actor of
  Actor.Candidate -> mempty
  Actor.Source -> mempty
  Actor.InSlot slot -> slotNames asking slot

damagedPartyNames :: (Monoid r) => Asking r -> DamagedParty.DamagedParty -> r
damagedPartyNames asking party = case party of
  DamagedParty.Related _ -> mempty
  DamagedParty.Source -> mempty
  DamagedParty.InSlot slot -> slotNames asking slot
  DamagedParty.Anyone -> mempty
  DamagedParty.HolderOfCandidate _ -> mempty
  DamagedParty.Another _ -> mempty
  DamagedParty.Candidate -> mempty

-- The turn in progress is read (CR 733.3), as is a window reaching it; a
-- finished turn's log, which no loop of this turn can grow, is not.
turnHistory :: (Monoid r) => Asking r -> WhichTurn.WhichTurn -> HistoryRead.HistoryRead -> r
turnHistory asking which reading = case which of
  WhichTurn.ThisTurn -> history asking reading
  WhichTurn.LastTurn -> mempty
  WhichTurn.SinceOwnLastTurn -> history asking reading
  WhichTurn.TheirLastTurn -> mempty
  WhichTurn.ThisGame -> history asking reading

-- An atom reading the resolution context -- an enclosing target slot's amount,
-- an attach's subject, a baked crew or attachment set. The same answer as a slot
-- read, since a stored row's context is its environment.
contextNames :: Asking r -> r
contextNames = context

-- Whether a Filter might single this object out from one alike in every other
-- respect.
--
-- Two objects equal whole bar the timestamp, projecting alike, named by no
-- other object, relation, stored row or combat assignment, present every atom
-- the same Parun.Engine.Filter.View in all but three respects, so an atom
-- reading none of them answers the same of both, now and after either is
-- chosen:
--
-- - IDENTITY: IsObject names an id outright.
-- - A record kept per object id: the turn's EVENT LOG for the look-back atoms,
--   Links.enteredWith, Links.counteredWith,
--   TurnRegisters.couldAttackThisTurn and Measure.CastOrdinal, answered by
--   Asking's keyed -- and the look-back atoms and the cast ordinal by its
--   history too.
-- - A RESOLUTION CONTEXT: the slot atoms, the slot and amount operands, the
--   attach and search subject atoms, CantPayKeywordCost and
--   AttachedNoLaterThanSource's baked set, answered by slotNames and
--   contextNames.
--
-- No atom reads a timestamp. The source comparisons read the row's source,
-- which Parun.Engine.Interchangeable checks is neither object; the combat atoms
-- read the combat it searches; the attachment atoms read the candidate's own
-- attachedTo, which whole-object Eq compares, or another object's, which
-- namedByAnother searches. A nested Filter is asked of some OTHER object, which
-- may be one of the two, so it is recursed into.
filterNames :: (Monoid r) => Asking r -> Filter.Filter Keyword.Keyword -> r
filterNames asking criterion = case criterion of
  -- CR 609.7a: the targets a cast trigger's spell has are those the rest of the
  -- conjunction describes.
  Filter.And nested ->
    let (targeting, rest) = List.partition isTargetOfCast (foldMap conjuncts nested)
     in foldMap (const (aimed asking (Filter.And rest) <> slotNames asking Binding.Engine.castSpell)) targeting <> foldMap (if Foldable.any isSource rest then ownNames asking else filterNames asking) rest
  -- The operand may read the enclosing amount as well as a slot.
  Filter.Measures measures -> measuresNames asking measures
  Filter.HasCounters _comparison operand kind -> operandNames asking operand <> counterKindNames asking kind
  -- The parity, printed or the source's choice, is the same for every candidate.
  Filter.MeasureParity measure _parity -> measureNames asking measure
  Filter.IsTarget -> slotNames asking Binding.Engine.announcedTargets
  Filter.AmountBound slot -> slotNames asking slot
  Filter.DeclaredThisTurn _ role ->
    keyed asking <> case role of
      DeclaredRole.Attacked {} -> history asking HistoryRead.Attacks
      DeclaredRole.Blocked Nothing -> history asking HistoryRead.Blockers
      DeclaredRole.Blocked (Just partner) -> history asking HistoryRead.BlockPairs <> filterNames asking partner
      DeclaredRole.BlockedBy Nothing -> history asking HistoryRead.Blocks
      DeclaredRole.BlockedBy (Just (_, partner)) -> history asking HistoryRead.BlockPairs <> filterNames asking partner
      DeclaredRole.Enlisted -> history asking HistoryRead.Enlists
  Filter.CouldAttackThisTurn -> keyed asking
  -- A finished turn's log, which no loop of this turn can grow (turnHistory's
  -- reason).
  Filter.AttackedInControllersLastTurn -> keyed asking
  Filter.LeftLibraryThisTurn how -> keyed asking <> case how of LibraryDeparture.Drawn -> mempty; LibraryDeparture.LastDrawn -> mempty; LibraryDeparture.Milled -> history asking HistoryRead.Mills; LibraryDeparture.Surveilled -> history asking HistoryRead.Moves
  Filter.CantPayKeywordCost _ -> contextNames asking
  Filter.ActedOnThisTurn (ActedOn.MkActedOn action actor) -> keyed asking <> history asking (HistoryRead.PairedActs action) <> actorNames asking actor
  Filter.ConvokedSourceThisTurn -> keyed asking <> history asking HistoryRead.Convokes <> history asking HistoryRead.Moves
  Filter.TappedToPaySourceThisTurn _ named -> keyed asking <> history asking HistoryRead.TapsToPay <> foldMap (slotNames asking) named
  Filter.DealtDamageThisTurn _ nested _ _ _window -> keyed asking <> history asking HistoryRead.Damage <> foldMap (filterNames asking) nested
  -- A player's, so not keyed by the candidate.
  Filter.LostLifeThisTurn -> history asking HistoryRead.LifeLosses
  Filter.ActivatedThisTurn -> keyed asking <> history asking HistoryRead.Activations
  Filter.ActedThisTurn action -> keyed asking <> history asking (HistoryRead.PermanentActs action)
  Filter.DealtDamageTo (DealtDamageTo.MkDealtDamageTo party _kind _window dealer) -> keyed asking <> history asking HistoryRead.Damage <> damagedPartyNames asking party <> actorNames asking dealer
  Filter.EnteredThisTurn (EnteredZone.MkEnteredZone to _from _window _under discarded) -> keyed asking <> history asking (if to == Zone.Battlefield then HistoryRead.Entries else HistoryRead.Moves) <> (if discarded then history asking HistoryRead.Discards else mempty)
  Filter.BeforeMove nested -> keyed asking <> history asking HistoryRead.Moves <> filterNames asking nested
  Filter.TappedForManaThisTurn nested -> keyed asking <> history asking HistoryRead.TapsForMana <> filterNames asking nested
  Filter.CountersMovedThisTurn _ kind -> keyed asking <> history asking HistoryRead.CounterMoves <> foldMap (counterKindNames asking) kind
  Filter.BecameSource -> keyed asking <> history asking HistoryRead.Moves
  Filter.LinkedToSource _link -> keyed asking <> sourceLinks asking
  Filter.CounterLinkedToSource moved -> keyed asking <> sourceLinks asking <> counterKindNames asking (case moved of CounterLinked.PutWith kind -> kind; CounterLinked.RemovedWith kind -> kind)
  Filter.IsExiledWithSource _pile -> exilePile asking
  Filter.IsLastExiledWithSource -> exilePile asking <> exileTally asking
  Filter.AttachedNoLaterThanSource -> contextNames asking
  Filter.CanHostSubject -> contextNames asking
  Filter.CanAttachToSubject -> contextNames asking
  Filter.HostOfSubjectHasCardType _cardType -> contextNames asking
  Filter.ControlledByRole PlayerRole.Defending -> defending asking
  Filter.IsHostOfSource -> host asking
  Filter.IsTapped -> status asking
  Filter.DeclaredAttackerThisCombat -> status asking
  Filter.HasAttached nested | isSource nested -> host asking <> filterNames asking nested
  Filter.TargetsMatching nested -> aimed asking nested <> filterNames asking nested
  Filter.TargetsOnlyOne nested -> aimed asking (Filter.And []) <> filterNames asking nested
  Filter.TargetedBy nested -> aimed asking (Filter.And []) <> filterNames asking nested
  Filter.ControllerRelatesToBound _ hop slot -> hoppedNames asking hop slot
  _ ->
    Const.getConst $
      Children.filterChildren
        (Children.descending (Const.Const . filterNames asking))
          { Children.slot = \_arity slot -> Const.Const (slotNames asking slot),
            Children.object = \oid -> Const.Const (names asking (== oid))
          }
        criterion

-- filterNames of one conjunct beside another saying the candidate is the source.
ownNames :: (Monoid r) => Asking r -> Filter.Filter Keyword.Keyword -> r
ownNames asking criterion = case criterion of
  Filter.IsTapped -> ownStatus asking
  Filter.DeclaredAttackerThisCombat -> ownStatus asking
  Filter.Not nested -> ownNames asking nested
  _ -> filterNames asking criterion

activatedAbilityNames :: (Monoid r) => Asking r -> (card -> r) -> (ability -> r) -> ActivatedAbility.ActivatedAbility card ability -> r
activatedAbilityNames asking onCard onAbility x =
  foldMap (foldMap (const (exilePile asking)) . DefinedX.choice) (ActivatedAbility.definedX x)
    <> Const.getConst (Children.activatedAbilityChildren (abilityVisitors asking onCard onAbility (const mempty)) x)

activationProhibitionNames :: (Monoid r) => Asking r -> ActivationProhibition.ActivationProhibition -> r
activationProhibitionNames asking = Const.getConst . Children.activationProhibitionChildren (ruleVisitors asking)

activationRestrictionNames :: (Monoid r) => Asking r -> ActivationRestriction.ActivationRestriction -> r
activationRestrictionNames asking = Const.getConst . Children.activationRestrictionChildren (permissionVisitors asking)

activeReplacementNames :: (Monoid r) => Asking r -> ActiveReplacement.ActiveReplacement -> r
activeReplacementNames asking = Const.getConst . Children.activeReplacementChildren (storedVisitors asking)

affectedNames :: (Monoid r) => Asking r -> Affected.Affected -> r
affectedNames asking =
  Const.getConst
    . Children.affectedChildren
      Children.MkAffectedChildren
        { Children.affectedObjects = \objects -> Const.Const (names asking (\x -> Foldable.elem x objects)),
          Children.affectedFilter = Const.Const . filterNames asking,
          Children.affectedDuration = Const.Const . durationNames asking,
          Children.affectedOrdinal = \(TurnOrdinal.MkTurnOrdinal scope _) -> Const.Const (turnScopeNames asking scope <> history asking HistoryRead.Casts),
          Children.affectedAmount = Const.Const . quantityNames asking
        }

aimedPlayersNames :: (Monoid r) => Asking r -> AimedPlayers.AimedPlayers -> r
aimedPlayersNames asking x = case x of
  AimedPlayers.Scoped _playerScope -> mempty
  AimedPlayers.EachInSlot slotName -> slotNames asking slotName
  AimedPlayers.BoundPlayer _playerId -> mempty

alternativeCostNames :: (Monoid r) => Asking r -> AlternativeCost.AlternativeCost -> r
alternativeCostNames asking = Const.getConst . Children.alternativeCostChildren (abilityVisitors asking (const mempty) (const mempty) (const mempty))

onsetNames :: (Monoid r) => Asking r -> Onset.Onset -> r
onsetNames asking x = case x of
  Onset.Immediately -> mempty
  Onset.FromNextTurnOf playerRef -> foldMap (playerRefNames asking) playerRef
  Onset.FromThatExtraTurn -> mempty
  Onset.FromThatCombatPhase _ -> mempty

asCopyNames :: (Monoid r) => Asking r -> (ability -> r) -> (effect -> r) -> AsCopy.AsCopy ability effect -> r
asCopyNames asking onAbility onEffect copy =
  let own = case AsCopy.among copy of
        CopyDomain.InPile _ -> exilePile asking
        CopyDomain.InZone _ -> mempty
        CopyDomain.InSlot _ -> mempty
        CopyDomain.FlipHalf -> mempty
        CopyDomain.Named _ -> mempty
        CopyDomain.AtRandom _ -> mempty
   in own <> Const.getConst (Children.asCopyChildren (copyVisitors asking onAbility onEffect) copy)

attachRestrictionNames :: (Monoid r) => Asking r -> AttachRestriction.AttachRestriction -> r
attachRestrictionNames asking = Const.getConst . Children.attachRestrictionChildren (ruleVisitors asking)

attackCostNames :: (Monoid r) => Asking r -> AttackCost.AttackCost -> r
attackCostNames asking = Const.getConst . Children.attackCostChildren (ruleVisitors asking)

rulePermissionNames :: (Monoid r) => Asking r -> RulePermission.RulePermission -> r
rulePermissionNames asking = Const.getConst . Children.rulePermissionChildren (ruleVisitors asking)

attackRequirementNames :: (Monoid r) => Asking r -> AttackRequirement.AttackRequirement -> r
attackRequirementNames asking = Const.getConst . Children.attackRequirementChildren (ruleVisitors asking)

attackingPlayersNames :: (Semigroup r) => Asking r -> AttackingPlayers.AttackingPlayers -> r
attackingPlayersNames asking x = case x of
  AttackingPlayers.MkAttackingPlayers _relation attacked -> slotNames asking attacked

bindingNames :: (Monoid r) => Asking r -> Binding.Binding -> r
bindingNames asking x = case x of
  Binding.MkBinding targets _amount _modes copy objects _sticker _votes division perMember _mana _kinds _names -> foldMap (foldMap (recipientNames asking)) targets <> foldMap (projectedCharacteristicsNames asking) copy <> names asking (\oid -> Foldable.any (Foldable.elem oid) objects) <> foldMap (foldMap (recipientNames asking) . Map.keys) division <> foldMap (foldMap (recipientNames asking) . Map.keys) perMember

blockCostNames :: (Monoid r) => Asking r -> BlockCost.BlockCost -> r
blockCostNames asking = Const.getConst . Children.blockCostChildren (ruleVisitors asking)

blockPermissionNames :: (Monoid r) => Asking r -> BlockPermission.BlockPermission -> r
blockPermissionNames asking = Const.getConst . Children.blockPermissionChildren (ruleVisitors asking)

blockRequirementNames :: (Monoid r) => Asking r -> BlockRequirement.BlockRequirement -> r
blockRequirementNames asking = Const.getConst . Children.blockRequirementChildren (ruleVisitors asking)

boundMeasureNames :: (Monoid r) => Asking r -> BoundMeasure.BoundMeasure -> r
boundMeasureNames asking x = case x of
  BoundMeasure.MkBoundMeasure slot measure -> slotNames asking slot <> measureNames asking measure

candidateIdNames :: (Monoid r) => Asking r -> CandidateId.CandidateId -> r
candidateIdNames asking x = case x of
  CandidateId.OfPermanent permanentCandidate -> permanentCandidateNames asking permanentCandidate
  CandidateId.OfFloating floatingCandidate -> floatingCandidateNames asking floatingCandidate

cardNames :: (Monoid r) => Asking r -> Card.Card -> r
cardNames asking = Const.getConst . Children.cardChildren (Const.Const . faceNames asking (cardNames asking))

spendManaAsThoughNames :: (Monoid r) => Asking r -> SpendManaAsThough.SpendManaAsThough -> r
spendManaAsThoughNames asking = Const.getConst . Children.spendManaAsThoughChildren (manaVisitors asking)

castingPermissionNames :: (Monoid r) => Asking r -> CastingPermission.CastingPermission -> r
castingPermissionNames asking = Const.getConst . Children.castingPermissionChildren (permissionVisitors asking)

counterabilityNames :: (Monoid r) => Asking r -> Counterability.Counterability -> r
counterabilityNames asking x = case x of
  Counterability.Counterable -> mempty
  Counterability.CantBeCountered condition -> foldMap (conditionNames asking) condition

castingRestrictionNames :: (Monoid r) => Asking r -> CastingRestriction.CastingRestriction -> r
castingRestrictionNames asking x = case x of
  CastingRestriction.DuringPhase duringPhase -> duringPhaseNames asking duringPhase
  CastingRestriction.AttackedThisStep -> mempty
  CastingRestriction.AfterBlockersDeclared -> mempty
  CastingRestriction.AfterCombat -> history asking HistoryRead.StepBegins
  CastingRestriction.BeforeStep _phase -> history asking HistoryRead.StepBegins
  CastingRestriction.DuringCombatBefore _step -> mempty
  CastingRestriction.DuringTurn turnScope -> turnScopeNames asking turnScope
  CastingRestriction.NotDuringFirstTurns _turns -> mempty
  CastingRestriction.OnlyIf condition -> conditionNames asking condition
  CastingRestriction.OnlyFrom _zone -> mempty
  CastingRestriction.SpendOnlyOnX _confinement -> mempty
  CastingRestriction.SpendOnly _specified -> mempty

characteristicPTNames :: (Monoid r) => Asking r -> CharacteristicPT.CharacteristicPT -> r
characteristicPTNames asking = Const.getConst . Children.characteristicPTChildren (Const.Const . quantityNames asking)

chooserNames :: (Monoid r) => Asking r -> Chooser.Chooser -> r
chooserNames asking x = case x of
  Chooser.TheController -> mempty
  Chooser.EachInScope -> mempty
  Chooser.TheControllerInEach -> mempty
  Chooser.BoundInSlot slotName -> slotNames asking slotName

chosenPermanentsNames :: (Monoid r) => Asking r -> ChosenPermanents.ChosenPermanents -> r
chosenPermanentsNames asking chosen =
  let confined
        | Set.null (ChosenPermanents.ownZones chosen) = chosen {ChosenPermanents.filter = within (ChosenPermanents.zone chosen) (ChosenPermanents.filter chosen)}
        | otherwise = chosen
   in Const.getConst (Children.chosenPermanentsChildren (objectRefVisitors asking) confined)

-- FromAnywhere's read of the zone moves (CR 400.7j) is refLooksBack; the slot
-- it follows names the EARLIER id, which Parun.Engine.Interchangeable.lone
-- searches for.
objectRefVisitors :: (Monoid r) => Asking r -> Children.ObjectRefChildren (Const.Const r)
objectRefVisitors asking =
  Children.MkObjectRefChildren
    { Children.refFilter = Const.Const . filterNames asking,
      Children.refQuantity = Const.Const . quantityNames asking,
      Children.refCondition = Const.Const . conditionNames asking,
      Children.refSlot = Const.Const . slotNames asking,
      Children.refPlayer = Const.Const . playerRefNames asking,
      Children.refZones = Const.Const . zoneScopeNames asking,
      Children.refChooser = Const.Const . chooserNames asking,
      Children.refNested = Const.Const . objectRefNames asking,
      Children.refLooksBack = Const.Const . history asking
    }

combatRestrictionNames :: (Monoid r) => Asking r -> CombatRestriction.CombatRestriction -> r
combatRestrictionNames asking = Const.getConst . Children.combatRestrictionChildren (ruleVisitors asking)

ruleVisitors :: (Monoid r) => Asking r -> Children.RuleChildren (Const.Const r)
ruleVisitors asking =
  Children.MkRuleChildren
    { Children.ruleAffected = Const.Const . affectedNames asking,
      Children.ruleFilter = Const.Const . filterNames asking,
      Children.ruleCondition = Const.Const . conditionNames asking,
      Children.ruleQuantity = Const.Const . quantityNames asking,
      Children.ruleCost = Const.Const . costNames asking,
      Children.ruleCounterKind = Const.Const . counterKindNames asking,
      Children.ruleActivations = Const.Const . activationCriteriaNames asking,
      Children.ruleLooksBack = Const.Const . history asking
    }

-- No condition reads the history itself; those reads sit in its Quantities.
conditionNames :: (Monoid r) => Asking r -> Condition.Condition -> r
conditionNames asking =
  Const.getConst
    . Children.conditionChildren
      Children.MkConditionChildren
        { Children.conditionQuantity = Const.Const . quantityNames asking,
          Children.conditionNested = Const.Const . conditionNames asking,
          Children.conditionTurn = Const.Const . turnScopeNames asking
        }

controllerRelationNames :: (Monoid r) => Asking r -> ControllerRelation.ControllerRelation -> r
controllerRelationNames asking x = case x of
  ControllerRelation.Related _ -> mempty
  ControllerRelation.NamedBySource which -> foldMap (history asking) (Children.sourcePlayerReads which)
  ControllerRelation.InSlot slotName -> slotNames asking slotName
  ControllerRelation.Among _playerId -> mempty
  ControllerRelation.Neighbor _neighbor anchor -> foldMap (slotNames asking) anchor

copyExceptionNames :: (Monoid r) => Asking r -> (ability -> r) -> (count -> Const.Const r count) -> CopyException.CopyException count ability -> Const.Const r (CopyException.CopyException count ability)
copyExceptionNames asking onAbility onCount = Children.copyExceptionChildren onCount (copyVisitors asking onAbility (const mempty))

-- A subtype, a colour and a type line name no object and read no history.
copyVisitors :: (Monoid r) => Asking r -> (ability -> r) -> (effect -> r) -> Children.CopyChildren ability effect (Const.Const r)
copyVisitors asking onAbility onEffect =
  Children.MkCopyChildren
    { Children.copyFilter = Const.Const . filterNames asking,
      Children.copyQuantity = Const.Const . quantityNames asking,
      Children.copyCounterKind = Const.Const . counterKindNames asking,
      Children.copyKeyword = Const.Const . keywordNames asking,
      Children.copySubtype = pure,
      Children.copyColor = pure,
      Children.copyAbility = Const.Const . onAbility,
      Children.copyEffect = Const.Const . onEffect,
      Children.copyCondition = Const.Const . conditionNames asking,
      Children.copyDuration = Const.Const . durationNames asking,
      Children.copySlot = Const.Const . slotNames asking,
      Children.copyPlayer = Const.Const . playerRefNames asking,
      Children.copyModification = Const.Const . modificationNames asking onAbility,
      Children.copyTypeLine = pure,
      Children.copyPower = Const.Const . powerNames asking,
      Children.copyToughness = Const.Const . toughnessNames asking,
      Children.copyListedKeyword = Const.Const . keywordNames asking
    }

costNames :: (Monoid r) => Asking r -> Cost.Cost Keyword.Keyword -> r
costNames asking cost = foldMap (paidManaNames asking) (Cost.components cost) <> Const.getConst (Children.costChildren (costVisitors asking) cost)

costBasisNames :: (Semigroup r) => Asking r -> CostBasis.CostBasis -> r
costBasisNames asking x = case x of
  CostBasis.MkCostBasis slot _reducedBy -> slotNames asking slot

costChoiceNames :: (Monoid r) => Asking r -> CostChoice.CostChoice -> r
costChoiceNames asking x = case x of
  CostChoice.MkCostChoice unwrap -> foldMap (costNames asking) unwrap

optionalCostNames :: (Monoid r) => Asking r -> OptionalCost.OptionalCost -> r
optionalCostNames asking x = case x of
  OptionalCost.MkOptionalCost cost _limit -> costNames asking cost

costComponentNames :: (Monoid r) => Asking r -> CostComponent.CostComponent Keyword.Keyword -> r
costComponentNames asking component = paidManaNames asking component <> Const.getConst (Children.costComponentChildren (costVisitors asking) component)

-- A component's own reference to what the source is attached to, "enchanted
-- creature's mana cost", or to the kind of counter it is paid in by its rules,
-- or the die it rolls.
paidManaNames :: (Monoid r) => Asking r -> CostComponent.CostComponent keyword -> r
paidManaNames asking component = case component of
  CostComponent.PayManaCostOf (ManaCostSource.OfObject Hop.Host) -> host asking
  CostComponent.AddLoyaltyToThis _ -> counter asking CounterKind.Loyalty
  CostComponent.RemoveLoyaltyFromThis _ -> counter asking CounterKind.Loyalty
  CostComponent.Blight _ -> counter asking CounterKind.MinusOneMinusOne
  CostComponent.RollDie _ -> dice asking
  _ -> mempty

costVisitors :: (Monoid r) => Asking r -> Children.CostChildren Keyword.Keyword (Const.Const r)
costVisitors asking =
  Children.MkCostChildren
    { Children.costFilter = Const.Const . filterNames asking,
      Children.costCounterKind = Const.Const . counterKindNames asking,
      Children.costSlot = Const.Const . slotNames asking,
      Children.costPlayer = Const.Const . playerRefNames asking,
      -- A colour or creature type names no object and reads no history.
      Children.costColor = const (Const.Const mempty),
      Children.costSubtype = const (Const.Const mempty),
      Children.costLooksBack = Const.Const . history asking
    }

costReductionNames :: (Monoid r) => Asking r -> CostReduction.CostReduction -> r
costReductionNames asking = Const.getConst . Children.costReductionChildren (abilityVisitors asking (const mempty) (const mempty) (const mempty))

counterKindNames :: (Monoid r) => Asking r -> CounterKind.CounterKind Keyword.Keyword -> r
counterKindNames asking x =
  counter asking x <> case x of
    CounterKind.PlusOnePlusOne -> mempty
    CounterKind.MinusOneMinusOne -> mempty
    CounterKind.Keyword keyword -> keywordNames asking keyword
    CounterKind.Loyalty -> mempty
    CounterKind.Lore -> mempty
    CounterKind.Defense -> mempty
    CounterKind.Time -> mempty
    CounterKind.Fade -> mempty
    CounterKind.Age -> mempty
    CounterKind.Shield -> mempty
    CounterKind.Finality -> mempty
    CounterKind.Stun -> mempty
    CounterKind.Level -> mempty
    CounterKind.Hone -> mempty
    CounterKind.BasePowerToughness _ _ -> mempty
    CounterKind.UnsafePowerToughness _ _ -> mempty
    CounterKind.Named _counterName -> mempty

counterRestrictionNames :: (Monoid r) => Asking r -> CounterRestriction.CounterRestriction -> r
counterRestrictionNames asking = Const.getConst . Children.counterRestrictionChildren (ruleVisitors asking)

counterLimitNames :: (Monoid r) => Asking r -> CounterLimit.CounterLimit -> r
counterLimitNames asking = Const.getConst . Children.counterLimitChildren (ruleVisitors asking)

deckRuleNames :: (Monoid r) => Asking r -> DeckRule.DeckRule -> r
deckRuleNames asking x = case x of
  DeckRule.NoMaximumDeckSize -> mempty
  DeckRule.ReleasedInChosenYear -> mempty
  DeckRule.AnyColorIdentity matching -> filterNames asking matching
  DeckRule.ChosenExtraColor matching -> filterNames asking matching
  DeckRule.MinimumReducedBy _ -> mempty
  DeckRule.MinimumSetTo _ -> mempty
  DeckRule.AnyNumberOf matching -> filterNames asking matching
  DeckRule.NoneMatching matching -> filterNames asking matching
  DeckRule.AlsoCommander also -> filterNames asking (AlsoCommander.matching also)
  DeckRule.CopiesPartner -> mempty

keywordCostRestrictionNames :: (Monoid r) => Asking r -> KeywordCostRestriction.KeywordCostRestriction -> r
keywordCostRestrictionNames asking = Const.getConst . Children.keywordCostRestrictionChildren (ruleVisitors asking)

targetRestrictionNames :: (Monoid r) => Asking r -> TargetRestriction.TargetRestriction Affected.Affected -> r
targetRestrictionNames asking = Const.getConst . Children.targetRestrictionChildren (ruleVisitors asking)

damagePatternNames :: (Monoid r) => Asking r -> DamagePattern.DamagePattern -> r
damagePatternNames asking =
  Const.getConst
    . Children.damagePatternChildren
      Children.MkDamagePatternChildren
        { Children.damageFilter = Const.Const . filterNames asking,
          Children.damageRecipient = Const.Const . recipientNames asking,
          Children.damageObject = \oid -> Const.Const (names asking (== oid)),
          Children.damageSlot = Const.Const . slotNames asking,
          Children.damageWhose = Const.Const . controllerRelationNames asking,
          Children.damageQuantity = Const.Const . quantityNames asking
        }

activeLaterPaymentNames :: (Monoid r) => Asking r -> ActiveLaterPayment.ActiveLaterPayment -> r
activeLaterPaymentNames asking = Const.getConst . Children.activeLaterPaymentChildren (storedVisitors asking)

delayedTriggerNames :: (Monoid r) => Asking r -> DelayedTrigger.DelayedTrigger -> r
delayedTriggerNames asking = Const.getConst . Children.delayedTriggerChildren (storedVisitors asking)

dungeonRoomNames :: (Monoid r) => Asking r -> (card -> r) -> DungeonRoom.DungeonRoom card -> r
dungeonRoomNames asking onCard x = case x of
  DungeonRoom.MkDungeonRoom _name ability _exits -> modalNames asking onCard (grantedAbilityNames asking onCard) ability

durationNames :: (Monoid r) => Asking r -> Duration.Duration -> r
durationNames asking x =
  let own = case x of
        Duration.UntilEvent DurationEvent.SourceExiledCard _ -> exilePile asking
        _ -> mempty
   in own <> Const.getConst (Children.durationChildren (durationVisitors asking) x)

durationEventNames :: (Monoid r) => Asking r -> DurationEvent.DurationEvent -> r
durationEventNames asking x =
  let own = case x of
        DurationEvent.SourceExiledCard -> exilePile asking
        _ -> mempty
   in own <> Const.getConst (Children.durationEventChildren (durationVisitors asking) x)

durationVisitors :: (Monoid r) => Asking r -> Children.DurationChildren (Const.Const r)
durationVisitors asking =
  Children.MkDurationChildren
    { Children.durationPlayer = Const.Const . playerRefNames asking,
      Children.durationCondition = Const.Const . conditionNames asking,
      Children.durationCost = Const.Const . costNames asking,
      Children.durationSlot = Const.Const . slotNames asking,
      Children.durationFilter = Const.Const . filterNames asking,
      Children.durationObject = \oid -> Const.Const (names asking (== oid))
    }

-- Every read of the history or prevention sits in a child, ChooseCastSpell's
-- casts in Children.onLooksBack.
effectNames :: (Monoid r) => Asking r -> (card -> r) -> (ability -> r) -> Effect.Effect card ability -> r
effectNames asking onCard onAbility x =
  let own = case x of
        Effect.ChooseQuality chosen
          | ChosenQuality.ExiledCard _ _ <- ChooseQuality.quality chosen -> exilePile asking
          | ChosenQuality.CardType _ _ _ (CardTypeOffer.SharedIn _ _) <- ChooseQuality.quality chosen -> exilePile asking
        Effect.Fight fight -> hoppedNames asking (Fight.hop fight) (Fight.first fight)
        -- The kind each puts by its rules, its text here naming none.
        Effect.Adapt _ -> counter asking CounterKind.PlusOnePlusOne
        Effect.Amass amass -> counter asking (case Amass.kind amass of AmassKind.Army _ _ -> CounterKind.PlusOnePlusOne; AmassKind.EmpowerJace -> CounterKind.Loyalty)
        Effect.Assimilate _ -> counter asking CounterKind.PlusOnePlusOne
        Effect.Blight _ -> counter asking CounterKind.MinusOneMinusOne
        Effect.Bolster _ -> counter asking CounterKind.PlusOnePlusOne
        Effect.Connive _ -> counter asking CounterKind.PlusOnePlusOne
        Effect.CounterAndMark _ -> counter asking CounterKind.PlusOnePlusOne
        Effect.Earthbend _ -> counter asking CounterKind.PlusOnePlusOne
        Effect.Explore _ -> counter asking CounterKind.PlusOnePlusOne
        Effect.Mentor _ -> counter asking CounterKind.PlusOnePlusOne
        Effect.TimeTravel -> counter asking CounterKind.Time
        Effect.RollDie _ -> dice asking
        Effect.RerollStoredResults _ -> dice asking
        Effect.Rethrow -> dice asking
        Effect.RollToVisit -> dice asking
        Effect.RollPlanarDie -> dice asking
        _ -> mempty
   in own <> effectParts asking onCard onAbility x

-- What the children answer, effectNames' reads of its own aside.
effectParts :: (Monoid r) => Asking r -> (card -> r) -> (ability -> r) -> Effect.Effect card ability -> r
effectParts asking onCard onAbility =
  Const.getConst
    . Children.effectChildren
      Children.MkEffectChildren
        { Children.onFilter = Const.Const . filterNames asking,
          Children.onQuantity = Const.Const . quantityNames asking,
          Children.onEffect = Const.Const . effectNames asking onCard onAbility,
          Children.onObjectRef = Const.Const . objectRefNames asking,
          Children.onPlayer = Const.Const . playerRefNames asking,
          Children.onSlot = Const.Const . slotNames asking,
          Children.onDuration = Const.Const . durationNames asking,
          Children.onCondition = Const.Const . conditionNames asking,
          Children.onCard = Const.Const . onCard,
          Children.onConjured = Const.Const . onCard,
          Children.onMelded = Const.Const . melded asking . onCard,
          Children.onAbility = Const.Const . onAbility,
          Children.onCost = Const.Const . costNames asking,
          Children.onKeyword = Const.Const . keywordNames asking,
          Children.onCounterKind = Const.Const . counterKindNames asking,
          Children.onWhichCounters = Const.Const . whichCountersNames asking,
          Children.onMovedKinds = Const.Const . movedKindsNames asking,
          Children.onRemovalCount = Const.Const . removalCountNames asking,
          Children.onModification = Const.Const . modificationNames asking onAbility,
          Children.onPlayerEffect = Const.Const . playerEffectNames asking,
          Children.onReplacement = Const.Const . replacementEffectNames asking onCard onAbility (effectNames asking onCard onAbility),
          Children.onPayGate = Const.Const . payGateNames asking,
          Children.onEntryRiders = Const.Const . entryRidersNames asking onAbility,
          Children.onPlacement = Const.Const . libraryPlacementNames asking,
          Children.onCopyException = copyExceptionNames asking onAbility,
          Children.onFaceDown = Const.Const . faceDownCharacteristicsNames asking onAbility,
          Children.onManaAddition = Const.Const . manaAdditionNames asking,
          Children.onOnset = Const.Const . onsetNames asking,
          Children.onMoveDuration = Const.Const . moveDurationNames asking,
          Children.onAimedPlayers = Const.Const . aimedPlayersNames asking,
          Children.onChosenPermanents = Const.Const . chosenPermanentsNames asking,
          -- A subtype or colour names no object and reads no history.
          Children.onSubtype = const (Const.Const mempty),
          Children.onColor = const (Const.Const mempty),
          Children.onLooksBack = Const.Const . history asking
        }

entryRestrictionNames :: (Monoid r) => Asking r -> EntryRestriction.EntryRestriction -> r
entryRestrictionNames asking = Const.getConst . Children.entryRestrictionChildren (ruleVisitors asking)

entryRidersNames :: (Monoid r) => Asking r -> (ability -> r) -> EntryRiders.EntryRiders Quantity.Quantity ability -> r
entryRidersNames asking onAbility = Const.getConst . Children.entryRidersChildren (copyVisitors asking onAbility (const mempty))

expiryNames :: (Monoid r) => Asking r -> Expiry.Expiry -> r
expiryNames asking = Const.getConst . Children.expiryChildren (storedVisitors asking)

storedVisitors :: (Monoid r) => Asking r -> Children.StoredChildren (Const.Const r)
storedVisitors asking =
  Children.MkStoredChildren
    { Children.storedReplacement = Const.Const . replacementEffectNames asking (const mempty) (grantedAbilityNames asking (const mempty)) (effectNames asking (const mempty) (grantedAbilityNames asking (const mempty))),
      Children.storedTriggered = Const.Const . triggeredAbilityNames asking (const mempty) (grantedAbilityNames asking (const mempty)),
      Children.storedEffect = Const.Const . effectNames asking (const mempty) (grantedAbilityNames asking (const mempty)),
      Children.storedCost = Const.Const . costNames asking,
      Children.storedCondition = Const.Const . conditionNames asking,
      Children.storedDurationEvent = Const.Const . durationEventNames asking,
      Children.storedBinding = Const.Const . bindingNames asking,
      Children.storedRecipient = Const.Const . recipientNames asking,
      Children.storedCandidate = Const.Const . candidateIdNames asking,
      Children.storedSlot = Const.Const . slotNames asking,
      Children.storedObject = \oid -> Const.Const (names asking (== oid))
    }

eventShapeNames :: (Monoid r) => Asking r -> EventShape.EventShape Keyword.Keyword -> r
eventShapeNames asking x = case x of
  EventShape.MovedBetween _movedBetween -> history asking HistoryRead.Moves
  EventShape.MovedFrom _zone -> history asking HistoryRead.Moves
  EventShape.CardArrivedIn cardArrivedIn -> turnHistory asking (CardArrivedIn.turn cardArrivedIn) HistoryRead.Moves
  EventShape.SpellCast _castWindow -> history asking HistoryRead.Casts
  -- A land is read off the event of its arrival.
  EventShape.Played -> history asking HistoryRead.Casts <> history asking HistoryRead.LandPlays <> history asking HistoryRead.Moves
  EventShape.AttackerDeclared _attackWindow -> history asking HistoryRead.Attacks
  EventShape.CountersMoved -> history asking HistoryRead.CounterMoves
  EventShape.Sacrificed -> history asking HistoryRead.Sacrifices
  EventShape.TappedToPay -> history asking HistoryRead.TapsToPay
  EventShape.PermanentActed action -> history asking (HistoryRead.PermanentActs action)
  EventShape.SourceDealtDamage _sourceDealtDamage -> history asking HistoryRead.Damage
  EventShape.PermanentDealtDamage -> history asking HistoryRead.Damage
  EventShape.Countered _counteringTrigger -> history asking HistoryRead.Counterings
  EventShape.Destroyed _playerRelation -> history asking HistoryRead.Moves

faceNames :: (Monoid r) => Asking r -> (card -> r) -> Face.Face card -> r
faceNames asking onCard =
  Const.getConst
    . Children.faceChildren
      Children.MkFaceChildren
        { Children.facePower = Const.Const . powerNames asking,
          Children.faceToughness = Const.Const . toughnessNames asking,
          Children.faceDeckRule = Const.Const . deckRuleNames asking,
          Children.facePregameExile = Const.Const . filterNames asking . PregameExile.filter,
          Children.faceStartingHandSize = Const.Const . foldMap (conditionNames asking) . StartingHandSize.condition,
          Children.faceKeyword = Const.Const . keywordNames asking,
          Children.faceColor = const (Const.Const mempty),
          Children.faceCharacteristicPT = Const.Const . characteristicPTNames asking,
          Children.faceStatic = Const.Const . staticAbilityNames asking (grantedAbilityNames asking onCard),
          Children.faceModal = Const.Const . modalNames asking onCard (grantedAbilityNames asking onCard),
          Children.faceActivated = Const.Const . activatedAbilityNames asking onCard (grantedAbilityNames asking onCard),
          Children.faceReplacement = Const.Const . printedReplacementNames asking onCard (grantedAbilityNames asking onCard) (effectNames asking onCard (grantedAbilityNames asking onCard)),
          Children.faceTriggered = Const.Const . triggeredAbilityNames asking onCard (grantedAbilityNames asking onCard),
          Children.faceLentKeyword = Const.Const . lentKeywordNames asking,
          Children.faceRoom = Const.Const . dungeonRoomNames asking onCard,
          Children.faceCastingPermission = Const.Const . castingPermissionNames asking,
          Children.faceCastingRestriction = Const.Const . castingRestrictionNames asking,
          Children.faceTargetSlot = Const.Const . targetSlotNames asking,
          Children.faceCounterability = Const.Const . counterabilityNames asking,
          Children.faceCostComponent = Const.Const . costComponentNames asking,
          Children.faceCostChoice = Const.Const . costChoiceNames asking,
          Children.faceCost = Const.Const . costNames asking,
          Children.faceQuantity = Const.Const . quantityNames asking,
          Children.faceAlternativeCost = Const.Const . alternativeCostNames asking,
          Children.faceCostReduction = Const.Const . costReductionNames asking,
          Children.facePlayerStatic = Const.Const . playerStaticAbilityNames asking,
          Children.faceBlockRequirement = Const.Const . blockRequirementNames asking,
          Children.faceBlockPermission = Const.Const . blockPermissionNames asking,
          Children.faceAttackRequirement = Const.Const . attackRequirementNames asking,
          Children.faceCombatRestriction = Const.Const . combatRestrictionNames asking,
          Children.faceObjectRestriction = Const.Const . objectRestrictionNames asking,
          Children.faceUntapRestriction = Const.Const . untapRestrictionNames asking,
          Children.faceKeywordCostRestriction = Const.Const . keywordCostRestrictionNames asking,
          Children.faceTargetRestriction = Const.Const . targetRestrictionNames asking,
          Children.faceRulePermission = Const.Const . rulePermissionNames asking,
          Children.faceAttachRestriction = Const.Const . attachRestrictionNames asking,
          Children.faceEntryRestriction = Const.Const . entryRestrictionNames asking,
          Children.faceCounterRestriction = Const.Const . counterRestrictionNames asking,
          Children.faceActivationProhibition = Const.Const . activationProhibitionNames asking,
          Children.faceAttackCost = Const.Const . attackCostNames asking,
          Children.faceBlockCost = Const.Const . blockCostNames asking,
          Children.faceCounterLimit = Const.Const . counterLimitNames asking,
          Children.faceHandAction = Const.Const . handActionNames asking onCard,
          Children.faceSpecialAction = Const.Const . specialActionNames asking onCard
        }

faceDownCharacteristicsNames :: (Monoid r) => Asking r -> (ability -> r) -> FaceDownCharacteristics.FaceDownCharacteristics ability -> r
faceDownCharacteristicsNames asking onAbility = Const.getConst . Children.faceDownChildren (copyVisitors asking onAbility (const mempty))

floatingCandidateNames :: Asking r -> FloatingCandidate.FloatingCandidate -> r
floatingCandidateNames asking x = case x of
  FloatingCandidate.MkFloatingCandidate source _timestamp -> names asking (== source)

-- A granted ability's slots are its OWN: each read resolves against the
-- bindings of the stack object it becomes or of the object it is granted to,
-- which Parun.Engine.Interchangeable.namedByAnother searches and whole-object
-- Eq compares. So inside one a slot read answers no `context`, whatever the row
-- granting it stores.
grantedAbilityNames :: (Monoid r) => Asking r -> (card -> r) -> GrantedAbility.GrantedAbility card -> r
grantedAbilityNames asking onCard =
  let own = asking {context = mempty}
      onAbility = grantedAbilityNames own onCard
   in Const.getConst . Children.grantedAbilityChildren (abilityVisitors own onCard onAbility (effectNames own onCard onAbility))

-- Card, ability and effect are answered by the functions the caller passes for
-- them. The history reads sit in the children (a trigger's "only once" rider, a
-- restriction's step), so no record answers one itself.
abilityVisitors :: (Monoid r) => Asking r -> (card -> r) -> (ability -> r) -> (effect -> r) -> Children.AbilityChildren card ability effect (Const.Const r)
abilityVisitors asking onCard onAbility onEffect =
  Children.MkAbilityChildren
    { Children.abilityCost = Const.Const . costNames asking,
      Children.abilityQuantity = Const.Const . quantityNames asking,
      Children.abilityModal = Const.Const . modalNames asking onCard onAbility,
      Children.abilityRestriction = Const.Const . activationRestrictionNames asking,
      Children.abilityCondition = Const.Const . conditionNames asking,
      Children.abilityKeyword = Const.Const . keywordNames asking,
      Children.abilityTrigger = Const.Const . triggerConditionNames asking,
      Children.abilityLimit = Const.Const . triggerLimitNames asking,
      Children.abilityAffected = Const.Const . affectedNames asking,
      Children.abilityDuration = Const.Const . durationNames asking,
      Children.abilityModification = Const.Const . modificationNames asking onAbility,
      Children.abilityPlayerEffect = Const.Const . playerEffectNames asking,
      Children.abilityReplacement = Const.Const . replacementEffectNames asking onCard onAbility onEffect,
      Children.abilityFilter = Const.Const . filterNames asking,
      Children.abilityRules = Const.Const . ruleAbilitiesNames asking,
      Children.abilitySpendMana = Const.Const . spendManaAsThoughNames asking,
      Children.abilitySlot = Const.Const . slotNames asking,
      Children.abilityPlayer = Const.Const . playerRefNames asking
    }

handActionNames :: (Monoid r) => Asking r -> (card -> r) -> HandAction.HandAction card -> r
handActionNames asking onCard x = case x of
  HandAction.MkHandAction condition effects -> foldMap (conditionNames asking) condition <> foldMap (effectNames asking onCard (grantedAbilityNames asking onCard)) effects

inZoneNames :: (Monoid r) => Asking r -> InZone.InZone -> r
inZoneNames asking x = case x of
  InZone.MkInZone _zone player -> playerRefNames asking player

-- Its history reads are the events Children.keywordChildren says the engine
-- looks back over to expand or pay it.
keywordNames :: (Monoid r) => Asking r -> Keyword.Keyword -> r
keywordNames asking =
  Const.getConst
    . Children.keywordChildren
      Children.MkKeywordChildren
        { Children.keywordFilter = Const.Const . filterNames asking,
          Children.keywordCost = Const.Const . costNames asking,
          Children.keywordNested = Const.Const . keywordNames asking,
          -- A gift token's creature type names no object and reads no history.
          Children.keywordSubtype = const (Const.Const mempty),
          Children.keywordScope = Const.Const . scopeNames asking,
          Children.keywordCounterKind = Const.Const . counterKindNames asking,
          Children.keywordPlayer = Const.Const . playerRefNames asking,
          Children.keywordLooksBack = Const.Const . history asking
        }

keywordDesignatorNames :: (Monoid r) => Asking r -> KeywordDesignator.KeywordDesignator Keyword.Keyword -> r
keywordDesignatorNames asking x = case x of
  KeywordDesignator.OfFamily _keywordFamily -> mempty
  KeywordDesignator.OfKeyword keyword -> keywordNames asking keyword
  KeywordDesignator.Printed _keywordFamily -> mempty
  KeywordDesignator.OfInstance keyword _ordinal -> keywordNames asking keyword

libraryPlacementNames :: (Monoid r) => Asking r -> LibraryPlacement.LibraryPlacement -> r
libraryPlacementNames asking = Const.getConst . Children.libraryPlacementChildren (countVisitors asking)

manaAdditionNames :: (Monoid r) => Asking r -> ManaAddition.ManaAddition -> r
manaAdditionNames asking = Const.getConst . Children.manaAdditionChildren (manaVisitors asking)

manaRestrictionNames :: (Monoid r) => Asking r -> ManaRestriction.ManaRestriction -> r
manaRestrictionNames asking = Const.getConst . Children.manaRestrictionChildren (manaVisitors asking)

-- Mana's type names no object, and reads no history but the casts an nth-spell
-- restriction counts.
manaVisitors :: (Monoid r) => Asking r -> Children.ManaChildren (Const.Const r)
manaVisitors asking =
  Children.manaLeaves
    { Children.manaCriterion = Const.Const . filterNames asking,
      Children.manaQuantity = Const.Const . quantityNames asking,
      Children.manaPlayer = Const.Const . playerRefNames asking,
      Children.manaSlot = Const.Const . slotNames asking,
      Children.manaDesignator = Const.Const . keywordDesignatorNames asking,
      Children.manaKeyword = Const.Const . keywordNames asking,
      Children.manaDuration = Const.Const . durationNames asking,
      Children.manaLooksBack = Const.Const . history asking
    }

measuresNames :: (Monoid r) => Asking r -> Measures.Measures -> r
measuresNames asking x = case x of
  Measures.MkMeasures measure _comparison operand -> measureNames asking measure <> operandNames asking operand

-- Only CR 601.2i's cast ordinal reads the turn's log, by object id; every
-- other measure reads the object's characteristics or counters.
measureNames :: (Monoid r) => Asking r -> Measure.Measure -> r
measureNames asking x = case x of
  Measure.CastOrdinal -> keyed asking <> history asking HistoryRead.Casts
  Measure.NameWords -> mempty
  Measure.ReleaseCount -> mempty
  Measure.CollectorNumber -> mempty
  Measure.ReleaseYear -> mempty
  Measure.CapitalLetterCount -> mempty
  Measure.NamedAbilityCount -> mempty
  Measure.Power -> mempty
  Measure.Toughness -> mempty
  Measure.TotalPowerAndToughness -> mempty
  Measure.TotalToughnessAndManaValue -> mempty
  Measure.BasePower -> mempty
  Measure.BaseToughness -> mempty
  Measure.PrintedPower -> mempty
  Measure.PrintedToughness -> mempty
  Measure.ManaValue -> mempty
  Measure.ColorCount -> mempty
  Measure.NameCount -> mempty
  Measure.CreatureTypeCount -> mempty
  Measure.CardTypeCount -> mempty
  Measure.Loyalty -> mempty
  Measure.MarkedDamage -> mempty
  Measure.UnlockedDoors -> mempty
  Measure.LockedDoors -> mempty
  Measure.AlphabeticalPlace -> mempty
  Measure.ModesChosen -> mempty
  -- "With a single target", which is that target.
  Measure.TargetCount -> aimed asking (Filter.And [])
  Measure.ActivatedAbilityCount -> mempty
  Measure.TotalKeywordValue _ -> mempty

modalNames :: (Monoid r) => Asking r -> (card -> r) -> (ability -> r) -> Modal.Modal card ability -> r
modalNames asking onCard onAbility = Const.getConst . Children.modalChildren (modalVisitors asking onCard onAbility)

modalVisitors :: (Monoid r) => Asking r -> (card -> r) -> (ability -> r) -> Children.ModalChildren card ability (Const.Const r)
modalVisitors asking onCard onAbility =
  Children.MkModalChildren
    { Children.modalInstead = Const.Const . conditionNames asking,
      Children.modalQuantity = Const.Const . quantityNames asking,
      Children.modalCondition = Const.Const . conditionNames asking,
      Children.modalPlayer = Const.Const . playerRefNames asking,
      Children.modalPayGate = Const.Const . payGateNames asking,
      Children.modalEffect = Const.Const . effectNames asking onCard onAbility,
      Children.modalSlot = Const.Const . slotNames asking,
      Children.modalLoopSlot = Const.Const . slotNames asking,
      Children.modalTargetSlot = Const.Const . targetSlotNames asking
    }

-- A lost ability's name names the objects that acquired it; a subtype or colour
-- names none.
modificationNames :: (Monoid r) => Asking r -> (ability -> r) -> Modification.Modification ability -> r
modificationNames asking onAbility x =
  let own = case x of
        Modification.SetCreatureSubtypesOfLastCardExiledWith _ -> exilePile asking
        Modification.GainKeywordsAmong _ KeywordHolders.EverExiledWithSource _ -> exilePile asking <> exileTally asking
        Modification.AssignCombatDamage amount -> combatDamageAmountNames asking amount
        _ -> mempty
   in own <> modificationParts asking onAbility x

loyaltyMeasureNames :: (Monoid r) => Asking r -> LoyaltyMeasure.LoyaltyMeasure -> r
loyaltyMeasureNames asking x = case x of
  LoyaltyMeasure.Toughness -> mempty
  LoyaltyMeasure.Permanents counted -> filterNames asking (CountedLoyalty.permanents counted)

combatDamageAmountNames :: (Monoid r) => Asking r -> CombatDamageAmount.CombatDamageAmount -> r
combatDamageAmountNames asking x = case x of
  CombatDamageAmount.PowerAsPositive -> mempty
  CombatDamageAmount.EqualTo measure -> measureNames asking measure
  CombatDamageAmount.NoCombatDamage -> mempty

-- What the children answer, modificationNames' reads of its own aside.
modificationParts :: (Monoid r) => Asking r -> (ability -> r) -> Modification.Modification ability -> r
modificationParts asking onAbility =
  Const.getConst
    . Children.modificationChildren
      Children.MkModificationChildren
        { Children.modificationKeyword = Const.Const . keywordNames asking,
          Children.modificationStampedKeyword = Const.Const . keywordNames asking,
          Children.modificationTargetSlot = Const.Const . targetSlotNames asking,
          Children.modificationCastingPermission = Const.Const . castingPermissionNames asking,
          Children.modificationAbility = Const.Const . onAbility,
          Children.modificationFilter = Const.Const . filterNames asking,
          Children.modificationRestriction = Const.Const . activationRestrictionNames asking,
          Children.modificationAbilityName = \name -> Const.Const (names asking (\x -> Binding.Engine.isAcquiredFrom x name)),
          Children.modificationQuantity = Const.Const . quantityNames asking,
          Children.modificationPlayer = Const.Const . playerRefNames asking,
          Children.modificationSlot = Const.Const . slotNames asking,
          Children.modificationLandSubtype = pure,
          Children.modificationCreatureSubtype = pure,
          Children.modificationColors = pure
        }

moveDurationNames :: (Monoid r) => Asking r -> MoveDuration.MoveDuration -> r
moveDurationNames asking x = case x of
  MoveDuration.UntilLeavesTheBattlefield watched -> foldMap (slotNames asking) watched
  MoveDuration.UntilAnOpponentBecomesTheMonarch -> history asking HistoryRead.MonarchChanges
  MoveDuration.UntilAPlayerPlaneswalks _ -> history asking HistoryRead.Planeswalks
  MoveDuration.UntilDieRolled _ -> history asking HistoryRead.Rolls

movedKindsNames :: (Monoid r) => Asking r -> MovedKinds.MovedKinds -> r
movedKindsNames asking = Const.getConst . Children.movedKindsChildren (countVisitors asking)

objectRefNames :: (Monoid r) => Asking r -> ObjectRef.ObjectRef -> r
objectRefNames asking ref =
  let nested = Const.getConst (Children.objectRefChildren (objectRefVisitors asking) ref)
   in case ref of
        ObjectRef.ChosenPermanents chosen -> chosenPermanentsNames asking chosen
        ObjectRef.EachCardInExiledPile pile -> exilePile asking <> (if EachCardInExiledPile.departed pile then exileTally asking else mempty) <> nested
        ObjectRef.HostOfBound bound -> hoppedNames asking Hop.Host (HostOfBound.slot bound) <> nested
        ObjectRef.Specific oids -> foldMap (\oid -> names asking (== oid)) oids
        _ -> nested

operandNames :: (Monoid r) => Asking r -> Operand.Operand -> r
operandNames asking x = case x of
  Operand.Literal _integer -> mempty
  Operand.OfSource measure -> measureNames asking measure
  -- The source's number, the same for every candidate.
  Operand.OfSourceCounters _name -> mempty
  Operand.Own measure -> measureNames asking measure
  Operand.OfBound bound -> boundMeasureNames asking bound
  Operand.AmountInSlot slot -> slotNames asking slot
  Operand.EnclosingAmount -> contextNames asking
  -- The other candidates' numbers: two objects alike in every respect read
  -- each other's, so the answer is the same for both, save a measure read off
  -- the log by id.
  Operand.OfEachOtherCandidate others -> measureNames asking (OtherCandidates.measure others)
  -- A player's number, the same for every candidate.
  Operand.Yours _measure -> mempty
  -- The source's choice, the same for every candidate.
  Operand.ChosenNumber -> mempty
  Operand.ChosenYear -> mempty

payGateNames :: (Monoid r) => Asking r -> PayGate.PayGate -> r
payGateNames asking = Const.getConst . Children.payGateChildren (countVisitors asking)

countVisitors :: (Monoid r) => Asking r -> Children.CountChildren (Const.Const r)
countVisitors asking =
  Children.MkCountChildren
    { Children.countQuantity = Const.Const . quantityNames asking,
      Children.countPlayer = Const.Const . playerRefNames asking,
      Children.countKind = Const.Const . counterKindNames asking,
      Children.countCost = Const.Const . costNames asking,
      Children.countBasis = Const.Const . costBasisNames asking
    }

pendingDamageEffectNames :: (Monoid r) => Asking r -> PendingReplacementEffect.PendingReplacementEffect -> r
pendingDamageEffectNames asking = Const.getConst . Children.pendingReplacementEffectChildren (storedVisitors asking)

pendingEntryEffectNames :: (Monoid r) => Asking r -> PendingEntryEffect.PendingEntryEffect -> r
pendingEntryEffectNames asking = Const.getConst . Children.pendingEntryEffectChildren (storedVisitors asking)

permanentCandidateNames :: (Monoid r) => Asking r -> PermanentCandidate.PermanentCandidate -> r
permanentCandidateNames asking x = case x of
  PermanentCandidate.MkPermanentCandidate source _provenance effect _ordinal textBox -> names asking (== source) <> foldMap (\holder -> names asking (== holder)) textBox <> replacementEffectNames asking (const mempty) (grantedAbilityNames asking (const mempty)) (effectNames asking (const mempty) (grantedAbilityNames asking (const mempty))) effect

activationCriteriaNames :: (Monoid r) => Asking r -> ActivationCriteria.ActivationCriteria Keyword.Keyword -> r
activationCriteriaNames asking x = case x of
  ActivationCriteria.MkActivationCriteria grantedBy _whichKind _whichLoyalty _whichAbility _whichCost _thisAbility -> foldMap (keywordDesignatorNames asking) grantedBy

playerEffectNames :: (Monoid r) => Asking r -> PlayerEffect.PlayerEffect -> r
playerEffectNames asking x =
  let own = case x of
        PlayerEffect.CastFrom grant | PermissionPool.InExiledPile _ <- CastFromZone.pool grant -> exilePile asking
        PlayerEffect.Shows grant | Shows.cards grant == ShownCards.ExiledWithSource -> exilePile asking
        PlayerEffect.ModifyDieRoll modified -> case ModifiedRoll.modifier modified of
          RollModifier.Reroll _ -> dice asking
          RollModifier.Shift _ -> mempty
          RollModifier.Swap _ -> mempty
        _ -> mempty
   in own <> playerEffectParts asking x

-- What the children answer, playerEffectNames' reads of its own aside.
playerEffectParts :: (Monoid r) => Asking r -> PlayerEffect.PlayerEffect -> r
playerEffectParts asking =
  Const.getConst
    . Children.playerEffectChildren
      Children.MkPlayerEffectChildren
        { Children.playerFilter = Const.Const . filterNames asking,
          Children.playerQuantity = Const.Const . quantityNames asking,
          Children.playerCost = Const.Const . costNames asking,
          Children.playerCostComponent = Const.Const . costComponentNames asking,
          -- A colour of mana symbols names no object and reads no history.
          Children.playerColor = const (Const.Const mempty),
          Children.playerDesignator = Const.Const . keywordDesignatorNames asking,
          Children.playerActivations = Const.Const . activationCriteriaNames asking,
          Children.playerZone = Const.Const . inZoneNames asking,
          Children.playerPlayer = Const.Const . playerRefNames asking,
          Children.playerTurn = Const.Const . turnScopeNames asking,
          -- Mana's type names no object and reads no history.
          Children.playerManaFilter = const (Const.Const mempty),
          Children.playerSpending = Const.Const . spendManaAsThoughNames asking,
          Children.playerManaRestriction = Const.Const . manaRestrictionNames asking,
          Children.playerDamage = Const.Const . damagePatternNames asking,
          Children.playerKeyword = Const.Const . keywordNames asking,
          -- A creature type names no object and reads no history.
          Children.playerCreatureSubtype = const (Const.Const mempty),
          Children.playerAttackCost = Const.Const . attackCostNames asking,
          Children.playerBlockCost = Const.Const . blockCostNames asking,
          Children.playerLooksBack = Const.Const . history asking
        }

playerChoiceNames :: (Monoid r) => Asking r -> PlayerChoice.PlayerChoice -> r
playerChoiceNames asking x = case x of
  PlayerChoice.ChosenPlayer _ordinal -> mempty
  PlayerChoice.OtherChosenPlayers slotName -> slotNames asking slotName
  PlayerChoice.Promised _gift instance_ -> keywordInstanceNames asking instance_
  PlayerChoice.SecretChooser -> mempty
  -- The slot is the named ability's, not this environment's.
  PlayerChoice.Targeted _abilityName _slotName -> mempty

keywordInstanceNames :: (Monoid r) => Asking r -> KeywordInstance.KeywordInstance -> r
keywordInstanceNames asking x = case x of
  KeywordInstance.Own _ordinal -> mempty
  KeywordInstance.Granted objectId _timestamp _ordinal -> names asking (== objectId)

playerRefNames :: (Monoid r) => Asking r -> PlayerRef.PlayerRef -> r
playerRefNames asking x = case x of
  PlayerRef.EachPlayerExcept slotName -> slotNames asking slotName
  PlayerRef.EachOpponentExcept slotName -> slotNames asking slotName
  PlayerRef.RelativeToBound _playerRelation slotName -> slotNames asking slotName
  PlayerRef.Relative _playerRelation -> mempty
  PlayerRef.InSlot slotName -> slotNames asking slotName
  PlayerRef.EachInSlot slotName -> slotNames asking slotName
  PlayerRef.Specific _playerId -> mempty
  PlayerRef.Candidate -> mempty
  PlayerRef.HolderOfBound _holder hop slotName -> hoppedNames asking hop slotName
  PlayerRef.HoldersOfBound _holder hop slotNames' -> foldMap (hoppedNames asking hop) slotNames'
  PlayerRef.OwnersOfExiledBy _exiledPile slotName -> exilePile asking <> slotNames asking slotName
  PlayerRef.PlayerHostOfBound slotName -> slotNames asking slotName
  PlayerRef.AttackedByBound during slotName -> slotNames asking slotName <> foldMap (const (history asking HistoryRead.Attacks)) during
  PlayerRef.DefendingPlayerOfBound slotName -> slotNames asking slotName
  PlayerRef.HolderOfObject _holder objectId -> names asking (== objectId)
  PlayerRef.AtGrant inner -> playerRefNames asking inner
  PlayerRef.ChosenPlayerOfBound slotName choice -> slotNames asking slotName <> playerChoiceNames asking choice
  PlayerRef.Attacking attackingPlayers -> attackingPlayersNames asking attackingPlayers
  PlayerRef.Superlative _ -> mempty
  PlayerRef.InRole _ -> mempty
  PlayerRef.Neighbor _neighbor anchor -> foldMap (slotNames asking) anchor
  PlayerRef.LostTheGame -> mempty
  PlayerRef.Together refs -> foldMap (playerRefNames asking) refs

playerStaticAbilityNames :: (Monoid r) => Asking r -> PlayerStaticAbility.PlayerStaticAbility -> r
playerStaticAbilityNames asking x =
  foldMap (history asking) (Children.playerScopeReads (PlayerStaticAbility.scope x))
    <> Const.getConst (Children.playerStaticAbilityChildren (abilityVisitors asking (const mempty) (const mempty) (const mempty)) x)

powerNames :: (Monoid r) => Asking r -> Power.Power -> r
powerNames asking x = case x of
  Power.MkPower unwrap -> quantityNames asking unwrap

preventionNames :: (Monoid r) => Asking r -> Prevention.Prevention -> r
preventionNames asking = Const.getConst . Children.preventionChildren (storedVisitors asking)

printedReplacementNames :: (Monoid r) => Asking r -> (card -> r) -> (ability -> r) -> (effect -> r) -> PrintedReplacement.PrintedReplacement card ability effect -> r
printedReplacementNames asking onCard onAbility onEffect = Const.getConst . Children.printedReplacementChildren (abilityVisitors asking onCard onAbility onEffect)

-- The lender is a name drawn from an object's id (Binding.acquiredFrom), as
-- the lent abilities' own names are, and is read as they are: not at all.
lentKeywordNames :: (Monoid r) => Asking r -> LentKeyword.LentKeyword -> r
lentKeywordNames asking x = case x of
  LentKeyword.MkLentKeyword keyword _instances _lender _triggered restrictions -> keywordNames asking keyword <> foldMap (activationRestrictionNames asking) restrictions

-- CR 201.5a: an ability a copy exception added, the granter its name records
-- included (Parun.Engine.Replacement.boundToGranter): the only trace of the
-- object the ability refers to by slot.
exceptedAbilityNames :: (Monoid r) => Asking r -> GrantedAbility.GrantedAbility Card.Card -> r
exceptedAbilityNames asking ability =
  let name = case ability of
        GrantedAbility.Activated a -> ActivatedAbility.name a
        GrantedAbility.Triggered t -> TriggeredAbility.name t
        _ -> Nothing
   in foldMap (\n -> names asking (\oid -> Binding.Engine.isAcquiredFrom oid n)) name <> grantedAbilityNames asking (const mempty) ability

projectedCharacteristicsNames :: (Monoid r) => Asking r -> ProjectedCharacteristics.ProjectedCharacteristics -> r
projectedCharacteristicsNames asking = projectedCharacteristicsParts asking (const mempty)

-- projectedCharacteristicsNames, given what the text answers for each card it
-- holds, a token's say.
projectedCharacteristicsParts :: (Monoid r) => Asking r -> (Card.Card -> r) -> ProjectedCharacteristics.ProjectedCharacteristics -> r
projectedCharacteristicsParts asking onCard x = case x of
  ProjectedCharacteristics.MkProjectedCharacteristics _names _supertypes keywords _colors _underlyingColors _strippedColors _damageColors _manaCost _manaValue _power _toughness _basePower _baseToughness _printedPower _printedToughness _loyalty _defense _intensity characteristicPT _cardTypes _subtypes _printedSubtypes staticAbilities playerAbilities grantedPlayerAbilities grantedStaticAbilities grantedRuleAbilities storedStaticAbilities storedRuleAbilities specialActions activatedAbilities replacementEffects triggeredAbilities delayedAbilities enchant castingPermissions ruleAbilities _lostAbilities _lostRulesText barredKeywords _barredAbilities lentKeywords _hasFullText _wordChanges textChangedKeywords rewordedKeywords combatDamageAmounts _combatDamageOptions _controllerGrants _goadedBy _tapCounts loyaltyMeasure _loyaltyCount _countersExchanged _lethalDamage _notesExiled _cantBeGoaded (CastingCosts.MkCastingCosts additionalCosts additionalCostChoices _becomesAsPaid optionalCosts alternativeCosts costReductions) castingRestrictions _actsBeforeGame grantedCostReductions _costIncreases _setManaCost grantedAlternativeCosts grantedSpendManaAsThough _halves exceptions mergedDonors prepare alternativeSpell _prototyped spell counterability _copyability _circled _textSymbols _textNumerals _boxNumerals _characteristicColors _countsAsNamedFor _countsAsCreatures _oracleText flipped -> foldMap (keywordNames asking) (Map.keys keywords) <> foldMap (keywordDesignatorNames asking) barredKeywords <> foldMap (lentKeywordNames asking) lentKeywords <> foldMap (characteristicPTNames asking) characteristicPT <> foldMap (staticAbilityNames asking (grantedAbilityNames asking onCard)) staticAbilities <> foldMap (playerStaticAbilityNames asking) playerAbilities <> foldMap (playerStaticAbilityNames asking . snd) grantedPlayerAbilities <> foldMap (staticAbilityNames asking (grantedAbilityNames asking onCard) . snd) grantedStaticAbilities <> ruleAbilitiesNames asking grantedRuleAbilities <> foldMap (staticAbilityNames asking (grantedAbilityNames asking onCard)) storedStaticAbilities <> ruleAbilitiesNames asking storedRuleAbilities <> foldMap (specialActionNames asking onCard) specialActions <> foldMap (activatedAbilityNames asking onCard (grantedAbilityNames asking onCard)) activatedAbilities <> foldMap (printedReplacementNames asking onCard (grantedAbilityNames asking onCard) (effectNames asking onCard (grantedAbilityNames asking onCard))) replacementEffects <> foldMap (triggeredAbilityNames asking onCard (grantedAbilityNames asking onCard)) triggeredAbilities <> foldMap (triggeredAbilityNames asking onCard (grantedAbilityNames asking onCard)) delayedAbilities <> foldMap (targetSlotNames asking) enchant <> foldMap (castingPermissionNames asking) castingPermissions <> ruleAbilitiesNames asking ruleAbilities <> foldMap (keywordNames asking) (Map.keys textChangedKeywords) <> foldMap (foldMap (keywordNames asking) . Map.keys) rewordedKeywords <> foldMap (loyaltyMeasureNames asking) loyaltyMeasure <> foldMap (combatDamageAmountNames asking) combatDamageAmounts <> foldMap (costComponentNames asking) additionalCosts <> foldMap (costChoiceNames asking) additionalCostChoices <> foldMap (optionalCostNames asking) optionalCosts <> foldMap (alternativeCostNames asking) alternativeCosts <> foldMap (costReductionNames asking) costReductions <> foldMap (castingRestrictionNames asking) castingRestrictions <> foldMap (costReductionNames asking) grantedCostReductions <> foldMap (alternativeCostNames asking) grantedAlternativeCosts <> foldMap (spendManaAsThoughNames asking) grantedSpendManaAsThough <> foldMap (Const.getConst . copyExceptionNames asking (exceptedAbilityNames asking) pure) exceptions <> foldMap (projectedCharacteristicsParts asking onCard) mergedDonors <> foldMap (faceNames asking onCard) prepare <> foldMap (faceNames asking onCard) alternativeSpell <> modalNames asking onCard (grantedAbilityNames asking onCard) spell <> counterabilityNames asking counterability <> foldMap (projectedCharacteristicsParts asking onCard) flipped

quantityNames :: (Monoid r) => Asking r -> Quantity.Quantity -> r
quantityNames asking x =
  let own = case x of
        Quantity.WasBlockedThisTurn -> history asking HistoryRead.Blocks
        Quantity.AgainstExiledPile _ -> exilePile asking
        Quantity.AgainstLastCardExiledWith _ -> exilePile asking
        Quantity.Convokers -> history asking HistoryRead.Convokes <> history asking HistoryRead.Moves
        Quantity.AttackersDeclaredThisTurn _ -> history asking HistoryRead.Attacks
        Quantity.AttackersDeclaredThisCombat -> status asking
        Quantity.AttackersInTheirLastTurn _ _ -> history asking HistoryRead.Attacks
        -- Draws and land plays from anywhere read player-keyed tallies naming no
        -- object (TurnRegisters.drawsThisTurn, PastTurn.draws,
        -- GameState.landsPlayed), so no
        -- history; land plays excluding an origin read the log's.
        Quantity.Tallied tally _ -> case tally of
          -- CR 608.2i: a discard tally reads the card off the Moved event
          -- the discard filed.
          TurnTally.CardsDiscarded discards -> turnHistory asking (DiscardTally.turn discards) HistoryRead.Discards <> turnHistory asking (DiscardTally.turn discards) HistoryRead.Moves
          TurnTally.CardsDrawn _ -> mempty
          TurnTally.ActionsDone acts -> history asking (HistoryRead.Acts acts)
          TurnTally.DilemmasFaced -> history asking (HistoryRead.Instructions (Set.singleton InstructedAct.FaceDilemma))
          TurnTally.CrimesCommitted -> history asking HistoryRead.Crimes
          TurnTally.PlanarDieRolls -> history asking HistoryRead.PlanarRolls
          TurnTally.DiceRolled _ -> history asking HistoryRead.Rolls
          TurnTally.AttractionsVisited -> history asking HistoryRead.Rolls
          TurnTally.LandsPlayed excluding
            | Set.null excluding -> mempty
            | otherwise -> history asking HistoryRead.LandPlays
          TurnTally.CountersLost _ -> history asking HistoryRead.CounterMoves
          TurnTally.PermanentsTapped _ -> history asking HistoryRead.Taps
          TurnTally.LifeGains -> history asking HistoryRead.LifeGains
        Quantity.LifeChanged tally -> turnHistory asking (LifeTally.turn tally) (case LifeTally.direction tally of LifeDirection.Gained -> HistoryRead.LifeGains; LifeDirection.Lost -> HistoryRead.LifeLosses)
        Quantity.PlayersDealtDamage tally -> turnHistory asking (DamageTally.turn tally) HistoryRead.Damage
        Quantity.DamageDealtToPlayersThisTurn _ -> history asking HistoryRead.Damage
        Quantity.DamageDealtThisTurn _ -> history asking HistoryRead.Damage
        Quantity.SpellsCast tally -> turnHistory asking (SpellTally.turn tally) HistoryRead.Casts
        Quantity.TimesHappened (TimesHappened.MkTimesHappened happening which) ->
          let read' = turnHistory asking which
           in case happening of
                Happening.BecameTapped -> read' HistoryRead.Taps
                Happening.Attacked -> read' HistoryRead.Attacks
                Happening.Mutated -> read' (HistoryRead.PermanentActs PermanentAction.Mutate)
                Happening.Regenerated -> read' HistoryRead.Regenerations
                Happening.ToAbility AbilityAct.Activated -> read' HistoryRead.Activations
                Happening.ToAbility AbilityAct.Resolved -> read' HistoryRead.Resolutions
                -- Player.commanderCasts, keyed by card identity, names no object.
                Happening.CastFromCommandZone -> mempty
        Quantity.ActivationsThisTurn _ -> history asking HistoryRead.Activations
        -- TurnRegisters.rollsThisTurn, which Parun.Engine.Fragmented.digest
        -- compares, so no history.
        Quantity.RollTotalsThisTurn _ -> mempty
        Quantity.PermanentsDiedThisTurn -> history asking HistoryRead.Deaths
        -- CR 405.1: what puts an object on the stack, a copy made by either.
        Quantity.MostSourcesOnStack -> history asking HistoryRead.Casts <> history asking HistoryRead.AbilityUses
        Quantity.DamagePreventedThisWay -> prevention asking
        Quantity.CardsExiledWithSource -> exilePile asking <> exileTally asking
        Quantity.SpellsCastUsingThisTurn _ -> history asking HistoryRead.Casts
        Quantity.InstructedThisTurn acts -> history asking (HistoryRead.Instructions acts)
        Quantity.Measure measure -> measureNames asking measure
        Quantity.PhasesBegunThisTurn _ -> history asking HistoryRead.StepBegins
        Quantity.EnteredThisTurn -> history asking HistoryRead.Entries
        Quantity.CountersMovedThisTurn _ kind -> history asking HistoryRead.CounterMoves <> foldMap (counterKindNames asking) kind
        Quantity.ObjectCounters kind -> counterKindNames asking kind
        Quantity.AsLastIn _ _ -> keyed asking <> history asking HistoryRead.Moves
        Quantity.PlaneswalkedTo _ -> history asking HistoryRead.Planeswalks
        Quantity.EnteredFrom _ -> history asking HistoryRead.Entries
        Quantity.WasCastFrom _ -> history asking HistoryRead.Entries <> history asking HistoryRead.Casts
        _ -> mempty
      confined = case x of
        Quantity.Count counted@Count.MkCount {Count.scope = Scope.InZone inZone} -> Quantity.Count counted {Count.filter = within (InZone.zone inZone) (Count.filter counted)}
        _ -> x
   in own
        <> Const.getConst
          ( Children.quantityChildren
              (Children.descendingQuantities (Const.Const . quantityNames asking))
                { Children.nest = Const.Const . filterNames asking,
                  Children.keyword = Const.Const . keywordNames asking,
                  Children.slot = \_arity slot -> Const.Const (slotNames asking slot),
                  Children.scope = Const.Const . scopeNames asking,
                  Children.player = Const.Const . playerRefNames asking
                }
              confined
          )

recipientNames :: (Monoid r) => Asking r -> Recipient.Recipient -> r
recipientNames asking x = case x of
  Recipient.ToCreature objectId -> names asking (== objectId)
  Recipient.ToPlaneswalker objectId -> names asking (== objectId)
  Recipient.ToBattle objectId -> names asking (== objectId)
  Recipient.ToPlayer _playerId -> mempty
  Recipient.ToObject objectId -> names asking (== objectId)
  Recipient.ToPile _pile -> mempty
  Recipient.ToTracker _tracker -> mempty

removalCountNames :: (Monoid r) => Asking r -> RemovalCount.RemovalCount -> r
removalCountNames asking = Const.getConst . Children.removalCountChildren (countVisitors asking)

-- The history reads sit in the children (a draw-step exception, bloodthirst).
replacementEffectNames :: (Monoid r) => Asking r -> (card -> r) -> (ability -> r) -> (effect -> r) -> ReplacementEffect.ReplacementEffect card ability effect -> r
replacementEffectNames asking onCard onAbility onEffect replacement =
  entryCounters asking replacement <> addedRolls asking replacement <> Const.getConst (replacementParts asking onCard onAbility onEffect replacement)

-- The dice a replacement has rolled beside the instruction's (CR 706.6), or in
-- place of a coin. A coin flipped in place of a die is no roll.
addedRolls :: (Monoid r) => Asking r -> ReplacementEffect.ReplacementEffect card ability effect -> r
addedRolls asking replacement = case replacement of
  ReplacementEffect.DieRollR (DieRollR.MkDieRollR _ rewrite) -> case rewrite of
    DieRollRewrite.ExtraIgnoring _ -> dice asking
    DieRollRewrite.EachTwice -> dice asking
    DieRollRewrite.FlipCoinInstead -> mempty
  ReplacementEffect.InstructionR replaced | InstructionR.rewrite replaced == InstructionRewrite.RollD20Instead -> dice asking
  _ -> mempty

-- The kinds of counter an entry puts on by its keyword's rules.
entryCounters :: (Monoid r) => Asking r -> ReplacementEffect.ReplacementEffect card ability effect -> r
entryCounters asking replacement =
  let put rewrite = case rewrite of
        EntryRewrite.Riot -> counter asking CounterKind.PlusOnePlusOne
        EntryRewrite.ReadAhead -> counter asking CounterKind.Lore
        EntryRewrite.Unleash -> counter asking CounterKind.PlusOnePlusOne
        EntryRewrite.Sunburst -> counter asking CounterKind.PlusOnePlusOne <> counter asking (CounterKind.Named Keyword.Engine.chargeCounter)
        EntryRewrite.ModularSunburst -> counter asking CounterKind.PlusOnePlusOne
        EntryRewrite.Bloodthirst _ -> counter asking CounterKind.PlusOnePlusOne
        EntryRewrite.RevealAnyNumber _ -> counter asking CounterKind.PlusOnePlusOne
        EntryRewrite.Tribute _ -> counter asking CounterKind.PlusOnePlusOne
        EntryRewrite.Compleated _ -> counter asking CounterKind.Loyalty
        EntryRewrite.InOrder _ rewrites -> foldMap put rewrites
        _ -> mempty
   in case replacement of
        ReplacementEffect.EntryR (EntryR.MkEntryR _ rewrite) -> put rewrite
        _ -> mempty

replacementParts :: (Monoid r) => Asking r -> (card -> r) -> (ability -> r) -> (effect -> r) -> ReplacementEffect.ReplacementEffect card ability effect -> Const.Const r (ReplacementEffect.ReplacementEffect card ability effect)
replacementParts asking onCard onAbility onEffect =
  Children.replacementEffectChildren
    Children.MkReplacementChildren
      { Children.replacementFilter = Const.Const . filterNames asking,
        Children.replacementQuantity = Const.Const . quantityNames asking,
        Children.replacementEffect = Const.Const . onEffect,
        Children.replacementAbility = Const.Const . onAbility,
        Children.replacementCard = Const.Const . onCard,
        Children.replacementKeyword = Const.Const . keywordNames asking,
        -- A subtype or colour names no object and reads no history.
        Children.replacementSubtype = const (Const.Const mempty),
        Children.replacementColor = const (Const.Const mempty),
        Children.replacementCounterKind = Const.Const . counterKindNames asking,
        Children.replacementProcedureCost = Const.Const . costNames asking,
        Children.replacementWhose = Const.Const . controllerRelationNames asking,
        Children.replacementRecipient = Const.Const . recipientNames asking,
        Children.replacementDamage = Const.Const . damagePatternNames asking,
        Children.replacementCounters = Const.Const . withCountersNames asking,
        Children.replacementCopy = Const.Const . asCopyNames asking onAbility onEffect,
        Children.replacementLooksBack = Const.Const . history asking,
        Children.replacementCondition = Const.Const . conditionNames asking
      }

ruleAbilitiesNames :: (Monoid r) => Asking r -> RuleAbilities.RuleAbilities -> r
ruleAbilitiesNames asking = Const.getConst . Children.ruleAbilitiesChildren (ruleVisitors asking)

objectRestrictionNames :: (Monoid r) => Asking r -> ObjectRestriction.ObjectRestriction -> r
objectRestrictionNames asking = Const.getConst . Children.objectRestrictionChildren (ruleVisitors asking)

scopeNames :: (Monoid r) => Asking r -> Scope.Scope Keyword.Keyword -> r
scopeNames asking x = case x of
  Scope.InZone inZone -> inZoneNames asking inZone
  Scope.InHistory eventShape -> eventShapeNames asking eventShape
  Scope.OverPlayers playerRef -> playerRefNames asking playerRef
  Scope.OverBound _ slotName -> slotNames asking slotName
  Scope.InPosition _position inZone -> inZoneNames asking inZone
  Scope.AsTurnBegan inZone -> inZoneNames asking inZone
  Scope.Anywhere -> mempty

specialActionNames :: (Monoid r) => Asking r -> (card -> r) -> SpecialAction.SpecialAction (Effect.Effect card (GrantedAbility.GrantedAbility card)) -> r
specialActionNames asking onCard x = case x of
  SpecialAction.DiscardThisAnyTime -> mempty
  SpecialAction.IgnoreThisUntilEndOfTurn _abilityName cost -> costNames asking cost
  SpecialAction.Perform (Performance.MkPerformance restrictions cost effects) ->
    foldMap (activationRestrictionNames asking) restrictions
      <> costNames asking cost
      <> foldMap (effectNames asking onCard (grantedAbilityNames asking onCard)) effects

turnScopeNames :: (Monoid r) => Asking r -> TurnScope.TurnScope -> r
turnScopeNames asking x = case x of
  TurnScope.PlayersTurn playerRef -> playerRefNames asking playerRef
  TurnScope.FirstTurnOfGame -> mempty

duringPhaseNames :: (Monoid r) => Asking r -> DuringPhase.DuringPhase -> r
duringPhaseNames asking x = case x of
  DuringPhase.MkDuringPhase _window scope -> turnScopeNames asking scope

staticAbilityNames :: (Monoid r) => Asking r -> (ability -> r) -> StaticAbility.StaticAbility ability -> r
staticAbilityNames asking onAbility = Const.getConst . Children.staticAbilityChildren (abilityVisitors asking (const mempty) onAbility (const mempty))

targetSlotNames :: (Monoid r) => Asking r -> TargetSlot.TargetSlot -> r
targetSlotNames asking = Const.getConst . Children.targetSlotChildren (permissionVisitors asking)

-- "Before this step"'s read of when steps began is permissionLooksBack; a
-- printed colour of mana names nothing.
permissionVisitors :: (Monoid r) => Asking r -> Children.PermissionChildren (Const.Const r)
permissionVisitors asking =
  Children.MkPermissionChildren
    { Children.permissionFilter = Const.Const . filterNames asking,
      Children.permissionQuantity = Const.Const . quantityNames asking,
      Children.permissionPlayer = Const.Const . playerRefNames asking,
      Children.permissionZones = Const.Const . zoneScopeNames asking,
      Children.permissionSlot = Const.Const . slotNames asking,
      Children.permissionCondition = Const.Const . conditionNames asking,
      Children.permissionCost = Const.Const . costComponentNames asking,
      Children.permissionTurn = Const.Const . turnScopeNames asking,
      Children.permissionMana = const (Const.Const mempty),
      Children.permissionConfinement = const (Const.Const mempty),
      Children.permissionLooksBack = Const.Const . history asking
    }

toughnessNames :: (Monoid r) => Asking r -> Toughness.Toughness -> r
toughnessNames asking x = case x of
  Toughness.MkToughness unwrap -> quantityNames asking unwrap

-- The one condition answering itself reads what its source's prevention stopped
-- (CR 615.13); the history reads sit in the children (an ordinal, a frequency, a
-- turn scope's player).
triggerConditionNames :: (Monoid r) => Asking r -> TriggerCondition.TriggerCondition -> r
triggerConditionNames asking x = case x of
  TriggerCondition.SelfPreventsDamage filter_ -> prevention asking <> filterNames asking filter_
  -- CR 301.5a's "equipped creature", in no Filter. A Leaves or TappedForMana
  -- trigger's Attached is the permanent its event binds
  -- (Parun.Engine.Event.Binding.eventBindings).
  TriggerCondition.AttachedCreatureMentors -> host asking
  _ ->
    Const.getConst
      ( Children.triggerConditionChildren
          Children.MkTriggerChildren
            { Children.triggerFilter = Const.Const . filterNames asking,
              Children.triggerNested = Const.Const . triggerConditionNames asking,
              Children.triggerState = Const.Const . conditionNames asking,
              Children.triggerSlot = Const.Const . slotNames asking,
              Children.triggerTurn = Const.Const . turnScopeNames asking,
              Children.triggerOrdinal = \events _ -> Const.Const (history asking events),
              Children.triggerFrequency = \events -> Const.Const . triggerFrequencyNames asking events,
              Children.triggerCounters = Const.Const . whichCountersNames asking,
              -- A colour of mana names no object and reads no history.
              Children.triggerMana = const (Const.Const mempty),
              Children.triggerPlayer = Const.Const . playerRefNames asking,
              Children.triggerDesignator = Const.Const . keywordDesignatorNames asking
            }
          x
      )

-- The look-back a first-time-each-turn trigger makes, over the events its
-- condition names.
triggerFrequencyNames :: (Monoid r) => Asking r -> HistoryRead.HistoryRead -> TriggerFrequency.TriggerFrequency -> r
triggerFrequencyNames asking events x = case x of
  TriggerFrequency.EveryTime -> mempty
  TriggerFrequency.FirstTimeEachTurn -> history asking events

triggerLimitNames :: (Monoid r) => Asking r -> TriggerLimit.TriggerLimit -> r
triggerLimitNames asking x = case x of
  TriggerLimit.Unlimited -> mempty
  TriggerLimit.PerTurn (SpentOn.Triggering _) -> history asking HistoryRead.Triggers
  -- TurnRegisters.instructionsTakenThisTurn, which Parun.Engine.Fragmented.digest keeps.
  TriggerLimit.PerTurn (SpentOn.TakingInstruction _) -> mempty
  -- History.triggeredThisGame, which Parun.Engine.Fragmented.digest keeps.
  TriggerLimit.OncePerGame -> mempty
  TriggerLimit.SharedByBearers -> mempty

triggeredAbilityNames :: (Monoid r) => Asking r -> (card -> r) -> (ability -> r) -> TriggeredAbility.TriggeredAbility card ability -> r
triggeredAbilityNames asking onCard onAbility = Const.getConst . Children.triggeredAbilityChildren (abilityVisitors asking onCard onAbility (const mempty))

untapRestrictionNames :: (Monoid r) => Asking r -> UntapRestriction.UntapRestriction -> r
untapRestrictionNames asking = Const.getConst . Children.untapRestrictionChildren (ruleVisitors asking)

whichCountersNames :: (Monoid r) => Asking r -> WhichCounters.WhichCounters Keyword.Keyword -> r
whichCountersNames asking x = case x of
  WhichCounters.OfKind counterKind -> counterKindNames asking counterKind
  WhichCounters.OfAnyKind -> mempty

withCountersNames :: (Monoid r) => Asking r -> WithCounters.WithCounters -> r
withCountersNames asking = Const.getConst . Children.withCountersChildren (copyVisitors asking (const mempty) (const mempty))

zoneScopeNames :: (Monoid r) => Asking r -> ZoneScope.ZoneScope -> r
zoneScopeNames asking x = case x of
  ZoneScope.Scoped _playerScope -> mempty
  ZoneScope.InSlot slotName -> slotNames asking slotName
  ZoneScope.ControllerOfBound slotName blocker -> slotNames asking slotName <> foldMap (slotNames asking) blocker
  ZoneScope.BoundPlayer _playerId -> mempty
