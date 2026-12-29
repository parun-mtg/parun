{-# LANGUAGE Safe #-}

module Parun.Codec.StepBeginsSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.StepBegins as StepBegins
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.StepOrdinal as StepOrdinal
import qualified Parun.Types.TurnScope as TurnScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.StepBegins" $ do
  -- CR 603.2's unscoped "at the beginning of the end step".
  Spec.it s "MkStepBegins, an unscoped end step" $
    CommonSpec.assertCodec
      s
      StepBegins.codec
      ( StepBegins.MkStepBegins
          { StepBegins.ordinal = Nothing,
            StepBegins.phase = Phase.Ending EndingStep.EndStep,
            StepBegins.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)
          }
      )
      " {\"phase\":{\"type\":\"Ending\",\"value\":\"EndStep\"},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}}} "
  -- CR 603.2a's "your upkeep". The scope is REQUIRED, not defaulted: "at the
  -- beginning of the upkeep" and "at the beginning of YOUR upkeep" are
  -- different cards, so there is no default an absent key could mean.
  Spec.it s "MkStepBegins, the controller's upkeep" $
    CommonSpec.assertCodec
      s
      StepBegins.codec
      ( StepBegins.MkStepBegins
          { StepBegins.ordinal = Nothing,
            StepBegins.phase = Phase.Beginning BeginningStep.Upkeep,
            StepBegins.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)
          }
      )
      " {\"phase\":{\"type\":\"Beginning\",\"value\":\"Upkeep\"},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  -- CR 505.1b's ordinal, which Acrobatic Cheerleader's "your second main phase"
  -- carries and no card that names its phase does.
  Spec.it s "MkStepBegins, the controller's second main phase" $
    CommonSpec.assertCodec
      s
      StepBegins.codec
      ( StepBegins.MkStepBegins
          { StepBegins.ordinal = Just (StepOrdinal.OfTurn 2),
            StepBegins.phase = Phase.PostcombatMain,
            StepBegins.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)
          }
      )
      " {\"ordinal\":2,\"phase\":{\"type\":\"PostcombatMain\"},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  -- Hold the Perimeter's "your first upkeep".
  Spec.it s "MkStepBegins, the controller's first upkeep of the game" $
    CommonSpec.assertCodec
      s
      StepBegins.codec
      ( StepBegins.MkStepBegins
          { StepBegins.ordinal = Just StepOrdinal.FirstOfGame,
            StepBegins.phase = Phase.Beginning BeginningStep.Upkeep,
            StepBegins.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)
          }
      )
      " {\"firstOfGame\":true,\"phase\":{\"type\":\"Beginning\",\"value\":\"Upkeep\"},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s StepBegins.codec
