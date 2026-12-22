{-# LANGUAGE Safe #-}

module Parun.Types.PlayerDrawsNthCard where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.StepBegins as StepBegins

-- | CR 603.2 over CR 121's draw: whose draw counts, and WHICH draw of the turn
-- fires the ability -- Erudite Wizard's "second card". No ordinal is every draw,
-- Teferi, Hero of Dominaria's emblem's "whenever you draw a card".
data PlayerDrawsNthCard = MkPlayerDrawsNthCard
  { -- | The drawers, read against CR 109.5's "you" and the bearer (Psychic
    -- Possession's "enchanted opponent", CR 303.4b).
    player :: PlayerScope.PlayerScope,
    nth :: Maybe Natural.Natural,
    -- | CR 500.1: the step the draw must happen in, `nth` then counting the
    -- draws since it began -- Wiretapping's "your first card during each of
    -- your draw steps". Nothing counts across the turn.
    within :: Maybe StepBegins.StepBegins,
    -- | CR 504.1: every draw but the drawer's own turn-based one fires it --
    -- Orcish Bowmasters' "except the first one they draw in each of their draw
    -- steps", read as Parun.Types.DrawR's flag of the same name is
    -- (docs/decisions/which-draw-is-the-first-one-drawn-in-a-draw-step.md).
    exceptFirstInDrawStep :: Bool,
    -- | "Whenever an opponent WHO CONTROLS ..." (Wedding Ring): a state of the
    -- drawer, read as PlayerRef.Candidate, asked as the event happens and never
    -- re-checked (CR 603.2, not CR 603.4). Nothing for any player.
    playerWho :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
