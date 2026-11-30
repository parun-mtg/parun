{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.SelfInclusion where

import qualified Data.Data as Data

-- | Whether a Parun.Types.Anchor.AnyObject group may answer with the candidate itself.
data SelfInclusion
  = -- | CR 109.2: any permanent the nest admits, the candidate among them (Seasinger's Island creature controls an Island).
    IncludesCandidate
  | -- | CR 109.2: a permanent other than the candidate, "another permanent you control" (Yenna, Redtooth Regent).
    ExcludesCandidate
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
