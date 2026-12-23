{-# LANGUAGE Safe #-}

module Parun.Codec.AttachDirectionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttachDirection as AttachDirection
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttachDirection as AttachDirection

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttachDirection" $ do
  Spec.it s "Unattaches" $
    CommonSpec.assertCodec s AttachDirection.codec AttachDirection.Unattaches " \"Unattaches\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s AttachDirection.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AttachDirection.codec
