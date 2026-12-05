{-# LANGUAGE ApplicativeDo #-}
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
codec = Fields.object $ do
  affected <- Fields.required "affected" Affected.codec RulePermission.affected
  while <- Fields.defaulted "while" Nothing (Common.maybe Condition.codec) RulePermission.while
  waives <- Fields.defaulted "waives" RuleWaiver.Type.Defender RuleWaiver.codec RulePermission.waives
  against <- Fields.defaulted "against" Nothing (Common.maybe AimedAt.codec) RulePermission.against
  attackers <- Fields.defaulted "attackers" Nothing (Common.maybe (Filter.codec Keyword.codec)) RulePermission.attackers
  pure RulePermission.MkRulePermission {RulePermission.affected = affected, RulePermission.while = while, RulePermission.waives = waives, RulePermission.against = against, RulePermission.attackers = attackers}
