{-# LANGUAGE Safe #-}

module Parun.Types.RuleAbilities where

import qualified Parun.Types.ActivationProhibition as ActivationProhibition
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AttachRestriction as AttachRestriction
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.AttackRequirement as AttackRequirement
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.BlockPermission as BlockPermission
import qualified Parun.Types.BlockRequirement as BlockRequirement
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.CounterLimit as CounterLimit
import qualified Parun.Types.CounterRestriction as CounterRestriction
import qualified Parun.Types.EntryRestriction as EntryRestriction
import qualified Parun.Types.KeywordCostRestriction as KeywordCostRestriction
import qualified Parun.Types.ObjectRestriction as ObjectRestriction
import qualified Parun.Types.RulePermission as RulePermission
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.UntapRestriction as UntapRestriction

-- | CR 613.11: the ability families whose continuous effects "affect game rules
-- rather than objects", which no layer of CR 613 touches.
--
-- ONE bundle, so that a new family cannot be left out of CR 702.140e's union or
-- CR 707.2a's copy.
data RuleAbilities = MkRuleAbilities
  { -- | CR 602.5: "its activated abilities can't be activated" (Arrest).
    activationProhibitions :: [ActivationProhibition.ActivationProhibition],
    -- | CR 303.4 / 301.5: "this creature can't be equipped" (Goblin Brawler).
    attachRestrictions :: [AttachRestriction.AttachRestriction],
    -- | CR 508.1h: Ghostly Prison's {2} per attacking creature.
    attackCosts :: [AttackCost.AttackCost],
    -- | CR 702.3b / 302.6 / 514.2: "this creature can attack as though it didn't have defender".
    rulePermissions :: [RulePermission.RulePermission],
    -- | CR 508.1d: "creatures ... attack each combat if able".
    attackRequirements :: [AttackRequirement.AttackRequirement],
    -- | CR 509.1d: Oppressive Rays' {3} per blocking creature.
    blockCosts :: [BlockCost.BlockCost],
    -- | CR 509.1a: "this creature can block an additional creature each combat".
    blockPermissions :: [BlockPermission.BlockPermission],
    -- | CR 509.1c: "all creatures able to block enchanted creature do so" (Lure).
    blockRequirements :: [BlockRequirement.BlockRequirement],
    -- | CR 508.1c / 509.1b: "enchanted creature can't attack or block" (Pacifism).
    combatRestrictions :: [CombatRestriction.CombatRestriction],
    -- | CR 122.1 / 122.6: "counters can't be put on ..." or "removed from ...".
    counterRestrictions :: [CounterRestriction.CounterRestriction],
    -- | CR 702.122d / 702.196b: "enchanted creature can't ... crew Vehicles", "can't be beamed up".
    keywordCostRestrictions :: [KeywordCostRestriction.KeywordCostRestriction],
    -- | CR 101.2 / CR 400.4a: "creature cards in graveyards and libraries can't enter ...".
    entryRestrictions :: [EntryRestriction.EntryRestriction],
    -- | CR 101.2: "creatures ... can't be sacrificed", "it can't be turned face up".
    objectRestrictions :: [ObjectRestriction.ObjectRestriction],
    -- | CR 115 / 101.2: "creatures can't be the targets of spells".
    targetRestrictions :: [TargetRestriction.TargetRestriction Affected.Affected],
    -- | CR 502.3: "each land ... doesn't untap", "you may choose not to untap this artifact".
    untapRestrictions :: [UntapRestriction.UntapRestriction],
    -- | CR 122.4: "can't have more than seven dream counters on it".
    counterLimits :: [CounterLimit.CounterLimit]
  }
  deriving (Eq, Ord, Show)

-- | CR 702.140e: a merged permanent has all abilities of each card representing
-- it. Field by field rather than a derived instance, so a new field cannot be
-- added without -Werror naming this site.
instance Semigroup RuleAbilities where
  left <> right =
    MkRuleAbilities
      { activationProhibitions = activationProhibitions left <> activationProhibitions right,
        attachRestrictions = attachRestrictions left <> attachRestrictions right,
        attackCosts = attackCosts left <> attackCosts right,
        rulePermissions = rulePermissions left <> rulePermissions right,
        attackRequirements = attackRequirements left <> attackRequirements right,
        blockCosts = blockCosts left <> blockCosts right,
        blockPermissions = blockPermissions left <> blockPermissions right,
        blockRequirements = blockRequirements left <> blockRequirements right,
        combatRestrictions = combatRestrictions left <> combatRestrictions right,
        counterRestrictions = counterRestrictions left <> counterRestrictions right,
        keywordCostRestrictions = keywordCostRestrictions left <> keywordCostRestrictions right,
        entryRestrictions = entryRestrictions left <> entryRestrictions right,
        objectRestrictions = objectRestrictions left <> objectRestrictions right,
        targetRestrictions = targetRestrictions left <> targetRestrictions right,
        untapRestrictions = untapRestrictions left <> untapRestrictions right,
        counterLimits = counterLimits left <> counterLimits right
      }

-- | An object with no card behind it (an ability on the stack) has none of these.
instance Monoid RuleAbilities where
  mempty =
    MkRuleAbilities
      { activationProhibitions = [],
        attachRestrictions = [],
        attackCosts = [],
        rulePermissions = [],
        attackRequirements = [],
        blockCosts = [],
        blockPermissions = [],
        blockRequirements = [],
        combatRestrictions = [],
        counterRestrictions = [],
        keywordCostRestrictions = [],
        entryRestrictions = [],
        objectRestrictions = [],
        targetRestrictions = [],
        untapRestrictions = [],
        counterLimits = []
      }
