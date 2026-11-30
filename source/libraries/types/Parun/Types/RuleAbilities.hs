{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.RuleAbilities where

import qualified Data.Data as Data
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
-- rather than objects" -- the sixteen lists Parun.Types.Face carries beside its
-- keywords and its static abilities, and which no layer of CR 613 touches.
--
-- ONE bundle rather than sixteen fields on Parun.Types.ProjectedCharacteristics,
-- because the sixteen share a single posture down to the line: each is seeded
-- from the printed face, rewritten by no layer, and read by exactly one engine
-- module outside the layer fold. Grouping them makes CR 702.140e's union one
-- `<>` and CR 707.2a's copy one field, so a seventeenth family cannot be added
-- to the record and left out of either; see #3373.
--
-- Face keeps the sixteen apart because a card's JSON names each one; nothing
-- here needs that, since every reader asks for one field by name.
data RuleAbilities = MkRuleAbilities
  { -- | CR 602.5: "its activated abilities can't be activated" (Arrest).
    activationProhibitions :: [ActivationProhibition.ActivationProhibition],
    -- | CR 303.4 / 301.5: "this creature can't be equipped" (Goblin Brawler).
    attachRestrictions :: [AttachRestriction.AttachRestriction],
    -- | CR 508.1h: Ghostly Prison's {2} per attacking creature.
    attackCosts :: [AttackCost.AttackCost],
    -- | CR 702.3b / 302.6 / 514.2: "this creature can attack as though it didn't
    -- have defender" (Prison Barricade kicked), "as though it had haste",
    -- "damage isn't removed from this creature during cleanup steps".
    rulePermissions :: [RulePermission.RulePermission],
    -- | CR 508.1d: "creatures ... attack each combat if able" (Curse of the
    -- Nightly Hunt).
    attackRequirements :: [AttackRequirement.AttackRequirement],
    -- | CR 509.1d: Oppressive Rays' {3} per blocking creature.
    blockCosts :: [BlockCost.BlockCost],
    -- | CR 509.1a: "this creature can block an additional creature each combat"
    -- (Foriysian Brigade).
    blockPermissions :: [BlockPermission.BlockPermission],
    -- | CR 509.1c: "all creatures able to block enchanted creature do so" (Lure).
    blockRequirements :: [BlockRequirement.BlockRequirement],
    -- | CR 508.1c / 509.1b: "enchanted creature can't attack or block" (Pacifism).
    combatRestrictions :: [CombatRestriction.CombatRestriction],
    -- | CR 122.6: "counters can't be put on ..." (Solemnity).
    counterRestrictions :: [CounterRestriction.CounterRestriction],
    -- | CR 702.122d / 702.196b: "enchanted creature can't ... crew Vehicles"
    -- (Revoke Privileges), "can't be beamed up" (Marooned).
    keywordCostRestrictions :: [KeywordCostRestriction.KeywordCostRestriction],
    -- | CR 101.2 / CR 400.4a (see Parun.Types.EntryRestriction): "creature cards
    -- in graveyards and libraries can't enter the battlefield" (Grafdigger's Cage).
    entryRestrictions :: [EntryRestriction.EntryRestriction],
    -- | CR 101.2: "creatures you control but don't own ... can't be sacrificed"
    -- (Garland, Royal Kidnapper), "it can't be turned face up" (Unable to Scream).
    objectRestrictions :: [ObjectRestriction.ObjectRestriction],
    -- | CR 115 / 101.2: "creatures can't be the targets of spells" (Dense
    -- Foliage).
    targetRestrictions :: [TargetRestriction.TargetRestriction Affected.Affected],
    -- | CR 502.3: "each land with an activated ability that isn't a mana ability
    -- doesn't untap during its controller's untap step" (Tsabo's Web), and "you
    -- may choose not to untap this artifact during your untap step" (Amber
    -- Prison).
    untapRestrictions :: [UntapRestriction.UntapRestriction],
    -- | CR 122.4: "can't have more than seven dream counters on it" (Rasputin
    -- Dreamweaver).
    counterLimits :: [CounterLimit.CounterLimit]
  }
  deriving (Data.Data, Eq, Ord, Show)

-- | CR 702.140e: a merged permanent has all abilities of each card representing
-- it, which for these sixteen families is concatenation. Field by field rather
-- than a derived instance, so a seventeenth field cannot be added without
-- -Werror naming this site.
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

-- | An object with no card behind it (an ability on the stack) has none of
-- these, which is also what CR 613.1f's strip would leave if any layer reached
-- them.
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
