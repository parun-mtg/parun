{-# LANGUAGE Safe #-}

module Parun.Codec.CeilingSpanSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CeilingSpan as CeilingSpan
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.CeilingSpan as CeilingSpan

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CeilingSpan" $ do
  Spec.it s "AcrossRecipients" $
    Common.assertCodec
      s
      CeilingSpan.codec
      CeilingSpan.AcrossRecipients
      " \"AcrossRecipients\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s CeilingSpan.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s CeilingSpan.codec
