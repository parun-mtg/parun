{-# LANGUAGE Safe #-}

module Parun.Types.StepOrdinal where

import qualified Numeric.Natural as Natural

-- | Which occurrence of a step a StepBegins names.
data StepOrdinal
  = -- | The nth of the turn, counting every main phase together (CR 505.1b) and
    -- any other step by itself: "your second main phase".
    OfTurn Natural.Natural
  | -- | The active player's first of the game, whichever turn that is in
    -- ("your first upkeep", Hold the Perimeter).
    FirstOfGame
  deriving (Eq, Ord, Show)
