{-# LANGUAGE Safe #-}

module Parun.Types.Daytime where

-- | CR 732.1's designations the game itself can have. "Neither" is `Nothing` in
-- GameState.daytime, never assigned again once the game has had either.
data Daytime
  = Day
  | Night
  deriving (Bounded, Enum, Eq, Ord, Show)
