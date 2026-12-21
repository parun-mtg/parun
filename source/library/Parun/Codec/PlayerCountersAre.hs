{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerCountersAre where

import qualified Parun.Codec.Label as Label
import qualified Parun.Codec.PlayerCounterKind as PlayerCounterKind
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerCountersAre as PlayerCountersAre

codec :: Codec.Codec PlayerCountersAre.PlayerCountersAre
codec =
  Fields.object $
    PlayerCountersAre.MkPlayerCountersAre
      <$> Fields.required "player" Label.codec PlayerCountersAre.player
      <*> Fields.required "kind" PlayerCounterKind.codec PlayerCountersAre.kind
      <*> Fields.required "count" Common.natural PlayerCountersAre.count
