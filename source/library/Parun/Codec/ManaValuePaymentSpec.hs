{-# LANGUAGE Safe #-}

module Parun.Codec.ManaValuePaymentSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaValuePayment as ManaValuePayment
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.ManaValuePayment as ManaValuePayment

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaValuePayment" $ do
  Spec.it s "GenericMana" $
    Common.assertCodec
      s
      ManaValuePayment.codec
      ManaValuePayment.GenericMana
      " \"GenericMana\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s ManaValuePayment.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s ManaValuePayment.codec
