{-# LANGUAGE Safe #-}

module Parun.Types.Timestamp where

import qualified Numeric.Natural as Natural

-- | CR 613.7: the order continuous effects apply in within a layer. One
-- monotonic counter (Bookkeeping.nextTimestamp) stamps objects, stored effects
-- and counters, so a static ability and a stored effect order against each
-- other.
newtype Timestamp = MkTimestamp
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
