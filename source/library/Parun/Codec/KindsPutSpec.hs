{-# LANGUAGE Safe #-}

module Parun.Codec.KindsPutSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.KindsPut as KindsPut
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.KindsPut as KindsPut

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.KindsPut" $ do
  Spec.it s "Every" $
    CommonSpec.assertCodec s KindsPut.codec KindsPut.Every " {\"type\":\"Every\"} "
  -- Bribe Taker's "your choice of a +1/+1 counter or a counter of that kind".
  Spec.it s "MayEach" $
    CommonSpec.assertCodec s KindsPut.codec (KindsPut.MayEach [CounterKind.PlusOnePlusOne]) " {\"type\":\"MayEach\",\"value\":[{\"type\":\"PlusOnePlusOne\"}]} "
  Spec.it s "OneChosen" $
    CommonSpec.assertCodec s KindsPut.codec KindsPut.OneChosen " {\"type\":\"OneChosen\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s KindsPut.codec
