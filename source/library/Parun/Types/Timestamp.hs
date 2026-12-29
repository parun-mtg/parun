{-# LANGUAGE Safe #-}

module Parun.Types.Timestamp where

import qualified Numeric.Natural as Natural

-- | CR 613.7: within a layer, continuous effects apply in timestamp order. One
-- monotonic counter (Bookkeeping.nextTimestamp) stamps every object as it
-- enters a zone (CR 613.7d, 613.7a), every stored continuous effect as it
-- begins, and every counter as it is put on (CR 613.7c), so a static ability
-- and a stored effect order against each other. Not the object id reused: id is
-- identity, this is order.
newtype Timestamp = MkTimestamp
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
