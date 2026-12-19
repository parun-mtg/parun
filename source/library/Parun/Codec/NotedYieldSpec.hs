{-# LANGUAGE Safe #-}

module Parun.Codec.NotedYieldSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.NotedYield as NotedYield
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.NotedYield as NotedYield

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NotedYield" $ do
  Spec.it s "WholeRun" $ Common.assertCodec s NotedYield.codec NotedYield.WholeRun " \"WholeRun\" "
  Spec.it s "OneOfType" $ Common.assertCodec s NotedYield.codec NotedYield.OneOfType " \"OneOfType\" "
  Spec.it s "has a schema" $ Common.assertHasSchema s NotedYield.codec
