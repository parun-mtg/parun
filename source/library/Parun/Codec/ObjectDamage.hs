{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectDamage where

import qualified Parun.Codec.DamageDirection as DamageDirection
import qualified Parun.Codec.DamageExtent as DamageExtent
import qualified Parun.Codec.DamageKind as DamageKind
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DamageExtent as DamageExtent.Type
import qualified Parun.Types.ObjectDamage as ObjectDamage

codec :: Codec.Codec ObjectDamage.ObjectDamage
codec =
  Fields.object $
    ObjectDamage.MkObjectDamage
      <$> Fields.required "direction" DamageDirection.codec ObjectDamage.direction
      <*> Fields.defaulted "by" Nothing (Common.maybe (Filter.codec Keyword.codec)) ObjectDamage.by
      <*> Fields.defaulted "kind" Nothing (Common.maybe DamageKind.codec) ObjectDamage.kind
      <*> Fields.defaulted "to" Nothing (Common.maybe PlayerRef.codec) ObjectDamage.to
      <*> Fields.defaulted "extent" DamageExtent.Type.Overall DamageExtent.codec ObjectDamage.extent
      <*> Fields.defaulted "excess" False Common.boolean ObjectDamage.excess
