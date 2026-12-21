{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerExpends where

import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerExpends as PlayerExpends

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec PlayerExpends.PlayerExpends
codec =
  Fields.object $
    PlayerExpends.MkPlayerExpends
      <$> Fields.required "player" PlayerRelation.codec PlayerExpends.player
      <*> Fields.required "amount" Common.natural PlayerExpends.amount
