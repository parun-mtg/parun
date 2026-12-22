{-# LANGUAGE Safe #-}

module Parun.Types.SeatSide where

-- | CR 103.1: which way round the table a Parun.Types.Neighbor walks. Named
-- for Parun.Types.AttackOption's reason, Prelude's Either.
data SeatSide
  = -- | To the left, the way turn order runs (CR 103.1).
    Leftward
  | -- | To the right.
    Rightward
  deriving (Bounded, Enum, Eq, Ord, Show)
