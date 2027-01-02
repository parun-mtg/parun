{-# LANGUAGE Safe #-}

module Parun.Types.NamePlace where

-- | CR 201.1: where in a name Parun.Types.Filter's NameContains looks for its text.
data NamePlace
  = -- | Anywhere, part of a word included.
    Anywhere
  | -- | The text is the whole first word (NameWords.firstWordIs).
    FirstWord
  deriving (Bounded, Enum, Eq, Ord, Show)
