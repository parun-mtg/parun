{-# LANGUAGE Safe #-}

module Parun.Codec.AwaitedEvent where

import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.AwaitedEvent as AwaitedEvent

codec :: Codec.Codec AwaitedEvent.AwaitedEvent
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "OpponentCrowned" PlayerId.codec AwaitedEvent.OpponentCrowned (\x -> case x of AwaitedEvent.OpponentCrowned y -> Just y; _ -> Nothing),
      Arm.nullary "Planeswalked" AwaitedEvent.Planeswalked
    ]

tagOf :: AwaitedEvent.AwaitedEvent -> String
tagOf x = case x of
  AwaitedEvent.OpponentCrowned {} -> "OpponentCrowned"
  AwaitedEvent.Planeswalked -> "Planeswalked"
