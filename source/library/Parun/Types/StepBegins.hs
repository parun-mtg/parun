{-# LANGUAGE Safe #-}

module Parun.Types.StepBegins where

import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.StepOrdinal as StepOrdinal
import qualified Parun.Types.TurnScope as TurnScope

-- | CR 603.2's turn-structure trigger: which step or phase beginning fires the
-- ability, and whose turns count.
data StepBegins = MkStepBegins
  { phase :: Phase.Phase,
    -- | Which occurrence, of the turn or the game (CR 500.9); Nothing for every one.
    ordinal :: Maybe StepOrdinal.StepOrdinal,
    -- | CR 603.2b: whose turns count, CR 109.5's "your" or an unscoped "each".
    scope :: TurnScope.TurnScope
  }
  deriving (Eq, Ord, Show)
