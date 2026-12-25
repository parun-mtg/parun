{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerCostAction where

import qualified Parun.Codec.VanillaCreatureToken as VanillaCreatureToken
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.PlayerCostAction as PlayerCostAction

codec :: Codec.Codec PlayerCostAction.PlayerCostAction
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "GainLife" Common.natural PlayerCostAction.GainLife (\x -> case x of PlayerCostAction.GainLife y -> Just y; _ -> Nothing),
      Arm.payload "CreateToken" VanillaCreatureToken.codec PlayerCostAction.CreateToken (\x -> case x of PlayerCostAction.CreateToken y -> Just y; _ -> Nothing),
      Arm.payload "DrawCards" Common.natural PlayerCostAction.DrawCards (\x -> case x of PlayerCostAction.DrawCards y -> Just y; _ -> Nothing)
    ]

tagOf :: PlayerCostAction.PlayerCostAction -> String
tagOf x = case x of
  PlayerCostAction.GainLife {} -> "GainLife"
  PlayerCostAction.CreateToken {} -> "CreateToken"
  PlayerCostAction.DrawCards {} -> "DrawCards"
