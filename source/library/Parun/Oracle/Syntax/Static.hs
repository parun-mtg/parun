{-# LANGUAGE Safe #-}

-- Static abilities (CR 113.3d): "Creatures you control get +1/+1.",
-- "Enchanted creature can't block.", "~ enters tapped.", "You have no maximum
-- hand size."
module Parun.Oracle.Syntax.Static where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Keyword as Oracle.Keyword
import qualified Parun.Oracle.Normalise as Normalise
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Becoming as Becoming
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Conjuring as Conjuring
import qualified Parun.Oracle.Syntax.Copying as Copying
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Exiled as Exiled
import qualified Parun.Oracle.Syntax.Forbidding as Forbidding
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.Picking as Picking
import qualified Parun.Oracle.Syntax.Pricing as Pricing
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.ActOnPermanents as ActOnPermanents
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.ActivationProhibition as ActivationProhibition
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.AgainstLastCardExiledWith as AgainstLastCardExiledWith
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.AloneUnless as AloneUnless
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.AttachRestriction as AttachRestriction
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.AttackCostScope as AttackCostScope
import qualified Parun.Types.AttackLimitScope as AttackLimitScope
import qualified Parun.Types.AttackLimitUnless as AttackLimitUnless
import qualified Parun.Types.AttackRequirement as AttackRequirement
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.Audience as Audience
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.BlockPermission as BlockPermission
import qualified Parun.Types.BlockRequirement as BlockRequirement
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.CantAttackPlayer as CantAttackPlayer
import qualified Parun.Types.CantBeBlockedBy as CantBeBlockedBy
import qualified Parun.Types.CantBlockCreatures as CantBlockCreatures
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardAbilities as CardAbilities
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CardTypeOffer as CardTypeOffer
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOfCounters as ChoiceOfCounters
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorlessOption as ColorlessOption
import qualified Parun.Types.CombatDamageAmount as CombatDamageAmount
import qualified Parun.Types.CombatDamageObligation as CombatDamageObligation
import qualified Parun.Types.CombatDamageOption as CombatDamageOption
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.CompanyCount as CompanyCount
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyClause as CopyClause
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.CounterRestriction as CounterRestriction
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DrawPlace as DrawPlace
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntersWith as EntersWith
import qualified Parun.Types.EntryAct as EntryAct
import qualified Parun.Types.EntryExtent as EntryExtent
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.EntryPrice as EntryPrice
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.ExiledToGraveyard as ExiledToGraveyard
import qualified Parun.Types.ExtraVotes as ExtraVotes
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GameOutcome as GameOutcome
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HeldShare as HeldShare
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCostPart as KeywordCostPart
import qualified Parun.Types.KeywordCostRestriction as KeywordCostRestriction
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordHolders as KeywordHolders
import qualified Parun.Types.LandAllowance as LandAllowance
import qualified Parun.Types.LentCards as LentCards
import qualified Parun.Types.LimitUnless as LimitUnless
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.LoyaltyClause as LoyaltyClause
import qualified Parun.Types.LoyaltyGrant as LoyaltyGrant
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifiedRoll as ModifiedRoll
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.NameSource as NameSource
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.ObjectRestriction as ObjectRestriction
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OrTapped as OrTapped
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PerCreature as PerCreature
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.QualitiesHeld as QualitiesHeld
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.RequiredBlockers as RequiredBlockers
import qualified Parun.Types.RequiredDefender as RequiredDefender
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.RestrictedAction as RestrictedAction
import qualified Parun.Types.RollModifier as RollModifier
import qualified Parun.Types.RollShift as RollShift
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.RulePermission as RulePermission
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.SacrificeCause as SacrificeCause
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.ShownCards as ShownCards
import qualified Parun.Types.Shows as Shows
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeChoice as SubtypeChoice
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapCount as TapCount
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.TargetStance as TargetStance
import qualified Parun.Types.Times as Times
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.UntapHold as UntapHold
import qualified Parun.Types.UntapRestriction as UntapRestriction
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Modification = Modification.Modification Ability

type Replacement = PrintedReplacement.PrintedReplacement Card.Card Ability Effect

-- | What one sentence says of the permanents it is about: how they change, and
-- the rules it lays down for them.
data Statics = MkStatics
  { changes :: [StaticAbility.StaticAbility Ability],
    rules :: RuleAbilities.RuleAbilities
  }
  deriving (Eq, Ord, Show)

instance Semigroup Statics where
  a <> b = MkStatics {changes = changes a <> changes b, rules = rules a <> rules b}

instance Monoid Statics where
  mempty = MkStatics {changes = [], rules = mempty}

-- | A face without what the statics say, where it says all of that.
without :: Statics -> Face.Face Card.Card -> Maybe (Face.Face Card.Card)
without s face =
  let whole = Face.ruleAbilities face
      said = rules s
      less :: (Eq a) => [a] -> [a] -> Maybe [a]
      less some every = let left = every List.\\ some in Monad.guard (Foldable.length left + Foldable.length some == Foldable.length every) *> Just left
   in do
        statics' <- less (changes s) (Face.staticAbilities face)
        combat <- less (RuleAbilities.combatRestrictions said) (RuleAbilities.combatRestrictions whole)
        attacks <- less (RuleAbilities.attackRequirements said) (RuleAbilities.attackRequirements whole)
        blocks <- less (RuleAbilities.blockRequirements said) (RuleAbilities.blockRequirements whole)
        more <- less (RuleAbilities.blockPermissions said) (RuleAbilities.blockPermissions whole)
        waived <- less (RuleAbilities.rulePermissions said) (RuleAbilities.rulePermissions whole)
        untaps <- less (RuleAbilities.untapRestrictions said) (RuleAbilities.untapRestrictions whole)
        barred <- less (RuleAbilities.activationProhibitions said) (RuleAbilities.activationProhibitions whole)
        taxes <- less (RuleAbilities.attackCosts said) (RuleAbilities.attackCosts whole)
        tolls <- less (RuleAbilities.blockCosts said) (RuleAbilities.blockCosts whole)
        targets <- less (RuleAbilities.targetRestrictions said) (RuleAbilities.targetRestrictions whole)
        objects <- less (RuleAbilities.objectRestrictions said) (RuleAbilities.objectRestrictions whole)
        attachments <- less (RuleAbilities.attachRestrictions said) (RuleAbilities.attachRestrictions whole)
        counters <- less (RuleAbilities.counterRestrictions said) (RuleAbilities.counterRestrictions whole)
        payments <- less (RuleAbilities.keywordCostRestrictions said) (RuleAbilities.keywordCostRestrictions whole)
        Just (Face.withRuleAbilities whole {RuleAbilities.targetRestrictions = targets, RuleAbilities.objectRestrictions = objects, RuleAbilities.attachRestrictions = attachments, RuleAbilities.counterRestrictions = counters, RuleAbilities.keywordCostRestrictions = payments, RuleAbilities.attackCosts = taxes, RuleAbilities.blockCosts = tolls, RuleAbilities.combatRestrictions = combat, RuleAbilities.attackRequirements = attacks, RuleAbilities.blockRequirements = blocks, RuleAbilities.blockPermissions = more, RuleAbilities.rulePermissions = waived, RuleAbilities.untapRestrictions = untaps, RuleAbilities.activationProhibitions = barred} face {Face.staticAbilities = statics'})

-- | A rule on attacking, blocking, untapping or the like, before the permanents it
-- binds (CR 508.1c, CR 508.1d, CR 509.1b, CR 509.1c, CR 502.3).
data Rule
  = CantAttack
  | CantBlock
  | -- | It can't attack those players, nor what of theirs these are (CR 508.1b).
    CantAttackPlayers PlayerScope.PlayerScope (Set.Set AttackTargetKind.AttackTargetKind)
  | -- | Unless so many others of what these are, or of any, attack too (CR 506.5).
    CantAttackAlone (Maybe Noun.Conjunct) Natural.Natural
  | -- | The same of blocking (CR 506.5).
    CantBlockAlone (Maybe Noun.Conjunct) Natural.Natural
  | -- | The creatures that can't block it, every one for no conjuncts, and which
    -- of the two a comparison among them is with.
    CantBeBlocked PairwiseFrame.PairwiseFrame Noun.Conjunct
  | -- | The creatures it can't block.
    CantBlockThese Noun.Conjunct
  | -- | At most, or at least, so many creatures block it if any does.
    BlockedByOnly Comparison.Comparison Integer
  | -- | It attacks each combat if able.
    MustAttack
  | -- | It blocks each combat if able.
    MustBlock
  | -- | It must be blocked if able, by one of these or any, and by so many.
    MustBeBlocked (Maybe Noun.Conjunct) RequiredBlockers.RequiredBlockers
  | -- | All creatures able to block it do so, or all of these.
    Lures (Maybe Affected.Affected)
  | -- | It can block so many more creatures each combat, or any number (CR
    -- 509.1a).
    BlocksMore (Maybe Quantity.Quantity)
  | -- | It attacks or blocks as though that rule weren't there (CR 609.4), where
    -- it attacks these or anyone.
    Waived RuleWaiver.RuleWaiver (Maybe AimedAt.AimedAt)
  | -- | It doesn't untap during its controller's untap step.
    StaysTapped Stepping
  | -- | Its activated abilities can't be activated, or those of that kind (CR
    -- 602.5).
    CantActivate (Maybe AbilityKind.AbilityKind)
  | -- | It can't be the target of those of what these are (CR 101.2).
    CantBeTargeted (Set.Set StackObjectKind.StackObjectKind) Noun.Conjunct
  | -- | It can't be sacrificed, or the like (CR 101.2).
    Restricted RestrictedAction.RestrictedAction
  | -- | It can't be enchanted or equipped by what these are (CR 101.2).
    CantBeAttached Noun.Conjunct
  | -- | It can't have counters of that kind, or any, put on it (CR 122.6).
    CantHaveCounters (Maybe (CounterKind.CounterKind Keyword.Keyword))
  | -- | It can't pay that keyword's cost (CR 702.122d).
    CantPay KeywordCostPart.KeywordCostPart
  deriving (Eq, Show)

-- | Whose untap step the words say it is.
data Stepping
  = -- | "Your untap step", of what you control.
    Yours
  | -- | "Its controller's untap step".
    Controllers
  | -- | At all: it can't become untapped (CR 701.26b).
    Always
  deriving (Eq, Show)

-- | When what a sentence says holds.
data Gate
  = -- | "As long as", of a condition anything may have.
    While Condition.Type.Condition
  | -- | "If", or a condition only a rule on attacking or blocking has.
    If Condition.Type.Condition
  | -- | "Unless", likewise.
    Unless Condition.Type.Condition
  deriving (Eq, Show)

-- | The condition under which a gated sentence holds, and the one under which it
-- doesn't, where it has one.
holding, lifting :: Gate -> Maybe Condition.Type.Condition
holding gate = case gate of
  While c -> Just c
  If c -> Just c
  Unless c -> Trigger.unless c
lifting gate = case gate of
  While c -> Trigger.unless c
  If c -> Trigger.unless c
  Unless c -> Just c

-- | A rule on those permanents, gated so. One on what can't attack or block
-- holds the condition that lifts it, and any other the one it holds under.
ruling :: Affected.Affected -> Maybe Gate -> Rule -> Maybe Statics
ruling who gate rule =
  let forbidding r = fmap (\c -> laid mempty {RuleAbilities.combatRestrictions = [r c]}) (traverse lifting gate)
      requiring r = fmap (laid . r) (traverse holding gate)
      laid r = mempty {rules = r}
      gated c = AffectedUnless.MkAffectedUnless {AffectedUnless.affected = who, AffectedUnless.unless = c, AffectedUnless.name = Nothing, AffectedUnless.amount = Nothing}
      accompanied f n c = AloneUnless.MkAloneUnless {AloneUnless.affected = who, AloneUnless.alongside = f, AloneUnless.others = CompanyCount.AtLeastOthers n, AloneUnless.unless = c, AloneUnless.name = Nothing}
      blocking on from arity = blockingBy on from arity (RequiredBlockers.AtLeast 1)
      blockingBy on from arity many c = mempty {RuleAbilities.blockRequirements = [BlockRequirement.MkBlockRequirement {BlockRequirement.subject = from, BlockRequirement.attacker = on, BlockRequirement.while = c, BlockRequirement.arity = arity, BlockRequirement.blockers = many}]}
   in case rule of
        CantAttack -> forbidding (CombatRestriction.CantAttack . gated)
        CantBlock -> forbidding (CombatRestriction.CantBlock . gated)
        CantAttackPlayers whom kinds -> forbidding (\c -> CombatRestriction.CantAttackPlayer CantAttackPlayer.MkCantAttackPlayer {CantAttackPlayer.affected = who, CantAttackPlayer.defenders = whom, CantAttackPlayer.kinds = kinds, CantAttackPlayer.unless = c, CantAttackPlayer.name = Nothing})
        CantAttackAlone f n -> forbidding (CombatRestriction.CantAttackAlone . accompanied f n)
        CantBlockAlone f n -> forbidding (CombatRestriction.CantBlockAlone . accompanied f n)
        CantBeBlocked frame f -> forbidding (\c -> CombatRestriction.CantBeBlockedBy CantBeBlockedBy.MkCantBeBlockedBy {CantBeBlockedBy.affected = who, CantBeBlockedBy.blockers = f, CantBeBlockedBy.frame = frame, CantBeBlockedBy.unless = c, CantBeBlockedBy.name = Nothing, CantBeBlockedBy.amount = Nothing})
        CantBlockThese f -> forbidding (\c -> CombatRestriction.CantBlockCreatures CantBlockCreatures.MkCantBlockCreatures {CantBlockCreatures.affected = who, CantBlockCreatures.attackers = f, CantBlockCreatures.unless = c, CantBlockCreatures.name = Nothing})
        BlockedByOnly comparison n -> forbidding (\c -> CombatRestriction.CantBlockMoreThan LimitUnless.MkLimitUnless {LimitUnless.limit = Quantity.Literal n, LimitUnless.comparison = comparison, LimitUnless.attackers = Just who, LimitUnless.counting = Nothing, LimitUnless.unless = c})
        MustAttack -> requiring (\c -> mempty {RuleAbilities.attackRequirements = [AttackRequirement.MkAttackRequirement {AttackRequirement.subject = who, AttackRequirement.object = Nothing, AttackRequirement.while = c, AttackRequirement.ifAttacking = Nothing, AttackRequirement.ifAttackingAmong = CandidateScope.SameController, AttackRequirement.arity = RequirementArity.EachSubject}]})
        MustBlock -> requiring (blocking Nothing (Just who) RequirementArity.EachSubject)
        MustBeBlocked f many -> requiring (blockingBy (Just who) (fmap Affected.Matching f) RequirementArity.AnySubject many)
        Lures from -> requiring (blocking (Just who) from RequirementArity.EachSubject)
        BlocksMore n -> requiring (\c -> mempty {RuleAbilities.blockPermissions = [BlockPermission.MkBlockPermission {BlockPermission.affected = who, BlockPermission.additional = n, BlockPermission.while = c}]})
        Waived waiver against -> requiring (\c -> mempty {RuleAbilities.rulePermissions = [RulePermission.MkRulePermission {RulePermission.affected = who, RulePermission.while = c, RulePermission.waives = waiver, RulePermission.against = against, RulePermission.attackers = Nothing}]})
        StaysTapped stepping -> Monad.guard (stepping /= Yours || yours who) *> requiring (\c -> mempty {RuleAbilities.untapRestrictions = [UntapRestriction.MkUntapRestriction {UntapRestriction.affected = who, UntapRestriction.hold = if stepping == Always then UntapHold.Never else UntapHold.Forbidden, UntapRestriction.while = c}]})
        CantActivate kind -> Monad.guard (Maybe.isNothing gate) *> Just (prohibiting who kind)
        CantBeTargeted kinds f -> Monad.guard (Maybe.isNothing gate) *> Just (laid mempty {RuleAbilities.targetRestrictions = fmap (untargetable who f) (Set.toList kinds)})
        CantBeAttached f -> requiring (\c -> mempty {RuleAbilities.attachRestrictions = [AttachRestriction.MkAttachRestriction {AttachRestriction.affected = who, AttachRestriction.attachers = f, AttachRestriction.while = c, AttachRestriction.spares = Nothing}]})
        CantHaveCounters kind -> Monad.guard (Maybe.isNothing gate) *> Just (laid mempty {RuleAbilities.counterRestrictions = [CounterRestriction.MkCounterRestriction {CounterRestriction.act = CounterAct.Put, CounterRestriction.affected = who, CounterRestriction.kind = kind}]})
        CantPay part_ -> Monad.guard (Maybe.isNothing gate) *> Just (laid mempty {RuleAbilities.keywordCostRestrictions = [KeywordCostRestriction.MkKeywordCostRestriction {KeywordCostRestriction.part = part_, KeywordCostRestriction.affected = who}]})
        Restricted action -> requiring (\c -> mempty {RuleAbilities.objectRestrictions = [ObjectRestriction.MkObjectRestriction {ObjectRestriction.action = action, ObjectRestriction.affected = who, ObjectRestriction.while = c}]})

-- | Those objects can't be the targets of spells or abilities of one kind and
-- description.
untargetable :: Affected.Affected -> Noun.Conjunct -> StackObjectKind.StackObjectKind -> TargetRestriction.TargetRestriction Affected.Affected
untargetable who f kind = TargetRestriction.MkTargetRestriction {TargetRestriction.affected = who, TargetRestriction.kind = kind, TargetRestriction.aimers = f, TargetRestriction.canTargetOnly = Nothing, TargetRestriction.stance = TargetStance.CantBeChosen}

-- | The rules restrictions of one kind each come to, those alike being one.
targeted :: [TargetRestriction.TargetRestriction Affected.Affected] -> Maybe [(Affected.Affected, Maybe Gate, Rule)]
targeted ts =
  let alike a b = (TargetRestriction.affected a, TargetRestriction.aimers a) == (TargetRestriction.affected b, TargetRestriction.aimers b)
      together (t NonEmpty.:| more) =
        let (who, f, kinds) = (TargetRestriction.affected t, TargetRestriction.aimers t, Set.fromList (fmap TargetRestriction.kind (t : more)))
         in Monad.guard (fmap (untargetable who f) (Set.toList kinds) == t : more) *> Just (who, Nothing, CantBeTargeted kinds f)
   in traverse together (NonEmpty.groupBy alike ts)

yourself :: PlayerScope.PlayerScope
yourself = PlayerScope.Related PlayerRelation.You

-- | Those objects' activated abilities, or those of that kind, can't be
-- activated (CR 602.5).
prohibiting :: Affected.Affected -> Maybe AbilityKind.AbilityKind -> Statics
prohibiting who kind = mempty {rules = mempty {RuleAbilities.activationProhibitions = [prohibited who kind]}}

-- | One such prohibition.
prohibited :: Affected.Affected -> Maybe AbilityKind.AbilityKind -> ActivationProhibition.ActivationProhibition
prohibited who kind =
  ActivationProhibition.MkActivationProhibition
    { ActivationProhibition.affected = who,
      ActivationProhibition.criteria = ActivationCriteria.MkActivationCriteria {ActivationCriteria.grantedBy = Nothing, ActivationCriteria.whichKind = kind, ActivationCriteria.whichLoyalty = Nothing, ActivationCriteria.whichAbility = Nothing, ActivationCriteria.whichCost = ProhibitedCost.EveryCost, ActivationCriteria.thisAbility = False},
      ActivationProhibition.name = Nothing
    }

-- | Whom a prohibition 'prohibited' builds binds, and which abilities.
barring :: ActivationProhibition.ActivationProhibition -> Maybe (Affected.Affected, Maybe AbilityKind.AbilityKind)
barring p =
  let found = (ActivationProhibition.affected p, ActivationCriteria.whichKind (ActivationProhibition.criteria p))
   in Monad.guard (p == uncurry prohibited found) *> Just found

-- | Whether you control all of those permanents.
yours :: Affected.Affected -> Bool
yours who = case who of
  Affected.Matching f -> Foldable.any (\g -> Foldable.elem g [Filter.IsSource, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]) (Noun.conjuncts f)
  _ -> False

-- | The rules a sentence lays down, each with whom it binds and its gate.
rulings :: Statics -> Maybe [(Affected.Affected, Maybe Gate, Rule)]
rulings s =
  let r = rules s
      required q = (AttackRequirement.subject q, fmap While (AttackRequirement.while q), MustAttack)
      blocked q = case (BlockRequirement.attacker q, BlockRequirement.subject q, BlockRequirement.arity q) of
        (Nothing, Just who, _) -> Just (who, fmap While (BlockRequirement.while q), MustBlock)
        (Just who, Nothing, RequirementArity.AnySubject) -> Just (who, fmap While (BlockRequirement.while q), MustBeBlocked Nothing (BlockRequirement.blockers q))
        (Just who, Just (Affected.Matching f), RequirementArity.AnySubject) -> Just (who, fmap While (BlockRequirement.while q), MustBeBlocked (Just f) (BlockRequirement.blockers q))
        (Just who, from, _) -> Just (who, fmap While (BlockRequirement.while q), Lures from)
        _ -> Nothing
      more p = (BlockPermission.affected p, fmap While (BlockPermission.while p), BlocksMore (BlockPermission.additional p))
      waived p = (RulePermission.affected p, fmap While (RulePermission.while p), Waived (RulePermission.waives p) (RulePermission.against p))
      held u = (UntapRestriction.affected u, fmap While (UntapRestriction.while u), StaysTapped (if UntapRestriction.hold u == UntapHold.Never then Always else if yours (UntapRestriction.affected u) then Yours else Controllers))
      barred p = fmap (\(who, kind) -> (who, Nothing, CantActivate kind)) (barring p)
      kept o = (ObjectRestriction.affected o, fmap While (ObjectRestriction.while o), Restricted (ObjectRestriction.action o))
      unattached a = Monad.guard (Maybe.isNothing (AttachRestriction.spares a)) *> Just (AttachRestriction.affected a, fmap While (AttachRestriction.while a), CantBeAttached (AttachRestriction.attachers a))
      uncountered c = Monad.guard (CounterRestriction.act c == CounterAct.Put) *> Just (CounterRestriction.affected c, Nothing, CantHaveCounters (CounterRestriction.kind c))
      unpaid c = (KeywordCostRestriction.affected c, Nothing, CantPay (KeywordCostRestriction.part c))
   in fmap
        Foldable.concat
        ( sequenceA
            [ traverse ruled (RuleAbilities.combatRestrictions r),
              Just (fmap unpaid (RuleAbilities.keywordCostRestrictions r)),
              Just (fmap required (RuleAbilities.attackRequirements r)),
              traverse blocked (RuleAbilities.blockRequirements r),
              Just (fmap more (RuleAbilities.blockPermissions r)),
              Just (fmap waived (RuleAbilities.rulePermissions r)),
              Just (fmap held (RuleAbilities.untapRestrictions r)),
              traverse barred (RuleAbilities.activationProhibitions r),
              targeted (RuleAbilities.targetRestrictions r),
              Just (fmap kept (RuleAbilities.objectRestrictions r)),
              traverse unattached (RuleAbilities.attachRestrictions r),
              traverse uncountered (RuleAbilities.counterRestrictions r)
            ]
        )

ruled :: CombatRestriction.CombatRestriction -> Maybe (Affected.Affected, Maybe Gate, Rule)
ruled r = case r of
  CombatRestriction.CantAttack a -> Just (AffectedUnless.affected a, fmap Unless (AffectedUnless.unless a), CantAttack)
  CombatRestriction.CantBlock a -> Just (AffectedUnless.affected a, fmap Unless (AffectedUnless.unless a), CantBlock)
  CombatRestriction.CantAttackPlayer a -> Just (CantAttackPlayer.affected a, fmap Unless (CantAttackPlayer.unless a), CantAttackPlayers (CantAttackPlayer.defenders a) (CantAttackPlayer.kinds a))
  CombatRestriction.CantAttackAlone a | CompanyCount.AtLeastOthers n <- AloneUnless.others a -> Just (AloneUnless.affected a, fmap Unless (AloneUnless.unless a), CantAttackAlone (AloneUnless.alongside a) n)
  CombatRestriction.CantBlockAlone a | CompanyCount.AtLeastOthers n <- AloneUnless.others a -> Just (AloneUnless.affected a, fmap Unless (AloneUnless.unless a), CantBlockAlone (AloneUnless.alongside a) n)
  CombatRestriction.CantBeBlockedBy b -> Just (CantBeBlockedBy.affected b, fmap Unless (CantBeBlockedBy.unless b), CantBeBlocked (CantBeBlockedBy.frame b) (CantBeBlockedBy.blockers b))
  CombatRestriction.CantBlockCreatures b -> Just (CantBlockCreatures.affected b, fmap Unless (CantBlockCreatures.unless b), CantBlockThese (CantBlockCreatures.attackers b))
  CombatRestriction.CantBlockMoreThan l
    | Just who <- LimitUnless.attackers l,
      Quantity.Literal n <- LimitUnless.limit l ->
        Just (who, fmap Unless (LimitUnless.unless l), BlockedByOnly (LimitUnless.comparison l) n)
  _ -> Nothing

-- | The other ways to say when a sentence holds, the likeliest first: "as long
-- as" of a count of at most so many is likelier "unless" of the one above it.
regated :: Gate -> [Gate]
regated gate =
  let opposite = foldMap (\c -> [While c, If c]) (holding gate)
      negative c = case c of
        Condition.Type.Compares (Compares.MkCompares _ comparison _) -> comparison == Comparison.AtMost || comparison == Comparison.Exactly
        _ -> False
   in case gate of
        Unless c -> if negative c then opposite <> [gate] else gate : opposite
        _ -> opposite <> foldMap (pure . Unless) (lifting gate)

-- | A sentence that only changes permanents, at all times.
ungated :: Grammar [Modification] -> Grammar Statics
ungated quotation =
  let make (who, parts) = traverse (either Just (const Nothing)) parts >>= NonEmpty.nonEmpty >>= \ms -> Just mempty {changes = [while who Nothing ms]}
      match s = case changes s of
        [a] -> Just (StaticAbility.affected a, fmap Left (Foldable.toList (StaticAbility.modifications a)))
        _ -> Nothing
      saying number = Grammar.both (Grammar.after (subject number) " ") (Grammar.chunked (Grammar.word " and ") (part quotation number))
   in Grammar.partial make match (Grammar.choice [saying Oracle.Filter.Singular, saying Oracle.Filter.Plural])

-- | One sentence, without its period, given how a quoted ability is read.
statics :: Grammar [Modification] -> Grammar Statics
statics quotation =
  let make ((who, parts), gate) = do
        let (said, laid) = Either.partitionEithers parts
            ms = Becoming.losingFirst said
            -- These matter where the source is no permanent yet.
            casting = who == Affected.Matching Filter.IsSource && Foldable.any (\k -> Foldable.elem (Modification.GainKeyword k) ms) asSpell
            -- "If" and "unless" are said of rules alone.
            common = case gate of
              Nothing -> True
              Just (While _) -> True
              _ -> False
            -- What says it of its own source defines it, which no change does (CR
            -- 604.3).
            defining = who == Affected.Matching Filter.IsSource && Maybe.isNothing gate && Foldable.any (\m -> case m of Modification.Colors {} -> True; Modification.AddEverySubtype _ -> True; _ -> False) ms
        Monad.guard (not casting && not defining && (Foldable.null ms || common))
        condition <- if Foldable.null ms then Just Nothing else traverse holding gate
        let changed = mempty {changes = fmap (while who condition) (foldMap pure (NonEmpty.nonEmpty ms))}
        fmap (mappend changed . Foldable.fold) (traverse (ruling who gate) laid)
      matches s = do
        laid <- foldMap pure (rulings s)
        (who, ms, native) <- case (changes s, laid) of
          ([a], _) -> [(StaticAbility.affected a, Foldable.toList (StaticAbility.modifications a), fmap While (StaticAbility.condition a))]
          ([], (who, gate, _) : _) -> [(who, [], gate)]
          _ -> []
        gate <- maybe [Nothing] (fmap Just . regated) native
        let (one, other) = (fmap Left ms, fmap (\(_, _, rule) -> Right rule) laid)
        said <- (one <> other) : (Monad.guard (not (Foldable.null one || Foldable.null other)) *> [other <> one])
        pure ((who, said), gate)
      -- The greater power is than the subject's, which only the source's own is.
      saying number = Grammar.partial apart (fmap (fmap (fmap (Bifunctor.first together))) . Just) (Grammar.admitting (const ofItself) (Grammar.both (Grammar.after (subject number) " ") (Grammar.chunkedAt (reverse . Grammar.between severed) joint (part quotation number))))
      severed a b = case (a, b) of
        (Left x, Left y) -> Becoming.separate x y
        _ -> True
      ofItself (who, said) = who == Affected.Matching Filter.IsSource || Foldable.notElem (Right (CantBeBlocked PairwiseFrame.Source (outpowered Comparison.GreaterThan))) said
      -- "For each other creature" is other than each that gets it, and "for each
      -- other enchantment" other than the source, which is one where that is not.
      apart (who, said)
        | who == Affected.Matching Filter.IsSource = Just (who, said)
        | otherwise = fmap ((,) who) (traverse (either (fmap Left . excluding who) (Just . Right)) said)
      excluding who m = case m of
        Modification.ModifyPowerToughness c | othering m -> do
          Affected.Matching f <- Just who
          let kinds g = Scope.bearer (Reference.bearing (Noun.conjuncts g) Scope.empty)
              kindred g = not (Set.disjoint (kinds f) (kinds g))
              counted = foldMap countsOf [ModifyPowerToughness.power c, ModifyPowerToughness.toughness c]
          Monad.guard (Foldable.elem (Filter.HasAttached Filter.IsSource) (Noun.conjuncts f) || Foldable.all kindred counted)
          Just (if Foldable.all kindred counted then swapping (Filter.Not Filter.IsSource) (Filter.Not Filter.IsEvaluated) m else m)
        _ -> Just m
      together = swapping (Filter.Not Filter.IsEvaluated) (Filter.Not Filter.IsSource)
      countsOf q = case q of
        Quantity.Count c -> [Count.Type.filter c]
        Quantity.Arithmetic (Arithmetic.Negate n) -> countsOf n
        Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes _ n)) -> countsOf n
        _ -> []
      swapping a b m = case m of
        Modification.ModifyPowerToughness c -> Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (swapped_ a b (ModifyPowerToughness.power c)) (swapped_ a b (ModifyPowerToughness.toughness c)))
        _ -> m
      swapped_ a b q = case q of
        Quantity.Count c -> Quantity.Count c {Count.Type.filter = Noun.conjunction (fmap (\g -> if g == a then b else g) (Noun.conjuncts (Count.Type.filter c)))}
        Quantity.Arithmetic (Arithmetic.Negate n) -> Quantity.Arithmetic (Arithmetic.Negate (swapped_ a b n))
        Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes k n)) -> Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes k (swapped_ a b n)))
        _ -> q
      othering m = case m of
        Modification.ModifyPowerToughness c -> Foldable.any besides [ModifyPowerToughness.power c, ModifyPowerToughness.toughness c]
        _ -> False
      besides q = case q of
        Quantity.Count c -> Foldable.elem (Filter.Not Filter.IsSource) (Noun.conjuncts (Count.Type.filter c))
        Quantity.Arithmetic (Arithmetic.Negate n) -> besides n
        Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes _ n)) -> besides n
        _ -> False
      -- "As long as it's your turn, it's a 3/3 Bear creature and has trample".
      contracted = Grammar.both (Grammar.partial (\slot -> Monad.guard (slot == Target.selfSlot) *> Just (Affected.Matching Filter.IsSource)) (\who -> Monad.guard (who == Affected.Matching Filter.IsSource) *> Just Target.selfSlot) (Reference.pronoun "it's ")) (trailed joint (being quotation Oracle.Filter.Singular) (part quotation Oracle.Filter.Singular))
      joint = Grammar.choice (fmap Grammar.word [" and ", ", and ", ", "])
      plain = Grammar.choice [qualifiedHost quotation, saying Oracle.Filter.Plural, saying Oracle.Filter.Singular, contracted, luring, wounded, outmatched, confined, walking, bonded quotation]
      gated :: Grammar (a, Gate) -> Grammar (a, Maybe Gate)
      gated = Grammar.partial (\(a, c) -> Just (a, Just c)) (\(a, c) -> fmap ((,) a) c)
      swapped = Grammar.partial (\(c, a) -> Just (a, c)) (\(a, c) -> Just (c, a))
      whole =
        Grammar.choice
          [ Grammar.partial (\a -> Just (a, Nothing)) (\(a, c) -> maybe (Just a) (const Nothing) c) plain,
            gated (swapped (Grammar.both opening plain)),
            gated (swapped (battlebonded quotation)),
            gated (Grammar.both plain closing)
          ]
      -- "Enchanted creature gets +X/+X, where X is the number of cards in your
      -- hand."
      -- In a quotation, whose wordings multiply with those of what is around
      -- it, only what has no other.
      stated = defined {Grammar.render = \scope a -> let plainly = Grammar.render whole scope a in if Scope.quoted scope && Foldable.any (Maybe.isNothing . Scope.defined . snd) plainly then plainly else Grammar.render defined scope a}
      defined = Count.defining (const id) (const Nothing) whole
      sentence =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens stated,
            Grammar.parse = Grammar.parse (Grammar.partial make (const Nothing) stated),
            Grammar.render = \scope s -> Foldable.concatMap (Grammar.render stated scope) (filter ((== Just s) . make) (matches s))
          }
   in Grammar.choice [sentence, twofold quotation, Grammar.mentioning " and has " (warded quotation), continued quotation, stripping quotation, chained quotation, animated quotation, retaining quotation, controlling, elective, lasting, wakeful, ambushing, everywhere quotation, inert, capped, taxed, burdened, shunning, overgrown, Grammar.mentioning " if able" following, haunting quotation, Grammar.mentioning ". otherwise, " (contrasted quotation), Grammar.whereSaid [" instead", ". it gets ", ". it has "] (replacing quotation), piercing, Grammar.mentioning ". the same is true for " assembled, inheriting, imitating, Grammar.mentioning " escapes with \"" (fugitive quotation), Grammar.mentioning ", and " (insistent quotation), besieged]

