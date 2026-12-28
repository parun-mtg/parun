{-# LANGUAGE Safe #-}

module Parun.Codec.BoosterLayout where

import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BoosterLayout as BoosterLayout

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec BoosterLayout.BoosterLayout
codec =
  Fields.object $
    BoosterLayout.MkBoosterLayout
      <$> Fields.required "weight" Common.natural BoosterLayout.weight
      <*> Fields.required "contents" (Common.textMap id Right Common.natural) BoosterLayout.contents
