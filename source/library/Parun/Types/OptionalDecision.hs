{-# LANGUAGE Safe #-}

module Parun.Types.OptionalDecision where

-- | CR 603.5 / 608.2d: a player's answer to a printed "may" as the spell or ability resolves.
data OptionalDecision
  = Declines
  | Exercises
  deriving (Bounded, Enum, Eq, Ord, Show)
