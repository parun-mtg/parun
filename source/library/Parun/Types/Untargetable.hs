{-# LANGUAGE Safe #-}

module Parun.Types.Untargetable where

-- | Which targeting-restricting keyword a Parun.Types.HexproofExemption lets its
-- player target past. Not a Bool, for Parun.Types.StackObjectKind's reason.
data Untargetable
  = -- | CR 702.11e: as though it didn't have hexproof (Detection Tower).
    Hexproof
  | -- | CR 702.18a: as though it didn't have shroud (Autumn Willow).
    Shroud
  deriving (Bounded, Enum, Eq, Ord, Show)
