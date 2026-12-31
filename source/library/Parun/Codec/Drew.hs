{-# LANGUAGE Safe #-}

module Parun.Codec.Drew where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Drew as Drew

-- | Runtime-only: GameEvent serialises transcripts, never card data.
codec :: Codec.Codec Drew.Drew
codec =
  Fields.object $
    Drew.MkDrew
      <$> Fields.required "player" PlayerId.codec Drew.player
      <*> Fields.required "nth" Common.natural Drew.nth
      <*> Fields.defaulted "turnBased" False Common.boolean Drew.turnBased
      <*> Fields.required "card" ObjectId.codec Drew.card
