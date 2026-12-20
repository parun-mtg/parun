{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.ActiveRuleWaiver where

import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.Expiry as Expiry
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.RuleWaiver as RuleWaiver
import qualified Parun.Codec.Timestamp as Timestamp
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ActiveRuleWaiver as ActiveRuleWaiver

codec :: Codec.Codec ActiveRuleWaiver.ActiveRuleWaiver
codec = Fields.object $ do
  source <- Fields.required "source" ObjectId.codec ActiveRuleWaiver.source
  controller <- Fields.required "controller" PlayerId.codec ActiveRuleWaiver.controller
  timestamp <- Fields.required "timestamp" Timestamp.codec ActiveRuleWaiver.timestamp
  expiry <- Fields.required "expiry" Expiry.codec ActiveRuleWaiver.expiry
  affected <- Fields.required "affected" (Filter.codec Keyword.codec) ActiveRuleWaiver.affected
  waives <- Fields.required "waives" RuleWaiver.codec ActiveRuleWaiver.waives
  while <- Fields.optional "while" Condition.codec ActiveRuleWaiver.while
  pure
    ActiveRuleWaiver.MkActiveRuleWaiver
      { ActiveRuleWaiver.source = source,
        ActiveRuleWaiver.controller = controller,
        ActiveRuleWaiver.timestamp = timestamp,
        ActiveRuleWaiver.expiry = expiry,
        ActiveRuleWaiver.affected = affected,
        ActiveRuleWaiver.waives = waives,
        ActiveRuleWaiver.while = while
      }
