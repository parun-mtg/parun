{-# LANGUAGE Safe #-}

module Parun.Types.PhasePattern where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.SkipWindow as SkipWindow

-- | CR 614.1b / 500.11: which step, phase or turn beginnings a SKIP intercepts, and whose.
--
-- `whosePhase`: Related AnyPlayer is every player, Related You the row's
-- controller, and Among the player a resolution named. Among is baked by the
-- engine, never authored; Parun.EffectLintSpec's "no card authors a
-- player-scoped phase skip" rejects one in card JSON.
data PhasePattern = MkPhasePattern
  { whichPhase :: SkipWindow.SkipWindow,
    whosePhase :: ControllerRelation.ControllerRelation
  }
  deriving (Eq, Ord, Show)
