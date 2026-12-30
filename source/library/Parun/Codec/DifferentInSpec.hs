{-# LANGUAGE Safe #-}

module Parun.Codec.DifferentInSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DifferentIn as DifferentIn
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DifferentIn as DifferentIn

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DifferentIn" $ do
  Spec.it s "Powers" $
    CommonSpec.assertCodec
      s
      DifferentIn.codec
      DifferentIn.Powers
      " \"Powers\" "
