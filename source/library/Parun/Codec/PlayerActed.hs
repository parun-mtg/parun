{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerActed where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Cause as Cause
import qualified Parun.Codec.PlayerAction as PlayerAction
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Cause as Cause.Type
import qualified Parun.Types.PlayerActed as PlayerActed

-- | A bare object keyed by the record's field names, the player written with
-- whichever codec its parameter takes. An act nothing caused writes no causedBy.
codec :: (Typeable.Typeable player) => Codec.Codec player -> Codec.Codec (PlayerActed.PlayerActed (Maybe Cause.Type.Cause) player)
codec player =
  Fields.object $
    PlayerActed.MkPlayerActed
      <$> Fields.required "action" PlayerAction.codec PlayerActed.action
      <*> Fields.required "player" player PlayerActed.player
      <*> Fields.defaulted "causedBy" Nothing (Common.maybe Cause.codec) PlayerActed.causedBy
