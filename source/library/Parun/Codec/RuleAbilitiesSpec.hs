{-# LANGUAGE Safe #-}

module Parun.Codec.RuleAbilitiesSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Filter as Filter.Codec
import qualified Parun.Codec.RuleAbilities as RuleAbilities
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActivationProhibition as ActivationProhibition
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.AttachRestriction as AttachRestriction
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.AttackCostScope as AttackCostScope
import qualified Parun.Types.AttackRequirement as AttackRequirement
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.BlockPermission as BlockPermission
import qualified Parun.Types.BlockRequirement as BlockRequirement
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterLimit as CounterLimit
import qualified Parun.Types.CounterRestriction as CounterRestriction
import qualified Parun.Types.EntryRestriction as EntryRestriction
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.KeywordCostPart as KeywordCostPart
import qualified Parun.Types.KeywordCostRestriction as KeywordCostRestriction
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ObjectRestriction as ObjectRestriction
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PerCreature as PerCreature
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RequiredBlockers as RequiredBlockers
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.RestrictedAction as RestrictedAction
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.RulePermission as RulePermission
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.TargetStance as TargetStance
import qualified Parun.Types.UntapHold as UntapHold
import qualified Parun.Types.UntapRestriction as UntapRestriction
import qualified Parun.Types.Zone as Zone

-- | Every one of the twelve keys defaults to the empty list, so one fixture with
-- all twelve populated is what holds each key's spelling to
-- Parun.Codec.Face's -- the two write the same wire shape and a copy snapshot
-- would otherwise round trip through a key no card ever writes.

-- | The values Parun.Codec.FaceSpec's populated face carries, so a drift between
-- the two encodings shows up as a difference in this file.
testRuleAbilities :: RuleAbilities.RuleAbilities
testRuleAbilities =
  RuleAbilities.MkRuleAbilities
    { RuleAbilities.activationProhibitions = [ActivationProhibition.MkActivationProhibition Affected.Attached Filter.Codec.everyActivation Nothing],
      RuleAbilities.attachRestrictions = [AttachRestriction.MkAttachRestriction Affected.Attached (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)) Nothing Nothing],
      RuleAbilities.attackCosts = [AttackCost.MkAttackCost Affected.Attached (PerCreature.Fixed (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) [])) (AttackCostScope.Protecting (Set.singleton AttackTargetKind.OfPlayer)) Nothing],
      RuleAbilities.rulePermissions = [RulePermission.MkRulePermission Affected.Attached Nothing RuleWaiver.Defender Nothing Nothing],
      RuleAbilities.attackRequirements = [AttackRequirement.MkAttackRequirement Affected.Attached Nothing Nothing Nothing CandidateScope.SameController RequirementArity.EachSubject],
      RuleAbilities.blockCosts = [BlockCost.MkBlockCost Affected.Attached (PerCreature.Fixed (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 3])) [])) Nothing PairwiseFrame.Counterpart Nothing],
      RuleAbilities.blockPermissions = [BlockPermission.MkBlockPermission Affected.Attached (Just (Quantity.Literal 1)) Nothing],
      RuleAbilities.blockRequirements = [BlockRequirement.MkBlockRequirement Nothing (Just Affected.Attached) Nothing RequirementArity.EachSubject (RequiredBlockers.AtLeast 1)],
      RuleAbilities.combatRestrictions = [CombatRestriction.CantAttack (AffectedUnless.MkAffectedUnless Affected.Attached Nothing Nothing Nothing)],
      RuleAbilities.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put Affected.Attached (Just CounterKind.MinusOneMinusOne)],
      RuleAbilities.keywordCostRestrictions = [KeywordCostRestriction.MkKeywordCostRestriction KeywordCostPart.Crew Affected.Attached],
      RuleAbilities.entryRestrictions = [EntryRestriction.MkEntryRestriction Affected.Attached (Set.singleton Zone.Graveyard)],
      RuleAbilities.objectRestrictions = [ObjectRestriction.MkObjectRestriction RestrictedAction.Sacrifice Affected.Attached Nothing],
      RuleAbilities.targetRestrictions = [TargetRestriction.MkTargetRestriction Affected.Attached StackObjectKind.Spell (Filter.And []) Nothing TargetStance.CantBeChosen],
      RuleAbilities.untapRestrictions = [UntapRestriction.MkUntapRestriction Affected.Attached UntapHold.Forbidden Nothing],
      RuleAbilities.counterLimits = [CounterLimit.MkCounterLimit CounterKind.Age 7]
    }

testRuleAbilitiesJson :: String
testRuleAbilitiesJson =
  "{\"activationProhibitions\":[{\"affected\":{\"type\":\"Attached\"}}],"
    <> "\"attachRestrictions\":[{\"affected\":{\"type\":\"Attached\"},\"attachers\":{\"type\":\"HasSubtype\",\"value\":\"Aura\"}}],"
    <> "\"attackCosts\":[{\"subject\":{\"type\":\"Attached\"},\"perAttacker\":{\"type\":\"Fixed\",\"value\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]}},\"scope\":{\"type\":\"Protecting\",\"value\":[\"OfPlayer\"]}}],"
    <> "\"rulePermissions\":[{\"affected\":{\"type\":\"Attached\"}}],"
    <> "\"attackRequirements\":[{\"subject\":{\"type\":\"Attached\"}}],"
    <> "\"blockCosts\":[{\"subject\":{\"type\":\"Attached\"},\"perBlocker\":{\"type\":\"Fixed\",\"value\":{\"mana\":[{\"type\":\"Generic\",\"value\":3}]}}}],"
    <> "\"blockPermissions\":[{\"affected\":{\"type\":\"Attached\"},\"additional\":{\"type\":\"Literal\",\"value\":1}}],"
    <> "\"blockRequirements\":[{\"attacker\":{\"type\":\"Attached\"}}],"
    <> "\"combatRestrictions\":[{\"type\":\"CantAttack\",\"value\":{\"affected\":{\"type\":\"Attached\"}}}],"
    <> "\"counterRestrictions\":[{\"affected\":{\"type\":\"Attached\"},\"kind\":{\"type\":\"MinusOneMinusOne\"}}],"
    <> "\"keywordCostRestrictions\":[{\"affected\":{\"type\":\"Attached\"},\"part\":\"Crew\"}],"
    <> "\"entryRestrictions\":[{\"affected\":{\"type\":\"Attached\"},\"origins\":[\"Graveyard\"]}],"
    <> "\"objectRestrictions\":[{\"action\":{\"type\":\"Sacrifice\"},\"affected\":{\"type\":\"Attached\"}}],"
    <> "\"targetRestrictions\":[{\"affected\":{\"type\":\"Attached\"},\"kind\":\"Spell\"}],"
    <> "\"untapRestrictions\":[{\"affected\":{\"type\":\"Attached\"}}],"
    <> "\"counterLimits\":[{\"atMost\":7,\"kind\":{\"type\":\"Age\"}}]}"

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RuleAbilities" $ do
  Spec.it s "MkRuleAbilities, every one of the sixteen lists populated" $
    CommonSpec.assertCodec s RuleAbilities.codec testRuleAbilities testRuleAbilitiesJson
  Spec.it s "an empty bundle omits every key" $
    CommonSpec.assertCodec s RuleAbilities.codec mempty " {} "
