{-# LANGUAGE Safe #-}

module Parun.Types.IgnoredRoll where

-- | CR 706.6: which roll a Parun.Types.DieRollRewrite that adds a die has its
-- roller ignore, and so which dice it reaches.
data IgnoredRoll
  = -- | CR 706.6 / 901.9d: the lowest roll, a number, so never the planar die's.
    Lowest
  | -- | CR 706.6 / 901.3a: one of one or more planar dice, the roller's choice.
    OnePlanar
  | -- | CR 706.6 / 901.9d: one result of dice of any kind, the roller's choice.
    One
  | -- | CR 706.6: One, but the choice of the player whose effect adds the die (Bamboozling Beeble).
    OneByController
  deriving (Bounded, Enum, Eq, Ord, Show)
