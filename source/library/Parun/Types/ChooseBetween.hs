{-# LANGUAGE Safe #-}

module Parun.Types.ChooseBetween where

import qualified Numeric.Natural as Natural

-- | How few and how many may be chosen, both inclusive: CR 700.2's modes or CR 105.4's colours.

-- Nothing here maintains @least <= most@; Parun.Codec.ChooseBetween rejects a
-- range that breaks it.
data ChooseBetween = MkChooseBetween
  { least :: Natural.Natural,
    most :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
