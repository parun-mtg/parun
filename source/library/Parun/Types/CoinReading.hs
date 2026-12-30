{-# LANGUAGE Safe #-}

module Parun.Types.CoinReading where

-- | Which of CR 705.2's two kinds of coin flip a Parun.Types.FlipCoin is, and
-- so what its slot counts.
data CoinReading
  = -- | CR 705.2: the flipper calls, and the slot counts the flips they won.
    Wins
  | -- | CR 705.2: no call is made and no player wins, and the slot counts the heads.
    Heads
  deriving (Bounded, Enum, Eq, Ord, Show)
