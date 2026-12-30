{-# LANGUAGE Safe #-}

module Parun.Codec.ReplacementOriginSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ReplacementOrigin as ReplacementOrigin
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ReplacementOrigin" $ do
  Spec.it s "SelfReplacement" $
    CommonSpec.assertCodec
      s
      ReplacementOrigin.codec
      ReplacementOrigin.SelfReplacement
      " \"SelfReplacement\" "
  Spec.it s "Other" $
    CommonSpec.assertCodec
      s
      ReplacementOrigin.codec
      ReplacementOrigin.Other
      " \"Other\" "
