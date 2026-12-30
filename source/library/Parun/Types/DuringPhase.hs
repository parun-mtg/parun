{-# LANGUAGE Safe #-}

module Parun.Types.DuringPhase where

import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.TurnScope as TurnScope

-- | CR 602.5's timing rider: WHICH phase or step the activation is confined to,
-- and WHOSE turns count. Also a static ability's "during your end step" gate
-- (Parun.Types.Condition's During).

-- A payload naming only a window must fail to decode, never read as @Relative
-- AnyPlayer@.
data DuringPhase = MkDuringPhase
  { window :: PhaseSelector.PhaseSelector,
    scope :: TurnScope.TurnScope
  }
  deriving (Eq, Ord, Show)
