{-# LANGUAGE Safe #-}

module Parun.Codec.CopyabilitySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Copyability as Copyability
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Copyability as Copyability

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Copyability" $ do
  Spec.it s "CantBeCopied" $
    CommonSpec.assertCodec
      s
      Copyability.codec
      Copyability.CantBeCopied
      " \"CantBeCopied\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Copyability.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Copyability.codec
