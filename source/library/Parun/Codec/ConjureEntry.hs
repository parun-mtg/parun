{-# LANGUAGE Safe #-}

module Parun.Codec.ConjureEntry where

import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.TapState as TapState
import qualified Parun.Codec.WithCounters as WithCounters
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ConjureEntry as ConjureEntry

-- | Every key defaulted, @tapped@ in Parun.Codec.EntryRiders' spelling, so a sentence states only what it prints.
codec :: Codec.Codec ConjureEntry.ConjureEntry
codec =
  Fields.object $
    ConjureEntry.MkConjureEntry
      <$> Fields.defaulted "tapped" (ConjureEntry.tapped ConjureEntry.defaultValue) TapState.codec ConjureEntry.tapped
      <*> Fields.defaulted "attacking" (ConjureEntry.attacking ConjureEntry.defaultValue) Common.boolean ConjureEntry.attacking
      <*> Fields.defaulted "attachedTo" (ConjureEntry.attachedTo ConjureEntry.defaultValue) (Common.maybe SlotName.codec) ConjureEntry.attachedTo
      <*> Fields.defaulted "counters" (ConjureEntry.counters ConjureEntry.defaultValue) (Common.keyedList WithCounters.counter) ConjureEntry.counters
