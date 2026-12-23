{-# LANGUAGE Safe #-}

module Parun.Codec.LifeLossRewriteSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LifeLossRewrite as LifeLossRewrite
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LifeLossRewrite as LifeLossRewrite
import qualified Parun.Types.Scaling as Scaling

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LifeLossRewrite" $ do
  -- Worship's "reduces it to 1 instead".
  Spec.it s "LeaveAtLeast" $
    CommonSpec.assertCodec
      s
      LifeLossRewrite.codec
      (LifeLossRewrite.LeaveAtLeast 1)
      " {\"type\":\"LeaveAtLeast\",\"value\":1} "
  -- Bloodletter of Aclazotz' "they lose twice that much life instead".
  Spec.it s "Scaled" $
    CommonSpec.assertCodec
      s
      LifeLossRewrite.codec
      (LifeLossRewrite.Scaled (Scaling.Multiply 2))
      " {\"type\":\"Scaled\",\"value\":{\"type\":\"Multiply\",\"value\":2}} "
  -- Ashiok, Wicked Manipulator's "exile that many cards from the top of your
  -- library instead".
  Spec.it s "ExileFromTopOfYourLibrary" $
    CommonSpec.assertCodec
      s
      LifeLossRewrite.codec
      LifeLossRewrite.ExileFromTopOfYourLibrary
      " {\"type\":\"ExileFromTopOfYourLibrary\"} "
  -- Strong, the Brutish Thespian's "you gain life rather than lose life from
  -- radiation".
  Spec.it s "GainInstead" $
    CommonSpec.assertCodec
      s
      LifeLossRewrite.codec
      LifeLossRewrite.GainInstead
      " {\"type\":\"GainInstead\"} "
  -- Enduring Angel's "instead transform this creature and your life total
  -- becomes 3".
  Spec.it s "TransformSourceOrLose" $
    CommonSpec.assertCodec
      s
      LifeLossRewrite.codec
      (LifeLossRewrite.TransformSourceOrLose 3)
      " {\"type\":\"TransformSourceOrLose\",\"value\":3} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LifeLossRewrite.codec
