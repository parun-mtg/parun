{-# LANGUAGE Safe #-}

module Parun.Codec.EntryOrigin where

import qualified Data.Map.Strict as Map
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EntryOrigin as EntryOrigin

-- | `holder` defaulted to absent, `index` to 0 and `counters` to none, so a
-- shared zone is its zone alone.
codec :: Codec.Codec EntryOrigin.EntryOrigin
codec =
  Fields.object $
    EntryOrigin.MkEntryOrigin
      <$> Fields.required "zone" Zone.codec EntryOrigin.zone
      <*> Fields.defaulted "holder" Nothing (Common.maybe PlayerId.codec) EntryOrigin.holder
      <*> Fields.defaulted "index" 0 Common.natural EntryOrigin.index
      <*> Fields.defaulted "counters" Map.empty (Common.multiset (CounterKind.codec Keyword.codec)) EntryOrigin.counters
