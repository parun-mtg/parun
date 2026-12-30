{-# LANGUAGE Safe #-}

module Parun.Types.CounterSpread where

-- | How a removal of counters from permanents the payer chooses spreads them
-- (CR 118.1 as a cost, CR 608.2d as an effect).
data CounterSpread
  = -- | All off one permanent.
    FromOne
  | -- | Divided among several, the division the payer's own (CR 601.2h).
    FromAmong
  | -- | FromAmong with the count a floor, how many being the payer's own.
    FromAmongAtLeast
  | -- | FromAmong with the count a ceiling, how many being the remover's own.
    FromAmongAtMost
  deriving (Bounded, Enum, Eq, Ord, Show)
