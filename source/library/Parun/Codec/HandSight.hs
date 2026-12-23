{-# LANGUAGE Safe #-}

module Parun.Codec.HandSight where

import qualified Parun.Codec.EventGroup as EventGroup
import qualified Parun.Codec.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.HandSight as HandSight

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec HandSight.HandSight
codec =
  Fields.object $
    HandSight.MkHandSight
      <$> Fields.required "before" EventGroup.codec HandSight.before
      <*> Fields.required "characteristics" ProjectedCharacteristics.codec HandSight.characteristics
