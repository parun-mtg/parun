{-# LANGUAGE Safe #-}

module Parun.Codec.CounterGroupingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CounterGrouping as CounterGrouping
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterGrouping as CounterGrouping

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CounterGrouping" $ do
  Spec.it s "EachCounter" $
    CommonSpec.assertCodec
      s
      CounterGrouping.codec
      CounterGrouping.EachCounter
      " \"EachCounter\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CounterGrouping.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CounterGrouping.codec
