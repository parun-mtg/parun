{-# LANGUAGE Safe #-}

module Parun.Types.ReplacementBucket where

-- | CR 616.1a-e: the five ordered buckets the affected player picks from. Ord
-- is ascending in the CR's own order, so the bucket that wins is the minimum
-- present.
--
-- BackFaceOnEntry is daybound's "it enters transformed" (CR 702.145b), not
-- CR 712.11a's "put onto the battlefield transformed", an instruction that
-- takes no bucket.
data ReplacementBucket
  = SelfReplacement -- CR 616.1a
  | ControlOnEntry -- CR 616.1b
  | CopyOnEntry -- CR 616.1c
  | BackFaceOnEntry -- CR 616.1d
  | Other -- CR 616.1e
  deriving (Eq, Ord, Show)
