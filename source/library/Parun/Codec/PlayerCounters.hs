{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerCounters where

import qualified Parun.Codec.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerCounters as PlayerCounters

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.Effect's GainPlayerCounters arm.
codec :: Codec.Codec PlayerCounters.PlayerCounters
codec =
  Fields.object $
    PlayerCounters.MkPlayerCounters
      <$> Fields.required "player" PlayerRef.codec PlayerCounters.player
      <*> Fields.required "kind" PlayerCounterKind.codec PlayerCounters.kind
      <*> Fields.required "quantity" Quantity.codec PlayerCounters.quantity
