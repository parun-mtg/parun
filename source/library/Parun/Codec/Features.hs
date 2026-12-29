{-# LANGUAGE Safe #-}

module Parun.Codec.Features where

import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Features as Features

codec :: Codec.Codec Features.Features
codec =
  Fields.object $
    Features.MkFeatures
      <$> Fields.required "life" Common.integer Features.life
      <*> Fields.required "hand" Common.integer Features.hand
      <*> Fields.required "power" Common.integer Features.power
      <*> Fields.required "toughness" Common.integer Features.toughness
      <*> Fields.required "lands" Common.integer Features.lands
      <*> Fields.required "permanents" Common.integer Features.permanents
      <*> Fields.required "manaSources" Common.integer Features.manaSources
