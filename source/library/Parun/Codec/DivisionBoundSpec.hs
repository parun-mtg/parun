{-# LANGUAGE Safe #-}

module Parun.Codec.DivisionBoundSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DivisionBound as DivisionBound
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DivisionBound as DivisionBound

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DivisionBound" $ do
  Spec.it s "UpTo" $
    CommonSpec.assertCodec
      s
      DivisionBound.codec
      DivisionBound.UpTo
      " \"UpTo\" "
