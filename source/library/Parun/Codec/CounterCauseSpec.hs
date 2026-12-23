{-# LANGUAGE Safe #-}

module Parun.Codec.CounterCauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CounterCause as CounterCause
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CounterCause" $ do
  Spec.it s "ByEffect" $
    CommonSpec.assertCodec s CounterCause.codec (CounterCause.ByEffect (PlayerId.MkPlayerId 1)) " {\"type\":\"ByEffect\",\"value\":1} "
  Spec.it s "ByPayment" $
    CommonSpec.assertCodec s CounterCause.codec (CounterCause.ByPayment (PlayerId.MkPlayerId 2)) " {\"type\":\"ByPayment\",\"value\":2} "
  Spec.it s "ByRule" $
    CommonSpec.assertCodec s CounterCause.codec (CounterCause.ByRule (PlayerId.MkPlayerId 3)) " {\"type\":\"ByRule\",\"value\":3} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CounterCause.codec
