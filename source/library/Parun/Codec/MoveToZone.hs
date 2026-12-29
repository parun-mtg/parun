{-# LANGUAGE Safe #-}

module Parun.Codec.MoveToZone where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.EntryRiders as EntryRiders
import qualified Parun.Codec.LibraryPlacement as LibraryPlacement
import qualified Parun.Codec.MoveDuration as MoveDuration
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.Piling as Piling
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.Piling as Piling

-- | Six independently elided keys, each omitted when it is its default.
codec :: (Typeable.Typeable ability, Eq ability) => Codec.Codec ability -> Codec.Codec (MoveToZone.MoveToZone ability)
codec abilityCodec =
  Fields.object $
    MoveToZone.MkMoveToZone
      <$> Fields.required "ref" ObjectRef.codec MoveToZone.ref
      <*> Fields.required "zone" Zone.codec MoveToZone.zone
      <*> Fields.defaulted "riders" EntryRiders.defaultValue (EntryRiders.codec abilityCodec) MoveToZone.riders
      <*> Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) MoveToZone.slot
      <*> Fields.defaulted "origin" Nothing (Common.maybe Zone.codec) MoveToZone.origin
      <*> Fields.defaulted "placement" LibraryPlacement.defaultValue LibraryPlacement.codec MoveToZone.placement
      <*> Fields.defaulted "duration" Nothing (Common.maybe MoveDuration.codec) MoveToZone.duration
      <*> Fields.defaulted "piling" Piling.Unpiled Piling.codec MoveToZone.piling
