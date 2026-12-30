{-# LANGUAGE Safe #-}

module Parun.Types.IgnoredRoll where

-- | CR 706.6: which roll a Parun.Types.DieRollRewrite that adds a die has its
-- roller ignore, and so which dice it reaches.
data IgnoredRoll
  = -- | CR 706.6 / 901.9d: "the lowest roll" (Pixie Guide), a number, so never the planar die's.
    Lowest
  | -- | CR 706.6 / 901.3a: "ignore one" of "one or more planar dice" (Ichor Elixir), the roller's choice.
    OnePlanar
  | -- | CR 706.6 / 901.9d: "ignore one of the results" of "one or more dice"
    -- (Probability Flux), of any kind, the roller's choice.
    One
  deriving (Bounded, Enum, Eq, Ord, Show)
