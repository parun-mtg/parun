{-# LANGUAGE Safe #-}

module Parun.Types.ModeMemory where

-- | How long a modal instruction remembers the modes chosen for it, barring
-- them from later choices (CR 700.2b).
data ModeMemory
  = -- | Any mode may be chosen.
    NoMemory
  | -- | "that hasn't been chosen": barred while it is the same object (CR 400.7).
    ObjectLifetime
  | -- | "that hasn't been chosen this turn": barred likewise, until the turn ends.
    ThisTurn
  deriving (Bounded, Enum, Eq, Ord, Show)
