{-# LANGUAGE Safe #-}

module Parun.Codec.SightSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Sight as Sight
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Sight as Sight

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Sight" $ do
  Spec.it s "Unseen" $
    CommonSpec.assertCodec
      s
      Sight.codec
      Sight.Unseen
      " \"Unseen\" "
  Spec.it s "Seen" $
    CommonSpec.assertCodec
      s
      Sight.codec
      Sight.Seen
      " \"Seen\" "
  Spec.it s "Revealed" $
    CommonSpec.assertCodec
      s
      Sight.codec
      Sight.Revealed
      " \"Revealed\" "
