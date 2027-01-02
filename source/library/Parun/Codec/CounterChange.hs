{-# LANGUAGE Safe #-}

module Parun.Codec.CounterChange where

import qualified Data.Set as Set
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CounterChange as CounterChange

-- | Runtime-only: GameEvent serialises transcripts, never card data.
codec :: Codec.Codec CounterChange.CounterChange
codec =
  Fields.object $
    CounterChange.MkCounterChange
      <$> Fields.required "object" ObjectId.codec CounterChange.object
      <*> Fields.required "kind" (CounterKind.codec Keyword.codec) CounterChange.kind
      <*> Fields.required "before" Common.natural CounterChange.before
      <*> Fields.required "after" Common.natural CounterChange.after
      <*> Fields.required "snapshot" ObjectSnapshot.codec CounterChange.snapshot
      <*> Fields.optional "remover" PlayerId.codec CounterChange.remover
      <*> Fields.defaulted "damagers" Set.empty (Common.set PlayerId.codec) CounterChange.damagers
