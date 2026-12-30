{-# LANGUAGE Safe #-}

module Parun.Codec.PairwiseFrameSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PairwiseFrame as PairwiseFrame
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PairwiseFrame as PairwiseFrame

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PairwiseFrame" $ do
  Spec.it s "Source" $
    CommonSpec.assertCodec
      s
      PairwiseFrame.codec
      PairwiseFrame.Source
      " \"Source\" "
