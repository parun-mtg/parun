{-# LANGUAGE Safe #-}

module Parun.Types.NumberFloor where

-- | What a Prompt.ChooseNumber's floor means to its answer.
data NumberFloor
  = -- | CR 608.2d: the least answer the choice allows.
    Least
  | -- | CR 608.2d: the high bid; an answer not above it declines to top it.
    HighBid
  | -- | CR 121.1: the top card's place in a library, each number above it one card further down.
    FromTop
  deriving (Bounded, Enum, Eq, Ord, Show)
