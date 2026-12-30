{-# LANGUAGE Safe #-}

module Parun.Types.Onset where

import qualified Parun.Types.PhaseAnchor as PhaseAnchor
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 603.7: when a delayed triggered ability becomes armed: the condition
-- says which event, and this which occurrence of it counts. Immediately is the
-- default, CR 603.7a's floor.
--
-- A condition scoped @Relative You@ can't alone say "on your next turn": it
-- admits the very turn the ability was armed on.
data Onset
  = Immediately
  | -- | "On your next turn", or a slot's player's; for Nothing, the next turn whoever's it is.
    --
    -- A lint has the ability's own TriggerCondition.StepBegins carry @Relative
    -- You@ as well: the window would silently narrow @Relative AnyPlayer@'s
    -- printed "each".
    FromNextTurnOf (Maybe PlayerRef.PlayerRef)
  | -- | CR 500.7: the extra turn the same resolution just created for the entry's controller.
    --
    -- Not FromNextTurnOf: a second extra turn created later is taken first.
    FromThatExtraTurn
  | -- | CR 500.8: the combat phase the same resolution just added after this anchor.
    FromThatCombatPhase PhaseAnchor.PhaseAnchor
  deriving (Eq, Ord, Show)