-- | "As long as a card exiled with ~ has flying, ~ has flying. The same is true
-- for first strike, ..." (CR 702.1c): each such keyword the cards given have.
assembled :: Grammar Statics
assembled =
  let make (who, ((holders, among), ks)) = fmap (\each -> mempty {changes = [while who Nothing (fmap (\k -> Modification.GainKeywordsAmong k holders among) each)]}) (NonEmpty.nonEmpty ks)
      match s = case changes s of
        [a] -> do
          (holders, among) <- Maybe.listToMaybe (Maybe.mapMaybe (\m -> case m of Modification.GainKeywordsAmong _ holders among -> Just (holders, among); _ -> Nothing) (Foldable.toList (StaticAbility.modifications a)))
          ks <- traverse (\m -> case m of Modification.GainKeywordsAmong k _ _ -> Just k; _ -> Nothing) (Foldable.toList (StaticAbility.modifications a))
          Just (StaticAbility.affected a, ((holders, among), ks))
        _ -> Nothing
      creature = Filter.HasCardType CardType.Creature
      exile = KeywordHolders.InZone Zone.Exile
      blood = Filter.HasCounters Comparison.AtLeast (Operand.Literal 1) (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "blood")))
      -- Where the first of the keywords is said of the cards.
      sources =
        [ (" exiled with ", "As long as a card exiled with " <> Reference.self <> " has ", "", (exile, Exiled.linked)),
          (" is in a graveyard", "As long as a creature card with ", " is in a graveyard", (KeywordHolders.InZone Zone.Graveyard, creature)),
          ("delve", "If a creature card with ", " was exiled with " <> Reference.self <> "'s delve ability", (KeywordHolders.EverExiledWithSource, creature)),
          ("blood", "As long as an exiled creature card with a blood counter on it has ", "", (exile, Filter.And [creature, blood]))
        ]
      again = ". The same is true for "
      -- The first is said twice.
      twice :: Grammar (KeywordDesignator.KeywordDesignator Keyword.Keyword, (Affected.Affected, (KeywordDesignator.KeywordDesignator Keyword.Keyword, [KeywordDesignator.KeywordDesignator Keyword.Keyword]))) -> Grammar (Affected.Affected, [KeywordDesignator.KeywordDesignator Keyword.Keyword])
      twice = Grammar.partial (\(k, (who, (l, ks))) -> Monad.guard (k == l) *> Just (who, k : ks)) (\(who, ks) -> fmap (\(k, more) -> (k, (who, (k, more)))) (List.uncons ks))
      others = Grammar.before again (Grammar.listed "and" designated)
      gaining = Grammar.both (Grammar.after (subject Oracle.Filter.Singular) " has ") (Grammar.both designated others)
      of_ held = Grammar.partial (\(who, ks) -> Just (who, (held, ks))) (\(who, (other, ks)) -> Monad.guard (other == held) *> Just (who, ks))
      before_ (_, front, back, held) = of_ held (twice (Grammar.both (Grammar.before front (Grammar.after designated (back <> ", "))) gaining))
      -- "~ has flying as long as a card exiled with it has flying".
      after_ =
        let pile = Grammar.choice [Grammar.word "it", Scope.rarely (Grammar.word Reference.self)]
            said = Grammar.partial (\((who, k), ((), (l, ks))) -> Just (k, (who, (l, ks)))) (\(k, (who, (l, ks))) -> Just ((who, k), ((), (l, ks))))
            materials = Grammar.partial (\((who, k), (l, ks)) -> Just (k, (who, (l, ks)))) (\(k, (who, (l, ks))) -> Just ((who, k), (l, ks))) (Grammar.both (Grammar.both (Grammar.after (subject Oracle.Filter.Singular) " has ") designated) (Grammar.before " as long as an " (Grammar.partial (Just . snd) (Just . (,) ()) (Grammar.both (Exiled.crafted Oracle.Filter.Singular) (Grammar.before " has " (Grammar.both designated others))))))
         in Grammar.choice . (: [of_ (exile, Exiled.materials) (twice materials)]) $ of_ (exile, Exiled.linked) (twice (said (Grammar.both (Grammar.both (Grammar.after (subject Oracle.Filter.Singular) " has ") designated) (Grammar.both (Grammar.before " as long as a card exiled with " (Grammar.after pile " has ")) (Grammar.both designated others)))))
   in Grammar.partial make (\s -> Monad.mfilter ((== Just s) . make) (match s)) (Grammar.choice (after_ : fmap before_ sources))

-- | A keyword by its name: any of a family where that says no whole one, as
-- "hexproof" and "protection" do (CR 702.1c).
designated :: Grammar (KeywordDesignator.KeywordDesignator Keyword.Keyword)
designated =
  let families = (Text.pack "landwalk", KeywordDesignator.OfFamily KeywordFamily.Landwalk) : Foldable.concatMap (\k -> fmap (\w -> (w, KeywordDesignator.OfFamily k)) (filter (Text.all Char.isAlpha) (Oracle.Keyword.family k))) [minBound .. maxBound]
      whole = Foldable.concatMap (\k -> fmap (\w -> (Text.toLower w, KeywordDesignator.OfKeyword k)) (take 1 (Oracle.Keyword.printed Text.empty k))) Oracle.Keyword.standalone
   in Grammar.spelled (families <> filter (\(w, _) -> Foldable.notElem w (fmap fst families)) whole)

-- | "~ has all activated and triggered abilities of the last chosen card" (CR
-- 607.2d).
inheriting :: Grammar Statics
inheriting =
  let given = Modification.GainCardAbilities CardAbilities.MkCardAbilities {CardAbilities.from = LentCards.InExile, CardAbilities.cards = Filter.IsExiledWithSource ExiledPile.LastChosen, CardAbilities.triggered = True, CardAbilities.only = Nothing, CardAbilities.loyalty = Nothing, CardAbilities.restrictions = []}
   in Grammar.exactly (Reference.self <> " has all activated and triggered abilities of the last chosen card") mempty {changes = [while (Affected.Matching Filter.IsSource) Nothing (NonEmpty.singleton given)]}

-- | "~ has the power, toughness, and creature types of the last creature card
-- exiled with it" (CR 613.4b, CR 205.1a).
imitating :: Grammar Statics
imitating =
  let creature = Filter.HasCardType CardType.Creature
      last_ = Quantity.AgainstLastCardExiledWith . AgainstLastCardExiledWith.MkAgainstLastCardExiledWith creature
      any_ = Condition.Type.Compares (Compares.MkCompares (last_ (Quantity.Literal 1)) Comparison.AtLeast (Quantity.Literal 1))
      given =
        Modification.SetBasePowerToughness SetBasePowerToughness.MkSetBasePowerToughness {SetBasePowerToughness.power = Just (last_ (Quantity.Measure Measure.Power)), SetBasePowerToughness.toughness = Just (last_ (Quantity.Measure Measure.Toughness))}
          NonEmpty.:| [Modification.SetCreatureSubtypesOfLastCardExiledWith creature, Modification.CreatureSubtype ChangeMode.InAddition (Subtype.Listed ListedSubtype.Shapeshifter)]
   in Grammar.exactly ("As long as a card exiled with " <> Reference.self <> " is a creature card, " <> Reference.self <> " has the power, toughness, and creature types of the last creature card exiled with it. It's still a Shapeshifter") mempty {changes = [while (Affected.Matching Filter.IsSource) (Just any_) given]}

-- | "You may have ~ assign its combat damage as though it weren't blocked" (CR
-- 510.1c), or its controller may, or each of yours.
piercing :: Grammar Statics
piercing =
  let option = Modification.AssignCombatDamageAs CombatDamageObligation.Optional CombatDamageOption.AsThoughUnblocked
      make (gate, who) = fmap (\c -> mempty {changes = [while who c (NonEmpty.singleton option)]}) (traverse holding gate)
      match s = case changes s of
        [a] -> Just (fmap While (StaticAbility.condition a), StaticAbility.affected a)
        _ -> Nothing
      assigning = " assign its combat damage as though it weren't blocked"
   in Grammar.mentioning assigning . Grammar.partial make (\s -> Monad.mfilter ((== Just s) . make) (match s)) $
        Grammar.both
          (Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed Just id opening])
          ( Grammar.choice
              [ Grammar.before "you may have " (Grammar.after (subject Oracle.Filter.Singular) assigning),
                Grammar.embed Affected.Matching (\a -> case a of Affected.Matching f -> Just f; _ -> Nothing) (Grammar.after host ("'s controller may have it" <> assigning)),
                Grammar.ahead "for each " (Grammar.before "for " (Grammar.after (subject Oracle.Filter.Singular) (", you may have that creature" <> assigning)))
              ]
          )

-- | "~ must be blocked if able, and ~ must be blocked by two or more creatures if
-- able": the source said twice.
insistent :: Grammar [Modification] -> Grammar Statics
insistent quotation =
  let itself = Affected.Matching Filter.IsSource
      make (a, b) = stating Nothing itself (a <> b)
      match s = case rulings s of
        Just [(_, _, a), (_, _, b)] -> Just ([Right a], [Right b])
        _ -> Nothing
      said = part quotation Oracle.Filter.Singular
   in Grammar.partial make (\s -> Monad.mfilter ((== Just s) . make) (match s)) (Grammar.both (Grammar.before (Reference.self <> " ") said) (Grammar.before (", and " <> Reference.self <> " ") said))

-- | "Each opponent must attack with at least one creature each combat if able", one
-- requirement on them all (CR 508.1d).
besieged :: Grammar Statics
besieged =
  let theirs = Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)]
      made whom = mempty {rules = mempty {RuleAbilities.attackRequirements = [AttackRequirement.MkAttackRequirement {AttackRequirement.subject = Affected.Matching theirs, AttackRequirement.object = whom, AttackRequirement.while = Nothing, AttackRequirement.ifAttacking = Nothing, AttackRequirement.ifAttackingAmong = CandidateScope.SameController, AttackRequirement.arity = RequirementArity.AnySubject}]}}
   in Grammar.choice
        [ Grammar.exactly "each opponent must attack with at least one creature each combat if able" (made Nothing),
          Grammar.exactly "each opponent must attack you or a planeswalker you control with at least one creature each combat if able" (made (Just RequiredDefender.ControllerOrTheirPlaneswalkers))
        ]

-- | "Enchanted creature gets +3/+3 as long as it's a Zombie. Otherwise, it gets
-- -3/-3": one change while something is so, and another while it is not.
contrasted :: Grammar [Modification] -> Grammar Statics
contrasted quotation =
  let number = Oracle.Filter.Singular
      attached = Filter.HasAttached Filter.IsSource
      said = Grammar.chunked (Grammar.word " and ") (part quotation number)
      changing who gate parts = traverse (either Just (const Nothing)) parts >>= NonEmpty.nonEmpty >>= Just . while who gate
      described :: Grammar (Affected.Affected, [Either Modification Rule])
      described = Grammar.both (Grammar.after (subject number) " ") said
      otherwise_ = Grammar.before ". otherwise, it " said
      asked = Condition.opposite
      gated =
        Grammar.partial
          (\(((who, ms), c), ns) -> asked c >>= \d -> changing who (Just c) ms >>= \a -> changing who (Just d) ns >>= \b -> Just mempty {changes = [a, b]})
          ( \s -> case changes s of
              [a, b] | Just c <- StaticAbility.condition a, maybe False (Condition.opposes c) (StaticAbility.condition b) -> Just (((StaticAbility.affected a, lefts a), c), lefts b)
              _ -> Nothing
          )
          (Grammar.both (Grammar.both described (Grammar.choice [Grammar.before " as long as " Condition.condition, Grammar.exactly " during your turn" Condition.yourTurn])) otherwise_)
      lefts = fmap Left . Foldable.toList . StaticAbility.modifications
      -- What the source is attached to, told apart by what it is.
      sorted =
        Grammar.partial
          (\(((f, ms), g), ns) -> (<>) <$> whole (among f g) ms <*> whole (among f (Filter.Not g)) ns)
          ( \s ->
              Maybe.listToMaybe $ do
                laid <- foldMap pure (rulings s)
                Affected.Matching a <- ListUtils.nubOrd (fmap StaticAbility.affected (changes s) <> fmap (\(who, _, _) -> who) laid)
                (rest, g) <- foldMap pure (List.unsnoc (Noun.conjuncts a))
                Monad.guard (Foldable.elem attached rest)
                let said_ who = Foldable.concatMap lefts (filter ((== who) . StaticAbility.affected) (changes s)) <> fmap (\(_, _, rule) -> Right rule) (filter (\(whose, _, _) -> whose == who) laid)
                    (ms, ns) = (said_ (Affected.Matching a), said_ (among (Noun.conjunction rest) (Filter.Not g)))
                Monad.guard (not (Foldable.null ms || Foldable.null ns) && ((<>) <$> whole (Affected.Matching a) ms <*> whole (among (Noun.conjunction rest) (Filter.Not g)) ns) == Just s)
                [(((Noun.conjunction rest, ms), g), ns)]
          )
          (Grammar.both (Grammar.both (Grammar.both (Grammar.after host " ") said) (Grammar.before " as long as it's " (Grammar.choice [Syntax.Cost.single Noun.Permanent, Noun.adjective]))) otherwise_)
      whole = stating Nothing
      among f g = Affected.Matching (Filter.And (Noun.conjuncts f <> [g]))
   in Grammar.choice [gated, sorted]

-- | What is said of those permanents: how they change, and the rules on them.
stating :: Maybe Gate -> Affected.Affected -> [Either Modification Rule] -> Maybe Statics
stating gate who parts = do
  let (said, laid) = Either.partitionEithers parts
  condition <- traverse holding gate
  fmap (mappend mempty {changes = foldMap (pure . while who condition) (NonEmpty.nonEmpty (Becoming.losingFirst said))} . Foldable.fold) (traverse (ruling who gate) laid)

-- | "As long as you control your commander, ~ gets +2/+2 and other creatures you
-- control have trample": two subjects while one condition holds.
twofold :: Grammar [Modification] -> Grammar Statics
twofold quotation =
  let one number = Grammar.both (Grammar.after (subject number) " ") (Grammar.chunked (Grammar.word " and ") (part quotation number))
      each = Grammar.choice (fmap one [Oracle.Filter.Singular, Oracle.Filter.Plural])
      make (gate, ((a, as), (b, bs))) = Monad.guard (a /= b) *> ((<>) <$> stating (Just gate) a as <*> stating (Just gate) b bs)
      told a = (StaticAbility.affected a, fmap Left (Foldable.toList (StaticAbility.modifications a)))
      match s = case changes s of
        [a, b] | Just c <- StaticAbility.condition a -> Just (While c, (told a, told b))
        _ -> Nothing
   in Grammar.partial make (\s -> Monad.mfilter ((== Just s) . make) (match s)) (Grammar.both opening (Grammar.both each (Grammar.before " and " each)))

-- | "Equipped creature gets +3/+3 and has" keywords each of which it has while a
-- condition of its own holds.
warded :: Grammar [Modification] -> Grammar Statics
warded quotation =
  let make ((f, ms), gained) = do
        let who = Affected.Matching f
        first <- stating Nothing who ms
        Just (mappend first mempty {changes = fmap (\(c, k) -> while who (Just c) (NonEmpty.singleton (Modification.GainKeyword k))) gained})
      match s = do
        (a, rest) <- List.uncons (changes s)
        f <- case StaticAbility.affected a of Affected.Matching f -> Just f; _ -> Nothing
        gained <- traverse (\b -> case (StaticAbility.condition b, Foldable.toList (StaticAbility.modifications b)) of (Just c, [Modification.GainKeyword k]) -> Just (c, k); _ -> Nothing) rest
        Just ((f, fmap Left (Foldable.toList (StaticAbility.modifications a))), gained)
      said = Grammar.chunked (Grammar.word " and ") (part quotation Oracle.Filter.Singular)
   in Grammar.partial make (\s -> Monad.mfilter ((== Just s) . make) (match s)) (Grammar.both (Grammar.both (Grammar.after host " ") said) (Grammar.before " and has " PhraseBook.keywords))

-- | "Enchanted creature is a Turtle with base power and toughness 0/1. It can't
-- attack and loses all abilities": one subject, in two sentences.
continued :: Grammar [Modification] -> Grammar Statics
continued quotation =
  let number = Oracle.Filter.Singular
      said = Grammar.chunked (Grammar.choice [Grammar.word " and ", Grammar.word ", and ", Grammar.word ", "]) (part quotation number)
      -- "Its activated abilities can't be activated".
      silenced :: Grammar [Either Modification Rule]
      silenced = Grammar.embed (pure . Right . CantActivate) (\ps -> case ps of [Right (CantActivate k)] -> Just k; _ -> Nothing) (Grammar.before " Its activated abilities can't be activated" exempting)
      more = Grammar.choice [Grammar.before " It " said, Grammar.before " It's " (being quotation number), silenced]
      whole = Grammar.both (Grammar.both (Grammar.after host " ") said) (Grammar.choice [Grammar.before "." more, more])
      make ((f, ms), ns) = Monad.guard (not (Foldable.null ns)) *> stating Nothing (Affected.Matching f) (ms <> ns)
      match s = do
        laid <- foldMap pure (rulings s)
        Affected.Matching f <- take 1 (fmap StaticAbility.affected (changes s) <> fmap (\(who, _, _) -> who) laid)
        let (one, other) = (Foldable.concatMap (fmap Left . Foldable.toList . StaticAbility.modifications) (changes s), fmap (\(_, _, rule) -> Right rule) laid)
        parts <- ListUtils.nubOrdOn show [one <> other, other <> one]
        fmap (\n -> ((f, take n parts), drop n parts)) [1 .. Foldable.length parts - 1]
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens whole,
          Grammar.parse = Grammar.parse (Grammar.whereSaid [". it ", ". it's ", ". its activated ", "\" it's "] (Grammar.partial make (const Nothing) whole)),
          Grammar.render = \scope s -> Monad.guard (maybe False (\t -> Foldable.any (\w -> Text.isInfixOf (Text.pack w) t) [". it ", ". it's ", ". its activated ", "\" it's "]) (Scope.wanted scope)) *> Foldable.concatMap (Grammar.render whole scope) (filter ((== Just s) . make) (match s))
        }

