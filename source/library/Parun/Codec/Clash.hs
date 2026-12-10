{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.Clash where

import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Clash as Clash

-- | A bare object keyed by the record's field names; `opponent` elides at
-- Nothing, which every card reading only the outcome writes.
codec :: Codec.Codec Clash.Clash
codec = Fields.object $ do
  slot <- Fields.required "slot" SlotName.codec Clash.slot
  opponent <- Fields.defaulted "opponent" Nothing (Common.maybe SlotName.codec) Clash.opponent
  pure Clash.MkClash {Clash.slot = slot, Clash.opponent = opponent}
