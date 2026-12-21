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
codec =
  Fields.object $
    ActiveRuleWaiver.MkActiveRuleWaiver
      <$> Fields.required "source" ObjectId.codec ActiveRuleWaiver.source
      <*> Fields.required "controller" PlayerId.codec ActiveRuleWaiver.controller
      <*> Fields.required "timestamp" Timestamp.codec ActiveRuleWaiver.timestamp
      <*> Fields.required "expiry" Expiry.codec ActiveRuleWaiver.expiry
      <*> Fields.required "affected" (Filter.codec Keyword.codec) ActiveRuleWaiver.affected
      <*> Fields.required "waives" RuleWaiver.codec ActiveRuleWaiver.waives
      <*> Fields.optional "while" Condition.codec ActiveRuleWaiver.while
