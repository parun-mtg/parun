{-# LANGUAGE Safe #-}

module Parun.Types.InstanceOrdinal where

import qualified Numeric.Natural as Natural

-- | CR 702.136b: which of several EQUAL replacement abilities on one source
-- this is. Assigned by Parun.Engine.Replacement.collect.
--
-- An ORDINAL among rows equal in (source, effect), not a list index: an index
-- breaks CR 616.2 when a source gains or loses abilities between iterations
-- (Parun.Types.CandidateId).
newtype InstanceOrdinal = MkInstanceOrdinal
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
