{-# LANGUAGE Safe #-}

module Parun.Codec.AbilityTriggered where

import qualified Data.Map.Strict as Map
import qualified Parun.Codec.Acquisition as Acquisition
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.EventGroup as EventGroup
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.TriggerAudience as TriggerAudience
import qualified Parun.Codec.TriggerSource as TriggerSource
import qualified Parun.Codec.TriggeredAbility as TriggeredAbility
import qualified Parun.Codec.TriggeringMove as TriggeringMove
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.Acquisition as Acquisition.Type

-- | Runtime-only: GameEvent serialises transcripts, never card data.
--
-- The whole ABILITY rather than its trigger condition, which would not say
-- which of an object's abilities triggered.
codec :: Codec.Codec AbilityTriggered.AbilityTriggered
codec =
  Fields.object $
    AbilityTriggered.MkAbilityTriggered
      <$> Fields.required "source" TriggerSource.codec AbilityTriggered.source
      <*> Fields.required "controller" PlayerId.codec AbilityTriggered.controller
      <*> Fields.required "ability" (TriggeredAbility.codec Card.codec (GrantedAbility.codec Card.codec)) AbilityTriggered.ability
      <*> Fields.defaulted "stackObject" Nothing (Common.maybe ObjectId.codec) AbilityTriggered.stackObject
      <*> Fields.defaulted "causers" Map.empty (Common.keyedList (Common.keyValue TriggeringMove.codec (Common.set ObjectId.codec))) AbilityTriggered.causers
      <*> Fields.defaulted "printed" Nothing (Common.maybe (TriggeredAbility.codec Card.codec (GrantedAbility.codec Card.codec))) AbilityTriggered.printed
      <*> Fields.defaulted "acquisition" Acquisition.Type.Own Acquisition.codec AbilityTriggered.acquisition
      <*> Fields.defaulted "audience" Nothing (Common.maybe TriggerAudience.codec) AbilityTriggered.audience
      <*> Fields.defaulted "firedIn" Nothing (Common.maybe EventGroup.codec) AbilityTriggered.firedIn
