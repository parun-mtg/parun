{-# LANGUAGE Safe #-}

module Parun.Codec.RemoveCountersAmong where

import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.RemovalCount as RemovalCount
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.WhichCounters as WhichCounters
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong

-- | A bare object keyed by the record's field names; Parun.Codec.Effect's
-- RemoveCountersAmong arm writes the tag. The tally slot and the removers are
-- elided when absent. Every count is accepted for counters of one kind or any.
codec :: Codec.Codec RemoveCountersAmong.RemoveCountersAmong
codec =
  Fields.object $
    RemoveCountersAmong.MkRemoveCountersAmong
      <$> Fields.required "count" RemovalCount.codec RemoveCountersAmong.count
      <*> Fields.required "from" ObjectRef.codec RemoveCountersAmong.from
      <*> Fields.required "kind" (WhichCounters.codec Keyword.codec) RemoveCountersAmong.kind
      <*> Fields.defaulted "tally" Nothing (Common.maybe SlotName.codec) RemoveCountersAmong.tally
      <*> Fields.defaulted "removers" Nothing (Common.maybe PlayerRef.codec) RemoveCountersAmong.removers
