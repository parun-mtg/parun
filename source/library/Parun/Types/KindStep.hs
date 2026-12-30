{-# LANGUAGE Safe #-}

module Parun.Types.KindStep where

-- | What a targeted Parun.Types.AnotherCounter does to each kind of counter it
-- reaches on its targets (CR 122.1).
data KindStep
  = -- | Another counter of that kind.
    Another
  | -- | Another counter of that kind or one fewer, chosen kind by kind (CR 608.2d).
    AnotherOrRemoveOne
  deriving (Bounded, Enum, Eq, Ord, Show)
