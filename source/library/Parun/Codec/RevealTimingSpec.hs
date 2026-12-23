{-# LANGUAGE Safe #-}

module Parun.Codec.RevealTimingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RevealTiming as RevealTiming
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RevealTiming as RevealTiming

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RevealTiming" $ do
  Spec.it s "OnceCast" $
    CommonSpec.assertCodec
      s
      RevealTiming.codec
      RevealTiming.OnceCast
      " \"OnceCast\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s RevealTiming.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s RevealTiming.codec
