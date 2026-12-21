{-# LANGUAGE Safe #-}

module Parun.Codec.DelayedTrigger where

import qualified Data.Map.Strict as Map
import qualified Parun.Codec.Binding as Binding
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.DelayedKind as DelayedKind
import qualified Parun.Codec.EventGroup as EventGroup
import qualified Parun.Codec.Expiry as Expiry
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.SourceChoices as SourceChoices
import qualified Parun.Codec.Timestamp as Timestamp
import qualified Parun.Codec.TriggeredAbility as TriggeredAbility
import qualified Parun.Codec.TurnWindow as TurnWindow
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DelayedKind as DelayedKind
import qualified Parun.Types.DelayedTrigger as DelayedTrigger

-- | The wire format is unchanged by the conversion to a bundle; what it adds is
-- the schema.
codec :: Codec.Codec DelayedTrigger.DelayedTrigger
codec =
  Fields.object $
    DelayedTrigger.MkDelayedTrigger
      <$> Fields.required "ability" (TriggeredAbility.codec Card.codec (GrantedAbility.codec Card.codec)) DelayedTrigger.ability
      <*> Fields.required "source" ObjectId.codec DelayedTrigger.source
      <*> Fields.required "controller" PlayerId.codec DelayedTrigger.controller
      <*> Fields.defaulted "bindings" Map.empty Binding.codecMap DelayedTrigger.bindings
      <*> Fields.required "choices" SourceChoices.codec DelayedTrigger.choices
      -- CR 113.7a: absent for an ability that can arm no other by name.
      <*> Fields.defaulted "delayed" Map.empty (TriggeredAbility.codecDelayed Card.codec (GrantedAbility.codec Card.codec)) DelayedTrigger.delayed
      -- CR 603.7a: TurnWindow.AnyTurn for an ability armed with no onset gate.
      -- Always present, unlike the expiry below, because "no restriction" is one of
      -- the windows rather than the absence of one.
      <*> Fields.required "window" TurnWindow.codec DelayedTrigger.window
      -- CR 603.7b: absent for an ability with no stated duration.
      <*> Fields.defaulted "expiry" Nothing (Common.maybe Expiry.codec) DelayedTrigger.expiry
      -- CR 603.7a: always present, an entry having been created at some moment.
      <*> Fields.required "createdAt" Timestamp.codec DelayedTrigger.createdAt
      -- CR 603.12: always present, an entry having been created between two
      -- event groups.
      <*> Fields.required "armedIn" EventGroup.codec DelayedTrigger.armedIn
      -- Absent for an ordinary delayed trigger.
      <*> Fields.defaulted "kind" DelayedKind.Ordinary DelayedKind.codec DelayedTrigger.kind
