{-# LANGUAGE Safe #-}

module Parun.Codec.PhaseSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Phase as Phase
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Phase as Phase

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Phase" $ do
  Spec.it s "Beginning" $
    CommonSpec.assertCodec
      s
      Phase.codec
      (Phase.Beginning BeginningStep.Upkeep)
      " {\"type\":\"Beginning\",\"value\":\"Upkeep\"} "
  Spec.it s "PrecombatMain" $
    CommonSpec.assertCodec
      s
      Phase.codec
      Phase.PrecombatMain
      " {\"type\":\"PrecombatMain\"} "
  Spec.it s "Combat" $
    CommonSpec.assertCodec
      s
      Phase.codec
      (Phase.Combat CombatStep.DeclareBlockers)
      " {\"type\":\"Combat\",\"value\":\"DeclareBlockers\"} "
  Spec.it s "PostcombatMain" $
    CommonSpec.assertCodec
      s
      Phase.codec
      Phase.PostcombatMain
      " {\"type\":\"PostcombatMain\"} "
  Spec.it s "Ending" $
    CommonSpec.assertCodec
      s
      Phase.codec
      (Phase.Ending EndingStep.EndStep)
      " {\"type\":\"Ending\",\"value\":\"EndStep\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Phase.codec
  Spec.describe s "flat" $ do
    Spec.it s "a step is its own name" $
      CommonSpec.assertCodec s Phase.flat (Phase.Combat CombatStep.DeclareBlockers) " \"DeclareBlockers\" "
    Spec.it s "a phase with no steps is its own name" $
      CommonSpec.assertCodec s Phase.flat Phase.PostcombatMain " \"PostcombatMain\" "
    -- Every phase and step, where the literals above are representative: the
    -- names are derived per step type, so two that collided would decode alike.
    Spec.it s "round trips every phase and step, each to its own name" $ do
      let phases =
            fmap Phase.Beginning [minBound .. maxBound]
              <> [Phase.PrecombatMain]
              <> fmap Phase.Combat [minBound .. maxBound]
              <> [Phase.PostcombatMain]
              <> fmap Phase.Ending [minBound .. maxBound]
          encoded = fmap (Common.render . Codec.encode Phase.flat) phases
      Spec.assertEq s (traverse (Codec.decode Phase.flat . Codec.encode Phase.flat) phases) (Right phases)
      Spec.assertEq s (Foldable.length (Set.fromList encoded)) (Foldable.length phases)
    Spec.it s "has a schema" $
      CommonSpec.assertHasSchema s Phase.flat