-- | "Enchanted creature is an Insect artifact creature with base power and
-- toughness 0/1 and has indestructible, and it loses all other abilities, card
-- types, and creature types" (CR 205.1a).
stripping :: Grammar [Modification] -> Grammar Statics
stripping quotation =
  let number = Oracle.Filter.Singular
      is = Grammar.before "is " (being quotation number)
      has :: Grammar [Either Modification Rule]
      has = Grammar.choice [Grammar.exactly "" [], Grammar.before " and has " (Grammar.partial (Just . fmap Left) (traverse (either Just (const Nothing))) (Becoming.granted quotation))]
      -- With "it" said again, or not.
      joint = Grammar.choice [Grammar.exactly ", and it loses all other " True, Grammar.exactly " and it loses all other " True, Grammar.exactly " and loses all other " False]
      kinds = Grammar.listed "and" (Grammar.spelled [(Text.pack "abilities", Abilities), (Text.pack "card types", CardTypes), (Text.pack "creature types", CreatureTypes)])
      whole = Grammar.both (Grammar.both (Grammar.after host " ") (Grammar.both is has)) (Grammar.both joint kinds)
      replaced = Modification.CardType ChangeMode.Replace
      typed :: Modification -> Bool
      typed m = case m of Modification.CardType _ _ -> True; _ -> False
      make ((f, (as, bs)), (again, lost)) = do
        ms <- traverse (either Just (const Nothing)) (as <> bs)
        -- "Loses all other abilities" alone is said of a subject as anything is.
        Monad.guard (again || lost /= [Abilities])
        Monad.guard (Foldable.notElem CreatureTypes lost || Foldable.any (\m -> case m of Modification.CreatureSubtype ChangeMode.Replace _ -> True; _ -> False) ms)
        let retyped (seen, m) = case m of Modification.CardType _ t | Foldable.elem CardTypes lost && not (Foldable.any typed seen) -> replaced t; _ -> m
        Monad.guard (Foldable.notElem CardTypes lost || Foldable.any typed ms)
        stating Nothing (Affected.Matching f) (fmap Left ((Monad.guard (Foldable.elem Abilities lost) *> [Modification.LoseAllAbilities Nothing]) <> fmap retyped (zip (List.inits ms) ms)))
      match s = do
        [a] <- [changes s]
        Affected.Matching f <- [StaticAbility.affected a]
        let every = Foldable.toList (StaticAbility.modifications a)
            stripped = Modification.LoseAllAbilities Nothing
            ms = filter (/= stripped) every
            -- As the description alone would have it.
            unreplaced = if Foldable.length (filter typed ms) > 1 then fmap (\m -> case m of Modification.CardType _ t -> Modification.CardType ChangeMode.InAddition t; _ -> m) ms else ms
        lost <- filter (\l -> not (Foldable.null l) && Foldable.elem Abilities l == Foldable.elem stripped every) (List.subsequences [Abilities, CardTypes, CreatureTypes])
        again <- [True, False]
        n <- [Foldable.length ms, Foldable.length ms - 1]
        let (as, bs) = splitAt n (if Foldable.elem CardTypes lost then unreplaced else ms)
        [((f, (fmap Left as, fmap Left bs)), (again, lost))]
   in Grammar.mentioning "loses all other " $
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens whole,
            Grammar.parse = Grammar.parse (Grammar.partial make (const Nothing) whole),
            Grammar.render = \scope s -> Foldable.concatMap (Grammar.render whole scope) (filter ((== Just s) . make) (match s))
          }

-- | What an object may be said to lose the rest of.
data Rest
  = Abilities
  | CardTypes
  | CreatureTypes
  deriving (Eq, Ord, Show)

-- | "Equipped creature gets +1/+1. If it's a Warrior, it gets +2/+1 instead",
-- "Enchanted creature gets -2/-2. It gets -5/-5 instead as long as you've
-- completed a dungeon": the first only while the second is not so. "It gets an
-- additional +0/+2 as long as you control a Plains": the first as well.
replacing :: Grammar [Modification] -> Grammar Statics
replacing quotation =
  let number = Oracle.Filter.Singular
      attached = Filter.HasAttached Filter.IsSource
      said = Grammar.chunked (Grammar.word " and ") (part quotation number)
      first = Grammar.both (Grammar.after host " ") said
      changing who gate parts = traverse (either Just (const Nothing)) parts >>= NonEmpty.nonEmpty >>= Just . while who gate
      lefts = fmap Left . Foldable.toList . StaticAbility.modifications
      among f g = Affected.Matching (Filter.And (Noun.conjuncts f <> [g]))
      sorted =
        Grammar.partial
          (\((f, ms), (g, ns)) -> changing (among f (Filter.Not g)) Nothing ms >>= \a -> changing (among f g) Nothing ns >>= \b -> Just mempty {changes = [a, b]})
          ( \s -> case fmap (\a -> (StaticAbility.affected a, StaticAbility.condition a, lefts a)) (changes s) of
              [(Affected.Matching a, Nothing, ms), (Affected.Matching b, Nothing, ns)]
                | Just (rest, g) <- List.unsnoc (Noun.conjuncts b),
                  Foldable.elem attached rest,
                  a == Filter.And (rest <> [Filter.Not g]) ->
                    Just ((Noun.conjunction rest, ms), (g, ns))
              _ -> Nothing
          )
          (Grammar.both first (Grammar.before ". if it's " (Grammar.both (Syntax.Cost.single Noun.Permanent) (Grammar.before ", it " (Grammar.after said " instead")))))
      gated =
        Grammar.partial
          (\((f, ms), (ns, c)) -> Condition.opposite c >>= \d -> changing (Affected.Matching f) (Just d) ms >>= \a -> changing (Affected.Matching f) (Just c) ns >>= \b -> Just mempty {changes = [a, b]})
          ( \s -> case changes s of
              [a, b]
                | Affected.Matching f <- StaticAbility.affected a,
                  Foldable.elem attached (Noun.conjuncts f),
                  StaticAbility.affected b == StaticAbility.affected a,
                  Just c <- StaticAbility.condition b,
                  StaticAbility.condition a == Condition.opposite c ->
                    Just ((f, lefts a), (lefts b, c))
              _ -> Nothing
          )
          (Grammar.both first (Grammar.before ". it " (Grammar.both (Grammar.after said " instead as long as ") Condition.condition)))
      further =
        Grammar.partial
          (\((f, ms), (ns, c)) -> changing (Affected.Matching f) Nothing ms >>= \a -> changing (Affected.Matching f) (Just c) ns >>= \b -> Just mempty {changes = [a, b]})
          ( \s -> case changes s of
              [a, b]
                | Affected.Matching f <- StaticAbility.affected a,
                  StaticAbility.affected b == StaticAbility.affected a,
                  Nothing <- StaticAbility.condition a ->
                    fmap (\c -> ((f, lefts a), (lefts b, c))) (StaticAbility.condition b)
              _ -> Nothing
          )
          (Grammar.both first (Grammar.before ". it " (Grammar.both (Grammar.after said " as long as ") Condition.condition)))
   in Grammar.choice [sorted, gated, further]

-- | "As long as ~ is in your graveyard and you control a Mountain, creatures you
-- control have haste": an ability functioning there (CR 113.6b).
haunting :: Grammar [Modification] -> Grammar Statics
haunting quotation =
  let from zones gate a = a {StaticAbility.functionsFrom = zones, StaticAbility.condition = gate}
      there = Set.singleton Zone.Graveyard
      alone s = rules s == mempty && not (Foldable.null (changes s)) && Foldable.all (Maybe.isNothing . StaticAbility.condition) (changes s)
      gated = Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed Just id (Grammar.before " and " Condition.condition)]
      match s = case changes s of
        a : _ | StaticAbility.functionsFrom a == there -> Just (StaticAbility.condition a, s {changes = fmap (from Set.empty Nothing) (changes s)})
        _ -> Nothing
   in Grammar.partial
        (\(gate, s) -> Monad.guard (alone s) *> Just s {changes = fmap (from there gate) (changes s)})
        match
        (Grammar.both (Grammar.before ("As long as " <> Reference.self <> " is in your graveyard") (Grammar.after gated ", ")) (ungated quotation))

-- | The first grammar, then any number of the second, with a separator between.
trailed :: Grammar () -> Grammar [a] -> Grammar [a] -> Grammar [a]
trailed separator first others =
  let more = Grammar.both first (Grammar.both separator (Grammar.chunked separator others))
   in Grammar.choice
        [ first,
          Grammar.MkGrammar
            { Grammar.opens = Grammar.opens first,
              Grammar.parse = Grammar.parse (Grammar.partial (\(a, ((), b)) -> Just (a <> b)) (const Nothing) more),
              Grammar.render = \s as -> do
                n <- [1 .. Foldable.length as - 1]
                let (a, b) = splitAt n as
                Grammar.render more s (a, ((), b))
            }
        ]

-- | What something is said to be, after "is" (CR 613.1): "a blue Frog creature
-- with base power and toughness 1/1", "black", "legendary".
being :: Grammar [Modification] -> Oracle.Filter.Number -> Grammar [Either Modification Rule]
being quotation number =
  Grammar.partial (Just . fmap Left) (traverse (either Just (const Nothing))) $
    Grammar.choice
      [ -- "Its mana value" is that of whatever this is said of.
        Becoming.described quotation (Grammar.choice [Grammar.exactly "its mana value" (Quantity.Measure Measure.ManaValue), Count.amount]) number,
        Grammar.only (Becoming.coloring number),
        Grammar.exactly "legendary" [Modification.AddSupertype (Supertype.Listed ListedSupertype.Legendary)],
        Grammar.exactly "every creature type" [Modification.AddEverySubtype SubtypeFamily.CreatureType],
        Grammar.exactly
          ("every basic land type in addition to " <> (case number of Oracle.Filter.Singular -> "its"; Oracle.Filter.Plural -> "their") <> " other types")
          (fmap (Modification.LandSubtype ChangeMode.InAddition) [Subtype.Listed ListedSubtype.Plains, Subtype.Listed ListedSubtype.Island, Subtype.Listed ListedSubtype.Swamp, Subtype.Listed ListedSubtype.Mountain, Subtype.Listed ListedSubtype.Forest])
      ]

-- | "Enchanted land is a 4/2 red Dragon creature with flying. It's still a
-- land." (CR 205.1b).
retaining :: Grammar [Modification] -> Grammar Statics
retaining quotation =
  let said number = Grammar.both (Grammar.both (Grammar.after (subject number) " ") (part quotation number)) (Becoming.stillAfter number)
      make ((who, parts), still) = do
        _ <- still
        ms <- traverse (either Just (const Nothing)) parts >>= Becoming.retained >>= NonEmpty.nonEmpty
        Just mempty {changes = [while who Nothing ms]}
      whole = Grammar.choice (fmap said [Oracle.Filter.Singular, Oracle.Filter.Plural])
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens whole,
          Grammar.parse = Grammar.parse (Grammar.whereSaid [". it's still ", ". they're still "] (Grammar.partial make (const Nothing) whole)),
          Grammar.render = \scope s -> do
            a <- foldMap pure (case changes s of [a] | s == mempty {changes = [while (StaticAbility.affected a) Nothing (StaticAbility.modifications a)]} -> Just a; _ -> Nothing)
            before <- Becoming.unretained (Foldable.toList (StaticAbility.modifications a))
            t <- Becoming.stillTypes (Foldable.toList (StaticAbility.modifications a))
            Grammar.render whole scope ((StaticAbility.affected a, fmap Left before), Just (Becoming.Still t))
        }

-- | "You control enchanted creature" (CR 303.4e, CR 613.1b), whatever the Aura
-- may enchant, which is all it can be attached to (CR 303.4c).
controlling :: Grammar Statics
controlling =
  let s_ = mempty {changes = [while Affected.Attached Nothing (Modification.SetControllerToSource Nothing NonEmpty.:| [])]}
      hosts s = Grammar.choice (fmap (\w -> Grammar.exactly ("you control " <> Text.unpack w) s_) (Scope.host s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["you control "], Grammar.parse = \s t -> Grammar.parse (hosts s) s t, Grammar.render = \s x -> Grammar.render (hosts s) s x}

-- | A gate before what it is of: "during your turn, ".
opening :: Grammar Gate
opening = Reference.noting lonely $ whiles (Grammar.choice [Grammar.exactly "During your turn, " Condition.yourTurn, Grammar.before "As long as " (Grammar.after Condition.condition ", ")])

-- | "You control exactly one creature", after which "that creature" is it.
lonely :: Gate -> Scope.Scope -> Scope.Scope
lonely gate s =
  let creature = Filter.HasCardType CardType.Creature
   in s
        { Scope.lone = case gate of
            While (Condition.Type.Compares (Compares.MkCompares (Quantity.Count n) Comparison.Exactly (Quantity.Literal 1)))
              | Foldable.elem creature (Noun.conjuncts (Count.Type.filter n)),
                Condition.Type.Compares (Compares.MkCompares (Quantity.Count (Count.members Zone.Battlefield Count.anyone (Count.Type.filter n))) Comparison.Exactly (Quantity.Literal 1)) == Comparing.compares (Quantity.Count n) Comparison.Exactly 1 ->
                  Just (Count.Type.filter n)
            _ -> Nothing
        }

-- | A gate after what it is of: " unless you control another creature".
closing :: Grammar Gate
closing =
  let ifs = Grammar.embed If (\g -> case g of If c -> Just c; _ -> Nothing)
      unlesses = Grammar.embed Unless (\g -> case g of Unless c -> Just c; _ -> Nothing)
      either_ = Grammar.choice [Condition.condition, Condition.declaring]
   in Grammar.choice
        [ whiles (Grammar.before " as long as " Condition.condition),
          whiles (Grammar.exactly " during your turn" Condition.yourTurn),
          ifs (Grammar.before " as long as " Condition.declaring),
          ifs (Grammar.before " if " either_),
          unlesses (Grammar.before " unless " either_)
        ]

whiles :: Grammar Condition.Type.Condition -> Grammar Gate
whiles = Grammar.embed While (\g -> case g of While c -> Just c; _ -> Nothing)

-- | "As long as ~ is paired with another creature, each of those creatures has
-- flying" (CR 702.95a).
bonded :: Grammar [Modification] -> Grammar (Affected.Affected, [Either Modification Rule])
bonded quotation =
  let creature = Filter.HasCardType CardType.Creature
      pair = Affected.Matching (Filter.And [creature, Filter.IsPaired, Filter.Or [Filter.IsSource, Filter.IsPairedWith Anchor.Source]])
      said number = Grammar.chunked (Grammar.word " and ") (part quotation number)
   in Grammar.partial (Just . (,) pair) (\(who, ms) -> Monad.guard (who == pair) *> Just ms) (Grammar.partial (Just . snd) (Just . (,) ()) (Grammar.both (Reference.noting (const (Reference.bearing [creature])) (Grammar.word ("As long as " <> Reference.self <> " is paired with another creature, "))) (Grammar.choice [Grammar.before "each of those creatures " (said Oracle.Filter.Singular), Scope.rarely (Grammar.before "both creatures " (said Oracle.Filter.Plural))])))

-- | "As long as ~ is paired with a battle, each of those permanents has", of
-- battlebond, whose source may be paired with a creature instead.
battlebonded :: Grammar [Modification] -> Grammar (Gate, (Affected.Affected, [Either Modification Rule]))
battlebonded quotation =
  let paired = Filter.IsPairedWith Anchor.Source
      battle = Filter.And [Filter.HasCardType CardType.Battle, paired]
      gate = While (Condition.Type.Compares (Compares.MkCompares (Quantity.Count (Count.members Zone.Battlefield Count.anyone battle)) Comparison.AtLeast (Quantity.Literal 1)))
      both_ = Affected.Matching (Filter.And [Filter.IsPaired, Filter.Or [Filter.IsSource, paired]])
   in Grammar.partial
        (\ms -> Just (gate, (both_, ms)))
        (\(g, (who, ms)) -> Monad.guard (g == gate && who == both_) *> Just ms)
        (Grammar.before ("As long as " <> Reference.self <> " is paired with a battle, each of those permanents ") (Grammar.chunked (Grammar.word " and ") (part quotation Oracle.Filter.Singular)))

-- | "As long as equipped creature is a Human, it gets +1/+0", "enchanted creature
-- has flying as long as it's blue": a rule on what the source is attached to,
-- while it is that.
qualifiedHost :: Grammar [Modification] -> Grammar (Affected.Affected, [Either Modification Rule])
qualifiedHost quotation =
  let number = Oracle.Filter.Singular
      quality = Grammar.choice [Syntax.Cost.single Noun.Permanent, Noun.adjective, Grammar.admitting (const Oracle.Filter.isDisjunction) Noun.colored]
      asserted =
        Grammar.choice
          [ Grammar.before " is " (Grammar.choice [quality, Grammar.exactly "face down" Filter.IsFaceDown]),
            Grammar.before " isn't " (Grammar.embed Filter.Not (\f -> case f of Filter.Not g -> Just g; _ -> Nothing) quality)
          ]
      -- Which no words before "creature" say.
      equipped = Grammar.choice [Grammar.before " has " Condition.able, Grammar.before " doesn't have " Condition.unable]
      -- In the order 'host' gives them.
      whole f g =
        let attached = Filter.HasAttached Filter.IsSource
            (as, ns) = List.partition (Maybe.isJust . Noun.rank) (ListUtils.nubOrd (filter (/= attached) (Noun.conjuncts f <> Noun.conjuncts g)))
         in Affected.Matching (Noun.conjunction (List.sortOn Noun.rank as <> List.sortOn Noun.nounRank ns <> [attached]))
      plainly g = Foldable.notElem (Filter.Not Filter.IsSource) (Noun.conjuncts g)
      said = Grammar.chunked (Grammar.choice [Grammar.word " and ", Grammar.word ", and "]) (part quotation number)
      -- What the host is called and what it is besides, of one filter.
      halves :: Affected.Affected -> [(Noun.Conjunct, Noun.Conjunct)]
      halves who = do
        Affected.Matching held <- [who]
        let cs = filter (/= Filter.HasAttached Filter.IsSource) (Noun.conjuncts held)
        g <- cs
        let f = Noun.conjunction (filter (/= g) cs <> [Filter.HasAttached Filter.IsSource])
        Monad.guard (whole f g == who && plainly g) *> [(f, g)]
      saidOf :: (Noun.Conjunct -> Noun.Conjunct -> [Either Modification Rule] -> a) -> (a -> Maybe (Affected.Affected, [Either Modification Rule])) -> Grammar a -> Grammar (Affected.Affected, [Either Modification Rule])
      saidOf arrange make g = (Grammar.partial make (const Nothing) g) {Grammar.render = \s (who, ms) -> halves who >>= \(f, h) -> Grammar.render g s (arrange f h ms)}
      before_ g_ = saidOf (\f g ms -> ((f, g), ms)) (\((f, g), ms) -> Monad.guard (plainly g) *> Just (whole f g, ms)) (Grammar.both (Reference.noting (\(f, g) -> Reference.bearing (Noun.conjuncts f <> Noun.conjuncts g)) (Grammar.before "As long as " (Grammar.both host g_))) (Grammar.choice [Grammar.before ", it " said, Grammar.before ", it's " (being quotation number)]))
      after_ g_ = saidOf (\f g ms -> ((f, ms), g)) (\((f, ms), g) -> Monad.guard (plainly g) *> Just (whole f g, ms)) (Grammar.both (Grammar.both (Grammar.after host " ") said) g_)
      -- "Unless it shares a color with ...".
      unlike = Grammar.before " unless it " (Grammar.partial negated negated (Noun.akinAs "shares " "doesn't share "))
      negated f = Just (case f of Filter.Not g -> g; _ -> Filter.Not f)
      -- Asked first, since what is said of the host has many wordings.
      sharing = Grammar.admitting (const (\(who, _) -> case who of Affected.Matching f -> Foldable.any (Maybe.isJust . Noun.likenessOf) (Noun.conjuncts f); _ -> False))
   in Grammar.choice [Scope.rarely (Grammar.choice [before_ asserted, Grammar.mentioning " as long as it's " (after_ (Grammar.before " as long as it's " quality))]), Grammar.mentioning " unless it " (sharing (after_ unlike)), before_ equipped]

-- | "All creatures able to block ~ do so", "all Walls able to block ~ do so" (CR
-- 509.1c).
luring :: Grammar (Affected.Affected, [Either Modification Rule])
luring =
  let creature = Filter.HasCardType CardType.Creature
      make (f, who) = (who, [Right (Lures (Monad.guard (f /= creature) *> Just (Affected.Matching f)))])
      match (who, said) = case said of
        [Right (Lures Nothing)] -> Just (creature, who)
        [Right (Lures (Just (Affected.Matching f)))] -> Just (f, who)
        _ -> Nothing
   in Grammar.embed make match (Grammar.before "all " (Grammar.both (Grammar.after (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)) " able to block ") (Grammar.after (subject Oracle.Filter.Singular) " do so")))

-- | "Damage isn't removed from creatures during cleanup steps" (CR 514.2).
wounded :: Grammar (Affected.Affected, [Either Modification Rule])
wounded =
  let make who = (who, [Right (Waived RuleWaiver.CleanupDamage Nothing)])
      match (who, said) = Monad.guard (said == [Right (Waived RuleWaiver.CleanupDamage Nothing)]) *> Just who
      -- After "as long as ~ is on the battlefield".
      it = Scope.rarely (Grammar.exactly "it" (Affected.Matching Filter.IsSource))
   in Grammar.embed make match (Grammar.before "damage isn't removed from " (Grammar.after (Grammar.choice (it : fmap subject [Oracle.Filter.Singular, Oracle.Filter.Plural])) " during cleanup steps"))

-- | "Creatures with power less than ~'s power can't block it", "creatures with
-- flying can't block creatures you control": a rule on what is blocked, where the
-- words about the blockers are of the source and of you (CR 109.5).
outmatched :: Grammar (Affected.Affected, [Either Modification Rule])
outmatched =
  let make (f, who) = (Affected.Matching who, [Right (CantBeBlocked PairwiseFrame.Source f)])
      match (who, said) = case (who, said) of
        (Affected.Matching g, [Right (CantBeBlocked _ f)]) -> Just (f, g)
        _ -> Nothing
      creatures = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
      whose f = Foldable.any Noun.isHeld (Noun.conjuncts f)
      weaker = Grammar.exactly ("creatures with power less than " <> Reference.self <> "'s power") (outpowered Comparison.LessThan)
      others = Grammar.admitting (const whose) creatures
   in Grammar.embed make match $
        Grammar.choice
          [ Grammar.both (Grammar.after weaker " can't block ") (Grammar.choice [Grammar.exactly "it" Filter.IsSource, others]),
            Grammar.both (Grammar.after (Grammar.admitting (const (not . whose)) creatures) " can't block ") others
          ]

-- | "~ can be attached only to a creature with power 3 or greater" (CR 301.5c).
confined :: Grammar (Affected.Affected, [Either Modification Rule])
confined =
  let make f = (Affected.Matching (Filter.Not f), [Right (CantBeAttached Filter.IsSource)])
      match (who, _) = case who of
        Affected.Matching (Filter.Not f) -> Just f
        _ -> Nothing
   in Grammar.embed make match (Grammar.before (Reference.self <> " can be attached only to ") (Syntax.Cost.articled Noun.Permanent))

-- | Creatures whose power compares so with the source's.
outpowered :: Comparison.Comparison -> Noun.Conjunct
outpowered comparison = Filter.And [Filter.HasCardType CardType.Creature, Filter.Measures (Measures.MkMeasures Measure.Power comparison (Operand.OfSource Measure.Power))]

-- | "Creatures with islandwalk can be blocked as though they didn't have
-- islandwalk" (CR 702.14c).
walking :: Grammar (Affected.Affected, [Either Modification Rule])
walking =
  let creatures = Affected.Matching (Filter.HasCardType CardType.Creature)
      make (a, b) = case a of
        Keyword.Landwalk f | a == b -> Just (creatures, [Right (Waived (RuleWaiver.LandwalkEvasion (Just f)) Nothing)])
        _ -> Nothing
      match (who, said) = case said of
        [Right (Waived (RuleWaiver.LandwalkEvasion (Just f)) Nothing)] | who == creatures -> Just (Keyword.Landwalk f, Keyword.Landwalk f)
        _ -> Nothing
   in Grammar.partial make match (Grammar.both (Grammar.before "creatures with " Noun.keyword) (Grammar.before " can be blocked as though they didn't have " Noun.keyword))

-- | "No more than one creature can attack each combat" (CR 508.1c, CR 509.1b).
capped :: Grammar Statics
capped =
  let laying r = mempty {rules = mempty {RuleAbilities.combatRestrictions = [r]}}
      attacking whom n = laying (CombatRestriction.CantAttackMoreThan AttackLimitUnless.MkAttackLimitUnless {AttackLimitUnless.limit = n, AttackLimitUnless.defenders = whom, AttackLimitUnless.unless = Nothing})
      blocking n = laying (CombatRestriction.CantBlockMoreThan LimitUnless.MkLimitUnless {LimitUnless.limit = Quantity.Literal (toInteger n), LimitUnless.comparison = Comparison.AtMost, LimitUnless.attackers = Nothing, LimitUnless.counting = Nothing, LimitUnless.unless = Nothing})
      bound s = case RuleAbilities.combatRestrictions (rules s) of
        [CombatRestriction.CantAttackMoreThan l] -> Just (AttackLimitUnless.limit l)
        [CombatRestriction.CantBlockMoreThan l] | Quantity.Literal n <- LimitUnless.limit l, n > 0 -> Integer.toNatural n
        _ -> Nothing
      number :: Grammar Natural.Natural
      number = Grammar.choice [Grammar.exactly "one creature" 1, Grammar.after (Grammar.partial Integer.toNatural (Just . toInteger) Number.several) " creatures"]
      said make literal = Grammar.embed make bound (Grammar.before "no more than " (Grammar.after number literal))
   in Grammar.choice
        [ said (attacking Nothing) " can attack each combat",
          said (attacking (Just (AttackLimitScope.Players yourself))) " can attack you each combat",
          said blocking " can block each combat",
          Grammar.exactly "you can't attack with an odd number of creatures" (laying (CombatRestriction.CantAttackOddly yourself))
        ]

-- | "Creatures with flying can't attack you or block creatures you control": a
-- rule on them and one on what they would block.
shunning :: Grammar Statics
shunning =
  let make (f, g) = foldMap Foldable.fold (sequenceA [ruling (Affected.Matching f) Nothing (CantAttackPlayers yourself (Set.singleton AttackTargetKind.OfPlayer)), ruling (Affected.Matching g) Nothing (CantBeBlocked PairwiseFrame.Counterpart f)])
      match s = case RuleAbilities.combatRestrictions (rules s) of
        [CombatRestriction.CantAttackPlayer a, CombatRestriction.CantBeBlockedBy b] | Affected.Matching f <- CantAttackPlayer.affected a, Affected.Matching g <- CantBeBlockedBy.affected b -> Just (f, g)
        _ -> Nothing
      creatures = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
   in Grammar.embed make match (Grammar.both (Grammar.after creatures " can't attack you or block ") creatures)

-- | "Creatures with power greater than the number of cards in your hand can't
-- attack", whose number the rule holds (CR 508.1c).
overgrown :: Grammar Statics
overgrown =
  let creatures = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
      barred (f, q) = mempty {rules = mempty {RuleAbilities.combatRestrictions = [CombatRestriction.CantAttack AffectedUnless.MkAffectedUnless {AffectedUnless.affected = Affected.Matching f, AffectedUnless.unless = Nothing, AffectedUnless.name = Nothing, AffectedUnless.amount = Just q}]}}
      match s = case RuleAbilities.combatRestrictions (rules s) of
        [CombatRestriction.CantAttack a] | Affected.Matching f <- AffectedUnless.affected a -> fmap ((,) f) (AffectedUnless.amount a)
        _ -> Nothing
      within q s = s {Scope.limit = Just q}
      restored s after = after {Scope.limit = Scope.limit s}
      measured =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens creatures,
            Grammar.parse = \s t -> do
              (f, after, rest) <- Grammar.parse creatures (within Nothing s) t
              q <- foldMap pure (Monad.join (Scope.limit after))
              pure ((f, q), restored s after, rest),
            Grammar.render = \s (f, q) -> fmap (fmap (restored s)) (Grammar.render creatures (within (Just q) s) f)
          }
   in Grammar.whereSaid ["than the number of "] (Grammar.embed barred match (Grammar.after measured " can't attack"))

