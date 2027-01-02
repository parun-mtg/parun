{-# LANGUAGE Safe #-}

module Parun.Types.CardSide where

-- | Which face of what represents an object a Parun.Types.Filter atom reads.
data CardSide
  = -- | CR 708.12: the face it shows, or would show turned face up.
    Shown
  | -- | CR 712.2 / 712.3: a double-faced card's back face, whichever is up.
    Back
  | -- | What it was before any effect: its card's front face, or what a token was created with (CR 111.3).
    --
    -- (docs/decisions/what-a-permanent-originally-was.md)
    Original
  deriving (Bounded, Enum, Eq, Ord, Show)
