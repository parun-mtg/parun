{-# LANGUAGE Safe #-}

module Parun.Types.PairedAction where

-- | Something one permanent does to another that Parun.Types.Filter's
-- ActedOnThisTurn looks back on.
data PairedAction
  = -- | CR 702.122c: it was tapped to pay the other's crew cost.
    Crew
  | -- | CR 702.110b: the other was sacrificed as its exploit ability resolved.
    Exploit
  deriving (Bounded, Enum, Eq, Ord, Show)
