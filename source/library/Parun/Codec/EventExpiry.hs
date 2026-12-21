{-# LANGUAGE Safe #-}

module Parun.Codec.EventExpiry where

import qualified Parun.Codec.DurationEvent as DurationEvent
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EventExpiry as EventExpiry

-- | A bare object keyed by the record's field names, Parun.Codec.PaidExpiry's shape.
codec :: Codec.Codec EventExpiry.EventExpiry
codec =
  Fields.object $
    EventExpiry.MkEventExpiry
      <$> Fields.required "controller" PlayerId.codec EventExpiry.controller
      <*> Fields.required "event" DurationEvent.codec EventExpiry.event
