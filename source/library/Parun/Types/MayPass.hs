{-# LANGUAGE Safe #-}

module Parun.Types.MayPass where

-- | How a "may" asked of several seats is put to them (Parun.Types.Optionality).
data MayPass
  = -- | CR 608.2e: every seat answers, in APNAP order, before the clause runs for the accepters.
    AllSeatsFirst
  | -- | CR 101.4: each seat answers, and the clause runs for it, before the next seat is asked.
    SeatBySeat
  | -- | CR 101.4: the asking ends at the first seat that accepts, the only one the clause runs for.
    UntilAccepted
  deriving (Bounded, Enum, Eq, Ord, Show)
