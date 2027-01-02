{-# LANGUAGE Safe #-}

module Parun.Types.CardSide where

-- | Which face of the card representing an object a Parun.Types.Filter atom reads.
data CardSide
  = -- | CR 708.12: the face it shows, or would show turned face up.
    Shown
  | -- | CR 712.2 / 712.3: a double-faced card's back face, whichever is up.
    Back
  deriving (Bounded, Enum, Eq, Ord, Show)
