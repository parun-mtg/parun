{-# LANGUAGE Safe #-}

module Parun.Codec.EndingStepSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EndingStep as EndingStep
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EndingStep as EndingStep

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EndingStep" $ do
  Spec.it s "EndStep" $
    CommonSpec.assertCodec
      s
      EndingStep.codec
      EndingStep.EndStep
      " \"EndStep\" "
  Spec.it s "Cleanup" $
    CommonSpec.assertCodec
      s
      EndingStep.codec
      EndingStep.Cleanup
      " \"Cleanup\" "
