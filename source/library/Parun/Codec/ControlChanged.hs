{-# LANGUAGE Safe #-}

module Parun.Codec.ControlChanged where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ControlChanged as ControlChanged

-- | A bare object keyed by the record's field names, replacing the positional
-- array this payload used to be. Runtime-only: GameEvent serialises transcripts,
-- never card data.
codec :: Codec.Codec ControlChanged.ControlChanged
codec =
  Fields.object $
    ControlChanged.MkControlChanged
      <$> Fields.required "object" ObjectId.codec ControlChanged.object
      <*> Fields.required "before" PlayerId.codec ControlChanged.before
      <*> Fields.required "after" PlayerId.codec ControlChanged.after
