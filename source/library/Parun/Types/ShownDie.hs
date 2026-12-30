{-# LANGUAGE Safe #-}

module Parun.Types.ShownDie where

import qualified Numeric.Natural as Natural

-- | CR 706.1a: the die a permanent is, as it lies: its sides and the result it
-- shows (Pippa, Duchess of Dice). `result` is a Quantity on Parun.Types.Create
-- and a number on Parun.Types.Object.
data ShownDie result = MkShownDie
  { sides :: Natural.Natural,
    result :: result
  }
  deriving (Eq, Ord, Show)
