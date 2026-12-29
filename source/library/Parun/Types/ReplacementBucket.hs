{-# LANGUAGE Safe #-}

module Parun.Types.ReplacementBucket where

-- | CR 616.1a-e: the five ordered buckets the affected player picks from. The
-- highest non-empty bucket wins, and Ord is ascending in the CR's own order, so
-- that is the minimum present.
--
-- SelfReplacement takes candidates by their origin rather than their payload
-- (Parun.Types.ReplacementOrigin). BackFaceOnEntry is daybound's "if it is
-- night ... it enters transformed" (CR 702.145b), not CR 712.11a's "put onto
-- the battlefield transformed", which is an instruction
-- (Parun.Types.EntryRiders) and so takes no bucket at all.
data ReplacementBucket
  = SelfReplacement -- CR 616.1a
  | ControlOnEntry -- CR 616.1b
  | CopyOnEntry -- CR 616.1c
  | BackFaceOnEntry -- CR 616.1d
  | Other -- CR 616.1e
  deriving (Eq, Ord, Show)
