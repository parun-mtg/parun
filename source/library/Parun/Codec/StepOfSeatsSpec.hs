{-# LANGUAGE Safe #-}

module Parun.Codec.StepOfSeatsSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.StepOfSeats as StepOfSeats
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.StepOccurrence as StepOccurrence
import qualified Parun.Types.StepOfSeats as StepOfSeats

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.StepOfSeats" $ do
  -- CR 611.2a.
  Spec.it s "MkStepOfSeats, both keys, seats ascending" $
    CommonSpec.assertCodec
      s
      StepOfSeats.codec
      ( StepOfSeats.MkStepOfSeats
          { StepOfSeats.step = Phase.Ending EndingStep.EndStep,
            StepOfSeats.seats = Set.fromList [PlayerId.MkPlayerId 2, PlayerId.MkPlayerId 0],
            StepOfSeats.endsAfter = Nothing
          }
      )
      " {\"step\":{\"type\":\"Ending\",\"value\":\"EndStep\"},\"seats\":[0,2]} "
  Spec.it s "MkStepOfSeats ending a later turn's step" $
    CommonSpec.assertCodec
      s
      StepOfSeats.codec
      ( StepOfSeats.MkStepOfSeats
          { StepOfSeats.step = Phase.Beginning BeginningStep.Upkeep,
            StepOfSeats.seats = Set.singleton (PlayerId.MkPlayerId 1),
            StepOfSeats.endsAfter = Just (StepOccurrence.MkStepOccurrence {StepOccurrence.turn = 3, StepOccurrence.begun = 1})
          }
      )
      " {\"step\":{\"type\":\"Beginning\",\"value\":\"Upkeep\"},\"seats\":[1],\"endsAfter\":{\"turn\":3,\"begun\":1}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s StepOfSeats.codec
