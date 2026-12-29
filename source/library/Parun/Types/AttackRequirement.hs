{-# LANGUAGE Safe #-}

module Parun.Types.AttackRequirement where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.RequiredDefender as RequiredDefender
import qualified Parun.Types.RequirementArity as RequirementArity

-- | CR 508.1d: one printed ATTACKING REQUIREMENT. Curse of the Nightly Hunt's
-- "creatures enchanted player controls attack each combat if able".
--
-- The twin of Parun.Types.BlockRequirement, which argues why neither
-- Parun.Types.StaticAbility nor Parun.Types.PlayerStaticAbility can hold a
-- requirement. Gathered LIVE from the battlefield on every read.
data AttackRequirement = MkAttackRequirement
  { -- | Which creatures are required to attack. An Affected, not a bare
    -- ObjectId, so the set is re-derived every time it is asked. CR 611.2c and
    -- CR 613.11 are why Affected.TheseObjects is the arm this field has no use
    -- for: a rule-modifying continuous effect can affect objects that were not
    -- affected when it began.
    --
    -- How many requirements the Affected states is the `arity` field below,
    -- CR 508.1d's own counting being one per creature.
    subject :: Affected.Affected,
    -- | CR 508.1d's OBJECT axis -- WHOM the creature has to attack. Nothing is
    -- the unnarrowed requirement (Curse of the Nightly Hunt's "attack each
    -- combat if able"), which Parun.Engine.AttackRequirement instantiates as one
    -- pair per announcement CR 508.1b admits, so any announcement obeys it.
    --
    -- A Parun.Types.RequiredDefender and not the AttackTarget
    -- Parun.Types.ActiveAttackRequirement carries: that carrier's producer reads
    -- its ref once at resolution, and a static ability has no resolution. The
    -- type says why neither PlayerRef nor PlayerScope reaches the phrase.
    object :: Maybe RequiredDefender.RequiredDefender,
    -- | CR 508.1d's "or that it attacks if some condition is met", as an "as
    -- long as" clause (CR 611.3a): Otarian Juggernaut's threshold. Nothing is
    -- the ungated requirement.
    --
    -- A gate that HOLDS puts the requirement in force, the opposite of
    -- Parun.Types.CombatRestriction's "unless". Re-read on every look, and the
    -- "you" inside it is the controller of the permanent printing the sentence
    -- (CR 109.5).
    while :: Maybe Condition.Condition,
    -- | CR 508.1d's second shape where the condition is the DECLARATION itself:
    -- the requirement binds a player's subject creatures only in a declaration
    -- in which a creature this names and that player controls attacks. War's
    -- Toll's "if a creature an opponent controls attacks, all creatures that
    -- opponent controls attack". Nothing is the unconditioned requirement.
    --
    -- Unprinted: a value beside an `object` or beside RequirementArity.AnySubject,
    -- refused by Parun.Codec.AttackRequirement.
    ifAttacking :: Maybe Affected.Affected,
    -- | Which of `ifAttacking`'s creatures oblige a subject creature by
    -- attacking: SameController for War's Toll's "all creatures that opponent
    -- controls", EveryCandidate for Magnetic Web's unbound "all creatures with
    -- magnet counters on them". The two differ only in CR 805.10b's combined
    -- attack.
    --
    -- Unprinted: EveryCandidate without `ifAttacking`, refused by
    -- Parun.Codec.AttackRequirement.
    ifAttackingAmong :: CandidateScope.CandidateScope,
    -- | CR 508.1d counted: whether the sentence states one requirement per
    -- creature the subject names (Curse of the Nightly Hunt) or ONE over them
    -- all, obeyed by any single one of them (Seeker of Slaanesh's "each
    -- opponent must attack with at least one creature each combat if able").
    --
    -- ONE group per requirement, where Parun.Types.BlockRequirement's is one per
    -- attacker the object axis names: this side's object axis says WHOM the
    -- creature must attack rather than naming a second set of creatures, so the
    -- group is the subject set crossed with every announcement the object
    -- admits, obeyed by attacking with any one of them.
    arity :: RequirementArity.RequirementArity
  }
  deriving (Eq, Ord, Show)
