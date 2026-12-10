{-# LANGUAGE Safe #-}

module Parun.Codec.WhileLimitSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.WhileLimit as WhileLimit
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.WhileLimit as WhileLimit

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.WhileLimit" $ do
  Spec.it s "Unlimited" $
    Common.assertCodec
      s
      WhileLimit.codec
      WhileLimit.Unlimited
      " \"Unlimited\" "
  Spec.it s "UntilEndOfTurn" $
    Common.assertCodec
      s
      WhileLimit.codec
      WhileLimit.UntilEndOfTurn
      " \"UntilEndOfTurn\" "
