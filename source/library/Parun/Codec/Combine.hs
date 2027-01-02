{-# LANGUAGE Safe #-}

module Parun.Codec.Combine where

import qualified Parun.Codec.CombineAs as CombineAs
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Combine as Combine
import qualified Parun.Types.CombineAs as CombineAs.Type

codec :: Codec.Codec Combine.Combine
codec =
  Fields.object $
    Combine.MkCombine
      <$> Fields.required "card" ObjectRef.codec Combine.card
      <*> Fields.required "host" ObjectRef.codec Combine.host
      <*> Fields.defaulted "origin" Nothing (Common.maybe Zone.codec) Combine.origin
      <*> Fields.defaulted "as" CombineAs.Type.Augmenting CombineAs.codec Combine.as
