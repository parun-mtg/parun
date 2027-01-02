{-# LANGUAGE Safe #-}

module Parun.Codec.PrintedQualitySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PrintedQuality as PrintedQuality
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PrintedQuality as PrintedQuality

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PrintedQuality" $ do
  Spec.it s "Set" $
    CommonSpec.assertCodec
      s
      PrintedQuality.codec
      PrintedQuality.Set
      " \"Set\" "
