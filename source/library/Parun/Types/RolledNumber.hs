{-# LANGUAGE Safe #-}

module Parun.Types.RolledNumber where

import qualified Numeric.Natural as Natural

-- | The number a Parun.Types.RollTrigger compares a die roll with.
data RolledNumber
  = -- | A number printed on the card (Critical Hit's "a natural 20").
    Stated Natural.Natural
  | -- | CR 706.1a: the N of the die rolled.
    Highest
  | -- | CR 706.7: none, so the planar die's roll is one too ("whenever you roll a die").
    Unread
  deriving (Eq, Ord, Show)
