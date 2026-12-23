{-# LANGUAGE Safe #-}

module Parun.Codec.OnsetSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Onset as Onset
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.PhaseAnchor as PhaseAnchor
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Onset" $ do
  Spec.it s "Immediately" $
    CommonSpec.assertCodec
      s
      Onset.codec
      Onset.Immediately
      " {\"type\":\"Immediately\"} "
  Spec.it s "FromNextTurnOf" $
    CommonSpec.assertCodec
      s
      Onset.codec
      (Onset.FromNextTurnOf (Just (PlayerRef.Relative PlayerRelation.You)))
      " {\"type\":\"FromNextTurnOf\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "FromNextTurnOf naming no player" $
    CommonSpec.assertCodec
      s
      Onset.codec
      (Onset.FromNextTurnOf Nothing)
      " {\"type\":\"FromNextTurnOf\"} "
  Spec.it s "FromThatExtraTurn" $
    CommonSpec.assertCodec
      s
      Onset.codec
      Onset.FromThatExtraTurn
      " {\"type\":\"FromThatExtraTurn\"} "
  Spec.it s "FromThatCombatPhase names the anchor the combat phase was added after" $
    CommonSpec.assertCodec
      s
      Onset.codec
      (Onset.FromThatCombatPhase PhaseAnchor.SecondMainPhase)
      " {\"type\":\"FromThatCombatPhase\",\"value\":\"SecondMainPhase\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Onset.codec
