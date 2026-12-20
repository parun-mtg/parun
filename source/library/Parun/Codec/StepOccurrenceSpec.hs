{-# LANGUAGE Safe #-}

module Parun.Codec.StepOccurrenceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.StepOccurrence as StepOccurrence
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.StepOccurrence as StepOccurrence

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.StepOccurrence" $ do
  -- CR 500.9.
  Spec.it s "MkStepOccurrence, both keys" $
    Common.assertCodec
      s
      StepOccurrence.codec
      (StepOccurrence.MkStepOccurrence {StepOccurrence.turn = 7, StepOccurrence.begun = 2})
      " {\"turn\":7,\"begun\":2} "
  Spec.it s "has a schema" $ Common.assertHasSchema s StepOccurrence.codec
