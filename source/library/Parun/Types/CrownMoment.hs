{-# LANGUAGE Safe #-}

module Parun.Types.CrownMoment where

-- | CR 726.3 / 500.1: when a question asks who holds a designation.
data CrownMoment
  = -- | CR 726.3: the holder as the question is asked, Turn.holderOf.
    Now
  | -- | CR 500.1: the holder as the turn in progress began, TurnOpening.crowns
    -- and TurnOpening.initiative.
    AsTurnBegan
  deriving (Bounded, Enum, Eq, Ord, Show)
