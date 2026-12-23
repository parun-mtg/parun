{-# LANGUAGE Safe #-}

module Parun.Codec.PaymentDecisionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PaymentDecision as PaymentDecision
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PaymentDecision as PaymentDecision.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PaymentDecision" $ do
  Spec.it s "Pays" $
    CommonSpec.assertCodec s PaymentDecision.codec PaymentDecision.Type.Pays " \"Pays\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PaymentDecision.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PaymentDecision.codec
