{-# LANGUAGE Safe #-}

module Parun.Codec.ManaValuePaymentSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaValuePayment as ManaValuePayment
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ManaValuePayment as ManaValuePayment

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaValuePayment" $ do
  Spec.it s "GenericMana" $
    CommonSpec.assertCodec
      s
      ManaValuePayment.codec
      ManaValuePayment.GenericMana
      " \"GenericMana\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ManaValuePayment.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ManaValuePayment.codec
