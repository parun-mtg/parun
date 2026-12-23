{-# LANGUAGE Safe #-}

module Parun.Codec.PermissionCostSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PermissionCost as PermissionCost
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaValuePayment as ManaValuePayment
import qualified Parun.Types.PermissionCost as PermissionCost

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PermissionCost" $ do
  -- Rule 701.65a's airbend: "by paying {2} rather than paying its mana cost".
  Spec.it s "InsteadOfManaCost" $
    CommonSpec.assertCodec
      s
      PermissionCost.codec
      (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [ManaSymbol.Generic 2]))
      " {\"type\":\"InsteadOfManaCost\",\"value\":[{\"type\":\"Generic\",\"value\":2}]} "
  -- Nashi, Moon Sage's Scion.
  Spec.it s "PayManaValue" $
    CommonSpec.assertCodec
      s
      PermissionCost.codec
      (PermissionCost.PayManaValue ManaValuePayment.Life)
      " {\"type\":\"PayManaValue\",\"value\":\"Life\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PermissionCost.codec
