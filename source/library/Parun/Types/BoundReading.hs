{-# LANGUAGE Safe #-}

module Parun.Types.BoundReading where

-- | Which incarnation of a bound object Parun.Types.Scope's OverBound counts and
-- Parun.Types.Filter's HoldsBoundAtLeast reads the holder of.
data BoundReading
  = -- | CR 400.7j: the object the slot holds, wherever it wound up; each card
    -- of a melded or merged permanent is its own (CR 713.8e's "number of cards").
    AsBound
  | -- | CR 608.2h: the object a bound arrival was before the move that made it,
    -- read by last known information; Flood of Tears' "nontoken permanents you
    -- control" returned to hand. A melded or merged permanent is one (CR 713.8e).
    BeforeMove
  deriving (Bounded, Enum, Eq, Ord, Show)
