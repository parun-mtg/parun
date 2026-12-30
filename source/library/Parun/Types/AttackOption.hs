{-# LANGUAGE Safe #-}

module Parun.Types.AttackOption where

-- | CR 806.2b: which attack option a game uses, exactly one of three, or
-- CR 809.3c's, which the Emperor variant uses instead. A game without one plays
-- by CR 506.2a and CR 507.1's free choice of one opponent.
data AttackOption
  = -- | CR 802.2: every opponent of the attacking player is a defending player (CR 507.1).
    MultiplePlayers
  | -- | CR 803.1a: only the opponent immediately to the left; the Grand Melee default (CR 807.2b).
    Leftward
  | -- | CR 803.1b: the same, to the right.
    Rightward
  | -- | CR 809.3c: only an opponent immediately to either side (CR 507.1); the Emperor variant's.
    Adjacent
  deriving (Bounded, Enum, Eq, Ord, Show)
