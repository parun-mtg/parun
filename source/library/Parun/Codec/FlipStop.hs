{-# LANGUAGE Safe #-}

module Parun.Codec.FlipStop where

import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.FlipStop as FlipStop

codec :: Codec.Codec FlipStop.FlipStop
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "AtLoss" FlipStop.AtLoss,
      Arm.nullary "AtLossOrChoice" FlipStop.AtLossOrChoice,
      Arm.payload "AtLossOrCount" Quantity.codec FlipStop.AtLossOrCount (\x -> case x of FlipStop.AtLossOrCount y -> Just y; _ -> Nothing)
    ]

tagOf :: FlipStop.FlipStop -> String
tagOf x = case x of
  FlipStop.AtLoss -> "AtLoss"
  FlipStop.AtLossOrChoice -> "AtLossOrChoice"
  FlipStop.AtLossOrCount {} -> "AtLossOrCount"
