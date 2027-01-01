{-# LANGUAGE Safe #-}

module Parun.Codec.SpecializeCondition where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.SpecializeCondition as SpecializeCondition

codec :: Codec.Codec SpecializeCondition.SpecializeCondition
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "LifeAtMost" Common.natural SpecializeCondition.LifeAtMost (\x -> case x of SpecializeCondition.LifeAtMost y -> Just y; _ -> Nothing),
      Arm.payload "LandsAtLeast" Common.natural SpecializeCondition.LandsAtLeast (\x -> case x of SpecializeCondition.LandsAtLeast y -> Just y; _ -> Nothing)
    ]

tagOf :: SpecializeCondition.SpecializeCondition -> String
tagOf x = case x of
  SpecializeCondition.LifeAtMost {} -> "LifeAtMost"
  SpecializeCondition.LandsAtLeast {} -> "LandsAtLeast"
