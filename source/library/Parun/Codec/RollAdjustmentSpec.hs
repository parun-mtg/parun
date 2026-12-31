{-# LANGUAGE Safe #-}

module Parun.Codec.RollAdjustmentSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RollAdjustment as RollAdjustment
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RollAdjustment as RollAdjustment

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RollAdjustment" $ do
  Spec.it s "Increase" $
    CommonSpec.assertCodec s RollAdjustment.codec RollAdjustment.Increase " \"Increase\" "
  Spec.it s "Decrease" $
    CommonSpec.assertCodec s RollAdjustment.codec RollAdjustment.Decrease " \"Decrease\" "
