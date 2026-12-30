{-# LANGUAGE Safe #-}

module Parun.Types.CoinFace where

-- | CR 705.1: which side of a flipped coin landed face up, or the one the
-- flipping player called (CR 705.2).
data CoinFace
  = Heads
  | Tails
  deriving (Bounded, Enum, Eq, Ord, Show)
