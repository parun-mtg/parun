{-# LANGUAGE Safe #-}

module Parun.Types.PlaneswalkedFrom where

-- | CR 901.11 / 701.31d: what a planeswalk ending an "until a player
-- planeswalks" duration must walk away from.
data PlaneswalkedFrom
  = -- | CR 901.11: anything, or nothing at all.
    AnyCard
  | -- | CR 901.11b: a plane card, a phenomenon not counting.
    APlane
  deriving (Bounded, Enum, Eq, Ord, Show)
