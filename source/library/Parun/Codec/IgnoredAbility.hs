{-# LANGUAGE Safe #-}

module Parun.Codec.IgnoredAbility where

import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.Expiry as Expiry
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.IgnoredAbility as IgnoredAbility

codec :: Codec.Codec IgnoredAbility.IgnoredAbility
codec =
  Fields.object $
    IgnoredAbility.MkIgnoredAbility
      <$> Fields.required "player" PlayerId.codec IgnoredAbility.player
      <*> Fields.required "source" ObjectId.codec IgnoredAbility.source
      <*> Fields.required "ability" AbilityName.codec IgnoredAbility.ability
      <*> Fields.required "expiry" Expiry.codec IgnoredAbility.expiry
