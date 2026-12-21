{-# LANGUAGE Safe #-}

module Parun.Codec.Superlative where

import qualified Parun.Codec.Comparison as Comparison
import qualified Parun.Codec.PlayerMeasure as PlayerMeasure
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Superlative as Superlative

-- | A bare object keyed by the record's field names; @among@ defaults to the
-- whole table.
codec :: Codec.Codec Superlative.Superlative
codec =
  Fields.object $
    Superlative.MkSuperlative
      <$> Fields.required "measure" PlayerMeasure.codec Superlative.measure
      <*> Fields.required "comparison" Comparison.codec Superlative.comparison
      <*> Fields.defaulted "among" PlayerRelation.AnyPlayer PlayerRelation.codec Superlative.among
