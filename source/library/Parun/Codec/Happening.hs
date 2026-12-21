{-# LANGUAGE Safe #-}

module Parun.Codec.Happening where

import qualified Parun.Codec.AbilityAct as AbilityAct
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Happening as Happening

codec :: Codec.Codec Happening.Happening
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "ToAbility" AbilityAct.codec Happening.ToAbility (\x -> case x of Happening.ToAbility y -> Just y; _ -> Nothing),
      Arm.nullary "BecameTapped" Happening.BecameTapped,
      Arm.nullary "Attacked" Happening.Attacked,
      Arm.nullary "Mutated" Happening.Mutated,
      Arm.nullary "Regenerated" Happening.Regenerated,
      Arm.nullary "CastFromCommandZone" Happening.CastFromCommandZone
    ]

tagOf :: Happening.Happening -> String
tagOf x = case x of
  Happening.ToAbility {} -> "ToAbility"
  Happening.BecameTapped {} -> "BecameTapped"
  Happening.Attacked {} -> "Attacked"
  Happening.Mutated {} -> "Mutated"
  Happening.Regenerated {} -> "Regenerated"
  Happening.CastFromCommandZone {} -> "CastFromCommandZone"
