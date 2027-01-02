{-# LANGUAGE Safe #-}

module Parun.Types.SeatSide where

-- | Left or right: which way round the table a Parun.Types.Neighbor walks
-- (CR 103.1), or which side of a permanent a creature was put to (Object.sides).
data SeatSide
  = -- | To the left, the way turn order runs (CR 103.1).
    Leftward
  | -- | To the right.
    Rightward
  deriving (Bounded, Enum, Eq, Ord, Show)
