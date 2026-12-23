{-# LANGUAGE Safe #-}

module Parun.Codec.StartingLifeTotal where

import qualified Parun.Codec.LifeStart as LifeStart
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.LifeStart as LifeStart.Type
import qualified Parun.Types.StartingLifeTotal as StartingLifeTotal

codec :: Codec.Codec StartingLifeTotal.StartingLifeTotal
codec =
  Fields.object $
    StartingLifeTotal.MkStartingLifeTotal
      <$> Fields.required "player" PlayerRef.codec StartingLifeTotal.player
      <*> Fields.defaulted "start" LifeStart.Type.AsGameBegan LifeStart.codec StartingLifeTotal.start
