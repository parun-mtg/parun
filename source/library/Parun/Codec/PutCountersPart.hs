{-# LANGUAGE Safe #-}

module Parun.Codec.PutCountersPart where

import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PutCountersPart as PutCountersPart

-- | A bare object keyed by the record's field names, written inside
-- Parun.Codec.PutCounters' "also" array.
codec :: Codec.Codec PutCountersPart.PutCountersPart
codec =
  Fields.object $
    PutCountersPart.MkPutCountersPart
      <$> Fields.required "kind" (CounterKind.codec Keyword.codec) PutCountersPart.kind
      <*> Fields.defaulted "alternatives" [] (Common.list (CounterKind.codec Keyword.codec)) PutCountersPart.alternatives
      <*> Fields.required "quantity" Quantity.codec PutCountersPart.quantity
      <*> Fields.required "ref" ObjectRef.codec PutCountersPart.ref
