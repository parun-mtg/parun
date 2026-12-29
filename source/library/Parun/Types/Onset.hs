{-# LANGUAGE Safe #-}

module Parun.Types.Onset where

import qualified Parun.Types.PhaseAnchor as PhaseAnchor
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 603.7: when a delayed triggered ability BECOMES ARMED, as the card says
-- it: the condition says WHICH event, and this which occurrence of it counts.
-- Parun.Engine.Event.Delayed.armOnset turns it into the stored
-- Parun.Types.TurnWindow (DelayedTrigger.window).
--
-- Immediately is the default, CR 603.7a's floor.
--
-- FromNextTurnOf is Meandering Towershell's "on your next turn". Not
-- expressible by the trigger condition alone: a TurnScope of @Relative You@
-- admits the very turn the ability was armed on, so an extra combat phase in
-- that turn (Relentless Assault) would fire it early.
--
-- On the OPCODE (Effect.ArmDelayedTrigger) rather than on the ability's
-- condition: an ordinary printed triggered ability has no creation moment to be
-- "next" to.
data Onset
  = Immediately
  | -- | "On your next turn" (Meandering Towershell) is @Relative
    -- You@, "that turn's end step" after "during that player's next turn"
    -- (Oracle en-Vec) the player a slot holds, and "the next turn's upkeep"
    -- (Portent) Nothing, the next turn whoever's it is.
    --
    -- Parun.Engine.Event.Delayed.armOnset turns this into
    -- TurnWindow.NextTurnOf, which names the boundary, and
    -- Parun.Engine.Event.Delayed.settleOnsets replaces that with the turn
    -- number it turns out to be.
    --
    -- A lint has the delayed ability's own TriggerCondition.StepBegins carry
    -- @Relative You@ as well: over an @Relative AnyPlayer@ condition the window
    -- would silently narrow the printed "each".
    FromNextTurnOf (Maybe PlayerRef.PlayerRef)
  | -- | CR 500.7: "that turn", the extra turn the same resolution just created for
    -- the entry's controller (Final Fortune). Not FromNextTurnOf: the most
    -- recently created turn is taken first, so a second extra turn created later
    -- would become "your next turn". Parun.Engine.Event.Delayed.armOnset names the turn by
    -- its ExtraTurn.createdAt.
    FromThatExtraTurn
  | -- | CR 500.8: "that combat", the combat phase the same resolution just
    -- added after this anchor (World at War). Parun.Engine.Event.Delayed.armOnset names
    -- it as Parun.Engine.Turn.addedCombatPhase does.
    FromThatCombatPhase PhaseAnchor.PhaseAnchor
  deriving (Eq, Ord, Show)
