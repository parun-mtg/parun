{-# LANGUAGE Safe #-}

module Parun.Codec.BlockRequirement where

import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.RequiredBlockers as RequiredBlockers
import qualified Parun.Codec.RequirementArity as RequirementArity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BlockRequirement as BlockRequirement
import qualified Parun.Types.RequiredBlockers as RequiredBlockers
import qualified Parun.Types.RequirementArity as RequirementArity

-- | Every key is optional. "attacker" and "subject", CR 509.1c's axes, default
-- to unrestricted on that axis; "while" is CR 611.3a's clause, the opposite of
-- Parun.Codec.CombatRestriction's "unless"; "arity" defaults to CR 509.1c's own
-- counting, one requirement per creature; and "blockers" to one or more.
codec :: Codec.Codec BlockRequirement.BlockRequirement
codec =
  Fields.object $
    BlockRequirement.MkBlockRequirement
      <$> Fields.defaulted "subject" Nothing (Common.maybe Affected.codec) BlockRequirement.subject
      <*> Fields.defaulted "attacker" Nothing (Common.maybe Affected.codec) BlockRequirement.attacker
      <*> Fields.defaulted "while" Nothing (Common.maybe Condition.codec) BlockRequirement.while
      <*> Fields.defaulted "arity" RequirementArity.EachSubject RequirementArity.codec BlockRequirement.arity
      <*> Fields.defaulted "blockers" (RequiredBlockers.AtLeast 1) RequiredBlockers.codec BlockRequirement.blockers
