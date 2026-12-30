{-# LANGUAGE Safe #-}

module Parun.Types.Defense where

import qualified Numeric.Natural as Natural

-- | CR 210.1: a battle card's PRINTED defense, which is its defense off the
-- battlefield (CR 310.4a). On the battlefield it is the count of defense
-- counters in Object.counters (CR 310.4c), never a value of this type.
--
-- CR 707.2's list of copiable values never names defense, but a copy of a
-- battle enters with that number of counters (Invasion of Dominaria's ruling),
-- so CR 310.4b's intrinsic ability must read the projection.
newtype Defense = MkDefense
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
