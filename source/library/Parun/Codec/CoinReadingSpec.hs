{-# LANGUAGE Safe #-}

module Parun.Codec.CoinReadingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CoinReading as CoinReading
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CoinReading as CoinReading

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CoinReading" $ do
  Spec.it s "Wins" $
    CommonSpec.assertCodec
      s
      CoinReading.codec
      CoinReading.Wins
      " \"Wins\" "
  Spec.it s "Heads" $
    CommonSpec.assertCodec
      s
      CoinReading.codec
      CoinReading.Heads
      " \"Heads\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CoinReading.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CoinReading.codec
