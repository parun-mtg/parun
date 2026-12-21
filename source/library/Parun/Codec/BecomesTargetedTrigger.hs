{-# LANGUAGE Safe #-}

module Parun.Codec.BecomesTargetedTrigger where

import qualified Parun.Codec.Batching as Batching
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordFamily as KeywordFamily
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.StackObjectKind as StackObjectKind
import qualified Parun.Codec.TargetedSubject as TargetedSubject
import qualified Parun.Codec.TriggerFrequency as TriggerFrequency
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BecomesTargetedTrigger as BecomesTargetedTrigger

-- | A bare object keyed by the record's field names. Every field at its
-- default writes no key (BecomesTargetedTrigger.defaultValue).
codec :: Codec.Codec BecomesTargetedTrigger.BecomesTargetedTrigger
codec =
  Fields.object $
    BecomesTargetedTrigger.MkBecomesTargetedTrigger
      <$> Fields.defaulted "subject" (BecomesTargetedTrigger.subject BecomesTargetedTrigger.defaultValue) TargetedSubject.codec BecomesTargetedTrigger.subject
      <*> Fields.defaulted "relation" (BecomesTargetedTrigger.relation BecomesTargetedTrigger.defaultValue) PlayerRelation.codec BecomesTargetedTrigger.relation
      <*> Fields.defaulted "kinds" (BecomesTargetedTrigger.kinds BecomesTargetedTrigger.defaultValue) (Common.set StackObjectKind.codec) BecomesTargetedTrigger.kinds
      <*> Fields.defaulted "batching" (BecomesTargetedTrigger.batching BecomesTargetedTrigger.defaultValue) Batching.codec BecomesTargetedTrigger.batching
      <*> Fields.defaulted "zones" (BecomesTargetedTrigger.zones BecomesTargetedTrigger.defaultValue) (Common.set Zone.codec) BecomesTargetedTrigger.zones
      <*> Fields.defaulted "frequency" (BecomesTargetedTrigger.frequency BecomesTargetedTrigger.defaultValue) TriggerFrequency.codec BecomesTargetedTrigger.frequency
      <*> Fields.defaulted "sourceKeyword" Nothing (Common.maybe KeywordFamily.codec) BecomesTargetedTrigger.sourceKeyword
      <*> Fields.defaulted "sourceFilter" Nothing (Common.maybe (Filter.codec Keyword.codec)) BecomesTargetedTrigger.sourceFilter
      <*> Fields.defaulted "exceptChangedBy" Nothing (Common.maybe (Filter.codec Keyword.codec)) BecomesTargetedTrigger.exceptChangedBy
      <*> Fields.defaulted "chosenOnly" False Common.boolean BecomesTargetedTrigger.chosenOnly
