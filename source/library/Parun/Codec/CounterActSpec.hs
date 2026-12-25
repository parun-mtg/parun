{-# LANGUAGE Safe #-}

module Parun.Codec.CounterActSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CounterAct as CounterAct
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterAct as CounterAct

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CounterAct" $ do
  Spec.it s "Put" $
    CommonSpec.assertCodec
      s
      CounterAct.codec
      CounterAct.Put
      " \"Put\" "
  Spec.it s "Remove" $
    CommonSpec.assertCodec
      s
      CounterAct.codec
      CounterAct.Remove
      " \"Remove\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CounterAct.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CounterAct.codec
