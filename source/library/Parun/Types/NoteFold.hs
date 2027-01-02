{-# LANGUAGE Safe #-}

module Parun.Types.NoteFold where

-- | How the numbers on one of a player's lists of notes (CR 905.2b) become one.
data NoteFold
  = -- | Their sum (Cogwork Grinder).
    Total
  | -- | The greatest of them (Lurking Automaton).
    Highest
  deriving (Bounded, Enum, Eq, Ord, Show)
