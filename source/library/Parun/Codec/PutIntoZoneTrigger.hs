{-# LANGUAGE Safe #-}

module Parun.Codec.PutIntoZoneTrigger where

import qualified Data.Set as Set
import qualified Parun.Codec.ActingPermanent as ActingPermanent
import qualified Parun.Codec.Batching as Batching
import qualified Parun.Codec.TriggerFrequency as TriggerFrequency
import qualified Parun.Codec.TurnScope as TurnScope
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger

-- | A bare object keyed by the record's field names. The destination is
-- required; every other field defaults to PutIntoZoneTrigger.self's and writes
-- no key.
codec :: Codec.Codec PutIntoZoneTrigger.PutIntoZoneTrigger
codec =
  let -- The destination is required, so the zone given here is never read.
      defaults = PutIntoZoneTrigger.self minBound
   in Fields.object $
        PutIntoZoneTrigger.MkPutIntoZoneTrigger
          <$> Fields.defaulted "card" (PutIntoZoneTrigger.card defaults) ActingPermanent.codec PutIntoZoneTrigger.card
          <*> Fields.defaulted "from" Set.empty (Common.set Zone.codec) PutIntoZoneTrigger.from
          <*> Fields.defaulted "orFromNothing" False Common.boolean PutIntoZoneTrigger.orFromNothing
          <*> Fields.required "to" Zone.codec PutIntoZoneTrigger.to
          <*> Fields.defaulted "scope" (PutIntoZoneTrigger.scope defaults) TurnScope.codec PutIntoZoneTrigger.scope
          <*> Fields.defaulted "duringResolution" False Common.boolean PutIntoZoneTrigger.duringResolution
          <*> Fields.defaulted "batching" (PutIntoZoneTrigger.batching defaults) Batching.codec PutIntoZoneTrigger.batching
          <*> Fields.defaulted "frequency" (PutIntoZoneTrigger.frequency defaults) TriggerFrequency.codec PutIntoZoneTrigger.frequency
