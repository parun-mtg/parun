{-# LANGUAGE Safe #-}

module Parun.Types.HeldShare where

-- | How many of some objects have a quality for a choice confined by them to offer it.
data HeldShare
  = -- | At least one of them.
    Some
  | -- | As many as have any one, a tie leaving several.
    MostCommon
  | -- | None of them ("a random color that it isn't").
    None
  deriving (Bounded, Enum, Eq, Ord, Show)
