{-# LANGUAGE Safe #-}

module Parun.Types.EntryTriggering where

-- | How an effect changes the triggering of the abilities it reaches
-- (Parun.Types.EntriesTrigger, Parun.Types.BearersTrigger).
data EntryTriggering
  = -- | CR 603.6a / 613.11: they don't trigger.
    NoTrigger
  | -- | CR 603.2d: each triggers an additional time, or as EntriesTrigger.tapping has it.
    AnAdditionalTime
  deriving (Bounded, Enum, Eq, Ord, Show)
