{-# LANGUAGE Safe #-}

module Parun.Codec.RuleAbilities where

import qualified Parun.Codec.ActivationProhibition as ActivationProhibition
import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.AttachRestriction as AttachRestriction
import qualified Parun.Codec.AttackCost as AttackCost
import qualified Parun.Codec.AttackRequirement as AttackRequirement
import qualified Parun.Codec.BlockCost as BlockCost
import qualified Parun.Codec.BlockPermission as BlockPermission
import qualified Parun.Codec.BlockRequirement as BlockRequirement
import qualified Parun.Codec.CombatRestriction as CombatRestriction
import qualified Parun.Codec.CounterLimit as CounterLimit
import qualified Parun.Codec.CounterRestriction as CounterRestriction
import qualified Parun.Codec.EntryRestriction as EntryRestriction
import qualified Parun.Codec.KeywordCostRestriction as KeywordCostRestriction
import qualified Parun.Codec.ObjectRestriction as ObjectRestriction
import qualified Parun.Codec.RulePermission as RulePermission
import qualified Parun.Codec.TargetRestriction as TargetRestriction
import qualified Parun.Codec.UntapRestriction as UntapRestriction
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.RuleAbilities as RuleAbilities

-- | The field names Parun.Codec.Face already writes, so a copy snapshot's
-- bundle round-trips through the same spellings a card's own face does.
codec :: Codec.Codec RuleAbilities.RuleAbilities
codec =
  Fields.object $
    RuleAbilities.MkRuleAbilities
      <$> Fields.defaulted "activationProhibitions" [] (Common.list ActivationProhibition.codec) RuleAbilities.activationProhibitions
      <*> Fields.defaulted "attachRestrictions" [] (Common.list AttachRestriction.codec) RuleAbilities.attachRestrictions
      <*> Fields.defaulted "attackCosts" [] (Common.list AttackCost.codec) RuleAbilities.attackCosts
      <*> Fields.defaulted "rulePermissions" [] (Common.list RulePermission.codec) RuleAbilities.rulePermissions
      <*> Fields.defaulted "attackRequirements" [] (Common.list AttackRequirement.codec) RuleAbilities.attackRequirements
      <*> Fields.defaulted "blockCosts" [] (Common.list BlockCost.codec) RuleAbilities.blockCosts
      <*> Fields.defaulted "blockPermissions" [] (Common.list BlockPermission.codec) RuleAbilities.blockPermissions
      <*> Fields.defaulted "blockRequirements" [] (Common.list BlockRequirement.codec) RuleAbilities.blockRequirements
      <*> Fields.defaulted "combatRestrictions" [] (Common.list CombatRestriction.codec) RuleAbilities.combatRestrictions
      <*> Fields.defaulted "counterRestrictions" [] (Common.list CounterRestriction.codec) RuleAbilities.counterRestrictions
      <*> Fields.defaulted "keywordCostRestrictions" [] (Common.list KeywordCostRestriction.codec) RuleAbilities.keywordCostRestrictions
      <*> Fields.defaulted "entryRestrictions" [] (Common.list EntryRestriction.codec) RuleAbilities.entryRestrictions
      <*> Fields.defaulted "objectRestrictions" [] (Common.list ObjectRestriction.codec) RuleAbilities.objectRestrictions
      <*> Fields.defaulted "targetRestrictions" [] (Common.list (TargetRestriction.codec Affected.codec)) RuleAbilities.targetRestrictions
      <*> Fields.defaulted "untapRestrictions" [] (Common.list UntapRestriction.codec) RuleAbilities.untapRestrictions
      <*> Fields.defaulted "counterLimits" [] (Common.list CounterLimit.codec) RuleAbilities.counterLimits
