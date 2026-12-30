{-# LANGUAGE Safe #-}

module Parun.Types.NoteFold where

-- | How the numbers a player recorded during the draft (CR 905.2b) for cards of
-- one name become one.
data NoteFold
  = -- | Their sum (Cogwork Grinder).
    Total
  | -- | The greatest of them (Lurking Automaton).
    Highest
  deriving (Bounded, Enum, Eq, Ord, Show)
