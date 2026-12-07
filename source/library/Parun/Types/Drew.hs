{-# LANGUAGE Safe #-}

module Parun.Types.Drew where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 121.1: a player drew a card, and WHICH draw of the turn it was --
-- Underworld Dreams' "second card" reads this rather than a running total.
data Drew = MkDrew
  { player :: PlayerId.PlayerId,
    nth :: Natural.Natural,
    -- | CR 504.1: the drawer's own turn-based draw, the one "except the first
    -- one they draw in each of their draw steps" exempts (docs/decisions.md,
    -- "Which draw is the first one drawn in a draw step").
    turnBased :: Bool
  }
  deriving (Eq, Ord, Show)
