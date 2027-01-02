{-# LANGUAGE Safe #-}

module Parun.Codec.LoggedEventSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.LoggedEvent as LoggedEvent
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.StepBegan as StepBegan

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LoggedEvent" $ do
  -- The group is NOT the first one, so an encoder that wrote a constant could
  -- not pass: CR 608.2f's groups are what tell one "single event" from the next,
  -- and a log that lost them could not be replayed into the same trigger scan.
  Spec.it s "an event and the group it belongs to" $
    CommonSpec.assertCodec
      s
      LoggedEvent.codec
      LoggedEvent.MkLoggedEvent
        { LoggedEvent.group = EventGroup.next EventGroup.first,
          LoggedEvent.event = GameEvent.StepBegan (StepBegan.MkStepBegan (Phase.Ending EndingStep.EndStep) (PlayerId.MkPlayerId 0)),
          LoggedEvent.audience = Nothing
        }
      " {\"group\":1,\"event\":{\"type\":\"StepBegan\",\"value\":{\"phase\":{\"type\":\"Ending\",\"value\":\"EndStep\"},\"player\":0}}} "
  Spec.it s "one only some players are told of" $
    CommonSpec.assertCodec
      s
      LoggedEvent.codec
      LoggedEvent.MkLoggedEvent
        { LoggedEvent.group = EventGroup.first,
          LoggedEvent.event = GameEvent.GameBegan,
          LoggedEvent.audience = Just (Set.singleton (PlayerId.MkPlayerId 1))
        }
      " {\"group\":0,\"event\":{\"type\":\"GameBegan\"},\"audience\":[1]} "
