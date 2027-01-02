{-# LANGUAGE Safe #-}

module Parun.Types.DrawPlace where

-- | CR 121.1: where in their library a player draws cards from, the top aside.
data DrawPlace
  = -- | The bottom card, rather than the top (Lantern of Undersight).
    Bottom
  | -- | Any card, by its place from the top, named for each draw (Heart of a Duelist).
    Anywhere
  deriving (Bounded, Enum, Eq, Ord, Show)
