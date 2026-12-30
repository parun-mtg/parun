{-# LANGUAGE Safe #-}

module Parun.Types.ThrowKind where

import qualified Numeric.Natural as Natural

-- | What a Parun.Types.Throw throws.
data ThrowKind
  = -- | CR 705.1: coins.
    Coins
  | -- | CR 706.1a: dice with this many sides.
    Dice Natural.Natural
  | -- | CR 901.3a / 901.9d: the planar die, whose faces are symbols, not numbers.
    PlanarDie
  deriving (Eq, Ord, Show)
