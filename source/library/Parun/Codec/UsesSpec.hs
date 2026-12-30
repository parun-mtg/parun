{-# LANGUAGE Safe #-}

module Parun.Codec.UsesSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Uses as Uses
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Uses as Uses

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Uses" $ do
  Spec.it s "Unlimited" $
    CommonSpec.assertCodec
      s
      Uses.codec
      Uses.Unlimited
      " \"Unlimited\" "
  Spec.it s "Once" $
    CommonSpec.assertCodec
      s
      Uses.codec
      Uses.Once
      " \"Once\" "
