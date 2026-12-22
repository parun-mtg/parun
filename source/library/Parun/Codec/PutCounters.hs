{-# LANGUAGE Safe #-}

module Parun.Codec.PutCounters where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.PutCountersPart as PutCountersPart
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PutCounters as PutCounters

-- | A bare object keyed by the record's field names, the alternatives, the
-- limit, the slot, the putter and the further placements elided when absent.
-- The tag that picks it is written by Parun.Codec.Effect's PutCounters arm.
--
-- Unprinted: further placements beside a limit or a slot, whose scope over
-- them no card settles. Refused, as Parun.Codec.PutCountersSpec's "rejects
-- also beside totalAtMost" and "rejects also beside slot" prove.
codec :: Codec.Codec PutCounters.PutCounters
codec =
  Fields.objectWith alsoIsPlain $
    PutCounters.MkPutCounters
      <$> Fields.required "kind" (CounterKind.codec Keyword.codec) PutCounters.kind
      <*> Fields.defaulted "alternatives" [] (Common.list (CounterKind.codec Keyword.codec)) PutCounters.alternatives
      <*> Fields.required "quantity" Quantity.codec PutCounters.quantity
      <*> Fields.required "ref" ObjectRef.codec PutCounters.ref
      <*> Fields.defaulted "totalAtMost" Nothing (Common.maybe Common.natural) PutCounters.totalAtMost
      <*> Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) PutCounters.slot
      <*> Fields.defaulted "putter" Nothing (Common.maybe PlayerRef.codec) PutCounters.putter
      <*> Fields.defaulted "also" [] (Common.list PutCountersPart.codec) PutCounters.also

alsoIsPlain :: PutCounters.PutCounters -> Either Text.Text PutCounters.PutCounters
alsoIsPlain put
  | not (Foldable.null (PutCounters.also put)) && Maybe.isJust (PutCounters.totalAtMost put) = Left (Text.pack "PutCounters: also beside totalAtMost is unprinted and not supported")
  | not (Foldable.null (PutCounters.also put)) && Maybe.isJust (PutCounters.slot put) = Left (Text.pack "PutCounters: also beside slot is unprinted and not supported")
  | otherwise = Right put
