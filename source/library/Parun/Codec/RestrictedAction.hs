{-# LANGUAGE Safe #-}

module Parun.Codec.RestrictedAction where

import qualified Parun.Codec.Designation as Designation
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.RestrictedAction as RestrictedAction

codec :: Codec.Codec RestrictedAction.RestrictedAction
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Sacrifice" RestrictedAction.Sacrifice,
      Arm.nullary "TurnFaceUp" RestrictedAction.TurnFaceUp,
      Arm.nullary "PhaseIn" RestrictedAction.PhaseIn,
      Arm.nullary "Transform" RestrictedAction.Transform,
      Arm.payload "BecomeDesignated" Designation.codec RestrictedAction.BecomeDesignated (\x -> case x of RestrictedAction.BecomeDesignated y -> Just y; _ -> Nothing),
      Arm.nullary "Regenerate" RestrictedAction.Regenerate,
      Arm.payload "GainControl" PlayerRelation.codec RestrictedAction.GainControl (\x -> case x of RestrictedAction.GainControl y -> Just y; _ -> Nothing)
    ]

tagOf :: RestrictedAction.RestrictedAction -> String
tagOf x = case x of
  RestrictedAction.Sacrifice {} -> "Sacrifice"
  RestrictedAction.TurnFaceUp {} -> "TurnFaceUp"
  RestrictedAction.PhaseIn {} -> "PhaseIn"
  RestrictedAction.Transform {} -> "Transform"
  RestrictedAction.BecomeDesignated {} -> "BecomeDesignated"
  RestrictedAction.Regenerate {} -> "Regenerate"
  RestrictedAction.GainControl {} -> "GainControl"
