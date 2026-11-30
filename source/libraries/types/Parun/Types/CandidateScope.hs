{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.CandidateScope where

import qualified Data.Data as Data

-- | CR 608.2d: which other candidates a Parun.Types.OtherCandidates comparison
-- reads.
data CandidateScope
  = -- | Every other candidate the enclosing position offers (Topple).
    EveryCandidate
  | -- | Only those sharing the candidate's controller, "among creatures that player controls" (Kraven the Hunter).
    SameController
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
