{-# LANGUAGE Safe #-}

module Parun.Codec.Held where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Held as Held

-- | A bare object keyed by the record's field names, Parun.Codec.While's shape.
codec :: (Typeable.Typeable expiry) => Codec.Codec expiry -> Codec.Codec (Held.Held expiry)
codec expiry =
  Fields.object $
    Held.MkHeld
      <$> Fields.required "by" (Common.set ObjectId.codec) Held.by
      <*> Fields.required "due" Common.boolean Held.due
      <*> Fields.required "expiry" expiry Held.expiry
