{-# LANGUAGE Safe #-}

module Parun.Types.Parity where

-- | Whether a whole number is divisible by two, zero being even.
data Parity
  = -- | Divisible by two, zero included.
    Even
  | -- | Not divisible by two.
    Odd
  deriving (Bounded, Enum, Eq, Ord, Show)
