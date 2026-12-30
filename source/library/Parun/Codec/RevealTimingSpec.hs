{-# LANGUAGE Safe #-}

module Parun.Codec.RevealTimingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RevealTiming as RevealTiming
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RevealTiming as RevealTiming

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RevealTiming" $ do
  Spec.it s "OnceCast" $
    CommonSpec.assertCodec
      s
      RevealTiming.codec
      RevealTiming.OnceCast
      " \"OnceCast\" "
