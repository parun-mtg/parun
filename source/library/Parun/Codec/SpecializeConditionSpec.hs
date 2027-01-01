{-# LANGUAGE Safe #-}

module Parun.Codec.SpecializeConditionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SpecializeCondition as SpecializeCondition
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.SpecializeCondition as SpecializeCondition

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SpecializeCondition" $ do
  Spec.it s "LifeAtMost" $
    CommonSpec.assertCodec s SpecializeCondition.codec (SpecializeCondition.LifeAtMost 13) " {\"type\":\"LifeAtMost\",\"value\":13} "
  Spec.it s "LandsAtLeast" $
    CommonSpec.assertCodec s SpecializeCondition.codec (SpecializeCondition.LandsAtLeast 6) " {\"type\":\"LandsAtLeast\",\"value\":6} "
