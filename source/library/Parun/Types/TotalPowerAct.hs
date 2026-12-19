{-# LANGUAGE Safe #-}

module Parun.Types.TotalPowerAct where

-- | What a Parun.Types.TapForTotalPower payment does to the permanents it
-- chooses.
data TotalPowerAct
  = -- | CR 701.26a: taps them (Mossbridge Troll, CR 702.122a's crew).
    Tap
  | -- | CR 701.21a: sacrifices them (Phyrexian Dreadnought).
    Sacrifice
  deriving (Bounded, Enum, Eq, Ord, Show)
