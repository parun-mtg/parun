{-# LANGUAGE Safe #-}

module Parun.Codec.RestrictedActionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RestrictedAction as RestrictedAction
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.RestrictedAction as RestrictedAction

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RestrictedAction" $ do
  Spec.it s "Sacrifice" $
    Common.assertCodec
      s
      RestrictedAction.codec
      RestrictedAction.Sacrifice
      " {\"type\":\"Sacrifice\"} "
  Spec.it s "TurnFaceUp" $
    Common.assertCodec
      s
      RestrictedAction.codec
      RestrictedAction.TurnFaceUp
      " {\"type\":\"TurnFaceUp\"} "
  Spec.it s "PhaseIn" $
    Common.assertCodec
      s
      RestrictedAction.codec
      RestrictedAction.PhaseIn
      " {\"type\":\"PhaseIn\"} "
  Spec.it s "Transform" $
    Common.assertCodec
      s
      RestrictedAction.codec
      RestrictedAction.Transform
      " {\"type\":\"Transform\"} "
  Spec.it s "BecomeDesignated" $
    Common.assertCodec
      s
      RestrictedAction.codec
      (RestrictedAction.BecomeDesignated Designation.Suspected)
      " {\"type\":\"BecomeDesignated\",\"value\":\"Suspected\"} "
  Spec.it s "Regenerate" $
    Common.assertCodec
      s
      RestrictedAction.codec
      RestrictedAction.Regenerate
      " {\"type\":\"Regenerate\"} "
  Spec.it s "GainControl" $
    Common.assertCodec
      s
      RestrictedAction.codec
      (RestrictedAction.GainControl PlayerRelation.AnotherPlayer)
      " {\"type\":\"GainControl\",\"value\":\"AnotherPlayer\"} "
  Spec.it s "has a schema" $
    Common.assertHasSchema s RestrictedAction.codec
