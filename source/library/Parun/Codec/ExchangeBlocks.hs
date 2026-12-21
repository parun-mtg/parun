{-# LANGUAGE Safe #-}

module Parun.Codec.ExchangeBlocks where

import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ExchangeBlocks as ExchangeBlocks

codec :: Codec.Codec ExchangeBlocks.ExchangeBlocks
codec =
  Fields.object $
    ExchangeBlocks.MkExchangeBlocks
      <$> Fields.required "first" SlotName.codec ExchangeBlocks.first
      <*> Fields.required "second" SlotName.codec ExchangeBlocks.second
