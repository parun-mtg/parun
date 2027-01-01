{-# LANGUAGE Safe #-}

module Parun.Types.Daytime where

-- | CR 732.1's designations the game itself can have. "Neither" is `Nothing` in
-- GameState.daytime, which only Effect.ItBecomes restores.
data Daytime
  = Day
  | Night
  deriving (Bounded, Enum, Eq, Ord, Show)
