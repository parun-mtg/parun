{-# LANGUAGE Safe #-}

module Parun.Codec.ExchangeCardZones where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ExchangeCardZones as ExchangeCardZones

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec ExchangeCardZones.ExchangeCardZones
codec =
  Fields.object $
    ExchangeCardZones.MkExchangeCardZones
      <$> Fields.required "one" ObjectRef.codec ExchangeCardZones.one
      <*> Fields.required "other" ObjectRef.codec ExchangeCardZones.other
      <*> Fields.defaulted "inPlace" False Common.boolean ExchangeCardZones.inPlace
