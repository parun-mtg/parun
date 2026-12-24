{-# LANGUAGE Safe #-}

module Parun.Codec.PendingTriggerSpec where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.FaceSpec as FaceSpec
import qualified Parun.Codec.PendingTrigger as PendingTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TriggerSource as TriggerSource

-- | CR 603.8: a state trigger, which has no event.
state :: PendingTrigger.PendingTrigger
state =
  PendingTrigger.MkPendingTrigger
    { PendingTrigger.source = TriggerSource.OfObject (ObjectId.MkObjectId 4),
      PendingTrigger.controller = PlayerId.MkPlayerId 1,
      PendingTrigger.ability = FaceSpec.minimalTriggeredAbility,
      PendingTrigger.bindings = Map.empty,
      PendingTrigger.createdAt = Nothing,
      PendingTrigger.firedBy = Nothing,
      PendingTrigger.since = EventGroup.MkEventGroup 3,
      PendingTrigger.copies = 2,
      PendingTrigger.delayed = Map.empty,
      PendingTrigger.stackId = Nothing
    }

abilityJson :: String
abilityJson = "{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}}"

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PendingTrigger" $ do
  Spec.it s "a state trigger (CR 603.8)" $
    CommonSpec.assertCodec
      s
      PendingTrigger.codec
      state
      ("{\"source\":{\"type\":\"OfObject\",\"value\":4},\"controller\":1,\"ability\":" <> abilityJson <> ",\"since\":3,\"copies\":2}")
  Spec.it s "every field present" $
    CommonSpec.assertCodec
      s
      PendingTrigger.codec
      state
        { PendingTrigger.bindings = Map.singleton (SlotName.MkSlotName (Text.pack "became")) (Binding.empty {Binding.amount = Just 9}),
          PendingTrigger.createdAt = Just (Timestamp.MkTimestamp 7),
          PendingTrigger.firedBy = Just (NonEmpty.singleton (LoggedEvent.MkLoggedEvent (EventGroup.MkEventGroup 2) (GameEvent.StepBegan (StepBegan.MkStepBegan (Phase.Ending EndingStep.EndStep) (PlayerId.MkPlayerId 0))))),
          PendingTrigger.delayed = Map.singleton (AbilityName.MkAbilityName (Text.pack "sacrifice it")) FaceSpec.minimalTriggeredAbility,
          PendingTrigger.stackId = Just (ObjectId.MkObjectId 8)
        }
      ( "{\"source\":{\"type\":\"OfObject\",\"value\":4},\"controller\":1,\"ability\":"
          <> abilityJson
          <> ",\"bindings\":{\"became\":{\"amount\":9}},\"createdAt\":7,"
          <> "\"firedBy\":[{\"group\":2,\"event\":{\"type\":\"StepBegan\",\"value\":{\"phase\":{\"type\":\"Ending\",\"value\":\"EndStep\"},\"player\":0}}}],"
          <> "\"since\":3,\"copies\":2,\"delayed\":{\"sacrifice it\":"
          <> abilityJson
          <> "},\"stackId\":8}"
      )
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PendingTrigger.codec
