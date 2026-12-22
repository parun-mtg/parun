{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerCountersPart where

import qualified Parun.Codec.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerCountersPart as PlayerCountersPart

-- | A bare object keyed by the record's field names, written inside
-- Parun.Codec.PlayerCounters' "also" array.
codec :: Codec.Codec PlayerCountersPart.PlayerCountersPart
codec =
  Fields.object $
    PlayerCountersPart.MkPlayerCountersPart
      <$> Fields.required "kind" PlayerCounterKind.codec PlayerCountersPart.kind
      <*> Fields.required "quantity" Quantity.codec PlayerCountersPart.quantity
