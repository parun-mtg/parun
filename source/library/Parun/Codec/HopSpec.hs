{-# LANGUAGE Safe #-}

module Parun.Codec.HopSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Hop as Hop
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Hop as Hop

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Hop" $ do
  Spec.it s "Host" $
    CommonSpec.assertCodec
      s
      Hop.codec
      Hop.Host
      " \"Host\" "
