{-# LANGUAGE Safe #-}

module Parun.Codec.ZoneChangeR where

import qualified Data.Sequence as Seq
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.LibraryPosition as LibraryPosition
import qualified Parun.Codec.WithCounters as WithCounters
import qualified Parun.Codec.Zone as Zone
import qualified Parun.Codec.ZoneChangePattern as ZoneChangePattern
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be (#1464).
codec ::
  (Typeable.Typeable effect, Eq effect) =>
  Codec.Codec effect ->
  Codec.Codec (ZoneChangeR.ZoneChangeR effect)
codec effectCodec =
  Fields.object $
    ZoneChangeR.MkZoneChangeR
      <$> Fields.required "matching" ZoneChangePattern.codec ZoneChangeR.matching
      <*> Fields.required "destination" Zone.codec ZoneChangeR.destination
      <*> Fields.defaulted "revealing" False Common.boolean ZoneChangeR.revealing
      <*> Fields.defaulted "shuffling" False Common.boolean ZoneChangeR.shuffling
      <*> Fields.defaulted "position" LibraryPosition.defaultValue LibraryPosition.codec ZoneChangeR.position
      <*> Fields.defaulted "optional" False Common.boolean ZoneChangeR.optional
      <*> Fields.defaulted "counters" Nothing (Common.maybe WithCounters.codec) ZoneChangeR.counters
      <*> Fields.defaulted "riders" Seq.empty (Common.seq effectCodec) ZoneChangeR.riders
