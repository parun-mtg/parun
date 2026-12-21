{-# LANGUAGE Safe #-}

module Parun.Codec.TransformTrigger where

import qualified Parun.Codec.ActingPermanent as ActingPermanent
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.TransformTrigger as TransformTrigger

-- | A bare object keyed by the record's field names. The source and any face
-- write no key (TransformTrigger.defaultValue).
codec :: Codec.Codec TransformTrigger.TransformTrigger
codec =
  Fields.object $
    TransformTrigger.MkTransformTrigger
      <$> Fields.defaulted "permanent" (TransformTrigger.permanent TransformTrigger.defaultValue) ActingPermanent.codec TransformTrigger.permanent
      <*> Fields.defaulted "intoItself" (TransformTrigger.intoItself TransformTrigger.defaultValue) Common.boolean TransformTrigger.intoItself
