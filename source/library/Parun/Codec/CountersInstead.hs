{-# LANGUAGE Safe #-}

module Parun.Codec.CountersInstead where

import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CountersInstead as CountersInstead

codec :: Codec.Codec CountersInstead.CountersInstead
codec =
  Fields.object $
    CountersInstead.MkCountersInstead
      <$> Fields.required "kind" (CounterKind.codec Keyword.codec) CountersInstead.kind
      <*> Fields.required "filter" (Filter.codec Keyword.codec) CountersInstead.filter
