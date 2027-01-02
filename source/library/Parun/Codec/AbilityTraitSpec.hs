{-# LANGUAGE Safe #-}

module Parun.Codec.AbilityTraitSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AbilityTrait as AbilityTrait
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityTrait as AbilityTrait
import qualified Parun.Types.ManaType as ManaType

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AbilityTrait" $ do
  Spec.it s "IsNamed" $
    CommonSpec.assertCodec
      s
      AbilityTrait.codec
      (AbilityTrait.IsNamed (AbilityName.MkAbilityName (Text.pack "music")))
      " {\"type\":\"IsNamed\",\"value\":\"music\"} "
  Spec.it s "IsManaAbility" $
    CommonSpec.assertCodec
      s
      AbilityTrait.codec
      AbilityTrait.IsManaAbility
      " {\"type\":\"IsManaAbility\"} "
  Spec.it s "IsNotKeyword" $
    CommonSpec.assertCodec
      s
      AbilityTrait.codec
      AbilityTrait.IsNotKeyword
      " {\"type\":\"IsNotKeyword\"} "
  Spec.it s "IsSacrificeForMana" $
    CommonSpec.assertCodec
      s
      AbilityTrait.codec
      (AbilityTrait.IsSacrificeForMana ManaType.Colorless)
      " {\"type\":\"IsSacrificeForMana\",\"value\":{\"type\":\"Colorless\"}} "
  Spec.it s "RollsDice" $
    CommonSpec.assertCodec
      s
      AbilityTrait.codec
      AbilityTrait.RollsDice
      " {\"type\":\"RollsDice\"} "
