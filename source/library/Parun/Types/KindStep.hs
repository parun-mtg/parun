{-# LANGUAGE Safe #-}

module Parun.Types.KindStep where

-- | What a targeted Parun.Types.AnotherCounter does to each kind of counter it
-- reaches on its targets (CR 122.1).
data KindStep
  = -- | Powerful Broker's "give that permanent or player another counter of that kind".
    Another
  | -- | Dramatist's Puppet's "put another counter of that kind on it or remove one from it", chosen kind by kind (CR 608.2d); Clockspinning's for its one chosen kind.
    AnotherOrRemoveOne
  deriving (Bounded, Enum, Eq, Ord, Show)
