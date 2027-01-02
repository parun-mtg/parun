{-# LANGUAGE Safe #-}

module Parun.Codec.BecameUntapped where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BecameUntapped as BecameUntapped

-- | A bare object keyed by the record's field names.
-- Runtime-only: GameEvent serialises transcripts, never card data.
codec :: Codec.Codec BecameUntapped.BecameUntapped
codec =
  Fields.object $
    BecameUntapped.MkBecameUntapped
      <$> Fields.required "permanent" ObjectId.codec BecameUntapped.permanent
      <*> Fields.required "untapper" PlayerId.codec BecameUntapped.untapper