-- | "If a creature you control attacks, ~ also attacks if able", "if ~ attacks,
-- all creatures you control attack if able" (CR 508.1d).
following :: Grammar Statics
following =
  let theirs = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)
      held f = f == Filter.IsSource || Foldable.any Noun.isHeld (Noun.conjuncts f)
      -- Whose creatures they are is said of both, or of neither.
      make (f, who) = mempty {rules = mempty {RuleAbilities.attackRequirements = [AttackRequirement.MkAttackRequirement {AttackRequirement.subject = who, AttackRequirement.object = Nothing, AttackRequirement.while = Nothing, AttackRequirement.ifAttacking = Just (Affected.Matching f), AttackRequirement.ifAttackingAmong = if held f then CandidateScope.SameController else CandidateScope.EveryCandidate, AttackRequirement.arity = RequirementArity.EachSubject}]}}
      match s = case RuleAbilities.attackRequirements (rules s) of
        [q] | Just (Affected.Matching f) <- AttackRequirement.ifAttacking q -> Just (f, AttackRequirement.subject q)
        _ -> Nothing
      itself = Affected.Matching Filter.IsSource
      every = Affected.Matching
      described = Grammar.embed every (\who -> case who of Affected.Matching f -> Just f; _ -> Nothing)
      creatures = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
      first g = Grammar.before "If " (Grammar.after g " attacks, ")
      other = Syntax.Cost.articled Noun.Permanent
      -- "All creatures that opponent controls".
      same = Grammar.partial (\f -> Just (every (Noun.conjunction (Noun.conjuncts f <> [theirs])))) (\who -> case who of Affected.Matching f | Foldable.elem theirs (Noun.conjuncts f) -> Just (Noun.conjunction (List.delete theirs (Noun.conjuncts f))); _ -> Nothing)
      opposed f = Foldable.elem theirs (Noun.conjuncts f)
   in Grammar.embed make match $
        Grammar.choice
          [ Grammar.both (first (Grammar.admitting (const (not . opposed)) other)) (Grammar.exactly (Reference.self <> " also attacks if able") itself),
            Grammar.both (first (Grammar.admitting (const (not . held)) other)) (Grammar.before "all " (Grammar.after (described (Grammar.admitting (const (not . held)) creatures)) " attack if able")),
            Grammar.both (first (Grammar.exactly Reference.self Filter.IsSource)) (Grammar.before "all " (Grammar.after (described creatures) " attack if able")),
            Grammar.both (first (Grammar.admitting (const opposed) other)) (Grammar.before "all " (Grammar.after (same creatures) " that opponent controls attack if able"))
          ]

-- | "Creatures can't attack you unless their controller pays {2} for each creature
-- they control that's attacking you" (CR 508.1h).
taxed :: Grammar Statics
taxed =
  let make (gate, ((who, kinds), price)) = do
        while_ <- traverse holding gate
        Just mempty {rules = mempty {RuleAbilities.attackCosts = [AttackCost.MkAttackCost {AttackCost.subject = who, AttackCost.perAttacker = price, AttackCost.scope = AttackCostScope.Protecting kinds, AttackCost.while = while_}]}}
      match s = case RuleAbilities.attackCosts (rules s) of
        [c] | AttackCostScope.Protecting kinds <- AttackCost.scope c -> Just (fmap While (AttackCost.while c), ((AttackCost.subject c, kinds), AttackCost.perAttacker c))
        _ -> Nothing
      among = Grammar.choice [besetting, Grammar.exactly " can't attack planeswalkers you control" (Set.singleton AttackTargetKind.OfPlaneswalker)]
      attacking = Grammar.choice (fmap Grammar.word [" for each creature they control that's attacking you", " for each of those creatures", " for each creature they control that's attacking a planeswalker you control"])
      paid :: Grammar PerCreature.PerCreature
      paid =
        Grammar.choice
          [ Grammar.partial (Just . fst) (\p -> Just (p, ())) (Grammar.both toll attacking),
            Grammar.embed (\((), q) -> PerCreature.Counted q) (\p -> case p of PerCreature.Counted q -> Just ((), q); _ -> Nothing) (Grammar.both (Grammar.before "{X}" attacking) (Grammar.before ", where X is " Count.amount))
          ]
      gated :: Grammar (Maybe Gate)
      gated = Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed Just id opening]
      -- "Each creature with a counter on it can't attack you unless its controller
      -- pays {X}, where X is the number of counters on that creature."
      own :: Grammar PerCreature.PerCreature
      own = Grammar.embed PerCreature.Counted (\p -> case p of PerCreature.Counted q -> Just q; _ -> Nothing) (Reference.speakingOf Trigger.attackingCreature Count.amount)
      taxing = Grammar.partial make (\s -> Monad.mfilter ((== Just s) . make) (match s))
   in Grammar.choice
        [ Grammar.mentioning " their controller pays " (taxing (Grammar.both gated (Grammar.both (Grammar.both (subject Oracle.Filter.Plural) among) (Grammar.before " unless their controller pays " paid)))),
          Grammar.mentioning " can't block " guarded,
          Grammar.mentioning " its controller pays {x}" (taxing (Grammar.both (Grammar.exactly "" Nothing) (Grammar.both (Grammar.both (subject Oracle.Filter.Singular) among) (Grammar.before " unless its controller pays {X}, where X is " own))))
        ]

-- | Whom creatures can't attack so (CR 508.1b): you, or what is yours too.
besetting :: Grammar (Set.Set AttackTargetKind.AttackTargetKind)
besetting =
  Grammar.choice
    [ Grammar.exactly " can't attack you" (Set.singleton AttackTargetKind.OfPlayer),
      Grammar.exactly " can't attack you or planeswalkers you control" (Set.fromList [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker])
    ]

-- | What each creature costs, "{2}" or "2 life" (CR 508.1h, CR 509.1d).
toll :: Grammar PerCreature.PerCreature
toll =
  let fixed (m, cs) = PerCreature.Fixed Cost.Type.MkCost {Cost.Type.mana = Just m, Cost.Type.components = cs}
      match p = case p of
        PerCreature.Fixed c -> fmap (\m -> (m, Cost.Type.components c)) (Cost.Type.mana c)
        _ -> Nothing
      life = CostComponent.PayLife . CostAmount.Fixed . Integer.toNaturalSaturating
   in Grammar.choice
        [ Grammar.embed (\m -> fixed (m, [])) (fmap fst . match) (Grammar.admitting (const (Foldable.notElem ManaSymbol.Variable . ManaCost.unwrap)) Syntax.Cost.mana),
          Grammar.embed (\n -> fixed (ManaCost.MkManaCost [], [life n])) (\p -> case match p of Just (_, [CostComponent.PayLife (CostAmount.Fixed n)]) -> Just (toInteger n); _ -> Nothing) (Grammar.after Grammar.digits " life")
        ]

-- | "As long as ~ is attacking, creatures can't block unless their controller pays
-- {1} for each of those creatures" (CR 509.1d), or can't block yours, "you" being
-- the source's controller (CR 109.5).
guarded :: Grammar Statics
guarded =
  let make (gate, ((who, whose), price)) = do
        while_ <- traverse holding gate
        Just mempty {rules = mempty {RuleAbilities.blockCosts = [BlockCost.MkBlockCost {BlockCost.subject = who, BlockCost.perBlocker = price, BlockCost.attackers = whose, BlockCost.frame = maybe PairwiseFrame.Counterpart (const PairwiseFrame.Source) whose, BlockCost.while = while_}]}}
      match s = case RuleAbilities.blockCosts (rules s) of
        [c] -> Just (fmap While (BlockCost.while c), ((BlockCost.subject c, BlockCost.attackers c), BlockCost.perBlocker c))
        _ -> Nothing
      yours_ = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
   in Grammar.partial make (\s -> Monad.mfilter ((== Just s) . make) (match s)) $
        Grammar.both
          (Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed Just id opening])
          ( Grammar.both
              (Grammar.both (subject Oracle.Filter.Plural) (Grammar.choice [Grammar.exactly " can't block" Nothing, Grammar.exactly " can't block creatures you control" (Just yours_)]))
              (Grammar.before " unless their controller pays " (Grammar.choice [Grammar.after toll " for each of those creatures", Grammar.after toll " for each blocking creature they control"]))
          )

-- | "Enchanted creature can't attack or block unless its controller pays {3}" (CR
-- 508.1h, CR 509.1d).
burdened :: Grammar Statics
burdened =
  let make ((f, both_), price) =
        let who = Affected.Matching f
         in mempty
              { rules =
                  mempty
                    { RuleAbilities.attackCosts = [AttackCost.MkAttackCost {AttackCost.subject = who, AttackCost.perAttacker = price, AttackCost.scope = AttackCostScope.EveryAttack, AttackCost.while = Nothing}],
                      RuleAbilities.blockCosts = Monad.guard both_ *> [BlockCost.MkBlockCost {BlockCost.subject = who, BlockCost.perBlocker = price, BlockCost.attackers = Nothing, BlockCost.frame = PairwiseFrame.Counterpart, BlockCost.while = Nothing}]
                    }
              }
      match s = case RuleAbilities.attackCosts (rules s) of
        [c] | Affected.Matching f <- AttackCost.subject c -> Just ((f, not (Foldable.null (RuleAbilities.blockCosts (rules s)))), AttackCost.perAttacker c)
        _ -> Nothing
      price_ =
        Grammar.choice
          [ Grammar.embed (\m -> PerCreature.Fixed Cost.Type.MkCost {Cost.Type.mana = Just m, Cost.Type.components = []}) (\p -> case p of PerCreature.Fixed c -> Cost.Type.mana c; _ -> Nothing) (Grammar.admitting (const (Foldable.notElem ManaSymbol.Variable . ManaCost.unwrap)) Syntax.Cost.mana),
            Grammar.embed PerCreature.Counted (\p -> case p of PerCreature.Counted q -> Just q; _ -> Nothing) (Grammar.before "{1} for each " (Count.counting Oracle.Filter.Singular))
          ]
   in Grammar.mentioning " its controller pays " . Grammar.embed make match $
        Grammar.both (Grammar.both host (Grammar.choice [Grammar.exactly " can't attack" False, Grammar.exactly " can't attack or block" True])) (Grammar.before " unless its controller pays " price_)

-- | "~ gets +0/+2 as long as you control a Plains, has flying as long as you
-- control an Island, and ...": several abilities, each while its own condition
-- holds.
chained :: Grammar [Modification] -> Grammar Statics
chained quotation =
  let one = Grammar.both (part quotation Oracle.Filter.Singular) (Grammar.before " as long as " Condition.condition)
      -- "Has lifelink if you control a Cleric, deathtouch if you control a Rogue".
      had = Scope.rarely (Grammar.both (unsaid (Text.pack "has ") (part quotation Oracle.Filter.Singular)) (Grammar.before " if " Condition.condition))
      unsaid verb g =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.anything,
            Grammar.parse = \s t -> Grammar.parse g s (verb <> t),
            Grammar.render = \s a -> Foldable.concatMap (\(w, after) -> foldMap (\rest -> [(rest, after)]) (Text.stripPrefix verb w)) (Grammar.render g s a)
          }
      make (who, tiers) = do
        Monad.guard (Foldable.length tiers > 1)
        as <- traverse (\(said, gate) -> traverse (either Just (const Nothing)) said >>= NonEmpty.nonEmpty >>= Just . while who (Just gate)) tiers
        Just mempty {changes = as}
      match s = do
        Monad.guard (Foldable.length (changes s) > 1 && s {changes = []} == mempty)
        who <- fmap StaticAbility.affected (Maybe.listToMaybe (changes s))
        tiers <- traverse (\a -> fmap ((,) (fmap Left (Foldable.toList (StaticAbility.modifications a)))) (StaticAbility.condition a)) (changes s)
        Just (who, tiers)
   in Grammar.partial make (\s -> Monad.mfilter ((== Just s) . make) (match s)) (Grammar.both (Grammar.after (subject Oracle.Filter.Singular) " ") (Grammar.choice [Grammar.listed "and" one, Grammar.mentioning " if " (Grammar.before "has " (Grammar.listed "and" had))]))

-- | "Each land gets +2/+2 as long as it's a creature."
animated :: Grammar [Modification] -> Grammar Statics
animated quotation =
  let creature = Filter.HasCardType CardType.Creature
      make (who, said) = do
        f <- matched who
        Monad.guard (Foldable.notElem creature (Noun.conjuncts f))
        ms <- traverse (either Just (const Nothing)) said >>= NonEmpty.nonEmpty
        let (nouns, qualifiers) = List.break Noun.isQualifier (Noun.conjuncts f)
        Just mempty {changes = [while (Affected.Matching (Noun.conjunction (nouns <> [creature] <> qualifiers))) Nothing ms]}
      matched a = case a of
        Affected.Matching f -> Just f
        _ -> Nothing
   in Grammar.partial make (const Nothing) (Grammar.after (Grammar.both (Grammar.after (subject Oracle.Filter.Singular) " ") (part quotation Oracle.Filter.Singular)) " as long as it's a creature")

-- | "Creatures you control are the chosen type. The same is true for creature
-- spells you control and creature cards you own that aren't on the battlefield."
everywhere :: Grammar [Modification] -> Grammar Statics
everywhere quotation =
  let heldBy holder = Filter.HeldBy holder (ControllerRelation.Related PlayerRelation.You)
      battlefield = Filter.IsInZone Zone.Battlefield
      controlled = Filter.And [heldBy Holder.Controller, Filter.Or [battlefield, Filter.IsInZone Zone.Stack]]
      owned = Filter.And [heldBy Holder.Owner, Filter.IsCard, Filter.Not battlefield]
      creatures = Affected.MatchingAnywhere (Filter.And [Filter.HasCardType CardType.Creature, Filter.Or [controlled, owned]])
      make ms = traverse (either Just (const Nothing)) ms >>= NonEmpty.nonEmpty >>= \changed -> Just mempty {changes = [while creatures Nothing changed]}
      match s = case changes s of
        [a] | StaticAbility.affected a == creatures -> Just (fmap Left (Foldable.toList (StaticAbility.modifications a)))
        _ -> Nothing
   in Grammar.partial
        make
        (\s -> Monad.mfilter ((== Just s) . make) (match s))
        (Grammar.before "creatures you control " (Grammar.after (part quotation Oracle.Filter.Plural) ". The same is true for creature spells you control and creature cards you own that aren't on the battlefield"))

-- | "Activated abilities of artifacts can't be activated unless they're mana
-- abilities" (CR 602.5).
inert :: Grammar Statics
inert =
  let matching = Grammar.embed Affected.Matching (\a -> case a of Affected.Matching f -> Just f; _ -> Nothing) (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural))
      hosted = Grammar.embed Affected.Matching (\a -> case a of Affected.Matching f -> Just f; _ -> Nothing) host
      -- A source may be in any zone (CR 109.2c).
      sources = Grammar.embed Affected.MatchingAnywhere (\a -> case a of Affected.MatchingAnywhere f -> Just f; _ -> Nothing) (Grammar.before "sources with the " Noun.chosenName)
      only_ s = case RuleAbilities.activationProhibitions (rules s) of
        [p] -> barring p
        _ -> Nothing
   in Grammar.embed
        (uncurry prohibiting)
        only_
        (Grammar.choice [Grammar.before "activated abilities of " (Grammar.both (Grammar.choice [sources, matching]) (Grammar.before " can't be activated" exempting)), Grammar.both (Grammar.after hosted "'s activated abilities can't be activated") exempting])

-- | "Unless they're mana abilities" (CR 605.1a).
exempting :: Grammar (Maybe AbilityKind.AbilityKind)
exempting = Grammar.choice [Grammar.exactly " unless they're mana abilities" (Just AbilityKind.NonManaAbility), Grammar.exactly "" Nothing]

-- | "You may choose not to untap ~ during your untap step" (CR 502.3).
elective :: Grammar Statics
elective =
  Grammar.exactly
    ("You may choose not to untap " <> Reference.self <> " during your untap step")
    mempty {rules = mempty {RuleAbilities.untapRestrictions = [UntapRestriction.MkUntapRestriction {UntapRestriction.affected = Affected.Matching Filter.IsSource, UntapRestriction.hold = UntapHold.Elective Nothing, UntapRestriction.while = Nothing}]}}

-- | "Damage isn't removed from creatures your opponents control during cleanup
-- steps" (CR 514.2).
lasting :: Grammar Statics
lasting =
  let make f = mempty {rules = mempty {RuleAbilities.rulePermissions = [RulePermission.MkRulePermission {RulePermission.affected = f, RulePermission.while = Nothing, RulePermission.waives = RuleWaiver.CleanupDamage, RulePermission.against = Nothing, RulePermission.attackers = Nothing}]}}
      match s = case RuleAbilities.rulePermissions (rules s) of
        [p] -> Just (RulePermission.affected p)
        _ -> Nothing
   in Grammar.embed make match (Grammar.before "damage isn't removed from " (Grammar.after (subject Oracle.Filter.Plural) " during cleanup steps"))

-- | "Untap all creatures you control during each other player's untap step" (CR
-- 502.3), and while what is so.
wakeful :: Grammar Statics
wakeful =
  let make (gate, f) = mempty {rules = mempty {RuleAbilities.untapRestrictions = [UntapRestriction.MkUntapRestriction {UntapRestriction.affected = Affected.Matching f, UntapRestriction.hold = UntapHold.DuringOthersSteps PlayerRelation.AnotherPlayer, UntapRestriction.while = gate}]}}
      match s = case RuleAbilities.untapRestrictions (rules s) of
        [u] | Affected.Matching f <- UntapRestriction.affected u -> Just (UntapRestriction.while u, f)
        _ -> Nothing
      gated = Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed Just id (Grammar.before "as long as " (Grammar.after Condition.condition ", "))]
      whom = Grammar.choice [itself, each (Reference.every "all " Oracle.Filter.Plural), each (Reference.every "each " Oracle.Filter.Singular)]
      itself :: Grammar Noun.Conjunct
      itself = Grammar.exactly Reference.self Filter.IsSource
      each :: Grammar ObjectRef.ObjectRef -> Grammar Noun.Conjunct
      each = Grammar.partial (\r -> case r of ObjectRef.EachMatching f -> Just f; _ -> Nothing) (Just . ObjectRef.EachMatching)
   in Grammar.embed make match (Grammar.both gated (Grammar.before "untap " (Grammar.after whom " during each other player's untap step")))

-- | Keywords a permanent has no use for: CR 702.8a, CR 702.40a, CR 702.51a, CR
-- 702.61a, CR 702.66a, CR 702.69a, CR 702.78a, CR 702.85a, CR 702.125a, CR
-- 702.126a and CR 702.132a.
asSpell :: [Keyword.Keyword]
asSpell = [Keyword.Flash, Keyword.Storm, Keyword.Convoke TapState.Tapped, Keyword.SplitSecond, Keyword.Delve, Keyword.Gravestorm, Keyword.Conspire, Keyword.Cascade, Keyword.Undaunted, Keyword.Improvise, Keyword.Assist]

-- | A static ability changing those permanents while the condition holds.
while :: Affected.Affected -> Maybe Condition.Type.Condition -> NonEmpty.NonEmpty Modification -> StaticAbility.StaticAbility Ability
while who gate ms =
  StaticAbility.MkStaticAbility
    { StaticAbility.affected = who,
      StaticAbility.condition = gate,
      StaticAbility.functionsFrom = Set.empty,
      StaticAbility.lingers = Nothing,
      StaticAbility.name = Nothing,
      StaticAbility.characteristicDefining = False,
      StaticAbility.modifications = ms
    }

-- | "This spell has flash as long as you control a Spirit", which counts wherever
-- the card may be cast from (CR 601.3d), and on the battlefield where it can be
-- there, but that of an Aura says it of the spell alone.
ambushing :: Grammar Statics
ambushing =
  let zones s = Set.fromList (filter (\z -> z /= Zone.Ante && (z /= Zone.Battlefield || Scope.permanent s && Foldable.null (Scope.host s))) [minBound .. maxBound])
      make s gate = mempty {changes = [(while (Affected.MatchingAnywhere Filter.IsSource) (Just gate) (NonEmpty.singleton (Modification.GainKeyword Keyword.Flash))) {StaticAbility.functionsFrom = zones s}]}
      match s x = case changes x of
        [a] | Just gate <- StaticAbility.condition a, x == make s gate -> Just gate
        _ -> Nothing
      worded s = Grammar.embed (make s) (match s) (Grammar.before (Reference.self <> " has flash as long as ") Condition.condition)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting [Reference.self <> " has flash as long as "],
          Grammar.parse = \s -> Grammar.parse (worded s) s,
          Grammar.render = \s -> Grammar.render (worded s) s
        }

-- | Whom "can't be blocked" leaves out: no words for every creature, " by
-- creatures with flying", " except by Walls" (CR 509.1b).
blockers :: Grammar Noun.Conjunct
blockers = Grammar.choice [Grammar.exactly "" (Filter.And []), Grammar.before " by " combatants, excepted (Grammar.before " except by " combatants)]

excepted :: Grammar Noun.Conjunct -> Grammar Noun.Conjunct
excepted = Grammar.embed Filter.Not (\f -> case f of Filter.Not g -> Just g; _ -> Nothing)

