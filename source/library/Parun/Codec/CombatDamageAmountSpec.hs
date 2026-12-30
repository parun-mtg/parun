{-# LANGUAGE Safe #-}

module Parun.Codec.CombatDamageAmountSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CombatDamageAmount as CombatDamageAmount
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CombatDamageAmount as CombatDamageAmount.Type
import qualified Parun.Types.Measure as Measure

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CombatDamageAmount" $ do
  Spec.it s "NoCombatDamage" $
    CommonSpec.assertCodec s CombatDamageAmount.codec CombatDamageAmount.Type.NoCombatDamage " \"NoCombatDamage\" "
  Spec.it s "PowerAsPositive" $
    CommonSpec.assertCodec s CombatDamageAmount.codec CombatDamageAmount.Type.PowerAsPositive " \"PowerAsPositive\" "
  Spec.it s "EqualTo" $
    CommonSpec.assertCodec s CombatDamageAmount.codec (CombatDamageAmount.Type.EqualTo Measure.ManaValue) " {\"EqualTo\":\"ManaValue\"} "
