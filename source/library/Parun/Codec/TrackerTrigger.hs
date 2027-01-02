{-# LANGUAGE Safe #-}

module Parun.Codec.TrackerTrigger where

import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.TrackerPlace as TrackerPlace
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.TrackerTrigger as TrackerTrigger

codec :: Codec.Codec TrackerTrigger.TrackerTrigger
codec =
  Fields.object $
    TrackerTrigger.MkTrackerTrigger
      <$> Fields.required "place" (TrackerPlace.codec PlayerRelation.codec Common.natural) TrackerTrigger.place
      <*> Fields.optional "from" Common.natural TrackerTrigger.from
      <*> Fields.optional "to" Common.natural TrackerTrigger.to
