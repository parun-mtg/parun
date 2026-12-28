{-# LANGUAGE Safe #-}

module Parun.Codec.StaticAbility where

import qualified Data.Set as Set
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.AbilityName as AbilityNameCodec
import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.Duration as Duration
import qualified Parun.Codec.Modification as Modification
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.StaticAbility as StaticAbility

-- | CR 613.6: the parts of one ability's effect travel together, so the wire
-- format is one affected set and an ARRAY of modifications -- never one entry
-- per layer.
--
-- Every gate and clause is optional, absent meaning the card prints none.
--
-- Takes the granted-ability codec rather than building it, for the reason
-- Parun.Types.StaticAbility is parametric: Parun.Codec.GrantedAbility calls this.
codec :: (Typeable.Typeable ability, Eq ability) => Codec.Codec ability -> Codec.Codec (StaticAbility.StaticAbility ability)
codec abilityCodec =
  Fields.object $
    StaticAbility.MkStaticAbility
      <$> Fields.required "affected" Affected.codec StaticAbility.affected
      <*> Fields.defaulted "condition" Nothing (Common.maybe Condition.codec) StaticAbility.condition
      <*> Fields.defaulted "functionsFrom" Set.empty (Common.set Zone.codec) StaticAbility.functionsFrom
      <*> Fields.defaulted "lingers" Nothing (Common.maybe Duration.codec) StaticAbility.lingers
      <*> Fields.defaulted "name" Nothing (Common.maybe AbilityNameCodec.codec) StaticAbility.name
      <*> Fields.defaulted "characteristicDefining" False Common.boolean StaticAbility.characteristicDefining
      <*> Fields.required "modifications" (Common.nonEmpty (Modification.codec abilityCodec)) StaticAbility.modifications
