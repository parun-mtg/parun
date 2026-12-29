{-# LANGUAGE Safe #-}

module Parun.Types.MutateSide where

-- | CR 702.140c: which side of the target creature a mutating creature spell is
-- put on, a side of the whole permanent however many components it has. The
-- topmost component supplies the merged permanent's characteristics (CR
-- 731.2a).
data MutateSide
  = Over
  | Under
  deriving (Bounded, Enum, Eq, Ord, Show)
