{-# LANGUAGE Safe #-}

module Parun.Codec.AbilityTrait where

import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.AbilityTrait as AbilityTrait

codec :: Codec.Codec AbilityTrait.AbilityTrait
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "IsNamed" AbilityName.codec AbilityTrait.IsNamed (\x -> case x of AbilityTrait.IsNamed y -> Just y; _ -> Nothing),
      Arm.nullary "IsManaAbility" AbilityTrait.IsManaAbility,
      Arm.nullary "IsNotKeyword" AbilityTrait.IsNotKeyword
    ]

tagOf :: AbilityTrait.AbilityTrait -> String
tagOf x = case x of
  AbilityTrait.IsNamed {} -> "IsNamed"
  AbilityTrait.IsManaAbility {} -> "IsManaAbility"
  AbilityTrait.IsNotKeyword {} -> "IsNotKeyword"
