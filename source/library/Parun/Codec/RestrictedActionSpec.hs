{-# LANGUAGE Safe #-}

module Parun.Codec.RestrictedActionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RestrictedAction as RestrictedAction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.RestrictedAction as RestrictedAction

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RestrictedAction" $ do
  Spec.it s "Sacrifice" $
    CommonSpec.assertCodec
      s
      RestrictedAction.codec
      RestrictedAction.Sacrifice
      " {\"type\":\"Sacrifice\"} "
  Spec.it s "TurnFaceUp" $
    CommonSpec.assertCodec
      s
      RestrictedAction.codec
      RestrictedAction.TurnFaceUp
      " {\"type\":\"TurnFaceUp\"} "
  Spec.it s "PhaseIn" $
    CommonSpec.assertCodec
      s
      RestrictedAction.codec
      RestrictedAction.PhaseIn
      " {\"type\":\"PhaseIn\"} "
  Spec.it s "Transform" $
    CommonSpec.assertCodec
      s
      RestrictedAction.codec
      RestrictedAction.Transform
      " {\"type\":\"Transform\"} "
  Spec.it s "BecomeDesignated" $
    CommonSpec.assertCodec
      s
      RestrictedAction.codec
      (RestrictedAction.BecomeDesignated Designation.Suspected)
      " {\"type\":\"BecomeDesignated\",\"value\":\"Suspected\"} "
  Spec.it s "Regenerate" $
    CommonSpec.assertCodec
      s
      RestrictedAction.codec
      RestrictedAction.Regenerate
      " {\"type\":\"Regenerate\"} "
  Spec.it s "GainControl" $
    CommonSpec.assertCodec
      s
      RestrictedAction.codec
      (RestrictedAction.GainControl PlayerRelation.AnotherPlayer)
      " {\"type\":\"GainControl\",\"value\":\"AnotherPlayer\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s RestrictedAction.codec
