{-# LANGUAGE Safe #-}

module Parun.Types.Color where

-- | CR 105.1: the five colors.
data Color
  = White
  | Blue
  | Black
  | Red
  | Green
  deriving (Bounded, Enum, Eq, Ord, Show)
