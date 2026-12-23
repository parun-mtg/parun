{-# LANGUAGE Safe #-}

module Parun.Codec.DestructionCauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DestructionCause as DestructionCause
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DestructionCause as DestructionCause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DestructionCause" $ do
  Spec.it s "ByRule" $
    CommonSpec.assertCodec
      s
      DestructionCause.codec
      DestructionCause.ByRule
      " \"ByRule\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s DestructionCause.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DestructionCause.codec
