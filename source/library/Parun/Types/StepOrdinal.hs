{-# LANGUAGE Safe #-}

module Parun.Types.StepOrdinal where

import qualified Numeric.Natural as Natural

-- | Which occurrence of a step a StepBegins names.
data StepOrdinal
  = -- | The nth of the turn, every main phase counting together (CR 505.1b).
    OfTurn Natural.Natural
  | -- | The active player's first of the game, whichever turn that is in.
    FirstOfGame
  deriving (Eq, Ord, Show)
