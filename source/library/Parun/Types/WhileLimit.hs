{-# LANGUAGE Safe #-}

module Parun.Types.WhileLimit where

-- | CR 611.2b: the end a "for as long as" duration has besides its condition.
data WhileLimit
  = -- | CR 611.2b: none; the condition alone ends it.
    Unlimited
  | -- | CR 514.2: "until end of turn, for as long as" (Temporal Aperture).
    UntilEndOfTurn
  deriving (Bounded, Enum, Eq, Ord, Show)
