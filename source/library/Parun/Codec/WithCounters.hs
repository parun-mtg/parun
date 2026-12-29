{-# LANGUAGE Safe #-}

module Parun.Codec.WithCounters where

import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CounterKind as CounterKind.Type
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.WithCounters as WithCounters

-- | An array of kind/count pairs ascending by kind, EntryRiders' counter
-- spelling reused, the two payloads saying the same thing about the same rule
-- (CR 614.1c, CR 122.6).
--
-- 'Common.nonEmptyKeyedList' and not 'Common.keyedList': an empty array would
-- be a row that places nothing, which no card prints.
codec :: Codec.Codec WithCounters.WithCounters
codec =
  Common.wrapper (Common.nonEmptyKeyedList counter) WithCounters.MkWithCounters WithCounters.counters

-- | One counter kind and the count an object enters with, which is a Quantity
-- rather than a number (CR 122.6, CR 107.3): Printlifter Ooze's "X +1/+1
-- counters on it".
counter :: Codec.Codec (CounterKind.Type.CounterKind Keyword.Type.Keyword, Quantity.Type.Quantity)
counter =
  Fields.object $
    (,)
      <$> Fields.required "kind" (CounterKind.codec Keyword.codec) fst
      <*> Fields.required "count" Quantity.codec snd
