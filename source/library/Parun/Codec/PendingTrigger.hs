{-# LANGUAGE Safe #-}

module Parun.Codec.PendingTrigger where

import qualified Data.Map.Strict as Map
import qualified Parun.Codec.Binding as Binding
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.EventGroup as EventGroup
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.Codec.LoggedEvent as LoggedEvent
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.Timestamp as Timestamp
import qualified Parun.Codec.TriggerSource as TriggerSource
import qualified Parun.Codec.TriggeredAbility as TriggeredAbility
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PendingTrigger as PendingTrigger

-- | An object keyed by the record's field names. Runtime-only.
codec :: Codec.Codec PendingTrigger.PendingTrigger
codec =
  Fields.object $
    PendingTrigger.MkPendingTrigger
      <$> Fields.required "source" TriggerSource.codec PendingTrigger.source
      <*> Fields.required "controller" PlayerId.codec PendingTrigger.controller
      <*> Fields.required "ability" (TriggeredAbility.codec Card.codec (GrantedAbility.codec Card.codec)) PendingTrigger.ability
      <*> Fields.defaulted "bindings" Map.empty Binding.codecMap PendingTrigger.bindings
      <*> Fields.defaulted "createdAt" Nothing (Common.maybe Timestamp.codec) PendingTrigger.createdAt
      <*> Fields.defaulted "firedBy" Nothing (Common.maybe (Common.nonEmpty LoggedEvent.codec)) PendingTrigger.firedBy
      <*> Fields.required "since" EventGroup.codec PendingTrigger.since
      <*> Fields.required "copies" Common.natural PendingTrigger.copies
      <*> Fields.defaulted "delayed" Map.empty (TriggeredAbility.codecDelayed Card.codec (GrantedAbility.codec Card.codec)) PendingTrigger.delayed
      <*> Fields.defaulted "stackId" Nothing (Common.maybe ObjectId.codec) PendingTrigger.stackId
