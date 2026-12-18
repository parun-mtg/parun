{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.AttackRequirement where

import qualified Data.Text as Text
import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.CandidateScope as CandidateScope
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.RequiredDefender as RequiredDefender
import qualified Parun.Codec.RequirementArity as RequirementArity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AttackRequirement as AttackRequirement
import qualified Parun.Types.CandidateScope as CandidateScopeType
import qualified Parun.Types.RequirementArity as RequirementArity

-- | "object", "while" and "arity" are all ordinary defaulted fields, omitted
-- when the card narrows neither axis and means CR 508.1d's own counting -- one
-- requirement per creature the subject names. "while" is spelled exactly as
-- Parun.Codec.BlockPermission spells the same clause (CR 611.3a) and as
-- Parun.Codec.CombatRestriction spells its opposite, "unless".
--
-- The key is "subject" and not "attacker": CR 508.1d's requirement names the
-- creatures REQUIRED to attack, where CR 509.1c's names the attacker to be
-- blocked. Same shape, opposite axis (Parun.Types.AttackRequirement).
--
-- The wire format is unchanged by the conversion to a bundle; what it adds is
-- the schema.
--
-- Unprinted: "ifAttacking" beside an "object" or beside AnySubject, and an
-- "ifAttackingAmong" of EveryCandidate without "ifAttacking". Each is
-- refused, and Parun.Codec.AttackRequirementSpec's "rejects" cases prove it.
codec :: Codec.Codec AttackRequirement.AttackRequirement
codec = Fields.objectWith conditionalIsPrinted $ do
  subject <- Fields.required "subject" Affected.codec AttackRequirement.subject
  object <- Fields.defaulted "object" Nothing (Common.maybe RequiredDefender.codec) AttackRequirement.object
  while <- Fields.defaulted "while" Nothing (Common.maybe Condition.codec) AttackRequirement.while
  ifAttacking <- Fields.defaulted "ifAttacking" Nothing (Common.maybe Affected.codec) AttackRequirement.ifAttacking
  ifAttackingAmong <- Fields.defaulted "ifAttackingAmong" CandidateScopeType.SameController CandidateScope.codec AttackRequirement.ifAttackingAmong
  arity <- Fields.defaulted "arity" RequirementArity.EachSubject RequirementArity.codec AttackRequirement.arity
  pure
    AttackRequirement.MkAttackRequirement
      { AttackRequirement.subject = subject,
        AttackRequirement.object = object,
        AttackRequirement.while = while,
        AttackRequirement.ifAttacking = ifAttacking,
        AttackRequirement.ifAttackingAmong = ifAttackingAmong,
        AttackRequirement.arity = arity
      }

conditionalIsPrinted :: AttackRequirement.AttackRequirement -> Either Text.Text AttackRequirement.AttackRequirement
conditionalIsPrinted requirement = case (AttackRequirement.ifAttacking requirement, AttackRequirement.object requirement, AttackRequirement.arity requirement) of
  (Nothing, _, _) -> case AttackRequirement.ifAttackingAmong requirement of
    CandidateScopeType.SameController -> Right requirement
    CandidateScopeType.EveryCandidate -> Left (Text.pack "AttackRequirement: ifAttackingAmong without ifAttacking is unprinted and not supported")
  (Just _, Nothing, RequirementArity.EachSubject) -> Right requirement
  _ -> Left (Text.pack "AttackRequirement: ifAttacking beside an object or AnySubject is unprinted and not supported")
