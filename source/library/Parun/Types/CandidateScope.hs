{-# LANGUAGE Safe #-}

module Parun.Types.CandidateScope where

-- | Which other candidates a reading about one candidate looks at: a
-- Parun.Types.OtherCandidates comparison (CR 608.2d), or the creatures whose
-- attack triggers a Parun.Types.AttackRequirement's `ifAttacking` (CR 508.1d).
data CandidateScope
  = -- | Every other candidate the enclosing position offers (Topple).
    EveryCandidate
  | -- | Only those sharing the candidate's controller (Kraven the Hunter).
    SameController
  deriving (Bounded, Enum, Eq, Ord, Show)
