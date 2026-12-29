{-# LANGUAGE Safe #-}

module Parun.Codec.CoinFlipped where

import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CoinFlipped as CoinFlipped

-- | A bare object keyed by the record's field names. Runtime-only: GameEvent
-- serialises transcripts, never card data.
--
-- An absent "won" is a flip CR 705.2 settles neither a win nor a loss for, not
-- a default standing in for an answer the rule gives.
codec :: Codec.Codec CoinFlipped.CoinFlipped
codec =
  Fields.object $
    CoinFlipped.MkCoinFlipped
      <$> Fields.required "flipper" PlayerId.codec CoinFlipped.flipper
      <*> Fields.defaulted "won" Nothing (Common.maybe Common.boolean) CoinFlipped.won
