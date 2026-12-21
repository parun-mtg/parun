{-# LANGUAGE Safe #-}

module Parun.Codec.DamageIs where

import qualified Parun.Codec.Reference as Reference
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DamageIs as DamageIs

codec :: Codec.Codec DamageIs.DamageIs
codec =
  Fields.object $
    DamageIs.MkDamageIs
      <$> Fields.required "object" Reference.codec DamageIs.object
      <*> Fields.required "damage" Common.natural DamageIs.damage
