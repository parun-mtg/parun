{-# LANGUAGE Safe #-}

module Parun.Types.TriggerFrequency where

-- | How often a trigger condition may match within one turn, as card text
-- narrowing the trigger event. Parun.Types.TriggerLimit limits how often the
-- ability triggers instead.
data TriggerFrequency
  = -- | CR 603.2c: every occurrence of the trigger event counts.
    EveryTime
  | -- | Only the first occurrence in a turn.
    FirstTimeEachTurn
  deriving (Bounded, Enum, Eq, Ord, Show)
