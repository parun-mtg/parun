{-# LANGUAGE Safe #-}

module Parun.Codec.StepEdgeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.StepEdge as StepEdge
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.StepEdge as StepEdge

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.StepEdge" $ do
  Spec.it s "Begins" $
    Common.assertCodec
      s
      StepEdge.codec
      StepEdge.Begins
      " \"Begins\" "
  Spec.it s "Ends" $
    Common.assertCodec
      s
      StepEdge.codec
      StepEdge.Ends
      " \"Ends\" "
