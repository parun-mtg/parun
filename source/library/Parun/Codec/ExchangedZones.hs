{-# LANGUAGE Safe #-}

module Parun.Codec.ExchangedZones where

import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.ZonePair as ZonePair
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ExchangedZones as ExchangedZones

codec :: Codec.Codec ExchangedZones.ExchangedZones
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Own" ZonePair.codec ExchangedZones.Own (\x -> case x of ExchangedZones.Own y -> Just y; _ -> Nothing),
      Arm.payload "EachWith" PlayerRef.codec ExchangedZones.EachWith (\x -> case x of ExchangedZones.EachWith y -> Just y; _ -> Nothing)
    ]

tagOf :: ExchangedZones.ExchangedZones -> String
tagOf x = case x of
  ExchangedZones.Own {} -> "Own"
  ExchangedZones.EachWith {} -> "EachWith"
