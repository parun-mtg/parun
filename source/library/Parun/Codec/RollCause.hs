{-# LANGUAGE Safe #-}

module Parun.Codec.RollCause where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.RollCause as RollCause

-- | Runtime-only.
codec :: Codec.Codec RollCause.RollCause
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Resolving" ObjectId.codec RollCause.Resolving (\x -> case x of RollCause.Resolving y -> Just y; _ -> Nothing),
      Arm.nullary "Visiting" RollCause.Visiting
    ]

tagOf :: RollCause.RollCause -> String
tagOf x = case x of
  RollCause.Resolving {} -> "Resolving"
  RollCause.Visiting {} -> "Visiting"
