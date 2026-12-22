{-# LANGUAGE Safe #-}

module Parun.Codec.Crowned where

import qualified Data.Typeable as Typeable
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Crowned as Crowned

-- | The crown a document leaves out, that crown's codec, and the player's.
codec :: (Eq crown, Typeable.Typeable crown, Typeable.Typeable player) => crown -> Codec.Codec crown -> Codec.Codec player -> Codec.Codec (Crowned.Crowned crown player)
codec unwritten crown player =
  Fields.object $
    Crowned.MkCrowned
      <$> Fields.defaulted "crown" unwritten crown Crowned.crown
      <*> Fields.required "player" player Crowned.player
