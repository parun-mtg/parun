{-# LANGUAGE Safe #-}

module Parun.Types.LifeDirection where

-- | CR 119.3: which way a life total moved.
data LifeDirection
  = -- | Life gained.
    Gained
  | -- | Life lost, damage included (CR 120.3a).
    Lost
  deriving (Bounded, Enum, Eq, Ord, Show)
