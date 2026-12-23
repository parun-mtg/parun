{-# LANGUAGE Safe #-}

module Parun.Codec.PhaseSelectorSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PhaseSelector as PhaseSelector
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PhaseSelector" $ do
  Spec.it s "Step" $
    CommonSpec.assertCodec
      s
      PhaseSelector.codec
      (PhaseSelector.Step (Phase.Beginning BeginningStep.DrawStep))
      " {\"type\":\"Step\",\"value\":{\"type\":\"Beginning\",\"value\":\"DrawStep\"}} "
  Spec.it s "BeginningPhase" $
    CommonSpec.assertCodec
      s
      PhaseSelector.codec
      PhaseSelector.BeginningPhase
      " {\"type\":\"BeginningPhase\"} "
  Spec.it s "CombatPhase" $
    CommonSpec.assertCodec
      s
      PhaseSelector.codec
      PhaseSelector.CombatPhase
      " {\"type\":\"CombatPhase\"} "
  Spec.it s "EndingPhase" $
    CommonSpec.assertCodec
      s
      PhaseSelector.codec
      PhaseSelector.EndingPhase
      " {\"type\":\"EndingPhase\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PhaseSelector.codec
