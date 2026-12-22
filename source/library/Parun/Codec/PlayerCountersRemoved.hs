{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerCountersRemoved where

import qualified Parun.Codec.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerCountersRemoved as PlayerCountersRemoved

-- | A bare object keyed by the record's field names. Runtime-only, as
-- Parun.Codec.PlayerCountersPlaced is.
codec :: Codec.Codec PlayerCountersRemoved.PlayerCountersRemoved
codec =
  Fields.object $
    PlayerCountersRemoved.MkPlayerCountersRemoved
      <$> Fields.required "player" PlayerId.codec PlayerCountersRemoved.player
      <*> Fields.required "kind" PlayerCounterKind.codec PlayerCountersRemoved.kind
      <*> Fields.required "amount" Common.natural PlayerCountersRemoved.amount
