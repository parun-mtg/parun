{-# LANGUAGE Safe #-}

module Parun.Codec.CeilingSpanSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CeilingSpan as CeilingSpan
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CeilingSpan as CeilingSpan

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CeilingSpan" $ do
  Spec.it s "AcrossRecipients" $
    CommonSpec.assertCodec
      s
      CeilingSpan.codec
      CeilingSpan.AcrossRecipients
      " \"AcrossRecipients\" "

  Spec.it s "AcrossSources" $
    CommonSpec.assertCodec
      s
      CeilingSpan.codec
      CeilingSpan.AcrossSources
      " \"AcrossSources\" "
