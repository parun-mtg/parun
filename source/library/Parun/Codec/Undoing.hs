{-# LANGUAGE Safe #-}

module Parun.Codec.Undoing where

import qualified Parun.Codec.LeftOut as LeftOut
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Undoing as Undoing

codec :: Codec.Codec Undoing.Undoing
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "IllegalProposal" Undoing.IllegalProposal,
      Arm.nullary "UnpaidCost" Undoing.UnpaidCost,
      Arm.payload "IllegalDeclaration" LeftOut.codec Undoing.IllegalDeclaration (\x -> case x of Undoing.IllegalDeclaration y -> Just y; _ -> Nothing),
      Arm.nullary "RepeatedLoop" Undoing.RepeatedLoop
    ]

tagOf :: Undoing.Undoing -> String
tagOf x = case x of
  Undoing.IllegalProposal -> "IllegalProposal"
  Undoing.UnpaidCost -> "UnpaidCost"
  Undoing.IllegalDeclaration {} -> "IllegalDeclaration"
  Undoing.RepeatedLoop -> "RepeatedLoop"
