{-# LANGUAGE Safe #-}

module Parun.Codec.NoteFoldSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.NoteFold as NoteFold
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.NoteFold as NoteFold

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NoteFold" $ do
  Spec.it s "Total" $
    CommonSpec.assertCodec
      s
      NoteFold.codec
      NoteFold.Total
      " \"Total\" "
  Spec.it s "Highest" $
    CommonSpec.assertCodec
      s
      NoteFold.codec
      NoteFold.Highest
      " \"Highest\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s NoteFold.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s NoteFold.codec
