{-# LANGUAGE Safe #-}

module Parun.Codec.RulePermission where

import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.AimedAt as AimedAt
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.RuleWaiver as RuleWaiver
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.RulePermission as RulePermission
import qualified Parun.Types.RuleWaiver as RuleWaiver.Type

-- | An object with named keys, `while`, `against` and `attackers` omitted when
-- Nothing,
-- `waives` when Defender.
codec :: Codec.Codec RulePermission.RulePermission
codec =
  Fields.object $
    RulePermission.MkRulePermission
      <$> Fields.required "affected" Affected.codec RulePermission.affected
      <*> Fields.defaulted "while" Nothing (Common.maybe Condition.codec) RulePermission.while
      <*> Fields.defaulted "waives" RuleWaiver.Type.Defender RuleWaiver.codec RulePermission.waives
      <*> Fields.defaulted "against" Nothing (Common.maybe AimedAt.codec) RulePermission.against
      <*> Fields.defaulted "attackers" Nothing (Common.maybe (Filter.codec Keyword.codec)) RulePermission.attackers
