{-# LANGUAGE Safe #-}

module Parun.Codec.SecretChoice where

import qualified Parun.Codec.AnnouncedChoice as AnnouncedChoice
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.SecretChoice as SecretChoice

-- | A bare object keyed by the record's field names. Runtime-only, as
-- Parun.Codec.Voted is.
codec :: Codec.Codec SecretChoice.SecretChoice
codec =
  Fields.object $
    SecretChoice.MkSecretChoice
      <$> Fields.required "player" PlayerId.codec SecretChoice.player
      <*> Fields.required "object" ObjectId.codec SecretChoice.object
      <*> Fields.required "choice" AnnouncedChoice.codec SecretChoice.choice
