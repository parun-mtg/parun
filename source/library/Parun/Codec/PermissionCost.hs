{-# LANGUAGE Safe #-}

module Parun.Codec.PermissionCost where

import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.ManaValuePayment as ManaValuePayment
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.PermissionCost as PermissionCost

codec :: Codec.Codec PermissionCost.PermissionCost
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "InsteadOfManaCost" ManaCost.codec PermissionCost.InsteadOfManaCost (\x -> case x of PermissionCost.InsteadOfManaCost y -> Just y; _ -> Nothing),
      Arm.payload "PayManaValue" ManaValuePayment.codec PermissionCost.PayManaValue (\x -> case x of PermissionCost.PayManaValue y -> Just y; _ -> Nothing)
    ]

tagOf :: PermissionCost.PermissionCost -> String
tagOf x = case x of
  PermissionCost.InsteadOfManaCost {} -> "InsteadOfManaCost"
  PermissionCost.PayManaValue {} -> "PayManaValue"