-- | Creatures as a rule on who blocks whom names them: "Walls", "creatures with
-- flying or reach".
combatants :: Grammar Noun.Conjunct
combatants =
  let creature = Filter.HasCardType CardType.Creature
      -- What attacks or blocks is a creature (CR 508.1a, CR 509.1a), so nothing
      -- says so but of a token.
      unsaid fs = if Foldable.elem Filter.IsToken fs then fs else filter (/= creature) fs
      described :: Grammar Noun.Conjunct
      described =
        Grammar.partials
          [ (Just . Noun.conjunction . unsaid, Just . (<> [creature]) . Noun.conjuncts),
            (const Nothing, Just . Noun.conjuncts)
          ]
          (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
      either_ =
        Grammar.partial
          (\ks -> Monad.guard (Foldable.length ks > 1) *> Just (Filter.Or (fmap Filter.HasKeyword ks)))
          (\f -> case f of Filter.Or fs | Foldable.length fs > 1 -> traverse (\g -> case g of Filter.HasKeyword k -> Just k; _ -> Nothing) fs; _ -> Nothing)
          (Grammar.before "creatures with " (Grammar.listed "or" Noun.keyword))
   in Grammar.choice [Grammar.admitting (const (/= Filter.And [])) described, either_]

-- | One thing said of the subject.
part :: Grammar [Modification] -> Oracle.Filter.Number -> Grammar [Either Modification Rule]
part quotation number =
  Reference.wanting $
    let loses = case number of
          Oracle.Filter.Singular -> "loses "
          Oracle.Filter.Plural -> "lose "
        (gets, more, has) = case number of
          Oracle.Filter.Singular -> ("gets ", ["gets an additional ", "also gets "], "has ")
          Oracle.Filter.Plural -> ("get ", ["get an additional ", "also get "], "have ")
        (is, whose, them) = case number of
          Oracle.Filter.Singular -> ("is ", "its", "it")
          Oracle.Filter.Plural -> ("are ", "their", "them")
        (crews, saddles, stations) = case number of
          Oracle.Filter.Singular -> ("crews", "saddles", "stations")
          Oracle.Filter.Plural -> ("crew", "saddle", "station")
        (attacks, blocks, stays, their, it) = case number of
          Oracle.Filter.Singular -> ("attacks", "blocks", "doesn't", "its controller's untap step", "it")
          Oracle.Filter.Plural -> ("attack", "block", "don't", "their controllers' untap steps", "they")
        stated :: String -> Rule -> Grammar [Either Modification Rule]
        stated literal = Grammar.only . rule . Grammar.exactly literal
        -- Whom it blocks is another's only by a rule on that ('outmatched').
        theirs = Grammar.admitting (const (Foldable.all (not . Noun.isHeld) . Noun.conjuncts))
        change :: Grammar Modification -> Grammar (Either Modification Rule)
        change = Grammar.embed Left (either Just (const Nothing))
        rule :: Grammar Rule -> Grammar (Either Modification Rule)
        rule = Grammar.embed Right (either (const Nothing) Just)
        resized :: Grammar Modification
        resized =
          Grammar.embed
            (\(p, t) -> Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (bounded p) (bounded t)))
            (\m -> case m of Modification.ModifyPowerToughness c -> Just (unbounded (ModifyPowerToughness.power c), unbounded (ModifyPowerToughness.toughness c)); _ -> Nothing)
            Number.change
        bounded = Count.nonNegative . located
        unbounded q = case q of
          Quantity.Arithmetic (Arithmetic.Negate n) -> Quantity.Arithmetic (Arithmetic.Negate (unbounded n))
          Quantity.Arithmetic (Arithmetic.NonNegative n) -> unlocated n
          _ -> unlocated q
        -- "Gets +1/+0 for each artifact you control".
        scaled :: Grammar Modification
        scaled =
          Grammar.partial
            (fmap (uncurry sized) . Count.resized located)
            (\m -> case m of Modification.ModifyPowerToughness c -> Monad.mfilter ((\q -> located (unlocated q) == q) . snd) (Count.unresized (ModifyPowerToughness.power c, ModifyPowerToughness.toughness c)) >>= Just . fmap unlocated; _ -> Nothing)
            (Grammar.both Number.change (Grammar.before " for each " (Count.counting Oracle.Filter.Singular)))
        -- "Gets +1/+1 for each of its colors": its own, whatever gets this.
        owned :: Grammar Modification
        owned =
          let counters noun = Grammar.embed Quantity.ObjectCounters (\q -> case q of Quantity.ObjectCounters k -> Just k; _ -> Nothing) (Grammar.after CounterWord.counterKind (noun <> them))
              -- "It" is the source where that is what gets this.
              own = Grammar.admitting (\s _ -> Foldable.notElem Target.selfSlot (Scope.antecedent s)) $ Grammar.choice [Grammar.exactly ("of " <> whose <> " colors") (Quantity.Measure Measure.ColorCount), Grammar.exactly ("of " <> whose <> " creature types") (Quantity.Measure Measure.CreatureTypeCount), counters " counter on "]
           in Grammar.partial
                (fmap (uncurry sized) . Count.resized id)
                (\m -> case m of Modification.ModifyPowerToughness c -> Count.unresized (ModifyPowerToughness.power c, ModifyPowerToughness.toughness c); _ -> Nothing)
                (Grammar.both Number.change (Grammar.before " for each " own))
        -- The source's counters and intensity, whatever else gets this for them.
        located q = case q of
          Quantity.Arithmetic (Arithmetic.Negate n) -> Quantity.Arithmetic (Arithmetic.Negate (located n))
          Quantity.ObjectCounters _ -> Count.ofSource q
          Quantity.ObjectCountersOfAnyKind -> Count.ofSource q
          Quantity.Intensity -> Count.ofSource q
          _ -> q
        unlocated q = case q of
          Quantity.Count c | Aggregation.Total n <- Count.Type.aggregation c, located n == q -> n
          _ -> q
        sized p t = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness p t)
        -- CR 702.122a, CR 702.171a, CR 702.184a: "crews Vehicles as though its power were 2
        -- greater".
        tapped :: Grammar Modification
        tapped =
          let vehicles = (TapKeyword.Crew, Filter.HasSubtype (Subtype.Listed ListedSubtype.Vehicle))
              mounts = (TapKeyword.Saddle, Filter.HasSubtype (Subtype.Listed ListedSubtype.Mount))
              whom :: Grammar (Map.Map TapKeyword.TapKeyword Noun.Conjunct)
              permanents = (TapKeyword.Station, Filter.And [])
              whom = Grammar.choice [Grammar.exactly (crews <> " Vehicles") (Map.fromList [vehicles]), Grammar.exactly (crews <> " Vehicles and " <> stations <> " permanents") (Map.fromList [vehicles, permanents]), Grammar.exactly (saddles <> " Mounts and " <> crews <> " Vehicles") (Map.fromList [mounts, vehicles])]
              greater, instead :: Grammar TapCount.TapCount
              greater = Grammar.embed (TapCount.GreaterBy . Integer.toNaturalSaturating) (\c -> case c of TapCount.GreaterBy n -> Just (toInteger n); _ -> Nothing) (Grammar.before (" as though " <> whose <> " power were ") (Grammar.after Grammar.digits " greater"))
              instead = Grammar.exactly (" using " <> whose <> " toughness rather than " <> whose <> " power") TapCount.UsingToughness
           in Grammar.embed (uncurry Modification.TapsCounting) (\m -> case m of Modification.TapsCounting ks c -> Just (ks, c); _ -> Nothing) (Grammar.both whom (Grammar.choice [greater, instead]))
        numbered comparison = Grammar.embed (BlockedByOnly comparison) (\r -> case r of BlockedByOnly _ n -> Just n; _ -> Nothing)
        changed :: Grammar [Modification] -> Grammar [Either Modification Rule]
        changed = Grammar.partial (Just . fmap Left) (traverse (either Just (const Nothing)))
        spared = Grammar.partial (Just . fmap Modification.GainKeyword) (traverse (\m -> case m of Modification.GainKeyword k -> Just k; _ -> Nothing)) sparing
     in Grammar.choice
          [ Grammar.only (change (Grammar.before gets scaled)),
            Grammar.only (change (Grammar.before gets (Grammar.embed Modification.ModifyPowerToughness (\m -> case m of Modification.ModifyPowerToughness c -> Just c; _ -> Nothing) PhraseBook.changes))),
            Grammar.only (change (Grammar.before gets owned)),
            Grammar.only (change tapped),
            Grammar.only (change (Grammar.before has lent)),
            Grammar.only (Grammar.choice (Grammar.before gets (change resized) : fmap (\literal -> Scope.rarely (Grammar.before literal (change resized))) more)),
            Grammar.before has (changed (Grammar.choice [Becoming.granted quotation, spared])),
            Grammar.only (Grammar.before is (change (becoming number))),
            -- CR 701.15.
            Grammar.only (Grammar.before is (change (Grammar.exactly "goaded" (Modification.Goaded Nothing)))),
            -- CR 612.8.
            Grammar.only (Grammar.before is (change (Grammar.embed (Modification.SetName ChangeMode.Replace . NameSource.Printed) (\m -> case m of Modification.SetName ChangeMode.Replace (NameSource.Printed name) -> Just name; _ -> Nothing) (Grammar.before "named " Reference.cardName)))),
            Grammar.before is (being quotation number),
            Grammar.only (Grammar.before has (change (Becoming.based (Grammar.choice [Grammar.exactly "its mana value" (Quantity.Measure Measure.ManaValue), Count.amount])))),
            -- CR 113.11.
            Grammar.only (change (Grammar.exactly (loses <> "all abilities, can't gain abilities") (Modification.CantHaveAbilities Nothing))),
            Grammar.before loses (changed Becoming.losing),
            Grammar.exactly "can't attack or block" [Right CantAttack, Right CantBlock],
            Grammar.exactly "can't attack or block alone" [Right (CantAttackAlone Nothing 1), Right (CantBlockAlone Nothing 1)],
            Grammar.exactly (attacks <> " or " <> blocks <> " each combat if able") [Right MustAttack, Right MustBlock],
            Grammar.only (rule (Grammar.embed CantActivate (\r -> case r of CantActivate k -> Just k; _ -> Nothing) (Grammar.before (whose <> " activated abilities can't be activated") exempting))),
            Grammar.only (change (sturdy number)),
            Grammar.only (change (Grammar.exactly (case number of Oracle.Filter.Singular -> "isn't a creature"; Oracle.Filter.Plural -> "aren't creatures") (Modification.LoseCardType CardType.Creature))),
            Grammar.embed (\f -> [Right (CantBlockThese f), Right (CantBeBlocked PairwiseFrame.Counterpart f)]) (\rs -> case rs of Right (CantBlockThese f) : _ -> Just f; _ -> Nothing) (Grammar.before "can't block or be blocked by " combatants),
            Grammar.exactly "can't attack, block, or crew Vehicles" [Right CantAttack, Right CantBlock, Right (CantPay KeywordCostPart.Crew)],
            stated "can't crew Vehicles" (CantPay KeywordCostPart.Crew),
            stated "can't be beamed up" (CantPay KeywordCostPart.BeamMeUp),
            stated "can't be sacrificed" (Restricted RestrictedAction.Sacrifice),
            stated "can't be turned face up" (Restricted RestrictedAction.TurnFaceUp),
            stated "can't transform" (Restricted RestrictedAction.Transform),
            stated "can't become suspected" (Restricted (RestrictedAction.BecomeDesignated Designation.Suspected)),
            stated "can't become untapped" (StaysTapped Always),
            -- CR 303.4b, CR 301.5a.
            stated "can't be enchanted" (CantBeAttached (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura))),
            stated "can't be enchanted by other Auras" (CantBeAttached (Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura), Filter.Not Filter.IsSource])),
            stated "can't be equipped" (CantBeAttached (Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment))),
            stated ("can't have counters put on " <> them) (CantHaveCounters Nothing),
            Grammar.only (rule (Grammar.embed (CantHaveCounters . Just) (\r -> case r of CantHaveCounters kind -> kind; _ -> Nothing) (Grammar.before "can't have " (Grammar.after CounterWord.counterKind (" counters put on " <> them))))),
            Grammar.only (rule (Grammar.before (case number of Oracle.Filter.Singular -> "can't be the target of "; Oracle.Filter.Plural -> "can't be the targets of ") aiming)),
            stated "can't attack" CantAttack,
            stated "can't block" CantBlock,
            stated "can't attack you" (CantAttackPlayers yourself (Set.singleton AttackTargetKind.OfPlayer)),
            Grammar.exactly "can't attack a player it has already attacked this turn" [Right (CantAttackPlayers (PlayerScope.NamedBySource SourcePlayer.AttackedThisTurn) (Set.singleton AttackTargetKind.OfPlayer))],
            stated "can't attack you or planeswalkers you control" (CantAttackPlayers yourself (Set.fromList [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker])),
            stated "can't attack its owner or planeswalkers its owner controls" (CantAttackPlayers (PlayerScope.NamedBySource SourcePlayer.Owner) (Set.fromList [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker])),
            stated "can't attack alone" (CantAttackAlone Nothing 1),
            stated "can't block alone" (CantBlockAlone Nothing 1),
            -- CR 508.1c, CR 509.1b.
            Grammar.mentioning " also attacks" (Grammar.only (rule (Grammar.embed (\f -> CantAttackAlone (Just f) 1) (\r -> case r of CantAttackAlone f _ -> f; _ -> Nothing) (Grammar.before "can't attack unless " (Grammar.after companion " also attacks"))))),
            Grammar.mentioning " also blocks" (Grammar.only (rule (Grammar.embed (\f -> CantBlockAlone (Just f) 1) (\r -> case r of CantBlockAlone f _ -> f; _ -> Nothing) (Grammar.before "can't block unless " (Grammar.after companion " also blocks"))))),
            Grammar.only (rule (Grammar.embed (CantAttackAlone Nothing . Integer.toNaturalSaturating) (\r -> case r of CantAttackAlone _ n | n > 1 -> Just (toInteger n); _ -> Nothing) (Grammar.before "can't attack unless at least " (Grammar.after Number.several " other creatures attack")))),
            Grammar.only (rule (Grammar.embed (CantBlockAlone Nothing . Integer.toNaturalSaturating) (\r -> case r of CantBlockAlone _ n | n > 1 -> Just (toInteger n); _ -> Nothing) (Grammar.before "can't block unless at least " (Grammar.after Number.several " other creatures block")))),
            Grammar.only (rule (Grammar.embed (CantBeBlocked PairwiseFrame.Counterpart) (\r -> case r of CantBeBlocked _ f -> Just f; _ -> Nothing) (Grammar.before "can't be blocked" blockers))),
            stated "can't be blocked by creatures with greater power" (CantBeBlocked PairwiseFrame.Source (outpowered Comparison.GreaterThan)),
            stated "can't be blocked by more than one creature" (BlockedByOnly Comparison.AtMost 1),
            Grammar.only (rule (numbered Comparison.AtMost (Grammar.before "can't be blocked by more than " (Grammar.after Number.several " creatures")))),
            Grammar.only (rule (numbered Comparison.AtLeast (Grammar.before "can't be blocked except by " (Grammar.after Number.several " or more creatures")))),
            Grammar.only (rule (Grammar.embed CantBlockThese (\r -> case r of CantBlockThese f -> Just f; _ -> Nothing) (theirs (Grammar.choice [Grammar.before "can block only " (excepted combatants), Grammar.before "can't block " combatants])))),
            stated (attacks <> " each combat if able") MustAttack,
            stated (blocks <> " each combat if able") MustBlock,
            stated "must be blocked if able" (MustBeBlocked Nothing (RequiredBlockers.AtLeast 1)),
            Grammar.only (rule (Grammar.embed (\f -> MustBeBlocked (Just f) (RequiredBlockers.AtLeast 1)) (\r -> case r of MustBeBlocked f _ -> f; _ -> Nothing) (Grammar.before "must be blocked by " (Grammar.after contender " if able")))),
            Grammar.only (rule (Grammar.embed (MustBeBlocked Nothing . RequiredBlockers.AtLeast . Integer.toNaturalSaturating) (\r -> case r of MustBeBlocked _ (RequiredBlockers.AtLeast n) | n > 1 -> Just (toInteger n); _ -> Nothing) (Grammar.before "must be blocked by " (Grammar.after Number.several " or more creatures if able")))),
            stated "all creatures able to block it do so" (Lures Nothing),
            stated "can block an additional creature each combat" (BlocksMore (Just (Quantity.Literal 1))),
            Grammar.only (rule (Grammar.embed (BlocksMore . Just . Quantity.Literal) (\r -> case r of BlocksMore (Just (Quantity.Literal n)) -> Just n; _ -> Nothing) (Grammar.before "can block an additional " (Grammar.after Number.several " creatures each combat")))),
            stated "can block any number of creatures" (BlocksMore Nothing),
            stated ("can attack as though " <> it <> " didn't have defender") (Waived RuleWaiver.Defender Nothing),
            -- CR 302.6.
            stated ("can attack as though " <> it <> " had haste") (Waived RuleWaiver.AttackSickness Nothing),
            stated "can attack your opponents and planeswalkers your opponents control as though those creatures had haste" (Waived RuleWaiver.AttackSickness (Just AimedAt.MkAimedAt {AimedAt.defenders = AimedPlayers.Scoped (PlayerScope.Related PlayerRelation.Opponent), AimedAt.kinds = Set.fromList [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker], AimedAt.permanents = Nothing})),
            stated "can block creatures with shadow as though they didn't have shadow" (Waived (RuleWaiver.ShadowEvasion BlockRole.Attacker) Nothing),
            stated ("can block creatures with shadow as though " <> it <> " had shadow") (Waived (RuleWaiver.ShadowEvasion BlockRole.Blocker) Nothing),
            Grammar.only (rule (Grammar.before (stays <> " untap during ") (Grammar.choice [Grammar.exactly "your untap step" (StaysTapped Yours), Grammar.exactly their (StaysTapped Controllers)])))
          ]

-- | One creature that attacks or blocks beside the subject, whose own power is
-- what one is greater than: "a black or green creature".
companion :: Grammar Noun.Conjunct
companion = Grammar.choice [Grammar.exactly "a creature with greater power" (Filter.Measures (Measures.MkMeasures Measure.Power Comparison.GreaterThan (Operand.OfSource Measure.Power))), contender]

-- | One that attacks or blocks, and so a creature whatever else it is (CR 508.1a,
-- CR 509.1a): "a Dalek".
contender :: Grammar Noun.Conjunct
contender =
  let creature = Filter.HasCardType CardType.Creature
   in Grammar.partials
        [ (Just . Noun.conjunction . filter (/= creature) . Noun.conjuncts, Just . Noun.conjunction . (<> [creature]) . Noun.conjuncts),
          (const Nothing, Just)
        ]
        (Syntax.Cost.articled Noun.Permanent)

-- | "All activated abilities of all creature cards exiled with ~" (CR 607.2a).
lent :: Grammar Modification
lent =
  let make f = Modification.GainCardAbilities CardAbilities.MkCardAbilities {CardAbilities.from = LentCards.InExile, CardAbilities.cards = f, CardAbilities.triggered = False, CardAbilities.only = Nothing, CardAbilities.loyalty = Nothing, CardAbilities.restrictions = []}
      match m = case m of
        Modification.GainCardAbilities c -> Monad.mfilter ((== m) . make) (Just (CardAbilities.cards c))
        _ -> Nothing
   in Grammar.embed make match (Grammar.before "all activated abilities of all " (Exiled.described Oracle.Filter.Plural))

-- | "Blue or black spells", "spells or abilities your opponents control",
-- "abilities from artifact sources": what can't target something (CR 101.2).
aiming :: Grammar Rule
aiming =
  let abilities = Set.fromList [StackObjectKind.ActivatedAbility, StackObjectKind.TriggeredAbility]
      every = Set.insert StackObjectKind.Spell abilities
      theirs = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)
      said kinds = Grammar.embed (CantBeTargeted kinds) (\r -> case r of CantBeTargeted _ f -> Just f; _ -> Nothing)
      whose, sources, typed :: Grammar Noun.Conjunct
      whose = Grammar.choice [Grammar.exactly "" (Filter.And []), Grammar.exactly " your opponents control" theirs]
      spells = Grammar.embed (\(fs, held) -> Noun.conjunction (fs <> Noun.conjuncts held)) (\f -> let (held, fs) = List.partition (== theirs) (Noun.conjuncts f) in Just (fs, Noun.conjunction held)) (Grammar.both (Noun.phrase Noun.Spell Oracle.Filter.Plural) whose)
      colored negated c = (if negated then Filter.Not else id) (Filter.HasColor c)
      sources =
        Grammar.spelled $ do
          c <- Color.five
          (prefix, negated) <- [("", False), ("non", True)]
          let w = Text.pack prefix <> Oracle.Filter.color c
          pure (w <> Text.pack " spells or abilities from " <> w <> Text.pack " sources", colored negated c)
      typed = Grammar.before "abilities from " (Grammar.after (Grammar.spelled (fmap (\t -> (Oracle.Filter.cardType Oracle.Filter.Singular t, Filter.HasCardType t)) [minBound .. maxBound])) " sources")
   in Grammar.choice
        [ said every (Grammar.before "spells or abilities" whose),
          said every sources,
          said abilities (Grammar.before "abilities" whose),
          said abilities typed,
          said (Set.singleton StackObjectKind.Spell) spells
        ]

-- | "Assigns combat damage equal to its toughness rather than its power",
-- "equal to its mana value" (CR 510.1a).
sturdy :: Oracle.Filter.Number -> Grammar Modification
sturdy number =
  let (assigns, whose) = case number of
        Oracle.Filter.Singular -> ("assigns", "its")
        Oracle.Filter.Plural -> ("assign", "their")
      equal (word, measure) = Grammar.exactly (assigns <> " combat damage equal to " <> whose <> " " <> word <> " rather than " <> whose <> " power") (Modification.AssignCombatDamage (CombatDamageAmount.EqualTo measure))
      -- CR 107.1b.
      positive :: [Grammar Modification]
      positive = fmap (\theirs -> Grammar.exactly (assigns <> " combat damage as though " <> theirs <> " power were positive") (Modification.AssignCombatDamage CombatDamageAmount.PowerAsPositive)) (whose : (Monad.guard (number == Oracle.Filter.Singular) *> ["her", "his", "their"]))
   in Grammar.choice (fmap equal [("toughness", Measure.Toughness), ("mana value", Measure.ManaValue)] <> take 1 positive <> fmap Scope.rarely (drop 1 positive))

-- | "The chosen color", "the chosen type in addition to its other types": what
-- the source chose as it entered (CR 105.3, CR 205.1b).
becoming :: Oracle.Filter.Number -> Grammar Modification
becoming number =
  let their = case number of
        Oracle.Filter.Singular -> "its"
        Oracle.Filter.Plural -> "their"
      mode noun = Grammar.choice [Grammar.exactly (" in addition to " <> their <> " other " <> noun) ChangeMode.InAddition, Grammar.exactly "" ChangeMode.Replace]
      typed family =
        Noun.having (Set.member (Scope.Subtype family)) $
          Grammar.embed
            (\m -> Modification.ChosenSubtype ChoiceOrdinal.First m family)
            (\m -> case m of Modification.ChosenSubtype _ how _ -> Just how; _ -> Nothing)
            (Grammar.choice (Grammar.before "the chosen type" (mode "types") : (Monad.guard (family == SubtypeFamily.CreatureType) *> [Grammar.before "the chosen creature type" (mode "types")])))
      -- Of two chosen (CR 607.2d).
      second :: Grammar Modification
      second = Noun.having (Set.member (Scope.Subtype SubtypeFamily.BasicLandType)) (Grammar.exactly "the second chosen type" (Modification.ChosenSubtype ChoiceOrdinal.Second ChangeMode.Replace SubtypeFamily.BasicLandType))
   in Grammar.choice
        ( Noun.having
            (Set.member Scope.Color)
            (Grammar.embed Modification.ChosenColor (\m -> case m of Modification.ChosenColor how -> Just how; _ -> Nothing) (Grammar.before "the chosen color" (mode "colors")))
            : second
            : fmap typed [minBound .. maxBound]
        )

-- | "Protection from white. This effect doesn't remove ~" (CR 702.16n).
sparing :: Grammar [Keyword.Keyword]
sparing =
  let held relation = Filter.HeldBy Holder.Controller (ControllerRelation.Related relation)
      -- CR 702.16p.
      already = Filter.And [Filter.Or [Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura), Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment)], held PlayerRelation.You, Filter.AttachedNoLaterThanSource]
      spared :: Grammar Noun.Conjunct
      spared =
        Grammar.choice
          [ Grammar.exactly Reference.self Filter.IsSource,
            Grammar.exactly "Auras" (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)),
            Grammar.exactly "Auras and Equipment you control that are already attached to it" already
          ]
      make (ks, f) = case ks of
        [Keyword.Protection p] | Maybe.isNothing (Protection.spares p) -> Just [Keyword.Protection p {Protection.spares = Just f}]
        _ -> Nothing
      match ks = case ks of
        [Keyword.Protection p] -> fmap ((,) [Keyword.Protection p {Protection.spares = Nothing}]) (Protection.spares p)
        _ -> Nothing
   in Grammar.partial make match (Grammar.both (Syntax.Keyword.several "and") (Grammar.before ". This effect doesn't remove " spared))

-- | The permanents a sentence is about (CR 611.3a).
subject :: Oracle.Filter.Number -> Grammar Affected.Affected
subject number =
  let -- What the enchanted player controls has an affected of its own.
      theirs = Filter.HeldBy Holder.Controller (ControllerRelation.NamedBySource SourcePlayer.Enchanted)
      whichever f
        | Foldable.elem theirs (Noun.conjuncts f) = Affected.AttachedPlayerControls (Noun.conjunction (List.delete theirs (Noun.conjuncts f)))
        | otherwise = Affected.Matching f
      matching =
        Grammar.embed
          whichever
          ( \a -> case a of
              Affected.Matching f -> Just f
              Affected.AttachedPlayerControls f -> Just (Noun.conjunction (Noun.conjuncts f <> [theirs]))
              _ -> Nothing
          )
      itself :: Grammar SlotName.SlotName -> Grammar Noun.Conjunct
      itself = Grammar.partial (\slot -> Monad.guard (slot == Target.selfSlot) *> Just Filter.IsSource) (\f -> Monad.guard (f == Filter.IsSource) *> Just Target.selfSlot)
      each :: Grammar ObjectRef.ObjectRef -> Grammar Noun.Conjunct
      each = Grammar.partial (\r -> case r of ObjectRef.EachMatching f -> Just f; _ -> Nothing) (Just . ObjectRef.EachMatching)
      exactlyOne =
        let one s = Grammar.choice (foldMap (pure . Grammar.exactly "that creature") (Scope.lone s))
         in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["that creature"], Grammar.parse = \s t -> Grammar.parse (one s) s t, Grammar.render = \s f -> Grammar.render (one s) s f}
      -- "Saproling creatures and other Treefolk creatures": the source only as one
      -- of the first.
      besides =
        let phrase = Noun.phrase Noun.Permanent number
            other = Filter.Not Filter.IsSource
            make (as, bs) = let shared = List.intersect as bs in Monad.guard (as /= shared && bs /= shared) *> Just (Filter.And (shared <> [Filter.Or [Noun.conjunction (as List.\\ shared), Filter.And (other : (bs List.\\ shared))]]))
            match f = case List.unsnoc (Noun.conjuncts f) of
              Just (shared, Filter.Or [a, Filter.And (g : bs)]) | g == other -> Just (Noun.conjuncts a <> shared, bs <> shared)
              _ -> Nothing
         in Grammar.embed (Maybe.fromMaybe (Filter.And []) . make) match (Grammar.admitting (const (Maybe.isJust . make)) (Grammar.both (Grammar.after phrase " and other ") phrase))
      -- "~ and enchanted creature each".
      withHost :: Grammar Noun.Conjunct
      withHost = Grammar.partial (\f -> Just (Filter.Or [Filter.IsSource, f])) (\f -> case f of Filter.Or [Filter.IsSource, g] -> Just g; _ -> Nothing) (Grammar.before (Reference.self <> " and ") (Grammar.after host " each"))
      described a = case a of
        Affected.Matching f -> (if Foldable.elem (Filter.HasAttached Filter.IsSource) (Noun.conjuncts f) then \s -> s {Scope.housed = True, Scope.antecedent = [], Scope.kinds = Set.delete (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)) (Scope.kinds s)} else id) . Reference.bearing (Noun.conjuncts f)
        _ -> id
   in Reference.noting described . matching . Grammar.choice $ case number of
        Oracle.Filter.Singular -> [itself Reference.source, itself (Reference.pronoun "it"), host, each (Reference.every "each " number), exactlyOne, Noun.chosenObject]
        Oracle.Filter.Plural -> [each (Reference.every "" number), each (Reference.every "all " number), besides, withHost]

-- | "Enchanted creature": what the source is attached to, while it is that (CR
-- 303.4m).
host :: Grammar Noun.Conjunct
host =
  let attached = Filter.HasAttached Filter.IsSource
      described =
        Grammar.partial
          (\fs -> Just (Noun.conjunction (fs <> [attached])))
          (\f -> let fs = Noun.conjuncts f in Monad.guard (Foldable.elem attached fs) *> Just (filter (/= attached) fs))
          (Noun.phrase Noun.Permanent Oracle.Filter.Singular)
      openings = fmap Text.pack ["enchanted ", "equipped ", "fortified "]
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting (fmap Text.unpack openings),
          Grammar.parse = \s t -> do
            rest <- foldMap (\w -> Attempt.strip w t) openings
            Grammar.parse described s rest,
          Grammar.render = \s f -> do
            named <- take 1 (filter (\w -> Foldable.any (Text.isPrefixOf w) (Scope.host s)) openings)
            fmap (Bifunctor.first (named <>)) (Grammar.render described s f)
        }

-- | "Pay 3 life. If you don't, it enters tapped" (CR 614.1c).
charged :: Grammar (EntryRewrite.EntryRewrite Ability Effect)
charged =
  let life = Grammar.partial (\n -> Monad.guard (n > 0) *> Just (EntryPrice.PayLife (Integer.toNaturalSaturating n))) (\p -> case p of EntryPrice.PayLife n -> Just (toInteger n); _ -> Nothing) (Grammar.before "pay " (Grammar.after Grammar.digits " life"))
      revealed = Grammar.embed EntryPrice.Reveal (\p -> case p of EntryPrice.Reveal f -> Just f; _ -> Nothing) (Grammar.before "reveal " (Grammar.after (Syntax.Cost.articled Noun.Card) " from your hand"))
   in Grammar.embed
        (\p -> EntryRewrite.OrTapped OrTapped.MkOrTapped {OrTapped.price = p, OrTapped.unless = Nothing, OrTapped.counters = Nothing})
        (\r -> case r of EntryRewrite.OrTapped o -> Just (OrTapped.price o); _ -> Nothing)
        (Grammar.partial (Just . fst) (\p -> Just (p, ())) (Grammar.both (Grammar.choice [life, revealed]) (Grammar.choice [Grammar.word ". If you don't, it enters tapped", Grammar.word (". If you don't, " <> Reference.self <> " enters tapped")])))

