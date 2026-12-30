{-# LANGUAGE Safe #-}

module Parun.Codec.Boon where

import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Boon as Boon

-- | A bare object keyed by the record's field names, a one-time boon leaving
-- its @uses@ out.
codec :: Codec.Codec Boon.Boon
codec =
  Fields.object $
    Boon.MkBoon
      <$> Fields.required "player" PlayerRef.codec Boon.player
      <*> Fields.defaulted "uses" 1 Common.natural Boon.uses
