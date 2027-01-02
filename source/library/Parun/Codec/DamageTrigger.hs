{-# LANGUAGE Safe #-}

module Parun.Codec.DamageTrigger where

import qualified Data.Set as Set
import qualified Parun.Codec.ActingPermanent as ActingPermanent
import qualified Parun.Codec.Batching as Batching
import qualified Parun.Codec.Comparison as Comparison
import qualified Parun.Codec.DamageKind as DamageKind
import qualified Parun.Codec.DamageRecipient as DamageRecipient
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.TriggerFrequency as TriggerFrequency
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Batching as BatchingType
import qualified Parun.Types.Comparison as ComparisonType
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.TriggerFrequency as TriggerFrequencyType

-- | A bare object keyed by the record's field names. Any kind, any
-- recipient, any amount, a summed one, every occurrence and each one apart
-- write no key.
codec :: Codec.Codec DamageTrigger.DamageTrigger
codec =
  Fields.object $
    DamageTrigger.MkDamageTrigger
      <$> Fields.required "actor" ActingPermanent.codec DamageTrigger.actor
      <*> Fields.defaulted "kind" Nothing (Common.maybe DamageKind.codec) DamageTrigger.kind
      <*> Fields.defaulted "recipients" Set.empty (Common.set (DamageRecipient.codec Keyword.codec)) DamageTrigger.recipients
      <*> Fields.defaulted "comparison" ComparisonType.AtLeast Comparison.codec DamageTrigger.comparison
      <*> Fields.defaulted "amount" 0 Common.natural DamageTrigger.amount
      <*> Fields.defaulted "perRecipient" False Common.boolean DamageTrigger.perRecipient
      <*> Fields.defaulted "frequency" TriggerFrequencyType.EveryTime TriggerFrequency.codec DamageTrigger.frequency
      <*> Fields.defaulted "batching" BatchingType.EachOccurrence Batching.codec DamageTrigger.batching
      <*> Fields.defaulted "fightOrBite" False Common.boolean DamageTrigger.fightOrBite
      <*> Fields.defaulted "lethal" False Common.boolean DamageTrigger.lethal
