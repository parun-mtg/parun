{-# LANGUAGE Safe #-}

module Parun.Codec.Resolving where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.ResolutionMoment as ResolutionMoment
import qualified Parun.Codec.StackObjectKind as StackObjectKind
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Resolving as Resolving

codec :: Codec.Codec Resolving.Resolving
codec =
  Fields.object $
    Resolving.MkResolving
      <$> Fields.required "moment" ResolutionMoment.codec Resolving.moment
      <*> Fields.required "object" ObjectId.codec Resolving.object
      <*> Fields.required "kind" StackObjectKind.codec Resolving.kind
      <*> Fields.defaulted "source" Nothing (Common.maybe ObjectId.codec) Resolving.source
      <*> Fields.required "controller" PlayerId.codec Resolving.controller
