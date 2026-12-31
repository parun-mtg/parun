{-# LANGUAGE Safe #-}

module Parun.Types.ResolutionMoment where

-- | A moment of a stack object's resolution (CR 608) that the log marks.
data ResolutionMoment
  = -- | CR 608.1: it begins to resolve.
    Begins
  | -- | CR 608.2a: its intervening "if" is no longer true, so it does nothing.
    NoLongerTrue
  | -- | CR 608.2b: its every target is illegal, so it doesn't resolve.
    NoLegalTarget
  | -- | CR 608.2n / 608.3: it is done, whether or not it resolved.
    Ends
  deriving (Bounded, Enum, Eq, Ord, Show)
