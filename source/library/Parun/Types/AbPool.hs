{-# LANGUAGE Safe #-}

module Parun.Types.AbPool where

-- | The decks `parun ab` plays (Parun.Play.Ab.Pool).
data AbPool
  = -- | Two fixed pairings of the Pauper decks.
    Pauper
  | -- | Pairings drawn from the core sets' preconstructed decks.
    Precon
  | -- | Pairings drawn from the newest Standard snapshot.
    Standard
  deriving (Bounded, Enum, Eq, Show)
