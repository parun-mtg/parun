{-# LANGUAGE Safe #-}

module Parun.Codec.Saddling where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Saddling as Saddling

-- | A bare object keyed by the record's field names. Runtime-only: GameEvent
-- serialises transcripts, never card data.
codec :: Codec.Codec Saddling.Saddling
codec =
  Fields.object $
    Saddling.MkSaddling
      <$> Fields.required "mount" ObjectId.codec Saddling.mount
      <*> Fields.required "saddledBy" (Common.set ObjectId.codec) Saddling.saddledBy
