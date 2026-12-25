{-# LANGUAGE Safe #-}

module Parun.Types.RolledNumber where

import qualified Numeric.Natural as Natural

-- | The number a Parun.Types.RollTrigger compares a die roll with.
data RolledNumber
  = -- | A number printed on the card (Critical Hit's "a natural 20").
    Stated Natural.Natural
  | -- | CR 706.1a: the N of the die rolled (Netherese Puzzle-Ward's "highest natural result").
    Highest
  deriving (Eq, Ord, Show)
