{-# LANGUAGE Safe #-}

module Parun.Codec.BatchingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Batching as Batching
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Batching as Batching

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Batching" $ do
  Spec.it s "OneOrMore" $
    CommonSpec.assertCodec
      s
      Batching.codec
      Batching.OneOrMore
      " \"OneOrMore\" "
