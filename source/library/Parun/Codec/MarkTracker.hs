{-# LANGUAGE Safe #-}

module Parun.Codec.MarkTracker where

import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.TrackerPlace as TrackerPlace
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.MarkTracker as MarkTracker
import qualified Parun.Types.Quantity as Quantity.Type

codec :: Codec.Codec (MarkTracker.MarkTracker Quantity.Type.Quantity)
codec =
  Fields.object $
    MarkTracker.MkMarkTracker
      <$> Fields.required "place" (TrackerPlace.codec PlayerRef.codec Quantity.codec) MarkTracker.place
      <*> Fields.required "value" Quantity.codec MarkTracker.value
