{-# LANGUAGE Safe #-}

module Parun.Types.ModeIndex where

import qualified Numeric.Natural as Natural

-- | CR 700.2: a mode, by its ordinal in the printed list. Ord must stay printed
-- order, in which CR 608.2c resolves the chosen modes.
newtype ModeIndex = MkModeIndex
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
