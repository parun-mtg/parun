{-# LANGUAGE Safe #-}

module Parun.Codec.MillTrigger where

import qualified Parun.Codec.Batching as Batching
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Batching as BatchingType
import qualified Parun.Types.MillTrigger as MillTrigger

-- | A bare object keyed by the record's field names. No player and
-- EachOccurrence write no key; the unrestricted card spells itself out as the
-- trivial Filter, Parun.Codec.PlaysLand's posture.
codec :: Codec.Codec MillTrigger.MillTrigger
codec =
  Fields.object $
    MillTrigger.MkMillTrigger
      <$> Fields.defaulted "player" Nothing (Common.maybe PlayerRelation.codec) MillTrigger.player
      <*> Fields.required "filter" (Filter.codec Keyword.codec) MillTrigger.filter
      <*> Fields.defaulted "batching" BatchingType.EachOccurrence Batching.codec MillTrigger.batching
