{-# LANGUAGE Safe #-}

module Parun.Codec.ExchangeValues where

import qualified Parun.Codec.Duration as Duration
import qualified Parun.Codec.ExchangedValue as ExchangedValue
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Duration as Duration.Type
import qualified Parun.Types.ExchangeValues as ExchangeValues

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.Effect's ExchangeValues arm.
codec :: Codec.Codec ExchangeValues.ExchangeValues
codec =
  Fields.object $
    ExchangeValues.MkExchangeValues
      <$> Fields.required "one" ExchangedValue.codec ExchangeValues.one
      <*> Fields.required "other" ExchangedValue.codec ExchangeValues.other
      -- CR 611.2a: a card stating no duration lasts until the end of the game.
      <*> Fields.defaulted "duration" Duration.Type.Indefinite Duration.codec ExchangeValues.duration
