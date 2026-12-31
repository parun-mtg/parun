{-# LANGUAGE Safe #-}

module Parun.Types.LetterPlace where

-- | CR 201.1: where in a name a letter is looked for.
data LetterPlace
  = -- | It is the name's first letter, spaces and punctuation ignored.
    Initial
  | -- | It is anywhere in the name.
    Anywhere
  deriving (Bounded, Enum, Eq, Ord, Show)
