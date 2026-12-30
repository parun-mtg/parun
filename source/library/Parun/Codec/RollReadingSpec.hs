{-# LANGUAGE Safe #-}

module Parun.Codec.RollReadingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RollReading as RollReading
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RollReading as RollReading

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RollReading" $ do
  Spec.it s "NaturalResult" $
    CommonSpec.assertCodec
      s
      RollReading.codec
      RollReading.NaturalResult
      " \"NaturalResult\" "
