{-# LANGUAGE Safe #-}

module Parun.Codec.SightSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Sight as Sight
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.Sight as Sight

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Sight" $ do
  Spec.it s "Unseen" $
    Common.assertCodec
      s
      Sight.codec
      Sight.Unseen
      " \"Unseen\" "
  Spec.it s "Seen" $
    Common.assertCodec
      s
      Sight.codec
      Sight.Seen
      " \"Seen\" "
  Spec.it s "Revealed" $
    Common.assertCodec
      s
      Sight.codec
      Sight.Revealed
      " \"Revealed\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s Sight.codec
  Spec.it s "has a schema" $
    Common.assertHasSchema s Sight.codec
