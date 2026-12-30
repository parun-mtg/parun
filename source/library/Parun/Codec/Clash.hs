{-# LANGUAGE Safe #-}

module Parun.Codec.Clash where

import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Clash as Clash

-- | A bare object keyed by the record's field names; `opponent` elides at
-- Nothing, which every card reading only the outcome writes, and `with` where the
-- opponent is chosen.
codec :: Codec.Codec Clash.Clash
codec =
  Fields.object $
    Clash.MkClash
      <$> Fields.required "slot" SlotName.codec Clash.slot
      <*> Fields.defaulted "opponent" Nothing (Common.maybe SlotName.codec) Clash.opponent
      <*> Fields.defaulted "winner" Nothing (Common.maybe SlotName.codec) Clash.winner
      <*> Fields.defaulted "winningCard" Nothing (Common.maybe SlotName.codec) Clash.winningCard
      <*> Fields.defaulted "with" Nothing (Common.maybe PlayerRef.codec) Clash.with
