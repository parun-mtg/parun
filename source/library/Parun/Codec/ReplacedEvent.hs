{-# LANGUAGE Safe #-}

module Parun.Codec.ReplacedEvent where

import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.ReplacedEvent as ReplacedEvent

codec :: Codec.Codec ReplacedEvent.ReplacedEvent
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Damage" ReplacedEvent.Damage,
      Arm.nullary "Destruction" ReplacedEvent.Destruction,
      Arm.nullary "TappedForMana" ReplacedEvent.TappedForMana,
      Arm.payload "ZoneChange" (Common.maybe Zone.codec) ReplacedEvent.ZoneChange (\x -> case x of ReplacedEvent.ZoneChange y -> Just y; _ -> Nothing)
    ]

tagOf :: ReplacedEvent.ReplacedEvent -> String
tagOf x = case x of
  ReplacedEvent.Damage -> "Damage"
  ReplacedEvent.Destruction -> "Destruction"
  ReplacedEvent.TappedForMana -> "TappedForMana"
  ReplacedEvent.ZoneChange {} -> "ZoneChange"
