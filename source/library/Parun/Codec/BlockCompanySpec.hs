{-# LANGUAGE Safe #-}

module Parun.Codec.BlockCompanySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.BlockCompany as BlockCompany
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BlockCompany as BlockCompany

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BlockCompany" $ do
  Spec.it s "Alone" $
    CommonSpec.assertCodec
      s
      BlockCompany.codec
      BlockCompany.Alone
      " \"Alone\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s BlockCompany.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s BlockCompany.codec
