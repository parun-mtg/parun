{-# LANGUAGE Safe #-}

module Parun.Codec.BoosterSheet where

import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BoosterSheet as BoosterSheet

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec BoosterSheet.BoosterSheet
codec =
  Fields.object $
    BoosterSheet.MkBoosterSheet
      <$> Fields.required "balanced" Common.boolean BoosterSheet.balanced
      <*> Fields.required "cards" (Common.textMap id Right (Common.textMap id Right Common.natural)) BoosterSheet.cards
