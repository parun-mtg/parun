{-# LANGUAGE Safe #-}

module Parun.Codec.Booster where

import qualified Parun.Codec.BoosterLayout as BoosterLayout
import qualified Parun.Codec.BoosterSheet as BoosterSheet
import qualified Parun.Codec.Rarity as Rarity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Booster as Booster

-- | A bare object keyed by the record's field names, a file of data/boosters.
codec :: Codec.Codec Booster.Booster
codec =
  Fields.object $
    Booster.MkBooster
      <$> Fields.required "name" Common.text Booster.name
      <*> Fields.required "releaseDate" Common.text Booster.releaseDate
      <*> Fields.required "layouts" (Common.nonEmpty BoosterLayout.codec) Booster.layouts
      <*> Fields.required "sheets" (Common.textMap id Right BoosterSheet.codec) Booster.sheets
      <*> Fields.required "rarities" (Common.textMap id Right (Common.textMap id Right Rarity.codec)) Booster.rarities
