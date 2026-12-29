{-# LANGUAGE Safe #-}

module Parun.Types.PhasePattern where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.SkipWindow as SkipWindow

-- | CR 614.1b / 500.11: which step, phase or turn beginnings a SKIP intercepts.
--
-- `whosePhase` asks CR 614.1's "does this instance apply" about a PLAYER:
-- Related AnyPlayer is every player (Eon Hub), Related You the row's controller
-- (Necropotence), and Among the player a resolution named (Fatigue).
--
-- Among is BAKED by the engine, never authored: card data cannot name a player.
-- Parun.EffectLintSpec's "no card authors a player-scoped phase skip" rejects
-- one in card JSON (#199).
data PhasePattern = MkPhasePattern
  { whichPhase :: SkipWindow.SkipWindow,
    whosePhase :: ControllerRelation.ControllerRelation
  }
  deriving (Eq, Ord, Show)
