{-# LANGUAGE Safe #-}

module Parun.Codec.DrawCountRewriteSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DrawCountRewrite as DrawCountRewrite
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DrawCountRewrite as DrawCountRewrite

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DrawCountRewrite" $ do
  -- CR 121.2a: Alms Collector.
  Spec.it s "EachDrawOne" $
    CommonSpec.assertCodec
      s
      DrawCountRewrite.codec
      DrawCountRewrite.EachDrawOne
      " \"EachDrawOne\" "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DrawCountRewrite.codec
