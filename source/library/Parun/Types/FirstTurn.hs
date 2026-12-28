{-# LANGUAGE Safe #-}

module Parun.Types.FirstTurn where

import qualified Numeric.Natural as Natural

-- | Who takes a game's first turn (CR 103.1), seats numbered from one.
data FirstTurn
  = -- | Whoever a seat drawn at random chooses.
    Drawn
  | -- | Whoever this seat chooses: a match's loser of the game before.
    ChosenBy Natural.Natural
  | -- | This seat, no one asked.
    Taken Natural.Natural
  deriving (Eq, Show)
