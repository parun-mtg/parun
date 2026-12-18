{-# LANGUAGE Safe #-}

module Parun.Codec.PayToEnterBySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PayToEnterBy as PayToEnterBy
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.PayToEnterBy as PayToEnterBy

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PayToEnterBy" $ do
  Spec.it s "MayDiscarding" $
    Common.assertCodec
      s
      PayToEnterBy.codec
      PayToEnterBy.MayDiscarding
      " \"MayDiscarding\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s PayToEnterBy.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s PayToEnterBy.codec
