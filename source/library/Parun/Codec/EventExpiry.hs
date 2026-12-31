{-# LANGUAGE Safe #-}

module Parun.Codec.EventExpiry where

import qualified Parun.Codec.DurationEvent as DurationEvent
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.WhileLimit as WhileLimit
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EventExpiry as EventExpiry
import qualified Parun.Types.WhileLimit as WhileLimit.Type

-- | A bare object keyed by the record's field names, Parun.Codec.PaidExpiry's shape.
codec :: Codec.Codec EventExpiry.EventExpiry
codec =
  Fields.object $
    EventExpiry.MkEventExpiry
      <$> Fields.required "controller" PlayerId.codec EventExpiry.controller
      <*> Fields.required "event" DurationEvent.codec EventExpiry.event
      <*> Fields.defaulted "limit" WhileLimit.Type.Unlimited WhileLimit.codec EventExpiry.limit
