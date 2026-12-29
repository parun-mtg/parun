{-# LANGUAGE Safe #-}

module Parun.Codec.ArmDelayedTrigger where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.Duration as Duration
import qualified Parun.Codec.Onset as Onset
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Onset as Onset

-- | A bare object keyed by the record's field names, with both halves of the
-- envelope, the carried `ability` and the `boon` defaulted, so a one-shot
-- arming writes only its @name@.
codec :: (Typeable.Typeable ability, Eq ability) => Codec.Codec ability -> Codec.Codec (ArmDelayedTrigger.ArmDelayedTrigger ability)
codec abilityCodec =
  Fields.object $
    ArmDelayedTrigger.MkArmDelayedTrigger
      <$> Fields.required "name" AbilityName.codec ArmDelayedTrigger.name
      <*> Fields.defaulted "onset" Onset.Immediately Onset.codec ArmDelayedTrigger.onset
      <*> Fields.defaulted "duration" Nothing (Common.maybe Duration.codec) ArmDelayedTrigger.duration
      <*> Fields.defaulted "ability" Nothing (Common.maybe abilityCodec) ArmDelayedTrigger.ability
      <*> Fields.defaulted "boon" Nothing (Common.maybe PlayerRef.codec) ArmDelayedTrigger.boon
