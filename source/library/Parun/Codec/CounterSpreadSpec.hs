{-# LANGUAGE Safe #-}

module Parun.Codec.CounterSpreadSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CounterSpread as CounterSpread
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterSpread as CounterSpread

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CounterSpread" $ do
  Spec.it s "FromOne" $
    CommonSpec.assertCodec
      s
      CounterSpread.codec
      CounterSpread.FromOne
      " \"FromOne\" "

  Spec.it s "FromAmong" $
    CommonSpec.assertCodec
      s
      CounterSpread.codec
      CounterSpread.FromAmong
      " \"FromAmong\" "

  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CounterSpread.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CounterSpread.codec
