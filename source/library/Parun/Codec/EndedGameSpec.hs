{-# LANGUAGE Safe #-}

module Parun.Codec.EndedGameSpec where

import qualified Data.Sequence as Seq
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EndedGame as EndedGame
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EndedGame as EndedGame
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.StepBegan as StepBegan

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EndedGame" $ do
  Spec.it s "a subgame's final turn" $
    CommonSpec.assertCodec s EndedGame.codec testEnded testEndedJson
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s EndedGame.codec

testEnded :: EndedGame.EndedGame
testEnded =
  EndedGame.MkEndedGame
    { EndedGame.game = 2,
      EndedGame.turn = 5,
      EndedGame.events =
        Seq.singleton
          LoggedEvent.MkLoggedEvent
            { LoggedEvent.group = EventGroup.next EventGroup.first,
              LoggedEvent.event = GameEvent.StepBegan (StepBegan.MkStepBegan (Phase.Ending EndingStep.EndStep) (PlayerId.MkPlayerId 1))
            }
    }

testEndedJson :: String
testEndedJson = "{\"game\":2,\"turn\":5,\"events\":[{\"group\":1,\"event\":{\"type\":\"StepBegan\",\"value\":{\"phase\":{\"type\":\"Ending\",\"value\":\"EndStep\"},\"player\":1}}}]}"
