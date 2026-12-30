{-# LANGUAGE Safe #-}

module Parun.Types.SelfInclusion where

-- | Whether a Parun.Types.Anchor.AnyObject group may answer with the candidate itself.
data SelfInclusion
  = -- | CR 109.2: any permanent the nest admits, the candidate among them.
    IncludesCandidate
  | -- | CR 109.2: an object other than the candidate, "another permanent".
    ExcludesCandidate
  deriving (Bounded, Enum, Eq, Ord, Show)