-- | The source's own entering, changed (CR 614.1d, CR 723.3a).
entering :: Grammar [Modification] -> Grammar Replacement
entering quotation =
  let make = making Filter.IsSource
      making whom (rewrite, gate) =
        PrintedReplacement.MkPrintedReplacement
          { PrintedReplacement.condition = gate,
            PrintedReplacement.effect = ReplacementEffect.EntryR EntryR.MkEntryR {EntryR.matching = whom, EntryR.rewrite = rewrite},
            PrintedReplacement.functionsFrom = Set.empty,
            PrintedReplacement.name = Nothing
          }
      match r = case PrintedReplacement.effect r of
        ReplacementEffect.EntryR e -> Just (EntryR.rewrite e, PrintedReplacement.condition r)
        _ -> Nothing
      tapped = EntryRewrite.EntersTapState TapState.Tapped
      always :: Grammar a -> Grammar (a, Maybe Condition.Type.Condition)
      always = Grammar.partial (\r -> Just (r, Nothing)) (\(r, c) -> maybe (Just r) (const Nothing) c)
      failing :: Grammar Condition.Type.Condition -> Grammar (EntryRewrite.EntryRewrite Ability Effect, Maybe Condition.Type.Condition)
      failing = Grammar.partial (\c -> Just (tapped, Just c)) (\(r, c) -> Monad.guard (r == tapped) *> c)
      provided :: Grammar a -> Grammar (a, Maybe Condition.Type.Condition)
      provided g = Grammar.partial (\(r, c) -> Just (r, Just c)) (\(r, c) -> fmap ((,) r) c) (Grammar.both g (Grammar.before " if " (Grammar.admitting (const (not . castFrom)) asked)))
      -- "Unless two or more colors of mana were spent to cast it".
      spared :: Grammar a -> Grammar (a, Maybe Condition.Type.Condition)
      spared g = Grammar.partial (\(r, c) -> Just (r, Just c)) (\(r, c) -> fmap ((,) r) c) (Grammar.both g (Reference.speakingOf Target.selfSlot (Grammar.choice [Condition.unless, Grammar.before " unless " (Grammar.partial Condition.opposite Condition.opposite Condition.paid)])))
      -- The source is what enters.
      asked = Reference.speakingOf Target.selfSlot (Grammar.choice [Condition.condition, Condition.paid])
      foremost :: Grammar a -> Grammar (a, Maybe Condition.Type.Condition)
      foremost = foremostly ", it enters "
      foremostly :: String -> Grammar a -> Grammar (a, Maybe Condition.Type.Condition)
      foremostly words_ g = Grammar.partial (\(c, r) -> Just (r, Just c)) (\(r, c) -> fmap (\d -> (d, r)) c) (Grammar.both (Grammar.before "if " (Grammar.after asked words_)) g)
      with = Grammar.before "with " (Reference.speakingOf Target.selfSlot (Count.defining (const id) (const Nothing) laden))
      -- "With two +1/+1 counters on it and with trample", or with an ability in
      -- quotation marks (CR 614.1c).
      withKeywords :: Grammar (EntryRewrite.EntryRewrite Ability Effect)
      withKeywords =
        Grammar.partial
          ( \(r, (ks, quoted)) -> case r of
              EntryRewrite.WithCounters counted -> Just (EntryRewrite.EntersWith EntersWith.MkEntersWith {EntersWith.counters = Just counted, EntersWith.keywords = Set.fromList ks, EntersWith.abilities = Seq.fromList quoted, EntersWith.creatureTypes = Set.empty})
              _ -> Nothing
          )
          ( \r -> case r of
              EntryRewrite.EntersWith e
                | Just counted <- EntersWith.counters e,
                  e == EntersWith.MkEntersWith {EntersWith.counters = Just counted, EntersWith.keywords = EntersWith.keywords e, EntersWith.abilities = EntersWith.abilities e, EntersWith.creatureTypes = Set.empty} ->
                    Just (EntryRewrite.WithCounters counted, (Set.toList (EntersWith.keywords e), Foldable.toList (EntersWith.abilities e)))
              _ -> Nothing
          )
          (Grammar.both with (Grammar.before " and with " (Grammar.choice [worded, quotedly])))
      worded = Grammar.partial (\ks -> Just (ks, [])) (\(ks, quoted) -> Monad.guard (Foldable.null quoted) *> Just ks) (Syntax.Keyword.several "and")
      quotedly =
        Grammar.partial
          (fmap ((,) []) . traverse (\m -> case m of Modification.GainAbility a -> Just a; _ -> Nothing))
          (\(ks, quoted) -> Monad.guard (Foldable.null ks && not (Foldable.null quoted)) *> Just (fmap Modification.GainAbility quoted))
          quotation
      -- "That player", after "as ~ enters, choose an opponent".
      named g =
        let known s = if Set.member Scope.Player (Scope.choices s) then s {Scope.whom = Just Reference.chosenPlayer} else s
         in g {Grammar.parse = Grammar.parse g . known, Grammar.render = Grammar.render g . known}
      -- CR 607.2d.
      secretly :: Grammar (Integer, Integer) -> Grammar (EntryRewrite.EntryRewrite Ability Effect)
      secretly =
        Grammar.embed
          (\(least, most) -> EntryRewrite.RunEffects EntryRun.AsEnters (Seq.singleton (Effect.ChooseQuality ChooseQuality.MkChooseQuality {ChooseQuality.quality = ChosenQuality.Number ChoiceOrdinal.First (Integer.toNaturalSaturating least) (Just (Integer.toNaturalSaturating most)) CardSelection.ByChoice ChoiceDistinct.MayRepeat, ChooseQuality.linked = True, ChooseQuality.secret = True, ChooseQuality.chooser = QualityChooser.Player Reference.you, ChooseQuality.among = Nothing})))
          (\r -> case r of EntryRewrite.RunEffects EntryRun.AsEnters (Effect.ChooseQuality c Seq.:<| Seq.Empty) | ChosenQuality.Number _ least (Just most) _ _ <- ChooseQuality.quality c -> Just (toInteger least, toInteger most); _ -> Nothing)
      -- CR 614.1c.
      avoiding p = EntryRewrite.OrTapped OrTapped.MkOrTapped {OrTapped.price = p, OrTapped.unless = Nothing, OrTapped.counters = Nothing}
      avoided r = case r of
        EntryRewrite.OrTapped o -> Just (OrTapped.price o)
        _ -> Nothing
      price =
        Grammar.choice
          [ Grammar.embed (EntryPrice.PayLife . Integer.toNaturalSaturating) (\p -> case p of EntryPrice.PayLife n -> Just (toInteger n); _ -> Nothing) (Grammar.before "pay " (Grammar.after Grammar.digits " life")),
            Grammar.embed EntryPrice.Reveal (\p -> case p of EntryPrice.Reveal f -> Just f; _ -> Nothing) (Grammar.before "reveal " (Grammar.after (Syntax.Cost.articled Noun.Card) " from your hand")),
            -- CR 701.4a.
            Grammar.embed EntryPrice.Behold (\p -> case p of EntryPrice.Behold f -> Just f; _ -> Nothing) (Grammar.before "behold " (Syntax.Cost.articled Noun.Permanent))
          ]
      -- CR 400.7d: asked of the spell it was, not once it has entered.
      castFrom c = case c of
        Condition.Type.Compares (Compares.MkCompares (Quantity.WasCastFrom _) _ _) -> True
        _ -> False
      you = ControllerRelation.Related PlayerRelation.You
      handCast = Filter.And [Filter.IsSource, Filter.WasCastFrom (Just Zone.Hand), Filter.HeldBy Holder.CastFromPile you, Filter.HeldBy Holder.Caster you]
      fromHand :: Grammar Replacement
      fromHand = Grammar.embed (\r -> making handCast (r, Nothing)) (fmap fst . matching handCast) (Grammar.before (Reference.self <> " enters ") (Grammar.after with " if you cast it from your hand"))
      cast = Filter.And [Filter.IsSource, Filter.WasCastFrom Nothing, Filter.HeldBy Holder.Caster you]
      fromAnywhere :: Grammar Replacement
      fromAnywhere = Grammar.embed (\r -> making cast (r, Nothing)) (fmap fst . matching cast) (Grammar.before (Reference.self <> " enters ") (Grammar.after with " if you cast it"))
      matching what r = case PrintedReplacement.effect r of
        ReplacementEffect.EntryR e | EntryR.matching e == what -> match r
        _ -> Nothing
      -- "Tapped with five slumber counters on it", which card data may hold as
      -- one effect.
      ordered :: Grammar (EntryRewrite.EntryRewrite Ability Effect)
      ordered = Reference.laxly (Grammar.embed (\r -> EntryRewrite.InOrder False (tapped NonEmpty.:| [r])) (\r -> case r of EntryRewrite.InOrder False (a NonEmpty.:| [b]) | a == tapped -> Just b; _ -> Nothing) (Grammar.before "tapped " with))
      elsewhere = Filter.And [Filter.IsSource, Filter.Not (Filter.And (drop 1 (Noun.conjuncts handCast)))]
      notFromHand :: Grammar Replacement
      notFromHand = Grammar.embed (\r -> making elsewhere (r, Nothing)) (fmap fst . matching elsewhere) (Grammar.before (Reference.self <> " enters ") (Grammar.after with " if you didn't cast it from your hand"))
      copying = Grammar.embed EntryRewrite.AsCopy (\r -> case r of EntryRewrite.AsCopy c -> Just c; _ -> Nothing) (Grammar.choice [Copying.entry quotation, ladenCopy quotation])
   in Grammar.choice . (: [fromHand, fromAnywhere, notFromHand]) . Grammar.embed make match $
        Grammar.choice
          [ always copying,
            foremostly ", " copying,
            named . Grammar.before (Reference.self <> " enters ") $
              Grammar.choice
                [ always (Grammar.exactly "tapped" tapped),
                  -- As older text says it (The Forgotten Place).
                  always (Scope.rarely (Grammar.exactly "the battlefield tapped" tapped)),
                  always ordered,
                  always (Grammar.exactly "prepared" EntryRewrite.Prepared),
                  failing (Grammar.before "tapped" Condition.unless),
                  provided (Grammar.exactly "tapped" tapped),
                  always with,
                  provided with,
                  spared with,
                  always (Grammar.exactly "under the control of an opponent of your choice" (EntryRewrite.UnderControlOf PlayerRelation.Opponent)),
                  always (Grammar.before "with your choice of " (Grammar.choice [chosenCounters, variousCounters]))
                ],
            failing (Grammar.before "If " (Grammar.after Condition.condition (", " <> Reference.self <> " enters tapped"))),
            -- CR 103.1.
            failing (Grammar.exactly ("During your first three turns of the game, " <> Reference.self <> " enters tapped if you were the starting player") Condition.leading),
            foremost (Grammar.choice [with, withKeywords, Grammar.exactly "tapped" tapped]),
            foremostly (", " <> Reference.self <> " enters ") with,
            -- CR 702.138c.
            Grammar.partial (\r -> Just (r, Just escaped)) (\(r, c) -> Monad.guard (c == Just escaped) *> Just r) (Grammar.before (Reference.self <> " escapes ") (Grammar.choice [with, Grammar.before "with your choice of " chosenCounters])),
            always (Grammar.before ("As " <> Reference.self <> " enters, choose ") chosen),
            Grammar.partial
              (\(c, d) -> Just (EntryRewrite.RunEffects EntryRun.AsEnters (Seq.singleton (Effect.ItBecomes (Just d))), Just c))
              (\(r, c) -> case r of EntryRewrite.RunEffects EntryRun.AsEnters (Effect.ItBecomes (Just d) Seq.:<| Seq.Empty) -> fmap (\x -> (x, d)) c; _ -> Nothing)
              (Grammar.before "If " (Grammar.both (Grammar.after Condition.condition ", it becomes ") (Grammar.after (Grammar.choice [Grammar.exactly "day" Daytime.Day, Grammar.exactly "night" Daytime.Night]) (" as " <> Reference.self <> " enters")))),
            always (Grammar.partial (Just . EntryRewrite.RunEffects EntryRun.AsEnters . Seq.singleton) (\r -> case r of EntryRewrite.RunEffects EntryRun.AsEnters (e Seq.:<| Seq.Empty) -> Just e; _ -> Nothing) (Grammar.before ("As " <> Reference.self <> " enters, ") (Conjuring.drafts (\verb _ -> verb <> " ") Reference.you))),
            always (Grammar.before ("As " <> Reference.self <> " enters, you may ") (Grammar.choice [charged, excused])),
            always (Grammar.before ("As " <> Reference.self <> " enters, ") (Grammar.choice [devouring, Grammar.before "you may " (rewarded with)])),
            always (secretly (Grammar.before ("As " <> Reference.self <> " enters, secretly choose a number between ") (Grammar.both (Grammar.after Grammar.digits " and ") Grammar.digits))),
            always (Grammar.exactly ("As " <> Reference.self <> " enters, secretly choose an opponent") (EntryRewrite.ChoosePlayer ChoiceOrdinal.First PlayerRelation.Opponent True)),
            always (Grammar.before ("As " <> Reference.self <> " enters, it becomes your choice of ") shaped),
            always (Scope.rarely (Grammar.before "As it enters, choose " chosen)),
            always (Grammar.embed avoiding avoided (Grammar.before ("As " <> Reference.self <> " enters, you may ") (Grammar.after price (". if you don't, " <> Reference.self <> " enters tapped")))),
            always (Grammar.embed avoiding avoided (Grammar.before ("As " <> Reference.self <> " enters, you may ") (Grammar.after price ". if you don't, it enters tapped")))
          ]

-- | "Sacrifice any number of permanents. ~ enters with that many +1/+1 counters on
-- it" (CR 614.1c), which some say you may do.
devouring :: Grammar (EntryRewrite.EntryRewrite Ability Effect)
devouring =
  let make (f, (n, kind)) = EntryRewrite.ActOnPermanents ActOnPermanents.MkActOnPermanents {ActOnPermanents.filter = f, ActOnPermanents.kind = Just kind, ActOnPermanents.each = Quantity.Literal n, ActOnPermanents.act = EntryAct.Sacrifice SacrificeCause.Ordinary, ActOnPermanents.extent = EntryExtent.AnyNumber, ActOnPermanents.size = Nothing}
      match r = case r of
        EntryRewrite.ActOnPermanents a | Quantity.Literal n <- ActOnPermanents.each a -> fmap (\kind -> (ActOnPermanents.filter a, (n, kind))) (ActOnPermanents.kind a)
        _ -> Nothing
      many = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
      each :: Grammar (Integer, CounterKind.CounterKind Keyword.Keyword)
      each = Grammar.both (Grammar.choice [Grammar.exactly "that many " 1, Grammar.exactly "twice that many " 2]) (Grammar.after CounterWord.counterKind " counters on it")
      -- None may be sacrificed either way.
      way verb joint = Grammar.embed make match (Grammar.before verb (Grammar.both many (Grammar.before joint each)))
   in Grammar.choice [way "sacrifice any number of " (". " <> Reference.self <> " enters with "), way "you may sacrifice any number of " ". If you do, it enters with "]

-- | "Return a nonland permanent you control to its owner's hand. If you do, ~
-- enters with a +1/+1 counter on it" (CR 614.1c), given the words for what it
-- enters with.
rewarded :: Grammar (EntryRewrite.EntryRewrite Ability Effect) -> Grammar (EntryRewrite.EntryRewrite Ability Effect)
rewarded with =
  let make (p, r) = case r of
        EntryRewrite.WithCounters c -> Just (EntryRewrite.OrTapped OrTapped.MkOrTapped {OrTapped.price = p, OrTapped.unless = Nothing, OrTapped.counters = Just c})
        _ -> Nothing
      match r = case r of
        EntryRewrite.OrTapped o | Maybe.isNothing (OrTapped.unless o) -> fmap ((,) (OrTapped.price o) . EntryRewrite.WithCounters) (OrTapped.counters o)
        _ -> Nothing
      -- What is returned is yours whatever the data says (CR 614.13a).
      returned = Grammar.embed EntryPrice.ReturnToHand (\p -> case p of EntryPrice.ReturnToHand f -> Just f; _ -> Nothing) (Grammar.before "return " (Grammar.after (Syntax.Cost.articled Noun.Permanent) " you control to its owner's hand"))
      theirs n = EntryPrice.PutExiledIntoGraveyard ExiledToGraveyard.MkExiledToGraveyard {ExiledToGraveyard.count = Integer.toNaturalSaturating n, ExiledToGraveyard.filter = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.Opponent)}
      processed = Grammar.embed theirs (\p -> case p of EntryPrice.PutExiledIntoGraveyard e -> Just (toInteger (ExiledToGraveyard.count e)); _ -> Nothing) (Grammar.before "put " (Grammar.after Number.several " cards your opponents own from exile into their owners' graveyards"))
   in Grammar.partial make match (Grammar.both (Grammar.choice [returned, processed]) (Grammar.before (". If you do, " <> Reference.self <> " enters ") with))

-- | "A 3/3 creature with flying, a 2/5 creature with vigilance, or a 0/12 creature
-- with defender", one of which it is (CR 208.2b).
shaped :: Grammar (EntryRewrite.EntryRewrite Ability Effect)
shaped =
  let make kinds ((power, toughness), (tribes, ks)) =
        EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness power toughness), EntryOption.keywords = Set.fromList ks, EntryOption.abilities = [], EntryOption.subtypes = Set.fromList tribes, EntryOption.cardTypes = Set.fromList kinds}
      match o = fmap (\pt -> ((SetPowerToughness.power pt, SetPowerToughness.toughness pt), (Set.toList (EntryOption.subtypes o), Set.toList (EntryOption.keywords o)))) (EntryOption.size o)
      tribe = Grammar.spelled (Maybe.mapMaybe (\kind -> fmap (\w -> (w, kind)) (Subtype.creatureTypeWord kind)) Subtype.everyWorded)
      one noun kinds =
        Grammar.embed (make kinds) match . Grammar.before "a " . Grammar.both (Grammar.both Grammar.digits (Grammar.before "/" Grammar.digits)) . Grammar.before " " $
          Grammar.both (Grammar.after (Grammar.choice [Grammar.exactly "" [], Grammar.only (Grammar.after tribe " ")]) noun) (Grammar.choice [Grammar.exactly "" [], Grammar.before " with " (Syntax.Keyword.several "and")])
      options noun kinds = Grammar.embed EntryRewrite.ChoiceOf (\r -> case r of EntryRewrite.ChoiceOf os -> Just os; _ -> Nothing) (Grammar.listed "or" (one noun kinds))
   in Grammar.choice
        [ -- What it is already goes unsaid.
          options "creature" [],
          Grammar.after (options "artifact creature" [CardType.Artifact, CardType.Creature]) " in addition to its other types"
        ]

-- | "A flying counter or a hexproof counter on it", one of which it enters with.
chosenCounters :: Grammar (EntryRewrite.EntryRewrite Ability Effect)
chosenCounters =
  let make ks =
        let held = Map.fromList (fmap (\(n, kind) -> (kind, n)) ks)
         in Monad.guard (Map.size held == Foldable.length ks) *> Just (EntryRewrite.ChoiceOfCounters ChoiceOfCounters.MkChoiceOfCounters {ChoiceOfCounters.from = WithCounters.MkWithCounters held, ChoiceOfCounters.count = 1})
      match r = case r of
        EntryRewrite.ChoiceOfCounters c | ChoiceOfCounters.count c == 1 -> Just (fmap (\(kind, n) -> (n, kind)) (Map.toList (WithCounters.counters (ChoiceOfCounters.from c))))
        _ -> Nothing
      -- Card data keeps no order of them.
      either_ g = g {Grammar.render = \s ks -> Foldable.concatMap (Grammar.render g s) (List.permutations ks)}
      -- "A +1/+1, first strike, or vigilance counter on it".
      single = Grammar.partial (Just . fmap ((,) (Quantity.Literal 1))) (traverse (\(n, kind) -> Monad.guard (n == Quantity.Literal 1) *> Just kind)) (Grammar.before "a " (Grammar.after (Grammar.listed "or" CounterWord.counterKind) " counter"))
   in Grammar.partial make match (Grammar.after (either_ (Grammar.choice [Grammar.listed "or" Syntax.Cost.tallied, single])) " on it")

-- | "Two different counters on it from among menace, deathtouch, and lifelink".
variousCounters :: Grammar (EntryRewrite.EntryRewrite Ability Effect)
variousCounters =
  let make (n, ks) =
        let held = Map.fromList (fmap (\kind -> (kind, Quantity.Literal 1)) ks)
         in Monad.guard (Map.size held == Foldable.length ks && n < List.genericLength ks) *> Just (EntryRewrite.ChoiceOfCounters ChoiceOfCounters.MkChoiceOfCounters {ChoiceOfCounters.from = WithCounters.MkWithCounters held, ChoiceOfCounters.count = Integer.toNaturalSaturating n})
      match r = case r of
        EntryRewrite.ChoiceOfCounters c -> Just (toInteger (ChoiceOfCounters.count c), Map.keys (WithCounters.counters (ChoiceOfCounters.from c)))
        _ -> Nothing
      -- Card data keeps no order of them.
      any_ g = g {Grammar.render = \s ks -> Foldable.concatMap (Grammar.render g s) (List.permutations ks)}
   in Grammar.partial make (\r -> Monad.mfilter ((== Just r) . make) (match r)) (Grammar.both (Grammar.after Number.several " different counters on it from among ") (any_ (Grammar.listed "and" CounterWord.counterKind)))

-- | "Reveal a Dragon card from your hand", which something else may stand in for
-- (CR 614.1c): "If you do or if you control a Dragon, ~ enters with a +1/+1
-- counter on it", "~ enters tapped unless you revealed a Dragon card this way or
-- you control a Dragon".
excused :: Grammar (EntryRewrite.EntryRewrite Ability Effect)
excused =
  let shown = Syntax.Cost.articled Noun.Card
      revealed = Grammar.before "reveal " (Grammar.after shown " from your hand")
      make (f, (c, counters)) = EntryRewrite.OrTapped OrTapped.MkOrTapped {OrTapped.price = EntryPrice.Reveal f, OrTapped.unless = Just c, OrTapped.counters = counters}
      match r = case r of
        EntryRewrite.OrTapped o | EntryPrice.Reveal f <- OrTapped.price o -> fmap (\c -> (f, (c, OrTapped.counters o))) (OrTapped.unless o)
        _ -> Nothing
      counted = Grammar.partial (\r -> case r of EntryRewrite.WithCounters c -> Just (Just c); _ -> Nothing) (fmap EntryRewrite.WithCounters) laden
      bought = Grammar.both (Grammar.before ". If you do or if " (Grammar.after Condition.condition (", " <> Reference.self <> " enters with "))) counted
      untapped =
        Grammar.partial
          (\(f, (g, c)) -> Monad.guard (f == g) *> Just (f, (c, Nothing)))
          (\(f, (c, counters)) -> maybe (Just (f, (f, c))) (const Nothing) counters)
          (Grammar.both revealed (Grammar.both (Grammar.before (". " <> Reference.self <> " enters tapped unless you revealed ") (Grammar.after shown " this way or ")) Condition.condition))
   in Grammar.embed make match (Grammar.choice [Grammar.both revealed bought, untapped])

-- | A copy that enters with counters (CR 707.9e, CR 707.9f): "you may have ~
-- enter as a copy of any creature on the battlefield, except it enters with a
-- shield counter on it if you control that creature".
ladenCopy :: Grammar [Modification] -> Grammar (AsCopy.AsCopy Ability Effect)
ladenCopy quotation =
  let bare_ = CopyClause.MkCopyClause {CopyClause.condition = Nothing, CopyClause.exceptions = [], CopyClause.counters = Nothing, CopyClause.copiedCounters = False}
      make (c, said) = do
        plain <- traverse (Copying.counting (\q -> case q of Quantity.Literal n -> Just n; _ -> Nothing)) (Foldable.concat (Either.rights said))
        Monad.guard (Foldable.null (AsCopy.clauses c) && not (Foldable.null (Either.lefts said)))
        Just c {AsCopy.clauses = (Monad.guard (not (Foldable.null plain)) *> [bare_ {CopyClause.exceptions = plain}]) <> Either.lefts said}
      -- Card data does not keep which is said first.
      match order c = do
        let (countering, others) = List.partition (Maybe.isJust . CopyClause.counters) (AsCopy.clauses c)
        plain <- traverse (Copying.counting (Just . Quantity.Literal)) (Foldable.concatMap CopyClause.exceptions others)
        let parts = (c {AsCopy.clauses = []}, order (fmap Left countering) (Monad.guard (not (Foldable.null plain)) *> [Right plain]))
        Monad.guard (make parts == Just c) *> Just parts
      asked c = Grammar.partial (const (Just (Just c))) (\d -> Monad.guard (d == Just c) *> Just ())
      present f = Comparing.least 1 (Quantity.Count (Count.members Zone.Battlefield Count.anyone f))
      -- CR 707.9f: as the copy would be.
      itself =
        Grammar.partial
          (Just . Just . present . Filter.And . (Filter.IsSource :) . pure)
          (\d -> case d of Just (Condition.Type.Compares (Compares.MkCompares (Quantity.Count n) _ _)) | Filter.And [Filter.IsSource, f] <- Count.Type.filter n, d == Just (present (Filter.And [Filter.IsSource, f])) -> Just f; _ -> Nothing)
          (Grammar.before " if it's " (Syntax.Cost.articled Noun.Permanent))
      copied = Filter.IsBound (SlotName.MkSlotName (Text.pack "thatCopiedObject"))
      yours_ = present (Filter.And [copied, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])
      counted =
        Grammar.partial
          (\(r, c) -> case r of EntryRewrite.WithCounters held -> Just bare_ {CopyClause.condition = c, CopyClause.counters = Just held}; _ -> Nothing)
          (\x -> fmap (\held -> (EntryRewrite.WithCounters held, CopyClause.condition x)) (CopyClause.counters x))
          (Grammar.both (Grammar.before "it enters with " (ladenWith " on it" (Grammar.choice [Syntax.Cost.further, Syntax.Cost.tallied]))) (Grammar.choice [Grammar.exactly "" Nothing, asked yours_ (Grammar.word " if you control that creature"), itself]))
      otherwise_ = Grammar.choice (fmap (Copying.excepted quotation) (take 1 Copying.pronouns))
      one :: Grammar (Either (CopyClause.CopyClause Ability) [Copying.Exception])
      one = Grammar.choice [Grammar.embed Left (either Just (const Nothing)) counted, Grammar.embed Right (either (const Nothing) Just) otherwise_]
   in Grammar.mentioning "except it" (Grammar.partials [(make, match (<>)), (const Nothing, match (flip (<>)))] (Grammar.both (Copying.entry quotation) (Grammar.before ", except " (Grammar.listed "and" one))))

-- | "~ enters tapped with two charge counters on it", which card data holds as
-- two effects (CR 614.1c, CR 614.1d).
enteringTapped :: Grammar [Replacement]
enteringTapped =
  let tapped = arriving Filter.IsSource (EntryRewrite.EntersTapState TapState.Tapped)
      match rs = case rs of
        [a, b] | a == tapped, ReplacementEffect.EntryR e <- PrintedReplacement.effect b, b == arriving Filter.IsSource (EntryR.rewrite e) -> Just (EntryR.rewrite e)
        _ -> Nothing
   in Grammar.embed (\r -> [tapped, arriving Filter.IsSource r]) match $
        Grammar.before (Reference.self <> " enters tapped ") (Grammar.choice (fmap (\words_ -> Grammar.before words_ (Reference.speakingOf Target.selfSlot laden)) ["with ", "and with "]))

