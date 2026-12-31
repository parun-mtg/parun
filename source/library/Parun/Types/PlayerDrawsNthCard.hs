{-# LANGUAGE Safe #-}

module Parun.Types.PlayerDrawsNthCard where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.StepBegins as StepBegins

-- | CR 603.2 over CR 121's draw: whose draw counts, and WHICH draw of the turn
-- fires the ability. No ordinal is every draw.
data PlayerDrawsNthCard = MkPlayerDrawsNthCard
  { -- | The drawers, read against CR 109.5's "you" and the bearer (CR 303.4b).
    player :: PlayerScope.PlayerScope,
    nth :: Maybe Natural.Natural,
    -- | CR 500.1: the step the draw must happen in, `nth` counting within it; Nothing, the turn.
    within :: Maybe StepBegins.StepBegins,
    -- | CR 504.1: every draw but the drawer's own turn-based one fires it.
    --
    -- (docs/decisions/which-draw-is-the-first-one-drawn-in-a-draw-step.md)
    exceptFirstInDrawStep :: Bool,
    -- | CR 603.2: a state of the drawer (PlayerRef.Candidate), asked at the event, not re-checked.
    playerWho :: Maybe Condition.Condition,
    -- | CR 603.2: the card drawn, as it is in the hand; Nothing is any card.
    card :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
