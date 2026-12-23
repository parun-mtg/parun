{-# LANGUAGE Safe #-}

module Parun.Codec.AttackMeasureSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackMeasure as AttackMeasure
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackMeasure as AttackMeasure

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttackMeasure" $ do
  Spec.it s "TotalPower" $
    CommonSpec.assertCodec
      s
      AttackMeasure.codec
      AttackMeasure.TotalPower
      " \"TotalPower\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s AttackMeasure.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AttackMeasure.codec
