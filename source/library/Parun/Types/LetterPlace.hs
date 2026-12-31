{-# LANGUAGE Safe #-}

module Parun.Types.LetterPlace where

-- | CR 201.1: where in a name Parun.Types.Filter's NameHasChosenLetter looks.
data LetterPlace
  = -- | The first letter (NameWords.initialLetter).
    AtStart
  | -- | CR 123.6a: anywhere in the first word, a blank not being one.
    InFirstWord
  | -- | Anywhere in the name.
    Anywhere
  deriving (Bounded, Enum, Eq, Ord, Show)
