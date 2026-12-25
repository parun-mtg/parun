{-# LANGUAGE Safe #-}

module Parun.Types.InstructedAct where

-- | What a spell or ability had a player do, as Parun.Types.Instructed records
-- it.
data InstructedAct
  = -- | CR 700.17: chose modes for it.
    FaceDilemma
  | -- | CR 608.2d: guessed at something hidden (Parun.Types.Guess).
    Guess
  | -- | CR 700.3: put one or more cards or permanents into a pile.
    GroupIntoPile
  deriving (Bounded, Enum, Eq, Ord, Show)
