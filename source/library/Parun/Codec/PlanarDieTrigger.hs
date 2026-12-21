{-# LANGUAGE Safe #-}

module Parun.Codec.PlanarDieTrigger where

import qualified Parun.Codec.PlanarDieFace as PlanarDieFace
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlanarDieTrigger as PlanarDieTrigger

-- | A bare object keyed by the record's field names; an absent face matches
-- every face.
codec :: Codec.Codec PlanarDieTrigger.PlanarDieTrigger
codec =
  Fields.object $
    PlanarDieTrigger.MkPlanarDieTrigger
      <$> Fields.required "player" PlayerRelation.codec PlanarDieTrigger.player
      <*> Fields.optional "face" PlanarDieFace.codec PlanarDieTrigger.face
