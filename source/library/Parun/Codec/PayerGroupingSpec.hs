{-# LANGUAGE Safe #-}

module Parun.Codec.PayerGroupingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PayerGrouping as PayerGrouping
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PayerGrouping as PayerGrouping

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PayerGrouping" $ do
  Spec.it s "Severally" $
    CommonSpec.assertCodec
      s
      PayerGrouping.codec
      PayerGrouping.Severally
      " \"Severally\" "
  Spec.it s "Jointly" $
    CommonSpec.assertCodec
      s
      PayerGrouping.codec
      PayerGrouping.Jointly
      " \"Jointly\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PayerGrouping.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PayerGrouping.codec
