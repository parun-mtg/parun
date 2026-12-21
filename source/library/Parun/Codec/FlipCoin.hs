{-# LANGUAGE Safe #-}

module Parun.Codec.FlipCoin where

import qualified Parun.Codec.CoinReading as CoinReading
import qualified Parun.Codec.FlipCount as FlipCount
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.FlipCoin as FlipCoin

-- | A bare object keyed by the record's field names. Only `slot` is required: a
-- flip nothing reads is an effect with no observable outcome, where the other
-- five fields have the value all but a few cards in data\/cards\/ print.
codec :: Codec.Codec FlipCoin.FlipCoin
codec =
  Fields.object $
    FlipCoin.MkFlipCoin
      <$> Fields.defaulted "count" FlipCoin.defaultCount FlipCount.codec FlipCoin.count
      <*> Fields.defaulted "reading" FlipCoin.defaultReading CoinReading.codec FlipCoin.reading
      <*> Fields.required "slot" SlotName.codec FlipCoin.slot
      <*> Fields.defaulted "misses" Nothing (Common.maybe SlotName.codec) FlipCoin.misses
      <*> Fields.defaulted "flipper" FlipCoin.defaultFlipper PlayerRef.codec FlipCoin.flipper
      <*> Fields.defaulted "each" Nothing (Common.maybe ObjectRef.codec) FlipCoin.each
