{-# LANGUAGE Safe #-}

module Parun.Codec.AbilityTrait where

import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.ManaType as ManaType
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.AbilityTrait as AbilityTrait

codec :: Codec.Codec AbilityTrait.AbilityTrait
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "IsNamed" AbilityName.codec AbilityTrait.IsNamed (\x -> case x of AbilityTrait.IsNamed y -> Just y; _ -> Nothing),
      Arm.nullary "IsManaAbility" AbilityTrait.IsManaAbility,
      Arm.nullary "IsNotKeyword" AbilityTrait.IsNotKeyword,
      Arm.payload "IsSacrificeForMana" ManaType.codec AbilityTrait.IsSacrificeForMana (\x -> case x of AbilityTrait.IsSacrificeForMana y -> Just y; _ -> Nothing),
      Arm.nullary "RollsDice" AbilityTrait.RollsDice
    ]

tagOf :: AbilityTrait.AbilityTrait -> String
tagOf x = case x of
  AbilityTrait.IsNamed {} -> "IsNamed"
  AbilityTrait.IsManaAbility {} -> "IsManaAbility"
  AbilityTrait.IsNotKeyword {} -> "IsNotKeyword"
  AbilityTrait.IsSacrificeForMana {} -> "IsSacrificeForMana"
  AbilityTrait.RollsDice {} -> "RollsDice"
