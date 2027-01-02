{-# LANGUAGE Safe #-}

module Parun.Codec.ExchangeZones where

import qualified Parun.Codec.ExchangedZones as ExchangedZones
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ExchangeZones as ExchangeZones

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec ExchangeZones.ExchangeZones
codec =
  Fields.object $
    ExchangeZones.MkExchangeZones
      <$> Fields.required "player" PlayerRef.codec ExchangeZones.player
      <*> Fields.required "zones" ExchangedZones.codec ExchangeZones.zones
