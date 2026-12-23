{-# LANGUAGE Safe #-}

module Parun.Codec.ParitySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Parity as Parity
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Parity as Parity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Parity" $ do
  Spec.it s "Even" $
    CommonSpec.assertCodec
      s
      Parity.codec
      Parity.Even
      " \"Even\" "
  Spec.it s "Odd" $
    CommonSpec.assertCodec
      s
      Parity.codec
      Parity.Odd
      " \"Odd\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Parity.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Parity.codec
