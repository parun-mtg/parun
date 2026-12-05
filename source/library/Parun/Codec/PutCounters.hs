{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.PutCounters where

import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PutCounters as PutCounters

-- | A bare object keyed by the record's field names, the alternatives, the
-- limit, the slot and the putter elided when absent. The tag that picks it is written by Parun.Codec.Effect's PutCounters
-- arm.
codec :: Codec.Codec PutCounters.PutCounters
codec = Fields.object $ do
  kind <- Fields.required "kind" (CounterKind.codec Keyword.codec) PutCounters.kind
  alternatives <- Fields.defaulted "alternatives" [] (Common.list (CounterKind.codec Keyword.codec)) PutCounters.alternatives
  quantity <- Fields.required "quantity" Quantity.codec PutCounters.quantity
  ref <- Fields.required "ref" ObjectRef.codec PutCounters.ref
  totalAtMost <- Fields.defaulted "totalAtMost" Nothing (Common.maybe Common.natural) PutCounters.totalAtMost
  slot <- Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) PutCounters.slot
  putter <- Fields.defaulted "putter" Nothing (Common.maybe PlayerRef.codec) PutCounters.putter
  pure
    PutCounters.MkPutCounters
      { PutCounters.kind = kind,
        PutCounters.alternatives = alternatives,
        PutCounters.quantity = quantity,
        PutCounters.ref = ref,
        PutCounters.totalAtMost = totalAtMost,
        PutCounters.slot = slot,
        PutCounters.putter = putter
      }
