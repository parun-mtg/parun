{-# LANGUAGE Safe #-}

module Parun.Types.PhaseDirection where

-- | CR 702.26: which way a permanent's phased status changes. Not a Bool, for
-- Parun.Types.CostDirection's reason.
data PhaseDirection
  = -- | It phases in (CR 702.26c).
    In
  | -- | It phases out (CR 702.26b).
    Out
  deriving (Bounded, Enum, Eq, Ord, Show)
