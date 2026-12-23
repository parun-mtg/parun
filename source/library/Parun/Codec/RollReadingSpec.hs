{-# LANGUAGE Safe #-}

module Parun.Codec.RollReadingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RollReading as RollReading
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RollReading as RollReading

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RollReading" $ do
  Spec.it s "NaturalResult" $
    CommonSpec.assertCodec
      s
      RollReading.codec
      RollReading.NaturalResult
      " \"NaturalResult\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s RollReading.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s RollReading.codec
