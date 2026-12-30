{-# LANGUAGE Safe #-}

module Parun.Types.GuessOver where

-- | What a Parun.Types.Guess's proposition is matched over: the one card its
-- subject names, or the cards it names taken together.
data GuessOver
  = -- | The one card named: no card is a wrong guess, and several are no guess (CR 609.3).
    TheCard
  | -- | Whether any card named matches; naming no card is still a guess.
    AnyCard
  deriving (Bounded, Enum, Eq, Ord, Show)
