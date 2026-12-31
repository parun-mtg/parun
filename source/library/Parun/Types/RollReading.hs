{-# LANGUAGE Safe #-}

module Parun.Types.RollReading where

-- | Which number of a die roll a Parun.Types.RollTrigger compares.
data RollReading
  = -- | CR 706.2: the result, after every modifier.
    FinalResult
  | -- | CR 706.2: the natural result, the face one roll came up before any modifier.
    NaturalResult
  | -- | CR 706.2b: the natural result of a roll a reroll replaced (As Luck Would Have It's "count both").
    ReplacedResult
  deriving (Bounded, Enum, Eq, Ord, Show)
