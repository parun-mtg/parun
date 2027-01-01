{-# LANGUAGE Safe #-}

module Parun.Codec.Pilot where

import qualified Parun.Codec.BotPlay as BotPlay
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Pilot as Pilot

codec :: Codec.Codec Pilot.Pilot
codec =
  Arm.keyed
    tagOf
    [ Arm.nullary "Person" Pilot.Person,
      Arm.nullary "Goldfish" Pilot.Goldfish,
      Arm.nullary "Random" Pilot.Random,
      Arm.payload "Search" BotPlay.codec Pilot.Search $ \x -> case x of
        Pilot.Search y -> Just y
        _ -> Nothing
    ]

tagOf :: Pilot.Pilot -> String
tagOf x = case x of
  Pilot.Person -> "Person"
  Pilot.Goldfish -> "Goldfish"
  Pilot.Random -> "Random"
  Pilot.Search _ -> "Search"
