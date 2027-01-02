{-# LANGUAGE Safe #-}

module Parun.Codec.LoggedEvent where

import qualified Parun.Codec.EventGroup as EventGroup
import qualified Parun.Codec.GameEvent as GameEvent
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.LoggedEvent as LoggedEvent

codec :: Codec.Codec LoggedEvent.LoggedEvent
codec =
  Fields.object $
    LoggedEvent.MkLoggedEvent
      <$> Fields.required "group" EventGroup.codec LoggedEvent.group
      <*> Fields.required "event" GameEvent.codec LoggedEvent.event
      <*> Fields.defaulted "audience" Nothing (Common.maybe (Common.set PlayerId.codec)) LoggedEvent.audience
