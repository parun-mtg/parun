{-# LANGUAGE Safe #-}

module Parun.Codec.ZonePermissionSpec where

import qualified Data.Map.Strict as Map
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ZonePermission as ZonePermission
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZonePermission as ZonePermission

-- Each key alone, and each refusal, is Parun.Codec.CastingPermissionSpec's.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ZonePermission" $ do
  Spec.it s "MkZonePermission" $
    CommonSpec.assertCodec
      s
      ZonePermission.codec
      ( ZonePermission.MkZonePermission
          { ZonePermission.from = Zone.Graveyard,
            ZonePermission.condition = Just (Condition.Any []),
            ZonePermission.using = Just KeywordFamily.Blitz,
            ZonePermission.additionalCosts = [CostComponent.PayLife (CostAmount.Fixed 2)],
            ZonePermission.entersWith = Just (WithCounters.MkWithCounters (Map.singleton CounterKind.Finality (Quantity.Literal 1))),
            ZonePermission.alternativeCost = Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [ManaSymbol.Generic 3])),
            ZonePermission.exiledInstead = Just PlayerRelation.You
          }
      )
      " {\"from\":\"Graveyard\",\"condition\":{\"type\":\"Any\",\"value\":[]},\"using\":\"Blitz\",\"additionalCosts\":[{\"type\":\"PayLife\",\"value\":{\"type\":\"Fixed\",\"value\":2}}],\"entersWith\":[{\"count\":{\"type\":\"Literal\",\"value\":1},\"kind\":{\"type\":\"Finality\"}}],\"alternativeCost\":{\"type\":\"InsteadOfManaCost\",\"value\":[{\"type\":\"Generic\",\"value\":3}]},\"exiledInstead\":\"You\"} "
  Spec.it s "plain" $
    CommonSpec.assertCodec
      s
      ZonePermission.codec
      (ZonePermission.plain Zone.Exile)
      " {\"from\":\"Exile\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ZonePermission.codec
