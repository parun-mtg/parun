{-# LANGUAGE Safe #-}

module Parun.Codec.AbilityTraitSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AbilityTrait as AbilityTrait
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityTrait as AbilityTrait

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AbilityTrait" $ do
  Spec.it s "IsNamed" $
    Common.assertCodec
      s
      AbilityTrait.codec
      (AbilityTrait.IsNamed (AbilityName.MkAbilityName (Text.pack "music")))
      " {\"type\":\"IsNamed\",\"value\":\"music\"} "
  Spec.it s "IsManaAbility" $
    Common.assertCodec
      s
      AbilityTrait.codec
      AbilityTrait.IsManaAbility
      " {\"type\":\"IsManaAbility\"} "
  Spec.it s "has a schema" $
    Common.assertHasSchema s AbilityTrait.codec
