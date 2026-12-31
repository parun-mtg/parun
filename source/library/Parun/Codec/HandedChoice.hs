{-# LANGUAGE Safe #-}

module Parun.Codec.HandedChoice where

import qualified Parun.Codec.CombatDeclaration as CombatDeclaration
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.HandedChoice as HandedChoice

codec :: Codec.Codec HandedChoice.HandedChoice
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Declaration" CombatDeclaration.codec HandedChoice.Declaration (\x -> case x of HandedChoice.Declaration y -> Just y; _ -> Nothing),
      Arm.nullary "Votes" HandedChoice.Votes,
      Arm.nullary "Targets" HandedChoice.Targets
    ]

tagOf :: HandedChoice.HandedChoice -> String
tagOf x = case x of
  HandedChoice.Declaration {} -> "Declaration"
  HandedChoice.Votes -> "Votes"
  HandedChoice.Targets -> "Targets"
