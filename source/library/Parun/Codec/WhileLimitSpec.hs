{-# LANGUAGE Safe #-}

module Parun.Codec.WhileLimitSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.WhileLimit as WhileLimit
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.WhileLimit as WhileLimit

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.WhileLimit" $ do
  Spec.it s "Unlimited" $
    CommonSpec.assertCodec
      s
      WhileLimit.codec
      WhileLimit.Unlimited
      " \"Unlimited\" "
  Spec.it s "UntilEndOfTurn" $
    CommonSpec.assertCodec
      s
      WhileLimit.codec
      WhileLimit.UntilEndOfTurn
      " \"UntilEndOfTurn\" "
