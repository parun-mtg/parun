{-# LANGUAGE Safe #-}

module Parun.Types.BoundReading where

-- | Which incarnation of a bound object Parun.Types.Scope's OverBound counts and
-- Parun.Types.Filter's HoldsBoundAtLeast reads the holder of.
data BoundReading
  = -- | CR 400.7j: the object wherever it is now, each melded or merged card counted (CR 713.8e).
    AsBound
  | -- | CR 608.2h: what it was before its move, a melded or merged permanent being one (CR 713.8e).
    BeforeMove
  deriving (Bounded, Enum, Eq, Ord, Show)
