{-# LANGUAGE Safe #-}

module Parun.Types.Rounding where

-- | CR 107.1a: which way a calculation that could yield a fraction is rounded.
-- A card prints the direction, and Aspect of Wolf prints both.
--
-- Toward the greater integer and toward the lesser, NOT away from and toward
-- zero: half of -3 rounded up is -1 (CR 107.1b allows the negative).
data Rounding
  = Up
  | Down
  deriving (Bounded, Enum, Eq, Ord, Show)
