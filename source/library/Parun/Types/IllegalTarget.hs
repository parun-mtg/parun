{-# LANGUAGE Safe #-}

module Parun.Types.IllegalTarget where

-- | Whether a target slot counts toward CR 608.2b's "if all its targets ...
-- are now illegal, the spell or ability doesn't resolve".
data IllegalTarget
  = -- | CR 608.2b as written: the slot's targets count.
    Removes
  | -- | CR 101.1: the card overrides CR 608.2b for this slot (Gilded Drake's
    -- "This ability still resolves if its target becomes illegal").
    StillResolves
  deriving (Bounded, Enum, Eq, Ord, Show)
