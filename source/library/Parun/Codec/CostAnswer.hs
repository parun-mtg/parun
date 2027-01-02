{-# LANGUAGE Safe #-}

module Parun.Codec.CostAnswer where

import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.CostAnswer as CostAnswer

codec :: Codec.Codec CostAnswer.CostAnswer
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Paid" Common.natural CostAnswer.Paid (\x -> case x of CostAnswer.Paid y -> Just y; _ -> Nothing),
      Arm.payload "Declined" ManaCost.codec CostAnswer.Declined (\x -> case x of CostAnswer.Declined y -> Just y; _ -> Nothing)
    ]

tagOf :: CostAnswer.CostAnswer -> String
tagOf x = case x of
  CostAnswer.Paid {} -> "Paid"
  CostAnswer.Declined {} -> "Declined"
