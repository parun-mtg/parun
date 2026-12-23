{-# LANGUAGE Safe #-}

module Parun.Types.LifeStart where

-- | CR 103.4 / 500.1: whose beginning a player's life total is read as of.
data LifeStart
  = -- | CR 103.4: the starting life total, Player.startingLife.
    AsGameBegan
  | -- | CR 500.1: the turn in progress, TurnOpening.lives.
    AsTurnBegan
  deriving (Bounded, Enum, Eq, Ord, Show)
