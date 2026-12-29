{-# LANGUAGE Safe #-}

module Parun.Types.Daytime where

-- | CR 732.1: "Day and night are designations that the game itself can have."
-- "Neither" is `Nothing` in GameState.daytime, never assigned again once the
-- game has had either. CR 732.1a's "day becomes night" is one assignment of the
-- other constructor (Parun.Engine.Daytime.becomes).
data Daytime
  = Day
  | Night
  deriving (Bounded, Enum, Eq, Ord, Show)
