{-# LANGUAGE Safe #-}

module Parun.Codec.TrackerChange where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.TrackerPlace as TrackerPlace
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.TrackerChange as TrackerChange

codec :: Codec.Codec TrackerChange.TrackerChange
codec =
  Fields.object $
    TrackerChange.MkTrackerChange
      <$> Fields.required "object" ObjectId.codec TrackerChange.object
      <*> Fields.required "place" (TrackerPlace.codec PlayerId.codec Common.natural) TrackerChange.place
      <*> Fields.required "before" Common.natural TrackerChange.before
      <*> Fields.required "after" Common.natural TrackerChange.after
