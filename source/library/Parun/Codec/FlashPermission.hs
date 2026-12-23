{-# LANGUAGE Safe #-}

module Parun.Codec.FlashPermission where

import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.CostComponent as CostComponent
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.PermissionCost as PermissionCost
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.FlashPermission as FlashPermission

codec :: Codec.Codec FlashPermission.FlashPermission
codec =
  Fields.object $
    FlashPermission.MkFlashPermission
      <$> Fields.defaulted "condition" Nothing (Common.maybe Condition.codec) FlashPermission.condition
      <*> Fields.defaulted "additionalMana" Nothing (Common.maybe ManaCost.codec) FlashPermission.additionalMana
      <*> Fields.defaulted "additionalCosts" [] (Common.list (CostComponent.codec Keyword.codec)) FlashPermission.additionalCosts
      <*> Fields.defaulted "outsideSorceryTiming" Nothing (Common.maybe AbilityName.codec) FlashPermission.outsideSorceryTiming
      <*> Fields.defaulted "alternativeCost" Nothing (Common.maybe PermissionCost.codec) FlashPermission.alternativeCost
