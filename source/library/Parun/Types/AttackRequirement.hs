{-# LANGUAGE Safe #-}

module Parun.Types.AttackRequirement where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.RequiredDefender as RequiredDefender
import qualified Parun.Types.RequirementArity as RequirementArity

-- | CR 508.1d: one printed ATTACKING REQUIREMENT, gathered LIVE from the battlefield on every read.
data AttackRequirement = MkAttackRequirement
  { -- | Which creatures are required to attack, re-derived whenever asked (CR 611.2c, 613.11).
    subject :: Affected.Affected,
    -- | CR 508.1d: whom it has to attack; Nothing is obeyed by any announcement (CR 508.1b).
    object :: Maybe RequiredDefender.RequiredDefender,
    -- | CR 508.1d's condition as an "as long as" clause (CR 611.3a); Nothing is ungated.
    --
    -- A gate that HOLDS puts the requirement in force, the opposite of
    -- Parun.Types.CombatRestriction's "unless". Its "you" is the controller of
    -- the permanent printing it (CR 109.5).
    while :: Maybe Condition.Condition,
    -- | CR 508.1d: binds only as a creature this names, of the same player, attacks, if given.
    --
    -- Unprinted: a value beside an `object` or beside
    -- RequirementArity.AnySubject, refused by Parun.Codec.AttackRequirement.
    ifAttacking :: Maybe Affected.Affected,
    -- | Whether `ifAttacking`'s creatures must share the subject's controller (CR 805.10b).
    --
    -- Unprinted: EveryCandidate without `ifAttacking`, refused by
    -- Parun.Codec.AttackRequirement.
    ifAttackingAmong :: CandidateScope.CandidateScope,
    -- | CR 508.1d: one requirement per creature the subject names, or one that any of them obeys.
    arity :: RequirementArity.RequirementArity
  }
  deriving (Eq, Ord, Show)
