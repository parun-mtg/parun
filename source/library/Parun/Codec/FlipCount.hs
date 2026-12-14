{-# LANGUAGE Safe #-}

module Parun.Codec.FlipCount where

import qualified Data.Maybe as Maybe
import qualified Parun.Codec.FlipStop as FlipStop
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.FlipCount as FlipCount
import qualified Parun.Types.FlipStop as FlipStop.Type

codec :: Codec.Codec FlipCount.FlipCount
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Coins" Quantity.codec FlipCount.Coins (\x -> case x of FlipCount.Coins y -> Just y; _ -> Nothing),
      -- AtLoss, every printing but Fiery Gambit and Squee's Revenge, is the bare tag.
      Arm.optionalPayload "UntilLoss" FlipStop.codec (FlipCount.UntilLoss . Maybe.fromMaybe FlipStop.Type.AtLoss) (\x -> case x of FlipCount.UntilLoss FlipStop.Type.AtLoss -> Just Nothing; FlipCount.UntilLoss stop -> Just (Just stop); _ -> Nothing)
    ]

tagOf :: FlipCount.FlipCount -> String
tagOf x = case x of
  FlipCount.Coins {} -> "Coins"
  FlipCount.UntilLoss {} -> "UntilLoss"
