{-# LANGUAGE Safe #-}

module Parun.Codec.AwaitedEvent where

import qualified Parun.Codec.AwaitedRoll as AwaitedRoll
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.AwaitedEvent as AwaitedEvent

codec :: Codec.Codec AwaitedEvent.AwaitedEvent
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "OpponentCrowned" PlayerId.codec AwaitedEvent.OpponentCrowned (\x -> case x of AwaitedEvent.OpponentCrowned y -> Just y; _ -> Nothing),
      Arm.nullary "Planeswalked" AwaitedEvent.Planeswalked,
      Arm.payload "DieRolled" AwaitedRoll.codec AwaitedEvent.DieRolled (\x -> case x of AwaitedEvent.DieRolled y -> Just y; _ -> Nothing)
    ]

tagOf :: AwaitedEvent.AwaitedEvent -> String
tagOf x = case x of
  AwaitedEvent.OpponentCrowned {} -> "OpponentCrowned"
  AwaitedEvent.Planeswalked -> "Planeswalked"
  AwaitedEvent.DieRolled {} -> "DieRolled"
