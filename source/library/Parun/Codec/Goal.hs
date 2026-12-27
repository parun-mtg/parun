{-# LANGUAGE Safe #-}

module Parun.Codec.Goal where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.Goal as Goal

-- | Keyed, as Parun.Codec.Move is: @{"WinBy": 1}@.
codec :: Codec.Codec Goal.Goal
codec =
  Arm.keyed
    tagOf
    [ Arm.payload "WinBy" Common.natural Goal.WinBy (\x -> case x of Goal.WinBy y -> Just y; _ -> Nothing),
      Arm.payload "SurviveTo" Common.natural Goal.SurviveTo (\x -> case x of Goal.SurviveTo y -> Just y; _ -> Nothing)
    ]

tagOf :: Goal.Goal -> String
tagOf x = case x of
  Goal.WinBy {} -> "WinBy"
  Goal.SurviveTo {} -> "SurviveTo"