-- | "~ enters with X +1/+1 counters on it. If X is 5 or more, it enters with an
-- additional X +1/+1 counters on it": the second on a condition.
enteringTwice :: Grammar [Replacement]
enteringTwice =
  let gated c r = (arriving Filter.IsSource r) {PrintedReplacement.condition = c}
      match rs = case rs of
        [a, b]
          | ReplacementEffect.EntryR x <- PrintedReplacement.effect a,
            ReplacementEffect.EntryR y <- PrintedReplacement.effect b,
            Just c <- PrintedReplacement.condition b ->
              Just (EntryR.rewrite x, (c, EntryR.rewrite y))
        _ -> Nothing
      its = Reference.speakingOf Target.selfSlot
      again = Grammar.choice [Grammar.exactly "tapped" (EntryRewrite.EntersTapState TapState.Tapped), Grammar.before "with " (its (ladenWith " on it" (Grammar.choice [Syntax.Cost.further, Scope.rarely Syntax.Cost.tallied])))]
   in Grammar.embed (\(a, (c, b)) -> [gated Nothing a, gated (Just c) b]) match $
        Grammar.both
          (Grammar.before (Reference.self <> " enters with ") (its laden))
          (Grammar.both (Grammar.before ". If " (Grammar.after (its (Grammar.choice [Condition.condition, Condition.paid])) ", it enters ")) again)

-- | It was cast for its escape cost (CR 702.138b).
escaped :: Condition.Type.Condition
escaped = Comparing.least 1 (Quantity.CastUsing (KeywordDesignator.OfFamily KeywordFamily.Escape))

-- | "~ enters with six +1/+1 counters on it. It escapes with twelve +1/+1 counters
-- on it instead" (CR 702.138c).
escaping :: Grammar [Replacement]
escaping =
  let gated c r = (arriving Filter.IsSource r) {PrintedReplacement.condition = Just c}
      uncast = Comparing.compares (Quantity.CastUsing (KeywordDesignator.OfFamily KeywordFamily.Escape)) Comparison.Exactly 0
      rewriting r = case PrintedReplacement.effect r of
        ReplacementEffect.EntryR e -> Just (EntryR.rewrite e)
        _ -> Nothing
      its = Reference.speakingOf Target.selfSlot
      make (a, b) = [gated uncast a, gated escaped b]
   in Grammar.mentioning ". it escapes with " . Grammar.embed make (\rs -> case rs of [a, b] -> (,) <$> rewriting a <*> rewriting b; _ -> Nothing) $
        Grammar.both (Grammar.before (Reference.self <> " enters with ") (its laden)) (Grammar.before ". It escapes with " (Grammar.after (its laden) " instead"))

-- | "~ escapes with [an ability in quotation marks]" (CR 702.138c), which it has
-- for as long as it is the permanent that escaped.
fugitive :: Grammar [Modification] -> Grammar Statics
fugitive quotation =
  Grammar.partial
    (fmap (\ks -> mempty {changes = [while (Affected.Matching Filter.IsSource) (Just escaped) ks]}) . NonEmpty.nonEmpty)
    (\x -> case changes x of [a] | StaticAbility.condition a == Just escaped, x == mempty {changes = [while (Affected.Matching Filter.IsSource) (Just escaped) (StaticAbility.modifications a)]} -> Just (NonEmpty.toList (StaticAbility.modifications a)); _ -> Nothing)
    (Grammar.before (Reference.self <> " escapes with ") quotation)

-- | "~ enters tapped and doesn't untap during your untap step" (CR 502.3).
stayingTapped :: Grammar (Replacement, Statics)
stayingTapped =
  let asleep = mempty {rules = mempty {RuleAbilities.untapRestrictions = [UntapRestriction.MkUntapRestriction {UntapRestriction.affected = Affected.Matching Filter.IsSource, UntapRestriction.hold = UntapHold.Forbidden, UntapRestriction.while = Nothing}]}}
   in Grammar.exactly (Reference.self <> " enters tapped and doesn't untap during your untap step") (arriving Filter.IsSource (EntryRewrite.EntersTapState TapState.Tapped), asleep)

-- | "Each other Vehicle and creature you control enters with an additional +1/+1
-- counter on it if its mana value is 4 or less. Otherwise, it enters with three
-- additional +1/+1 counters on it".
graded :: Grammar [Replacement]
graded =
  let valued comparison n = Filter.Measures (Measures.MkMeasures Measure.ManaValue comparison (Operand.Literal n))
      make (f, ((few, n), many)) =
        let such g = arriving (Noun.conjunction (Noun.conjuncts f <> [g]))
         in [such (valued Comparison.AtMost n) few, such (valued Comparison.AtLeast (n + 1)) many]
      match rs = case rs of
        [a, b]
          | ReplacementEffect.EntryR x <- PrintedReplacement.effect a,
            ReplacementEffect.EntryR y <- PrintedReplacement.effect b,
            Just (fs, Filter.Measures (Measures.MkMeasures _ _ (Operand.Literal n))) <- List.unsnoc (Noun.conjuncts (EntryR.matching x)) ->
              Just (Noun.conjunction fs, ((EntryR.rewrite x, n), EntryR.rewrite y))
        _ -> Nothing
      noun = Noun.nounWord Oracle.Filter.Singular
      yours_ = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      -- Of either kind, not of both.
      paired =
        Grammar.embed
          (\(a, b) -> Filter.And [Filter.Or [a, b], yours_, Filter.Not Filter.IsSource])
          (\f -> case f of Filter.And (Filter.Or [a, b] : _) -> Just (a, b); _ -> Nothing)
          (Grammar.before "each other " (Grammar.both (Grammar.after noun " and ") (Grammar.after noun " you control")))
      each = Grammar.partial (\r -> case r of ObjectRef.EachMatching f -> Just f; _ -> Nothing) (Just . ObjectRef.EachMatching) (Reference.every "each " Oracle.Filter.Singular)
      more = Grammar.before " enters with " (ladenWith " on it" Syntax.Cost.further)
   in Grammar.mentioning ". otherwise, it enters with " . Grammar.embed make match $
        Grammar.both
          (Reference.forgetting (Grammar.choice [paired, each]))
          (Grammar.both (Grammar.both more (Grammar.before " if its mana value is " (Grammar.after Grammar.digits " or less"))) (Grammar.before ". Otherwise, it" more))

arriving :: Noun.Conjunct -> EntryRewrite.EntryRewrite Ability Effect -> Replacement
arriving whom rewrite =
  PrintedReplacement.MkPrintedReplacement
    { PrintedReplacement.condition = Nothing,
      PrintedReplacement.effect = ReplacementEffect.EntryR EntryR.MkEntryR {EntryR.matching = whom, EntryR.rewrite = rewrite},
      PrintedReplacement.functionsFrom = Set.empty,
      PrintedReplacement.name = Nothing
    }

-- | How other permanents enter: "creatures your opponents control enter tapped",
-- "each other creature you control enters with an additional +1/+1 counter on it"
-- (CR 614.1d).
arrivals :: Grammar Replacement
arrivals =
  let gated =
        Grammar.choice
          [ Grammar.exactly "" (Set.empty, Nothing),
            Grammar.exactly ("As long as " <> Reference.self <> " is in your graveyard, ") (Set.singleton Zone.Graveyard, Nothing),
            Grammar.partial (\g -> case g of While c -> Just (Set.empty, Just c); _ -> Nothing) (\(zones, c) -> Monad.guard (Set.null zones) *> fmap While c) opening
          ]
      make ((zones, gate), r) = r {PrintedReplacement.functionsFrom = zones, PrintedReplacement.condition = gate}
      match r = ((PrintedReplacement.functionsFrom r, PrintedReplacement.condition r), r {PrintedReplacement.functionsFrom = Set.empty, PrintedReplacement.condition = Nothing})
   in Grammar.mentioning " enter" (Grammar.choice [Grammar.embed make (Just . match) (Grammar.both gated arrival), storming, mirroring])

-- | "For each kind of counter on ~, each other Dinosaur you control enters with a
-- counter of that kind on it" (CR 614.1d).
mirroring :: Grammar Replacement
mirroring =
  let make f = arriving f (EntryRewrite.WithCounterOfEachKind Filter.IsSource)
      match r = case PrintedReplacement.effect r of
        ReplacementEffect.EntryR e -> Just (EntryR.matching e)
        _ -> Nothing
      each = Grammar.partial (\r -> case r of ObjectRef.EachMatching f -> Just f; _ -> Nothing) (Just . ObjectRef.EachMatching) (Reference.every "each " Oracle.Filter.Singular)
   in Reference.forgetting (Grammar.embed make match (Grammar.before ("for each kind of counter on " <> Reference.self <> ", ") (Grammar.after each " enters with a counter of that kind on it")))

-- | "If a creature you control would enter while you control an attacking
-- creature, instead it enters tapped and attacking" (CR 614.1a, CR 508.4).
storming :: Grammar Replacement
storming =
  let make (f, c) = (arriving f (EntryRewrite.InOrder False (EntryRewrite.EntersTapState TapState.Tapped NonEmpty.:| [EntryRewrite.EntersAttacking]))) {PrintedReplacement.condition = Just c}
      match r = case PrintedReplacement.effect r of
        ReplacementEffect.EntryR e -> fmap ((,) (EntryR.matching e)) (PrintedReplacement.condition r)
        _ -> Nothing
   in Grammar.embed make match (Grammar.both (Reference.forgetting (Grammar.before "if " (Grammar.after (Syntax.Cost.articled Noun.Permanent) " would enter while "))) (Grammar.after Condition.condition ", instead it enters tapped and attacking"))

-- | 'arrivals', with nothing before it.
arrival :: Grammar Replacement
arrival =
  let state (literal, tapState) = Grammar.exactly literal (EntryRewrite.EntersTapState tapState)
      with onto = Grammar.before "with " (Count.defining (const id) (const Nothing) (counters onto))
      counters :: String -> Grammar (EntryRewrite.EntryRewrite Ability Effect)
      counters onto = ladenWith onto (Grammar.choice [Syntax.Cost.further, Scope.rarely Syntax.Cost.tallied])
      how onto = Grammar.choice (fmap state [("tapped", TapState.Tapped), ("untapped", TapState.Untapped)] <> [copying, beside (with onto), beside (Grammar.before "with " (typed (counters onto)))])
      -- CR 205.1b.
      typed :: Grammar (EntryRewrite.EntryRewrite Ability Effect) -> Grammar (EntryRewrite.EntryRewrite Ability Effect)
      typed g =
        Grammar.embed
          (\(r, t) -> EntryRewrite.EntersWith EntersWith.MkEntersWith {EntersWith.counters = laid_ r, EntersWith.keywords = Set.empty, EntersWith.abilities = Seq.empty, EntersWith.creatureTypes = Set.singleton t})
          (\r -> case r of EntryRewrite.EntersWith e | [t] <- Set.toList (EntersWith.creatureTypes e) -> fmap (\c -> (EntryRewrite.WithCounters c, t)) (EntersWith.counters e); _ -> Nothing)
          (Grammar.both g (Grammar.before " and as " (Grammar.after creatureType " in addition to its other types")))
      laid_ r = case r of
        EntryRewrite.WithCounters c -> Just c
        _ -> Nothing
      creatureType = Grammar.spelled (Maybe.mapMaybe (\t -> fmap (\w -> (Prose.article w <> Text.pack " " <> w, t)) (Subtype.creatureTypeWord t)) Subtype.everyWorded)
      counting change c = fmap (\held -> c {WithCounters.counters = held}) (traverse change (WithCounters.counters c))
      beside =
        Grammar.partial
          (counted (Just . Count.besideEntrant))
          (counted Count.fromBesideEntrant)
      counted change r = case r of
        EntryRewrite.WithCounters c -> fmap EntryRewrite.WithCounters (counting change c)
        EntryRewrite.EntersWith e -> fmap (\c -> EntryRewrite.EntersWith e {EntersWith.counters = c}) (traverse (counting change) (EntersWith.counters e))
        _ -> Nothing
      copying = Grammar.choice [Grammar.exactly ("as a copy of " <> Reference.self) (EntryRewrite.AsCopy Copying.alike), Grammar.exactly "as a copy of enchanted creature" (EntryRewrite.AsCopy Copying.alike {AsCopy.eligible = Filter.IsHostOfSource}), Grammar.exactly "as a copy of Thraben Inspector" (EntryRewrite.AsCopy Copying.alike {AsCopy.eligible = Filter.And [], AsCopy.among = CopyDomain.Named (CardName.MkCardName (Text.pack "Thraben Inspector"))})]
      make (r, rewrite) = case r of
        ObjectRef.EachMatching f -> Just (arriving f rewrite)
        _ -> Nothing
      match r = case PrintedReplacement.effect r of
        ReplacementEffect.EntryR e | r == arriving (EntryR.matching e) (EntryR.rewrite e) -> Just (ObjectRef.EachMatching (EntryR.matching e), EntryR.rewrite e)
        _ -> Nothing
      -- CR 305.1, CR 601.2a: whoever controls them once they enter.
      played =
        let theirs = Filter.HeldBy Holder.PlayedBy (ControllerRelation.Related PlayerRelation.Opponent)
            cards = Grammar.partial (\f -> Just (ObjectRef.EachMatching (Noun.conjunction (Noun.conjuncts f <> [theirs])))) (\r -> case r of ObjectRef.EachMatching f | Just (fs, final) <- List.unsnoc (Noun.conjuncts f), final == theirs -> Just (Noun.conjunction fs); _ -> Nothing) (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural))
         in Grammar.partial make match (Grammar.both (Reference.forgetting (Grammar.after cards " played by your opponents enter ")) (how " on them"))
      kind determiner number verb onto = Grammar.partial make match (Grammar.both (Reference.forgetting (Grammar.after (Reference.every determiner number) verb)) (how onto))
   in Grammar.choice
        [ kind "each " Oracle.Filter.Singular " enters " " on it",
          kind "" Oracle.Filter.Plural " enter " " on them",
          Scope.rarely (kind "" Oracle.Filter.Plural " enter the battlefield " " on them"),
          played
        ]

-- | "Whenever you cast a creature spell, that creature enters with an additional
-- +1/+1 counter on it" (CR 614.1c), of the permanent the spell becomes, or "it".
entrant :: Grammar Effect
entrant =
  let make rewrite =
        Effect.Replace
          Replace.MkReplace
            { Replace.duration = Duration.Indefinite,
              Replace.uses = Uses.Once,
              Replace.origin = ReplacementOrigin.Other,
              Replace.condition = Nothing,
              Replace.effect = ReplacementEffect.EntryR EntryR.MkEntryR {EntryR.matching = Filter.IsBound Trigger.castSpell, EntryR.rewrite = rewrite}
            }
      match e = case e of
        Effect.Replace r | ReplacementEffect.EntryR x <- Replace.effect r -> Just (EntryR.rewrite x)
        _ -> Nothing
      cast = Grammar.admitting (\s _ -> Scope.befallen s == [Trigger.castSpell]) (Grammar.choice (Grammar.word "that creature enters with " : fmap (Scope.rarely . Grammar.word) ["that planeswalker enters with ", "it enters with "]))
      -- "An additional +1/+1 counter, trample counter, and vigilance counter".
      various =
        Grammar.partial
          (\kinds -> Monad.guard (Foldable.length kinds > 1 && Set.size (Set.fromList kinds) == Foldable.length kinds) *> Just (EntryRewrite.WithCounters (WithCounters.MkWithCounters (Map.fromList (fmap (flip (,) (Quantity.Literal 1)) kinds)))))
          (\r -> case r of EntryRewrite.WithCounters c | held <- WithCounters.counters c, Map.size held > 1, Foldable.all (== Quantity.Literal 1) held -> Just (Map.keys held); _ -> Nothing)
          (Grammar.before "an additional " (Grammar.after (Grammar.listed "and" (Grammar.after CounterWord.counterKind " counter")) " on it"))
   in Grammar.partial (Just . make . snd) (\e -> Monad.mfilter ((== e) . make) (match e) >>= \r -> Just ((), r)) $
        Grammar.both cast (Grammar.choice [Count.defining (const id) (const Nothing) (Grammar.choice [ladenWith " on it" (Grammar.choice [Syntax.Cost.further, Scope.rarely Syntax.Cost.tallied]), various]), Grammar.before "your choice of " chosenCounters])

-- | The counters something enters with (CR 614.1c): "two +1/+1 counters on it",
-- "a +1/+1 counter on it for each creature you control", "a number of +1/+1
-- counters on it equal to the amount of mana spent to cast it".
laden :: Grammar (EntryRewrite.EntryRewrite Ability Effect)
laden = ladenWith " on it" (Grammar.choice [Syntax.Cost.tallied, Scope.rarely Syntax.Cost.further])

-- | 'laden', given the words for what the counters are on and how many there are.
ladenWith :: String -> Grammar (Quantity.Quantity, CounterKind.CounterKind Keyword.Keyword) -> Grammar (EntryRewrite.EntryRewrite Ability Effect)
ladenWith onto tallied =
  let several =
        Grammar.partial
          (\ks -> let held = Map.fromList (fmap (\(n, kind) -> (kind, n)) ks) in Monad.guard (Map.size held == Foldable.length ks) *> Just held)
          (Just . fmap (\(kind, n) -> (n, kind)) . Map.toList)
          (Grammar.listed "and" tallied)
      single = Grammar.partial (\(n, kind) -> Just (Map.singleton kind n)) (\held -> case Map.toList held of [(kind, n)] -> Just (n, kind); _ -> Nothing)
      one = Grammar.after tallied onto
      cast = " spent to cast " <> (if List.isSuffixOf "them" onto then "them" else "it")
      -- CR 106.1a, CR 106.3.
      colorful = Count.perEachOf (Grammar.choice [Grammar.exactly ("color of mana" <> cast) (Quantity.ManaSpent ManaSpent.Colors), Grammar.exactly ("mana" <> cast) (Quantity.ManaSpent ManaSpent.Total), Grammar.after Count.manaOf cast]) one
      -- "Three minus X", which may fall below zero (CR 107.1b).
      short =
        Grammar.embed
          (\(n, q) -> Quantity.Arithmetic (Arithmetic.NonNegative (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal n) (Quantity.Arithmetic (Arithmetic.Negate q)))))))
          (\q -> case q of Quantity.Arithmetic (Arithmetic.NonNegative (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal n) (Quantity.Arithmetic (Arithmetic.Negate m)))))) -> Just (n, m); _ -> Nothing)
          (Grammar.both (Grammar.after Number.several " minus ") Number.x)
      amount = Grammar.choice [short, Grammar.exactly "the amount of mana spent to cast it" (Quantity.ManaSpent ManaSpent.Total), Grammar.exactly "the number of times it's been cast from the command zone this game" Count.timesCommanded, Count.amount]
      equal = Grammar.partial (\(kind, n) -> Just (n, kind)) (\(n, kind) -> Just (kind, n)) (Grammar.before "a number of " (Grammar.both (Grammar.choice (fmap (\more -> Grammar.before more (Grammar.after CounterWord.counterKind (" counters" <> onto <> " equal to "))) ["", "additional "])) amount))
   in Grammar.embed
        (EntryRewrite.WithCounters . WithCounters.MkWithCounters)
        (\r -> case r of EntryRewrite.WithCounters c -> Just (WithCounters.counters c); _ -> Nothing)
        (Grammar.choice (Grammar.after several onto : fmap single [Count.perEach one, colorful, equal]))

-- | What a face's "as ~ enters" passages say it chooses, one thing of each kind
-- (CR 607.2d).
choices :: Replacement -> Set.Set Scope.Choice
choices r =
  let made rewrite = case rewrite of
        EntryRewrite.ChooseQuality _ quality -> case quality of
          ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 1) _ _ _ -> Set.singleton Scope.Color
          ChosenQuality.Colors (ChooseBetween.MkChooseBetween 0 _) _ _ _ -> Set.singleton Scope.Colors
          ChosenQuality.Subtype subtype | SubtypeChoice.ordinal subtype == ChoiceOrdinal.First -> Set.singleton (Scope.Subtype (SubtypeChoice.family subtype))
          ChosenQuality.CardType ChoiceOrdinal.First _ _ _ -> Set.singleton Scope.CardType
          ChosenQuality.CardName _ -> Set.singleton Scope.CardName
          ChosenQuality.Parity -> Set.singleton Scope.Parity
          ChosenQuality.Letter ChoiceOrdinal.First _ -> Set.singleton Scope.Letter
          ChosenQuality.Number ChoiceOrdinal.First _ _ _ _ -> Set.singleton Scope.Number
          ChosenQuality.Word ws -> Set.singleton (Scope.Word (NonEmpty.toList ws))
          _ -> Set.empty
        EntryRewrite.ChoosePlayer {} -> Set.singleton Scope.Player
        EntryRewrite.RunEffects _ es | Foldable.any (Maybe.isJust . linkedChoice) es -> Set.singleton Scope.Object
        -- One chosen in secret, or among what cards are.
        EntryRewrite.RunEffects _ (_ Seq.:|> Effect.ChooseQuality c) | ChooseQuality.linked c -> made (EntryRewrite.ChooseQuality PlayerRelation.You (ChooseQuality.quality c))
        EntryRewrite.InOrder _ rs -> foldMap made rs
        _ -> Set.empty
   in case PrintedReplacement.effect r of
        ReplacementEffect.EntryR e -> made (EntryR.rewrite e)
        _ -> Set.empty

-- | "Each player may attack only the nearest opponent in the chosen direction and
-- planeswalkers controlled by that opponent" (CR 508.1c), a rule for each way
-- chosen of left and right.
facing :: Grammar [PlayerStaticAbility.PlayerStaticAbility]
facing =
  let one (n, side) = (binding PlayerRelation.AnyPlayer (PlayerEffect.CantAttackWithCreatures (Just Neighbor.MkNeighbor {Neighbor.side = Just side, Neighbor.relation = PlayerRelation.Opponent}))) {PlayerStaticAbility.condition = Just (Comparing.compares (Quantity.ChosenNumber ChoiceOrdinal.Latest Nothing) Comparison.Exactly n)}
      said literal = Grammar.exactly ("each player may attack only the nearest opponent in the " <> literal <> " direction and planeswalkers controlled by that opponent") (fmap one [(1, SeatSide.Leftward), (2, SeatSide.Rightward)])
   in Grammar.choice [said "chosen", Scope.rarely (said "last chosen")]

-- | What is chosen as something enters: one thing, or two in the order given (CR
-- 614.1c, CR 607.2d).
chosen :: Grammar (EntryRewrite.EntryRewrite Ability Effect)
chosen =
  Grammar.choice
    [ choosable,
      Grammar.embed
        (\(a, b) -> EntryRewrite.InOrder False (a NonEmpty.:| [b]))
        (\r -> case r of EntryRewrite.InOrder _ (a NonEmpty.:| [b]) -> Just (a, b); _ -> Nothing)
        (Grammar.both (Grammar.after choosable " and ") choosable)
    ]

-- | "A number", "a number between 1 and 10", "2, 3, or 4 at random" (CR 607.2d).
quantified :: Grammar (ChosenQuality.ChosenQuality Keyword.Keyword)
quantified =
  let make (low, high) selection = ChosenQuality.Number ChoiceOrdinal.First (Integer.toNaturalSaturating low) (fmap Integer.toNaturalSaturating high) selection ChoiceDistinct.MayRepeat
      match q = case q of
        ChosenQuality.Number _ low high _ _ -> Just (toInteger low, fmap toInteger high)
        _ -> Nothing
      bounded :: Grammar (Integer, Integer) -> Grammar (ChosenQuality.ChosenQuality Keyword.Keyword)
      bounded = Grammar.embed (\(low, high) -> make (low, Just high) CardSelection.ByChoice) (\q -> case match q of Just (low, Just high) -> Just (low, high); _ -> Nothing)
      run ns = case ns of
        low : _ : _ | high <- low + List.genericLength ns - 1, ns == [low .. high] -> Just (make (low, Just high) CardSelection.AtRandom)
        _ -> Nothing
   in Grammar.choice
        [ bounded (Grammar.before "a number between " (Grammar.both Grammar.digits (Grammar.before " and " Grammar.digits))),
          Grammar.exactly "a number greater than 0" (make (1, Nothing) CardSelection.ByChoice),
          Grammar.exactly "a number" (make (0, Nothing) CardSelection.ByChoice),
          Grammar.partial run (\q -> match q >>= \(low, high) -> high >>= \h -> let ns = [low .. h] in Monad.guard (run ns == Just q) *> Just ns) (Grammar.after (Grammar.listed "or" Grammar.digits) " at random")
        ]

-- | A permanent chosen for the source's other abilities to name (CR 607.2d).
linkedChoice :: Effect -> Maybe Noun.Conjunct
linkedChoice e = case e of
  Effect.ChoosePermanents c | ChoosePermanents.linked c -> Just (ChosenPermanents.filter (ChoosePermanents.permanents c))
  _ -> Nothing

