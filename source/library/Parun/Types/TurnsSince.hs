{-# LANGUAGE Safe #-}

module Parun.Types.TurnsSince where

-- | CR 500.7: since when a turn count counts.
data TurnsSince
  = GameBegan
  | -- | CR 702.143c: since the object became foretold; none for one that never was.
    BecameForetold
  deriving (Bounded, Enum, Eq, Ord, Show)
