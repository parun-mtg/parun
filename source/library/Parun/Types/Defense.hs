{-# LANGUAGE Safe #-}

module Parun.Types.Defense where

import qualified Numeric.Natural as Natural

-- | CR 210.1: a battle card's PRINTED defense, which is its defense off the
-- battlefield (CR 310.4a). On the battlefield it is the count of defense
-- counters in Object.counters (CR 310.4c), never a value of this type.
--
-- Projected rather than read off the printed card, being a characteristic (CR
-- 109.3, 310.4). CR 707.2's list of copiable values never names defense, but
-- Invasion of Dominaria's ruling says a copy of a battle enters with that
-- number of defense counters, and CR 310.4b's intrinsic ability reading the
-- projection is what gives that.
--
-- A Natural and not a Quantity: no rule gives defense a star (CR 208.2), and
-- every battle prints a literal.
newtype Defense = MkDefense
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
