{-# LANGUAGE Safe #-}

module Parun.Codec.PayToEnterBySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PayToEnterBy as PayToEnterBy
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PayToEnterBy as PayToEnterBy

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PayToEnterBy" $ do
  Spec.it s "MayDiscarding" $
    CommonSpec.assertCodec
      s
      PayToEnterBy.codec
      PayToEnterBy.MayDiscarding
      " \"MayDiscarding\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PayToEnterBy.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PayToEnterBy.codec
