{-# LANGUAGE Safe #-}

module Parun.Codec.ExileHaunting where

import qualified Parun.Codec.MoveDuration as MoveDuration
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ExileHaunting as ExileHaunting

-- | A bare object keyed by the record's field names. Naming them is the point:
-- two are a SlotName, so a positional payload would let a card file swap the
-- haunting card and its host and still decode.
codec :: Codec.Codec ExileHaunting.ExileHaunting
codec =
  Fields.object $
    ExileHaunting.MkExileHaunting
      <$> Fields.required "card" SlotName.codec ExileHaunting.card
      <*> Fields.required "host" SlotName.codec ExileHaunting.host
      <*> Fields.defaulted "duration" Nothing (Common.maybe MoveDuration.codec) ExileHaunting.duration
