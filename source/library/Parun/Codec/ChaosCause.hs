{-# LANGUAGE Safe #-}

module Parun.Codec.ChaosCause where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ChaosCause as ChaosCause

codec :: Codec.Codec ChaosCause.ChaosCause
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "PlanarDie" ChaosCause.PlanarDie,
      Arm.optionalPayload "Instruction" ObjectId.codec ChaosCause.Instruction (\x -> case x of ChaosCause.Instruction y -> Just y; _ -> Nothing)
    ]

tagOf :: ChaosCause.ChaosCause -> String
tagOf x = case x of
  ChaosCause.PlanarDie -> "PlanarDie"
  ChaosCause.Instruction {} -> "Instruction"
