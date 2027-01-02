{-# LANGUAGE Safe #-}

module Parun.Codec.SwapSourceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SwapSource as SwapSource
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.SwapSource as SwapSource

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SwapSource" $ do
  Spec.it s "BasePowerOrToughness" $
    CommonSpec.assertCodec
      s
      SwapSource.codec
      SwapSource.BasePowerOrToughness
      " \"BasePowerOrToughness\" "
  Spec.it s "StoredResult" $
    CommonSpec.assertCodec
      s
      SwapSource.codec
      SwapSource.StoredResult
      " \"StoredResult\" "
