{-# LANGUAGE Safe #-}

module Parun.Codec.Countering where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Countering as Countering

-- | 'Countering.countered' and 'Countering.source' are both an ObjectId and are
-- not interchangeable, which is why they are named.
codec :: Codec.Codec Countering.Countering
codec =
  Fields.object $
    Countering.MkCountering
      <$> Fields.required "countered" ObjectId.codec Countering.countered
      <*> Fields.required "source" ObjectId.codec Countering.source
      <*> Fields.required "controller" PlayerId.codec Countering.controller
      <*> Fields.defaulted "caster" Nothing (Common.maybe PlayerId.codec) Countering.caster
      <*> Fields.required "holder" PlayerId.codec Countering.holder
