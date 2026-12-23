{-# LANGUAGE Safe #-}

module Parun.Codec.CopiesSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Copies as Copies
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Copies as Copies

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Copies" $ do
  Spec.it s "OnlyCopies" $
    CommonSpec.assertCodec
      s
      Copies.codec
      Copies.OnlyCopies
      " \"OnlyCopies\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Copies.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Copies.codec
