{-# LANGUAGE Safe #-}

module Parun.Codec.RequiredBlockers where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.RequiredBlockers as RequiredBlockers

codec :: Codec.Codec RequiredBlockers.RequiredBlockers
codec =
  Arm.tagged
    tag
    [ Arm.payload "AtLeast" Common.natural RequiredBlockers.AtLeast (\x -> case x of RequiredBlockers.AtLeast y -> Just y; _ -> Nothing),
      Arm.nullary "ExactlyOne" RequiredBlockers.ExactlyOne
    ]

tag :: RequiredBlockers.RequiredBlockers -> String
tag x = case x of
  RequiredBlockers.AtLeast {} -> "AtLeast"
  RequiredBlockers.ExactlyOne -> "ExactlyOne"
