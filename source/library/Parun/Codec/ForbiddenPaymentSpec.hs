{-# LANGUAGE Safe #-}

module Parun.Codec.ForbiddenPaymentSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ForbiddenPayment as ForbiddenPayment
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForbiddenPayment as ForbiddenPayment

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ForbiddenPayment" $ do
  Spec.it s "PayingLife" $
    CommonSpec.assertCodec s ForbiddenPayment.codec ForbiddenPayment.PayingLife " {\"type\":\"PayingLife\"} "
  Spec.it s "Sacrificing" $
    CommonSpec.assertCodec s ForbiddenPayment.codec (ForbiddenPayment.Sacrificing (Filter.Not (Filter.HasCardType CardType.Land))) " {\"type\":\"Sacrificing\",\"value\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ForbiddenPayment.codec
