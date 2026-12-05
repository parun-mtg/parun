{-# LANGUAGE Safe #-}

module Parun.Codec.FlipCount where

import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.FlipCount as FlipCount

codec :: Codec.Codec FlipCount.FlipCount
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Coins" Quantity.codec FlipCount.Coins (\x -> case x of FlipCount.Coins y -> Just y; _ -> Nothing),
      Arm.nullary "UntilLoss" FlipCount.UntilLoss
    ]

tagOf :: FlipCount.FlipCount -> String
tagOf x = case x of
  FlipCount.Coins {} -> "Coins"
  FlipCount.UntilLoss {} -> "UntilLoss"
