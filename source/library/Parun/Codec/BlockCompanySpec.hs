{-# LANGUAGE Safe #-}

module Parun.Codec.BlockCompanySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.BlockCompany as BlockCompany
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.BlockCompany as BlockCompany

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BlockCompany" $ do
  Spec.it s "Alone" $
    Common.assertCodec
      s
      BlockCompany.codec
      BlockCompany.Alone
      " \"Alone\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s BlockCompany.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s BlockCompany.codec
