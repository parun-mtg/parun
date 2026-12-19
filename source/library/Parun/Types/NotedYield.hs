{-# LANGUAGE Safe #-}

module Parun.Types.NotedYield where

-- | How much of a noted run of mana (Parun.Types.ManaProduction.Noted) a linked
-- ability adds (CR 607.2e).
data NotedYield
  = -- | The whole run, each type as often as it was noted (Ice Cauldron's "type and amount").
    WholeRun
  | -- | One mana of a noted type, chosen when the run holds more than one (Jeweled Amulet).
    OneOfType
  deriving (Bounded, Enum, Eq, Ord, Show)
