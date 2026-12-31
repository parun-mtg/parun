{-# LANGUAGE Safe #-}

module Parun.Codec.TriggerAudience where

import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.TriggerAudience as TriggerAudience

codec :: Codec.Codec TriggerAudience.TriggerAudience
codec =
  Fields.object $
    TriggerAudience.MkTriggerAudience
      <$> Fields.required "seats" (Common.set PlayerId.codec) TriggerAudience.seats
      <*> Fields.required "name" (Common.maybe CardName.codec) TriggerAudience.name
