{-# LANGUAGE Safe #-}

module Parun.Types.CounterAct where

-- | CR 122.1: what a counter prohibition says can't be done with a counter.
data CounterAct
  = -- | It can't be put on the object (CR 122.6).
    Put
  | -- | It can't be removed from the object (CR 122.1).
    Remove
  deriving (Bounded, Enum, Eq, Ord, Show)
