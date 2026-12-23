{-# LANGUAGE Safe #-}

module Parun.Codec.BlockStatusSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.BlockStatus as BlockStatus
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BlockStatus as BlockStatus

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BlockStatus" $ do
  Spec.it s "Unblocked" $
    CommonSpec.assertCodec
      s
      BlockStatus.codec
      BlockStatus.Unblocked
      " \"Unblocked\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s BlockStatus.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s BlockStatus.codec
