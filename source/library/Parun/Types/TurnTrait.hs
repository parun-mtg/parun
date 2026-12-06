{-# LANGUAGE Safe #-}

module Parun.Types.TurnTrait where

-- | A property the turn running has or lacks, which Quantity.TurnIs reads.
data TurnTrait
  = -- | CR 103.8: the game's first turn.
    FirstOfGame
  | -- | CR 500.7: a turn a spell or ability created.
    Extra
  deriving (Bounded, Enum, Eq, Ord, Show)
