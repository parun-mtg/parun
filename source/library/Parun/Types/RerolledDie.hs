{-# LANGUAGE Safe #-}

module Parun.Types.RerolledDie where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ObjectId as ObjectId

-- | CR 608.2d / 706.2b: what an ability activated inside a throw throws again in place of that throw.
data RerolledDie
  = -- | A permanent that is a die.
    Shown ObjectId.ObjectId
  | -- | Of the throws further out (Parun.Types.Scratch.throwing), nearest first, which one, and which of its dice or coins.
    FurtherOut Natural.Natural Natural.Natural
  deriving (Eq, Ord, Show)
