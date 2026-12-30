{-# LANGUAGE Safe #-}

module Parun.Types.MutateSide where

-- | CR 702.140c: which side of the whole target permanent a mutating creature
-- spell is put on, the top one supplying its characteristics (CR 731.2a).
data MutateSide
  = Over
  | Under
  deriving (Bounded, Enum, Eq, Ord, Show)
