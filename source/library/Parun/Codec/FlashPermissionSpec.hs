{-# LANGUAGE Safe #-}

module Parun.Codec.FlashPermissionSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.FlashPermission as FlashPermission
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.FlashPermission as FlashPermission
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.PermissionCost as PermissionCost

-- Each key alone is Parun.Codec.CastingPermissionSpec's.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.FlashPermission" $ do
  Spec.it s "MkFlashPermission" $
    CommonSpec.assertCodec
      s
      FlashPermission.codec
      ( FlashPermission.MkFlashPermission
          { FlashPermission.condition = Just (Condition.Any []),
            FlashPermission.additionalMana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 2]),
            FlashPermission.additionalCosts = [CostComponent.PayLife (CostAmount.Fixed 2)],
            FlashPermission.outsideSorceryTiming = Just (AbilityName.MkAbilityName (Text.pack "sacrifice it")),
            FlashPermission.alternativeCost = Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost []))
          }
      )
      " {\"condition\":{\"type\":\"Any\",\"value\":[]},\"additionalMana\":[{\"type\":\"Generic\",\"value\":2}],\"additionalCosts\":[{\"type\":\"PayLife\",\"value\":{\"type\":\"Fixed\",\"value\":2}}],\"outsideSorceryTiming\":\"sacrifice it\",\"alternativeCost\":{\"type\":\"InsteadOfManaCost\",\"value\":[]}} "
  Spec.it s "plain" $
    CommonSpec.assertCodec
      s
      FlashPermission.codec
      FlashPermission.plain
      " {} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s FlashPermission.codec