choosable :: Grammar (EntryRewrite.EntryRewrite Ability Effect)
choosable =
  let quality literal = Grammar.exactly literal . EntryRewrite.ChooseQuality PlayerRelation.You
      asked :: Grammar (ChosenQuality.ChosenQuality Keyword.Keyword) -> Grammar (EntryRewrite.EntryRewrite Ability Effect)
      asked = Grammar.embed (EntryRewrite.ChooseQuality PlayerRelation.You) (\r -> case r of EntryRewrite.ChooseQuality _ q -> Just q; _ -> Nothing)
      subtype = ChosenQuality.Subtype . SubtypeChoice.plain
      colors n = ChosenQuality.Colors (ChooseBetween.MkChooseBetween n n) ColorlessOption.ColorsOnly Nothing CardSelection.ByChoice
      among hues_ = ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 1) ColorlessOption.ColorsOnly (Just hues_) CardSelection.ByChoice
      -- Those the cards are, no more of them than that.
      shades =
        let hand = SlotName.MkSlotName (Text.pack "hand")
         in EntryRewrite.RunEffects EntryRun.AsEnters . Seq.fromList $
              [ Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.EachCardInYourHand, BindObjects.slot = hand, BindObjects.act = Nothing},
                Effect.ChooseQuality ChooseQuality.MkChooseQuality {ChooseQuality.quality = ChosenQuality.Colors (ChooseBetween.MkChooseBetween 0 2) ColorlessOption.ColorsOnly Nothing CardSelection.ByChoice, ChooseQuality.linked = True, ChooseQuality.secret = False, ChooseQuality.chooser = QualityChooser.Player Reference.you, ChooseQuality.among = Just QualitiesHeld.MkQualitiesHeld {QualitiesHeld.slot = hand, QualitiesHeld.share = HeldShare.Some}}
              ]
      -- "Artifact, creature, or enchantment", in the order the card gives.
      oneOf :: (Ord a) => [(Text.Text, a)] -> Grammar (NonEmpty.NonEmpty a)
      oneOf options = Grammar.partial (Monad.mfilter ((> 1) . Foldable.length) . NonEmpty.nonEmpty) (Monad.mfilter ((> 1) . Foldable.length) . Just . Foldable.toList) (Grammar.listed "or" (Grammar.spelled options))
      every = Color.five :: [Color.Color]
      hues = fmap (\c -> (Oracle.Filter.color c, c)) every
      otherThan :: Grammar (ChosenQuality.ChosenQuality Keyword.Keyword)
      otherThan = Grammar.partial (\c -> fmap among (NonEmpty.nonEmpty (filter (/= c) every))) (\q -> Foldable.find (\c -> fmap among (NonEmpty.nonEmpty (filter (/= c) every)) == Just q) every) (Grammar.spelled hues)
      types = fmap (\t -> (Oracle.Filter.cardType Oracle.Filter.Singular t, t)) [minBound .. maxBound]
      named :: Grammar Noun.Conjunct -> Grammar (ChosenQuality.ChosenQuality Keyword.Keyword)
      named = Grammar.embed ChosenQuality.CardName (\q -> case q of ChosenQuality.CardName f -> Just f; _ -> Nothing)
      -- Kinds of land and of creature by name: "Elf, Faerie, or Giant".
      kindsOf family inFamily =
        Grammar.embed
          (\listed -> ChosenQuality.Subtype (SubtypeChoice.plain family) {SubtypeChoice.among = Just listed})
          (\q -> case q of ChosenQuality.Subtype choice | SubtypeChoice.selection choice == CardSelection.ByChoice -> SubtypeChoice.among choice; _ -> Nothing)
          (oneOf (fmap (\s -> (Subtype.subtypeWord s, s)) (filter inFamily Subtype.everyWorded)))
      basics = [Subtype.Listed ListedSubtype.Plains, Subtype.Listed ListedSubtype.Island, Subtype.Listed ListedSubtype.Swamp, Subtype.Listed ListedSubtype.Mountain, Subtype.Listed ListedSubtype.Forest]
      -- "A permanent you don't control", "another creature you control".
      picking f =
        EntryRewrite.RunEffects EntryRun.AsEnters . Seq.singleton $
          Effect.ChoosePermanents ChoosePermanents.MkChoosePermanents {ChoosePermanents.permanents = Picking.pick HowMany.one f, ChoosePermanents.slot = SlotName.MkSlotName (Text.pack "chosen"), ChoosePermanents.pileChooser = Nothing, ChoosePermanents.rest = Nothing, ChoosePermanents.linked = True, ChoosePermanents.act = Nothing, ChoosePermanents.secret = False}
      object :: Grammar (EntryRewrite.EntryRewrite Ability Effect)
      object =
        Grammar.embed
          picking
          (\r -> case r of EntryRewrite.RunEffects EntryRun.AsEnters (Effect.ChoosePermanents p Seq.:<| Seq.Empty) -> Just (ChosenPermanents.filter (ChoosePermanents.permanents p)); _ -> Nothing)
          (Grammar.admitting (const (Foldable.any Noun.isHeld . Noun.conjuncts)) (Syntax.Cost.articled Noun.Permanent))
   in Grammar.choice
        [ asked (Grammar.before "a color other than " otherThan),
          asked (Grammar.embed among (\q -> case q of ChosenQuality.Colors _ _ cs CardSelection.ByChoice -> cs; _ -> Nothing) (oneOf hues)),
          asked (kindsOf SubtypeFamily.BasicLandType (\s -> Foldable.elem s basics)),
          asked (kindsOf SubtypeFamily.CreatureType (Maybe.isJust . Subtype.creatureTypeWord)),
          quality "a planeswalker type" (subtype SubtypeFamily.PlaneswalkerType),
          quality "a card type" (ChosenQuality.CardType ChoiceOrdinal.First ChoiceDistinct.MayRepeat [] CardTypeOffer.Every),
          asked (Grammar.embed (\ts -> ChosenQuality.CardType ChoiceOrdinal.First ChoiceDistinct.MayRepeat ts CardTypeOffer.Every) (\q -> case q of ChosenQuality.CardType _ _ ts _ | not (Foldable.null ts) -> Just ts; _ -> Nothing) (Grammar.before "a card type other than " (Grammar.listed "or" (Grammar.spelled types)))),
          asked (Grammar.embed (ChosenQuality.CardType ChoiceOrdinal.First ChoiceDistinct.MayRepeat [] . CardTypeOffer.Listed) (\q -> case q of ChosenQuality.CardType _ _ _ (CardTypeOffer.Listed ts) -> Just ts; _ -> Nothing) (oneOf types)),
          quality "a color" (colors 1),
          quality "a color at random" (ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 1) ColorlessOption.ColorsOnly Nothing CardSelection.AtRandom),
          quality "two colors" (colors 2),
          Grammar.exactly "up to two colors from among cards in your hand" shades,
          quality "a creature type" (subtype SubtypeFamily.CreatureType),
          quality "a basic land type" (subtype SubtypeFamily.BasicLandType),
          quality "a basic land type at random" (ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.BasicLandType) {SubtypeChoice.selection = CardSelection.AtRandom}),
          quality "a land type" (subtype SubtypeFamily.LandType),
          asked (named (Grammar.after (Syntax.Cost.articled Noun.Card) " name")),
          quality "a card name other than a basic land card name" (ChosenQuality.CardName (Filter.Not (Filter.And [Filter.HasSupertype (Supertype.Listed ListedSupertype.Basic), Filter.HasCardType CardType.Land]))),
          quality "odd or even" ChosenQuality.Parity,
          quality "a letter" (ChosenQuality.Letter ChoiceOrdinal.First Nothing),
          asked (Grammar.embed ChosenQuality.Word (\q -> case q of ChosenQuality.Word ws -> Just ws; _ -> Nothing) (oneOf (fmap (\w -> (w, w)) Normalise.anchors))),
          asked quantified,
          -- Whose ability words the two by where they stand: left is the first.
          asked (Grammar.exactly "left or right" (ChosenQuality.Word (fmap Text.pack ("left" NonEmpty.:| ["right"])))),
          Grammar.exactly "two players" (EntryRewrite.InOrder False (EntryRewrite.ChoosePlayer ChoiceOrdinal.First PlayerRelation.AnyPlayer False NonEmpty.:| [EntryRewrite.ChoosePlayer ChoiceOrdinal.Second PlayerRelation.AnyPlayer False])),
          Grammar.exactly "two basic land types" (EntryRewrite.InOrder False (fmap (EntryRewrite.ChooseQuality PlayerRelation.You . ChosenQuality.Subtype) (SubtypeChoice.plain SubtypeFamily.BasicLandType NonEmpty.:| [(SubtypeChoice.plain SubtypeFamily.BasicLandType) {SubtypeChoice.ordinal = ChoiceOrdinal.Second, SubtypeChoice.distinct = ChoiceDistinct.Distinct}]))),
          object,
          Grammar.exactly "an opponent" (EntryRewrite.ChoosePlayer ChoiceOrdinal.First PlayerRelation.Opponent False),
          Grammar.exactly "a player" (EntryRewrite.ChoosePlayer ChoiceOrdinal.First PlayerRelation.AnyPlayer False)
        ]

-- | What one of those words names, after it and a dash: "\8226 Khans \8212 ".
anchored :: (Condition.Type.Condition -> a -> Maybe b) -> (b -> Maybe (Condition.Type.Condition, a)) -> Grammar a -> Grammar b
anchored make match g =
  let among s = foldMap (\c -> case c of Scope.Word ws -> zip ws [1 ..]; _ -> []) (Scope.choices s)
      chosenAt = Comparing.compares (Quantity.ChosenNumber ChoiceOrdinal.Latest Nothing) Comparison.Exactly
      opened w = Text.pack "\8226 " <> w <> Text.pack " \8212 "
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting ["\8226 "],
          Grammar.parse = \s t -> do
            (w, n) <- Attempt.each (among s)
            rest <- Attempt.strip (Text.toLower (opened w)) t
            (a, after, end) <- Grammar.parse g s rest
            b <- foldMap pure (make (chosenAt n) a)
            pure (b, after, end),
          Grammar.render = \s b -> do
            (c, a) <- foldMap pure (match b)
            (w, n) <- among s
            Monad.guard (c == chosenAt n)
            (t, after) <- Grammar.render g s a
            pure (opened w <> Text.toUpper (Text.take 1 t) <> Text.drop 1 t, after)
        }

-- | A triggered ability the source has while a word is the one chosen.
headed :: Grammar (TriggeredAbility.TriggeredAbility Card.Card Ability) -> Grammar Statics
headed =
  let make c t = Just mempty {changes = [StaticAbility.MkStaticAbility {StaticAbility.affected = Affected.Matching Filter.IsSource, StaticAbility.modifications = NonEmpty.singleton (Modification.GainAbility (GrantedAbility.Triggered t)), StaticAbility.condition = Just c, StaticAbility.functionsFrom = Set.empty, StaticAbility.lingers = Nothing, StaticAbility.name = Nothing, StaticAbility.characteristicDefining = False}]}
      match x = case changes x of
        [a] | Modification.GainAbility (GrantedAbility.Triggered t) NonEmpty.:| [] <- StaticAbility.modifications a, Just c <- StaticAbility.condition a, make c t == Just x -> Just (c, t)
        _ -> Nothing
   in anchored make match

-- | Static abilities the source has while a word is the one chosen.
heading :: Grammar Statics -> Grammar Statics
heading =
  let -- What the source itself is given is the ability, which 'headed' reads.
      own a = StaticAbility.affected a == Affected.Matching Filter.IsSource && Foldable.any (\m -> case m of Modification.GainAbility _ -> True; _ -> False) (StaticAbility.modifications a)
      make c x = do
        Monad.guard (rules x == mempty && not (Foldable.null (changes x)) && not (Foldable.any own (changes x)) && Foldable.all (Maybe.isNothing . StaticAbility.condition) (changes x))
        Just x {changes = fmap (\a -> a {StaticAbility.condition = Just c}) (changes x)}
      match x = do
        c <- Maybe.listToMaybe (changes x) >>= StaticAbility.condition
        Monad.guard (rules x == mempty && not (Foldable.any own (changes x)) && Foldable.all ((== Just c) . StaticAbility.condition) (changes x))
        Just (c, x {changes = fmap (\a -> a {StaticAbility.condition = Nothing}) (changes x)})
   in anchored make match

-- | A power, a toughness or both said to be a number (CR 604.3).
characteristic :: Grammar (Maybe Quantity.Quantity, Maybe Quantity.Quantity)
characteristic =
  let said literal = stated ("'s " <> literal)
      stated literal make match = Grammar.partial (Just . make) match (Grammar.before (Reference.self <> literal <> " equal to ") number)
      -- "It" is the source.
      number = Reference.supposing (\s -> s {Scope.antecedent = [Target.selfSlot], Scope.plural = False}) Count.amount
      raised q = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal 1) q))
   in Grammar.choice
        [ -- "~'s power is equal to the number of creature cards in all graveyards and
          -- its toughness is equal to that number plus 1".
          Grammar.partial (\q -> Just (Just q, Just (raised q))) (\(p, t) -> p >>= \q -> Monad.guard (t == Just (raised q)) *> Just q) (Grammar.before (Reference.self <> "'s power is equal to ") (Grammar.after number " and its toughness is equal to that number plus 1")),
          said "power and toughness are each" (\q -> (Just q, Just q)) (\(p, t) -> Monad.guard (p == t) *> p),
          -- Drop Bear's own, only worded here: 'Becoming' reads it, as setting them.
          (stated " has power and toughness each" (\q -> (Just q, Just q)) (\(p, t) -> Monad.guard (p == t) *> p)) {Grammar.parse = \_ _ -> Monad.mzero},
          said "power is" (\q -> (Just q, Nothing)) (\(p, t) -> maybe p (const Nothing) t),
          said "toughness is" (\q -> (Nothing, Just q)) (\(p, t) -> maybe t (const Nothing) p)
        ]

-- | A rule for the players so related to you.
binding :: PlayerRelation.PlayerRelation -> PlayerEffect.PlayerEffect -> PlayerStaticAbility.PlayerStaticAbility
binding relation effect =
  PlayerStaticAbility.MkPlayerStaticAbility
    { PlayerStaticAbility.scope = PlayerScope.Related relation,
      PlayerStaticAbility.condition = Nothing,
      PlayerStaticAbility.functionsFrom = Set.empty,
      PlayerStaticAbility.name = Nothing,
      PlayerStaticAbility.effect = effect
    }

-- | Whom a rule for players binds, by how they are related to you.
whomever :: PlayerStaticAbility.PlayerStaticAbility -> Maybe PlayerRelation.PlayerRelation
whomever a = case PlayerStaticAbility.scope a of
  PlayerScope.Related relation -> Just relation
  _ -> Nothing

-- | "You may look at cards exiled with ~" (CR 406.3, 607.2a), whoever owns them.
watching :: PlayerStaticAbility.PlayerStaticAbility
watching = binding PlayerRelation.AnyPlayer (PlayerEffect.Shows Shows.MkShows {Shows.cards = ShownCards.ExiledWithSource, Shows.to = Audience.Controller, Shows.matching = Nothing})

-- | A rule for players (CR 604.1).
governing :: Grammar PlayerStaticAbility.PlayerStaticAbility
governing =
  let own literal = Grammar.exactly literal . binding PlayerRelation.You
      lands = PlayerEffect.PlayAdditionalLands . LandAllowance.Additional . Quantity.Literal
      hands = PlayerEffect.Shows Shows.MkShows {Shows.cards = ShownCards.Hand, Shows.to = Audience.Everyone, Shows.matching = Nothing}
      top audience = PlayerEffect.Shows Shows.MkShows {Shows.cards = ShownCards.TopOfLibrary, Shows.to = audience, Shows.matching = Nothing}
      twice = PlayerEffect.LoyaltyGrant LoyaltyGrant.MkLoyaltyGrant {LoyaltyGrant.relaxes = LoyaltyClause.TimesEachTurn 2, LoyaltyGrant.permanents = Filter.And [Filter.HasCardType CardType.Planeswalker, Filter.IsInZone Zone.Battlefield, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)], LoyaltyGrant.ability = Nothing}
   in Grammar.choice
        [ own "you have no maximum hand size" PlayerEffect.NoMaximumHandSize,
          own "you draw cards from the bottom of your library rather than the top" (PlayerEffect.DrawsFrom DrawPlace.Bottom),
          -- Lantern of Undersight.
          Scope.rarely (own "you draw cards from the bottom of your library instead of the top of your library" (PlayerEffect.DrawsFrom DrawPlace.Bottom)),
          own "you may draw cards from anywhere in your library" (PlayerEffect.DrawsFrom DrawPlace.Anywhere),
          own "you may play an additional land on each of your turns" (lands 1),
          own "you may play two additional lands on each of your turns" (lands 2),
          own "you may look at the top card of your library any time" (top Audience.ThatPlayer),
          own "play with the top card of your library revealed" (top Audience.Everyone),
          -- CR 701.38d.
          own "while voting, you may vote an additional time" (PlayerEffect.AdditionalVotes (ExtraVotes.Optional 1)),
          own "while voting, you get an additional vote" (PlayerEffect.AdditionalVotes (ExtraVotes.Mandatory 1)),
          -- CR 606.3.
          Grammar.partial
            (\(c, often) -> Just (binding PlayerRelation.You twice) {PlayerStaticAbility.condition = c} <* Monad.guard (often == Maybe.isJust c))
            (\a -> Just (PlayerStaticAbility.condition a, Maybe.isJust (PlayerStaticAbility.condition a)) <* Monad.guard (PlayerStaticAbility.effect a == twice))
            (Grammar.both (Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed Just id (Grammar.before "as long as " (Grammar.after Condition.condition ", "))]) (Grammar.before "you may activate the loyalty abilities of planeswalkers you control twice " (Grammar.choice [Grammar.exactly "this turn rather than only once" True, Grammar.exactly "each turn rather than only once" False]))),
          Grammar.exactly "your opponents play with their hands revealed" (binding PlayerRelation.Opponent hands),
          Grammar.exactly "players play with their hands revealed" (binding PlayerRelation.AnyPlayer hands),
          Grammar.exactly "players play with the top card of their libraries revealed" (binding PlayerRelation.AnyPlayer (top Audience.Everyone)),
          Grammar.exactly ("you may look at cards exiled with " <> Reference.self) watching,
          Grammar.exactly "players have no maximum hand size" (binding PlayerRelation.AnyPlayer PlayerEffect.NoMaximumHandSize),
          Grammar.embed
            (\((scope, e), c) -> (binding PlayerRelation.You e) {PlayerStaticAbility.scope = scope, PlayerStaticAbility.condition = c})
            (\a -> Just ((PlayerStaticAbility.scope a, PlayerStaticAbility.effect a), PlayerStaticAbility.condition a))
            (conditioned (Grammar.both (Grammar.spelled handed) handSize)),
          Pricing.governing,
          forbidden,
          shielded
        ]

-- | "You have hexproof" (CR 702.11c), perhaps only for as long as a condition
-- holds.
shielded :: Grammar PlayerStaticAbility.PlayerStaticAbility
shielded =
  let make ((relation, e), c) = (binding relation e) {PlayerStaticAbility.condition = c}
      match a = fmap (\relation -> ((relation, PlayerStaticAbility.effect a), PlayerStaticAbility.condition a)) (whomever a)
   in Grammar.embed make match (conditioned (Grammar.both (Grammar.after Forbidding.together " have ") (Grammar.partial Maybe.listToMaybe (Just . pure) (Grammar.admitting (const ((== 1) . Foldable.length)) Syntax.Keyword.shielding))))

-- | "You and permanents you control have hexproof": a rule for you and a change
-- to them.
jointly :: Grammar ([PlayerStaticAbility.PlayerStaticAbility], Statics)
jointly =
  let make ((who, es), c) = do
        ks <- NonEmpty.nonEmpty (foldMap (fmap Modification.GainKeyword) (Syntax.Keyword.borne es))
        Just (fmap (\e -> (binding PlayerRelation.You e) {PlayerStaticAbility.condition = c}) es, mempty {changes = [while who c ks]})
      match (rs, x) = case changes x of
        [a] -> Just ((StaticAbility.affected a, fmap PlayerStaticAbility.effect rs), StaticAbility.condition a)
        _ -> Nothing
      whom = Grammar.before "you and " (Grammar.choice [subject Oracle.Filter.Plural, subject Oracle.Filter.Singular])
   in Grammar.partial make (\x -> Monad.mfilter ((== Just x) . make) (match x)) (conditioned (Grammar.both (Grammar.after whom " have ") Syntax.Keyword.shielding))

-- | "Your life total can't change" and the like, two rules.
unchanging :: Grammar [PlayerStaticAbility.PlayerStaticAbility]
unchanging =
  let twofold_ = [PlayerEffect.NoMaximumHandSize, PlayerEffect.Precluded GameOutcome.LoseForZeroLife]
   in Grammar.choice . (: [facing]) . Grammar.embed (fmap (binding PlayerRelation.You)) (Just . fmap PlayerStaticAbility.effect) $
        Grammar.choice
          [ Forbidding.unchanging,
            Grammar.exactly "you have no maximum hand size and don't lose the game for having 0 or less life" twofold_
          ]

-- | "During combat, players can't cast spells or activate abilities that aren't
-- mana abilities", two rules (CR 506.1).
truce :: Grammar [PlayerStaticAbility.PlayerStaticAbility]
truce =
  let still = ActivationProhibition.criteria (prohibited (Affected.Matching Filter.IsSource) (Just AbilityKind.NonManaAbility))
      make e = fmap (\x -> (binding PlayerRelation.AnyPlayer x) {PlayerStaticAbility.condition = Just fighting}) [e, PlayerEffect.CantActivateAbilities (Filter.And []) still]
   in Grammar.mentioning " or activate abilities " $
        Grammar.embed make (fmap PlayerStaticAbility.effect . Maybe.listToMaybe) (Grammar.before "during combat, players " (Grammar.after Forbidding.act " or activate abilities that aren't mana abilities"))

-- | During combat, on whoever's turn (CR 506.1).
fighting :: Condition.Type.Condition
fighting = Condition.Type.During (DuringPhase.MkDuringPhase PhaseSelector.CombatPhase (TurnScope.PlayersTurn Count.anyone))

-- | What holds always, or for as long as a condition does, said before or after.
conditioned :: Grammar a -> Grammar (a, Maybe Condition.Type.Condition)
conditioned g =
  let held gate = case gate of
        While c -> Just c
        _ -> Nothing
   in Grammar.choice
        [ Grammar.partial (\a -> Just (a, Nothing)) (\(a, c) -> maybe (Just a) (const Nothing) c) g,
          Grammar.partial (\(gate, a) -> fmap ((,) a . Just) (held gate)) (\(a, c) -> fmap (\x -> (While x, a)) c) (Grammar.both opening g),
          Grammar.partial (\(a, gate) -> fmap ((,) a . Just) (held gate)) (\(a, c) -> fmap ((,) a . While) c) (Grammar.both g closing)
        ]

-- | Whose maximum hand size it is.
handed :: [(Text.Text, PlayerScope.PlayerScope)]
handed =
  [ (Text.pack "your", PlayerScope.Related PlayerRelation.You),
    (Text.pack "each opponent's", PlayerScope.Related PlayerRelation.Opponent),
    (Text.pack "the chosen player's", PlayerScope.NamedBySource SourcePlayer.Chosen)
  ]

-- | " maximum hand size is reduced by two" (CR 402.2).
handSize :: Grammar PlayerEffect.PlayerEffect
handSize =
  let natural = Grammar.embed Integer.toNaturalSaturating (Just . toInteger) (Grammar.choice [Grammar.exactly "one" 1, Number.several])
   in Grammar.before " maximum hand size is " $
        Grammar.choice
          [ Grammar.embed (PlayerEffect.SetMaximumHandSize . Quantity.Literal) (\e -> case e of PlayerEffect.SetMaximumHandSize (Quantity.Literal n) -> Just n; _ -> Nothing) Number.several,
            Grammar.embed PlayerEffect.SetMaximumHandSize (\e -> case e of PlayerEffect.SetMaximumHandSize q -> Just q; _ -> Nothing) (Grammar.before "equal to " Count.amount),
            Grammar.embed PlayerEffect.ReduceMaximumHandSize (\e -> case e of PlayerEffect.ReduceMaximumHandSize n -> Just n; _ -> Nothing) (Grammar.before "reduced by " natural),
            Grammar.embed PlayerEffect.IncreaseMaximumHandSize (\e -> case e of PlayerEffect.IncreaseMaximumHandSize n -> Just n; _ -> Nothing) (Grammar.before "increased by " natural)
          ]

-- | "You have no maximum hand size for the rest of the game", said by an effect.
unlimited :: Grammar Effect
unlimited =
  let make (e, d) = Effect.AffectPlayers AffectPlayers.MkAffectPlayers {AffectPlayers.duration = d, AffectPlayers.players = AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You), AffectPlayers.effect = e}
      isHand e = case e of
        PlayerEffect.NoMaximumHandSize -> True
        PlayerEffect.SetMaximumHandSize _ -> True
        PlayerEffect.IncreaseMaximumHandSize _ -> True
        PlayerEffect.ReduceMaximumHandSize _ -> True
        _ -> False
   in Grammar.embed
        make
        (\e -> case e of Effect.AffectPlayers a | isHand (AffectPlayers.effect a), e == make (AffectPlayers.effect a, AffectPlayers.duration a) -> Just (AffectPlayers.effect a, AffectPlayers.duration a); _ -> Nothing)
        (Grammar.both (Grammar.choice [Grammar.exactly "you have no maximum hand size" PlayerEffect.NoMaximumHandSize, Grammar.before "your" handSize]) (Grammar.choice [Grammar.exactly " for the rest of the game" Duration.Indefinite, Time.trailing]))

-- | What players can't do (CR 604.1): "Spells with the chosen name can't be
-- cast.", "Your opponents can't cast red spells.", "Players can't gain life."
forbidden :: Grammar PlayerStaticAbility.PlayerStaticAbility
forbidden =
  let related = Grammar.embed (uncurry binding) (\a -> case PlayerStaticAbility.scope a of PlayerScope.Related relation -> Just (relation, PlayerStaticAbility.effect a); _ -> Nothing)
      spells = Grammar.admitting (const (/= Filter.And [])) (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Plural))
      anyone = Grammar.partial (\f -> Just (PlayerRelation.AnyPlayer, PlayerEffect.CantCastMatching f Nothing)) (\(relation, e) -> case e of PlayerEffect.CantCastMatching f Nothing -> Monad.guard (relation == PlayerRelation.AnyPlayer) *> Just f; _ -> Nothing)
      during (words_, c) g = Grammar.partial (\a -> Just a {PlayerStaticAbility.condition = Just c}) (\a -> Monad.guard (PlayerStaticAbility.condition a == Just c) *> Just a {PlayerStaticAbility.condition = Nothing}) (Grammar.choice [Grammar.closed g (" during " <> words_), Grammar.before ("during " <> words_ <> ", ") g])
      said = related (Grammar.choice [anyone (Grammar.after spells " can't be cast"), Grammar.both (Grammar.after Forbidding.whoever " ") Forbidding.act])
      enchanted = PlayerScope.NamedBySource SourcePlayer.Enchanted
      ofEnchanted :: Grammar PlayerStaticAbility.PlayerStaticAbility
      ofEnchanted =
        Grammar.embed
          (\e -> (binding PlayerRelation.AnyPlayer e) {PlayerStaticAbility.scope = enchanted})
          (\a -> Monad.guard (PlayerStaticAbility.scope a == enchanted) *> Just (PlayerStaticAbility.effect a))
          (Grammar.before "enchanted player " Forbidding.act)
      -- CR 706.2b.
      shifting :: Grammar PlayerStaticAbility.PlayerStaticAbility
      shifting =
        let make (price, (n, limit)) = binding PlayerRelation.You (PlayerEffect.ModifyDieRoll ModifiedRoll.MkModifiedRoll {ModifiedRoll.sides = Nothing, ModifiedRoll.natural = Nothing, ModifiedRoll.modifier = RollModifier.Shift RollShift.MkRollShift {RollShift.amount = Integer.toNaturalSaturating n, RollShift.ways = RollShift.eitherWay, RollShift.mandatory = False}, ModifiedRoll.cost = Just price, ModifiedRoll.limit = limit})
            match a = case PlayerStaticAbility.effect a of
              PlayerEffect.ModifyDieRoll m | RollModifier.Shift shift <- ModifiedRoll.modifier m, Just price <- ModifiedRoll.cost m -> let read_ = (price, (toInteger (RollShift.amount shift), ModifiedRoll.limit m)) in Monad.guard (a == make read_) *> Just read_
              _ -> Nothing
            limits = Grammar.choice [Grammar.exactly "" PermissionLimit.Unlimited, Grammar.exactly ". do this only once each turn" PermissionLimit.OnceEachTurn]
         in Grammar.embed make match (Grammar.before "after you roll a die, you may " (Grammar.both (Grammar.after (Syntax.Cost.paying Syntax.Cost.Base) ". if you do, ") (Grammar.before "increase or decrease the result by " (Grammar.both Grammar.digits limits))))
   in flip Grammar.rather PhraseBook.rules $ Grammar.choice [said, ofEnchanted, related Forbidding.kept, shifting, during ("your turn", Condition.yourTurn) said, during ("combat", fighting) said]
