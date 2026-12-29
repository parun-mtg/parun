{-# LANGUAGE Safe #-}

module Parun.Types.TriggerFrequency where

-- | How often a trigger condition may match within one turn. Card text
-- narrowing the trigger EVENT, with no comprehensive rule behind it: CR 603.2h
-- qualifies an INSTRUCTION. Parun.Types.TriggerLimit is NOT a synonym: it
-- limits how often the ABILITY triggers.
--
-- Load-bearing on Aurelia, the Warleader: she adds a combat phase when she
-- attacks (CR 500.8), so without the narrowing the turn never ends.
data TriggerFrequency
  = -- | CR 603.2c: every occurrence of the trigger event counts.
    EveryTime
  | -- | Only the first occurrence in a turn.
    FirstTimeEachTurn
  deriving (Bounded, Enum, Eq, Ord, Show)
