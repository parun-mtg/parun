{-# LANGUAGE Safe #-}

module Parun.Codec.PutCounterOfEachKind where

import qualified Parun.Codec.CounterKindsFrom as CounterKindsFrom
import qualified Parun.Codec.KindsPut as KindsPut
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.KindsPut as KindsPut
import qualified Parun.Types.PutCounterOfEachKind as PutCounterOfEachKind

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.Effect's PutCounterOfEachKind arm.
codec :: Codec.Codec PutCounterOfEachKind.PutCounterOfEachKind
codec =
  Fields.object $
    PutCounterOfEachKind.MkPutCounterOfEachKind
      <$> Fields.required "among" CounterKindsFrom.codec PutCounterOfEachKind.among
      <*> Fields.defaulted "kinds" KindsPut.Every KindsPut.codec PutCounterOfEachKind.kinds
      <*> Fields.defaulted "onlyLacking" False Common.boolean PutCounterOfEachKind.onlyLacking
      <*> Fields.required "ref" ObjectRef.codec PutCounterOfEachKind.ref
      <*> Fields.defaulted "tally" Nothing (Common.maybe SlotName.codec) PutCounterOfEachKind.tally
