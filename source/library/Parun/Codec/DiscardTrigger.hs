{-# LANGUAGE Safe #-}

module Parun.Codec.DiscardTrigger where

import qualified Parun.Codec.Batching as Batching
import qualified Parun.Codec.DiscardSubject as DiscardSubject
import qualified Parun.Codec.DiscardWay as DiscardWay
import qualified Parun.Codec.TriggerFrequency as TriggerFrequency
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Batching as BatchingType
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.DiscardWay as DiscardWayType
import qualified Parun.Types.TriggerFrequency as TriggerFrequencyType

-- | A bare object keyed by the record's field names. AnyDiscard,
-- EachOccurrence and EveryTime write no key.
codec :: Codec.Codec DiscardTrigger.DiscardTrigger
codec =
  Fields.object $
    DiscardTrigger.MkDiscardTrigger
      <$> Fields.required "subject" DiscardSubject.codec DiscardTrigger.subject
      <*> Fields.defaulted "way" DiscardWayType.AnyDiscard DiscardWay.codec DiscardTrigger.way
      <*> Fields.defaulted "batching" BatchingType.EachOccurrence Batching.codec DiscardTrigger.batching
      <*> Fields.defaulted "frequency" TriggerFrequencyType.EveryTime TriggerFrequency.codec DiscardTrigger.frequency
